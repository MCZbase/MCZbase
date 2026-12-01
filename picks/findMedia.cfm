<cfinclude template="../includes/_pickHeader.cfm">
<cfparam name="url.mediaIdFld" default="">
<cfparam name="form.mediaIdFld" default="">
<cfparam name="url.mediaStringFld" default="">
<cfparam name="form.mediaStringFld" default="">
<cfparam name="url.media_uri" default="">
<cfparam name="form.media_uri" default="">
<!--- the ids of the opener's fields the pick fills in; only names, as they are written into script --->
<cfset variables.mediaIdFld = form.mediaIdFld>
<cfif len(variables.mediaIdFld) EQ 0><cfset variables.mediaIdFld = url.mediaIdFld></cfif>
<cfset variables.mediaStringFld = form.mediaStringFld>
<cfif len(variables.mediaStringFld) EQ 0><cfset variables.mediaStringFld = url.mediaStringFld></cfif>
<cfloop list="mediaIdFld,mediaStringFld" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfinclude template="../includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
</cfloop>
<!--- findMedia() in includes/ajax.js sends "undefined" when its caller gives no media_uri --->
<cfset variables.media_uri = form.media_uri>
<cfif len(variables.media_uri) EQ 0><cfset variables.media_uri = url.media_uri></cfif>
<cfif variables.media_uri EQ "undefined"><cfset variables.media_uri = ""></cfif>
<cfoutput>
	<script>
		/** Fill in the opener's media fields with the picked media and close this window.
		 * @param mediaId the media_id of the picked media.
		 * @param mediaUri the media_uri to show in the opener.
		 */
		function pickMedia(mediaId, mediaUri) {
			opener.document.getElementById('#encodeForJavaScript(variables.mediaIdFld)#').value = mediaId;
			opener.document.getElementById('#encodeForJavaScript(variables.mediaStringFld)#').value = mediaUri;
			opener.document.getElementById('#encodeForJavaScript(variables.mediaStringFld)#').style.background = '##8BFEB9';
			self.close();
		}
	</script>
	<cfif len(variables.media_uri) EQ 0>
		<form name="searchForMedia" action="findMedia.cfm" method="post">
			<label for="media_uri">Media URI</label>
			<input type="text" name="media_uri" id="media_uri">
			<input type="submit"
				value="Search"
				class="lnkBtn">
			<input type="hidden" name="mediaIdFld" value="#encodeForHtmlAttribute(variables.mediaIdFld)#">
			<input type="hidden" name="mediaStringFld" value="#encodeForHtmlAttribute(variables.mediaStringFld)#">
		</form>
	<cfelse>
		<cfquery name="d" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT
				media_id,
				media_uri
			FROM
				media
			WHERE
				UPPER(media_uri) LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(variables.media_uri)#%"> and
				MCZBASE.is_media_encumbered(media.media_id) < 1
			ORDER BY
				media_uri
		</cfquery>
		<cfif d.recordcount EQ 0>
			<cfset variables.searchAgain = "findMedia.cfm?mediaIdFld=#encodeForUrl(variables.mediaIdFld)#&mediaStringFld=#encodeForUrl(variables.mediaStringFld)#">
			Nothing matched #encodeForHtml(variables.media_uri)#. <a href="#encodeForHtmlAttribute(variables.searchAgain)#">Try again.</a>
		<cfelseif d.recordcount EQ 1>
			<script>
				pickMedia('#encodeForJavaScript(d.media_id)#', '#encodeForJavaScript(d.media_uri)#');
			</script>
		<cfelse>
			<table border>
				<tr>
					<td>URI</td>
				</tr>
				<cfloop query="d">
					<tr>
						<td>
							<a href="##" onClick="pickMedia('#encodeForJavaScript(d.media_id)#', '#encodeForJavaScript(d.media_uri)#'); return false;">#encodeForHtml(d.media_uri)#</a>
						</td>
					</tr>
				</cfloop>
			</table>
		</cfif>
	</cfif>
</cfoutput>
<cfinclude template="../includes/_pickFooter.cfm">
