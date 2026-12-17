<!---
shared/component/vocab_control.cfc
Functions for working with code tables and other controlled vocabularies.

Copyright 2020 President and Fellows of Harvard College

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
<cfcomponent>
<!---   
	Function getGuidTypeInfo 
	Obtain metadata about an entry in ctGUID_TYPE, on error return http status 500
	@param guid_type the guid_type to lookup
	@return a json structure containing key value pairs of the metadata describing the guid_type.
--->
<cffunction name="getGuidTypeInfo" access="remote" returntype="any" returnformat="json">
	<cfargument name="guid_type" type="string" required="yes">
	<cfset data = ArrayNew(1)>
	<cftry>
		<cfquery name="qryLoc" datasource="uam_god">
			SELECT
				guid_type, description, applies_to, placeholder, 
				pattern_regex, resolver_regex, resolver_replacement, search_uri 
			FROM 
				ctGuid_Type
			WHERE 
				guid_type = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#guid_type#">
		</cfquery>
		<cfset i = 1>
		<cfloop query="qryLoc">
			<cfset row = StructNew()>
			<cfset row["guid_type"] = "#qryLoc.guid_type#">
			<cfset row["description"] = "#qryLoc.description#">
			<cfset row["applies_to"] = "#qryLoc.applies_to#">
			<cfset row["placeholder"] = "#qryLoc.placeholder#">
			<cfset row["pattern_regex"] = "#qryLoc.pattern_regex#">
			<cfset row["resolver_regex"] = "#qryLoc.resolver_regex#">
			<cfset row["resolver_replacement"] = "#qryLoc.resolver_replacement#">
			<cfset row["search_uri"] = "#qryLoc.search_uri#">
			<cfset data[i]  = row>
			<cfset i = i + 1>
		</cfloop>
	<cfcatch>
		<cfif isDefined("cfcatch.queryError") ><cfset queryError=cfcatch.queryError><cfelse><cfset queryError = ''></cfif>
		<cfset message = trim("Error processing #GetFunctionCalledName()#: " & cfcatch.message & " " & cfcatch.detail & " " & queryError)  >
		<cfheader statusCode="500" statusText="#message#">
		<cfoutput>
			<div class="container">
				<div class="row">
					<div class="alert alert-danger" role="alert">
						<img src="/shared/images/Process-stop.png" alt="[ error ]" style="float:left; width: 50px;margin-right: 1em;">
						<h2>Internal Server Error.</h2>
						<p>#message#</p>
						<p><a href="/info/bugs.cfm">“Feedback/Report Errors”</a></p>
					</div>
				</div>
			</div>
		</cfoutput>
		<cfabort> <!---- ********** ---->
	</cfcatch>
	</cftry>

	<cfreturn #serializeJSON(data)#>
</cffunction>

<!---
	Function getGuidControlHtml render the set of controls for a guid field: a guid type picker, an
	Edit/Find button, the guid input, the guid as a link, and the previous value as a link, grouped
	under one legend.  Element ids are derived from fieldName, as initGuidControl() in
	/shared/js/vocabulary_scripts.js expects: {fieldName}_guid_type, {fieldName}_search, {fieldName},
	{fieldName}_link, {fieldName}_previous and {fieldName}_previous_link.
	@param fieldName the name of the guid field, also the name of the input, e.g. agentguid.
	@param appliesTo the ctguid_type.applies_to value for the field, e.g. agent.agentguid.
	@param legend the text naming the set of controls.
	@param guid the saved guid value, if any.
	@param guidType the saved guid type, if any.
	@param searchName the name to search for on the guid provider.
	@param helpTopic optional wiki page for a help link in the legend.
	@return html for the set of controls.
	@see initGuidControl
