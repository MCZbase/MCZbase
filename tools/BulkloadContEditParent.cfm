<!--- tools/bulkloadContEditParent.cfm to move containers to new parents in bulk.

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

--->
<cf_rolecheck>

<!--- page can submit with action either as a form post parameter or as a url parameter, obtain either into variable scope. --->
<cfif isDefined("url.action")><cfset variables.action = url.action></cfif>
<cfif isDefined("form.action")><cfset variables.action = form.action></cfif>

<!--- lets a link (e.g. the Curation menu's "Upload Scan File") land on the entryPoint form with the
	scan-dump upload type pre-selected instead of the CSV default, via ?uploadType=scanDump --->
<cfparam name="url.uploadType" default="csv">
<cfset variables.entryUploadType = "csv">
<cfif url.uploadType EQ "scanDump"><cfset variables.entryUploadType = "scanDump"></cfif>

<!--- special case handling to dump problem data as csv --->
<cfif isDefined("variables.action") AND variables.action is "dumpProblems">
	<cfquery name="getProblemData" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		SELECT container_unique_id,parent_unique_id,container_type,container_name,
			description, remarks, width, height, length, number_positions,
			status, placement_severity, placement_message
		FROM cf_temp_cont_edit
		WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
		ORDER BY key
	</cfquery>
	<cfinclude template="/shared/component/functions.cfc">
	<cfset csv = queryToCSV(getProblemData)>
	<cfheader name="Content-Type" value="text/csv; charset=utf-8">
	<cfoutput>#csv#</cfoutput>
	<cfabort>
</cfif>
<!--- end special case dump of problems --->

<!--- SCAN_TIMESTAMP is optional -- populated only by a barcode scan-dump upload (see uploadType below), where it
	carries that scan's own historical date/time through to the apply step's parent_install_date. A plain CSV
	upload leaves it blank, and the apply step falls back to sysdate exactly as it always has. --->
<cfset fieldlist = "CONTAINER_UNIQUE_ID,PARENT_UNIQUE_ID,CONTAINER_TYPE,CONTAINER_NAME,DESCRIPTION,REMARKS,WIDTH,HEIGHT,LENGTH,NUMBER_POSITIONS,SCAN_TIMESTAMP">
<cfset fieldTypes ="CF_SQL_VARCHAR,CF_SQL_VARCHAR,CF_SQL_VARCHAR,CF_SQL_VARCHAR,CF_SQL_VARCHAR,CF_SQL_VARCHAR,CF_SQL_DECIMAL,CF_SQL_DECIMAL,CF_SQL_DECIMAL,CF_SQL_DECIMAL,CF_SQL_TIMESTAMP">
<!--- scale is ignored by cfqueryparam for non-decimal types; only WIDTH/HEIGHT/LENGTH need better than whole-number precision, NUMBER_POSITIONS is genuinely integer --->
<cfset fieldScales ="0,0,0,0,0,0,4,4,4,0,0">
<cfset requiredfieldlist = "CONTAINER_UNIQUE_ID,CONTAINER_TYPE,CONTAINER_NAME">

<!--- Function convertScanDumpToCSV. Rewrites a headerless barcode scan-dump upload (one
	parent_barcode,child_barcode,date,time per line, matching a barcode scanner's raw log
	output) into a synthetic CSV file with a PARENT_UNIQUE_ID,CONTAINER_UNIQUE_ID,SCAN_TIMESTAMP
	header, so the rest of this page's column-matching/validation/insert pipeline (built for
	loadCsvFile's header-driven CSVs) runs completely unchanged for either upload type. A line
	whose date/time can't be parsed is still loaded, with SCAN_TIMESTAMP left blank for that row
	(the apply step then falls back to sysdate for it) rather than aborting the whole upload.

	A scan dump may legitimately scan the same child container more than once (e.g. staged
	somewhere temporary before being filed correctly) -- rather than let that surface as a
	duplicate-child validation failure, only the most recent scan of each distinct child barcode
	is kept, so the set handed to validation never contains duplicate children by construction.
	"Most recent" is by parsed date/time; when two scans of the same child tie (equal or both
	unparseable), the one appearing later in the file wins, so the choice is always deterministic
	regardless of parse success.
	@param scanDumpFilePath path to the raw uploaded scan-dump file.
	@return path to a new temp CSV file suitable for loadCsvFile(format="DEFAULT").
--->
<cffunction name="convertScanDumpToCSV" returntype="string" access="private">
	<cfargument name="scanDumpFilePath" type="string" required="yes">

	<cffile action="READ" file="#arguments.scanDumpFilePath#" variable="local.rawContent">

	<!--- First pass: parse every line, in file order, into a row struct. sortKey is the
		zero-padded "yyyy-mm-dd HH:mm:ss" timestamp string (safely string-comparable in
		chronological order) or "" when unparseable -- "" always sorts before any real
		timestamp, so an unparseable scan never wins over a parseable one for the same child. --->
	<cfset local.rows = ArrayNew(1)>
	<cfloop index="local.line" list="#local.rawContent#" delimiters="#chr(10)##chr(13)#">
		<cfif len(trim(local.line)) GT 0>
			<cfset local.row = StructNew()>
			<cfset local.row.parentBarcode = trim(ListGetAt(local.line,1,","))>
			<cfset local.row.childBarcode = trim(ListGetAt(local.line,2,","))>
			<cfset local.row.sortKey = "">
			<cftry>
				<cfset local.scanDate = trim(ListGetAt(local.line,3,","))>
				<cfset local.scanTime = trim(ListGetAt(local.line,4,","))>
				<!--- uppercase HH for a 24-hour clock -- the legacy scan-dump reader this replaces
					used lowercase hh with no am/pm marker, silently losing the afternoon/evening
					distinction on every scan it loaded. --->
				<cfset local.row.sortKey = "#dateformat(local.scanDate,'yyyy-mm-dd')# #timeformat(local.scanTime,'HH:mm:ss')#">
			<cfcatch>
				<!--- leave local.row.sortKey blank; container/parent barcode resolution and the
					existing not-found checks still apply to this row during validation --->
			</cfcatch>
			</cftry>
			<cfset ArrayAppend(local.rows, local.row)>
		</cfif>
	</cfloop>

	<!--- Second pass: keep only the most-recent row per distinct child barcode, using a plain
		string GTE comparison against whatever's currently winning for that child -- iterating
		in file order and using GTE (not GT) means a later line always wins a tie, giving a
		deterministic result independent of parse success. childOrder preserves each distinct
		child's first-seen position so the output stays in a stable, readable order rather than
		being resorted by timestamp. --->
	<cfset local.bestIndexForChild = StructNew()>
	<cfset local.childOrder = ArrayNew(1)>
	<cfloop index="local.i" from="1" to="#ArrayLen(local.rows)#">
		<cfset local.childBarcode = local.rows[local.i].childBarcode>
		<cfif NOT StructKeyExists(local.bestIndexForChild, local.childBarcode)>
			<cfset ArrayAppend(local.childOrder, local.childBarcode)>
			<cfset local.bestIndexForChild[local.childBarcode] = local.i>
		<cfelseif local.rows[local.i].sortKey GTE local.rows[local.bestIndexForChild[local.childBarcode]].sortKey>
			<cfset local.bestIndexForChild[local.childBarcode] = local.i>
		</cfif>
	</cfloop>

	<cfset local.csvLines = ArrayNew(1)>
	<cfset ArrayAppend(local.csvLines,'"PARENT_UNIQUE_ID","CONTAINER_UNIQUE_ID","SCAN_TIMESTAMP"')>
	<cfloop index="local.childBarcode" array="#local.childOrder#">
		<cfset local.winner = local.rows[local.bestIndexForChild[local.childBarcode]]>
		<cfset local.escapedParent = Replace(local.winner.parentBarcode,'"','""',"all")>
		<cfset local.escapedChild = Replace(local.winner.childBarcode,'"','""',"all")>
		<cfset ArrayAppend(local.csvLines,'"#local.escapedParent#","#local.escapedChild#","#local.winner.sortKey#"')>
	</cfloop>

	<cfset local.tempFilePath = GetTempFile(GetTempDirectory(),"scandump")>
	<cffile action="WRITE" file="#local.tempFilePath#" output="#ArrayToList(local.csvLines,chr(10))#">
	<cfreturn local.tempFilePath>
</cffunction>

<!--- special case handling to dump column headers as csv --->
<cfif isDefined("variables.action") AND variables.action is "getCSVHeader">
	<cfset csv = "">
	<cfset separator = "">
	<cfloop list="#fieldlist#" index="field" delimiters=",">
		<cfset csv='#csv##separator#"#field#"'>
		<cfset separator = ",">
	</cfloop>
	<cfheader name="Content-Type" value="text/csv">
	<cfoutput>#csv##chr(13)##chr(10)#</cfoutput>
	<cfabort>
</cfif>

<!--- Normal page delivery with header/footer --->
<cfset pageTitle = "Bulk Edit Container">
<cfinclude template="/shared/_header.cfm">
<cfinclude template="/tools/component/csv.cfc" runOnce="true"><!--- for common csv testing functions --->
<cfinclude template="/containers/component/public.cfc" runOnce="true"><!--- for validateContainerPlacement, used in the validate step below --->
<cfif not isDefined("variables.action") OR len(variables.action) EQ 0><cfset variables.action="entryPoint"></cfif>
<main class="container-fluid py-3 px-xl-5" id="content">
	<h1 class="h2 mt-2">Bulkload Container Edit Parent</h1>
	<cfif variables.action is "entryPoint">
		<cfoutput>
			<p>This tool is used to edit container information and/or move parts to a different parent container. Upload a comma-delimited text file (csv).  Include column headings, spelled exactly as below.  Additional colums will be ignored. The container_unique_id, container_name, and parent_unique_id fields take a mix of text, hyphens, underscores, and numbers. (Numbers should match values in MCZbase.) Only number entries are expected in the width, height, length, and number_positions fields.</p>
			<p>The container_unique_id is the container&apos;s unique identifier to update. All other values provided will change this record. Specify the current value for container type and container name if you wish to avoid changing those, leave others blank to retain current values. To place a container in a new parent container, specify the Unique Identifier for the new parent container in parent_unique_id. Check the Help > Controlled Vocabulary page and select the <a href="/vocabularies/ControlledVocabulary.cfm?table=CTCONTAINER_TYPE">CTCONTAINER_TYPE</a> list for types. Submit a bug report to request an additional type when needed.  If a csv file contains the same container_unique_id more than once, this will be flagged and will fail validation.</p>
			<p>Moving containers from a barcode scanner##39;s log instead? Choose <strong>Barcode scan dump</strong> below and upload it as-is -- each line##39;s <code>parent_barcode,child_barcode,date,time</code> is read directly, with no header row and no other fields to fill in, and the scan##39;s own date and time are recorded as the new parent placement##39;s install date instead of the time of this upload. Date may be written as <code>M/D/YYYY</code> or <code>YYYY-MM-DD</code>; time as 24-hour (<code>14:30:00</code>) or 12-hour with an AM/PM marker (<code>2:30:00 PM</code>) -- a 12-hour time with no AM/PM marker will be misread. A line whose date or time can##39;t be read is still loaded, just without a placement date (it##39;s set to the time of this upload instead).  If the same child container is scanned more than once, only the most recent placement will be used.</p>
			<h2 class="h4">Use Template to Load Data</h2>
			<button class="btn btn-xs btn-primary float-left mr-3" id="copyButton">Copy Column Headers</button>
			<div id="template" class="my-1 mx-0">
				<label for="templatearea" class="data-entry-label" style="line-height: inherit;">
					Copy this header line, paste it into a blank worksheet, and save it as a .csv file or <a href="/tools/BulkloadContEditParent.cfm?action=getCSVHeader" class="font-weight-bold">download</a> a template.
				</label>
				<textarea style="height: 30px;" cols="90" id="templatearea" class="mb-1 w-100 data-entry-textarea small">#fieldlist#</textarea>
			</div>
			<div class="accordion" id="accordionID">
				<div class="card mb-2 bg-light">
					<div class="card-header" id="headingID">
						<h3 class="h5 my-0">
							<button type="button" role="button" aria-label="Container edit Parent pane" class="headerLnk text-left w-100" data-toggle="collapse" data-target="##IDPane" aria-expanded="false" aria-controls="IDPane">
								Data Entry Instructions per Column
							</button>
						</h3>
					</div>
					<div id="IDPane" class="collapse" aria-labelledby="headingID" data-parent="##accordionID">
						<div class="card-body" id="IDCardBody">
							<p class="px-3 pt-2">Columns in <span class="text-danger">red</span> are required; others are optional:</p>
							<ul class="mb-4 h5 font-weight-normal list-group mx-3">
								<cfloop list="#fieldlist#" index="field" delimiters=",">
									<cfquery name = "getComments"  datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#"  result="getComments_result">
										SELECT comments
										FROM sys.all_col_comments
										WHERE 
											owner = 'MCZBASE'
											and table_name = 'CF_TEMP_CONT_EDIT'
											and column_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ucase(field)#" />
									</cfquery>
									<cfset comment = "">
									<cfif getComments.recordcount GT 0>
										<cfset comment = getComments.comments>
									</cfif>
									<cfset aria = "">
									<cfif listContains(requiredfieldlist,field,",")>
										<cfset class="text-danger">
										<cfset aria = "aria-label='Required Field'">
									<cfelse>
										<cfset class="text-dark">
									</cfif>
									<li class="pb-1 mx-3">
										<span class="#class# font-weight-lessbold" #aria#>#field#: </span> <span class="text-secondary">#comment#</span>
									</li>
								</cfloop>
							</ul>
						</div>
					</div>
				</div>
			</div>
			<div class="">
				<h2 class="h4 mt-4">Upload a file</h2>
				<cfset csvChecked = "checked">
				<cfset scanDumpChecked = "">
				<cfif variables.entryUploadType EQ "scanDump">
					<cfset csvChecked = "">
					<cfset scanDumpChecked = "checked">
				</cfif>
				<form name="atts" method="post" enctype="multipart/form-data" action="/tools/BulkloadContEditParent.cfm">
					<div class="form-row border rounded p-2">
						<input type="hidden" name="action" value="getFile">
						<fieldset class="col-12 mb-2">
							<legend class="h6 mb-1">Upload type</legend>
							<div class="form-check form-check-inline">
								<input type="radio" name="uploadType" id="uploadTypeCsv" value="csv" class="form-check-input" #csvChecked# onchange="toggleBulkUploadType(false);">
								<label class="form-check-label" for="uploadTypeCsv">Comma-delimited text file (csv) with a header row</label>
							</div>
							<div class="form-check form-check-inline">
								<input type="radio" name="uploadType" id="uploadTypeScanDump" value="scanDump" class="form-check-input" #scanDumpChecked# onchange="toggleBulkUploadType(true);">
								<label class="form-check-label" for="uploadTypeScanDump">Barcode scan dump (no header; one <code>parent_barcode,child_barcode,date,time</code> per line)</label>
							</div>
						</fieldset>
						<div class="col-12 col-md-4">
							<label for="fileToUpload" class="data-entry-label">File to bulkload:</label>
							<input type="file" name="FileToUpload" id="fileToUpload" class="data-entry-input p-0 m-0">
						</div>
						<div class="col-12 col-md-3" id="charsetSelectDiv">
							<cfset charsetSelect = getCharsetSelectHTML()>
						</div>
						<div class="col-12 col-md-3" id="formatSelectDiv">
							<cfset formatSelect = getFormatSelectHTML()>
						</div>
						<div class="col-12 col-md-2">
							<label for="submitButton" class="data-entry-label">&nbsp;</label>
							<input type="submit" id="submittButton" value="Upload this file" class="btn btn-primary btn-xs">
						</div>
					</div>
				</form>
			</div>
			<script>
				/** Function toggleBulkUploadType shows/hides the character-set and format pickers, which
				  * only apply to the CSV upload path -- a scan dump is always plain comma-delimited text
				  * with a fixed column order and no header, so there's nothing for those pickers to select.
				  * Both selects are marked required, so hiding them isn't enough on its own -- a hidden
				  * required field can't be focused to show the browser's validation message, which
				  * silently blocks the whole form's submit instead (logged only as a console warning:
				  * "The invalid form control with name='characterSet' is not focusable."). Disabling
				  * them removes them from constraint validation (and from the submitted form) entirely.
				  * @param isScanDump true when the scan-dump upload type is selected.
				  */
				function toggleBulkUploadType(isScanDump) {
					document.getElementById('charsetSelectDiv').style.display = isScanDump ? 'none' : '';
					document.getElementById('formatSelectDiv').style.display = isScanDump ? 'none' : '';
					document.getElementById('characterSet').disabled = isScanDump;
					document.getElementById('format').disabled = isScanDump;
				}
				<!--- run once on load so a ?uploadType=scanDump deep link (e.g. from the Curation menu's
					"Upload Scan File") starts with the charset/format pickers already hidden, matching
					whichever radio button is pre-checked, rather than only reacting to a later onchange --->
				toggleBulkUploadType(<cfif variables.entryUploadType EQ "scanDump">true<cfelse>false</cfif>);
			</script>
			<script>
				document.getElementById('copyButton').addEventListener('click', function() {
					// Get the textarea element
					var textArea = document.getElementById('templatearea');

					// Select the text content
					textArea.select();

					try {
						// Copy the selected text to the clipboard
						var successful = document.execCommand('copy');
						var msg = successful ? 'successful' : 'unsuccessful';
						console.log('Copy command was ' + msg);
					} catch (err) {
						console.log('Oops, unable to copy', err);
					}

					// Optionally deselect the text after copying to avoid confusion
					window.getSelection().removeAllRanges();

					// Optional: Provide feedback to the user
					alert('Text copied to clipboard!');
				});
			</script>
		</cfoutput>
	</cfif>
	<!------------------------------------------------------->
	<cfif variables.action is "getFile">
		<!--- get form variables --->
		<cfparam name="form.uploadType" default="csv">
		<cfif isDefined("form.fileToUpload")><cfset variables.fileToUpload = form.fileToUpload></cfif>
		<cfif isDefined("form.format")><cfset variables.format = form.format></cfif>
		<cfif isDefined("form.characterSet")><cfset variables.characterSet = form.characterSet></cfif>
		<!--- Persisted for the rest of this batch's lifecycle (validate, load), which happen on later
			page loads -- a scan-dump batch never provides container_type/container_name/description/
			remarks/dimensions at all (it's reparent-only), so those steps need to know not to require
			or apply them, without re-deriving that from which cells happen to be blank. --->
		<cfset session.bulkUploadType = form.uploadType>
		<cfset variables.effectiveRequiredFieldList = requiredfieldlist>
		<cfif form.uploadType EQ "scanDump">
			<!--- a scan dump is always plain, headerless, comma-delimited text -- convert it to a
				synthetic CSV up front so everything below runs the same for either upload type --->
			<cfset variables.fileToUpload = convertScanDumpToCSV(variables.fileToUpload)>
			<cfset variables.format = "DEFAULT">
			<cfset variables.characterSet = "utf-8">
			<!--- a scan dump only ever identifies the two containers involved -- container_type and
				container_name are never provided and must not be required the way a full CSV edit
				requires them --->
			<cfset variables.effectiveRequiredFieldList = "CONTAINER_UNIQUE_ID,PARENT_UNIQUE_ID">
		</cfif>
		<cfoutput>
			<h2 class="h4">First step: Reading data from CSV file.</h2>
			<!--- Compare the numbers of headers expected against provided in CSV file --->
			<!--- Set some constants to identify error cases in cfcatch block --->
			<cfset NO_COLUMN_ERR = "One or more required fields are missing in the header line of the csv file. Check charset selected if columns match required headers and one column is not found.">
			<cfset DUP_COLUMN_ERR = "One or more columns are duplicated in the header line of the csv file.">
			<cfset COLUMN_ERR = "Error inserting data.">
			<cfset NO_HEADER_ERR = "No header line found, csv file appears to be empty.">
			<cfset TABLE_NAME = "CF_TEMP_CONT_EDIT">
			<cftry>
				<!--- cleanup any incomplete work by the same user --->
				<cfquery name="clearTempTable" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="clearTempTable_result">
					DELETE FROM cf_temp_cont_edit
					WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>

				<cfset variables.foundHeaders =""><!--- populated by loadCsvFile --->
				<cfset variables.size=""><!--- populated by loadCsvFile --->
				<cfset iterator = loadCsvFile(FileToUpload=FileToUpload,format=format,characterSet=characterSet)>

				<!--- Note: As we can't use csvFormat.withHeader(), we can not match columns by name, we are forced to do so by number, thus arrays --->
				<cfset colNameArray = listToArray(ucase(variables.foundHeaders))><!--- the list of columns/fields found in the input file --->
				<cfset fieldArray = listToArray(ucase(fieldlist))><!--- the full list of fields --->
				<cfset typeArray = listToArray(fieldTypes)><!--- the types for the full list of fields --->
				<cfset scaleArray = listToArray(fieldScales)><!--- the cfqueryparam scale for the full list of fields --->
				<div class="col-12 px-0 my-4">
					<h3 class="h4">Found #variables.size# columns in header of csv file.</h3>
					<h3 class="h4">There are #ListLen(fieldList)# columns expected in the header (of these #ListLen(variables.effectiveRequiredFieldList)# are required).</h3>
				</div>

				<!--- check for required fields in header line, list all fields, throw exception and fail if any required fields are missing --->
				<!--- DELIBERATE LAYOUT, DO NOT CHANGE: the list of columns in the file, written by checkRequiredFields below, MUST
					come before the progress and outcome of reading the rows, which sit below it, never beside it (e.g. in a second
					column) or above it.  Users have to scroll through the whole column mapping to reach the result, which makes them
					look at whether the columns they expected were found and matched.  A layout that shows the result without
					scrolling invites skipping that check.  The same layout is used in all of the bulkloaders. --->
				<cfset reqFieldsResponse = checkRequiredFields(fieldList=fieldList,requiredFieldList=variables.effectiveRequiredFieldList,NO_COLUMN_ERR=NO_COLUMN_ERR,TABLE_NAME=TABLE_NAME)>

				<!--- Test for additional columns not in list, warn and ignore. --->
				<cfset addFieldsResponse = checkAdditionalFields(fieldList=fieldList)>

				<!--- Identify duplicate columns and fail if found --->
				<cfset dupFieldsResponse = checkDuplicateFields(foundHeaders=variables.foundHeaders,DUP_COLUMN_ERR=DUP_COLUMN_ERR)>

				<cfset colNames="#variables.foundHeaders#">
				<cfset loadedRows = 0>
				<cfset foundHighCount = 0>
				<cfset foundHighAscii = "">
				<cfset foundMultiByte = "">

				<!--- Iterate through the remaining rows inserting the data into the temp table. --->
				<cfset row = 0>
				<cfloop condition="#iterator.hasNext()#">
					<!--- obtain the values in the current row --->
					<cfset rowData = iterator.next()>
					<cfset row = row + 1>
					<cfset columnsCountInRow = rowData.size()>
					<cfset collValuesArray= ArrayNew(1)>
					<cfloop index="i" from="0" to="#rowData.size() - 1#">
						<!--- loading cells from object instead of list allows commas inside cells --->
						<cfset thisBit = "#rowData.get(JavaCast("int",i))#" >
						<!--- store in a coldfusion array so we won't need JavaCast to reference by position --->
						<cfset ArrayAppend(collValuesArray,thisBit)>
						<cfif REFind("[^\x00-\x7F]",thisBit) GT 0>
							<!--- high ASCII --->
							<cfif foundHighCount LT 6>
								<cfset foundHighAscii = "#foundHighAscii# <li class='text-danger font-weight-bold'>#thisBit#</li>"><!--- " --->
								<cfset foundHighCount = foundHighCount + 1>
							</cfif>
						<cfelseif REFind("[\xc0-\xdf][\x80-\xbf]",thisBit) GT 0>
							<!--- multibyte --->
							<cfif foundHighCount LT 6>
								<cfset foundMultiByte = "#foundMultiByte# <li class='text-danger font-weight-bold'>#thisBit#</li>"><!--- " --->
								<cfset foundHighCount = foundHighCount + 1>
							</cfif>
						</cfif>
					</cfloop>
					<cftry>
						<!--- construct insert for row with a line for each entry in fieldlist using cfqueryparam if column header is in fieldlist, otherwise using null --->
						<!--- Note: As we can't use csvFormat.withHeader(), we can not match columns by name, we are forced to do so by number, thus arrays --->
						<!--- prepared before the query, as ColdFusion doubles single quotes in strings evaluated inside cfquery --->
						<cfset preparedValues = []>
						<cfloop from="1" to="#ArrayLen(fieldArray)#" index="col">
							<cfset val = "">
							<cfif arrayFindNoCase(colNameArray,fieldArray[col]) GT 0>
								<cfset fieldPos=arrayFind(colNameArray,fieldArray[col])>
								<cfset val=trim(collValuesArray[fieldPos])>
								<cfset val=rereplace(val,"^'+",'')>
								<cfset val=rereplace(val,"'+$",'')>
							</cfif>
							<cfset arrayAppend(preparedValues, val)>
						</cfloop>
						<cfquery name="insert" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="insert_result">
							insert into cf_temp_cont_edit
								(#fieldlist#,username)
							values (
								<cfset separator = "">
								<cfloop from="1" to ="#ArrayLen(fieldArray)#" index="col">
									<cfif len(preparedValues[col]) EQ 0>
										#separator#NULL
									<cfelse>
										#separator#<cfqueryparam cfsqltype="#typeArray[col]#" scale="#scaleArray[col]#" value="#preparedValues[col]#">
									</cfif>
									<cfset separator = ",">
								</cfloop>
								#separator#<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
							)
						</cfquery>
						<cfset loadedRows = loadedRows + insert_result.recordcount>
					<cfcatch>
						<!--- identify the problematic row --->
						<cfset error_message="Check character set and format selected. #COLUMN_ERR# from line #row# in input file.  <br>Header:[#colNames#] <br>Row:[#ArrayToList(collValuesArray)#] <br>Error: #cfcatch.message#"><!--- " --->
						<cfif isDefined("cfcatch.queryError")>
							<cfset error_message = "#error_message# #cfcatch.queryError#">
						</cfif>
						<cfthrow message = "#error_message#">
					</cfcatch>
					</cftry>
				</cfloop>

				<cfif foundHighCount GT 0>
					<cfset extendedResult = reportExtended(foundHighCount=foundHighCount,foundHighAscii=foundHighAscii,foundMultiByte=foundMultiByte,linkTarget='/tools/BulkloadContEditParent.cfm')>
				</cfif>
				<h3>
					<cfif loadedRows EQ 0>
						Loaded no rows from the CSV file.  The file appears to be just a header with no data. Fix file and <a href="/tools/BulkloadContEditParent.cfm">reload</a>
					<cfelse>
						Successfully read #loadedRows# records from the CSV file. Next <a href="/tools/BulkloadContEditParent.cfm?action=validate">click to validate</a>.
					</cfif>
				</h3>
			<cfcatch>
				<h3>
					<span class="text-danger">Failed to read the CSV file.</span> Fix the errors in the file and <a href="/tools/BulkloadContEditParent.cfm">reload</a>
				</h3>
				<cfif isDefined("variables.foundHeaders")>
					<cfset foundHighCount = 0>
					<cfset foundHighAscii = "">
					<cfset foundMultiByte = "">
					<cfloop list="#variables.foundHeaders#" index="thisBit">
						<cfif REFind("[^\x00-\x7F]",thisBit) GT 0>
							<!--- high ASCII --->
							<cfif foundHighCount LT 6>
								<cfset foundHighAscii = "#foundHighAscii# <li class='text-danger font-weight-bold'>#thisBit#</li>"><!--- " --->
								<cfset foundHighCount = foundHighCount + 1>
							</cfif>
						<cfelseif REFind("[\xc0-\xdf][\x80-\xbf]",thisBit) GT 0>
							<!--- multibyte --->
							<cfif foundHighCount LT 6>
								<cfset foundMultiByte = "#foundMultiByte# <li class='text-danger font-weight-bold'>#thisBit#</li>"><!--- " --->
								<cfset foundHighCount = foundHighCount + 1>
							</cfif>
						</cfif>
					</cfloop>
					<cfif isDefined("foundHighCount") AND foundHighCount GT 0>
						<cfset extendedResult = reportExtended(foundHighCount=foundHighCount,foundHighAscii=foundHighAscii,foundMultiByte=foundMultiByte,linkTarget='/tools/BulkloadContEditParent.cfm',inHeader='yes')>	
					</cfif>
				</cfif>
				<!--- identify and provide guidance for some standard failure conditions --->
				<cfif format EQ "DEFAULT"><cfset fmt="CSV: Default Comma Separated values"><cfelse><cfset fmt="#format#"></cfif>
				<cfif Find("#NO_COLUMN_ERR#",cfcatch.message) GT 0>
					<h4 class='mb-3'>#cfcatch.message#</h4>
				<cfelseif Find("#NO_HEADER_ERR#",cfcatch.message) GT 0>
					<h4 class='mb-3'>#cfcatch.message#</h4>
				<cfelseif Find("#COLUMN_ERR#",cfcatch.message) GT 0>
					<h4 class='mb-3'>#cfcatch.message#</h4>
				<cfelseif Find("#DUP_COLUMN_ERR#",cfcatch.message) GT 0>
					<h4 class='mb-3'>#cfcatch.message#</h4>
				<cfelseif Find("IOException reading next record: java.io.IOException: (line 1) invalid char between encapsulated token and delimiter",cfcatch.message) GT 0>
					<h4 class='mb-3'>
						Unable to read headers in line 1.  Does your file actually have the format #fmt#?  Did you select CSV format for a tab delimited file?
					</h4>
				<cfelseif Find("IOException reading next record: java.io.IOException: (line 1)",cfcatch.message) GT 0>
					<h4 class='mb-3'>
						Unable to read headers in line 1.  Is your file actually have the format #fmt#?
					</h4>
					<h4 class='mb-3'>#cfcatch.message#</h4>
				<cfelseif Find("invalid char between encapsulated token and delimiter",cfcatch.message) GT 0>
					<h4 class='mb-3'>
						Does your file have an inconsitent format?  Are some lines tab delimited but others comma delimited?
					</h4>
				<cfelseif Find("IOException reading next record: java.io.IOException:",cfcatch.message) GT 0>
					<h4 class='mb-3'>
						Unable to read a record from the file.  One or more lines may not be consistent with the specified format #fmt#
					</h4>
					<h4 class='mb-3'>#cfcatch.message#</h4>
				<cfelse>
					<cfdump var="#cfcatch#">
				</cfif>
			</cfcatch>

			<cffinally>
				<cftry>
					<!--- Close the CSV parser and the reader --->
					<cfset csvParser.close()>
					<cfset fileReader.close()>
				<cfcatch>
					<!--- consume exception and proceed --->
				</cfcatch>
				</cftry>
			</cffinally>
			</cftry>
		</cfoutput>
	</cfif>
	<!------------------------------------------------------->
	<cfif variables.action is "validate">
		<cfoutput>
			<h2 class="h4 mb-4">Second step: Data Validation</h2>
				<cfquery name="getCID" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					update cf_temp_cont_edit set container_id=
					(select container_id from container where container.barcode = cf_temp_cont_edit.container_unique_id)
					WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>
				<cfquery name="getCID" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					update cf_temp_cont_edit set parent_container_id=
					(select container_id from container where container.barcode = cf_temp_cont_edit.parent_unique_id)
					WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>
				<cfquery name="miac" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					UPDATE cf_temp_cont_edit 
					SET status = concat(nvl2(status, status || '; ', ''), 'container_not_found, no Unique Identifier found matching [' || container_unique_id || '].')
					WHERE container_id is null
						AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>
				<cfquery name="miap" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					UPDATE cf_temp_cont_edit 
					SET status = concat(nvl2(status, status || '; ', ''),'parent_container_not_found, no Unique Identifier found matching ['|| parent_unique_id ||']')
					WHERE parent_container_id is null and parent_unique_id is not null
						AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>
				<cfquery name="miap" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					UPDATE cf_temp_cont_edit 
					SET status = concat(nvl2(status, status || '; ', ''),'bad_container_type ['||container_type||'], container_type must be in the CTCONTAINER_TYPE controlled vocabulary.')
					WHERE container_type not in (select container_type from ctcontainer_type)
						AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>
				<!--- a scan-dump batch never provides container_name at all -- only require it for a
					full CSV edit batch, where it's meant to always be resupplied --->
				<cfparam name="session.bulkUploadType" default="csv">
				<cfif session.bulkUploadType NEQ "scanDump">
					<cfquery name="miap" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
						UPDATE cf_temp_cont_edit
						SET status = concat(nvl2(status, status || '; ', ''), 'missing_label, container_name is required.')
						WHERE CONTAINER_NAME is null
							AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
					</cfquery>
				</cfif>

				<!--- Fail any row whose CONTAINER_UNIQUE_ID (the child being moved) appears more than
					once in this batch -- ambiguous which row should actually apply for that container,
					so this is a hard fail rather than a warning. A single query, grouping this user's
					own batch by CONTAINER_UNIQUE_ID with a HAVING COUNT(*) > 1 subquery to find the
					duplicated values, then flagging every row carrying one of them. (A scan-dump upload
					can't hit this: convertScanDumpToCSV already collapses repeated scans of the same
					child barcode down to the most recent one before this row ever reaches the batch.) --->
				<cfquery name="miadup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					UPDATE cf_temp_cont_edit
					SET status = concat(nvl2(status, status || '; ', ''), 'duplicate_child, container_unique_id [' || container_unique_id || '] appears more than once in this batch.')
					WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
						AND container_unique_id IN (
							SELECT container_unique_id
							FROM cf_temp_cont_edit
							WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
							GROUP BY container_unique_id
							HAVING COUNT(*) > 1
						)
				</cfquery>

				<!--- Container-placement rules (proxy/leafbearer role conflicts, expected-parent-type, rank order, etc.)
					are validated with the same badge engine moveContainer.cfm/placePartInContainer.cfm use, rather
					than a second, separately-maintained copy of those rules -- so this stays current automatically
					as those rules evolve. Only rows where both ends of a proposed reparenting resolved to a real
					container are checked. A "block" severity is folded into STATUS (the existing hard-stop gate);
					a "warn" severity is recorded separately, since it should be surfaced but not force a restart. --->
				<cfquery name="getPlacementCandidates" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					SELECT key, container_id, parent_container_id
					FROM cf_temp_cont_edit
					WHERE container_id is not null
						AND parent_container_id is not null
						AND username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>
				<cfloop query="getPlacementCandidates">
					<cfset local.placementResult = validateContainerPlacement(child_container_id=getPlacementCandidates.container_id, proposed_parent_container_id=getPlacementCandidates.parent_container_id)>
					<!--- validateContainerPlacement's returnformat="json" means it can come back as a JSON
						string rather than a native struct even on this in-process call -- every existing
						caller of it/validateContainerRetype elsewhere in the codebase guards for this the
						same way --->
					<cfif isSimpleValue(local.placementResult)>
						<cfset local.placementResult = deserializeJSON(local.placementResult)>
					</cfif>
					<!--- A resolved parent ranking deeper than the resolved child is a strong signal that
						a scan dump's parent_barcode/child_barcode columns got transposed for this row --
						validateContainerPlacement's own CT6 rule already warns generically about a rank
						reversal, but its message is written for interactive moves, not a bulk upload, so
						it doesn't call out the transposition possibility specifically. Respects the same
						variable_rank exemption CT6 itself does, since rank_order isn't meaningful to
						compare for a variable-rank type. --->
					<cfset local.transpositionWarning = "">
					<cfif NOT local.placementResult.is_root_placement
						AND val(local.placementResult.child_variable_rank) EQ 0
						AND val(local.placementResult.parent_variable_rank) EQ 0
						AND isNumeric(local.placementResult.child_rank_order) AND isNumeric(local.placementResult.parent_rank_order)
						AND val(local.placementResult.parent_rank_order) GT val(local.placementResult.child_rank_order)>
						<cfset local.transpositionWarning = "Possible column transposition: resolved parent type '#local.placementResult.parent_type#' (rank #local.placementResult.parent_rank_order#) ranks deeper than resolved child type '#local.placementResult.child_type#' (rank #local.placementResult.child_rank_order#) -- check whether parent_barcode and child_barcode were swapped for this row.">
					</cfif>
					<cfif local.placementResult.severity EQ "block">
						<cfquery name="setBlockedPlacement" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
							UPDATE cf_temp_cont_edit
							SET status = concat(nvl2(status, status || '; ', ''), 'placement_blocked, ' || <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ArrayToList(local.placementResult.blocks,'; ')#">),
								placement_severity = 'block'
							WHERE key = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#getPlacementCandidates.key#">
						</cfquery>
					<cfelseif local.placementResult.severity EQ "warn" OR len(local.transpositionWarning) GT 0>
						<cfset local.warnMessages = local.placementResult.warnings>
						<cfif len(local.transpositionWarning) GT 0>
							<cfset ArrayAppend(local.warnMessages, local.transpositionWarning)>
						</cfif>
						<cfquery name="setWarnPlacement" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
							UPDATE cf_temp_cont_edit
							SET placement_severity = 'warn',
								placement_message = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ArrayToList(local.warnMessages,'; ')#">
							WHERE key = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#getPlacementCandidates.key#">
						</cfquery>
					</cfif>
				</cfloop>

				<cfquery name="data" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					SELECT CONTAINER_UNIQUE_ID, PARENT_UNIQUE_ID, CONTAINER_TYPE, CONTAINER_NAME, DESCRIPTION, REMARKS, WIDTH,
						HEIGHT, LENGTH, NUMBER_POSITIONS, CONTAINER_ID, PARENT_CONTAINER_ID, STATUS, PLACEMENT_SEVERITY, PLACEMENT_MESSAGE
					FROM cf_temp_cont_edit
					WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
					ORDER BY key
				</cfquery>
				<cfquery name="pf" dbtype="query">
					SELECT count(*) c
					FROM data
					WHERE status is not null
				</cfquery>
				<cfquery name="warnOnly" dbtype="query">
					SELECT count(*) c
					FROM data
					WHERE status is null
						AND placement_severity = 'warn'
				</cfquery>
				<cfquery name="anyWarn" dbtype="query">
					SELECT count(*) c
					FROM data
					WHERE placement_severity = 'warn'
				</cfquery>
				<h3 class="mt-3">
					<cfif pf.c gt 0>
						There is a problem with #pf.c# of #data.recordcount# row(s) (<a href="/tools/BulkloadContEditParent.cfm?action=dumpProblems">download</a>). See the STATUS column. Fix the problems in the data and <a href="/tools/BulkloadContEditParent.cfm" class="text-danger">start again</a>.
					<cfelseif warnOnly.c gt 0>
						<span class="badge badge-warning">Warning</span> Validation found #warnOnly.c# placement warning(s) — see the PLACEMENT WARNING column below. You may <a href="/tools/BulkloadContEditParent.cfm?action=load" class="btn-link font-weight-lessbold">load anyway</a>, or <a href="/tools/BulkloadContEditParent.cfm" class="text-danger">fix and start again</a>.
					<cfelse>
						<span class="text-success">Validation checks passed.</span> Look over the table below and <a href="/tools/BulkloadContEditParent.cfm?action=load" class="btn-link font-weight-lessbold">click to continue</a> if it all looks good. Or, <a href="/tools/BulkloadContEditParent.cfm" class="text-danger">start again</a>.
					</cfif>
				</h3>
				<cfif anyWarn.c gt 0>
					<div class="alert alert-warning py-2 px-3 small">
						<strong>About Placement Warnings:</strong> the PLACEMENT WARNING column flags a proposed placement that doesn't match the usual expectations for that container type -- for example, an unusual parent/child combination, a container type that's normally expected to hold only one specimen but already holds one, or an unusual nesting depth. It is not blocked, since an unusual placement is sometimes intentional. #anyWarn.c# of #data.recordcount# row(s) have a placement warning. <strong>Check each flagged row carefully before loading</strong> -- if the container unique ID is not actually the one you intended for that row, fix it and validate again.
					</div>
				</cfif>
				<table class='px-0 sortable small table table-responsive table-striped d-lg-table'>
				<thead class="thead-light">
					<tr>
						<th>STATUS</th>
						<th>PLACEMENT WARNING</th>
						<th>CONTAINER_UNIQUE_ID</th>
						<th>PARENT_UNIQUE_ID</th>
						<th>CONTAINER_TYPE</th>
						<th>CONTAINER_NAME</th>
						<th>DESCRIPTION</th>
						<th>REMARKS</th>
						<th>WIDTH</th>
						<th>HEIGHT</th>
						<th>LENGTH</th>
						<th>NUMBER_POSITIONS</th>
						<th>CONTAINER_ID</th>
						<th>PARENT_CONTAINER_ID</th>
					</tr>
				<tbody>
					<cfloop query="data">
						<tr>
							<td><cfif len(data.status) eq 0>Cleared to load<cfelse><strong>#data.status#</strong></cfif></td>
							<td><cfif data.placement_severity EQ "warn"><span class="badge badge-warning mr-1">Warning</span>#data.placement_message#</cfif></td>
							<td>#data.CONTAINER_UNIQUE_ID#</td>
							<td>#data.PARENT_UNIQUE_ID#</td>
							<td>#data.CONTAINER_TYPE#</td>
							<td>#data.CONTAINER_NAME#</td>
							<td>#data.DESCRIPTION#</td>
							<td>#data.REMARKS#</td>
							<td>#data.WIDTH#</td>
							<td>#data.HEIGHT#</td>
							<td>#data.LENGTH#</td>
							<td>#data.NUMBER_POSITIONS#</td>
							<td>#data.CONTAINER_ID#</td>
							<td>#data.PARENT_CONTAINER_ID#</td>
						</tr>
					</cfloop>
				</tbody>
			</table>
		</cfoutput>
	</cfif>
	<!-------------------------------------------------------------------------------------------->
	<cfif variables.action is "load">
		<h2 class="h4">Third step: Apply changes.</h2>
		<cfparam name="session.bulkUploadType" default="csv">
		<cfoutput>
			<cftransaction>
				<cfquery name="getTempData" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					SELECT * FROM cf_temp_cont_edit
					WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>
				<cftry>
					<cfset stage = "containerType">
					<cfset container_type_updates = 0>
					<cfset problem_key = "">
					<!--- a scan-dump batch never provides container_type at all (it's reparent-only) --
						skip this loop entirely rather than blanking every touched container's type --->
					<cfif session.bulkUploadType NEQ "scanDump">
						<cfloop query="getTempData">
							<cfset problem_key = getTempData.key>
							<cfquery name="updateContainer" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="updateContainer_result">
								UPDATE
									container
								SET
									CONTAINER_TYPE= <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#CONTAINER_TYPE#">
								WHERE
									CONTAINER_ID= <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#CONTAINER_ID#">
							</cfquery>
							<cfset container_type_updates = container_type_updates + updateContainer_result.recordcount>
						</cfloop>
					</cfif>
					<cfset problem_key = "">
					<cfset stage = "containerUpdate">
					<cfset container_updates = 0>
					<cfloop query="getTempData">
						<cfset problem_key = getTempData.key>
						<!--- a scan-dump row only ever identifies the two containers involved and,
							optionally, its own historical timestamp -- it never provides label,
							description, remarks, or dimensions, so those must not be touched here
							the way a full CSV edit touches them (which would otherwise blank out
							whatever a container already had). --->
						<cfquery name="updateContainer" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="updateContainer_result">
							UPDATE
								container
							SET
								<cfif session.bulkUploadType NEQ "scanDump">
									label=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#CONTAINER_NAME#">,
									DESCRIPTION=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#DESCRIPTION#">,
								</cfif>
								<!--- a barcode scan-dump row carries its own historical placement timestamp;
									an ordinary CSV row has none, and keeps using the load time as always --->
								<cfif len(#SCAN_TIMESTAMP#) gt 0>
									PARENT_INSTALL_DATE=<cfqueryparam cfsqltype="CF_SQL_TIMESTAMP" value="#SCAN_TIMESTAMP#">
								<cfelse>
									PARENT_INSTALL_DATE=sysdate
								</cfif>
								<cfif session.bulkUploadType NEQ "scanDump">
									,CONTAINER_REMARKS=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#remarks#">
									<cfif len(#WIDTH#) gt 0>
										,WIDTH=<cfqueryparam cfsqltype="CF_SQL_DECIMAL" scale="4" value="#WIDTH#">
									</cfif>
									<cfif len(#HEIGHT#) gt 0>
										,HEIGHT=<cfqueryparam cfsqltype="CF_SQL_DECIMAL" scale="4" value="#HEIGHT#">
									</cfif>
									<cfif len(#LENGTH#) gt 0>
										,LENGTH=<cfqueryparam cfsqltype="CF_SQL_DECIMAL" scale="4" value="#LENGTH#">
									</cfif>
									<cfif len(#NUMBER_POSITIONS#) gt 0>
										,NUMBER_POSITIONS=<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#NUMBER_POSITIONS#">
									</cfif>
								</cfif>
								<cfif len(#parent_container_id#) gt 0>
									,parent_container_id=<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#parent_container_id#">
								</cfif>
							WHERE
								CONTAINER_ID=<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#CONTAINER_ID#">
						</cfquery>
						<cfset container_updates = container_updates + updateContainer_result.recordcount>
					</cfloop>
					<cfif container_updates GT 1><cfset plural="s"><cfelse><cfset plural=""></cfif>
					<h3 class="mt-4">Updated #container_updates# container#plural#.</h3>
					<h3 class="text-success">Success, changes applied.</h3>
					<!--- TODO: Link to specimen search, when that supports containers --->
					<cftransaction action="commit">
				<cfcatch>
					<cftransaction action="rollback">
					<cfif stage EQ "containerType">
						<h3>There was a problem updating container types.</h3>
					<cfelse>
						<h3>There was a problem updating the containers.</h3>
					</cfif>
					<cfquery name="getProblemData" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
						SELECT container_unique_id,parent_unique_id,container_type,container_name, status 
						FROM cf_temp_cont_edit 
						WHERE key = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#problem_key#">
					</cfquery>
					<h3>Error updating row (#container_updates + 1#): #cfcatch.message#</h3>
					<table class='sortable table table-responsive table-striped d-lg-table'>
						<thead>
							<tr>
								<th>BULKLOADING&nbsp;STATUS</th>
								<th>container_unique_id</th>
								<th>parent_unique_id</th>
								<th>container_type</th>
								<th>container_name</th>
							</tr> 
						</thead>
						<tbody>
							<cfloop query="getProblemData">
								<tr>
									<td><cfif len(getProblemData.status) eq 0>Cleared to load<cfelse><strong>#getProblemData.status#</strong></cfif></td>
									<td>#getProblemData.container_unique_id#</td>
									<td>#getProblemData.parent_unique_id#</td>
									<td>#getProblemData.container_type#</td>
									<td>#getProblemData.container_name#</t
								></tr> 
							</cfloop>
						</tbody>
					</table>
				</cfcatch>
				</cftry>
			</cftransaction>
			<!--- cleanup --->
			<cfquery name="clearTempTable" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="clearTempTable_result">
				DELETE FROM cf_temp_cont_edit 
				WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
			</cfquery>
		</cfoutput>
	</cfif>
</main>
<cfinclude template="/shared/_footer.cfm">
