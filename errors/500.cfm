<cfif NOT structKeyExists(variables,"HEADER_DELIVERED") AND NOT structKeyExists(variables,"toProperCase")>
	<!---  if includes header has been included, functionLib.cfm will have been invoked and toProperCase will be defined --->
	<!---  if shared header has been included then HEADER_DELIVERED is defined --->
<cfset pageTitle = "500 Error - Internal Server Error">
<cfinclude template="/shared/_header.cfm">
</cfif>
<cfoutput>
	<main class="container" id="content">
		<div class="row">
			<div class="col-8 mx-auto pt-5">
				<cfheader statuscode="500" statustext="Internal Server Error">
				<cfset title="500: Internal Server Error">
				<h1 class="h2 mt-2">500 Internal Server Error. </h1>
				<!--- set by the page that includes this one (errors/missing.cfm) from a caught exception --->
				<cfif structKeyExists(variables,"errorMessage")>
					<h3>#encodeForHtml(variables.errorMessage)#</h3>
				</cfif>
				<cfif structKeyExists(variables,"errorDetail")>
					<p>#encodeForHtml(variables.errorDetail)#</p>
				</cfif>
				<p>
					Please <a href="/info/bugs.cfm">submit a bug report</a> containing any information that might help us resolve this issue.
				</p>
			</div>
		</div>
	</main>
</cfoutput>
<cfif NOT structKeyExists(variables,"HEADER_DELIVERED")>
	<cfinclude template="/includes/_footer.cfm">
<cfelse>
	<cfinclude template="/shared/_footer.cfm">
</cfif>
