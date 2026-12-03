<cfinclude template="../includes/_pickHeader.cfm">
<cfparam name="url.NameFld" default="">
<cfparam name="form.NameFld" default="">
<cfparam name="url.IdFld" default="">
<cfparam name="form.IdFld" default="">
<cfparam name="url.formName" default="">
<cfparam name="form.formName" default="">
<cfparam name="form.action" default="">
<cfparam name="form.collection_name" default="">
<cfset variables.action = "entryPoint">
<cfif form.action EQ "srch">
	<cfset variables.action = "srch">
</cfif>
<!--- the opener's form and fields the pick fills in; only names, as they are written into script --->
<cfset variables.formName = form.formName>
<cfif len(variables.formName) EQ 0><cfset variables.formName = url.formName></cfif>
<cfset variables.NameFld = form.NameFld>
<cfif len(variables.NameFld) EQ 0><cfset variables.NameFld = url.NameFld></cfif>
<cfset variables.IdFld = form.IdFld>
<cfif len(variables.IdFld) EQ 0><cfset variables.IdFld = url.IdFld></cfif>
<cfloop list="formName,NameFld,IdFld" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfinclude template="../includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
</cfloop>
<cfoutput>
	<script>
		/** Fill in the opener's named group fields with the picked named group and close this window.
		 * @param underscoreCollectionId the underscore_collection_id of the picked named group.
		 * @param collectionName the name of the named group to show in the opener.
		 */
		function pickNamedGroup(underscoreCollectionId, collectionName) {
			var form = opener.document.forms['#encodeForJavaScript(variables.formName)#'];
			form.elements['#encodeForJavaScript(variables.NameFld)#'].value = collectionName;
			form.elements['#encodeForJavaScript(variables.IdFld)#'].value = underscoreCollectionId;
			form.elements['#encodeForJavaScript(variables.NameFld)#'].style.background = '##8BFEB9';
			self.close();
		}
	</script>
	<cfif variables.action EQ "entryPoint">
		<form name="searchForNamedCollection" action="findNamedGroup.cfm" method="post">
			<input type="hidden" name="action" value="srch">
			<input type="hidden" name="NameFld" value="#encodeForHtmlAttribute(variables.NameFld)#">
			<input type="hidden" name="IdFld" value="#encodeForHtmlAttribute(variables.IdFld)#">
			<input type="hidden" name="formName" value="#encodeForHtmlAttribute(variables.formName)#">
			<label for="collection_name">Name for the group of cataloged items</label>
			<input type="text" name="collection_name" id="collection_name" >
			<input type="submit"
				value="Search"
				class="lnkBtn"
				onmouseover="this.className='lnkBtn btnhov'"
				onmouseout="this.className='lnkBtn'">
		</form>
	</cfif>
	<cfif variables.action EQ "srch">
		<cfquery name="lookup" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT
				underscore_collection_id,
				collection_name,
				underscore_collection_type
			FROM
				underscore_collection
			WHERE
				upper(collection_name) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(form.collection_name)#%">
			ORDER BY
				collection_name
		</cfquery>
		<cfif lookup.recordcount EQ 0>
			<cfset variables.searchAgain = "findNamedGroup.cfm?formName=#encodeForUrl(variables.formName)#&NameFld=#encodeForUrl(variables.NameFld)#&IdFld=#encodeForUrl(variables.IdFld)#">
			Nothing matched. <a href="#encodeForHtmlAttribute(variables.searchAgain)#">Try again.</a>
		<cfelseif lookup.recordcount EQ 1>
			<script>
				pickNamedGroup('#encodeForJavaScript(lookup.underscore_collection_id)#', '#encodeForJavaScript(lookup.collection_name)#');
			</script>
		<cfelse>
			<table border>
				<tr>
					<td>Named Group</td>
				</tr>
				<cfloop query="lookup">
					<tr>
						<td>
							<a href="##" onClick="pickNamedGroup('#encodeForJavaScript(lookup.underscore_collection_id)#', '#encodeForJavaScript(lookup.collection_name)#'); return false;">#encodeForHtml(lookup.collection_name)#</a>
						</td>
					</tr>
				</cfloop>
			</table>
		</cfif>
	</cfif>
</cfoutput>
<cfinclude template="../includes/_pickFooter.cfm">
