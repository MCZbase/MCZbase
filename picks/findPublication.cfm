<cfinclude template="../includes/_pickHeader.cfm">
<cfparam name="url.pubIdFld" default="">
<cfparam name="form.pubIdFld" default="">
<cfparam name="url.pubStringFld" default="">
<cfparam name="form.pubStringFld" default="">
<cfparam name="url.formName" default="">
<cfparam name="form.formName" default="">
<cfparam name="url.publication_title" default="">
<cfparam name="form.publication_title" default="">
<!--- the opener's form and fields the pick fills in; only names, as they are written into script --->
<cfset variables.formName = form.formName>
<cfif len(variables.formName) EQ 0><cfset variables.formName = url.formName></cfif>
<cfset variables.pubIdFld = form.pubIdFld>
<cfif len(variables.pubIdFld) EQ 0><cfset variables.pubIdFld = url.pubIdFld></cfif>
<cfset variables.pubStringFld = form.pubStringFld>
<cfif len(variables.pubStringFld) EQ 0><cfset variables.pubStringFld = url.pubStringFld></cfif>
<cfloop list="formName,pubIdFld,pubStringFld" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfinclude template="../includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
</cfloop>
<cfset variables.publication_title = form.publication_title>
<cfif len(variables.publication_title) EQ 0><cfset variables.publication_title = url.publication_title></cfif>
<cfoutput>
	<script>
		/** Fill in the opener's publication fields with the picked publication and close this window.
		 * @param publicationId the publication_id of the picked publication.
		 * @param publicationText the publication to show in the opener.
		 */
		function pickPublication(publicationId, publicationText) {
			var form = opener.document.forms['#encodeForJavaScript(variables.formName)#'];
			form.elements['#encodeForJavaScript(variables.pubIdFld)#'].value = publicationId;
			form.elements['#encodeForJavaScript(variables.pubStringFld)#'].value = publicationText;
			form.elements['#encodeForJavaScript(variables.pubStringFld)#'].style.background = '##8BFEB9';
			self.close();
		}
	</script>
	<cfif len(variables.publication_title) EQ 0>
		<form name="searchForPub" action="findPublication.cfm" method="post">
			<label for="publication_title">Publication Title</label>
			<input type="text" name="publication_title" id="publication_title">
			<input type="submit"
				value="Search"
				class="lnkBtn"
				onmouseover="this.className='lnkBtn btnhov'"
				onmouseout="this.className='lnkBtn'">
			<input type="hidden" name="pubIdFld" value="#encodeForHtmlAttribute(variables.pubIdFld)#">
			<input type="hidden" name="pubStringFld" value="#encodeForHtmlAttribute(variables.pubStringFld)#">
			<input type="hidden" name="formName" value="#encodeForHtmlAttribute(variables.formName)#">
		</form>
	<cfelse>
		<cfquery name="getPub" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT
				publication_id,
				formatted_publication
			FROM
				formatted_publication
			WHERE
				UPPER(regexp_replace(formatted_publication,'<[^>]*>')) LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(variables.publication_title)#%"> and
				format_style='long'
			ORDER BY
				formatted_publication
		</cfquery>
		<cfif getPub.recordcount EQ 0>
			<cfset variables.searchAgain = "findPublication.cfm?formName=#encodeForUrl(variables.formName)#&pubIdFld=#encodeForUrl(variables.pubIdFld)#&pubStringFld=#encodeForUrl(variables.pubStringFld)#">
			Nothing matched #encodeForHtml(variables.publication_title)#. <a href="#encodeForHtmlAttribute(variables.searchAgain)#">Try again.</a>
		<cfelseif getPub.recordcount EQ 1>
			<!--- formatted_publication carries markup (italics), which is left out of the text field --->
			<script>
				pickPublication('#encodeForJavaScript(getPub.publication_id)#', '#encodeForJavaScript(REReplace(getPub.formatted_publication, "<[^>]*>", "", "all"))#');
			</script>
		<cfelse>
			<table border>
				<tr>
					<td>Title</td>
				</tr>
				<cfloop query="getPub">
					<cfset variables.publicationText = REReplace(getPub.formatted_publication, "<[^>]*>", "", "all")>
					<tr>
						<td>
							<a href="##" onClick="pickPublication('#encodeForJavaScript(getPub.publication_id)#', '#encodeForJavaScript(variables.publicationText)#'); return false;">#encodeForHtml(variables.publicationText)#</a>
						</td>
					</tr>
				</cfloop>
			</table>
		</cfif>
	</cfif>
</cfoutput>
<cfinclude template="../includes/_pickFooter.cfm">
