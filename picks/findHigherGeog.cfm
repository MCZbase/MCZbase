<cfinclude template="../includes/_pickHeader.cfm">
<cfset title = "Pick Higher Geog">
<cfparam name="url.geogIdFld" default="">
<cfparam name="url.geogStringFld" default="">
<cfparam name="url.formName" default="">
<cfparam name="url.geogString" default="">
<!--- the opener's form and fields the pick fills in; only names, as they are written into script --->
<cfloop list="formName,geogIdFld,geogStringFld" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", url[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfinclude template="../includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
</cfloop>
<cfif len(url.geogString) EQ 0>
	You must enter search criteria.
	<cfinclude template="../includes/_pickFooter.cfm">
	<cfabort>
</cfif>
<cfquery name="getGeog" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getGeog_result">
	select
		GEOG_AUTH_REC_ID,
		HIGHER_GEOG
	from
		geog_auth_rec
	WHERE
		upper(HIGHER_GEOG) LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(url.geogString)#%">
	ORDER BY HIGHER_GEOG
</cfquery>
<cfoutput>
	<script>
		/** Fill in the opener's higher geography fields and close this window.
		 * @param geogAuthRecId the geog_auth_rec_id of the picked higher geography, or empty to clear the fields.
		 * @param higherGeog the higher geography to show in the opener, or empty to clear the fields.
		 */
		function pickGeog(geogAuthRecId, higherGeog) {
			var form = opener.document.forms['#encodeForJavaScript(url.formName)#'];
			form.elements['#encodeForJavaScript(url.geogIdFld)#'].value = geogAuthRecId;
			form.elements['#encodeForJavaScript(url.geogStringFld)#'].value = higherGeog;
			if (geogAuthRecId == '') {
				form.elements['#encodeForJavaScript(url.geogStringFld)#'].focus();
			} else {
				form.elements['#encodeForJavaScript(url.geogStringFld)#'].style.background = '##8BFEB9';
			}
			self.close();
		}
	</script>
	<cfif getGeog.recordcount EQ 1>
		<script>
			pickGeog('#encodeForJavaScript(getGeog.GEOG_AUTH_REC_ID)#', '#encodeForJavaScript(getGeog.HIGHER_GEOG)#');
		</script>
	<cfelseif getGeog.recordcount EQ 0>
		Nothing matched #encodeForHtml(url.geogString)#. <a href="javascript:void(0);" onClick="pickGeog('', '');">Try again.</a>
	<cfelse>
		<script>
			window.resizeTo(700,400);
		</script>
		<table border>
			<cfloop query="getGeog">
				<tr>
					<td nowrap="nowrap">
						<a href="##" onClick="pickGeog('#encodeForJavaScript(getGeog.GEOG_AUTH_REC_ID)#', '#encodeForJavaScript(getGeog.HIGHER_GEOG)#'); return false;">#encodeForHtml(getGeog.HIGHER_GEOG)#</a>
					</td>
				</tr>
			</cfloop>
		</table>
	</cfif>
</cfoutput>
<cfinclude template="../includes/_pickFooter.cfm">
