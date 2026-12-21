<!--- info/bugs.cfm allow users to report issues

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
<cfset variables.pageTitle = "Report Bug">
<cfinclude template="/shared/_header.cfm">
<cfif NOT structKeyExists(variables, "recaptchaWidget")>
	<cfinclude template="/shared/component/captcha.cfc" runOnce="true">
</cfif>
<cfif NOT structKeyExists(variables, "clientAddress")>
	<cfinclude template="/shared/component/clientAddress.cfc" runOnce="true">
</cfif>

<cfset variables.FEEDBACK_INSTRUCTIONS = "Include DETAILS of the problem plus the text of any error you received, the catalog number of the record causing the issue, or the URL of the non-functioning page.">

<!--- action arrives by GET (links to the report form) or by POST from the report form, which posts
	every other field.  Reports are read and managed in Bugzilla. --->
<cfparam name="url.action" default="">
<cfparam name="form.action" default="">
<cfif len(form.action) GT 0>
	<cfset variables.action = form.action>
<cfelse>
	<cfset variables.action = url.action>
</cfif>
<cfif len(variables.action) EQ 0>
	<cfset variables.action = "bugReportForm">
</cfif>
<cfset variables.POSTED_FIELDS = "bugzilla_component,complaint,reported_name,user_email,user_priority">
<cfloop list="#variables.POSTED_FIELDS#" index="variables.parameterName">
	<cfparam name="form.#variables.parameterName#" default="">
	<cfset variables[variables.parameterName] = form[variables.parameterName]>
</cfloop>

<!--- Check a submitted report before saving it.  If anything is wrong, show the form again with the
	problems listed and the entered values kept. --->
<cfset variables.problems = []>
<cfset variables.redisplay = false>
<cfif variables.action EQ "save">
	<cfif NOT (isdefined("session.roles") AND listFindNoCase(session.roles,"coldfusion_user"))>
		<cfif NOT isRecaptchaCorrect("info/bugs.cfm")>
			<cfset arrayAppend(variables.problems, "The ""I'm not a robot"" check was not completed or could not be checked.")>
		</cfif>
	</cfif>
	<cfif variables.complaint EQ variables.FEEDBACK_INSTRUCTIONS OR len(trim(variables.complaint)) EQ 0>
		<cfset arrayAppend(variables.problems, "Please describe the problem.")>
	</cfif>
	<cfif NOT isdefined("session.username") OR len(session.username) EQ 0>
		<cfif REFind("http(s){0,1}://(?!#Application.hostName#)", variables.complaint) GT 0>
			<cfset arrayAppend(variables.problems, "Links to other sites can only be included by users who are logged in.")>
		</cfif>
	</cfif>
	<!--- refuse markup and links in the report --->
	<cfset variables.badStuff = "---a href,---script,[link,[url">
	<cfset variables.concatSub = "#variables.reported_name# #variables.complaint# #variables.user_email#">
	<cfset variables.concatSub = replace(variables.concatSub, chr(60), "---", "all")>
	<cfset variables.hasMarkup = false>
	<cfif ucase(variables.concatSub) contains "invalidTag">
		<cfset variables.hasMarkup = true>
	</cfif>
	<cfloop list="#variables.badStuff#" index="variables.badItem">
		<cfif ucase(variables.concatSub) contains ucase(variables.badItem)>
			<cfset variables.hasMarkup = true>
		</cfif>
	</cfloop>
	<cfif variables.hasMarkup>
		<cfset arrayAppend(variables.problems, "Reports may not contain markup or script.")>
	</cfif>
	<cfif arrayLen(variables.problems) GT 0>
		<cfset variables.action = "bugReportForm">
		<cfset variables.redisplay = true>
	</cfif>
</cfif>

