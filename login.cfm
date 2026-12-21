<!--- login.cfm login dialog and account creation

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
<cfset pageTitle = "Login">
<cfset minimal = "true"><!--- load fewer js library files --->
<cfinclude template = "/shared/_header.cfm">
<cfif NOT structKeyExists(variables,"localReturnPath")>
	<cfinclude template="/shared/loginFunctions.cfm">
</cfif>
<!--- counts failed logins, and locks a username or address after repeated failures --->
<cfif NOT structKeyExists(variables,"clientAddress")>
	<cfinclude template="/shared/component/clientAddress.cfc" runOnce="true">
</cfif>
<cfif NOT structKeyExists(variables,"allowAlertMail")>
	<cfinclude template="/shared/component/mailThrottle.cfc" runOnce="true">
</cfif>
<cfif NOT structKeyExists(variables,"loginLockStatus")>
	<cfinclude template="/shared/component/loginThrottle.cfc" runOnce="true">
</cfif>
<!--- account creation asks for the "I'm not a robot" check --->
<cfif NOT structKeyExists(variables,"recaptchaWidget")>
	<cfinclude template="/shared/component/captcha.cfc" runOnce="true">
</cfif>
<!--- The page to return to after logging in: passed by GET to the login form, and posted from the login forms. --->
<cfparam name="url.gotopage" default="">
<cfparam name="form.gotopage" default="">
<!--- action, mode and username arrive in links and redirects (GET) or from the login form (POST) --->
<cfset REQUEST_PARAMETERS = "action,mode,username">
<cfloop list="#REQUEST_PARAMETERS#" index="parameterName">
	<cfparam name="url.#parameterName#" default="">
	<cfparam name="form.#parameterName#" default="">
	<cfset variables[parameterName] = url[parameterName]>
	<cfif len(form[parameterName]) GT 0>
		<cfset variables[parameterName] = form[parameterName]>
	</cfif>
