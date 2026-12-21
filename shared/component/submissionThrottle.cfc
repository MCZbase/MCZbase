<!---
shared/component/submissionThrottle.cfc
Limits on how often forms that send email or create records can be submitted.

Copyright 2026 President and Fellows of Harvard College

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
<!--- A CAPTCHA makes each submission cost a solve, but solves can be bought, and signed-in users don't
	get one.  These limits cap how many submissions of each kind are accepted from one client address,
	from one account, and in total, so that a script spread over many addresses still can't flood the
	mailbox, the bug tracker or the database.  Counts are kept in the application scope, in fixed
	windows, and reset on restart.  Callers decide who is exempt (staff, usually) and what to show when
	a submission is refused.  No method is remote.

	Use, in a page or method that handles a submission:

		<cfinclude template="/shared/component/submissionThrottle.cfc" runOnce="true">
		<cfset variables.throttle = allowSubmission("contact", clientAddress(), session.username)>
		<cfif NOT variables.throttle.allowed>
			... show variables.throttle.message, keep the entered values, don't send ...
		</cfif>
--->
<cfcomponent>

<!---
	submissionThrottleSettings the limits for each kind of submission.  Each limit is a number of
	submissions in a window of minutes; a limit of 0 means that key isn't limited.

	@param category the kind of submission.
	@return a structure: perAddress and addressMinutes (one client address), perAccount and
		accountMinutes (one signed-in account, or the username asked about), total and totalMinutes
		(everyone together).
	@throws an error if the category is unknown, so that a typo can't turn a limit off.
--->
<cffunction name="submissionThrottleSettings" access="public" returntype="struct" output="false">
	<cfargument name="category" type="string" required="yes">
	<cfset var settings = {
		contact = { perAddress = 3, addressMinutes = 60, perAccount = 10, accountMinutes = 1440, total = 30, totalMinutes = 60 },
		annotation = { perAddress = 10, addressMinutes = 60, perAccount = 20, accountMinutes = 60, total = 60, totalMinutes = 60 },
		bugReport = { perAddress = 3, addressMinutes = 60, perAccount = 10, accountMinutes = 1440, total = 30, totalMinutes = 60 },
		accountCreation = { perAddress = 3, addressMinutes = 60, perAccount = 0, accountMinutes = 60, total = 20, totalMinutes = 60 },
		passwordReset = { perAddress = 3, addressMinutes = 60, perAccount = 3, accountMinutes = 60, total = 30, totalMinutes = 60 }
	}>
	<cfif NOT structKeyExists(settings, arguments.category)>
		<cfthrow message="submissionThrottle: unknown category #arguments.category#">
	</cfif>
	<cfreturn settings[arguments.category]>
</cffunction>

<!---
	allowSubmission decide whether a submission may go ahead, and count it if so.  The address, the
	account and the total are checked together; a refused submission isn't counted against any of
	them, so a client that keeps trying isn't locked out for longer.

	@param category the kind of submission, as in submissionThrottleSettings.
	@param address the client address, from clientAddress(); empty to leave the address unlimited.
	@param account the signed-in username, or the username a password reset is for; empty to leave it
		unlimited.
	@return a structure: allowed (boolean), limitedBy (address, account, total, or empty when allowed),
		retryMinutes (whole minutes until the limit that refused it resets, 0 when allowed) and
		message (text for the user, empty when allowed).
