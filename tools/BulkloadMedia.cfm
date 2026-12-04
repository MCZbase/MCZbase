<!--- tools/BulkloadMedia.cfm add media in bulk.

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

Reading the uploaded file, checking the rows and loading them are run in short batches by
/tools/js/bulkloadMedia.js calling /tools/component/bulkloadMedia.cfc, so long spreadsheets do not time out.
--->

<!--- The page can submit with action either as a form post parameter or as a url parameter, obtain either into variable scope. --->
<cfparam name="url.action" default="">
<cfparam name="form.action" default="">
<cfparam name="url.path" default="">
<!--- on the validation results, show every relationship and label column rather than only those the file used --->
<cfparam name="url.showAllColumns" default="false">
<cfset variables.showAllColumns = false>
<cfif url.showAllColumns IS "true">
	<cfset variables.showAllColumns = true>
</cfif>
<cfif len(url.action) GT 0><cfset variables.action = url.action></cfif>
<cfif len(form.action) GT 0><cfset variables.action = form.action></cfif>

<!--- the batch steps run in their own requests; this covers counting the rows of a large upload --->
<cfsetting requestTimeOut = "180" />

<!--- Fields of the bulkloader sheet, defined in the backing component --->
<cfset variables.bulkloadMediaComponent = createObject("component","tools.component.bulkloadMedia")>
<cfset variables.bulkloadConfig = variables.bulkloadMediaComponent.getBulkloadConfig()>
<cfset NUMBER_OF_LABEL_VALUE_PAIRS = variables.bulkloadConfig.NUMBER_OF_LABEL_VALUE_PAIRS>
<cfset NUMBER_OF_RELATIONSHIP_PAIRS = variables.bulkloadConfig.NUMBER_OF_RELATIONSHIP_PAIRS>
<cfset fieldlist = variables.bulkloadConfig.fieldlist>
<cfset requiredfieldlist = variables.bulkloadConfig.requiredfieldlist>
<cfset DEFAULT_MEDIA_LICENSE_ID = variables.bulkloadConfig.DEFAULT_MEDIA_LICENSE_ID>
<cfset DEFAULT_MASK_MEDIA = variables.bulkloadConfig.DEFAULT_MASK_MEDIA>
<cfset BATCH_SECONDS = variables.bulkloadConfig.BATCH_SECONDS>
<cfset LOAD_ROWS_PER_TRANSACTION = variables.bulkloadConfig.LOAD_ROWS_PER_TRANSACTION>
<cfset UNCHECKED_LINK_WARNING = variables.bulkloadConfig.UNCHECKED_LINK_WARNING>
<cfset UNREAD_DIMENSIONS_WARNING = variables.bulkloadConfig.UNREAD_DIMENSIONS_WARNING>
<!--- At most this many rows are shown in the table of validation results --->
<cfset VALIDATION_ROWS_SHOWN = 1000>
<!--- Directories under specimen_images given in url.path must not climb out of it --->
<cfset variables.pathIsSafe = true>
<cfif Find("..", url.path) GT 0>
	<cfset variables.pathIsSafe = false>
</cfif>

<!--- special case handling to dump problem data as csv --->

<cfif isDefined("variables.action") AND variables.action is "dumpProblems">
	<cfset separator = "">
	<cfquery name="getProblemData" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getProblemData_result">
		SELECT 
			TRIM(REGEXP_REPLACE(REGEXP_REPLACE( status, '</?\w+((\s+\w+(\s*=\s*(".*?"|''.*?''|[^''">\s]+))?)+\s*|\s*)/?>', NULL, 1, 0, 'im'), ' {2,}', ' ')) AS STATUS, 
			WARNING,
			MEDIA_URI,MIME_TYPE,MEDIA_TYPE,PREVIEW_URI,SUBJECT,MADE_DATE,DESCRIPTION,MEDIA_LICENSE_ID,MASK_MEDIA,
			<!--- each pair ends with a comma, as the label columns follow; without it Oracle reads the next column as an alias --->
			<cfloop from="1" to="#NUMBER_OF_RELATIONSHIP_PAIRS#" index="rpi">
				MEDIA_RELATIONSHIP_#rpi#,MEDIA_RELATED_TO_#rpi#,
			</cfloop>
			<cfloop from="1" to="#NUMBER_OF_LABEL_VALUE_PAIRS#" index="lpi">
				#separator#MEDIA_LABEL_#lpi#,LABEL_VALUE_#lpi#
				<cfset separator = ",">
			</cfloop>
		FROM cf_temp_media 
		WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
		ORDER BY key
	</cfquery>
	<!--- statuses hold the user's values encoded for html; the tags are removed above, the entities here --->
	<cfloop query="getProblemData">
		<cfset QuerySetCell(getProblemData, "STATUS", decodeForHtml(getProblemData.status), getProblemData.currentRow)>
	</cfloop>
	<cfinclude template="/shared/component/functions.cfc">
	<cfset csv = queryToCSV(getProblemData)>
	<cfheader name="Content-Type" value="text/csv">
	<cfoutput>#csv#</cfoutput>
	<cfabort>
</cfif>
<!--- end special case dump of problems --->

		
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

