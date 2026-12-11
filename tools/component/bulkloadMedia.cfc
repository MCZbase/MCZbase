<!---
tools/component/bulkloadMedia.cfc

Copyright 2008-2017 Contributors to Arctos
Copyright 2008-2026 President and Fellows of Harvard College

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

Backing methods for /tools/BulkloadMedia.cfm.  Reading the uploaded file into cf_temp_media, checking
each row, and loading the rows into media are each done in batches that stop after about BATCH_SECONDS,
so a spreadsheet of any length can be bulkloaded without a request timing out.  The page calls a method
again and again until it reports that it is done; each call carries on from where the last one stopped,
so a run that is interrupted can be continued.  Progress is kept in session.bulkloadMedia, set up by the
page when a file is uploaded.

Methods return json: status (continue, done, error or busy), processed, total and message, with
other values for some methods.  busy means another batch for the same user is still running.
--->
<cfcomponent>
<cf_rolecheck>
<cfinclude template="/shared/component/error_handler.cfc" runOnce="true">

<!--- Fields of the bulkloader sheet, shared with the page through getBulkloadConfig() so they are defined once. --->
<cfset variables.NUMBER_OF_LABEL_VALUE_PAIRS = 8>
<cfset variables.NUMBER_OF_RELATIONSHIP_PAIRS = 12>
<cfset variables.fieldlist = "MEDIA_URI,MIME_TYPE,MEDIA_TYPE,SUBJECT,MADE_DATE,DESCRIPTION,PREVIEW_URI,MEDIA_LICENSE_ID,MASK_MEDIA">
<cfset variables.fieldTypes = "CF_SQL_VARCHAR,CF_SQL_VARCHAR,CF_SQL_VARCHAR,CF_SQL_VARCHAR,CF_SQL_DATE,CF_SQL_VARCHAR,CF_SQL_VARCHAR,CF_SQL_DECIMAL,CF_SQL_DECIMAL">
<cfloop from="1" to="#variables.NUMBER_OF_RELATIONSHIP_PAIRS#" index="i">
	<cfset variables.fieldlist = "#variables.fieldlist#,MEDIA_RELATIONSHIP_#i#,MEDIA_RELATED_TO_#i#">
	<cfset variables.fieldTypes = "#variables.fieldTypes#,CF_SQL_VARCHAR,CF_SQL_VARCHAR">
</cfloop>
<cfloop from="1" to="#variables.NUMBER_OF_LABEL_VALUE_PAIRS#" index="i">
	<cfset variables.fieldlist = "#variables.fieldlist#,MEDIA_LABEL_#i#,LABEL_VALUE_#i#">
	<cfset variables.fieldTypes = "#variables.fieldTypes#,CF_SQL_VARCHAR,CF_SQL_VARCHAR">
</cfloop>
<cfset variables.requiredfieldlist = "MEDIA_URI,MIME_TYPE,MEDIA_TYPE,SUBJECT,MADE_DATE,DESCRIPTION">
<!--- Loaded for a row that leaves these blank: the MCZ Permissions & Copyright license, and public (not masked). --->
<cfset variables.DEFAULT_MEDIA_LICENSE_ID = 1>
<cfset variables.DEFAULT_MASK_MEDIA = 0>

<!--- A batch stops taking new rows after this long; the request timeout leaves room for the row in progress. --->
<cfset variables.BATCH_SECONDS = 15>
<cfset variables.REQUEST_TIMEOUT_SECONDS = 300>
<!--- Rows read from cf_temp_media at a time while checking, and rows loaded in each database transaction. --->
<cfset variables.VALIDATE_FETCH_SIZE = 50>
<cfset variables.LOAD_ROWS_PER_TRANSACTION = 25>
<!--- Media on this server: files under the web directory are checked on disk rather than over http. --->
<cfset variables.LOCAL_URI_PREFIX = "https://mczbase.mcz.harvard.edu/">
<cfset variables.LOCAL_IMAGE_URI_PREFIX = "https://mczbase.mcz.harvard.edu/specimen_images/">
<!--- Camera raw formats the IIIF server can not read, so given no IIIF preview. --->
<cfset variables.IIIF_UNREADABLE_MIME_TYPES = "image/x-nikon-nef,image/dng">
<!--- Files larger than these are not read into memory to find their size or hash. --->
<cfset variables.MAX_BYTES_FOR_CFIMAGE = 31457280><!--- 30 MB --->
<cfset variables.MAX_BYTES_FOR_HASH_IN_MEMORY = 3145728><!--- 3 MB --->
<cfset variables.MAX_BYTES_FOR_MD5SUM = 314572800><!--- 300 MB --->
<cfset variables.BAD_LINK_MESSAGE = 'MEDIA_URI is invalid <span class="text-danger">(bad link)</span>'>
<!--- Responses from sites that refuse automated requests (e.g. bot protection) rather than reporting a missing file:
	such a link may well work in a browser, so it is noted for the user to check but does not stop the load. --->
