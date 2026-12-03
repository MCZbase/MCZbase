<cfinclude template="../includes/_pickHeader.cfm">
<cfparam name="url.DeaccNumFld" default="">
<cfparam name="form.DeaccNumFld" default="">
<cfparam name="url.DeaccIdFld" default="">
<cfparam name="form.DeaccIdFld" default="">
<cfparam name="url.formName" default="">
<cfparam name="form.formName" default="">
<cfparam name="form.action" default="">
<cfparam name="form.collection_id" default="">
<cfparam name="form.deacc_number" default="">
<cfset variables.action = "entryPoint">
<cfif form.action EQ "srch">
	<cfset variables.action = "srch">
</cfif>
<!--- the opener's form and fields the pick fills in; only names, as they are written into script --->
<cfset variables.formName = form.formName>
<cfif len(variables.formName) EQ 0><cfset variables.formName = url.formName></cfif>
<cfset variables.DeaccNumFld = form.DeaccNumFld>
<cfif len(variables.DeaccNumFld) EQ 0><cfset variables.DeaccNumFld = url.DeaccNumFld></cfif>
<cfset variables.DeaccIdFld = form.DeaccIdFld>
<cfif len(variables.DeaccIdFld) EQ 0><cfset variables.DeaccIdFld = url.DeaccIdFld></cfif>
<cfloop list="formName,DeaccNumFld,DeaccIdFld" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfinclude template="../includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
</cfloop>
<cfoutput>
	<script>
		/** Fill in the opener's deaccession fields with the picked deaccession and close this window.
		 * @param transactionId the transaction_id of the picked deaccession.
		 * @param deaccessionLabel the collection and number to show in the opener.
		 */
		function pickDeaccession(transactionId, deaccessionLabel) {
			var form = opener.document.forms['#encodeForJavaScript(variables.formName)#'];
			form.elements['#encodeForJavaScript(variables.DeaccNumFld)#'].value = deaccessionLabel;
			form.elements['#encodeForJavaScript(variables.DeaccIdFld)#'].value = transactionId;
			form.elements['#encodeForJavaScript(variables.DeaccNumFld)#'].style.background = '##8BFEB9';
			self.close();
		}
	</script>
	<cfif variables.action EQ "entryPoint">
		<cfquery name="ctcollection" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			select collection_id,collection from collection order by collection
		</cfquery>
		<form name="searchForAccn" action="findDeaccession.cfm" method="post">
			<input type="hidden" name="action" value="srch">
			<input type="hidden" name="DeaccNumFld" value="#encodeForHtmlAttribute(variables.DeaccNumFld)#">
			<input type="hidden" name="DeaccIdFld" value="#encodeForHtmlAttribute(variables.DeaccIdFld)#">
			<input type="hidden" name="formName" value="#encodeForHtmlAttribute(variables.formName)#">
			<label for="collection_id">Collection</label>
			<select name="collection_id" id="collection_id">
				<option value=""></option>
				<cfloop query="ctcollection">
					<option value="#encodeForHtmlAttribute(ctcollection.collection_id)#">#encodeForHtml(ctcollection.collection)#</option>
				</cfloop>
			</select>
			<label for="deacc_number">Deaccession Number</label>
			<input type="text" name="deacc_number" id="deacc_number">
			<input type="submit"
				value="Search"
				class="lnkBtn"
				onmouseover="this.className='lnkBtn btnhov'"
				onmouseout="this.className='lnkBtn'">
		</form>
	</cfif>
	<cfif variables.action EQ "srch">
		<cfquery name="getDeacc" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT
				collection,
				deacc_number,
				deaccession.transaction_id
			FROM
				deaccession,
				trans,
				collection
			WHERE
				deaccession.transaction_id=trans.transaction_id and
				trans.collection_id=collection.collection_id and
				<cfif len(form.collection_id) gt 0>
					collection.collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#form.collection_id#"> and
				</cfif>
				upper(deacc_number) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(form.deacc_number)#%">
			ORDER BY
				collection,
				deacc_number
		</cfquery>
		<cfif getDeacc.recordcount EQ 0>
			<cfset variables.searchAgain = "findDeaccession.cfm?formName=#encodeForUrl(variables.formName)#&DeaccNumFld=#encodeForUrl(variables.DeaccNumFld)#&DeaccIdFld=#encodeForUrl(variables.DeaccIdFld)#">
			Nothing matched. <a href="#encodeForHtmlAttribute(variables.searchAgain)#">Try again.</a>
		<cfelseif getDeacc.recordcount EQ 1>
			<script>
				pickDeaccession('#encodeForJavaScript(getDeacc.transaction_id)#', '#encodeForJavaScript("#getDeacc.collection# #getDeacc.deacc_number#")#');
			</script>
		<cfelse>
			<table border>
				<tr>
					<td>Deaccession</td>
				</tr>
				<cfloop query="getDeacc">
					<cfset variables.deaccessionLabel = "#getDeacc.collection# #getDeacc.deacc_number#">
					<tr>
						<td>
							<a href="##" onClick="pickDeaccession('#encodeForJavaScript(getDeacc.transaction_id)#', '#encodeForJavaScript(variables.deaccessionLabel)#'); return false;">#encodeForHtml(variables.deaccessionLabel)#</a>
						</td>
					</tr>
				</cfloop>
			</table>
		</cfif>
	</cfif>
</cfoutput>
<cfinclude template="../includes/_pickFooter.cfm">
