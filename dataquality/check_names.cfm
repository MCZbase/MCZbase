<!--- dataquality/checknames.cfm to evaluate scientific names against MCZbase taxonomy

Copyright 2025 President and Fellows of Harvard College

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
<cfset pageTitle = "Check a list of names">

<!--- build lists of fields for CSV file and their types --->
<cfset variables.fieldList = "SCIENTIFIC_NAME">
<cfset variables.fieldTypes = "CF_SQL_VARCHAR">
<cfset variables.requiredFieldList = "SCIENTIFIC_NAME">

<!--- The page is opened with a GET; its upload form posts back with action checkNames. --->
<cfparam name="form.action" default="">
<cfparam name="form.format" default="">
<cfparam name="form.characterSet" default="">
<cfparam name="form.remoteLookup" default="">
<cfparam name="form.returnAsCSV" default="">
<cfset variables.action = form.action>
<cfif len(variables.action) EQ 0>
	<cfset variables.action = "entryPoint">
</cfif>

<!--- Name services that can be checked as well as MCZbase, in the order of their columns; key is the
	value posted by the form and the column prefix in CSV output. --->
<cfset variables.NAME_SERVICES = [
	{ key = "GBIF", label = "GBIF Backbone Taxonomy", shortLabel = "GBIF", available = true },
	{ key = "WORMS", label = "WoRMS", shortLabel = "WoRMS", available = true },
	{ key = "COL", label = "Catalogue of Life", shortLabel = "Catalogue of Life", available = true }
]>
<!--- COLService is only in recent sci_name_qc jars: the Catalogue of Life is unavailable where it can't be loaded --->
<cftry>
	<cfset createObject("java", "org.filteredpush.qc.sciname.services.COLService")>
<cfcatch>
	<cfset variables.NAME_SERVICES[3].available = false>
</cfcatch>
</cftry>

<!---
	Look up a scientific name, without authorship, in one of the name services in NAME_SERVICES.

	@param serviceKey the key of the service: GBIF, WORMS, or COL.
	@param scientificName the name to look up.
	@return struct with NAME (the matched name), NAMEWITHAUTH (the matched name with its authorship),
		and MATCHDESCRIPTION (the kind of match, Not Found, or Error).
--->
<cffunction name="lookupInNameService" access="private" returntype="struct">
	<cfargument name="serviceKey" type="string" required="yes">
	<cfargument name="scientificName" type="string" required="yes">
	<cfset var result = { NAME = "", NAMEWITHAUTH = "", MATCHDESCRIPTION = "Not Found" }>
	<cfset var authority = "">
	<cfset var lookupName = "">
	<cftry>
		<cfswitch expression="#arguments.serviceKey#">
			<cfcase value="GBIF">
				<cfset authority = createObject("java", "org.filteredpush.qc.sciname.services.GBIFService").init()>
			</cfcase>
			<cfcase value="WORMS">
				<cfset authority = createObject("java", "org.filteredpush.qc.sciname.services.WoRMSService").init(false)>
			</cfcase>
			<cfcase value="COL">
				<cfset authority = createObject("java", "org.filteredpush.qc.sciname.services.COLService").init()>
			</cfcase>
		</cfswitch>
		<cfset lookupName = createObject("java", "edu.harvard.mcz.nametools.NameUsage").init()>
		<cfset lookupName.setScientificName(arguments.scientificName)>
		<cfset lookupName.setAuthorship("")>
		<!--- validate returns null when nothing matches, which leaves local.returnName undefined --->
		<cfset local.returnName = authority.validate(lookupName)>
		<cfif structKeyExists(local, "returnName")>
			<cfset result.MATCHDESCRIPTION = local.returnName.getMatchDescription()>
			<cfset result.NAME = local.returnName.getScientificName()>
			<cfset result.NAMEWITHAUTH = trim("#local.returnName.getScientificName()# #local.returnName.getAuthorship()#")>
		</cfif>
	<cfcatch>
		<cfset result = { NAME = "", NAMEWITHAUTH = "", MATCHDESCRIPTION = "Error" }>
	</cfcatch>
	</cftry>
	<cfreturn result>
</cffunction>