--->
<cffunction name="getGuidControlHtml" access="public" returntype="string" output="false">
	<cfargument name="fieldName" type="string" required="yes">
	<cfargument name="appliesTo" type="string" required="yes">
	<cfargument name="legend" type="string" required="yes">
	<cfargument name="guid" type="string" required="no" default="">
	<cfargument name="guidType" type="string" required="no" default="">
	<cfargument name="searchName" type="string" required="no" default="">
	<cfargument name="helpTopic" type="string" required="no" default="">

	<cfset var guidTypes = "">
	<cfset var guidTypeMatched = false>
	<cfset var placeholder = "">
	<cfset var pattern = "">
	<cfset var searchUri = "">
	<cfset var link = arguments.guid>
	<cfset var searchText = "">
	<cfset var searchClass = "btn btn-xs btn-secondary flex-shrink-0">
	<cfset var searchHref = "">
	<cfset var selected = "">
	<cfset var patternAttribute = 'title="Enter a guid"'>
	<cfset var controlHtml = "">
	<cfquery name="guidTypes" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		SELECT guid_type, placeholder, pattern_regex, resolver_regex, resolver_replacement, search_uri
		FROM ctguid_type
		WHERE applies_to LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#arguments.appliesTo#%">
		ORDER BY guid_type
	</cfquery>
	<cfloop query="guidTypes">
		<cfif guidTypes.guid_type EQ arguments.guidType OR guidTypes.recordcount EQ 1>
			<cfset guidTypeMatched = true>
			<cfset placeholder = guidTypes.placeholder>
			<cfset pattern = guidTypes.pattern_regex>
			<cfset searchUri = guidTypes.search_uri>
			<cfif len(guidTypes.resolver_regex) GT 0>
				<cfset link = REReplace(arguments.guid,guidTypes.resolver_regex,guidTypes.resolver_replacement)>
			</cfif>
		</cfif>
	</cfloop>
	<cfif len(searchUri) GT 0>
		<cfset searchHref = searchUri & replace(encodeForURL(REReplace(trim(arguments.searchName),"\s+"," ","all")),"+","%20","all")>
	</cfif>
	<!--- A guid saved without a current type can still be edited, though there is no search for it. --->
	<cfif len(arguments.guid) GT 0>
		<cfset searchText = "Edit">
		<cfset searchClass = "#searchClass# editGuidButton">
	<cfelseif guidTypeMatched>
		<cfset searchText = "Find">
		<cfset searchClass = "#searchClass# findGuidButton external">
	</cfif>
	<cfif len(pattern) GT 0>
		<cfset patternAttribute = 'pattern="#encodeForHtml(pattern)#" title="Enter a guid in the form #encodeForHtml(placeholder)#"'>
	</cfif>
	<cfsavecontent variable="controlHtml">
		<cfoutput>
			<fieldset>
				<legend class="data-entry-label mb-0">
					#encodeForHtml(arguments.legend)#
					<cfif len(arguments.helpTopic) GT 0>
						<i class="fas fas-info fa-info-circle" onclick="getMCZDocs('#encodeForJavaScript(arguments.helpTopic)#')" aria-label="help link"></i>
					</cfif>
				</legend>
				<label for="#arguments.fieldName#_guid_type" class="sr-only">GUID type</label>
				<div class="d-flex align-items-start">
					<select name="#arguments.fieldName#_guid_type" id="#arguments.fieldName#_guid_type" class="data-entry-select w-auto flex-shrink-0">
						<cfif NOT guidTypeMatched>
							<option value=""></option>
						</cfif>
						<cfloop query="guidTypes">
							<cfset selected = "">
							<cfif guidTypes.guid_type EQ arguments.guidType OR guidTypes.recordcount EQ 1>
								<cfset selected = 'selected="selected"'>
							</cfif>
							<option value="#encodeForHtml(guidTypes.guid_type)#" #selected#>#encodeForHtml(guidTypes.guid_type)#</option>
						</cfloop>
					</select>
					<a href="#encodeForHtml(searchHref)#" id="#arguments.fieldName#_search" target="_blank" class="#searchClass#" data-search-uri="#encodeForHtml(searchUri)#">#searchText#</a>
					<!--- The guid shows either as a link or, while being edited, as the input with the previous value beneath it. --->
					<div class="flex-grow-1">
						<input type="text" class="data-entry-input" name="#arguments.fieldName#" id="#arguments.fieldName#" value="#encodeForHtml(arguments.guid)#" placeholder="#encodeForHtml(placeholder)#" #patternAttribute#>
						<a id="#arguments.fieldName#_link" href="#encodeForHtml(link)#" target="_blank" class="px-2 small90 wrapurl">#encodeForHtml(arguments.guid)#</a>
						<div id="#arguments.fieldName#_previous" class="small90">
							Previous: <a id="#arguments.fieldName#_previous_link" href="#encodeForHtml(link)#" target="_blank" class="wrapurl">#encodeForHtml(arguments.guid)#</a>
						</div>
					</div>
				</div>
			</fieldset>
		</cfoutput>
	</cfsavecontent>
	<cfreturn controlHtml>
</cffunction>

</cfcomponent>