<!--- special case handling to produce bulkloader sheet for files without media records in a directory --->
<cfif isDefined("variables.action") AND variables.action is "getFileList">
	<cfif len(url.path) EQ 0>
		<cfthrow message="Missing required parameter path.">
	</cfif>
	<cfif NOT variables.pathIsSafe OR NOT DirectoryExists("#Application.webDirectory#/specimen_images/#url.path#")>
		<cfthrow message="Error: Directory not found.">
	</cfif>
	<cfset csv = "">
	<cfset separator = "">
	<cfloop list="#fieldlist#" index="field" delimiters=",">
		<cfset csv='#csv##separator#"#field#"'>
		<cfset separator = ",">
	</cfloop>
	<cfheader name="Content-Type" value="text/csv">
	<cfoutput>#csv##chr(13)##chr(10)#</cfoutput>
	<cfquery name="knownMedia" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="knownMedia_result">
		SELECT 
			auto_path, auto_filename
		FROM
			media
		WHERE
			auto_path = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="/specimen_images/#url.path#/">
	</cfquery>
	<!--- matched by whole name; a list search would also match a file whose name is part of a known one --->
	<cfset knownFiles = StructNew()>
	<cfloop query="knownMedia">
		<cfset knownFiles[knownMedia.auto_filename] = true>
	</cfloop>
	<cfset allFiles = DirectoryList("#Application.webDirectory#/specimen_images/#url.path#",false,"query","","datelastmodified DESC","file")>
	<!--- DirectoryList as query returns: Attributes, DateLastModified, Directory, Link, Mode, Name, Size, Type --->
	<!--- the sheet gives the first five columns; the rest of the fieldlist columns are left empty --->
	<cfset emptyFields = RepeatString(',""', ListLen(fieldlist) - 5)>
	<cfset numberUnknown = 0>
	<cfloop query="allFiles">
		<cfset csv = "">
		<cfif NOT structKeyExists(knownFiles, allFiles.Name)>
			<cfset localPath = Replace(allFiles.Directory,'#Application.webDirectory#','')>
			<cfset mimetype = FileGetMimeType("#allFiles.Directory#/#allFiles.Name#")>
			<cfset media_type = "">
			<cfif FindNoCase('image',mimetype) GT 0><cfset media_type="image"></cfif>
			<cfif FindNoCase('audio',mimetype) GT 0><cfset media_type="audio"></cfif>
			<cfif FindNoCase('video',mimetype) GT 0><cfset media_type="video"></cfif>
			<cfset madedate = "">
			<cftry>
				<cfif mimetype EQ "image/jpeg">
					<cfset targetFileName = "#allFiles.Directory#/#allFiles.Name#" >
					<cfimage source="#targetFileName#" name="image">
					<cfset madedate = ImageGetEXIFTag(image,'Date/Time') >
					<cfif Find(":",madedate) GT 0>
						<cfset madedate = replace(left(madedate,10),":","-","all")>
					</cfif>
				</cfif>
			<cfcatch>
				<!--- just consume any exception --->
			</cfcatch>
			</cftry>
			<cfif NOT isDefined("madedate")><cfset madedate = ""></cfif>  
			<!--- quotes inside a csv value are doubled --->
			<cfset csv = csv & '"' & Replace("https://mczbase.mcz.harvard.edu#localPath#/#allFiles.Name#", '"', '""', "all") & '","#mimetype#","#media_type#","","#Replace(madedate, '"', '""', "all")#"'>
			<cfset csv = csv & emptyFields>
			<cfoutput>#csv##chr(13)##chr(10)#</cfoutput>
		</cfif>
	</cfloop>
	<cfabort>
</cfif>

<!--- begin normal page delivery --->
<cfset pageTitle = "BulkloadMedia">
<cfinclude template="/shared/_header.cfm">
<cfinclude template="/tools/component/csv.cfc" runOnce="true"><!--- for common csv testing functions --->
<cfif not isDefined("variables.action") OR len(variables.action) EQ 0>
	<cfset variables.action="nothing">
</cfif>
	
	
<main class="container-fluid px-5 py-3" id="content">
	<h1 class="h2 mt-2">Bulkload Media </h1>

