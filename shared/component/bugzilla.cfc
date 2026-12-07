<!---
shared/component/bugzilla.cfc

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
<!--- Calls to the MCZbase Bugzilla, for components that include this file. --->
<cfcomponent>
<!--- Bugzilla product that info/bugs.cfm files bug reports under, and the path of Bugzilla on its server. --->
<cfset variables.BUGZILLA_PRODUCT = "MCZbase">
<cfset variables.BUGZILLA_PATH = "/bugzilla">

<!---
	bugzillaCall call a method of the Bugzilla JSON-RPC API as the MCZbase bug reporting account,
	posting the api key in the JSON body, as info/bugs.cfm does when filing bugs, to keep it out of urls.

	@param method the Bugzilla API method, e.g. Bug.search.
	@param params a structure of the method's parameters.
	@return a structure with ok (boolean), data (the method's result when ok) and message (when not ok).
--->
<cffunction name="bugzillaCall" access="private" returntype="struct" output="false">
	<cfargument name="method" type="string" required="yes">
	<cfargument name="params" type="struct" required="yes">
	<cfset var response = {ok = false, data = "", message = ""}>
	<cfset var callParams = duplicate(arguments.params)>
	<cfset var jsonPayload = "">
	<cfset var bugzillaResult = "">
	<cfset var parsed = "">
	<cfset callParams["api_key"] = Application.bugzilla_api_key>
	<cfset jsonPayload = serializeJSON({
		"method": arguments.method,
		"params": [ callParams ],
		"id": 1
	})>
	<cfhttp method="POST" url="https://#Application.bugzilla_api_url##variables.BUGZILLA_PATH#/jsonrpc.cgi" result="bugzillaResult" timeout="10" throwOnError="no">
		<cfhttpparam type="header" name="Content-Type" value="application/json">
		<cfhttpparam type="header" name="Accept" value="application/json">
		<cfhttpparam type="body" value="#jsonPayload#">
	</cfhttp>
	<cfif isJSON(bugzillaResult.fileContent)>
		<cfset parsed = deserializeJSON(bugzillaResult.fileContent)>
	</cfif>
	<!--- JSON-RPC reports a failed call in the error member, often with an HTTP 200 --->
	<cfif isStruct(parsed) AND structKeyExists(parsed, "error") AND isStruct(parsed.error)>
		<cfif structKeyExists(parsed.error, "message")>
			<cfset response.message = parsed.error.message>
		<cfelse>
			<cfset response.message = "error from bug tracker">
		</cfif>
	<cfelseif left(bugzillaResult.statusCode, 3) EQ "200" AND isStruct(parsed) AND structKeyExists(parsed, "result") AND isStruct(parsed.result)>
		<cfset response.ok = true>
		<cfset response.data = parsed.result>
	<cfelse>
		<cfset response.message = bugzillaResult.statusCode>
	</cfif>
	<cfreturn response>
</cffunction>

</cfcomponent>
