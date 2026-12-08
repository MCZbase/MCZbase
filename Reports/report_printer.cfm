<!--- 
  Reports/report_printer.cfm choose and print label and transaction reports.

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
<!--- Reached by GET from links on other pages and by POST from its own form; a url value is
	taken over a posted one, as before. --->
<cfset REQUEST_PARAMETERS = "action,collection_object_id,container_id,part_name_limit,preserve_limit,report,report_id,result_id,show_all,sort,transaction_id">
<cfloop list="#REQUEST_PARAMETERS#" index="parameterName">
	<cfparam name="url.#parameterName#" default="">
	<cfparam name="form.#parameterName#" default="">
	<cfif len(url[parameterName]) GT 0>
		<cfset variables[parameterName] = url[parameterName]>
	<cfelse>
		<cfset variables[parameterName] = form[parameterName]>
	</cfif>
</cfloop>
<cfif len(result_id) GT 0>
	<cfquery name="getCollectionObjectIdList" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		SELECT collection_object_id
		FROM user_search_table
		WHERE 
			result_id = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#result_id#">
	</cfquery>
	<cfif getCollectionObjectIdList.recordcount GT 0>
		<cfset collection_object_id = ValueList(getCollectionObjectIdList.collection_object_id)> 
	</cfif>
<cfelseif len(container_id) GT 0>
	<!--- if given a list of containers, find the cataloged items for parts that have containers of type collection object in that list --->
	<!--- this is not the list of all leaf collection object nodes for the given containers, just containers in the list that are collection objects --->
	<cfquery name="getCollectionObjectIdList" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		SELECT 
			specimen_part.derived_from_cat_item collection_object_id
		FROM coll_obj_cont_hist
			join specimen_part on coll_obj_cont_hist.collection_object_id = specimen_part.collection_object_id
		WHERE 
			container_id IN (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#container_id#" list="yes">)
			AND
			current_container_fg = 1
	</cfquery>
	<cfif getCollectionObjectIdList.recordcount GT 0>
		<cfset collection_object_id = ValueList(getCollectionObjectIdList.collection_object_id)> 
	</cfif>
	<cfset container_id = "">
</cfif>
<cfif len(collection_object_id) EQ 0 AND len(transaction_id) EQ 0 AND len(container_id) EQ 0>
	<cfthrow message="Nothing to print: No collection_object_id, transaction_id, or container_id specifies collection objects to print labels for.">
</cfif>

<!--- These are written into the report SQL from cf_report_sql, which is run as a string: accept only
	id lists, and a column name to sort on (an unknown sort is dropped, as a failing sort already is). --->
<cfset collection_object_id = replace(collection_object_id, " ", "", "all")>
<cfset transaction_id = replace(transaction_id, " ", "", "all")>
<cfset container_id = replace(container_id, " ", "", "all")>
<cfloop list="collection_object_id,transaction_id,container_id" index="idListName">
	<!--- REFind returns 0 for an empty string even where the pattern allows one, so empty is tested apart. --->
	<cfif len(variables[idListName]) GT 0 AND REFind("^[0-9]+(,[0-9]+)*$", variables[idListName]) EQ 0>
		<cfthrow message="#idListName# must be a number, or a comma separated list of numbers.">
	</cfif>
</cfloop>
<cfif REFind("^[A-Za-z_][A-Za-z0-9_]*$", sort) EQ 0>
	<cfset sort = "">
</cfif>
<cfif len(show_all) EQ 0>
	<cfset show_all = "false" >
</cfif>
<cfif len(action) EQ 0>
	<cfset action = "entryPoint" >
</cfif>

<cfset pageTitle="Print Labels">
<cfinclude template="/shared/_header.cfm">
<cfinclude template="/Reports/functions/label_functions.cfm">

<cfswitch expression="#action#">
	<cfcase value="entryPoint">
		<cfoutput>
			<main class="container-fluid px-4 py-3" id="content">
				<h1 class="h2">Print Labels</h1>
				<!--- Obtain a list of reports that contain the limit_preserve_method marker --->
				<cfquery name="preservationRewrite" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					SELECT report_name 
					FROM cf_report_sql 
					WHERE 
						sql_text like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%-- ##limit_preserve_method##%">
				</cfquery>
				<!--- Obtain a list of reports that contain the limit_part_name marker --->
				<cfquery name="partnameRewrite" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					SELECT report_name 
					FROM cf_report_sql 
					WHERE 
						sql_text like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%-- ##limit_part_name##%">
				</cfquery>
				<cfif len(report) gt 0>
					<cfquery name="id" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
						SELECT report_id 
						FROM cf_report_sql 
						WHERE 
							upper(report_name)=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ucase(report)#">
					</cfquery>
					<cfif id.recordcount is 1 and id.report_id gt 0>
						<cflocation url='report_printer.cfm?action=print&report_id=#id.report_id#&collection_object_id=#collection_object_id#&container_id=#container_id#&transaction_id=#transaction_id#&sort=#sort#' addtoken="false">
					<cfelse>
						<div class="error">
							You tried to call this page with a report name, but no such report was found.
						</div>
					</cfif>
				</cfif>
				<!--- Obtain the list of reports --->
				<cfquery name="e" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					SELECT * 
					FROM cf_report_sql 
					WHERE report_name not like 'mcz_%' 
					ORDER BY report_name
				</cfquery>
				<!--- Obtain a list of collection codes for which this user has expressed a preference for seeing label reports for --->
				<cfquery name="usersColls" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					SELECT reportprefs 
					FROM CF_USERS 
					WHERE 
						username=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>
				<cfset collList = []>
				<cfloop query="usersColls">
					<cfset collList = listToArray("#reportprefs#") >
				</cfloop>
				<!--- Add the All code so that reports in the form __All will be shown to everyone.  --->
				<cfset added = ArrayPrepend(collList,"All") >
				<cfif usersColls.reportprefs EQ "">
					<p class="alert alert-info">
						You have not chosen the collections whose label reports are listed here by default.
						Choose them under MCZbase Settings on <a href="/users/UserProfile.cfm" target="_blank">your profile</a>,
						then reload this page; meanwhile, tick Include reports for other collections to see them all.
					</p>
				</cfif>
			
				<!--- Reports whose SQL carries the limit markers offer the preservation type and part name picklists. --->
				<cfset preserveLimitReports = {}>
				<cfloop query="preservationRewrite">
					<cfset preserveLimitReports[preservationRewrite.report_name] = true>
				</cfloop>
				<cfset partNameLimitReports = {}>
				<cfloop query="partnameRewrite">
					<cfset partNameLimitReports[partnameRewrite.report_name] = true>
				</cfloop>
				<cfset reportsForUsersCollections = 0>
				<cfset showAllChecked = "">
				<cfif show_all IS "true">
					<cfset showAllChecked = "checked">
				</cfif>
				<form name="print" id="print" method="post" action="report_printer.cfm">
					<input type="hidden" name="action" value="print">
					<input type="hidden" name="transaction_id" value="#transaction_id#">
					<input type="hidden" name="container_id" value="#container_id#">
					<input type="hidden" name="result_id" value="#encodeForHtmlAttribute(result_id)#">
					<input type="hidden" name="collection_object_id" value="#collection_object_id#">
					<script>
						var reportPickerTargets = {
							heading: "selectedReportName",
							description: "report_description_section",
							printButton: "printReportButton",
							preserveLimitSection: "preserve_limit_section",
							partNameLimitSection: "part_name_limit_section"
						};
					</script>
					<!--- align-items-start: the list column must not move when the details column changes height. --->
					<div class="row align-items-start">
						<div class="col-12 col-md-5 col-xl-4 mb-3">
							<fieldset>
								<legend class="h3">Report to print</legend>
								<label for="reportFilter" class="data-entry-label">Filter reports by name</label>
								<input type="text" id="reportFilter" class="data-entry-input" autocomplete="off" aria-describedby="reportFilterCount" oninput="filterReportList('reportFilter', 'showAllReports', 'reportList', 'reportFilterCount');">
								<div class="form-check my-1">
									<input type="checkbox" id="showAllReports" class="form-check-input" #showAllChecked# onchange="filterReportList('reportFilter', 'showAllReports', 'reportList', 'reportFilterCount');">
									<label for="showAllReports" class="form-check-label">Include reports for other collections</label>
								</div>
								<output id="reportFilterCount" class="d-block small text-secondary mb-1"></output>
								<div id="reportList" class="report-list border rounded bg-white">
									<cfloop query="e">
										<cfset show = 0 >
										<!---
										  Take the part of the report name after the double underscore,
										  then explode the collection codes in it on underscores
										--->
										<cfset repBit = REMatch('__[a-zA-Z_]+$',#report_name#)>
										<cfif NOT ArrayIsEmpty(repBit)>
											<cfset repList = listToArray(#repBit[1]#,"_",true)>
											<!--- If the report name includes a collection code in the user's list, then show it. --->
											<cfloop index="element" array="#repList#">
												<cfloop index="cel" array="#collList#">
													<cfif cel EQ element >
														<cfset show = 1 >
													</cfif>
												</cfloop>
											</cfloop>
										</cfif>
										<!--- All reports are listed; those for other collections are hidden until asked for, so looking at them keeps the report picked. --->
										<cfset defaultShown = "false">
										<cfset itemClass = "report-list-item">
										<cfif show EQ 1>
											<cfset defaultShown = "true">
											<cfset reportsForUsersCollections = reportsForUsersCollections + 1>
										<cfelseif show_all IS NOT "true">
											<cfset itemClass = "report-list-item d-none">
										</cfif>
										<cfset hasPreserveLimit = "false">
										<cfif structKeyExists(preserveLimitReports, e.report_name)>
											<cfset hasPreserveLimit = "true">
										</cfif>
										<cfset hasPartNameLimit = "false">
										<cfif structKeyExists(partNameLimitReports, e.report_name)>
											<cfset hasPartNameLimit = "true">
										</cfif>
										<div class="#itemClass#" data-default-shown="#defaultShown#" data-report-name="#encodeForHtmlAttribute(lcase(e.report_name))#">
											<input type="radio" name="report_id" id="report_id_#e.report_id#" value="#e.report_id#" class="mr-1" data-report-name-text="#encodeForHtmlAttribute(e.report_name)#" data-preserve-limit="#hasPreserveLimit#" data-part-name-limit="#hasPartNameLimit#" onchange="selectReport(this, reportPickerTargets);">
											<label for="report_id_#e.report_id#" class="mb-0">#encodeForHtml(e.report_name)#</label>
										</div>
									</cfloop>
								</div>
								<cfif reportsForUsersCollections EQ 0>
									<p class="mt-2">No reports are configured for your collections; check Include reports for other collections to see them all.</p>
								</cfif>
							</fieldset>
						</div>
						<div class="col-12 col-md-7 col-xl-8 mb-3">
							<div class="report-detail">
								<h2 class="h3" id="selectedReportName">No report selected</h2>
								<div id="report_description_section" class="mb-2">Select a report from the list.</div>
								<div id="preserve_limit_section" class="d-none mb-2">
									<cfif len(collection_object_id) gt 0>
										<label for="preserve_limit" class="data-entry-label">Limit to Preservation Type:</label>
										<cfquery name="partsList" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
											SELECT count(*) as ct, preserve_method 
											FROM specimen_part
											LEFT JOIN cataloged_item on derived_from_cat_item = cataloged_item.collection_object_id
											WHERE 
												cataloged_item.collection_object_id in
												( <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#collection_object_id#" list="yes"> )
											GROUP BY preserve_method
										</cfquery>
										<select name="preserve_limit" id="preserve_limit" class="data-entry-select w-auto">
											<option value="">All</option>
											<cfloop query="partsList">
												<option value="#encodeForHtmlAttribute(preserve_method)#">#encodeForHtml(preserve_method)# (#ct#)</option>
											</cfloop>
										</select>
									</cfif>
									<details class="small mt-1">
										<summary>About this limit</summary>
										<p>Many reports are configured to limit printing of labels to a class of preservation type (e.g. fluid or dry), but will print one label for each preservation type in that class.  In some cases it is desirable to print reports for only one particular preservation type.  Reports that have been configured to also use this pick list can limit labels to a single preservation type (e.g 70% ethanol).  If you pick "All", one label will be printed for each part with the preservation type allowed for by the label (e.g. any fluid type).  If you pick a specific preservation type from the picklist, one label will be printed for each part with the preservation type that you picked.  This pick list further filters rather than overiding the preservation types allowed by the selected report, if you pick "Dry", or another preservation type that is not normally included on that particular label report, for a Fluid label, you will get an empty report.</p>
									</details>
								</div>
								<div id="part_name_limit_section" class="d-none mb-2">
									<cfif len(collection_object_id) gt 0>
										<label for="part_name_limit" class="data-entry-label">Limit to Part Name:</label>
										<cfquery name="partNameList" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
											SELECT count(*) as ct, part_name
											FROM specimen_part
											LEFT JOIN cataloged_item on derived_from_cat_item = cataloged_item.collection_object_id
											WHERE 
												cataloged_item.collection_object_id in
												( <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#collection_object_id#" list="yes"> )
											GROUP BY part_name 
										</cfquery>
										<select name="part_name_limit" id="part_name_limit" class="data-entry-select w-auto">
											<option value="">All</option>
											<cfloop query="partNameList">
												<option value="#encodeForHtmlAttribute(part_name)#">#encodeForHtml(part_name)# (#ct#)</option>
											</cfloop>
										</select>
									</cfif>
									<details class="small mt-1">
										<summary>About this limit</summary>
										<p>In some cases, for reports that print one label per part, it is desirable to print reports for only one part name.  Reports that have been configured to also use this pick list can limit labels to a single part name (e.g whole animal).  If you pick "All", one label will be printed for each part.  If you pick a specific part name from the picklist, one label will be printed for each part (possibly also limited to a selected preservation type) that you picked.  This pick list further filters rather than overiding the preservation types allowed by the selected report.</p>
									</details>
								</div>
								<input id="printReportButton" type="submit" value="Print Report" class="btn btn-xs btn-primary disabled" disabled>
							</div>
						</div>
					</div>
					<script>
						$(document).ready(function() {
							filterReportList('reportFilter', 'showAllReports', 'reportList', 'reportFilterCount');
							// a browser restoring the form on Back may bring back a checked report
							var checkedReport = $("##reportList input[type=radio]:checked");
							if (checkedReport.length > 0) {
								selectReport(checkedReport[0], reportPickerTargets);
							}
						});
					</script>
				</form>
				<div>
					There are a total of #e.recordcount# reports for printing labels, #reportsForUsersCollections# of them for the collections you work with.
				</div>
				<div>See the <a href="/Reports/listReports.cfm" target="_blank">summary of all reports</a> to see descriptions of all reports.</div>
				<cfif isdefined("session.roles") and listcontainsnocase(session.roles,"manage_codetables")>
					<!--- TODO: Need a separate role for report management --->
					<div><a href="/Reports/reporter.cfm" target="_blank">Manage Reports</a></div>
				</cfif>
			</main>
		</cfoutput>
	</cfcase>
	<!------------------------------------------------------>
	<cfcase value="print">
		<cfoutput>
			<cfif len(report_id) EQ 0>
				<cfthrow message="No report_id was specified for a report to print.">
			</cfif>
			<cfquery name="e" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
				SELECT * 
				FROM cf_report_sql 
				WHERE 
					report_id=<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#report_id#">
			</cfquery>
			<cfif len(e.sql_text) gt 0>
				<!--- The limits and the other identifier type go inside quotes in the report SQL: accept
					only values from their code tables, and double any quote in them. --->
				<cfset variables.preserveLimitSql = "">
				<cfif len(preserve_limit) gt 0>
					<cfquery name="checkPreserveLimit" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="checkPreserveLimit_result">
						SELECT count(*) ct
						FROM ctspecimen_preserv_method
						WHERE preserve_method = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#preserve_limit#">
					</cfquery>
					<cfif checkPreserveLimit.ct EQ 0>
						<cfthrow message="Unknown preservation method for the preservation type limit.">
					</cfif>
					<cfset variables.preserveLimitSql = replace(preserve_limit, "'", "''", "all")>
				</cfif>
				<cfset variables.partNameLimitSql = "">
				<cfif len(part_name_limit) gt 0>
					<cfquery name="checkPartNameLimit" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="checkPartNameLimit_result">
						SELECT count(*) ct
						FROM ctspecimen_part_name
						WHERE part_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#part_name_limit#">
					</cfquery>
					<cfif checkPartNameLimit.ct EQ 0>
						<cfthrow message="Unknown part name for the part name limit.">
					</cfif>
					<cfset variables.partNameLimitSql = replace(part_name_limit, "'", "''", "all")>
				</cfif>
				<cfset variables.otherIdentifierSql = "">
				<cfif e.sql_text contains "##session.CustomOtherIdentifier##" AND isDefined("session.CustomOtherIdentifier") AND len(session.CustomOtherIdentifier) GT 0>
					<cfquery name="checkOtherIdentifier" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="checkOtherIdentifier_result">
						SELECT count(*) ct
						FROM ctcoll_other_id_type
						WHERE other_id_type = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.CustomOtherIdentifier#">
					</cfquery>
					<cfif checkOtherIdentifier.ct EQ 0>
						<cfthrow message="Your preferred other identifier type is not a known other identifier type; choose another in your profile.">
					</cfif>
					<cfset variables.otherIdentifierSql = replace(session.CustomOtherIdentifier, "'", "''", "all")>
				</cfif>
				<!--- The query to obtain the report data is in cf_report_sql.sql_text --->
				<cfset sql=e.sql_text>
				<cfif sql contains "##transaction_id##">
					yeppers
					<cfset sql=replace(sql,"##transaction_id##",#transaction_id#,"all")>
				<cfelse>
					noper
				</cfif>
				<cfif sql contains "##collection_object_id##">
					<cfset sql=replace(sql,"##collection_object_id##",#collection_object_id#,"All")>
				</cfif>
				<!---  Include comment and the special tag '#limit_preserve_method#' 
					to allow optional insertion of a preservation type limit on the report query 
					in the form "-- #limit_preserve_method#" as a where clause other than the last where clause in the query.
				--->
				<cfif sql contains "-- ##limit_preserve_method##">
					<cfif len(variables.preserveLimitSql) gt 0>
						<cfset sql=replace(sql,"-- ##limit_preserve_method##","specimen_part.preserve_method = '#variables.preserveLimitSql#' AND ","All")>
					<cfelse>
						<cfset sql=replace(sql,"-- ##limit_preserve_method##",'',"All")>
					</cfif>
				</cfif>
				<!---  Include comment and the special tag '#limit_part_name#' 
						to allow optional insertion of a preservation type limit on the report query 
						in the form "-- #limit_part_name#" as a where clause other than the last where clause in the query.
				--->
				<cfif sql contains "-- ##limit_part_name##">
					<cfif len(variables.partNameLimitSql) gt 0>
						<cfset sql=replace(sql,"-- ##limit_part_name##","specimen_part.part_name = '#variables.partNameLimitSql#' AND ","All")>
					<cfelse>
						<cfset sql=replace(sql,"-- ##limit_part_name##",'',"All")>
					</cfif>
				</cfif>
				<cfif sql contains "##container_id##">
					<cfset sql=replace(sql,"##container_id##",#container_id#)>
				</cfif>
		
				<cfif sql contains "##session.CustomOtherIdentifier##">
					<cfset sql=replace(sql,"##session.CustomOtherIdentifier##",variables.otherIdentifierSql,"all")>
				</cfif>
				<cfif sql contains "##session.SpecSrchTab##">
					<cfset sql=replace(sql,"##session.SpecSrchTab##",#session.SpecSrchTab#,"all")>
				</cfif>
				<cfif sql contains "##session.projectReportTable##">
					<cfset sql=replace(sql,"##session.projectReportTable##",#session.projectReportTable#,"all")>
				</cfif>
		
				<cfif len(#sort#) gt 0 and #sql# does not contain "order by">
					<cfif #sort# eq "cat_num_pre_int"> 
		  				<cfset ssql=sql & " order by cat_num_prefix, cat_num_integer ">
					<cfelse>
		  				<cfset ssql=sql & " order by #sort#">
					</cfif>
				<cfelse>
					<cfset ssql=sql>
				</cfif>
				<hr>#encodeForHtml(ssql)#<hr>
			 	<cftry>
					<cfquery name="d" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
						#preservesinglequotes(ssql)#
					</cfquery>
				<cfcatch>
					<!--- sort can fail here, or below where d is sorted, if they try to sort by things that are not in the query --->
					<cfquery name="d" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
						#preservesinglequotes(sql)#
					</cfquery>
				</cfcatch>
				</cftry>
			<cfelse>
				<!--- cf_report_sql.sql_text is null --->
				<!--- need something to pass to the function --->
				<cfset d="">
			</cfif>
		
			<!---  Can call a custom function here to obtain or transform the query --->
			<cfif len(e.pre_function) gt 0>
				<!---  e.sql may be empty and e.pre_function may point to a query from a CustomTag --->
				<!---  The query for loan invoices comes from a CustomTag --->
				<!---  Other reports may have a query in e.sql and have it modified by e.pre_function --->
				<!--- called by name from the functions label_functions.cfm defines, rather than evaluated --->
				<cfset preFunctionName = trim(e.pre_function)>
				<cfif NOT structKeyExists(variables, preFunctionName) OR NOT isCustomFunction(variables[preFunctionName])>
					<cfthrow message="Unknown pre-function for this report: #encodeForHtml(preFunctionName)#">
				</cfif>
				<cfset preFunction = variables[preFunctionName]>
				<cfset d = preFunction(d)>
			</cfif>
		
			<!---  Add the sort if one is not present (to add a sort to a query from CustomTags --->
			<!---  Supports sort order on loan invoice --->
			<cfif len(#sort#) gt 0 and #d.getMetaData().getExtendedMetaData().sql# does not contain " order by ">
				 <cfif #sort# eq "cat_num_pre_int"> 
						<cfset comparator = function(item1, item2) { 
							i = compare(item1['cat_num_prefix'],item2['cat_num_prefix']); 
							if (i!=0) return i;
							return compare(NumberFormat(item1['cat_num_integer'],"00000000000."),NumberFormat(item2['cat_num_integer'],"00000000000."));
						} >
				 <cfelse>
						<cfset comparator = function(item1, item2) { return compare(item1['#sort#'],item2['#sort#']); } >
				 </cfif>
					<cfset QuerySort(d,comparator)>
			</cfif>
		
			<cfif e.report_format is "pdf">
				<cfset extension="pdf">
			<cfelseif e.report_format is "RTF">
				<cfset extension="rtf">
			<cfelse>
				<cfset extension="rtf">
			</cfif>
			<cfif Right(e.report_template,4) EQ ".cfr"> 
				<cfreport format="#e.report_format#"
					template="#application.webDirectory#/Reports/templates/#e.report_template#"
					query="d"
					overwrite="true"></cfreport>
			<cfelseif Right(e.report_template,4) EQ ".cfm">
				<!--- .cfm report handlers are in /Reports/handlers/ --->
				<cflocation url="/Reports/handlers/#e.report_template#?target=#e.report_name#&result_id=#encodeForURL(result_id)#" addToken="false">
			<cfelse>
				<cfthrow message="Unknown report file type specified for the template: #encodeForHtml(e.report_template)#">
			</cfif> 
		</cfoutput>
	</cfcase>
</cfswitch>
<cfinclude template="/shared/_footer.cfm">