<cfswitch expression="#variables.action#">
	<cfcase value="bugReportForm">
		<!--- The error page links here with its reference and message, to start the report. --->
		<cfparam name="url.error_reference" default="">
		<cfparam name="url.error_message" default="">
		<cfset variables.complaintText = "">
		<cfif REFind("^[0-9]{8}-[0-9A-F]{8}$", url.error_reference) GT 0>
			<cfset variables.complaintText = "Error reference: #url.error_reference#" & chr(10) & "Error message: #left(url.error_message, 1000)#" & chr(10) & chr(10)>
		</cfif>
		<!--- The Collection Panel's Collection Access widget links here to ask for accounts' removal.  The
			text is written here from the checked parts, not taken from the link, and only for those who
			can see that widget. --->
		<cfparam name="url.access_removal" default="">
		<cfparam name="url.accounts" default="">
		<cfparam name="url.collection_id" default="">
		<cfif listFind("collection,user", url.access_removal) GT 0
				AND isDefined("session.roles")
				AND (listFindNoCase(session.roles, "curatorial_associate") GT 0 OR listFindNoCase(session.roles, "global_admin") GT 0)>
			<cfset variables.removalAccounts = []>
			<cfloop list="#url.accounts#" index="variables.removalAccount">
				<cfif REFind("^[A-Za-z0-9_.@-]{1,60}$", trim(variables.removalAccount)) GT 0 AND arrayLen(variables.removalAccounts) LT 100>
					<cfset arrayAppend(variables.removalAccounts, trim(variables.removalAccount))>
				</cfif>
			</cfloop>
			<cfif arrayLen(variables.removalAccounts) GT 0>
				<cfquery name="getRemovalNames" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getRemovalNames_result">
					SELECT upper(cf_users.username) AS account, trim(cf_user_data.first_name || ' ' || cf_user_data.last_name) AS name
					FROM cf_users
						JOIN cf_user_data ON cf_users.user_id = cf_user_data.user_id
					WHERE upper(cf_users.username) IN (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ucase(arrayToList(variables.removalAccounts))#" list="yes">)
				</cfquery>
				<cfset variables.removalNames = {}>
				<cfloop query="getRemovalNames">
					<cfset variables.removalNames[getRemovalNames.account] = getRemovalNames.name>
				</cfloop>
				<cfset variables.accountLines = "">
				<cfloop array="#variables.removalAccounts#" index="variables.removalAccount">
					<cfset variables.accountLine = "- #variables.removalAccount#">
					<cfif structKeyExists(variables.removalNames, ucase(variables.removalAccount)) AND len(variables.removalNames[ucase(variables.removalAccount)]) GT 0>
						<cfset variables.accountLine = "#variables.accountLine# (#variables.removalNames[ucase(variables.removalAccount)]#)">
					</cfif>
					<cfset variables.accountLines = variables.accountLines & variables.accountLine & chr(10)>
				</cfloop>
				<cfset variables.accountCount = arrayLen(variables.removalAccounts)>
				<cfset variables.accountWord = "accounts">
				<cfif variables.accountCount EQ 1>
					<cfset variables.accountWord = "account">
				</cfif>
				<cfif url.access_removal EQ "user">
					<cfset variables.complaintText = "Remove #variables.accountCount# #variables.accountWord# as MCZbase users" & chr(10) & chr(10)
						& "Please remove these accounts as MCZbase users:" & chr(10)
						& variables.accountLines>
				<cfelse>
					<cfset variables.collectionName = "">
					<cfset variables.collectionRole = "">
					<cfif isValid("integer", url.collection_id)>
						<cfquery name="getRemovalCollection" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getRemovalCollection_result">
							SELECT collection, lower(institution_acronym || '_' || collection_cde) AS collection_role
							FROM collection
							WHERE collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#url.collection_id#">
						</cfquery>
						<cfset variables.collectionName = getRemovalCollection.collection>
						<cfset variables.collectionRole = getRemovalCollection.collection_role>
					</cfif>
					<cfif len(variables.collectionName) GT 0>
						<cfset variables.complaintText = "Remove #variables.accountCount# #variables.accountWord# from #variables.collectionName#" & chr(10) & chr(10)
							& "Please remove access to the #variables.collectionName# collection's data (role #variables.collectionRole#) for these accounts:" & chr(10)
							& variables.accountLines>
					</cfif>
				</cfif>
				<cfif len(variables.complaintText) GT 0>
					<cfset variables.complaintText = variables.complaintText & chr(10) & "Requested from the Collection Panel." & chr(10)>
				</cfif>
			</cfif>
		</cfif>
		<cfoutput>
			<cfset variables.reportedName = "">
			<cfset variables.email = "">
			<cfif isDefined("session.username") AND len(session.username) GT 0>
				<cfif isDefined("session.username") AND listFindNoCase(session.roles,"coldfusion_user")>
					<cfquery name="getUserInfo" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getUserInfo_result">
						SELECT username, preferred_agent_name.agent_name, GET_EMAILADDRESSES(agent_name.agent_id,', ') emails
						FROM cf_users
							left join agent_name on cf_users.username = agent_name.agent_name and agent_name.agent_name_type = 'login'
							left join preferred_agent_name on agent_name.agent_id = preferred_agent_name.agent_id
						WHERE
							username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
					</cfquery>
				<cfelse>
					<cfquery name="getUserInfo" datasource="cf_dbuser" result="getUserInfo_result">
						SELECT username, first_name || ' ' || last_name as agent_name, email as emails
						FROM cf_users
							left join cf_user_data on cf_users.user_id = cf_user_data.user_id
						WHERE
							username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
					</cfquery>
				</cfif>
				<cfif getUserInfo.recordcount EQ 1>
					<cfloop query="getUserInfo">
						<cfset variables.reportedName = getUserInfo.agent_name>
						<cfset variables.email = getUserInfo.emails>
					</cfloop>
				</cfif>
			</cfif>
			<cfif variables.redisplay>
				<cfset variables.reportedName = variables.reported_name>
				<cfset variables.email = variables.user_email>
				<cfset variables.complaintText = variables.complaint>
			</cfif>
			<main class="container py-3" id="content">
				<section class="container-fluid">
					<div class="row mx-0 mb-3">
						<div class="search-box">
							<div class="search-box-header">
								<h1 class="h2 text-white mb-1 pt-2" id="formheading">Provide Feedback</h1>
							</div>
							<div class="col-12 px-4 py-1">
								<ul class="pt-3">
									<cfif isdefined("session.roles") AND listFindNoCase(session.roles,"coldfusion_user")>
										<li class="mb-1">Use this form to ask questions about how to use MCZbase when you can&apos;t find the answer on the <a href="https://code.mcz.harvard.edu/wiki/index.php/Using_MCZbase" target="_blank">wiki</a> (Select: <i>I have a question</i>).</li>
										<li class="my-1">Use this form to report problems that you have encountered while using the database, including bulkoading data (Select: <i>A bug or issue with MCZbase</i> and priority low, normal, or high).</li>
										<li class="mb-1">Use this form to make suggestions to improve MCZbase (Select: <i>Enhancement Request</i>).</li>
										<li class="mb-1">Use this form to make a request for assistance from the informatics team with importing or exporting data in support of a workflow for tasks not addressed by the bulkloaders (Select: <i>Workflow Support</i>).</li>
										<li class="mb-1">Use this form to report problems with agent, locality, event, etc. data that you are not able to resolve yourself (Select: <i>A problem with data</i>).</li>
										<li class="mb-1">You can use this form to report errors with specimen, taxon, publication, or project data that you are not able to resolve yourself, but use of annotation with the "Report Bad Data" links included on the Specimen Detail and other pages is preferrable, as you can review and comment on annotations.</li>
									<cfelseif isdefined("session.username") and len(session.username) GT 0>
										<li class="my-1">Use this form to report problems you have encountered while using the database.</li>
										<li class="mb-1">You can use this form to report errors with specimen data or you can use the "Report Bad Data" link included on Search Results or Specimen Detail pages.</li>
										<cfif len(variables.email) EQ 0>
											<li class="mb-1">Include your email address if you wish to be contacted when the issue has been addressed. Your email address will <b>not</b> be released or publicly displayed on our site.</li>
										</cfif>
									<cfelse>
										<li class="my-1">Use this form to report problems you have encountered while using the database.</li>
										<li class="mb-1">To report problems or errors with specimen data, you may use this form, or if logged in, you may use the "Report Bad Data" link included on Search Results or Specimen Detail pages.</li>
										<li class="mb-1">Include your email address if you wish to be contacted when the issue has been addressed. Your email address will <b>not</b> be released or publicly displayed on our site.</li>
									</cfif>
								</ul>
							</div>
							<div class="col-12 px-4 py-1">
								<cfif arrayLen(variables.problems) GT 0>
									<div class="alert alert-danger" role="alert">
										<p class="mb-1">Your report was not submitted:</p>
										<ul class="mb-0">
											<cfloop array="#variables.problems#" index="variables.problem">
												<li>#encodeForHtml(variables.problem)#</li>
											</cfloop>
										</ul>
									</div>
								</cfif>
								<form name="bug" method="post" action="/info/bugs.cfm">
									<input type="hidden" name="action" value="save">
									<div class="form-row mb-2">
										<div class="col-12 col-md-6">
											<label for="reported_name" class="data-entry-label">Name</label>
											<input type="text" name="reported_name" id="reported_name" class="data-entry-input" value="#encodeForHtml(variables.reportedName)#">
										</div>
										<div class="col-12 col-md-6">
											<label for="user_email" class="data-entry-label">Email</label>
											<input type="text" name="user_email" id="user_email" class="data-entry-input" value="#encodeForHtml(variables.email)#">
										</div>
										<div class="col-12">
											<h2 class="h4 pt-3 px-1">Please provide as much detail as possible. We do not know what you see unless you write about it in the report.</h2>
											<cfif isdefined("session.roles") AND listFindNoCase(session.roles,"coldfusion_user")>
												<h2 class="h4 pt-1 px-1">Please include the page you are seeing the issue on, and the specific catalog number, loan number, etc. that you are seeing the problem with.</h2>
											</cfif>
										</div>
										<cfif isdefined("session.roles") AND listFindNoCase(session.roles,"coldfusion_user")>
											<div class="col-12 py-3">
												<label for="component" class="data-entry-label">What would you like to report:</label>
												<select name="bugzilla_component" id="component" size="1" class="data-entry-select">
													<cfset variables.selectedComponent = "Web Interface">
													<cfif variables.redisplay AND len(variables.bugzilla_component) GT 0>
														<cfset variables.selectedComponent = variables.bugzilla_component>
													</cfif>
													<cfloop list="Web Interface|A bug or issue with MCZbase,Questions|I have a question,Data|A problem with data,EnhancementRequest|I have an Enhancement Request,WorkflowSupport|I am requesting Workflow Support" index="variables.componentOption">
														<cfset variables.componentValue = listFirst(variables.componentOption, "|")>
														<cfset variables.selected = "">
														<cfif variables.componentValue EQ variables.selectedComponent>
															<cfset variables.selected = "selected">
														</cfif>
														<option value="#variables.componentValue#" #variables.selected#>#listLast(variables.componentOption, "|")#</option>
													</cfloop>
												</select>
											</div>
											<script>
												$(document).ready(function(){ 
													$('##component').on('change',setPriorityList);
													setPriorityList();
												});
												function setPriorityList() { 
													var targetComponent = $('##component').val();
													var currentPriority = $('##user_priority').val();
													if (targetComponent==="WorkflowSupport") {
														$('##user_priority').empty().append('<option selected="selected" value="0">Low Priority</option>');
													}
													if (targetComponent==="EnhancementRequest") {
														$('##user_priority').empty().append('<option selected="selected" value="6">Enhancement Request</option>');
													}
													if (targetComponent==="Questions") {
														var sel2 = "selected";
														var sel4 = "";
														if (currentPriority=="4") { 
															var sel2 = "";
															var sel4 = "selected";
														}
														$('##user_priority').empty().append('<option '+sel2+' value="2">Normal Priority</option>');
														$('##user_priority').append('<option '+sel4+' value="4">High Priority</option>');
													}
													if (targetComponent==="Data") {
														var sel2 = "selected";
														var sel4 = "";
														if (currentPriority=="4") { 
															var sel2 = "";
															var sel4 = "selected";
														}
														$('##user_priority').empty().append('<option '+sel2+' value="2">Normal Priority</option>');
														$('##user_priority').append('<option '+sel4+' value="4">High Priority</option>');
													}
													if (targetComponent==="Web Interface") {
														var sel0 = "";
														var sel2 = "selected";
														var sel4 = "";
														var sel6 = "";
														if (currentPriority=="0") { 
															var sel0 = "selected";
															var sel2 = "";
															var sel4 = "";
															var sel6 = "";
														}
														if (currentPriority=="4") { 
															var sel0 = "";
															var sel2 = "";
															var sel4 = "selected";
															var sel6 = "";
														}
														if (currentPriority=="6") { 
															var sel0 = "";
															var sel2 = "";
															var sel4 = "";
															var sel6 = "selected";
														}
														$('##user_priority').empty().append('<option '+sel0+' value="0">Low Priority</option>');
														$('##user_priority').append('<option '+sel2+' value="2">Normal Priority</option>');
														$('##user_priority').append('<option '+sel4+' value="4">High Priority</option>');
													}
												}
											</script>
										<cfelse>
											<input type="hidden" name="bugzilla_component" value="Web Interface">
										</cfif>
										<div class="col-12">
											<label for="complaint" class="data-entry-label">Feedback</label>
											<textarea name="complaint" id="complaint" rows="15"  class="data-entry-textarea reqdClr autogrow" style = "min-height: 100px;" placeholder="#encodeForHtml(variables.FEEDBACK_INSTRUCTIONS)#" required>#encodeForHtml(variables.complaintText)#</textarea>
										</div>
										<script>
											// Make textarea with autogrow class be bound to the autogrow function on key up
											$(document).ready(function() { 
												$("textarea.autogrow").keyup(autogrow);
												$('textarea.autogrow').keyup();
											});
										</script>
										<div class="col-12 py-3">
											<label for="user_priority" class="data-entry-label">Priority</label>
											<select name="user_priority" id="user_priority" size="1" class="data-entry-select">
												<cfset variables.selectedPriority = "2">
												<cfif variables.redisplay AND len(variables.user_priority) GT 0>
													<cfset variables.selectedPriority = variables.user_priority>
												</cfif>
												<cfloop list="0|Low Priority,2|Normal Priority,6|Enhancement Request,4|High Priority" index="variables.priorityOption">
													<cfset variables.priorityValue = listFirst(variables.priorityOption, "|")>
													<cfset variables.selected = "">
													<cfif variables.priorityValue EQ variables.selectedPriority>
														<cfset variables.selected = "selected">
													</cfif>
													<option value="#variables.priorityValue#" #variables.selected#>#listLast(variables.priorityOption, "|")#</option>
												</cfloop>
											</select>
										</div>
										<cfif isdefined("session.roles") AND listFindNoCase(session.roles,"coldfusion_user")>
											<!--- captcha not needed --->
										<cfelse>
											<div class="col-12">
												#recaptchaWidget()#
											</div>
										</cfif>
										<div class="col-12 mt-1">
											<input type="submit" value="Submit Bug Report" class="btn btn-xs btn-primary my-1" >
										</div>
									</div>
								</form>
							</div>
						</div>
					</div>
				</section>
			</main>
		</cfoutput>
	</cfcase>
	<!------------------------------------------------------------>
	<cfcase value="save">
		<cfoutput>
		<main class="container py-3" id="content" >
			<cfif variables.bugzilla_component EQ "EnhancementRequest">
				<cfset variables.bugzilla_component = "Web Interface">
				<cfset variables.user_priority = "6">
			</cfif>
			<cfset variables.ipaddress = clientAddress()>
			<cfif len(variables.ipaddress) EQ 0>
				<cfset variables.ipaddress = "unknown">
			</cfif>
			<cfset variables.user_id = 0>
			<cfif isdefined("session.username") and len(session.username) gt 0>
				<cfquery name="isUser" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="isUser_result">
					SELECT user_id
					FROM cf_users
					WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>
				<cfset variables.user_id = isUser.user_id>
			</cfif>
			<cfquery name="getNextBugId" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getNextBugId_result">
				SELECT max(bug_id) + 1 AS id FROM cf_bugs
			</cfquery>
			<cfset variables.thisDate = dateformat(now(),"yyyy-mm-dd")>
			<cfset variables.insertErrorMessage = "">
			<cfset variables.submitErrors = []>
			<cftry>
				<cfquery name="newBug" datasource="cf_dbuser" result="newBug_result">
					INSERT INTO cf_bugs (
						bug_id,
						user_id,
						reported_name,
						form_name,
						complaint,
						suggested_solution,
						user_priority,
						user_remarks,
						user_email,
						submission_date)
					VALUES (
						<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#getNextBugId.id#">,
						<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.user_id#">,
						<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.reported_name#">,
						'',
						<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.complaint#">,
						'',
						<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.user_priority#">,
						'',
						<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.user_email#">,
						<cfqueryparam cfsqltype="CF_SQL_TIMESTAMP" value="#variables.thisDate#">
					)
				</cfquery>
			<cfcatch>
				<cfset variables.insertErrorMessage = "Insert into cf_bugs failed: #cfcatch.message#">
			</cfcatch>
			</cftry>
			<cfset variables.sentok = "true">
			<cfif listFind("Web Interface,Data,Questions,WorkflowSupport", variables.bugzilla_component) EQ 0>
				<cfset variables.bugzilla_component = "Web Interface">
			</cfif>
			<cftry>
				<cfmail to="#Application.bugReportEmail#" subject="ColdFusion bug report submitted" from="BugReport@#Application.fromEmail#" type="html">
<p>Reported Name: #encodeForHtml(variables.reported_name)# (AKA #encodeForHtml(session.username)#) submitted a bug report on #variables.thisDate#.</p>

<p>Complaint: #encodeForHtml(variables.complaint)#</p>

<p>Priority: #encodeForHtml(variables.user_priority)#</p>

<p>Email: #encodeForHtml(variables.user_email)#</p>

<p>Request: #encodeForHtml(variables.bugzilla_component)#</p>

#encodeForHtml(variables.insertErrorMessage)#
				</cfmail>
			<cfcatch>
				<cfset arrayAppend(variables.submitErrors, "Unable to send the report by email to the administrators: #cfcatch.Message#")>
				<cfset variables.sentok = "false">
			</cfcatch>
			</cftry>

			<!--- create a bugzilla bug from the bugreport --->
			<cfset variables.summary = left(variables.complaint,60)><!--- obtain the begining of the complaint as a bug summary --->
			<cfset variables.bugzilla_priority = "@priority = P3">
			<cfset variables.bugzilla_severity = "@bug_severity = normal">
			<cfset variables.human_importance = "Submitter Importance = Normal Priority [#variables.user_priority#]">
			<cfif variables.user_priority EQ "0" >
				<cfset variables.bugzilla_priority = "@priority = P5">
				<cfset variables.bugzilla_severity = "@bug_severity = minor">
				<cfset variables.human_importance = "Submitter Importance = Low Priority [#variables.user_priority#]">
			</cfif>
			<cfif variables.user_priority EQ "1" >
				<cfset variables.bugzilla_priority = "@priority = P4">
			</cfif>
			<cfif variables.user_priority EQ "2" >
				<cfset variables.bugzilla_priority = "@priority = P3">
			</cfif>
			<cfif variables.user_priority EQ "6" >
				<cfset variables.bugzilla_priority = "@priority = P3">
				<cfset variables.bugzilla_severity = "@bug_severity = enhancement">
				<cfset variables.human_importance = "Submitter Importance = Enhancement Request [#variables.user_priority#]">
			</cfif>
			<cfif variables.user_priority EQ "3" >
				<cfset variables.bugzilla_priority = "@priority = P2">
			</cfif>
			<cfif variables.user_priority EQ "4" >
				<cfset variables.bugzilla_priority = "@priority = P1">
				<cfset variables.bugzilla_severity = "@bug_severity = major">
				<cfset variables.human_importance = "Submitter Importance = High Priority [#variables.user_priority#]">
			</cfif>
			<cfset variables.newline = Chr(13) & Chr(10)>
			<cfset variables.bugID = "">
			<cftry>
				<cfif len(Application.bugzilla_api_key) GT 0>
					<!--- this should be the api key of bugzilla_user to have the bug attributed to MCZbase --->
					<cfset variables.bugzilla_api_key = Application.bugzilla_api_key>
					<cfset variables.bugzilla_path = "/bugzilla">

					<!--- Sanitize the inputs to handle quotes --->
					<!--- Keep "(Username: {username})" in the description: bugs are filed as the bug reporting account, so
						getMyBugReportsHtml in users/component/functions.cfc finds a user's bugs by querying Bugzilla for that text. --->
					<cfset variables.sanitizedSummary = Replace(variables.summary, '"', '\"', 'all')>
					<cfset variables.sanitizedDescription = Replace("Bug report by: #variables.reported_name# (Username: #session.username#) Email: #variables.user_email# IP Address: #variables.ipaddress# #variables.newline#Complaint: #variables.complaint##variables.newline##variables.newline##variables.human_importance#", '"', '\"', 'all')>

					<!--- Create a ColdFusion structure for the payload --->
					<cfset variables.bugData = {
						"rep_platform": "PC",
						"op_sys": "Linux",
						"product": "MCZbase",
						"component": "#variables.bugzilla_component#",
						"version": "2.5.1merge",
						"summary": variables.sanitizedSummary,
						"description": variables.sanitizedDescription,
						"priority": "#ListLast(variables.bugzilla_priority, ' ')#",
						"severity": "#ListLast(variables.bugzilla_severity, ' ')#",
						"api_key": "#variables.bugzilla_api_key#"
					}>

					<!--- Serialize the structure to JSON --->
					<cfset variables.jsonPayload = SerializeJSON(variables.bugData)>

					<cfhttp method="POST" url="https://#Application.bugzilla_api_url##variables.bugzilla_path#/rest/bug" result="bugzillaResult">
						<cfhttpparam type="header" name="Content-Type" value="application/json">
						<cfhttpparam type="header" name="Accept" value="application/json">
						<cfhttpparam type="body" value='#variables.jsonPayload#'>
					</cfhttp>
					<cfif NOT (variables.bugzillaResult.statusCode EQ "200 OK" OR variables.bugzillaResult.statusCode EQ "201 Created")>
						<cfif isDefined("session.username") AND listFindNoCase(session.roles,"global_admin")>
							<cfdump var="#variables.bugzillaResult#">
						</cfif>
						<cfthrow message= "Error creating bug, response was: #variables.bugzillaResult.statusCode#" >
					<cfelse>
						<!--- check that bugzillaResult.fileContent contains json with a bug id --->
						<cfif NOT structKeyExists(DeserializeJSON(variables.bugzillaResult.fileContent), "id")>
							<cfif isDefined("session.username") AND listFindNoCase(session.roles,"global_admin")>
								<cfdump var="#variables.bugzillaResult#">
							</cfif>
							<cfthrow message= "Error creating bug, response did not contain a bugID" >
						<cfelse>
							<cfset variables.bugID = DeserializeJSON(variables.bugzillaResult.fileContent).id>
						</cfif>
					</cfif>
				<cfelse>
					<cfthrow message="Bugzilla integration is not configured. Please contact the system administrator.">
				</cfif>
			<cfcatch>
				<cfset variables.sentok = "false">
				<cfset arrayAppend(variables.submitErrors, "Unable to file the report in the bug tracker: #cfcatch.Message#")>
			</cfcatch>
			</cftry>
			<section class="row">
				<div class="col-12">
					<h1 class="h2">Provide Feedback</h1>
					<cfif variables.sentok EQ "true">
						<div class="alert alert-success" role="status">
							<p class="mb-1">Your report has been submitted.</p>
							<cfif isDefined("session.roles") AND listFindNoCase(session.roles,"coldfusion_user")>
								<p class="mb-1">It has been assigned bug id #encodeForHtml(variables.bugID)#.</p>
							</cfif>
							<p class="mb-0">Thank you for helping to improve this site!</p>
						</div>
					</cfif>
					<cfif arrayLen(variables.submitErrors) GT 0>
						<div class="alert alert-danger" role="alert">
							<ul class="mb-1">
								<cfloop array="#variables.submitErrors#" index="variables.submitError">
									<li>#encodeForHtml(variables.submitError)#</li>
								</cfloop>
							</ul>
							<p class="mb-0">Please contact the <a href="mailto:#encodeForHtml(Application.PageProblemEmail)#">system administrator</a>.</p>
						</div>
					</cfif>
					<p class="mb-4"><a href="/Specimens.cfm">Return to the Specimen Search</a>, or <a href="/info/bugs.cfm">submit another report</a>.</p>
				</div>
			</section>
		</main>
		</cfoutput>
	</cfcase>
</cfswitch>

<cfinclude template="/shared/_footer.cfm">