<cfset variables.UNCHECKABLE_LINK_STATUS_CODES = "401,403,405,429">
<!--- seconds to wait for a remote site to answer the HEAD request of a link check --->
<cfset variables.LINK_CHECK_TIMEOUT_SECONDS = 5>
<!--- cfhttp reports a request that got no answer in time as 408 --->
<cfset variables.TIMED_OUT_LINK_STATUS_CODE = "408">
<!--- a site answering 429 is limiting how often it is asked (e.g. a firewall's rate limit): later link checks to that
	host wait first, starting at LINK_CHECK_FIRST_WAIT_MS and doubling, or as long as the site's Retry-After asks, up to
	LINK_CHECK_MAX_WAIT_MS, and the refused row is asked once more after the wait; each answered request shortens the wait by a
	tenth, until below LINK_CHECK_MIN_WAIT_MS it is dropped --->
<cfset variables.RATE_LIMITED_LINK_STATUS_CODE = "429">
<cfset variables.LINK_CHECK_FIRST_WAIT_MS = 1000>
<cfset variables.LINK_CHECK_MAX_WAIT_MS = 10000>
<cfset variables.LINK_CHECK_MIN_WAIT_MS = 100>
<!--- start of the warning for a link a site refused to let the bulkloader check; the page links MEDIA_URI in these rows --->
<cfset variables.UNCHECKED_LINK_WARNING = "MEDIA_URI could not be checked">
<!--- start of the warning for an image on this server whose height and width could not be read --->
<cfset variables.UNREAD_DIMENSIONS_WARNING = "HEIGHT and WIDTH could not be read from the file">
<cfset variables.HIGH_CHARACTER_EXAMPLE_LIMIT = 6>

<!--- getBulkloadConfig returns the fields of the bulkloader sheet, for the page.
	@return struct with fieldlist, fieldTypes, requiredfieldlist, NUMBER_OF_LABEL_VALUE_PAIRS, NUMBER_OF_RELATIONSHIP_PAIRS,
		DEFAULT_MEDIA_LICENSE_ID, DEFAULT_MASK_MEDIA, BATCH_SECONDS, LOAD_ROWS_PER_TRANSACTION, UNCHECKED_LINK_WARNING
		and UNREAD_DIMENSIONS_WARNING.
--->
<cffunction name="getBulkloadConfig" access="public" returntype="struct">
	<cfset var config = StructNew()>
	<cfset config["fieldlist"] = variables.fieldlist>
	<cfset config["fieldTypes"] = variables.fieldTypes>
	<cfset config["requiredfieldlist"] = variables.requiredfieldlist>
	<cfset config["NUMBER_OF_LABEL_VALUE_PAIRS"] = variables.NUMBER_OF_LABEL_VALUE_PAIRS>
	<cfset config["NUMBER_OF_RELATIONSHIP_PAIRS"] = variables.NUMBER_OF_RELATIONSHIP_PAIRS>
	<cfset config["DEFAULT_MEDIA_LICENSE_ID"] = variables.DEFAULT_MEDIA_LICENSE_ID>
	<cfset config["DEFAULT_MASK_MEDIA"] = variables.DEFAULT_MASK_MEDIA>
	<cfset config["BATCH_SECONDS"] = variables.BATCH_SECONDS>
	<cfset config["LOAD_ROWS_PER_TRANSACTION"] = variables.LOAD_ROWS_PER_TRANSACTION>
	<cfset config["UNCHECKED_LINK_WARNING"] = variables.UNCHECKED_LINK_WARNING>
	<cfset config["UNREAD_DIMENSIONS_WARNING"] = variables.UNREAD_DIMENSIONS_WARNING>
	<cfreturn config>
</cffunction>

<!--- headerProblems finds the column headers of an uploaded file that are probably misspelled or missing: headers
	that are not columns of the bulkloader (their values are ignored, so a misspelled header loses its column), and
	the other half of a relationship or label pair of which the file has only one half.  Required columns missing
	from the file are refused earlier, by checkRequiredFields in csv.cfc.
	@param foundHeaders comma separated list of the headers in the file.
	@return struct with unrecognized (array of the file's headers that are not bulkloader columns, other than
		STATUS and WARNING), missing (array of the bulkloader columns missing from a pair the file has half of), and
		downloadedColumns (array of the STATUS and WARNING columns of a file downloaded from the validation step that the
		file has).
--->
<cffunction name="headerProblems" access="public" returntype="struct">
	<cfargument name="foundHeaders" type="string" required="yes">
	<cfset var problems = StructNew()>
	<cfset var found = ArrayNew(1)>
	<cfset var header = "">
	<cfset var pairs = ArrayNew(1)>
	<cfset var pair = "">
	<cfset var hasFirst = false>
	<cfset var hasSecond = false>
	<cfset var i = 0>
	<cfset problems["unrecognized"] = ArrayNew(1)>
	<cfset problems["missing"] = ArrayNew(1)>
	<cfset problems["downloadedColumns"] = ArrayNew(1)>
	<cfloop list="#arguments.foundHeaders#" index="header">
		<cfset header = ucase(trim(header))>
		<cfif len(header) GT 0>
			<cfset ArrayAppend(found, header)>
			<cfif header EQ "STATUS" OR header EQ "WARNING">
				<!--- the first columns of the problems download, see action=dumpProblems in BulkloadMedia.cfm --->
				<cfset ArrayAppend(problems.downloadedColumns, header)>
			<cfelseif ListFindNoCase(variables.fieldlist, header) EQ 0>
				<cfset ArrayAppend(problems.unrecognized, header)>
			</cfif>
		</cfif>
	</cfloop>
	<cfloop from="1" to="#variables.NUMBER_OF_RELATIONSHIP_PAIRS#" index="i">
		<cfset ArrayAppend(pairs, ["MEDIA_RELATIONSHIP_#i#", "MEDIA_RELATED_TO_#i#"])>
	</cfloop>
	<cfloop from="1" to="#variables.NUMBER_OF_LABEL_VALUE_PAIRS#" index="i">
		<cfset ArrayAppend(pairs, ["MEDIA_LABEL_#i#", "LABEL_VALUE_#i#"])>
	</cfloop>
	<cfloop array="#pairs#" index="pair">
		<cfset hasFirst = ArrayFind(found, pair[1]) GT 0>
		<cfset hasSecond = ArrayFind(found, pair[2]) GT 0>
		<cfif hasFirst AND NOT hasSecond>
			<cfset ArrayAppend(problems.missing, pair[2])>
		<cfelseif hasSecond AND NOT hasFirst>
			<cfset ArrayAppend(problems.missing, pair[1])>
		</cfif>
	</cfloop>
	<cfreturn problems>
</cffunction>

<!--- headerWarningHtml builds the message asking the user to fix the column headers found by headerProblems,
	shown below the column table when the file is read.  STATUS and WARNING columns are explained as expected in a
	reloaded problems download rather than listed with the headers that may be misspelled.
	@param foundHeaders comma separated list of the headers in the file.
	@param extraClass classes to add to the message box, e.g. for its margins.
	@return html of a warning box, or an empty string if no header needs fixing.
--->
<cffunction name="headerWarningHtml" access="public" returntype="string" output="false">
	<cfargument name="foundHeaders" type="string" required="yes">
	<cfargument name="extraClass" type="string" required="no" default="">
	<cfset var problems = headerProblems(arguments.foundHeaders)>
	<cfset var warningHtml = "">
	<cfset var unrecognizedCount = ArrayLen(problems.unrecognized)>
	<cfset var headerPlural = "s">
	<cfset var headerVerb = "are">
	<cfset var unrecognizedHeader = "">
	<cfif unrecognizedCount EQ 0 AND ArrayLen(problems.missing) EQ 0 AND ArrayLen(problems.downloadedColumns) EQ 0>
		<cfreturn "">
	</cfif>
	<cfif unrecognizedCount EQ 1>
		<cfset headerPlural = "">
		<cfset headerVerb = "is">
	</cfif>
	<cfsavecontent variable="warningHtml">
		<cfoutput>
			<div class="alert alert-warning #encodeForHtmlAttribute(arguments.extraClass)#" role="alert">
				<cfif ArrayLen(problems.downloadedColumns) EQ 1>
					<p class="mb-2"><strong>Warning:</strong> The file has a #problems.downloadedColumns[1]# column. This is expected if you are reloading a file downloaded from the validation step: the values under #problems.downloadedColumns[1]# are ignored and every row is checked again. If you added a #problems.downloadedColumns[1]# column yourself, its values will not be loaded.</p>
				<cfelseif ArrayLen(problems.downloadedColumns) GT 1>
					<p class="mb-2"><strong>Warning:</strong> The file has STATUS and WARNING columns. This is expected if you are reloading a file downloaded from the validation step: the values under them are ignored and every row is checked again. If you added these columns yourself, their values will not be loaded.</p>
				</cfif>
				<!--- with only the STATUS and WARNING columns there is nothing for the user to fix --->
				<cfif unrecognizedCount GT 0 OR ArrayLen(problems.missing) GT 0>
					<!--- the short list of the additional headers first, as it is quick to take in, then what to do about them --->
					<cfif unrecognizedCount GT 0>
						<p class="mb-1"><strong>Warning:</strong> Found #unrecognizedCount# additional column header#headerPlural# in the CSV that #headerVerb# not in the list of expected headers:</p>
						<ul class="mb-2">
							<cfloop array="#problems.unrecognized#" index="unrecognizedHeader">
								<li>#encodeForHtml(unrecognizedHeader)#</li>
							</cfloop>
						</ul>
					</cfif>
					<p class="font-weight-bold mb-1">Check the column headers of your file.</p>
					<ul class="mb-1">
						<cfif unrecognizedCount GT 0>
							<li>The values under the header#headerPlural# above were ignored. If one of these is a misspelling of a column in the template, correct it.</li>
						</cfif>
						<cfif ArrayLen(problems.missing) GT 0>
							<li>Missing: #encodeForHtml(ArrayToList(problems.missing, ", "))#. The file has the other column of each pair; add the missing column, or correct the spelling of the header meant for it.</li>
						</cfif>
					</ul>
					<!--- bold, not larger: it is what the user is to do, but text size on the page is kept for headings --->
					<p class="mb-0 font-weight-bold">Fix the headers and <a href="/tools/BulkloadMedia.cfm">upload the file again</a>; otherwise those values will not be loaded.</p>
				</cfif>
			</div>
		</cfoutput>
	</cfsavecontent>
	<cfreturn warningHtml>
</cffunction>

<!--- newBulkloadState returns the progress record the page keeps in session.bulkloadMedia for an upload.
	@param stagingFile path of the copy of the uploaded file on the server.
	@param format csv format chosen by the user.
	@param characterSet character set chosen by the user.
	@param foundHeaders list of column headers found in the file.
	@param headerCount number of columns in the header line.
	@param totalRows number of data rows in the file.
	@return struct.
--->
<cffunction name="newBulkloadState" access="public" returntype="struct">
	<cfargument name="stagingFile" type="string" required="yes">
	<cfargument name="format" type="string" required="yes">
	<cfargument name="characterSet" type="string" required="yes">
	<cfargument name="foundHeaders" type="string" required="yes">
	<cfargument name="headerCount" type="numeric" required="yes">
	<cfargument name="totalRows" type="numeric" required="yes">
	<cfset var state = StructNew()>
	<cfset state.stagingFile = arguments.stagingFile>
	<cfset state.format = arguments.format>
	<cfset state.characterSet = arguments.characterSet>
	<cfset state.foundHeaders = arguments.foundHeaders>
	<!--- counted from the file, as a list of headers drops empty ones --->
	<cfset state.headerCount = arguments.headerCount>
	<cfset state.totalRows = arguments.totalRows>
	<!--- the next data row of the file to read, counting from 1 after the header --->
	<cfset state.nextRecord = 1>
	<cfset state.staged = 0>
	<!--- rows with no values (e.g. a line of only commas from blank spreadsheet rows), not loaded --->
	<cfset state.skipped = 0>
	<cfset state.highCharacterExamples = ArrayNew(1)>
	<cfset state.stagingComplete = false>
	<cfset state.tableChecked = false>
	<cfset state.lastValidatedKey = 0>
	<cfset state.validated = 0>
	<cfset state.validationComplete = false>
	<!--- milliseconds to wait before each link check, by host, for hosts that have answered 429 --->
	<cfset state.linkHostWaits = StructNew()>
	<cfset state.loaded = 0>
	<cfreturn state>
</cffunction>

<!--- stagingFilePath returns where the page keeps the current user's uploaded file between batches.
	@return path in the server's temporary directory.
--->
<cffunction name="stagingFilePath" access="public" returntype="string">
	<cfreturn getTempDirectory() & "bulkloadMedia_" & hash(session.username, "SHA-256") & ".csv">
</cffunction>

<!--- stageRows reads the next batch of rows from the uploaded file into cf_temp_media.
	@return json: status, processed (rows read so far), total (rows in the file); when done, highCharacterExamples;
		on an error in a row, message, row, header and values.
--->
<cffunction name="stageRows" access="remote" returntype="any" returnformat="plain">
	<cfsetting requesttimeout="#variables.REQUEST_TIMEOUT_SECONDS#">
	<cfset var result = StructNew()>
	<cfset var lockObtained = false>
	<cftry>
		<cfset requireManageMedia()>
		<cflock name="#batchLockName()#" type="exclusive" timeout="1" throwontimeout="no">
			<cfset lockObtained = true>
			<cfset result = stageRowsLocked()>
		</cflock>
		<cfif NOT lockObtained>
			<cfset result = busyResponse()>
		</cfif>
		<cfreturn serializeJSON(result)>
	<cfcatch>
		<cfset var error_message = cfcatchToErrorMessage(cfcatch)>
		<cfset var function_called = "#GetFunctionCalledName()#">
		<cfscript>reportError(function_called="#function_called#",error_message="#error_message#");</cfscript>
		<cfabort>
	</cfcatch>
	</cftry>
</cffunction>

<!--- validateTable starts checking the rows in cf_temp_media: it clears earlier results and runs the checks
	that apply to all rows at once, before validateRows checks each row.
	@return json: status (done or error), processed (0), total (rows to check).
--->
<cffunction name="validateTable" access="remote" returntype="any" returnformat="plain">
	<cfsetting requesttimeout="#variables.REQUEST_TIMEOUT_SECONDS#">
	<cfset var result = StructNew()>
	<cfset var lockObtained = false>
	<cftry>
		<cfset requireManageMedia()>
		<cflock name="#batchLockName()#" type="exclusive" timeout="1" throwontimeout="no">
			<cfset lockObtained = true>
			<cfset result = validateTableLocked()>
		</cflock>
		<cfif NOT lockObtained>
			<cfset result = busyResponse()>
		</cfif>
		<cfreturn serializeJSON(result)>
	<cfcatch>
		<cfset var error_message = cfcatchToErrorMessage(cfcatch)>
		<cfset var function_called = "#GetFunctionCalledName()#">
		<cfscript>reportError(function_called="#function_called#",error_message="#error_message#");</cfscript>
		<cfabort>
	</cfcatch>
	</cftry>
</cffunction>

<!--- validateRows checks the next batch of rows in cf_temp_media, after validateTable.
	@return json: status, processed (rows checked so far), total; when done, problems (rows with a problem).
--->
<cffunction name="validateRows" access="remote" returntype="any" returnformat="plain">
	<cfsetting requesttimeout="#variables.REQUEST_TIMEOUT_SECONDS#">
	<cfset var result = StructNew()>
	<cfset var lockObtained = false>
	<cftry>
		<cfset requireManageMedia()>
		<cflock name="#batchLockName()#" type="exclusive" timeout="1" throwontimeout="no">
			<cfset lockObtained = true>
			<cfset result = validateRowsLocked()>
		</cflock>
		<cfif NOT lockObtained>
			<cfset result = busyResponse()>
		</cfif>
		<cfreturn serializeJSON(result)>
	<cfcatch>
		<cfset var error_message = cfcatchToErrorMessage(cfcatch)>
		<cfset var function_called = "#GetFunctionCalledName()#">
		<cfscript>reportError(function_called="#function_called#",error_message="#error_message#");</cfscript>
		<cfabort>
	</cfcatch>
	</cftry>
</cffunction>

<!--- loadRows loads the next batch of checked rows from cf_temp_media into media, media_relations and media_labels.
	Each group of LOAD_ROWS_PER_TRANSACTION rows is loaded in one transaction and removed from cf_temp_media, so rows
	loaded by earlier batches stay loaded if a later row fails, and a run can be continued.
	@return json: status, processed (rows loaded so far), total, loaded (media_id, subject and description of each
		row loaded in this batch); on an error, message and media_uri of the row that failed.
--->
<cffunction name="loadRows" access="remote" returntype="any" returnformat="plain">
	<cfsetting requesttimeout="#variables.REQUEST_TIMEOUT_SECONDS#">
	<cfset var result = StructNew()>
	<cfset var lockObtained = false>
	<cftry>
		<cfset requireManageMedia()>
		<cflock name="#batchLockName()#" type="exclusive" timeout="1" throwontimeout="no">
			<cfset lockObtained = true>
			<cfset result = loadRowsLocked()>
		</cflock>
		<cfif NOT lockObtained>
			<cfset result = busyResponse()>
		</cfif>
		<cfreturn serializeJSON(result)>
	<cfcatch>
		<cfset var error_message = cfcatchToErrorMessage(cfcatch)>
		<cfset var function_called = "#GetFunctionCalledName()#">
		<cfscript>reportError(function_called="#function_called#",error_message="#error_message#");</cfscript>
		<cfabort>
	</cfcatch>
	</cftry>
</cffunction>

<!--- ********************************************************************************************** --->
<!--- Batch work, run while holding the user's batch lock. --->

<!--- stageRowsLocked reads rows of the uploaded file into cf_temp_media for about BATCH_SECONDS, from the row
	after the last one read, see stageRows.
	@return struct, see progressResponse.
--->
<cffunction name="stageRowsLocked" access="private" returntype="struct">
	<cfset var state = "">
	<cfset var result = "">
	<cfset var startTick = getTickCount()>
	<cfset var parser = "">
	<cfset var iterator = "">
	<cfset var headerArray = "">
	<cfset var fieldArray = listToArray(ucase(variables.fieldlist))>
	<cfset var typeArray = listToArray(variables.fieldTypes)>
	<cfset var fieldPositions = ArrayNew(1)>
	<cfset var rowData = "">
	<cfset var rowNumber = 0>
	<cfset var cellValues = "">
	<cfset var preparedValues = "">
	<cfset var cellValue = "">
	<cfset var columnsCountInRow = 0>
	<cfset var errorSummary = "">
	<cfset var tooLong = "">
	<cfset var oracleErrors = "">
	<cfset var errorExplained = false>
	<cfset var moreRows = false>
	<cfset var col = 0>
	<cfset var i = 0>
	<cfset var insertRow = "">
	<cfset var insertRow_result = "">
	<cfset var notNumber = "">

	<cfif NOT isDefined("session.bulkloadMedia") OR NOT structKeyExists(session.bulkloadMedia, "stagingFile")>
		<cfreturn errorResponse("No upload is in progress. Upload the file again.")>
	</cfif>
	<cfset state = session.bulkloadMedia>
	<cfif NOT structKeyExists(state, "skipped")>
		<!--- an upload begun before rows with no values were skipped --->
		<cfset state.skipped = 0>
	</cfif>
	<cfif state.stagingComplete>
		<cfreturn stagingDoneResponse(state)>
	</cfif>
	<cfif NOT fileExists(state.stagingFile)>
		<cfreturn errorResponse("The uploaded file is no longer on the server. Upload the file again.")>
	</cfif>

	<!--- columns are matched by position, as csvFormat.withHeader() can not be called from ColdFusion --->
	<cfset headerArray = listToArray(ucase(state.foundHeaders), ",", true)>
	<cfloop from="1" to="#ArrayLen(fieldArray)#" index="col">
		<cfset ArrayAppend(fieldPositions, ArrayFind(headerArray, fieldArray[col]))>
	</cfloop>

	<cfset parser = openCsvParser(state.stagingFile, state.format, state.characterSet)>
	<cftry>
		<cfset iterator = parser.iterator()>
		<!--- skip the header line and the rows read by earlier batches --->
		<cfloop from="1" to="#state.nextRecord#" index="i">
			<cfif iterator.hasNext()>
				<cfset iterator.next()>
			</cfif>
		</cfloop>
		<cfloop condition="iterator.hasNext() AND getTickCount() - startTick LT variables.BATCH_SECONDS * 1000">
			<cfset rowData = iterator.next()>
			<cfset rowNumber = state.nextRecord>
			<cfset columnsCountInRow = rowData.size()>
			<cfset cellValues = ArrayNew(1)>
			<cfloop index="i" from="0" to="#columnsCountInRow - 1#">
				<!--- reading cells from the record rather than splitting the line allows commas inside cells --->
				<cfset cellValue = "#rowData.get(JavaCast("int",i))#">
				<cfset ArrayAppend(cellValues, cellValue)>
				<cfif ArrayLen(state.highCharacterExamples) LT variables.HIGH_CHARACTER_EXAMPLE_LIMIT AND REFind("[^\x00-\x7F]", cellValue) GT 0>
					<cfset ArrayAppend(state.highCharacterExamples, cellValue)>
				</cfif>
			</cfloop>
			<!--- a row with no values, such as a line of only commas that a spreadsheet writes for blank rows, is skipped
				rather than loaded as a row failing every required field --->
			<cfif len(trim(ArrayToList(cellValues, ""))) EQ 0>
				<cfset state.nextRecord = state.nextRecord + 1>
				<cfset state.skipped = state.skipped + 1>
				<cfcontinue>
			</cfif>
			<cfif columnsCountInRow NEQ state.headerCount>
				<cfset result = rowErrorResponse(state, rowNumber, cellValues, "Row #rowNumber# contains #columnsCountInRow# columns, but #state.headerCount# are expected from the headers.")>
				<cfbreak>
			</cfif>
			<!--- prepared before the query, as ColdFusion doubles single quotes in strings evaluated inside cfquery --->
			<cfset preparedValues = ArrayNew(1)>
			<cfloop from="1" to="#ArrayLen(fieldArray)#" index="col">
				<cfset cellValue = "">
				<cfif fieldPositions[col] GT 0>
					<cfset cellValue = trim(cellValues[fieldPositions[col]])>
					<cfset cellValue = REReplace(cellValue, "^'+", "")>
					<cfset cellValue = REReplace(cellValue, "'+$", "")>
				</cfif>
				<cfset ArrayAppend(preparedValues, cellValue)>
			</cfloop>
			<!--- ColdFusion binds yes, no, true and false to a number as 1 or 0, so a word would pass for a value --->
			<cfset notNumber = "">
			<cfloop from="1" to="#ArrayLen(fieldArray)#" index="col">
				<cfif typeArray[col] EQ "CF_SQL_DECIMAL" AND len(preparedValues[col]) GT 0 AND REFind("^[0-9]+$", preparedValues[col]) EQ 0>
					<cfset notNumber = listAppend(notNumber, "#fieldArray[col]# [#preparedValues[col]#]", ";")>
				</cfif>
			</cfloop>
			<cfif len(notNumber) GT 0>
				<cfset result = rowErrorResponse(state, rowNumber, cellValues, "Error inserting data from row #rowNumber#. MASK_MEDIA must be 1, 0 or blank and MEDIA_LICENSE_ID must be a number or blank: #replace(notNumber, ";", "; ", "all")#.")>
				<cfbreak>
			</cfif>
			<cftry>
				<cfquery name="insertRow" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="insertRow_result">
					INSERT INTO cf_temp_media
						(#variables.fieldlist#,username)
					VALUES (
						<cfloop from="1" to="#ArrayLen(fieldArray)#" index="col">
							<cfif len(preparedValues[col]) EQ 0>
								NULL,
							<cfelse>
								<cfqueryparam cfsqltype="#typeArray[col]#" value="#preparedValues[col]#">,
							</cfif>
						</cfloop>
						<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
					)
				</cfquery>
			<cfcatch>
				<cfset errorSummary = "">
				<!--- explained errors are given in the user's terms, without ColdFusion's or the driver's own message --->
				<cfset errorExplained = false>
				<cfif cfcatch.message CONTAINS "invalid date or time string">
					<!--- MADE_DATE is the only column read in as a date --->
					<cfset errorSummary = "MADE_DATE [#preparedValues[ArrayFind(fieldArray, 'MADE_DATE')]#] is not a valid date, format must be yyyy-mm-dd.">
					<cfset errorExplained = true>
				<cfelseif cfcatch.message CONTAINS "CFSQLTYPE CF_SQL_DECIMAL">
					<cfset errorSummary = "MASK_MEDIA must be a number or blank and MEDIA_LICENSE_ID must be a number. ">
				<cfelse>
					<!--- a database error's message is only "Error Executing Database Query."; the cause is in the detail --->
					<cfset tooLong = REFind('ORA-12899: value too large for column "[^"]*"\."[^"]*"\."([^"]+)" \(actual: ([0-9]+), maximum: ([0-9]+)\)', cfcatch.detail, 1, true)>
					<cfif tooLong.pos[1] GT 0>
						<cfset errorSummary = "#mid(cfcatch.detail, tooLong.pos[2], tooLong.len[2])# is too long: #mid(cfcatch.detail, tooLong.pos[3], tooLong.len[3])# characters, at most #mid(cfcatch.detail, tooLong.pos[4], tooLong.len[4])# are allowed.">
						<cfset errorExplained = true>
					<cfelse>
						<cfset oracleErrors = REMatch("ORA-[0-9]+:[^\r\n]*", cfcatch.detail)>
						<cfif ArrayLen(oracleErrors) GT 0>
							<cfset errorSummary = oracleErrors[1] & " ">
						</cfif>
					</cfif>
				</cfif>
				<cfif errorExplained>
					<cfset result = rowErrorResponse(state, rowNumber, cellValues, "Error inserting data from row #rowNumber#. #errorSummary#")>
				<cfelse>
					<cfset result = rowErrorResponse(state, rowNumber, cellValues, "Error inserting data from row #rowNumber#. #errorSummary##cfcatch.message#")>
				</cfif>
				<cfbreak>
			</cfcatch>
			</cftry>
			<cfset state.nextRecord = state.nextRecord + 1>
			<cfset state.staged = state.staged + 1>
		</cfloop>
		<cfset moreRows = iterator.hasNext()>
	<cfcatch>
		<cfset parser.close()>
		<cfrethrow>
	</cfcatch>
	</cftry>
	<cfset parser.close()>

	<cfif isStruct(result)>
		<cfreturn result>
	</cfif>
	<cfif moreRows>
		<!--- progress counts rows read from the file, skipped ones included, so it reaches the file's total --->
		<cfreturn progressResponse("continue", state.nextRecord - 1, state.totalRows)>
	</cfif>
	<cfset state.stagingComplete = true>
	<cfset fileDelete(state.stagingFile)>
	<cfreturn stagingDoneResponse(state)>
</cffunction>

<!--- validateTableLocked runs the checks that update all of the user's rows in cf_temp_media at once, see validateTable.
	@return struct, see progressResponse, with total the number of rows to check one by one.
--->
<cffunction name="validateTableLocked" access="private" returntype="struct">
	<cfset var state = "">
	<cfset var countRows = "">
	<cfset var idx = 0>
	<cfset var relNo = 0>
	<cfset var column = "">
	<cfset var requiredField = "">
	<cfset var columnsToCheckLength = "">
	<cfset var labelColumn = "">
	<cfset var labelValueColumn = "">
	<cfset var clearStatus = "">
	<cfset var clearStatus_result = "">
	<cfset var setCreatedBy = "">
	<cfset var setCreatedBy_result = "">
	<cfset var fixURIs = "">
	<cfset var fixURIs_result = "">
	<cfset var checkRequired = "">
	<cfset var checkRequired_result = "">
	<cfset var checkRelationshipPair = "">
	<cfset var checkRelationshipPair_result = "">
	<cfset var checkRelationshipType = "">
	<cfset var checkRelationshipType_result = "">
	<cfset var lenCheck = "">
	<cfset var lenCheck_result = "">
	<cfset var errorSpacesInName = "">
	<cfset var errorSpacesInName_result = "">
	<cfset var warningMessageMediaType = "">
	<cfset var warningMessageMediaType_result = "">
	<cfset var warningMessageMimeType = "">
	<cfset var warningMessageMimeType_result = "">
	<cfset var warningMessageLicense = "">
	<cfset var warningMessageLicense_result = "">
	<cfset var warningMessageMask = "">
	<cfset var warningMessageMask_result = "">
	<cfset var checkLabelType = "">
	<cfset var checkLabelType_result = "">
	<cfset var checkLabelValueMissing = "">
	<cfset var checkLabelValueMissing_result = "">
	<cfset var checkLabelDuplicatesRequired = "">
	<cfset var checkLabelDuplicatesRequired_result = "">
	<cfset var mediaExists = "">
	<cfset var mediaExists_result = "">
	<cfset var mediaDups = "">
	<cfset var mediaDups_result = "">
	<cfset var countRows_result = "">

	<cfif isDefined("session.bulkloadMedia")>
		<cfset state = session.bulkloadMedia>
		<cfif NOT state.stagingComplete>
			<cfreturn errorResponse("The uploaded file has not been read completely. Upload the file again.")>
		</cfif>
	<cfelse>
		<!--- the session no longer holds the upload (e.g. it expired); check whatever rows the user has --->
		<cfset session.bulkloadMedia = newBulkloadState("", "", "", "", 0, 0)>
		<cfset state = session.bulkloadMedia>
		<cfset state.stagingComplete = true>
	</cfif>
	<!--- an interrupted check (e.g. the page was reloaded) carries on from the last row checked rather than starting over;
		a finished check is run again from the start, so rows fixed in the database are checked again --->
	<cfif state.tableChecked AND NOT state.validationComplete>
		<cfreturn progressResponse("done", state.validated, state.validateTotal)>
	</cfif>
	<cfset state.tableChecked = false>
	<cfset state.lastValidatedKey = 0>
	<cfset state.validated = 0>
	<cfset state.validationComplete = false>
	<cfset state.linkHostWaits = StructNew()>

	<!--- start from no messages, so checking again does not repeat them --->
	<cfquery name="clearStatus" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="clearStatus_result">
		UPDATE cf_temp_media
		SET status = NULL,
			warning = NULL
		WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>

	<!--- Set a created by agent from the current user, used as metadata in relationships, not as the 'created by agent' relationship --->
	<cfquery name="setCreatedBy" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="setCreatedBy_result">
		UPDATE cf_temp_media
		SET created_by_agent_id = (
			SELECT agent_id
			FROM agent_name
			WHERE agent_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				AND agent_name_type = 'login'
		)
		WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>

	<!--- Correct any http://mczbase.mcz URIs to https://mczbase.mcz --->
	<cfquery name="fixURIs" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="fixURIs_result">
		UPDATE cf_temp_media
		SET media_uri = regexp_replace(media_uri, '^http://mczbase.mcz.harvard.edu', 'https://mczbase.mcz.harvard.edu')
		WHERE media_uri LIKE 'http://mczbase.mcz.harvard.edu%'
			AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>

	<!--- Required fields missing --->
	<cfloop list="#variables.requiredfieldlist#" index="requiredField">
		<cfquery name="checkRequired" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="checkRequired_result">
			UPDATE cf_temp_media
			SET status = concat(nvl2(status, status || '; ', ''), <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#requiredField# is missing">)
			WHERE #requiredField# IS NULL
				AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
		</cfquery>
	</cfloop>
	<cfloop from="1" to="#variables.NUMBER_OF_RELATIONSHIP_PAIRS#" index="relNo">
		<cfquery name="checkRelationshipPair" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="checkRelationshipPair_result">
			UPDATE cf_temp_media
			SET status = concat(nvl2(status, status || '; ', ''), <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="Both media_relationship_#relNo# and media_related_to_#relNo# must contain values.">)
			WHERE
				(
					(media_relationship_#relNo# IS NULL AND media_related_to_#relNo# IS NOT NULL)
					OR
					(media_relationship_#relNo# IS NOT NULL AND media_related_to_#relNo# IS NULL)
				)
				AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
		</cfquery>
		<cfquery name="checkRelationshipType" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="checkRelationshipType_result">
			UPDATE cf_temp_media
			SET status = concat(nvl2(status, status || '; ', ''), <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="MEDIA_RELATIONSHIP_#relNo# is invalid check <a href=""/vocabularies/ControlledVocabulary.cfm?table=CTMEDIA_RELATIONSHIP"">controlled vocabulary</a>">)
			WHERE media_relationship_#relNo# IS NOT NULL
				AND media_relationship_#relNo# NOT IN (SELECT media_relationship FROM ctmedia_relationship)
				AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
		</cfquery>
	</cfloop>

	<!--- Flag values of fewer than three characters, likely stray marks in the sheet --->
	<cfset columnsToCheckLength = ["subject","description","media_uri","MIME_TYPE","MEDIA_TYPE","PREVIEW_URI","MEDIA_LABEL_1","LABEL_VALUE_1","MEDIA_LABEL_2","LABEL_VALUE_2","KEY","USERNAME"]>
	<cfloop from="1" to="#variables.NUMBER_OF_RELATIONSHIP_PAIRS#" index="relNo">
		<cfset ArrayAppend(columnsToCheckLength, "MEDIA_RELATIONSHIP_#relNo#")>
	</cfloop>
	<cfloop index="column" array="#columnsToCheckLength#">
		<cfquery name="lenCheck" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lenCheck_result">
			UPDATE cf_temp_media
			SET status = concat(nvl2(status, status || '; ', ''), <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="too few characters in #column#">)
			WHERE #column# IS NOT NULL
				AND LENGTH(#column#) < 3
				AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
		</cfquery>
	</cfloop>

	<!--- Filenames in specimen_images must not contain spaces --->
	<cfquery name="errorSpacesInName" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="errorSpacesInName_result">
		UPDATE cf_temp_media
		SET status = concat(nvl2(status, status || '; ', ''), 'Spaces are not allowed in MEDIA_URI for media in specimen_images directory, you must fix both the filename and this record.')
		WHERE media_uri LIKE '% %'
			AND media_uri LIKE '%mczbase.mcz.harvard.edu/specimen_images/%'
			AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>

	<!--- Values not in code tables --->
	<cfquery name="warningMessageMediaType" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="warningMessageMediaType_result">
		UPDATE cf_temp_media
		SET status = concat(nvl2(status, status || '; ', ''), 'MEDIA_TYPE invalid - see <a href="/vocabularies/ControlledVocabulary.cfm?table=CTMEDIA_TYPE">controlled vocabulary</a>')
		WHERE media_type NOT IN (SELECT media_type FROM ctmedia_type)
			AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>
	<cfquery name="warningMessageMimeType" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="warningMessageMimeType_result">
		UPDATE cf_temp_media
		SET status = concat(nvl2(status, status || '; ', ''), 'MIME_TYPE invalid - see <a href="/vocabularies/ControlledVocabulary.cfm?table=CTMIME_TYPE">controlled vocabulary</a>')
		WHERE mime_type NOT IN (SELECT mime_type FROM ctmime_type)
			AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>
	<cfquery name="warningMessageLicense" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="warningMessageLicense_result">
		UPDATE cf_temp_media
		SET status = concat(nvl2(status, status || '; ', ''), 'MEDIA_LICENSE_ID ' || media_license_id || ' invalid - see <a href="/vocabularies/ControlledVocabulary.cfm?table=CTMEDIA_LICENSE">controlled vocabulary</a>')
		WHERE media_license_id NOT IN (SELECT media_license_id FROM ctmedia_license)
			AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>
	<cfquery name="warningMessageMask" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="warningMessageMask_result">
		UPDATE cf_temp_media
		SET status = concat(nvl2(status, status || '; ', ''), 'MASK_MEDIA must = blank, 1 or 0')
		WHERE mask_media IS NOT NULL
			AND mask_media <> 0
			AND mask_media <> 1
			AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>

	<!--- Incomplete label:value pairs and labels not in the code table --->
	<cfloop from="1" to="#variables.NUMBER_OF_LABEL_VALUE_PAIRS#" index="idx">
		<cfset labelColumn = "media_label_#idx#">
		<cfset labelValueColumn = "label_value_#idx#">
		<cfquery name="checkLabelType" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="checkLabelType_result">
			UPDATE cf_temp_media
			SET status = concat(nvl2(status, status || '; ', ''), <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#labelColumn# is missing or does not match codetable">)
			WHERE (
					#labelColumn# NOT IN (SELECT media_label FROM ctmedia_label)
					OR
					(#labelValueColumn# IS NOT NULL AND #labelColumn# IS NULL)
				)
				AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
		</cfquery>
		<cfquery name="checkLabelValueMissing" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="checkLabelValueMissing_result">
			UPDATE cf_temp_media
			SET status = concat(nvl2(status, status || '; ', ''), <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#labelValueColumn# is missing!">)
			WHERE #labelColumn# IS NOT NULL
				AND #labelValueColumn# IS NULL
				AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
		</cfquery>
		<!--- the labels matched here are fixed, so the label written into the message is not user text --->
		<cfquery name="checkLabelDuplicatesRequired" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="checkLabelDuplicatesRequired_result">
			UPDATE cf_temp_media
			SET status = concat(nvl2(status, status || '; ', ''), #labelColumn# || <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value=" in media_label_#idx# duplicates a required column. ">)
			WHERE upper(#labelColumn#) IN ('DESCRIPTION','MADE DATE','SUBJECT')
				AND #labelValueColumn# IS NOT NULL
				AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
		</cfquery>
	</cfloop>

	<!--- Duplicated media records, within the set and between the set and existing media --->
	<cfquery name="mediaExists" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="mediaExists_result">
		UPDATE cf_temp_media
		SET status = concat(nvl2(status, status || '; ', ''), 'Media record for this media_uri already exists.')
		WHERE media_uri IN (SELECT media_uri FROM media)
			AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>
	<cfquery name="mediaDups" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="mediaDups_result">
		UPDATE cf_temp_media
		SET status = concat(nvl2(status, status || '; ', ''), 'Duplicate media_uri in this bulkload.')
		WHERE media_uri IN (
				SELECT media_uri
				FROM cf_temp_media
				WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				GROUP BY media_uri
				HAVING count(*) > 1
			)
			AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>

	<cfquery name="countRows" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="countRows_result">
		SELECT count(*) AS ct
		FROM cf_temp_media
		WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>
	<cfset state.validateTotal = countRows.ct>
	<cfset state.tableChecked = true>
	<cfreturn progressResponse("done", 0, countRows.ct)>
</cffunction>

<!--- validateRowsLocked checks rows of cf_temp_media one by one for about BATCH_SECONDS, from the row after the
	last one checked, see validateRows.
	@return struct, see progressResponse; when done, with problems the number of rows with a status.
--->
<cffunction name="validateRowsLocked" access="private" returntype="struct">
	<cfset var state = "">
	<cfset var startTick = getTickCount()>
	<cfset var getRows = "">
	<cfset var countProblems = "">
	<cfset var lookups = StructNew()>
	<cfset var rowCheck = "">
	<cfset var moreRows = true>
	<cfset var result = "">
	<cfset var relNo = 0>
	<cfset var lpi = 0>
	<cfset var getRows_result = "">
	<cfset var countProblems_result = "">

	<cfif NOT isDefined("session.bulkloadMedia") OR NOT session.bulkloadMedia.tableChecked>
		<cfreturn errorResponse("Checking has not been started. Open the validation step again.")>
	</cfif>
	<cfset state = session.bulkloadMedia>
	<cfset lookups.primaryKeys = StructNew()>
	<cfset lookups.tableNames = StructNew()>
	<cfif NOT structKeyExists(state, "linkHostWaits")>
		<cfset state.linkHostWaits = StructNew()>
	</cfif>
	<!--- the same struct as in the session, so a wait found in one batch is kept for the next --->
	<cfset lookups.linkHostWaits = state.linkHostWaits>

	<cfloop condition="moreRows AND getTickCount() - startTick LT variables.BATCH_SECONDS * 1000">
		<cfquery name="getRows" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getRows_result">
			SELECT *
			FROM (
				SELECT key, media_uri, media_type, made_date, status,
					<cfloop from="1" to="#variables.NUMBER_OF_RELATIONSHIP_PAIRS#" index="relNo">
						media_relationship_#relNo#, media_related_to_#relNo#,
					</cfloop>
					<cfloop from="1" to="#variables.NUMBER_OF_LABEL_VALUE_PAIRS#" index="lpi">
						media_label_#lpi#, label_value_#lpi#,
					</cfloop>
					username
				FROM cf_temp_media
				WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
					AND key > <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#state.lastValidatedKey#">
				ORDER BY key
			)
			WHERE ROWNUM <= <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.VALIDATE_FETCH_SIZE#">
		</cfquery>
		<cfif getRows.recordcount EQ 0>
			<cfset moreRows = false>
		</cfif>
		<cfloop query="getRows">
			<!--- a row that can not be checked is given the error as its status, so the run does not stop on it for good --->
			<cftry>
				<cfset rowCheck = checkRow(getRows, getRows.currentRow, lookups)>
			<cfcatch>
				<cfset rowCheck = StructNew()>
				<cfset rowCheck.messages = ["Unable to check this row: " & encodeForHtml(cfcatch.message)]>
				<cfset rowCheck.updates = ArrayNew(1)>
				<cfset rowCheck.notes = ArrayNew(1)>
			</cfcatch>
			</cftry>
			<cfset saveRowCheck(getRows.key, rowCheck)>
			<cfset state.lastValidatedKey = getRows.key>
			<cfset state.validated = state.validated + 1>
			<cfif getTickCount() - startTick GTE variables.BATCH_SECONDS * 1000>
				<cfbreak>
			</cfif>
		</cfloop>
	</cfloop>

	<cfif moreRows>
		<cfreturn progressResponse("continue", state.validated, state.validateTotal)>
	</cfif>
	<cfset state.validationComplete = true>
	<cfquery name="countProblems" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="countProblems_result">
		SELECT count(*) AS ct
		FROM cf_temp_media
		WHERE status IS NOT NULL
			AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>
	<cfset result = progressResponse("done", state.validated, state.validateTotal)>
	<cfset result["problems"] = countProblems.ct>
	<cfreturn result>
</cffunction>

<!--- loadRowsLocked loads rows of cf_temp_media into media for about BATCH_SECONDS, see loadRows.
	@return struct, see progressResponse, with loaded the media records created in this batch; on a failure,
		with media_uri of the row that failed.
--->
<cffunction name="loadRowsLocked" access="private" returntype="struct">
	<cfset var state = "">
	<cfset var startTick = getTickCount()>
	<cfset var countProblems = "">
	<cfset var countRemaining = "">
	<cfset var getAgent = "">
	<cfset var getRows = "">
	<cfset var deleteLoaded = "">
	<cfset var markProblem = "">
	<cfset var loadedThisBatch = ArrayNew(1)>
	<cfset var loadedInTransaction = "">
	<cfset var loadedKeys = "">
	<cfset var currentKey = "">
	<cfset var currentUri = "">
	<cfset var failure = "">
	<cfset var loadedRow = "">
	<cfset var result = "">
	<cfset var moreRows = true>
	<cfset var countProblems_result = "">
	<cfset var getAgent_result = "">
	<cfset var getRows_result = "">
	<cfset var deleteLoaded_result = "">
	<cfset var countRemaining_result = "">
	<cfset var markProblem_result = "">

	<cfif NOT isDefined("session.bulkloadMedia") OR NOT session.bulkloadMedia.validationComplete>
		<cfreturn errorResponse("The rows have not been checked since they were uploaded. Validate them before loading.")>
	</cfif>
	<cfset state = session.bulkloadMedia>
	<cfquery name="countProblems" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="countProblems_result">
		SELECT count(*) AS ct
		FROM cf_temp_media
		WHERE status IS NOT NULL
			AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>
	<cfif countProblems.ct GT 0>
		<cfreturn errorResponse("#countProblems.ct# rows have problems. Fix them and upload the file again.")>
	</cfif>
	<!--- the current user is recorded as the agent who created the relationships and labels --->
	<cfquery name="getAgent" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getAgent_result">
		SELECT agent_id
		FROM agent_name
		WHERE agent_name_type = 'login'
			AND agent_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>

	<cfloop condition="moreRows AND getTickCount() - startTick LT variables.BATCH_SECONDS * 1000">
		<!--- loaded rows are deleted, so the first rows left are the next to load --->
		<cfquery name="getRows" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getRows_result">
			SELECT *
			FROM (
				SELECT *
				FROM cf_temp_media
				WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				ORDER BY key
			)
			WHERE ROWNUM <= <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.LOAD_ROWS_PER_TRANSACTION#">
		</cfquery>
		<cfif getRows.recordcount EQ 0>
			<cfset moreRows = false>
			<cfbreak>
		</cfif>
		<cfset loadedInTransaction = ArrayNew(1)>
		<cfset loadedKeys = "">
		<cftransaction>
			<cftry>
				<cfloop query="getRows">
					<cfset currentKey = getRows.key>
					<cfset currentUri = getRows.media_uri>
					<cfset loadedRow = loadRow(getRows, getRows.currentRow, getAgent.agent_id)>
					<cfset ArrayAppend(loadedInTransaction, loadedRow)>
					<cfset loadedKeys = ListAppend(loadedKeys, getRows.key)>
				</cfloop>
				<!--- a failure from here on is not the fault of any one row --->
				<cfset currentKey = "">
				<cfset currentUri = "">
				<cfquery name="deleteLoaded" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="deleteLoaded_result">
					DELETE FROM cf_temp_media
					WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
						AND key IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#loadedKeys#" list="yes">)
				</cfquery>
				<cftransaction action="commit">
			<cfcatch>
				<cftransaction action="rollback">
				<cfset failure = StructNew()>
				<cfset failure.key = currentKey>
				<cfset failure.media_uri = currentUri>
				<cfset failure.message = describeLoadError(cfcatch)>
			</cfcatch>
			</cftry>
		</cftransaction>
		<cfif isStruct(failure)>
			<cfbreak>
		</cfif>
		<cfloop array="#loadedInTransaction#" index="loadedRow">
			<cfset ArrayAppend(loadedThisBatch, loadedRow)>
		</cfloop>
		<cfset state.loaded = state.loaded + ArrayLen(loadedInTransaction)>
	</cfloop>

	<cfquery name="countRemaining" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="countRemaining_result">
		SELECT count(*) AS ct
		FROM cf_temp_media
		WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>
	<cfif isStruct(failure)>
		<cfif len(failure.key) GT 0>
			<!--- record the problem on the row, outside the rolled back transaction, so the download of remaining rows shows it --->
			<cfquery name="markProblem" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="markProblem_result">
				UPDATE cf_temp_media
				SET status = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#left('Load failed: ' & encodeForHtml(failure.message), 4000)#">
				WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
					AND key = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#failure.key#">
			</cfquery>
		</cfif>
		<cfset result = errorResponse(failure.message)>
		<cfset result["media_uri"] = failure.media_uri>
	<cfelseif countRemaining.ct GT 0>
		<cfset result = progressResponse("continue", state.loaded, state.loaded + countRemaining.ct)>
	<cfelse>
		<cfset result = progressResponse("done", state.loaded, state.loaded)>
	</cfif>
	<cfset result["processed"] = state.loaded>
	<cfset result["total"] = state.loaded + countRemaining.ct>
	<cfset result["loaded"] = loadedThisBatch>
	<cfreturn result>
</cffunction>

<!--- ********************************************************************************************** --->
<!--- Checking one row. --->

<!--- checkRow runs the checks of one row of cf_temp_media that can not be made on all rows at once: the media
	file, the made date, the media's height, width and MD5 hash, and the records named in relationships.
	@param rows query of cf_temp_media rows.
	@param rowNumber the row of the query to check.
	@param lookups struct of values looked up once per batch (primaryKeys and tableNames, by table name).
	@return struct with messages (array of html messages; user values are encoded) and updates (array of
		structs of column, value and cfsqltype to save for the row).
--->
<cffunction name="checkRow" access="private" returntype="struct">
	<cfargument name="rows" type="query" required="yes">
	<cfargument name="rowNumber" type="numeric" required="yes">
	<cfargument name="lookups" type="struct" required="yes">

	<cfset var check = StructNew()>
	<cfset var mediaUri = arguments.rows.media_uri[arguments.rowNumber]>
	<cfset var madeDate = arguments.rows.made_date[arguments.rowNumber]>
	<cfset var localPath = localFilePath(mediaUri)>
	<cfset var localFileFound = false>
	<cfset var headResult = "">
	<cfset var linkHost = "">
	<cfset var linkAttempt = 0>
	<cfset var retryAfter = "">
	<cfset var hostWait = 0>
	<cfset var statusNumber = "">
	<cfset var formattedDate = "">
	<cfset var relationship = "">
	<cfset var relatedTo = "">
	<cfset var pairsSeen = StructNew()>
	<cfset var pairKey = "">
	<cfset var label = "">
	<cfset var labelValue = "">
	<cfset var userHeight = "">
	<cfset var userWidth = "">
	<cfset var dimensions = "">
	<cfset var height = "">
	<cfset var width = "">
	<cfset var md5hash = "">
	<cfset var resolved = "">
	<cfset var relNo = 0>
	<cfset var i = 0>

	<cfset check.messages = ArrayNew(1)>
	<cfset check.updates = ArrayNew(1)>
	<cfset check.notes = ArrayNew(1)>

	<!--- the media file must exist: a file on this server found on disk saves an http HEAD request for each row,
		which is what makes checking a large spreadsheet of local media slow --->
	<cfif len(localPath) GT 0 AND fileExists(localPath)>
		<cfset localFileFound = true>
	</cfif>
	<cfif len(mediaUri) GT 0 AND NOT localFileFound>
		<cftry>
			<cfset linkHost = lcase(createObject("java", "java.net.URI").init(JavaCast("string", mediaUri)).getHost())>
		<cfcatch>
			<cfset linkHost = "">
		</cfcatch>
		</cftry>
		<cfloop from="1" to="2" index="linkAttempt">
			<cfif len(linkHost) GT 0 AND structKeyExists(arguments.lookups.linkHostWaits, linkHost)>
				<cfset sleep(arguments.lookups.linkHostWaits[linkHost])>
			</cfif>
			<!--- redirects are followed, and the status of the page they end at is used --->
			<cfhttp url="#mediaUri#" method="HEAD" timeout="#variables.LINK_CHECK_TIMEOUT_SECONDS#" throwonerror="false" redirect="yes" result="headResult">
			<!--- e.g. "200 OK", "403 Forbidden"; not a number when there was no response (host not found, connection
				failed, timed out) --->
			<cfset statusNumber = listFirst(trim(headResult.statusCode), " ")>
			<cfif statusNumber NEQ variables.RATE_LIMITED_LINK_STATUS_CODE OR len(linkHost) EQ 0>
				<cfbreak>
			</cfif>
			<!--- asked too often: wait longer before every later request to this host --->
			<cfset hostWait = variables.LINK_CHECK_FIRST_WAIT_MS>
			<cfif structKeyExists(arguments.lookups.linkHostWaits, linkHost)>
				<cfset hostWait = arguments.lookups.linkHostWaits[linkHost] * 2>
			</cfif>
			<cfif isStruct(headResult.responseHeader) AND structKeyExists(headResult.responseHeader, "Retry-After")>
				<cfset retryAfter = trim(headResult.responseHeader["Retry-After"])>
				<cfif REFind("^[0-9]+$", retryAfter) AND retryAfter * 1000 GT hostWait>
					<cfset hostWait = retryAfter * 1000>
				</cfif>
			</cfif>
			<cfset arguments.lookups.linkHostWaits[linkHost] = Min(hostWait, variables.LINK_CHECK_MAX_WAIT_MS)>
		</cfloop>
		<!--- answered: ease the wait off, so it settles near the rate the site allows rather than staying at its longest --->
		<cfif statusNumber NEQ variables.RATE_LIMITED_LINK_STATUS_CODE AND len(linkHost) GT 0 AND structKeyExists(arguments.lookups.linkHostWaits, linkHost)>
			<cfset hostWait = Int(arguments.lookups.linkHostWaits[linkHost] * 0.9)>
			<cfif hostWait LT variables.LINK_CHECK_MIN_WAIT_MS>
				<cfset structDelete(arguments.lookups.linkHostWaits, linkHost)>
			<cfelse>
				<cfset arguments.lookups.linkHostWaits[linkHost] = hostWait>
			</cfif>
		</cfif>
		<cfif NOT isNumeric(statusNumber)>
			<cfset ArrayAppend(check.messages, variables.BAD_LINK_MESSAGE)>
		<cfelseif statusNumber EQ variables.TIMED_OUT_LINK_STATUS_CODE>
			<cfset ArrayAppend(check.messages, 'MEDIA_URI is invalid <span class="text-danger">(bad link, no response within #variables.LINK_CHECK_TIMEOUT_SECONDS# seconds)</span>')>
		<cfelseif ListFind(variables.UNCHECKABLE_LINK_STATUS_CODES, statusNumber) GT 0>
			<cfset ArrayAppend(check.notes, "#variables.UNCHECKED_LINK_WARNING#: the site refused the request (#statusNumber#). Check that the link works in a browser.")>
		<cfelseif statusNumber LT 200 OR statusNumber GE 400>
			<cfset ArrayAppend(check.messages, 'MEDIA_URI is invalid <span class="text-danger">(bad link, #statusNumber#)</span>')>
		</cfif>
	</cfif>

	<!--- the made date must be a date, saved as yyyy-mm-dd --->
	<cfif len(madeDate) GT 0>
		<cftry>
			<cfset formattedDate = DateFormat(madeDate, "yyyy-mm-dd")>
			<cfset ArrayAppend(check.updates, columnUpdate("made_date", formattedDate, "CF_SQL_VARCHAR"))>
		<cfcatch>
			<cfset ArrayAppend(check.messages, "made_date [#encodeForHtml(madeDate)#] not a valid date in the form yyyy-mm-dd.")>
		</cfcatch>
		</cftry>
	</cfif>

	<!--- the same relationship must not be asserted twice in the same row --->
	<cfloop from="1" to="#variables.NUMBER_OF_RELATIONSHIP_PAIRS#" index="relNo">
		<cfset relationship = arguments.rows["media_relationship_#relNo#"][arguments.rowNumber]>
		<cfset relatedTo = arguments.rows["media_related_to_#relNo#"][arguments.rowNumber]>
		<cfif len(relationship) GT 0 AND len(relatedTo) GT 0>
			<cfset pairKey = relationship & chr(31) & relatedTo>
			<cfif structKeyExists(pairsSeen, pairKey)>
				<cfset ArrayAppend(check.messages, "MEDIA_RELATIONSHIP_#relNo# : MEDIA_RELATED_TO_#relNo# is a duplicate relationship")>
			<cfelse>
				<cfset pairsSeen[pairKey] = true>
			</cfif>
		</cfif>
	</cfloop>

	<!--- height and width: found from the file if it is an image on this server, otherwise taken from the height and width labels --->
	<cfloop from="1" to="#variables.NUMBER_OF_LABEL_VALUE_PAIRS#" index="i">
		<cfset label = arguments.rows["media_label_#i#"][arguments.rowNumber]>
		<cfset labelValue = trim(arguments.rows["label_value_#i#"][arguments.rowNumber])>
		<cfif label EQ "height" AND len(labelValue) GT 0>
			<cfset userHeight = labelValue>
		</cfif>
		<cfif label EQ "width" AND len(labelValue) GT 0>
			<cfset userWidth = labelValue>
		</cfif>
	</cfloop>
	<cfif arguments.rows.media_type[arguments.rowNumber] EQ "image" AND localFileFound AND NOT (len(userHeight) GT 0 AND len(userWidth) GT 0)>
		<cfset dimensions = imageDimensions(localPath)>
		<cfset height = dimensions.height>
		<cfset width = dimensions.width>
		<cfif len(height) EQ 0 OR len(width) EQ 0>
			<cfset ArrayAppend(check.notes, "#variables.UNREAD_DIMENSIONS_WARNING#, which may not be an image the server can read. Add height and width labels if they should be recorded.")>
		</cfif>
	</cfif>
	<cfif len(height) EQ 0 OR len(width) EQ 0>
		<cfset height = userHeight>
		<cfset width = userWidth>
	</cfif>
	<cfif len(height) GT 0>
		<cfif isNumeric(height)>
			<cfset ArrayAppend(check.updates, columnUpdate("height", height, "CF_SQL_DECIMAL"))>
		<cfelse>
			<cfset ArrayAppend(check.messages, "The height label [#encodeForHtml(height)#] must be a number of pixels.")>
		</cfif>
	</cfif>
	<cfif len(width) GT 0>
		<cfif isNumeric(width)>
			<cfset ArrayAppend(check.updates, columnUpdate("width", width, "CF_SQL_DECIMAL"))>
		<cfelse>
			<cfset ArrayAppend(check.messages, "The width label [#encodeForHtml(width)#] must be a number of pixels.")>
		</cfif>
	</cfif>

	<!--- MD5 hash of files in specimen_images --->
	<cfif localFileFound AND left(mediaUri, len(variables.LOCAL_IMAGE_URI_PREFIX)) EQ variables.LOCAL_IMAGE_URI_PREFIX>
		<cfset md5hash = fileMD5(localPath)>
		<cfif len(md5hash) GT 0>
			<cfset ArrayAppend(check.updates, columnUpdate("md5hash", md5hash, "CF_SQL_VARCHAR"))>
		</cfif>
	</cfif>

	<!--- look up the records named in relationships, only for rows without other problems --->
	<cfif len(arguments.rows.status[arguments.rowNumber]) EQ 0 AND ArrayLen(check.messages) EQ 0>
		<cfloop from="1" to="#variables.NUMBER_OF_RELATIONSHIP_PAIRS#" index="relNo">
			<cfset relationship = arguments.rows["media_relationship_#relNo#"][arguments.rowNumber]>
			<cfset relatedTo = arguments.rows["media_related_to_#relNo#"][arguments.rowNumber]>
			<cfif len(relationship) GT 0 AND len(relatedTo) GT 0>
				<cfset resolved = resolveRelatedRecord(relNo, relationship, relatedTo, arguments.lookups)>
				<cfif len(resolved.message) GT 0>
					<cfset ArrayAppend(check.messages, resolved.message)>
				<cfelseif resolved.value NEQ relatedTo>
					<cfset ArrayAppend(check.updates, columnUpdate("media_related_to_#relNo#", resolved.value, "CF_SQL_VARCHAR"))>
				</cfif>
			</cfif>
		</cfloop>
	</cfif>
	<cfreturn check>
</cffunction>

<!--- saveRowCheck saves the results of checkRow for one row of cf_temp_media: messages are added to status,
	which stops the load, notes go in warning, which does not.
	@param key the key of the row.
	@param rowCheck the struct returned by checkRow.
--->
<cffunction name="saveRowCheck" access="private" returntype="void">
	<cfargument name="key" type="numeric" required="yes">
	<cfargument name="rowCheck" type="struct" required="yes">
	<cfset var saveCheck = "">
	<cfset var update = "">
	<cfset var separator = "">
	<cfset var saveCheck_result = "">
	<cfif NOT structKeyExists(arguments.rowCheck, "notes")>
		<cfset arguments.rowCheck.notes = ArrayNew(1)>
	</cfif>
	<cfif ArrayLen(arguments.rowCheck.messages) EQ 0 AND ArrayLen(arguments.rowCheck.updates) EQ 0 AND ArrayLen(arguments.rowCheck.notes) EQ 0>
		<cfreturn>
	</cfif>
	<!--- column names come from checkRow, never from the user --->
	<cfquery name="saveCheck" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="saveCheck_result">
		UPDATE cf_temp_media
		SET
			<cfloop array="#arguments.rowCheck.updates#" index="update">
				#separator##update.column# = <cfqueryparam cfsqltype="#update.cfsqltype#" value="#update.value#">
				<cfset separator = ",">
			</cfloop>
			<cfif ArrayLen(arguments.rowCheck.messages) GT 0>
				#separator#status = concat(nvl2(status, status || '; ', ''), <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ArrayToList(arguments.rowCheck.messages, '; ')#">)
				<cfset separator = ",">
			</cfif>
			<!--- warnings do not stop the load, unlike status --->
			<cfif ArrayLen(arguments.rowCheck.notes) GT 0>
				#separator#warning = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ArrayToList(arguments.rowCheck.notes, ' ')#">
			</cfif>
		WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
			AND key = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#arguments.key#">
	</cfquery>
</cffunction>

<!--- resolveRelatedRecord finds the primary key of the record a relationship names: the related value may be the
	primary key itself, or a GUID, name, number or barcode, depending on the related table.
	@param relNo the number of the relationship pair, for messages.
	@param relationship the media relationship, ending with the name of the related table.
	@param relatedTo the value given for the related record.
	@param lookups struct of values looked up once per batch (primaryKeys and tableNames, by table name).
	@return struct with value (the primary key, or relatedTo unchanged) and message (empty if found).
--->
<cffunction name="resolveRelatedRecord" access="private" returntype="struct">
	<cfargument name="relNo" type="numeric" required="yes">
	<cfargument name="relationship" type="string" required="yes">
	<cfargument name="relatedTo" type="string" required="yes">
	<cfargument name="lookups" type="struct" required="yes">

	<cfset var resolved = StructNew()>
	<cfset var theTable = trim(listLast(arguments.relationship, " "))>
	<cfset var primaryKey = "">
	<cfset var shownValue = encodeForHtml(arguments.relatedTo)>
	<cfset var fieldName = "media_related_to_#arguments.relNo#">
	<cfset var lookup = "">
	<cfset var lookupAny = "">
	<cfset var institution = "">
	<cfset var collectionCode = "">
	<cfset var catalogNumber = "">
	<cfset var number = "">
	<cfset var lookup_result = "">
	<cfset var lookupAny_result = "">

	<cfset resolved.value = arguments.relatedTo>
	<cfset resolved.message = "">

	<!--- the table name is written into the queries below, so it must be a plain name of a table with a primary key --->
	<cfif REFind("^[A-Za-z][A-Za-z0-9_]*$", theTable) EQ 0>
		<cfset theTable = "">
	</cfif>
	<cfset primaryKey = primaryKeyOf(theTable, arguments.lookups)>
	<cfif len(primaryKey) EQ 0>
		<cfset resolved.message = "MEDIA_RELATIONSHIP_#arguments.relNo# table [#encodeForHtml(theTable)#] not found">
		<cfreturn resolved>
	</cfif>
	<!--- from here on the name written into SQL is the one the database catalog holds, not the sheet's text --->
	<cfset theTable = lcase(arguments.lookups.tableNames[ucase(theTable)])>

	<cfif isNumeric(arguments.relatedTo) AND theTable NEQ "accn">
		<!--- the numeric primary key value was given; check that it exists --->
		<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
			SELECT #primaryKey#
			FROM #theTable#
			WHERE #primaryKey# = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.relatedTo#">
		</cfquery>
		<cfif lookup.recordcount NEQ 1>
			<cfset resolved.message = "MEDIA_RELATIONSHIP_#arguments.relNo# no match found for [#shownValue#] in table [#theTable#]">
		</cfif>
		<cfreturn resolved>
	</cfif>

	<cfif arguments.relatedTo CONTAINS "MCZ:">
		<!--- GUIDs, MCZ:collection_code:catalog_number, for cataloged items and their parts --->
		<cfif listLen(arguments.relatedTo, ":") NEQ 3>
			<cfset resolved.message = "#ucase(fieldName)# with GUID [#shownValue#] does not have the expected format of MCZ:collection_code:catalog_number.">
			<cfreturn resolved>
		</cfif>
		<cfset institution = listGetAt(arguments.relatedTo, 1, ":")>
		<cfset collectionCode = listGetAt(arguments.relatedTo, 2, ":")>
		<cfset catalogNumber = listGetAt(arguments.relatedTo, 3, ":")>
		<cfif arguments.relationship CONTAINS "cataloged_item">
			<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
				SELECT collection_object_id
				FROM cataloged_item
				WHERE cat_num = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#catalogNumber#">
					AND collection_cde = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#collectionCode#">
			</cfquery>
			<cfif lookup.recordcount EQ 1>
				<cfset resolved.value = lookup.collection_object_id>
			<cfelse>
				<cfset resolved.message = "failed to find a cataloged item for #fieldName# with GUID [#shownValue#].">
			</cfif>
		<cfelseif arguments.relationship CONTAINS "specimen_part">
			<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
				SELECT sp.collection_object_id
				FROM cataloged_item
					JOIN specimen_part sp ON cataloged_item.collection_object_id = sp.derived_from_cat_item
				WHERE cat_num = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#catalogNumber#">
					AND collection_cde = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#collectionCode#">
			</cfquery>
			<cfif lookup.recordcount EQ 1>
				<cfset resolved.value = lookup.collection_object_id>
			<cfelse>
				<cfset resolved.message = "failed to find exactly one specimen part for #fieldName# with GUID [#shownValue#].">
			</cfif>
		<cfelse>
			<cfset resolved.message = "#ucase(fieldName)# [#shownValue#] is a GUID, which can only be used for cataloged_item and specimen_part relationships.">
		</cfif>
	<cfelseif arguments.relationship CONTAINS "specimen_part">
		<!--- the barcode of the container holding the part --->
		<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
			SELECT sp.collection_object_id AS part_id
			FROM specimen_part sp
				JOIN (SELECT * FROM coll_obj_cont_hist WHERE current_container_fg = 1) ch ON (sp.collection_object_id = ch.collection_object_id)
				JOIN container c ON (ch.container_id = c.container_id)
				JOIN container pc ON (c.parent_container_id = pc.container_id)
			WHERE pc.barcode = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.relatedTo#">
		</cfquery>
		<cfif lookup.recordcount EQ 1 AND len(lookup.part_id) GT 0>
			<cfset resolved.value = lookup.part_id>
		<cfelse>
			<cfset resolved.message = "failed to find a specimen part for #fieldName# using part container barcode [#shownValue#].">
		</cfif>
	<cfelseif arguments.relationship CONTAINS "agent">
		<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
			SELECT agent_id
			FROM agent_name
			WHERE agent_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.relatedTo#">
				AND agent_name_type = 'preferred'
		</cfquery>
		<cfif lookup.recordcount EQ 1>
			<cfset resolved.value = lookup.agent_id>
		<cfelseif lookup.recordcount GT 1>
			<cfset resolved.message = "unable to match [#shownValue#] Matches to multiple preferred agent names, use agent_id.">
		<cfelse>
			<!--- relax criteria, find agent by any name. --->
			<cfquery name="lookupAny" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookupAny_result">
				SELECT agent_id
				FROM agent_name
				WHERE agent_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.relatedTo#">
			</cfquery>
			<cfif lookupAny.recordcount EQ 1>
				<cfset resolved.value = lookupAny.agent_id>
			<cfelseif lookupAny.recordcount EQ 0>
				<cfset resolved.message = "unable to match [#shownValue#] No matches to any agent name.">
			<cfelse>
				<cfset resolved.message = "unable to match [#shownValue#] Matches to multiple agent names, use agent_id.">
			</cfif>
		</cfif>
	<cfelseif arguments.relationship CONTAINS "project">
		<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
			SELECT project_id AS id
			FROM project
			WHERE project_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.relatedTo#">
		</cfquery>
		<cfset resolved = singleMatch(resolved, lookup, "failed to find project for #fieldName# [#shownValue#].")>
	<cfelseif arguments.relationship CONTAINS "underscore_collection">
		<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
			SELECT underscore_collection_id AS id
			FROM underscore_collection
			WHERE collection_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.relatedTo#">
		</cfquery>
		<cfset resolved = singleMatch(resolved, lookup, "failed to find named group for #fieldName# [#shownValue#].")>
	<cfelseif arguments.relationship CONTAINS "container">
		<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
			SELECT container_id AS id
			FROM container
			WHERE barcode = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.relatedTo#">
		</cfquery>
		<cfif lookup.recordcount EQ 0>
			<!--- no match on barcode, try label --->
			<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
				SELECT container_id AS id
				FROM container
				WHERE label = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.relatedTo#">
			</cfquery>
		</cfif>
		<cfset resolved = singleMatch(resolved, lookup, "failed to find container for #fieldName# [#shownValue#].")>
	<cfelseif arguments.relationship CONTAINS "loan">
		<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
			SELECT transaction_id AS id
			FROM loan
			WHERE loan_number = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.relatedTo#">
		</cfquery>
		<cfset resolved = singleMatch(resolved, lookup, "failed to find loan number for #fieldName# [#shownValue#].")>
	<cfelseif arguments.relationship CONTAINS "deaccession">
		<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
			SELECT transaction_id AS id
			FROM deaccession
			WHERE deacc_number = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.relatedTo#">
		</cfquery>
		<cfset resolved = singleMatch(resolved, lookup, "failed to find deaccession for #fieldName# [#shownValue#].")>
	<cfelseif arguments.relationship CONTAINS "borrow">
		<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
			SELECT transaction_id AS id
			FROM borrow
			WHERE borrow_number = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.relatedTo#">
		</cfquery>
		<cfset resolved = singleMatch(resolved, lookup, "failed to find borrow for #fieldName# [#shownValue#].")>
	<cfelseif REFind(".* accn$", arguments.relationship) GT 0>
		<!--- accession numbers and transaction ids are both integers; they are told apart by the prefix A or T,
			and the transaction id is kept with its T prefix until the load, so the downloaded sheet can be loaded again --->
		<!--- mid() rather than right(), which throws for a count of 0 when the value is just the prefix --->
		<cfset number = mid(arguments.relatedTo, 2, len(arguments.relatedTo))>
		<cfif left(arguments.relatedTo, 1) EQ "A">
			<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
				SELECT 'T' || transaction_id AS id
				FROM accn
				WHERE accn_number = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#number#">
			</cfquery>
			<cfset resolved = singleMatch(resolved, lookup, "failed to find accession number for #fieldName# [#shownValue#].")>
		<cfelseif left(arguments.relatedTo, 1) EQ "T">
			<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="lookup_result">
				SELECT transaction_id
				FROM accn
				WHERE transaction_id = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#number#">
			</cfquery>
			<cfif lookup.recordcount NEQ 1>
				<cfset resolved.message = "failed to find accession for #fieldName# with transaction_id [#shownValue#].">
			</cfif>
		<cfelse>
			<cfset resolved.message = "Relationships with accession must be prefixed with A for accession number or T for transaction_id #fieldName# [#shownValue#].">
		</cfif>
	<cfelse>
		<!--- other tables take only the numeric primary key, which would fail when loaded --->
		<cfset resolved.message = "#ucase(fieldName)# [#shownValue#] must be the numeric #encodeForHtml(primaryKey)# of the related #encodeForHtml(theTable)# record.">
	</cfif>
	<cfreturn resolved>
</cffunction>

<!--- singleMatch sets the resolved value from a lookup query that must find exactly one row, in a column named id.
	@param resolved struct with value and message.
	@param lookup the query.
	@param message the message to give if the query did not find exactly one row.
	@return the resolved struct.
--->
<cffunction name="singleMatch" access="private" returntype="struct">
	<cfargument name="resolved" type="struct" required="yes">
	<cfargument name="lookup" type="query" required="yes">
	<cfargument name="message" type="string" required="yes">
	<cfif arguments.lookup.recordcount EQ 1>
		<cfset arguments.resolved.value = arguments.lookup.id>
	<cfelse>
		<cfset arguments.resolved.message = arguments.message>
	</cfif>
	<cfreturn arguments.resolved>
</cffunction>

<!--- primaryKeyOf finds the first primary key column of an MCZBASE table, remembering it for the batch.
	@param tableName the table, or an empty string.
	@param lookups struct holding primaryKeys, a struct of table names to key columns, and tableNames, a struct of
		table names as given to the names Oracle holds; the latter are what is written into SQL, so a table name
		in a query always comes from the database catalog, never from the user's sheet.
	@return the column name, or an empty string if the table has no primary key.
--->
<cffunction name="primaryKeyOf" access="private" returntype="string">
	<cfargument name="tableName" type="string" required="yes">
	<cfargument name="lookups" type="struct" required="yes">
	<cfset var getKey = "">
	<cfset var getKey_result = "">
	<cfif len(arguments.tableName) EQ 0>
		<cfreturn "">
	</cfif>
	<cfif NOT structKeyExists(arguments.lookups.primaryKeys, ucase(arguments.tableName))>
		<cfquery name="getKey" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getKey_result">
			SELECT cols.column_name, cols.table_name
			FROM all_constraints cons, all_cons_columns cols
			WHERE cons.constraint_type = 'P'
				AND cons.constraint_name = cols.constraint_name
				AND cons.owner = cols.owner
				AND cons.owner = 'MCZBASE'
				AND cols.table_name = UPPER(<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.tableName#">)
				AND cols.position = 1
		</cfquery>
		<cfset arguments.lookups.primaryKeys[ucase(arguments.tableName)] = getKey.column_name>
		<cfset arguments.lookups.tableNames[ucase(arguments.tableName)] = getKey.table_name>
	</cfif>
	<cfreturn arguments.lookups.primaryKeys[ucase(arguments.tableName)]>
</cffunction>

<!--- localFilePath finds the file on this server for a media URI on this server.
	@param mediaUri the media URI.
	@return the path of the file, or an empty string if the URI is not on this server or names a path outside
		the web directory.
--->
<cffunction name="localFilePath" access="private" returntype="string">
	<cfargument name="mediaUri" type="string" required="yes">
	<cfset var uriPath = "">
	<cfif left(arguments.mediaUri, len(variables.LOCAL_URI_PREFIX)) NEQ variables.LOCAL_URI_PREFIX>
		<cfreturn "">
	</cfif>
	<!--- the path of the URI, with %-escapes decoded as the web server would; a URI that will not parse
		(e.g. with a space in it) is used as it is --->
	<cftry>
		<cfset uriPath = createObject("java", "java.net.URI").init(JavaCast("string", arguments.mediaUri)).getPath()>
	<cfcatch>
		<cfset uriPath = "/" & mid(arguments.mediaUri, len(variables.LOCAL_URI_PREFIX) + 1, len(arguments.mediaUri))>
	</cfcatch>
	</cftry>
	<!--- A path with a .. segment could leave the web directory, so it is not looked for on disk (the HEAD request
		checks it instead).  This is checked on the string rather than with java.nio.file.Path, whose methods
		ColdFusion can not call on Java 17 (sun.nio.fs is not opened to it), and rather than with getCanonicalPath(),
		which would follow the link to the shared storage out of the web directory. --->
	<cfif REFind("(^|[/\\])\.\.([/\\]|$)", uriPath) GT 0>
		<cfreturn "">
	</cfif>
	<cfreturn Application.webDirectory & uriPath>
</cffunction>

<!--- imageDimensions finds the height and width of an image file.
	@param filePath the image file.
	@return struct with height and width in pixels, both empty strings if they could not be found.
--->
<cffunction name="imageDimensions" access="private" returntype="struct">
	<cfargument name="filePath" type="string" required="yes">
	<cfset var dimensions = StructNew()>
	<cfset var standardOut = "">
	<cfset var errorOut = "">
	<cfset var geometry = "">
	<cfset var imgInfo = "">
	<cfset dimensions.height = "">
	<cfset dimensions.width = "">
	<cftry>
		<!--- ImageMagick identify with -ping reads only the file's header, so it is quick on large files; [0] takes the
			first image of a multi-image tiff.  Not installed on every server: the error is caught below. --->
		<cfexecute name="/usr/bin/identify" arguments="#['-ping', '-format', '%w %h', arguments.filePath & '[0]']#" variable="standardOut" errorVariable="errorOut" timeout="10">
		<cfset geometry = REMatch("^[0-9]+ [0-9]+$", trim(standardOut))>
		<cfif ArrayLen(geometry) GT 0>
			<cfset dimensions.width = listFirst(geometry[1], " ")>
			<cfset dimensions.height = listLast(geometry[1], " ")>
		</cfif>
	<cfcatch>
		<!--- fall back on ColdFusion below --->
	</cfcatch>
	</cftry>
	<cfif len(dimensions.height) EQ 0 AND getFileInfo(arguments.filePath).size LT variables.MAX_BYTES_FOR_CFIMAGE AND isImageFile(arguments.filePath)>
		<cftry>
			<cfimage action="info" source="#arguments.filePath#" structname="imgInfo">
			<cfset dimensions.height = imgInfo.height>
			<cfset dimensions.width = imgInfo.width>
		<cfcatch>
			<cfset dimensions.height = "">
			<cfset dimensions.width = "">
		</cfcatch>
		</cftry>
	</cfif>
	<cfreturn dimensions>
</cffunction>

<!--- fileMD5 finds the MD5 hash of a file, skipping files too large to hash in a reasonable time.
	@param filePath the file.
	@return the hash, or an empty string.
--->
<cffunction name="fileMD5" access="private" returntype="string">
	<cfargument name="filePath" type="string" required="yes">
	<cfset var size = getFileInfo(arguments.filePath).size>
	<cfset var standardOut = "">
	<cfset var errorOut = "">
	<cftry>
		<cfif size LT variables.MAX_BYTES_FOR_HASH_IN_MEMORY>
			<cfreturn Hash(fileReadBinary(arguments.filePath), "MD5")>
		<cfelseif size LT variables.MAX_BYTES_FOR_MD5SUM>
			<cfexecute name="/usr/bin/md5sum" arguments="#[arguments.filePath]#" variable="standardOut" errorVariable="errorOut" timeout="10">
			<cfif len(standardOut) GT 0>
				<cfreturn listFirst(standardOut, " ")>
			</cfif>
		</cfif>
	<cfcatch>
		<!--- may time out with large files on shared storage; the media is loaded without a hash --->
	</cfcatch>
	</cftry>
	<cfreturn "">
</cffunction>

<!--- ********************************************************************************************** --->
<!--- Loading one row. --->

<!--- loadRow creates the media record, relationships and labels for one checked row of cf_temp_media; called
	inside a transaction, it throws on any failure.
	@param rows query of cf_temp_media rows.
	@param rowNumber the row of the query to load.
	@param agentId agent_id of the current user, used if the row has no created_by_agent_id.
	@return struct with media_id, subject and description.
--->
<cffunction name="loadRow" access="private" returntype="struct">
	<cfargument name="rows" type="query" required="yes">
	<cfargument name="rowNumber" type="numeric" required="yes">
	<cfargument name="agentId" type="string" required="yes">

	<cfset var rowIndex = arguments.rowNumber>
	<cfset var loaded = StructNew()>
	<cfset var getNextMediaId = "">
	<cfset var makeMedia = "">
	<cfset var makeRelation = "">
	<cfset var makeLabel = "">
	<cfset var mediaId = "">
	<cfset var createdBy = arguments.rows.created_by_agent_id[rowIndex]>
	<cfset var mediaLicenseId = arguments.rows.media_license_id[rowIndex]>
	<cfset var maskMedia = arguments.rows.mask_media[rowIndex]>
	<cfset var previewUri = arguments.rows.preview_uri[rowIndex]>
	<cfset var labels = ArrayNew(1)>
	<cfset var labelEntry = "">
	<cfset var rel = "">
	<cfset var relTo = "">
	<cfset var mediaLabel = "">
	<cfset var mediaLabelValue = "">
	<cfset var relNo = 0>
	<cfset var kvpNum = 0>
	<cfset var getNextMediaId_result = "">
	<cfset var makeMedia_result = "">
	<cfset var makeRelation_result = "">
	<cfset var makeLabel_result = "">

	<cfif len(createdBy) EQ 0>
		<cfset createdBy = arguments.agentId>
	</cfif>
	<cfif len(mediaLicenseId) EQ 0>
		<cfset mediaLicenseId = variables.DEFAULT_MEDIA_LICENSE_ID>
	</cfif>
	<cfif len(maskMedia) EQ 0>
		<cfset maskMedia = variables.DEFAULT_MASK_MEDIA>
	</cfif>
	<cfquery name="getNextMediaId" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getNextMediaId_result">
		SELECT sq_media_id.nextval nv FROM dual
	</cfquery>
	<cfset mediaId = getNextMediaId.nv>
	<cfif len(previewUri) EQ 0
		AND len(arguments.rows.height[rowIndex]) GT 0
		AND len(arguments.rows.width[rowIndex]) GT 0
		AND arguments.rows.media_type[rowIndex] EQ "image"
		AND ListFindNoCase(variables.IIIF_UNREADABLE_MIME_TYPES, arguments.rows.mime_type[rowIndex]) EQ 0
		AND left(arguments.rows.media_uri[rowIndex], len(variables.LOCAL_IMAGE_URI_PREFIX)) EQ variables.LOCAL_IMAGE_URI_PREFIX
		AND Val(arguments.rows.width[rowIndex]) GTE 400>
		<!--- Generate a thumbnail link on the iiif server --->
		<cfset previewUri = "https://iiif.mcz.harvard.edu/iiif/3/#mediaId#/full/%5E400,/0/default.jpg">
	</cfif>
	<cfquery name="makeMedia" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="makeMedia_result">
		INSERT INTO media (
			media_id,
			media_uri,
			mime_type,
			media_type,
			preview_uri,
			media_license_id,
			mask_media_fg
		) VALUES (
			<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#mediaId#">,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.rows.media_uri[rowIndex]#">,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.rows.mime_type[rowIndex]#">,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#arguments.rows.media_type[rowIndex]#">,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#previewUri#">,
			<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#mediaLicenseId#">,
			<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#maskMedia#">
		)
	</cfquery>
	<cfif makeMedia_result.recordcount NEQ 1>
		<cfthrow message="Insert of media record failed, insert query affected other than 1 row.">
	</cfif>

	<cfloop from="1" to="#variables.NUMBER_OF_RELATIONSHIP_PAIRS#" index="relNo">
		<cfset rel = arguments.rows["media_relationship_#relNo#"][rowIndex]>
		<cfset relTo = arguments.rows["media_related_to_#relNo#"][rowIndex]>
		<cfif REFind(".* accn$", rel) GT 0 AND left(relTo, 1) EQ "T">
			<!--- accession transaction ids carry a leading T until now, see resolveRelatedRecord --->
			<cfset relTo = mid(relTo, 2, len(relTo))>
		</cfif>
		<cfif len(rel) GT 0 AND len(relTo) GT 0>
			<cfquery name="makeRelation" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="makeRelation_result">
				INSERT INTO media_relations (
					media_id,
					media_relationship,
					created_by_agent_id,
					related_primary_key
				) VALUES (
					<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#mediaId#">,
					<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#rel#">,
					<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#createdBy#">,
					<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#relTo#">
				)
			</cfquery>
			<cfif makeRelation_result.recordcount NEQ 1>
				<cfthrow message="Insert of relationship failed, insert query affected other than 1 row.">
			</cfif>
		</cfif>
	</cfloop>

	<!--- labels from the required columns, from the checks (height, width and hash), then from the sheet; names must match
		ctmedia_label exactly, as media_labels has no foreign key to it and the media search matches them exactly --->
	<cfset ArrayAppend(labels, {label="subject", value=arguments.rows.subject[rowIndex], cfsqltype="CF_SQL_VARCHAR"})>
	<cfset ArrayAppend(labels, {label="description", value=arguments.rows.description[rowIndex], cfsqltype="CF_SQL_VARCHAR"})>
	<cfset ArrayAppend(labels, {label="made date", value=arguments.rows.made_date[rowIndex], cfsqltype="CF_SQL_DATE"})>
	<!--- the height and width labels of the sheet were checked into the height and width columns --->
	<cfif len(arguments.rows.height[rowIndex]) GT 0>
		<cfset ArrayAppend(labels, {label="height", value=arguments.rows.height[rowIndex], cfsqltype="CF_SQL_VARCHAR"})>
	</cfif>
	<cfif len(arguments.rows.width[rowIndex]) GT 0>
		<cfset ArrayAppend(labels, {label="width", value=arguments.rows.width[rowIndex], cfsqltype="CF_SQL_VARCHAR"})>
	</cfif>
	<cfif len(arguments.rows.md5hash[rowIndex]) GT 0>
		<cfset ArrayAppend(labels, {label="md5hash", value=arguments.rows.md5hash[rowIndex], cfsqltype="CF_SQL_VARCHAR"})>
	</cfif>
	<cfloop from="1" to="#variables.NUMBER_OF_LABEL_VALUE_PAIRS#" index="kvpNum">
		<cfset mediaLabel = trim(arguments.rows["media_label_#kvpNum#"][rowIndex])>
		<cfset mediaLabelValue = trim(arguments.rows["label_value_#kvpNum#"][rowIndex])>
		<cfif mediaLabel NEQ "height" AND mediaLabel NEQ "width" AND len(mediaLabel) GT 0 AND len(mediaLabelValue) GT 0>
			<cfset ArrayAppend(labels, {label=mediaLabel, value=mediaLabelValue, cfsqltype="CF_SQL_VARCHAR"})>
		</cfif>
	</cfloop>
	<cfloop array="#labels#" index="labelEntry">
		<cfquery name="makeLabel" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="makeLabel_result">
			INSERT INTO media_labels (
				media_id,
				media_label,
				label_value,
				assigned_by_agent_id
			) VALUES (
				<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#mediaId#">,
				<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#labelEntry.label#">,
				<cfqueryparam cfsqltype="#labelEntry.cfsqltype#" value="#labelEntry.value#">,
				<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#createdBy#">
			)
		</cfquery>
	</cfloop>

	<cfset loaded["media_id"] = mediaId>
	<cfset loaded["subject"] = arguments.rows.subject[rowIndex]>
	<cfset loaded["description"] = arguments.rows.description[rowIndex]>
	<cfreturn loaded>
</cffunction>

<!--- describeLoadError gives a short explanation of a failure to load a row, followed by the database's message.
	@param error the cfcatch structure.
	@return the explanation, as plain text.
--->
<cffunction name="describeLoadError" access="private" returntype="string">
	<cfargument name="error" type="any" required="yes">
	<cfset var detail = "">
	<cfset var summary = "">
	<cfif structKeyExists(arguments.error, "detail")>
		<cfset detail = arguments.error.detail>
	</cfif>
	<cfif detail CONTAINS "media_type">
		<cfset summary = "Problem with MEDIA_TYPE">
	<cfelseif detail CONTAINS "media_uri">
		<cfset summary = "Duplicate MEDIA_URI">
	<cfelseif detail CONTAINS "media_license_id">
		<cfset summary = "Problem with MEDIA_LICENSE_ID">
	<cfelseif detail CONTAINS "mask_media">
		<cfset summary = "Invalid MASK_MEDIA number">
	<cfelseif detail CONTAINS "unique constraint">
		<cfset summary = "Unique constraint issue">
	<cfelseif detail CONTAINS "media_label">
		<cfset summary = "Problem with a MEDIA_LABEL">
	<cfelseif detail CONTAINS "label_value">
		<cfset summary = "Problem with a LABEL_VALUE">
	<cfelseif detail CONTAINS "date">
		<cfset summary = "Problem with MADE_DATE">
	<cfelseif detail CONTAINS "media_relationship" OR detail CONTAINS "related_primary_key">
		<cfset summary = "Problem with a MEDIA_RELATIONSHIP">
	</cfif>
	<cfreturn trim("#summary# #arguments.error.message# #detail#")>
</cffunction>

<!--- ********************************************************************************************** --->
<!--- Shared helpers. --->

<!--- requireManageMedia throws unless the current user may bulkload media. --->
<cffunction name="requireManageMedia" access="private" returntype="void">
	<cfif NOT isdefined("session.roles") OR NOT listfindnocase(session.roles, "manage_media")>
		<cfthrow message="Insufficient rights to bulkload media.">
	</cfif>
</cffunction>

<!--- batchLockName names the lock that keeps one user's batches from running at the same time, as two at once
	could load a row twice; the page also takes it before clearing an earlier upload.
	@return the lock name.
--->
<cffunction name="batchLockName" access="public" returntype="string">
	<cfreturn "bulkloadMedia_" & hash(session.username, "SHA-256")>
</cffunction>

<!--- columnUpdate describes a value checkRow saves for a row.
	@param column the cf_temp_media column.
	@param value the value.
	@param cfsqltype the cfsqltype for the value.
	@return struct.
--->
<cffunction name="columnUpdate" access="private" returntype="struct">
	<cfargument name="column" type="string" required="yes">
	<cfargument name="value" type="string" required="yes">
	<cfargument name="cfsqltype" type="string" required="yes">
	<cfreturn {column=arguments.column, value=arguments.value, cfsqltype=arguments.cfsqltype}>
</cffunction>

<!--- openCsvParser opens a csv file for reading with Apache Commons CSV, which comes with ColdFusion.
	@param filePath the file.
	@param format one of the formats offered by the page (DEFAULT, TDF, RFC4180, EXCEL, ORACLE, MYSQL).
	@param characterSet one of the character sets offered by the page.
	@return the CSVParser; the caller must close it, which closes the file.
--->
<cffunction name="openCsvParser" access="private" returntype="any">
	<cfargument name="filePath" type="string" required="yes">
	<cfargument name="format" type="string" required="yes">
	<cfargument name="characterSet" type="string" required="yes">
	<cfset var csvFormat = createObject("java", "org.apache.commons.csv.CSVFormat")>
	<cfset var charsets = createObject("java", "java.nio.charset.Charset")>
	<cfset var selectedFormat = csvFormat.DEFAULT>
	<cfset var selectedCharset = charsets.forName("UTF-8")>
	<cfset var csvFile = createObject("java", "java.io.File").init(JavaCast("string", arguments.filePath))>
	<cfswitch expression="#arguments.format#">
		<cfcase value="TDF"><cfset selectedFormat = csvFormat.TDF></cfcase>
		<cfcase value="RFC4180"><cfset selectedFormat = csvFormat.RFC4180></cfcase>
		<cfcase value="EXCEL"><cfset selectedFormat = csvFormat.EXCEL></cfcase>
		<cfcase value="ORACLE"><cfset selectedFormat = csvFormat.ORACLE></cfcase>
		<cfcase value="MYSQL"><cfset selectedFormat = csvFormat.MYSQL></cfcase>
	</cfswitch>
	<cfswitch expression="#arguments.characterSet#">
		<cfcase value="iso-8859-1"><cfset selectedCharset = charsets.forName("ISO-8859-1")></cfcase>
		<cfcase value="windows-1250,windows-1251,utf-16,utf-32,x-MacCentralEurope"><cfset selectedCharset = charsets.forName(arguments.characterSet)></cfcase>
		<cfcase value="windows-1252">
			<cfif charsets.isSupported("windows-1252")>
				<cfset selectedCharset = charsets.forName("windows-1252")>
			<cfelse>
				<!--- as in csv.cfc, iso-8859-1 substitutes for windows-1252 except for 0x80 to 0x9F --->
				<cfset selectedCharset = charsets.forName("ISO-8859-1")>
			</cfif>
		</cfcase>
		<cfcase value="MacRoman"><cfset selectedCharset = charsets.forName("x-MacRoman")></cfcase>
	</cfswitch>
	<cfreturn createObject("java", "org.apache.commons.csv.CSVParser").parse(csvFile, selectedCharset, selectedFormat)>
</cffunction>

<!--- progressResponse builds the result a batch method returns as json.
	@param status continue (more batches to come), done, error or busy.
	@param processed rows done so far.
	@param total rows in all.
	@return struct with status, processed, total and an empty message.
--->
<cffunction name="progressResponse" access="private" returntype="struct">
	<cfargument name="status" type="string" required="yes">
	<cfargument name="processed" type="numeric" required="yes">
	<cfargument name="total" type="numeric" required="yes">
	<cfset var result = StructNew()>
	<cfset result["status"] = arguments.status>
	<cfset result["processed"] = arguments.processed>
	<cfset result["total"] = arguments.total>
	<cfset result["message"] = "">
	<cfreturn result>
</cffunction>

<!--- errorResponse builds the result of a batch that met a problem.
	@param message the problem, shown to the user as text.
	@return struct, see progressResponse.
--->
<cffunction name="errorResponse" access="private" returntype="struct">
	<cfargument name="message" type="string" required="yes">
	<cfset var result = progressResponse("error", 0, 0)>
	<cfset result["message"] = arguments.message>
	<cfreturn result>
</cffunction>

<!--- busyResponse builds the result given when another batch of the same user holds the batch lock; the page
	waits and asks again.
	@return struct, see progressResponse.
--->
<cffunction name="busyResponse" access="private" returntype="struct">
	<cfset var result = progressResponse("busy", 0, 0)>
	<cfset result["message"] = "Another batch is still running.">
	<cfreturn result>
</cffunction>

<!--- stagingDoneResponse builds the result of the last staging batch.
	@param state the upload's progress, session.bulkloadMedia.
	@return struct, see progressResponse, with total the rows that had values, highCharacterExamples and skipped
		the rows with no values.
--->
<cffunction name="stagingDoneResponse" access="private" returntype="struct">
	<cfargument name="state" type="struct" required="yes">
	<cfset var result = progressResponse("done", arguments.state.staged, arguments.state.totalRows - arguments.state.skipped)>
	<cfset result["highCharacterExamples"] = arguments.state.highCharacterExamples>
	<cfset result["skipped"] = arguments.state.skipped>
	<cfreturn result>
</cffunction>

<!--- rowErrorResponse builds the result of a staging batch stopped by a row of the file.
	@param state the upload's progress, session.bulkloadMedia.
	@param rowNumber the data row of the file, counting from 1 after the header.
	@param cellValues the values read from the row.
	@param message the problem.
	@return struct, see progressResponse, with row, header and values.
--->
<cffunction name="rowErrorResponse" access="private" returntype="struct">
	<cfargument name="state" type="struct" required="yes">
	<cfargument name="rowNumber" type="numeric" required="yes">
	<cfargument name="cellValues" type="array" required="yes">
	<cfargument name="message" type="string" required="yes">
	<cfset var result = errorResponse(arguments.message)>
	<cfset result["processed"] = arguments.state.staged>
	<cfset result["total"] = arguments.state.totalRows>
	<cfset result["row"] = arguments.rowNumber>
	<cfset result["header"] = arguments.state.foundHeaders>
	<cfset result["values"] = arguments.cellValues>
	<cfreturn result>
</cffunction>

</cfcomponent>