--->
<cffunction name="allowSubmission" access="public" returntype="struct" output="false">
	<cfargument name="category" type="string" required="yes">
	<cfargument name="address" type="string" required="yes">
	<cfargument name="account" type="string" required="no" default="">
	<cfset var settings = submissionThrottleSettings(arguments.category)>
	<cfset var result = { allowed = true, limitedBy = "", retryMinutes = 0, message = "" }>
	<cfset var checks = []>
	<cfset var check = "">
	<cfset var state = "">
	<cfset var entry = "">
	<cfset var lockSucceeded = false>

	<cfif len(trim(arguments.address)) GT 0 AND settings.perAddress GT 0>
		<cfset arrayAppend(checks, { kind = "address", key = "address:" & trim(arguments.address), limit = settings.perAddress, minutes = settings.addressMinutes })>
	</cfif>
	<cfif len(trim(arguments.account)) GT 0 AND settings.perAccount GT 0>
		<cfset arrayAppend(checks, { kind = "account", key = "account:" & lcase(trim(arguments.account)), limit = settings.perAccount, minutes = settings.accountMinutes })>
	</cfif>
	<cfif settings.total GT 0>
		<cfset arrayAppend(checks, { kind = "total", key = "total", limit = settings.total, minutes = settings.totalMinutes })>
	</cfif>

	<cflock name="submissionThrottle" type="exclusive" timeout="5" throwontimeout="false">
		<cfset lockSucceeded = true>
		<cfif NOT structKeyExists(Application, "submissionThrottle")>
			<cfset Application.submissionThrottle = structNew()>
		</cfif>
		<cfif NOT structKeyExists(Application.submissionThrottle, arguments.category)>
			<cfset Application.submissionThrottle[arguments.category] = { counts = structNew(), refused = 0, loggedUntil = structNew() }>
		</cfif>
		<cfset state = Application.submissionThrottle[arguments.category]>
		<cfset pruneExpired(state.counts)>

		<!--- start a new window for any key whose window has ended --->
		<cfloop array="#checks#" index="check">
			<cfif NOT structKeyExists(state.counts, check.key)
					OR dateDiff("n", state.counts[check.key].windowStart, now()) GE check.minutes>
				<cfset state.counts[check.key] = { windowStart = now(), minutes = check.minutes, count = 0 }>
			</cfif>
		</cfloop>
		<cfloop array="#checks#" index="check">
			<cfset entry = state.counts[check.key]>
			<cfif entry.count GE check.limit>
				<cfset result.allowed = false>
				<cfset result.limitedBy = check.kind>
				<cfset result.retryMinutes = max(1, check.minutes - dateDiff("n", entry.windowStart, now()))>
				<cfbreak>
			</cfif>
		</cfloop>
		<cfif result.allowed>
			<cfloop array="#checks#" index="check">
				<cfset state.counts[check.key].count = state.counts[check.key].count + 1>
			</cfloop>
		<cfelse>
			<cfset state.refused = state.refused + 1>
			<!--- log the first refusal by each kind of limit until that limit resets, not every one, so a
				flood doesn't fill the log --->
			<cfif NOT structKeyExists(state.loggedUntil, result.limitedBy) OR dateCompare(now(), state.loggedUntil[result.limitedBy]) GE 0>
				<cflog file="MCZbase" text="submissionThrottle: #arguments.category# submissions refused, #result.limitedBy# limit reached (address [#arguments.address#], account [#arguments.account#]); further refusals for #result.retryMinutes# minutes are counted, not logged">
				<cfset state.loggedUntil[result.limitedBy] = dateAdd("n", result.retryMinutes, now())>
			</cfif>
		</cfif>
	</cflock>

	<cfif NOT lockSucceeded>
		<!--- refuse rather than let submissions through uncounted when the lock is busy --->
		<cfset result.allowed = false>
		<cfset result.limitedBy = "total">
		<cfset result.retryMinutes = 1>
	</cfif>
	<cfif NOT result.allowed>
		<cfset result.message = "Too many submissions of this form have been made recently. Please try again in #result.retryMinutes# minutes.">
		<cfif result.retryMinutes EQ 1>
			<cfset result.message = "Too many submissions of this form have been made recently. Please try again in a minute.">
		</cfif>
	</cfif>
	<cfreturn result>
</cffunction>

<!---
	pruneExpired remove the counts whose windows have ended, so that the structure only holds keys seen
	recently.  Called with the submissionThrottle lock held.

	@param counts the counts structure of one category, changed in place.
--->
<cffunction name="pruneExpired" access="private" returntype="void" output="false">
	<cfargument name="counts" type="struct" required="yes">
	<cfset var key = "">
	<!--- loop over a copy of the keys, as keys are deleted from the structure --->
	<cfloop array="#structKeyArray(arguments.counts)#" index="key">
		<cfif dateDiff("n", arguments.counts[key].windowStart, now()) GE arguments.counts[key].minutes>
			<cfset structDelete(arguments.counts, key)>
		</cfif>
	</cfloop>
</cffunction>

<!---
	submissionThrottleStatus the current counts, for administrators.

	@return a structure keyed by category: refused (submissions refused since the last restart) and
		keys (how many addresses and accounts are being counted in their current windows).
--->
<cffunction name="submissionThrottleStatus" access="public" returntype="struct" output="false">
	<cfset var status = structNew()>
	<cfset var category = "">
	<cflock name="submissionThrottle" type="readonly" timeout="5" throwontimeout="false">
		<cfif structKeyExists(Application, "submissionThrottle")>
			<cfloop collection="#Application.submissionThrottle#" item="category">
				<cfset status[category] = {
					refused = Application.submissionThrottle[category].refused,
					keys = structCount(Application.submissionThrottle[category].counts)
				}>
			</cfloop>
		</cfif>
	</cflock>
	<cfreturn status>
</cffunction>

</cfcomponent>
