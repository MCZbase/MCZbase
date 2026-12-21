<!---
contact.cfm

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
<!--- Contact form: emails a message to the technical contact.  Reached by GET from the "contact us"
	links; posts to itself with action=sendMail. --->
<cfset variables.pageTitle = "Contact Us">
<cfinclude template="/shared/_header.cfm">
<cfif NOT structKeyExists(variables, "recaptchaWidget")>
	<cfinclude template="/shared/component/captcha.cfc" runOnce="true">
</cfif>
<cfif NOT structKeyExists(variables, "clientAddress")>
	<cfinclude template="/shared/component/clientAddress.cfc" runOnce="true">
</cfif>

<cfparam name="form.action" default="">
<cfparam name="form.name" default="">
<cfparam name="form.email" default="">
<cfparam name="form.msg" default="">
<cfset variables.MINIMUM_MESSAGE_LENGTH = 20>

<!--- Signed-in users aren't asked for the CAPTCHA. --->
<cfset variables.needsCaptcha = true>
<cfif isDefined("session.username") AND len(session.username) GT 0>
	<cfset variables.needsCaptcha = false>
</cfif>

<cfset variables.contactName = form.name>
<cfset variables.contactEmail = form.email>
<cfset variables.contactMessage = form.msg>
<cfset variables.problems = []>
<cfset variables.sent = false>

<cfif form.action EQ "sendMail">
	<cfif variables.needsCaptcha AND NOT isRecaptchaCorrect("contact.cfm")>
		<cfset arrayAppend(variables.problems, "The ""I'm not a robot"" check was not completed or could not be checked.")>
	</cfif>
	<cfif len(trim(variables.contactName)) EQ 0>
		<cfset arrayAppend(variables.problems, "A name is required.")>
	</cfif>
	<cfif NOT isValid("email", variables.contactEmail)>
		<cfset arrayAppend(variables.problems, "A valid email address is required.")>
	</cfif>
	<cfif len(trim(variables.contactMessage)) LT variables.MINIMUM_MESSAGE_LENGTH>
		<cfset arrayAppend(variables.problems, "A message of at least #variables.MINIMUM_MESSAGE_LENGTH# characters is required.")>
	</cfif>
	<cfif arrayLen(variables.problems) EQ 0>
		<cfmail subject="MCZbase Contact"
			replyto="#variables.contactEmail#"
			to="#Application.technicalEmail#"
			from="contact@#application.fromEmail#" type="html">
			Name: #encodeForHtml(variables.contactName)#
			<br>Email: #encodeForHtml(variables.contactEmail)#
			<br>Message: #encodeForHtml(variables.contactMessage)#
		</cfmail>
		<cfset variables.sent = true>
	</cfif>
<cfelseif NOT variables.needsCaptcha>
	<!--- first visit by a signed-in user: fill in their username and stored email address --->
	<cfset variables.contactName = session.username>
	<cfquery name="getUserEmail" result="getUserEmail_result" datasource="cf_dbuser">
		SELECT email
		FROM cf_users
			JOIN cf_user_data ON cf_users.user_id = cf_user_data.user_id
		WHERE
			username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>
	<cfif getUserEmail.recordcount GT 0>
		<cfset variables.contactEmail = getUserEmail.email>
	</cfif>
</cfif>

<cfoutput>
	<main class="container py-3" id="content">
		<section class="row">
			<div class="col-12">
				<h1 class="h2">Contact a system administrator</h1>
				<cfif variables.sent>
					<p>Thanks for contacting us. Your message has been delivered.</p>
					<p><a href="/">Return to the MCZbase home page</a>.</p>
				<cfelse>
					<p>
						Data problems? Use a "Report Bad Data" link if there's one on the page.
						To report a bug or ask for a change to MCZbase, use the <a href="/info/bugs.cfm">feedback form</a>.
					</p>
					<cfif arrayLen(variables.problems) GT 0>
						<div class="alert alert-danger" role="alert">
							<p class="mb-1">Your message was not sent:</p>
							<ul class="mb-0">
								<cfloop array="#variables.problems#" index="variables.problem">
									<li>#encodeForHtml(variables.problem)#</li>
								</cfloop>
							</ul>
						</div>
					</cfif>
					<form name="contact" id="contactForm" method="post" action="/contact.cfm">
						<input type="hidden" name="action" value="sendMail">
						<div class="form-row mb-2">
							<div class="col-12 col-md-6">
								<label for="contactName" class="data-entry-label">Your name or MCZbase username (required)</label>
								<input type="text" id="contactName" name="name" class="data-entry-input reqdClr" value="#encodeForHtml(variables.contactName)#" required>
							</div>
							<div class="col-12 col-md-6">
								<label for="contactEmail" class="data-entry-label">Your email address (required; we'll never share it)</label>
								<input type="email" id="contactEmail" name="email" class="data-entry-input reqdClr" value="#encodeForHtml(variables.contactEmail)#" required>
							</div>
							<div class="col-12 mt-2">
								<label for="contactMessage" class="data-entry-label">Your message (#variables.MINIMUM_MESSAGE_LENGTH# characters minimum)</label>
								<textarea id="contactMessage" name="msg" rows="10" class="data-entry-textarea reqdClr" minlength="#variables.MINIMUM_MESSAGE_LENGTH#" required>#encodeForHtml(variables.contactMessage)#</textarea>
							</div>
							<cfif variables.needsCaptcha>
								<div class="col-12 mt-2">
									#recaptchaWidget()#
								</div>
							</cfif>
							<div class="col-12 mt-2 mb-4">
								<input type="submit" value="Send Message" class="btn btn-xs btn-primary">
							</div>
						</div>
					</form>
				</cfif>
			</div>
		</section>
	</main>
</cfoutput>
<cfinclude template="/shared/_footer.cfm">