<!------------------------------------------------------->
	
	<cfif #variables.action# is "nothing">
		<cfoutput>
			<p>This tool adds media records. The media can be related to records that have to be in MCZbase prior to uploading this csv. Duplicate columns will be ignored. Some of the values must appear as they do on the controlled vocabulary lists.  For media on the shared storage, you may <a href="/tools/BulkloadMedia.cfm?action=pickTopDirectory">create a bulkloader sheet</a> from files that have no media record.  For very large image files you may include height and width attributes to skip automatic calculation if that is too slow.
			</p>
			<h2 class="h4">Use Template to Load Data</h2>
			<button type="button" class="btn btn-xs btn-secondary float-left mr-3" id="copyButton">Copy Column Headers</button>
			<div id="template" class="my-1 mx-0">
				<label for="templatearea" class="data-entry-label" style="line-height: inherit;">
					Copy this header line, paste it into a blank worksheet, and save it as a .csv file or <a href="/tools/#pageTitle#.cfm?action=getCSVHeader" class="font-weight-bold">download</a> a template.
				</label>
				<textarea style="height: 60px;" cols="90" id="templatearea" class="mb-1 w-100 data-entry-textarea small">#fieldlist#</textarea>
			</div>
			<div class="accordion" id="accordionID1">
				<div class="steps card bg-light">
					<div class="card-header" id="headingID1">
						<h3 class="h5 my-0">
							<button type="button" class="headerLnk text-left w-100" data-toggle="collapse" data-target="##IDPane1" aria-expanded="false" aria-controls="IDPane1">
							Steps for Bulkloading
							</button>
						</h3>
					</div>
					<div id="IDPane1" class="collapse" aria-labelledby="headingID1" data-parent="##accordionID1">
						<div class="accordion-body">			
							<dl class="pt-2 px-3">
								<dt class="float-left px-2">Preparation:</dt><dd class="px-5 mx-3">Prepare a spreadsheet for bulkload.</dd>
									<ul class="px-5 mx-3">
										<li>Create a spreadsheet with the appropriate column headers (you can use the <a href="/tools/BulkloadMedia.cfm?action=getCSVHeader">template</a>). Make sure that the required fields are included. </li>
										<li>Ensure MEDIA_URI and PREVIEW_URI fields contain media that exists on the shared drive or external URL. A preview_URI will be created from the media_URI if one is not provided. This gives you the opportunity to pick a representative image (or part of the larger image) that is clearly visible.</li>
										<li>For media on the shared storage, you may <a href="/tools/BulkloadMedia.cfm?action=pickTopDirectory">create a bulkloader sheet</a> from files that have no media record.</li>
										<li>Check to see that records exist for the relationships fields (e.g., cataloged_item, agent, collecting_event).</li>
									</ul>
								<dt class="float-left px-2">Step 1:</dt>
									<dd class="px-5 mx-3">Upload a comma-delimited text file (csv). It is best to work in a spreadsheet application and then save a sheet as a CSV file (using save options to make sure that formatting choices are retained). You can go back to the spreadsheet to make the changes and save it again to a CSV with another filename if changes are needed.</dd>
								<dt class="float-left px-2">Step 2:</dt>
									<dd class="px-5 mx-3">Validation. Check the table of data. If there are validation problems, you may download the data as a spreadsheet including the validation messages.</dd>
								<dt class="float-left px-2">Step 3:</dt>
									<dd class="px-5 mx-3">Load the data. </dd>
							</dl>
						</div>
					</div>
				</div>
				<div class="desc card bg-light">
					<div class="card-header" id="headingID2">
						<h3 class="h5 my-0">
							<button type="button" class="headerLnk text-left w-100" data-toggle="collapse" data-target="##IDPane2" aria-expanded="false" aria-controls="IDPane2">
								Data Entry Instructions per Column
							</button>
						</h3>
					</div>
					<div id="IDPane2" class="collapse" aria-labelledby="headingID2" data-parent="##accordionID1">
						<div class="card-body" id="IDCardBody">
							<p class="px-3 pt-2"> Columns in <span class="text-danger">red</span> are required; others are optional.</p>
							<ul class="mb-4 h5 font-weight-normal list-group mx-3">
								<cfloop list="#fieldlist#" index="field" delimiters=",">
									<cfquery name = "getComments"  datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#"  result="getComments_result">
										SELECT comments
										FROM sys.all_col_comments
										WHERE 
											owner = 'MCZBASE'
											and table_name = 'CF_TEMP_MEDIA'
											and column_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ucase(field)#" />
									</cfquery>
									<cfset comment = "">
									<cfif getComments.recordcount GT 0>
										<cfset comment = getComments.comments>
									</cfif>
									<!--- required is told by color, so screen readers are told in hidden text; aria-label on a span is not allowed and would hide the column name --->
									<cfset requiredText = "">
									<cfif ListFindNoCase(requiredfieldlist,field,",") GT 0>
										<cfset class="text-danger">
										<cfset requiredText = "<span class=""sr-only""> (required)</span>">
									<cfelse>
										<cfset class="text-dark">
									</cfif>
									<li class="pb-1 mx-3">
										<span class="#class# font-weight-lessbold">#field##requiredText#: </span> <span class="text-secondary">#comment#</span>
									</li>
								</cfloop>
							</ul>
						</div>
					</div>
				</div>
										
				<div class="vocab card bg-light">
					<div class="card-header" id="headingID3">
						<h3 class="h5 my-0">
							<button type="button" class="headerLnk text-left w-100" data-toggle="collapse" data-target="##IDPane3" aria-expanded="false" aria-controls="IDPane3">
							Controlled Vocabulary Lists
							</button>
						</h3>
					</div>
					<div id="IDPane3" class="collapse" aria-labelledby="headingID3" data-parent="##accordionID1">
						<div class="accordion-body">
							<p class="px-3 pt-3 mb-0">Find controlled vocabulary in MCZbase.</p>
							<ul class="list-group pt-1 pb-2 px-3 list-group-horizontal-md">
								<li class="list-group-item font-weight-lessbold">
									<a href="/vocabularies/ControlledVocabulary.cfm?table=CTMEDIA_LABEL">MEDIA_LABEL</a> </li> <span class="mt-1 d-none d-md-inline-block"> | </span>
								<li class="list-group-item font-weight-lessbold">
									<a href="/vocabularies/ControlledVocabulary.cfm?table=CTMEDIA_RELATIONSHIP">MEDIA_RELATIONSHIP</a></li> <span class="mt-1 d-none d-md-inline-block"> | </span>
								<li class="list-group-item font-weight-lessbold">
									<a href="/vocabularies/ControlledVocabulary.cfm?table=CTMEDIA_TYPE">MEDIA_TYPE</a> </li><span class="mt-1 d-none d-md-inline-block"> | </span>
								<li class="list-group-item font-weight-lessbold">
									<a href="/vocabularies/ControlledVocabulary.cfm?table=CTMIME_TYPE">MIME_TYPE</a> </li><span class="mt-1 d-none d-md-inline-block"> | </span>
								<li class="list-group-item font-weight-lessbold">
									<a href="/vocabularies/ControlledVocabulary.cfm?table=CTMEDIA_LICENSE">MEDIA_LICENSE</a>
								</li>
							</ul>
						</div>
					</div>
				</div>
										
			
										
				<div class="rels card bg-light">
					<div class="card-header" id="headingID4">
						<h3 class="h5 my-0">
							<button type="button" class="headerLnk text-left w-100" data-toggle="collapse" data-target="##IDPane4" aria-expanded="false" aria-controls="IDPane4">
								Media Relationship Entries
							</button>
						</h3>
					</div>
					<div id="IDPane4" class="collapse" aria-labelledby="headingID4" data-parent="##accordionID1">
						<div class="accordion-body">			
							<!--- Load from code table, lookup primary key for target table and display that for all media relationships --->
							<!--- Add configuration for additional fields this bulkloader supports --->
							<cfset alsoSupported = StructNew()>
							<cfset alsoSupported['agent']="AGENT_NAME">
							<cfset alsoSupported['cataloged_item']="GUID">
							<cfset alsoSupported['specimen_part']="PART CONTAINER BARCODE, or GUID">
							<cfset alsoSupported['underscore_collection']="COLLECTION_NAME">
							<cfset alsoSupported['project']="PROJECT_NAME">
							<cfset alsoSupported['accn']="ACCN_NUMBER">
							<cfset alsoSupported['deaccession']="DEACC_NUMBER">
							<cfset alsoSupported['loan']="LOAN_NUMBER">
							<cfset alsoSupported['borrow']="BORROW_NUMBER">
							<cfset alsoSupported['container']="BARCODE or LABEL">
							<cfquery name="getRelationshipTypes" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getRelationshipTypes_result">
								SELECT
									media_relationship, description, label, auto_table, cols.column_name as primary_key
								FROM
									ctmedia_relationship, all_cons_columns cols, all_constraints cons
								WHERE 
									upper(ctmedia_relationship.auto_table) = cols.table_name
									and cons.constraint_type = 'P'
									AND cons.constraint_name = cols.constraint_name
									AND cons.owner = cols.owner
									and cons.owner='MCZBASE'
									AND cols.position = 1
								ORDER BY auto_table
							</cfquery>
							<p class="px-3 pt-3 pb-2 mb-0"><b>Note:</b> Special case for media bulkloads of media related to accessions: If making a relationship to an accession, use the ACCN_NUMBER, but prefix it with an A, soley for the purpose of this bulkload, for example, enter A23252 for accession number 23252 (or use the TRANSACTION_ID, prefixed with a T)</p>
							<table class="table table-responsive small table-striped mx-3 mb-4">
								<thead class="thead-light">
									<tr>
										<th>Table</th>
										<th>Relationship</th>
										<th>Keys</th>
									</tr>
								</thead>
								<tbody>
									<cfloop query="getRelationshipTypes">
										<tr>	
											<td>#getRelationshipTypes.auto_table#</td>
											<td>#getRelationshipTypes.media_relationship#</td>
											<cfif #getRelationshipTypes.auto_table# EQ "accn" >
												<!--- transaction_id and accn_number are both integers: only use accn_number --->
												<td>ACCN_NUMBER, prefixed with A, or TRANSACTION_ID, prefixed with at T.</td>
											<cfelse>
												<cfset also = "">
												<cfif StructKeyExists(alsoSupported,"#getRelationshipTypes.auto_table#")>
													<cfset also = " or " & alsoSupported["#getRelationshipTypes.auto_table#"]>
												</cfif>
												<td>#getRelationshipTypes.primary_key##also#</td>
											</cfif>
										</tr>	
									</cfloop>
								</tbody>
							</table>	
						</div>
					</div>
				</div>
								
				<div class="license card bg-light">
					<div class="card-header" id="headingID5">
						<h3 class="h5 my-0">
							<button type="button" class="headerLnk text-left w-100" data-toggle="collapse" data-target="##IDPane5" aria-expanded="false" aria-controls="IDPane5">
								Media Licenses
							</button>
						</h3>
					</div>
					<div id="IDPane5" class="collapse" aria-labelledby="headingID5" data-parent="##accordionID1">
						<div class="accordion-body">
							<cfquery name="getMediaLicences" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getMediaLicences_result">
								SELECT media_license_id, display, description, uri 
								FROM ctmedia_license
								ORDER BY media_license_id
							</cfquery>
							<p class="px-3 py-2 mb-0">The MEDIA_LICENSE_ID should be entered using the numeric codes below. If omitted this will default to the &quot;1 - MCZ Permissions &amp; Copyright&quot; license.</p>
							<h4 class="small90 pl-3">Media License Codes:</h4>
							<dl class="pl-3 mb-4">
								<cfloop query="getMediaLicences">
									<dt class="btn-secondary"><span class="badge badge-light">#getMediaLicences.media_license_id# </span> #getMediaLicences.display#</dt> <dd>#getMediaLicences.description#</dd>
								</cfloop>
							</dl>
						</div>
					</div>
				</div>
								
				<div class="mask card mb-2 bg-light">
					<div class="card-header" id="headingID6">
						<h3 class="h5 my-0">
							<button type="button" class="headerLnk text-left w-100" data-toggle="collapse" data-target="##IDPane6" aria-expanded="false" aria-controls="IDPane6">
								Mask Media
							</button>
						</h3>
					</div>
					<div id="IDPane6" class="collapse" aria-labelledby="headingID6" data-parent="##accordionID1">
						<div class="accordion-body">
							<p class="px-4 my-3">To mark media as hidden from the public, enter 1 in the MASK_MEDIA column. Enter zero or leave blank for public media.</p>
						</div>
					</div>
				</div>
			</div>
			<div class="">
				<h2 class="h4 mt-4">Upload a comma-delimited text file (csv)</h2>
				<form name="getFiles" method="post" enctype="multipart/form-data" action="/tools/#pageTitle#.cfm">
					<div class="form-row border rounded p-2">
						<input type="hidden" name="action" value="getFile">
						<div class="col-12 col-md-4">
							<label for="fileToUpload" class="data-entry-label">File to bulkload:</label> 
							<input type="file" name="FiletoUpload" id="fileToUpload" class="data-entry-input p-0 m-0">
						</div>
						<div class="col-12 col-md-3">
							<label for="characterSet" class="data-entry-label">Character Set:</label> 
							<select name="characterSet" id="characterSet" required class="data-entry-select reqdClr">
								<option selected></option>
								<option value="utf-8" >utf-8</option>
								<option value="iso-8859-1">iso-8859-1</option>
								<option value="windows-1252">windows-1252 (Win Latin 1)</option>
								<option value="MacRoman">MacRoman</option>
								<option value="x-MacCentralEurope">Macintosh Latin-2</option>
								<option value="windows-1250">windows-1250 (Win Eastern European)</option>
								<option value="windows-1251">windows-1251 (Win Cyrillic)</option>
								<option value="utf-16">utf-16</option>
								<option value="utf-32">utf-32</option>
							</select>
						</div>
						<div class="col-12 col-md-3">
							<label for="format" class="data-entry-label">Format:</label> 
							<select name="format" id="format" required class="data-entry-select reqdClr">
								<option value="DEFAULT" selected >Standard CSV</option>
								<option value="TDF">Tab Separated Values</option>
								<option value="EXCEL">CSV export from MS Excel</option>
								<option value="RFC4180">Strict RFC4180 CSV</option>
								<option value="ORACLE">Oracle SQL*Loader CSV</option>
								<option value="MYSQL">CSV export from MYSQL</option>
							</select>
						</div>
						<div class="col-12 col-md-2">
							<!--- spacer to line the button up with the fields; the button is named by its value --->
							<span class="data-entry-label d-block">&nbsp;</span>
							<input type="submit" id="submitButton" value="Upload this file" class="btn btn-primary btn-xs">
						</div>
					</div>
				</form>
			</div>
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

	<cfif #variables.action# is "getFile">

		<!--- get form variables --->
		<cfparam name="form.fileToUpload" default="">
		<cfparam name="form.format" default="DEFAULT">
		<cfparam name="form.characterSet" default="utf-8">
		<cfset variables.fileToUpload = form.fileToUpload>
		<cfset variables.format = form.format>
		<cfset variables.characterSet = form.characterSet>

		<cfoutput>
			<h2 class="h4">First step: Reading data from CSV file.</h2>
			<!--- Compare the numbers of headers expected against provided in CSV file --->
			<!--- Set some constants to identify error cases in cfcatch block --->
			<cfset NO_COLUMN_ERR = "<p>One or more required fields are missing in the header line of the csv file. <br>Missing fields: </p>"><!--- " --->
			<cfset DUP_COLUMN_ERR = "<p>One or more columns are duplicated in the header line of the csv file.<p>"><!--- " --->
			<cfset NO_HEADER_ERR = "<p>No header line found, csv file appears to be empty.</p>"><!--- " --->
			<cfset table_name = "CF_TEMP_MEDIA">
			<cfset columnPanelOpen = false>
			<cftry>
				<!--- cleanup any incomplete work by the same user, waiting for any batch of an earlier upload that is
					still running, so it can not add that upload's rows after they are cleared --->
				<cflock name="#variables.bulkloadMediaComponent.batchLockName()#" type="exclusive" timeout="60">
					<cfquery name="killOld" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="killOld_result">
						DELETE FROM cf_temp_media
						WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
					</cfquery>
					<!--- and the progress of any earlier upload, set again below once this file's header has been checked --->
					<cfset structDelete(session, "bulkloadMedia")>
				</cflock>
				<!---
				<cfquery name="killOld" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					DELETE FROM cf_temp_media_relations
					WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>
				<cfquery name="killOld" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					DELETE FROM cf_temp_media_labels 
					WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>
				--->

				<cfset variables.foundHeaders =""><!--- populated by loadCsvFile --->
				<cfset variables.size=""><!--- populated by loadCsvFile --->
				<cfset iterator = loadCsvFile(FileToUpload=variables.fileToUpload,format=variables.format,characterSet=variables.characterSet)>

				<!--- DELIBERATE LAYOUT, DO NOT CHANGE: the progress and outcome of reading the rows MUST sit below the list of
					columns in the file, never beside it (e.g. in a second column) or above it.  Users have to scroll through the
					whole column mapping to reach the result, which makes them look at whether the columns they expected were
					found and matched.  A layout that shows the result without scrolling invites skipping that check.
					The same layout is used in all of the bulkloaders. --->
				<div class="row">
					<div class="col-12 mt-4 mb-4">
						<!--- while the column list is open, an error in the header checks is shown below it, see cfcatch --->
						<cfset columnPanelOpen = true>
						<cfset columnPlural = "s">
						<cfif size EQ 1>
							<cfset columnPlural = "">
						</cfif>
						<h3 class="h5">Columns in the file</h3>
						<p>The file has #size# column#columnPlural#; the bulkloader has #ListLen(fieldList)#, of which #ListLen(requiredFieldList)# are required.</p>
						<!--- checkRequiredFields in csv.cfc reads colNameArray from the page rather than taking it as an argument --->
						<cfset variables.colNameArray = listToArray(ucase(variables.foundHeaders))>
						<!--- check for required fields in header line, list all fields, throw exception and fail if any required fields are missing --->
						<cfset reqFieldsResponse = checkRequiredFields(fieldList=fieldList,requiredFieldList=requiredFieldList,NO_COLUMN_ERR=NO_COLUMN_ERR,TABLE_NAME=TABLE_NAME)>

						<!--- additional columns are not checked with checkAdditionalFields in csv.cfc here: headerWarningHtml, below
							the column list, names them together with the missing half of any pair, and says what to do --->

						<!--- Identify duplicate columns and fail if found --->
						<cfset dupFieldsResponse = checkDuplicateFields(foundHeaders=variables.foundHeaders,DUP_COLUMN_ERR=DUP_COLUMN_ERR)>

						<!--- count the rows now, which also finds lines the parser can not read, before any row is loaded --->
						<cfset totalRows = 0>
						<cfloop condition="iterator.hasNext()">
							<cfset iterator.next()>
							<cfset totalRows = totalRows + 1>
						</cfloop>
						<!--- keep a copy of the upload, as the batches that read it into cf_temp_media run after this request --->
						<cfset stagingFile = variables.bulkloadMediaComponent.stagingFilePath()>
						<cfset fileCopy(variables.fileToUpload, stagingFile)>
						<cfset session.bulkloadMedia = variables.bulkloadMediaComponent.newBulkloadState(stagingFile, variables.format, variables.characterSet, variables.foundHeaders, variables.size, totalRows)>
						<cfset columnPanelOpen = false>
						<!--- below the column list on purpose, see the comment above --->
						#variables.bulkloadMediaComponent.headerWarningHtml(variables.foundHeaders, "mt-3")#
						<label for="stagingProgressBar" class="data-entry-label">Rows read from the CSV file</label>
						<progress id="stagingProgressBar" class="w-100" max="#max(totalRows,1)#" value="0"></progress>
						<output id="stagingProgressText" class="d-block">Working: <img src="/shared/images/indicator.gif" alt="" class="mr-1">Starting...</output>
						<div id="stagingResult" class="mt-3"></div>
					</div>
				</div>
				<script>
					$(document).ready(function() {
						runBulkloadMediaStaging("stagingProgressBar", "stagingProgressText", "stagingResult");
					});
				</script>
			<cfcatch>
				<cfif columnPanelOpen>
					<!--- the column list is open: the error goes below it, where the reading progress would have been (see
						the layout comment above); the matching tags close after the messages --->
					<section class="mt-3" aria-labelledby="readErrorHeading">
				</cfif>
				<h3 class="h5" id="readErrorHeading">
					Failed to read the CSV file.  Fix the errors in the file and <a href="/tools/BulkloadMedia.cfm">reload</a>.
				</h3>
				<cfif isDefined("arrResult")>
					<cfset foundHighCount = 0>
					<cfset foundHighAscii = "">
					<cfset foundMultiByte = "">
					<cfloop from="1" to ="#ArrayLen(arrResult[1])#" index="col">
						<cfset thisBit=arrResult[1][col]>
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
						<h3 class="h5">Found characters with unexpected encoding in the header row.  This is probably the cause of your error.</h3>
						<div>
							Showing #foundHighCount# examples. Did you select utf-16 or unicode for the encoding for a file that does not have multibyte encoding?
						</div>
						<ul class="pb-1 h4 list-unstyled">
							#foundHighAscii# #foundMultiByte#
						</ul>
					</cfif>
				</cfif>
				<!--- these messages are html built by csv.cfc from the expected column names, so are shown as they are --->
				<cfif Find("#NO_COLUMN_ERR#",cfcatch.message) GT 0>
					#cfcatch.message#
				<cfelseif Find("#DUP_COLUMN_ERR#",cfcatch.message) GT 0>
					#cfcatch.message#
				<cfelseif Find("IOException reading next record: java.io.IOException: (line 1) invalid char between encapsulated token and delimiter",cfcatch.message) GT 0>
					<ul class="py-1 h4 list-unstyled">
						<li>Unable to read headers in line 1.  Did you select CSV format for a tab delimited file?</li>
					</ul>
				<cfelseif Find("IOException reading next record: java.io.IOException: (line 1)",cfcatch.message) GT 0>
					<ul class="py-1 h4 list-unstyled">
						<cfif variables.format EQ "DEFAULT"><cfset fmt="CSV: Default Comma Separated values"><cfelse><cfset fmt="#variables.format#"></cfif>
						<li>Unable to read headers in line 1.  Does your file actually have the format #encodeForHtml(fmt)#?</li>
						<li>#encodeForHtml(cfcatch.message)#</li>
					</ul>
				<cfelseif Find("IOException reading next record: java.io.IOException:",cfcatch.message) GT 0>
					<ul class="py-1 h4 list-unstyled">
						<cfif variables.format EQ "DEFAULT"><cfset fmt="CSV: Default Comma Separated values"><cfelse><cfset fmt="#variables.format#"></cfif>
						<li>Unable to read a record from the file.  One or more lines may not be consistent with the specified format #encodeForHtml(fmt)#</li>
						<li>#encodeForHtml(cfcatch.message)#</li>
					</ul>
				<cfelse>
					<!--- any other error: a short message for the user, the full error in the MCZbase log --->
					#reportCsvReadError(cfcatch, variables.format, variables.characterSet)#
				</cfif>
				<cfif columnPanelOpen>
					<!--- a misspelled header may be the cause of a missing required column --->
					#variables.bulkloadMediaComponent.headerWarningHtml(variables.foundHeaders, "mt-3")#
					</section>
					</div>
					</div>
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
			<a name="loader" class="text-white">top</a>
		</cfoutput>
	</cfif>