<cfswitch expression="#variables.action#">
	<cfcase value="entryPoint">
		<cfinclude template="/shared/_header.cfm">
		<cfinclude template="/tools/component/csv.cfc" runOnce="true"><!--- for common csv testing functions --->
		<cfoutput>
			<main class="container-fluid py-3 px-xl-5" id="content">
				<h1 class="h2 mt-2">Check scientific names against MCZbase taxonomy records</h1>
				<div>
					<h2 class="h4 mt-4">Upload a comma-delimited text file (csv) containing a SCIENTIFIC_NAME column</h2>
					<p>
						This tool will check if the names exist as taxon records in MCZbase, and optionally in the GBIF backbone taxonomy, WoRMS, and/or the Catalogue of Life.
						Any columns other than SCIENTIFIC_NAME will be ignored.  SCIENTIFIC_NAME should contain just the canonical name 
						of the taxon, and should not include the authorship.  The tool will return a list of the names checked, and whether
						exact matches for them exist in MCZbase.  For each of GBIF, WoRMS, and the Catalogue of Life
						that is selected, it will also return the match to the name in that source and a description of the match.
						The results can be returned as an HTML table or as a CSV file.  This tool does
						not alter the MCZbase database.  It may be used to check if all names in list of names exist as MCZbase taxonomy
						records before attempting to add them in an specimen bulkload or an identification upload.  A list of unique
						scientific names from the input data will be returned.  This tool will identify exact matches against MCZbase taxon record and matches against MCZbase taxon records using a taxon formula (as would apply if you are loading identifications into MCZbase using a taxon formula).
					</p>
					<p>
						To use this tool to check names in a Specimen Bulkloader CSV file, save the content of the TAXON_NAME column in a separate CSV file, rename it SCIENTIFIC_NAME, and check that file here.  You do not have to deduplicate the names in the file, this tool will do that for you and produce a report on the matches on unique names in your input file.  
					</p>
					<form name="csvform" method="post" enctype="multipart/form-data" id="searchForm" action="/dataquality/check_names.cfm">
						<fieldset class="my-0 px-2 border-top border-right border-bottom border-left field-set py-2">
						<legend class="h6 mb-0 px-3 border-top border-right border-bottom border-left field-set-legend bg-teal font-weight-bold w-auto">Check Scientific Names</legend>
						<div class="form-row">
							<input type="hidden" name="action" value="checkNames">
							<div class="col-12 col-md-4">
								<label for="fileToUpload">File to check:</label> 
								<input type="file" name="FiletoUpload" id="fileToUpload" class="reqdClr p-0" required>
							</div>
							<div class="col-12 col-md-3">
								<cfset variables.charsetSelect = getCharsetSelectHTML(default="utf-8")>
							</div>
							<div class="col-12 col-md-3">
								<cfset variables.formatSelect = getFormatSelectHTML()>
							</div>
							<div class="col-12 col-md-2">
								<label for="returnAsCSV" class="">Return as:</label>
								<select name="returnAsCSV" id="returnAsCSV" class="reqdClr">
									<option value="html" selected>HTML</option>
									<option value="csv">CSV</option>
								</select>
							</div>
							<div class="col-12 col-md-6 mt-2" role="group" aria-labelledby="remoteLookupLabel">
								<span id="remoteLookupLabel" class="d-block">Also look up in:</span>
								<cfloop array="#variables.NAME_SERVICES#" index="variables.nameService">
									<cfset variables.disabled = "">
									<cfset variables.unavailableText = "">
									<cfif NOT variables.nameService.available>
										<cfset variables.disabled = "disabled">
										<cfset variables.unavailableText = " (unavailable)">
									</cfif>
									<span class="form-check form-check-inline">
										<input type="checkbox" class="form-check-input" name="remoteLookup" id="remoteLookup#variables.nameService.key#" value="#variables.nameService.key#" #variables.disabled#>
										<label for="remoteLookup#variables.nameService.key#" class="form-check-label">#variables.nameService.label##variables.unavailableText#</label>
									</span>
								</cfloop>
							</div>
							<div class="col-12 col-md-2 mt-2">
								<label for="submitButton" class="data-entry-label">&nbsp;</label>
								<input type="submit" id="submittButton" value="Upload this file" class="btn btn-primary btn-xs">
							</div>
						</div>
						</fieldset>
					</form>
				</div>
			</main>
		</cfoutput>
		<cfinclude template="/shared/_footer.cfm">
	</cfcase>
	<cfcase value="checkNames">
		<cfquery name="ctTaxaFormula" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT taxa_formula,
				'^(' || replace(replace(replace(replace(replace(taxa_formula,'.','\.'),'(','\('),')','\)'), 'A', '.+)'),'B','(.+)') || '$' as regex
			FROM cttaxa_formula
			WHERE taxa_formula != 'A'
		</cfquery>
		<!--- Set some constants to identify error cases in cfcatch block --->
		<cfset variables.NO_COLUMN_ERR = "One or more required fields are missing in the header line of the csv file.">
		<cfset variables.DUP_COLUMN_ERR = "One or more columns are duplicated in the header line of the csv file.">
		<cfset variables.COLUMN_ERR = "Error inserting data">
		<cfset variables.NO_HEADER_ERR = "No header line found, csv file appears to be empty.">

		<!--- get form variables --->
		<cfparam name="form.fileToUpload" default="">
		<cfset variables.fileToUpload = form.fileToUpload>
		<cfset variables.format = form.format>
		<cfset variables.characterSet = form.characterSet>
		<!--- the selected name services, in column order --->
		<cfset variables.services = arrayNew(1)>
		<cfloop array="#variables.NAME_SERVICES#" index="variables.nameService">
			<cfif variables.nameService.available AND listFindNoCase(form.remoteLookup, variables.nameService.key) GT 0>
				<cfset arrayAppend(variables.services, variables.nameService)>
			</cfif>
		</cfloop>

		<!--- if not returning as csv, include header --->
		<cfset variables.asCSV = false>
		<cfif form.returnAsCSV EQ "csv">
			<cfset variables.asCSV = true>
			<cfheader name="Content-Type" value="application/csv">
			<cfheader name="Content-Disposition" value="attachment; filename=checkNamesResults.csv">
		<cfelse>
			<cfinclude template="/shared/_header.cfm">
		</cfif>
		<cfinclude template="/tools/component/csv.cfc" runOnce="true"><!--- for common csv testing functions --->

		<cfset variables.row = 0>
		<cftry>
			<cfset variables.foundHeaders =""><!--- populated by loadCsvFile --->
			<cfset variables.size=""><!--- populated by loadCsvFile --->
			<cfif NOT variables.asCSV>
				<cfoutput>
					<main class="container-fluid py-3 px-xl-5" id="content">
						<h1 class="h2 mt-2">Check of scientific names against MCZbase taxonomy records</h1>
					   <p><a href="/dataquality/check_names.cfm">Start again</a></p>
						<div>
					<cfset variables.iterator = loadCsvFile(FileToUpload=variables.fileToUpload,format=variables.format,characterSet=variables.characterSet)>			
				</cfoutput>
			<cfelse>
				<cfset variables.iterator = loadCsvFileSilent(FileToUpload=variables.fileToUpload,format=variables.format,characterSet=variables.characterSet)>			
			</cfif>
	
			<!--- Note: As we can't use csvFormat.withHeader(), we can not match columns by name, we are forced to do so by number, thus arrays --->
			<cfset variables.colNameArray = listToArray(ucase(variables.foundHeaders))><!--- the list of columns/fields found in the input file --->
			<cfset variables.fieldArray = listToArray(ucase(variables.fieldList))><!--- the full list of fields --->
			<cfset variables.typeArray = listToArray(variables.fieldTypes)><!--- the types for the full list of fields --->
			<cfif NOT variables.asCSV>
				<cfoutput>
					<div class="col-12 my-4 px-0">
						<h3 class="h4">Found #variables.size# columns in header of csv file.</h3>
						There are #ListLen(variables.fieldList)# columns expected in the header (of these #ListLen(variables.requiredFieldList)# are required).
					</div>
				</cfoutput>
			</cfif>
			<!--- check for required fields in header line, list all fields, throw exception and fail if any required fields are missing --->
			<cfset variables.TABLE_NAME = ""><!--- not used in this case --->
			<cfif NOT variables.asCSV>
				<cfoutput>
					<cfset variables.reqFieldsResponse = checkRequiredFields(fieldList=variables.fieldList,requiredFieldList=variables.requiredFieldList,NO_COLUMN_ERR=variables.NO_COLUMN_ERR,TABLE_NAME=variables.TABLE_NAME)>
				</cfoutput>
			<cfelse>
			</cfif>
			<cfset variables.resultsArray = ArrayNew(1)>
			<!--- Create an HTML table to display the results --->
			<cfif variables.asCSV>
				<cfset variables.csvHeader = "SCIENTIFIC_NAME,MCZBASE,MCZBASE_FORMULA">
				<cfloop array="#variables.services#" index="variables.nameService">
					<cfset variables.csvHeader = variables.csvHeader & ",#variables.nameService.key#,#variables.nameService.key#WITHAUTH,#variables.nameService.key#MATCHDESCRIPTION">
				</cfloop>
				<cfset ArrayAppend(variables.resultsArray, variables.csvHeader)>
			<cfelse>
				<cfoutput>
					<table border="1">
						<thead>
							<tr>
								<th>Scientific Name</th>
								<th>MCZbase</th>
								<cfloop array="#variables.services#" index="variables.nameService">
									<th>#variables.nameService.shortLabel#</th>
									<th>#variables.nameService.shortLabel# Match Description</th>
								</cfloop>
							</tr>
						</thead>
				</cfoutput>
			</cfif>
			<cfset variables.evaluatedNames = "">
			<cfset variables.distinctNameCount = 0>
			<cfset variables.matchedNameCount = 0>
			<cfloop condition="#variables.iterator.hasNext()#">
				<!--- obtain the values in the current row --->
				<cfset variables.rowData = variables.iterator.next()>
				<cfset variables.row = variables.row + 1>
				<cfset variables.columnsCountInRow = variables.rowData.size()>
				<cfset variables.collValuesArray= ArrayNew(1)>
				<cfset variables.scientificName = "">
				<!--- loop through the columns in the row finding the scientific name column --->
				<cfloop index="i" from="0" to="#variables.rowData.size() - 1#">
					<!--- loading cells from object instead of list allows commas inside cells --->
					<cfset variables.thisBit = "#variables.rowData.get(JavaCast('int',variables.i))#" >
					<!--- store in a coldfusion array so we won't need JavaCast to reference by position --->
					<cfset ArrayAppend(variables.collValuesArray,variables.thisBit)>
				</cfloop>
				<cfloop index="i" from="0" to="#variables.rowData.size() - 1#">
					<cfloop from="1" to ="#ArrayLen(variables.fieldArray)#" index="col">
						<cfif arrayFindNoCase(variables.colNameArray,variables.fieldArray[variables.col]) GT 0>
							<cfset variables.fieldPos=arrayFind(variables.colNameArray,variables.fieldArray[variables.col])>
							<cfset variables.val =trim(variables.collValuesArray[variables.fieldPos])>
							<cfset variables.scientificName = variables.val>
						</cfif>
					</cfloop>
				</cfloop>
				<cfif len(trim(variables.scientificName)) GT 0 AND ListFind(variables.evaluatedNames, variables.scientificName,"|") EQ 0>
					<cfset variables.evaluatedNames = ListAppend(variables.evaluatedNames, variables.scientificName,"|")>
					<cfset variables.distinctNameCount = variables.distinctNameCount + 1>
					<!--- Execute a query to check the scientific name against MCZbase taxonomy --->
					<cfquery name="checkScientificName" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="checkScientificName_result">
						SELECT  test_name, decode(t.scientific_name, null, 0, 1) as found,
							'full' as matchtype
						FROM 
							( SELECT <cfqueryparam value="#variables.scientificName#" cfsqltype="CF_SQL_VARCHAR" maxlength="255"> as test_name FROM DUAL) d 
							LEFT JOIN taxonomy t
								ON t.scientific_name = <cfqueryparam value="#variables.scientificName#" cfsqltype="CF_SQL_VARCHAR" maxlength="255">
					</cfquery>
					<cfset variables.matchedFormula = "">
					<cfif checkScientificName.found EQ 0>
						<cfloop query="ctTaxaFormula">
							<cfset variables.bitA = "">
							<cfif REFindNoCase(ctTaxaFormula.regex, variables.scientificName) GT 0>
								<cfset variables.matches = REFind(ctTaxaFormula.regex, variables.scientificName,1,true)>
								<cfset variables.bits = variables.matches.MATCH>
								<!--- matches.MATCH will be an array with first element the full match, and subsequent elements the captured groups --->
								<cfif ctTaxaFormula.taxa_formula contains("B")>
									<cfif ArrayLen(variables.bits) EQ 3>
										<cfset variables.bitA = variables.bits[2]>
										<cfset variables.bitB = variables.bits[3]>
									</cfif>
								<cfelse>
									<cfif ArrayLen(variables.bits) EQ 2>
										<cfset variables.bitA = variables.bits[2]>
									</cfif>
								</cfif>
								<cfif len(variables.bitA) GT 0>
									<cfset variables.matchedFormula = ctTaxaFormula.taxa_formula>
									<cfquery name="checkScientificName" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="checkScientificName_result">
										SELECT  test_name, decode(t.scientific_name, null, 0, 1) as found,
											'formula' as matchtype
										FROM 
											( SELECT <cfqueryparam value="#variables.scientificName#" cfsqltype="CF_SQL_VARCHAR" maxlength="255"> as test_name FROM DUAL) d 
											LEFT JOIN taxonomy t
												ON t.scientific_name = <cfqueryparam value="#variables.bitA#" cfsqltype="CF_SQL_VARCHAR" maxlength="255">
									</cfquery>
								</cfif>
							</cfif>
						</cfloop>
					</cfif>
					<cfset variables.lookups = arrayNew(1)>
					<cfloop array="#variables.services#" index="variables.nameService">
						<cfset arrayAppend(variables.lookups, lookupInNameService(serviceKey=variables.nameService.key, scientificName=variables.scientificName))>
					</cfloop>

					<cfif checkScientificName.found EQ 1>
						<cfset variables.matchedNameCount = variables.matchedNameCount + 1>
					</cfif>

					<!--- Display the scientific name and its status --->
					<cfif variables.asCSV>
						<cfset variables.formula = "">
						<cfset variables.foundState = checkScientificName.found>
						<cfif checkScientificName.found EQ 1>
							<cfif checkScientificName.matchtype EQ 'formula'>
								<cfset variables.foundState = 2>
								<cfset variables.formula = variables.matchedFormula>
							</cfif>
						</cfif>
						<cfset variables.csvLine = "#variables.scientificName#,#variables.foundState#,#variables.formula#">
						<cfloop array="#variables.lookups#" index="variables.lookup">
							<!--- double quotes inside quoted CSV values --->
							<cfset variables.nameWithAuth = replace(variables.lookup.NAMEWITHAUTH, '"', '""', 'all')>
							<cfset variables.matchDescription = replace(variables.lookup.MATCHDESCRIPTION, '"', '""', 'all')>
							<cfset variables.csvLine = variables.csvLine & ',#variables.lookup.NAME#,"#variables.nameWithAuth#","#variables.matchDescription#"'>
						</cfloop>
						<cfset ArrayAppend(variables.resultsArray, variables.csvLine)>
					<cfelse>
						<cfoutput>
							<tr>
								<td>#encodeForHtml(variables.scientificName)#</td>
								<td>
									<cfif checkScientificName.found EQ 1>
										<cfif checkScientificName.matchtype EQ 'formula'>
											Found (#encodeForHtml(variables.matchedFormula)#)
										<cfelse>
											Found
										</cfif>
									<cfelse>
										Not Found
									</cfif>
								</td>
								<cfloop array="#variables.lookups#" index="variables.lookup">
									<td>#encodeForHtml(variables.lookup.NAMEWITHAUTH)#</td>
									<td>#encodeForHtml(variables.lookup.MATCHDESCRIPTION)#</td>
								</cfloop>
							</tr>
						</cfoutput>
					</cfif>
					<cfset variables.formula="">
				</cfif>
			</cfloop>
			<cfif variables.asCSV>
				<cfoutput>#ArrayToList(variables.resultsArray, Chr(13) & Chr(10))#</cfoutput>
			<cfelse>
				<cfoutput>
					</table>
					<h2>Results Summary</h2>
					<div>
						<p>Total distinct names evaluated: #variables.distinctNameCount#</p>
						<p>Total names matched in MCZbase: #variables.matchedNameCount#</p>
					</div>
				</cfoutput>
			</cfif>
		<cfcatch type="any">
			<cfif NOT structKeyExists(variables, "colNameArray")><cfset variables.colNameArray = ArrayNew(1)></cfif>
			<cfif NOT structKeyExists(variables, "collValuesArray")><cfset variables.collValuesArray = ArrayNew(1)></cfif>
			<cfoutput>
				<cfset variables.error_message="<h4>Error reading line #variables.row# in input file.  <br>Header:[#encodeForHtml(ArrayToList(variables.colNameArray))#] <br>Row:[#encodeForHtml(ArrayToList(variables.collValuesArray))#] <br>Error: #encodeForHtml(cfcatch.message)#"><!--- " --->
				<cfif isDefined("cfcatch.queryError")>
					<cfset variables.error_message = "#variables.error_message# #encodeForHtml(cfcatch.queryError)#">
				</cfif>
				<h3 class="h4">Error processing file</h3>
				<p>There was an error processing the file. Please check the file and try again.</p>
				#variables.error_message#
				<cfif isdefined("session.roles") and listfindnocase(session.roles,"global_admin")>
					<cfdump var="#cfcatch#">
				</cfif>
			</cfoutput>
		</cfcatch>
		</cftry>
		<cfif NOT variables.asCSV>
			<cfoutput>
				</main>
				<cfinclude template="/shared/_footer.cfm">
			</cfoutput>
		</cfif>
	</cfcase>

</cfswitch>