</cfloop>
<!--- set only by the redirects back to this page after a failed login --->
<cfparam name="url.badPW" default="">
<cfparam name="url.err" default="">
<cfset variables.badPW = url.badPW>
<cfset variables.err = url.err>
<cfif isdefined("session.username") and len(#session.username#) gt 0 and variables.action NEQ "signOut">
	<!--- user is logged in already, redirect to user profile page --->
	<cflocation url="/users/UserProfile.cfm" addtoken="false">
</cfif>
<cfif len(variables.action) EQ 0>
	<cfset variables.action="loginForm">
</cfif>
<cfswitch expression="#action#">
	<!------------------------------------------------------------>
	<cfcase value="signOut">
		<cfinclude template="/shared/loginFunctions.cfm" runOnce="true">
		<cfset initSession()>
		<cflocation url="/Specimens.cfm" addtoken="false">
	</cfcase>
	<!------------------------------------------------------------>
	<cfcase value="loginForm">
		<script type="text/javascript" src="/shared/js/login_scripts.js"></script> 
		<script>
			function validateAndRegister() {
				var uname = $("#formUsername").val();
				var pword = $("#formPassword").val();
				if (uname.length == 0 || pword.length == 0) {
					messageDialog("Enter a username and a password in this form to create an account.","Username and password are required.");
				} else if (uname.length > 30) {
					messageDialog("Your username must be at most 30 characters long.","Username not accepted.");
				} else if (!uname.match(/^[A-Za-z][A-Za-z0-9_]*$/) && !uname.match(/^[A-Za-z0-9._+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$/)) {
					messageDialog("Your username must be either your email address, or start with a letter and contain only letters, digits and underscores.","Username not accepted.");
				} else {
					var checkResult = orapwCheck(pword,uname);
					if (checkResult =='Password is acceptable'){
						$("#formAction").val("newUser");
						// the form's own submit, which doesn't run its onsubmit handler again
						$("#loginform")[0].submit();
					} else {
						messageDialog(checkResult,"Password does not meet complexity requirements.");
					}
				}
			}
			/** Open the account creation form, where the "I'm not a robot" check is shown, keeping the
			 * username typed so far and the page to return to.
			 */
			function goToRegister() {
				var target = "/login.cfm?mode=register&username=" + encodeURIComponent($("#formUsername").val());
				var returnTo = $("#loginform input[name='gotopage']").val();
				if (returnTo) {
					target = target + "&gotopage=" + encodeURIComponent(returnTo);
				}
				window.location.href = target;
			}
		</script>
		<cfoutput>
			<!--- a page passed in, or else the MCZbase page that linked here --->
			<cfset variables.gotopage = localReturnPath(url.gotopage)>
			<cfif len(variables.gotopage) EQ 0>
				<cfset variables.gotopage = localReturnPath(cgi.http_referer)>
			</cfif>
			<main class="container py-3" id="content" >
				<section class="row mx-0 my-3">
					<div class="col-12 py-3 border rounded">
						<cfif mode EQ "register"> 
							<cfset headingText = "Create an Account">
						<cfelseif mode EQ "authenticate"> 
							<cfset headingText = "Log In">
						<cfelse>
							<cfset headingText = "Log In">
						</cfif>
						<!--- Accounts are created only from the register form, which carries the "I'm not a robot"
							check; the log in form only signs in. --->
						<cfset formActionValue = "signIn">
						<cfset formSubmitHandler = "">
						<cfif mode EQ "register">
							<cfset formActionValue = "newUser">
							<cfset formSubmitHandler = "validateAndRegister(); return false;">
						</cfif>

						<form name="loginform" id="loginform" method="post" action="/login.cfm" onsubmit="#formSubmitHandler#">
							<input name="action" id="formAction" value="#formActionValue#" type="hidden">
							<input name="gotopage" value="#encodeForHtmlAttribute(variables.gotopage)#" type="hidden">
							<input name="mode" value="#encodeForHtml(mode)#" type="hidden">
							<div class="form-row mx-0">
								<h1 class="h2 px-2">#headingText#</h1>
								<cfif mode EQ "register">
									<p class="px-2">An account lets you download data and customize many features of this database.
										Choose a username and a password that follow the rules below, complete the "I'm not a robot"
										check, and click Create an Account.  Already have an account?
										<a href="/login.cfm?mode=authenticate&gotopage=#encodeForUrl(variables.gotopage)#">Log in</a>.
									</p>
								<cfelse>
									<p class="px-2">Logging in lets you download data and customize many features of this database.
										No account yet? <a href="/login.cfm?mode=register&gotopage=#encodeForUrl(variables.gotopage)#">Create an account</a>.
									</p>
								</cfif>
								<div class="col-12 col-md-6 col-xl-4">
									<label for="formUsername" class="data-entry-label">Username</label>
									<input name="username" class="data-entry-input reqdClr" type="text" tabindex="1" value="#encodeForHtml(username)#" id="formUsername" required>
								</div>
								<div class="col-12 col-md-6 col-xl-4">
									<label for="formPassword" class="data-entry-label">Password</label>
									<input name="password" class="data-entry-input reqdClr" type="password" tabindex="2" value="" id="formPassword" required>
								</div>
								<div class="col-12 col-xl-8">
									<cfif isdefined("url.locked") and url.locked is true>
										<h2 class="data-entry-label sr-only mb-0">Error</h2>
										<div class="data-entry-input bg-danger py-1 text-white mt-3">This account is locked. Please contact an MCZbase administrator.</div>
									<cfelseif isdefined("url.throttled") and url.throttled is true>
										<h2 class="data-entry-label sr-only mb-0">Error</h2>
										<div class="data-entry-input bg-danger py-1 text-white mt-3">Too many failed attempts. Please try again in #loginThrottleSettings().lockMinutes# minutes, or <a class="text-white" href="/users/changePassword.cfm"><u>reset your password</u></a>.</div>
									<cfelseif variables.badPW EQ "true">
										<cfif len(err) is 0>
											<cfset err="Your username or password was not recognized. Please try again.">
										</cfif>
										<h2 class="data-entry-label sr-only mb-0">Error</h2>
										<!--- warning, as the user can try again; the lock messages above are danger --->
										<div class="data-entry-input bg-warning py-1 text-dark mt-3">#encodeForHtml(err)#</div>
										<script>
											$(document).ready(function() { 
												$('##username').css('backgroundColor','red');
												$('##password').val('').css('backgroundColor','red').select().focus();
												$('##formUsername').css('backgroundColor','red');
												$('##formPassword').val('').css('backgroundColor','red').select().focus();
											});
										</script>
									</cfif>
								</div>
							</div>
							<cfif mode EQ "register">
								<div class="form-row mx-0 mt-2">
									<div class="col-12 px-2">
										#recaptchaWidget()#
									</div>
								</div>
							</cfif>
							<div class="form-row mx-0 my-2">
								<cfif mode NEQ "register"> 
									<div class="col-12 col-sm-4 col-md-2 col-xl-1 py-2">
										<input type="submit" class="btn btn-xs btn-primary px-3" value="Sign In" tabindex="3">
									</div>
								</cfif>
			<!---					<cfif mode EQ "">
									<div class="col-1 col-md-1 text-center">
										or
									</div>
								</cfif>--->
								<cfif mode NEQ "authenticate"> 
									<div class="col-12 col-sm-4 col-md-3 py-2">
										<cfif mode EQ "register">
											<input type="button" class="btn btn-xs btn-primary" value="Create an Account" onClick="validateAndRegister();" tabindex="4">
										<cfelse>
											<input type="button" class="btn btn-xs btn-secondary" value="Create an Account" onClick="goToRegister();" tabindex="4">
										</cfif>
									</div>
								</cfif>
							</div>
							<cfif mode EQ "register"> 
								<div class="form-row mx-0 my-2">
									<div class="col-12">
										<h2 class="h3 w-100 px-2">Username and password rules:</h2>
										<ul class="list-style-disc px-5">
											<li class="pb-1">Usernames are your email address, or start with a letter and contain only letters, digits and underscores (at most 30 characters)</li>
											<li class="pb-1">Passwords are eight to thirty characters</li>
											<li class="pb-1">May not contain your username</li>
											<li class="pb-1">Must contain at least:
												<ul class="mt-1 list-style-circle px-5">
													<li class="pb-1">One letter</li>
													<li class="pb-1">One number</li>
													<li class="pb-1">One of !&nbsp;##&nbsp;$&nbsp;%&nbsp;&amp;&nbsp;(&nbsp;)&nbsp;`&nbsp;*&nbsp;+&nbsp;,&nbsp;-&nbsp;/&nbsp;:&nbsp;;&nbsp;&lt;&nbsp;=&nbsp;&gt;&nbsp;?&nbsp;_</li>
												</ul>
											</li>
											<li class="pb-1">May contain letters, digits and punctuation, but not spaces, double quotes or accented characters</li>
										</ul>
									</div>
								</div>
							</cfif>
						</form>
							<div class="form-row mx-0">
								<div class="col-12">
									<p><a href="/users/changePassword.cfm">Lost your password?</a> If your profile has an email address,
									we can email you a link to set a new one.</p>
									<p class="mb-1">You can explore MCZbase using basic options without signing in.</p>
								</div>
							</div>
					</section>
			</main>
		</cfoutput>
	</cfcase>
	<!------------------------------------------------------------>
	<cfcase value="newUser">
		<!--- Usernames and passwords are checked here as well as in the browser, as a user may later be
			given a database account under the same name and password. --->
		<cfinclude template="/shared/component/databaseAccounts.cfc" runOnce="true">
		<cfparam name="form.username" default="">
		<cfparam name="form.password" default="">
		<cfif cgi.request_method NEQ "POST">
			<cflocation url="/login.cfm?mode=register" addtoken="false">
		</cfif>
		<cfif NOT isRecaptchaCorrect("login.cfm")>
			<cfset err = "The ""I'm not a robot"" check was not completed or could not be checked.  Please try again.">
			<cflocation url="/login.cfm?username=#encodeForURL(form.username)#&badPW=true&err=#encodeForURL(err)#&mode=register" addtoken="false">
		</cfif>
		<cfset variables.username = form.username>
		<cfset variables.password = form.password>
		<!--- One message for every username problem, so that registering does not confirm which
			usernames exist. --->
		<cfif len(usernameProblem(variables.username)) GT 0>
			<cfset err = "That username cannot be used.  Choose another: your email address, or a name that starts with a letter and contains only letters, digits and underscores, at most 30 characters.">
		<cfelse>
			<cfset err = "">
		</cfif>
		<cfif len(err) EQ 0>
			<cfset err = passwordRuleProblem(variables.username, variables.password)>
		</cfif>
		<cfif len(err) gt 0>
			<!--- Don't create the new account --->
			<cflocation url="/login.cfm?username=#encodeForURL(variables.username)#&badPW=true&err=#encodeForURL(err)#&mode=register" addtoken="false">
		</cfif>
		<!--- Create the new account --->
		<cfoutput>
			<cftransaction>
				<cftry>
					<cfquery name="nextUserID" datasource="cf_dbuser">
						select max(user_id) + 1 as nextid from cf_users
					</cfquery>
					<cfquery name="newUser" datasource="cf_dbuser">
						INSERT INTO cf_users (
							user_id,
							username,
							password,
							PW_CHANGE_DATE,
							last_login
						) VALUES (
							<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#nextUserID.nextid#">,
							<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.username#">,
							<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#hash(variables.password)#">,
							sysdate,
							sysdate
						)
					</cfquery>
					<cftransaction action="commit">
				<cfcatch>
					<cftransaction action="rollback">
					<cflog file="MCZbase" type="error" text="Creating MCZbase user #variables.username# failed: #cfcatch.message#">
					<cfset err="Your account could not be created.  Please try again, or choose another username.">
					<cflocation url="/login.cfm?username=#encodeForURL(variables.username)#&badPW=true&err=#encodeForURL(err)#&mode=register" addtoken="false">
				</cfcatch>
				</cftry>
				<main class="container py-3" id="content" >
					<section class="row my-3 p-2">
						<div class="col-12 py-2 border rounded rounded">
							<h1 class="h2 w-100">Successfully created user #encodeForHtml(variables.username)#.</h1>
							<div class="mt-2">
								<a href="/login.cfm?username=#encodeForURL(variables.username)#&gotopage=/users/UserProfile.cfm&mode=authenticate" addtoken="false">Login to MCZbase</a>
							</div>
						</div>
					</section>
				</main>
			</cftransaction>
		</cfoutput>
	</cfcase>
	<!------------------------------------------------------------>
	<cfcase value="signIn">
		<cfparam name="form.password" default="">
		<cfset variables.username = form.username>
		<cfset variables.password = form.password>
		<cfoutput>
			<!--- only a page on this site: the posted page, or else the page the login was posted from --->
			<cfset variables.gotopage = localReturnPath(form.gotopage)>
			<cfif len(variables.gotopage) EQ 0>
				<cfset variables.gotopage = localReturnPath(cgi.http_referer)>
			</cfif>
			<!--- while a username or address is locked, the password isn't checked, so guesses learn nothing --->
			<cfif loginLockStatus(username, clientAddress()).locked>
				<cfset u="/login.cfm?throttled=true&username=#encodeForUrl(username)#">
				<cfif len(variables.gotopage) GT 0>
					<cfset u=u & '&gotopage=#encodeForUrl(variables.gotopage)#'>
				</cfif>
				<cflocation url="#u#" addtoken="false">
			</cfif>
			<cfset initSession('#username#','#password#',variables.gotopage)>
			<cfif len(session.username) is 0>
				<cfset u="/login.cfm?badPW=true&username=#encodeForUrl(username)#">
				<cfif len(variables.gotopage) GT 0>
					<cfset u=u & '&gotopage=#encodeForUrl(variables.gotopage)#'>
				</cfif>
				<cflocation url="#u#" addtoken="false">
			</cfif>
			<cfif len(variables.gotopage) EQ 0>
				<cfset variables.gotopage = "/Specimens.cfm">
			</cfif>
			<cfif session.roles contains "coldfusion_user">
				<cfquery name="getUserData" datasource="cf_dbuser">
					SELECT
						cf_users.user_id,
						first_name,
						middle_name,
						last_name,
						affiliation,
						email,
						PW_CHANGE_DATE
					FROM
						cf_user_data,
						cf_users
					WHERE
						cf_users.user_id = cf_user_data.user_id (+) AND
						username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				</cfquery>
				<cfset pwtime = round(now() - getUserData.pw_change_date)>
				<cfset pwage = Application.max_pw_age - pwtime>
				<cfif pwage lte 7>
					<div style="text-align:center;color:red;font-weight:bold;">
						Your password expires in #pwage# days
						<br>You may <a href="/users/changePassword.cfm">change it now</a>
					</div>
					<a href="#encodeForHtmlAttribute(variables.gotopage)#">Continue to #encodeForHtml(variables.gotopage)#</a>
				<cfelse>
					<cflocation url="#variables.gotopage#" addtoken="no">
				</cfif>
				<cfif len(getUserData.email) is 0>
					<cfset session.needEmailAddr=1>
				</cfif>
			<cfelse>
				<cflocation url="#variables.gotopage#" addtoken="no">
			</cfif>
		</cfoutput>
	</cfcase>
</cfswitch>

<cfinclude template = "/shared/_footer.cfm">