<!------------------------------------------------------->

	<cfif variables.action IS "validate">
		<h2 class="h4 mb-3">Second step: Data Validation</h2>
		<cfoutput>
			<section class="mb-4" aria-labelledby="validateHeading">
				<h3 class="h5" id="validateHeading">Checking the rows in the bulkloader table</h3>
				<p>The rows are checked in batches of about #BATCH_SECONDS# seconds of work each, so the count below moves in steps, with pauses while slow links are checked; for a large file this may take a while. Keep this page open until the results are shown.</p>
				<label for="validateProgressBar" class="data-entry-label">Rows checked</label>
				<progress id="validateProgressBar" class="w-100" max="1" value="0"></progress>
				<output id="validateProgressText" class="d-block">Working: <img src="/shared/images/indicator.gif" alt="" class="mr-1">Running the checks that apply to all rows...</output>
				<div id="validateResult" class="mt-3"></div>
			</section>
			<script>
				$(document).ready(function() {
					runBulkloadMediaValidation("validateProgressBar", "validateProgressText", "validateResult");
				});
			</script>
		</cfoutput>
	</cfif>

<!------------------------------------------------------->

	<cfif variables.action IS "validationResults">
		<h2 class="h4 mb-3">Second step: Data Validation</h2>
		<cfoutput>
			<cfquery name="countData" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="countData_result">
				SELECT count(*) AS total, count(status) AS problems, count(warning) AS warnings,
					count(CASE WHEN instr(warning, <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#UNCHECKED_LINK_WARNING#">) > 0 THEN 1 END) AS unchecked_links,
					count(CASE WHEN instr(warning, <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#UNREAD_DIMENSIONS_WARNING#">) > 0 THEN 1 END) AS unread_dimensions
				FROM cf_temp_media
				WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
			</cfquery>
			<!--- a table of every row of a large file is too much for a browser; rows with problems come first, then rows
				with warnings --->
			<cfquery name="problemData" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="problemData_result">
				SELECT *
				FROM (
					SELECT *
					FROM cf_temp_media
					WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
					ORDER BY CASE WHEN status IS NOT NULL THEN 0 WHEN warning IS NOT NULL THEN 1 ELSE 2 END, key
				)
				WHERE ROWNUM <= <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#VALIDATION_ROWS_SHOWN#">
			</cfquery>
			<cfset validationComplete = false>
			<cfif isDefined("session.bulkloadMedia") AND session.bulkloadMedia.validationComplete>
				<cfset validationComplete = true>
			</cfif>
			<!--- this step shows only its own findings: warnings about the file's headers belong to the first step, and
				are not repeated here --->
			<h3 class="mt-3 h4">
				<cfif NOT validationComplete>
					The rows have not all been checked since they were uploaded. <a href="/tools/BulkloadMedia.cfm?action=validate">Validate them</a>, or <a href="/tools/BulkloadMedia.cfm" class="text-danger">start again</a>.
				<cfelseif countData.problems GT 0>
					There is a problem with #countData.problems# of #countData.total# row(s). See the STATUS column (<a href="/tools/BulkloadMedia.cfm?action=dumpProblems">download</a>). Fix the problems in the data and <a href="/tools/BulkloadMedia.cfm" class="text-danger">start again</a> (Note: In the download non-numeric identifiers for relations that matched will be replaced with numeric values (e.g. the integer transaction_id will replace the Loan Number for documents loan relationships)).
				<cfelse>
					<span class="text-success">Validation checks passed</span>. Look over the table below and <a href="/tools/BulkloadMedia.cfm?action=load" class="btn-link font-weight-lessbold">click to continue (load data)</a> if it all looks good. Or, <a href="/tools/BulkloadMedia.cfm" class="text-danger">start again</a>.
				</cfif>
			</h3>
			<!--- warnings do not stop the load; each kind present is named with what to check --->
			<cfif validationComplete AND countData.warnings GT 0>
				<div class="alert alert-warning py-1">
					<p class="mb-1">#countData.warnings# row(s) have a warning (see the WARNING column). Warnings do not stop these rows from loading, but check them first:</p>
					<ul class="mb-1">
						<cfif countData.unchecked_links GT 0>
							<li>#countData.unchecked_links# row(s): the site refused to let the bulkloader check the link. Follow the link in MEDIA_URI (it opens in a new tab) to check that it works.</li>
						</cfif>
						<cfif countData.unread_dimensions GT 0>
							<li>#countData.unread_dimensions# row(s): the height and width could not be read from the file, which may not be an image the server can read. Check the file, and add height and width labels if they should be recorded.</li>
						</cfif>
						<cfif countData.warnings GT countData.unchecked_links + countData.unread_dimensions>
							<li>Other warnings: see the WARNING column.</li>
						</cfif>
					</ul>
				</div>
			</cfif>
			<cfif problemData.recordcount LT countData.total>
				<p>The first #problemData.recordcount# of #countData.total# rows are shown below, rows with problems first, then rows with warnings. <a href="/tools/BulkloadMedia.cfm?action=dumpProblems">Download</a> all rows with their status.</p>
			</cfif>
			<!--- The columns before the relationship and label pairs are always shown, so they stay in the same place.  A pair
				is shown when the file had either of its columns or a row shown has a value in either, so an empty half of a
				pair in use is seen beside the other half, and a column the file had that came through empty is not hidden. --->
			<cfset usedHeaders = "">
			<cfif isDefined("session.bulkloadMedia") AND structKeyExists(session.bulkloadMedia, "foundHeaders")>
				<cfset usedHeaders = session.bulkloadMedia.foundHeaders>
			</cfif>
			<cfset shownRelationships = ArrayNew(1)>
			<cfloop from="1" to="#NUMBER_OF_RELATIONSHIP_PAIRS#" index="relNum">
				<cfset showPair = variables.showAllColumns>
				<cfif ListFindNoCase(usedHeaders, "MEDIA_RELATIONSHIP_#relNum#") GT 0 OR ListFindNoCase(usedHeaders, "MEDIA_RELATED_TO_#relNum#") GT 0>
					<cfset showPair = true>
				</cfif>
				<cfif NOT showPair>
					<cfloop query="problemData">
						<cfif len(problemData["MEDIA_RELATIONSHIP_#relNum#"][problemData.currentRow]) GT 0 OR len(problemData["MEDIA_RELATED_TO_#relNum#"][problemData.currentRow]) GT 0>
							<cfset showPair = true>
							<cfbreak>
						</cfif>
					</cfloop>
				</cfif>
				<cfif showPair>
					<cfset ArrayAppend(shownRelationships, relNum)>
				</cfif>
			</cfloop>
			<cfset shownLabels = ArrayNew(1)>
			<cfloop from="1" to="#NUMBER_OF_LABEL_VALUE_PAIRS#" index="kvpNum">
				<cfset showPair = variables.showAllColumns>
				<cfif ListFindNoCase(usedHeaders, "MEDIA_LABEL_#kvpNum#") GT 0 OR ListFindNoCase(usedHeaders, "LABEL_VALUE_#kvpNum#") GT 0>
					<cfset showPair = true>
				</cfif>
				<cfif NOT showPair>
					<cfloop query="problemData">
						<cfif len(problemData["MEDIA_LABEL_#kvpNum#"][problemData.currentRow]) GT 0 OR len(problemData["LABEL_VALUE_#kvpNum#"][problemData.currentRow]) GT 0>
							<cfset showPair = true>
							<cfbreak>
						</cfif>
					</cfloop>
				</cfif>
				<cfif showPair>
					<cfset ArrayAppend(shownLabels, kvpNum)>
				</cfif>
			</cfloop>
			<cfset hiddenColumns = 2 * (NUMBER_OF_RELATIONSHIP_PAIRS - ArrayLen(shownRelationships) + NUMBER_OF_LABEL_VALUE_PAIRS - ArrayLen(shownLabels))>
			<cfif hiddenColumns GT 0>
				<p>#hiddenColumns# relationship and label columns that were not in the file and have no values are not shown. <a href="/tools/BulkloadMedia.cfm?action=validationResults&amp;showAllColumns=true">Show all columns</a></p>
			<cfelseif variables.showAllColumns>
				<p><a href="/tools/BulkloadMedia.cfm?action=validationResults">Show only the columns in use</a></p>
			</cfif>
			<table class='px-0 mx-0 sortable table small table-responsive w-100'>
				<thead class="thead-light">
					<tr>
						<th>BULKLOAD&nbsp;STATUS</th>
						<th>WARNING</th>
						<th>MEDIA_URI</th>
						<th>MIME_TYPE</th>
						<th>MEDIA_TYPE</th>
						<th>SUBJECT</th>
						<th>MADE_DATE</th>
						<th>DESCRIPTION</th>
						<th>HEIGHT(px)</th>
						<th>WIDTH(px)</th>
						<th>PREVIEW_URI</th>
						<th>MEDIA_LICENSE_ID</th>
						<th>MASK_MEDIA</th>
						<cfloop array="#shownRelationships#" index="relNum">
							<th>MEDIA_RELATIONSHIP_#relNum#</th>
							<th>MEDIA_RELATED_TO_#relNum#</th>
						</cfloop>
						<cfloop array="#shownLabels#" index="kvpNum">
							<th>MEDIA_LABEL_#kvpNum#</th>
							<th>LABEL_VALUE_#kvpNum#</th>
						</cfloop>
					</tr>
				</thead>
				<tbody>
					<cfloop query="problemData">
						<!--- a blank license or mask is loaded as the default, so show the value that will be loaded --->
						<cfset licenseCell = encodeForHtml(problemData.MEDIA_LICENSE_ID)>
						<cfif len(problemData.MEDIA_LICENSE_ID) EQ 0>
							<cfset licenseCell = "<span class='text-secondary'>#DEFAULT_MEDIA_LICENSE_ID# (default)</span>">
						</cfif>
						<cfset maskCell = encodeForHtml(problemData.MASK_MEDIA)>
						<cfif len(problemData.MASK_MEDIA) EQ 0>
							<cfset maskCell = "<span class='text-secondary'>#DEFAULT_MASK_MEDIA# (default, public)</span>">
						</cfif>
						<tr>
							<td>
								<cfif len(problemData.status) EQ 0>
									Cleared to load
								<cfelse>
									<!--- status holds the checks' html messages, in which values from the sheet are encoded --->
									<strong>#problemData.status#</strong>
								</cfif>
							</td>
							<td>
								<cfif len(problemData.warning) GT 0>
									<span class="badge badge-warning">Warning</span> #encodeForHtml(problemData.warning)#
								</cfif>
							</td>
							<!--- a link the bulkloader could not check is made followable, for the user to try in a browser --->
							<cfif Find(UNCHECKED_LINK_WARNING, problemData.warning) GT 0 AND REFindNoCase("^https?://", problemData.MEDIA_URI) EQ 1>
								<td><a href="#encodeForHtmlAttribute(problemData.MEDIA_URI)#" target="_blank" rel="noopener noreferrer">#encodeForHtml(problemData.MEDIA_URI)#</a></td>
							<cfelse>
								<td>#encodeForHtml(problemData.MEDIA_URI)#</td>
							</cfif>
							<td>#encodeForHtml(problemData.MIME_TYPE)#</td>
							<td>#encodeForHtml(problemData.MEDIA_TYPE)#</td>
							<td>#encodeForHtml(problemData.SUBJECT)#</td>
							<td>#encodeForHtml(problemData.MADE_DATE)#</td>
							<td>#encodeForHtml(problemData.DESCRIPTION)#</td>
							<td>#encodeForHtml(problemData.HEIGHT)#</td>
							<td>#encodeForHtml(problemData.WIDTH)#</td>
							<td>#encodeForHtml(problemData.PREVIEW_URI)#</td>
							<td>#licenseCell#</td>
							<td>#maskCell#</td>
							<cfloop array="#shownRelationships#" index="relNum">
								<td>#encodeForHtml(problemData["MEDIA_RELATIONSHIP_#relNum#"][problemData.currentRow])#</td>
								<td>#encodeForHtml(problemData["MEDIA_RELATED_TO_#relNum#"][problemData.currentRow])#</td>
							</cfloop>
							<cfloop array="#shownLabels#" index="kvpNum">
								<td>#encodeForHtml(problemData["MEDIA_LABEL_#kvpNum#"][problemData.currentRow])#</td>
								<td>#encodeForHtml(problemData["LABEL_VALUE_#kvpNum#"][problemData.currentRow])#</td>
							</cfloop>
						</tr>
					</cfloop>
				</tbody>
			</table>
		</cfoutput>
	</cfif>

<!------------------------------------------------------->

	<cfif variables.action IS "load">
		<h2 class="h4">Third step: Apply changes.</h2>
		<cfoutput>
			<section class="mb-4" aria-labelledby="loadHeading">
				<h3 class="h5" id="loadHeading">Loading media records</h3>
				<p>Rows are loaded in batches of about #BATCH_SECONDS# seconds each, saved #LOAD_ROWS_PER_TRANSACTION# rows at a time, and removed from the bulkloader table as they are saved. Keep this page open until loading finishes; if it is interrupted, open this step again to load the rows that remain.</p>
				<label for="loadProgressBar" class="data-entry-label">Rows loaded</label>
				<progress id="loadProgressBar" class="w-100" max="1" value="0"></progress>
				<output id="loadProgressText" class="d-block">Working: <img src="/shared/images/indicator.gif" alt="" class="mr-1">Starting...</output>
				<div id="loadResult" class="mt-3"></div>
				<ul id="loadedList" class="list-unstyled mt-2"></ul>
			</section>
			<script>
				$(document).ready(function() {
					runBulkloadMediaLoad("loadProgressBar", "loadProgressText", "loadResult", "loadedList");
				});
			</script>
		</cfoutput>
	</cfif>
	<cfif isdefined("session.roles") and listfindnocase(session.roles,"manage_media")>
		<cfif variables.action is "pickTopDirectory">
			<cfquery name="collectionRoles" datasource="uam_god" result="collectionRoles_result">
				SELECT
					granted_role role_name
				FROM
					dba_role_privs,
					collection
				WHERE
					upper(dba_role_privs.granted_role) = upper(collection.institution_acronym) || '_' || upper(collection.collection_cde) 
					and
					upper(grantee) = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ucase(session.username)#">
			</cfquery>
			<cfset collRoles = ValueList(collectionRoles.role_name)>
			<cfset drillList = "herpetology,ornithology,specialcollections,fish,mammalogy,entomology">
			<h2 class="h4">List all Media Files in a given Directory where the files have no matching Media records (or <a href="/tools/BulkloadMedia.cfm">start over</a>).</h2>
			<h3 class="h5">Step 1: Pick a high level directory on the shared storage from which to start:</h3>
			<cfoutput>
				<cfset directories = DirectoryList("#Application.webDirectory#/specimen_images/",false,"query","","Name ASC","dir")>
				<ul>
				<cfloop query="directories">
					<cfset show=true>
					<cfif directories.name EQ "cryogenic" AND listfindnocase(collRoles,"mcz_cryo") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "ent-formicidae" AND listfindnocase(collRoles,"mcz_ent") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "ent-lepidoptera" AND listfindnocase(collRoles,"mcz_ent") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "entomology" AND listfindnocase(collRoles,"mcz_ent") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "fish" AND listfindnocase(collRoles,"mcz_fish") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "GlassInvertebrateModels" AND listfindnocase(collRoles,"mcz_sc") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "specialcollections" AND listfindnocase(collRoles,"mcz_sc") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "herpetology" AND listfindnocase(collRoles,"mcz_herp") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "test" AND listfindnocase(collRoles,"collops") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "publications" AND listfindnocase(collRoles,"collops") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "invertebrates" AND listfindnocase(collRoles,"mcz_iz") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "marineinverts" AND listfindnocase(collRoles,"mcz_iz") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "invertpaleo" AND listfindnocase(collRoles,"mcz_ip") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "malacology" AND listfindnocase(collRoles,"mcz_mala") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "mammalogy" AND listfindnocase(collRoles,"mcz_mamm") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "ornithology" AND listfindnocase(collRoles,"mcz_orn") EQ 0><cfset show = false></cfif>
					<cfif directories.name EQ "vertpaleo" AND listfindnocase(collRoles,"mcz_vp") EQ 0><cfset show = false></cfif>
					<cfif show>
						<cfif listContains(drillList,"#directories.name#")>
							<cfset nextDirectories = DirectoryList("#Application.webDirectory#/specimen_images/#directories.name#",false,"query","","Name ASC","dir")>
							<cfloop query="nextDirectories">
							
								<li><a href="/tools/BulkloadMedia.cfm?action=pickDirectory&path=#encodeForUrl(directories.name & "/" & nextDirectories.name)#">#encodeForHtml(directories.name)#/#encodeForHtml(nextDirectories.name)#</a></li>
							</cfloop>
						<cfelse>
							<li><a href="/tools/BulkloadMedia.cfm?action=pickDirectory&path=#encodeForUrl(directories.name)#">#encodeForHtml(directories.name)#</a></li>
						</cfif>
					</cfif>
				</cfloop>
				</ul>
			</cfoutput>
		</cfif>
		<cfif variables.action is "pickDirectory">
			<cfset drillList = "herp,orni,spec">
			<h2 class="h4">List all Media Files in a given Directory where the files have no matching Media records (or <a href="/tools/BulkloadMedia.cfm">start over</a>).</h2>
			<h3 class="h5">Step 2: Pick a directory on the shared storage to check for files without media records:</h3>
			<cfoutput>
				<cfif len(REReplace(url.path,"[.]","")) EQ len(url.path)>
					<!--- DirectoryList and java File methods are slow on shared storage with many files, tree in shell is faster --->
					<!--- arguments given as an array, so the path is passed to tree as one argument --->
					<cfexecute name="/usr/bin/tree" arguments="#['-d', '-f', '-i', '--noreport', Application.webDirectory & '/specimen_images/' & url.path]#" variable="subdirectories" timeout="55">
					<ul>
						<cfloop list="#subdirectories#" delimiters="#chr(10)#" item="localPath">
							<cfset localPath = replace(localPath,"#Application.webDirectory#/specimen_images/","")>
							<li><a href="/tools/BulkloadMedia.cfm?action=listUnknowns&path=#encodeforUrl(localPath)#">#encodeForHtml(localPath)#</a></li>
						</cfloop>
					</ul>
				<cfelse>
					<cfthrow message="Error: Unknown top level directory">
				</cfif>
			</cfoutput>
		</cfif>
		<cfif variables.action is "listUnknowns">
			<cfoutput>
				<h2 class="h4">List all Media Files in a given Directory where the files have no matching Media records (or <a href="/tools/BulkloadMedia.cfm">start over</a>).</h2>
				<h3 class="h5">Step 3: List of files without media records in #encodeForHtml(url.path)#:</h3>
				<cfif NOT variables.pathIsSafe OR NOT DirectoryExists("#Application.webDirectory#/specimen_images/#url.path#")>
					<cfthrow message="Error: Directory not found.">
				</cfif>
				<cfquery name="knownMedia" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="knownMedia_result">
					SELECT 
						auto_path, auto_filename
					FROM
						media
					WHERE
						auto_path = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="/specimen_images/#url.path#/">
				</cfquery>
				<p>Number of known media: #knownMedia.recordcount# in shared storage directory #encodeForHtml(url.path)#</p>
				<!--- matched by whole name; a list search would also match a file whose name is part of a known one --->
				<cfset knownFiles = StructNew()>
				<cfloop query="knownMedia">
					<cfset knownFiles[knownMedia.auto_filename] = true>
				</cfloop>
				<cfset allFiles = DirectoryList("#Application.webDirectory#/specimen_images/#url.path#",false,"query","","datelastmodified DESC","file")>
				<!--- DirectoryList as query returns: Attributes, DateLastModified, Directory, Link, Mode, Name, Size, Type --->
				<cfset numberUnknown = 0>
				<cfloop query="allFiles">
					<cfif NOT structKeyExists(knownFiles, allFiles.Name)>
						<cfset localPath = Replace(allFiles.Directory,'#Application.webDirectory#/specimen_images/','')>
						#encodeForHtml(localPath)#/#encodeForHtml(allFiles.Name)# [#allFiles.size#]<br>
						<cfset numberUnknown = numberUnknown + 1>
					</cfif>
				</cfloop>
				<cfif numberUnknown EQ 0>
					<p>There are media records in MCZbase for all files in this directory.</p>
				<cfelse> 
					<p>There are #numberUnknown# files without corresponding MCZbase media records in the shared storage directory #encodeForHtml(url.path)#.</p>
					<p><a href="/tools/BulkloadMedia.cfm?action=getFileList&path=#encodeForUrl(url.path)#">Download</a> a bulkloader sheet for these files.</p>
				</cfif>
			</cfoutput>
		</cfif>
	</cfif>
</main>
<cfinclude template="/shared/_footer.cfm">
