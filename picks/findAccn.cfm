<cfinclude template="../includes/_pickHeader.cfm">
<cfparam name="url.AccnNumFld" default="">
<cfparam name="form.AccnNumFld" default="">
<cfparam name="url.AccnIdFld" default="">
<cfparam name="form.AccnIdFld" default="">
<cfparam name="url.formName" default="">
<cfparam name="form.formName" default="">
<cfparam name="form.action" default="">
<cfparam name="form.collection_id" default="">
<cfparam name="form.accn_number" default="">
<cfset variables.action = "entryPoint">
<cfif form.action EQ "srch">
	<cfset variables.action = "srch">
</cfif>
<!--- the opener's form and fields the pick fills in; only names, as they are written into script --->
<cfset variables.formName = form.formName>
<cfif len(variables.formName) EQ 0><cfset variables.formName = url.formName></cfif>
<cfset variables.AccnNumFld = form.AccnNumFld>
<cfif len(variables.AccnNumFld) EQ 0><cfset variables.AccnNumFld = url.AccnNumFld></cfif>
<cfset variables.AccnIdFld = form.AccnIdFld>
<cfif len(variables.AccnIdFld) EQ 0><cfset variables.AccnIdFld = url.AccnIdFld></cfif>
<cfloop list="formName,AccnNumFld,AccnIdFld" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfinclude template="../includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
</cfloop>
<cfoutput>
	<script>
		/** Fill in the opener's accession fields with the picked accession and close this window.
		 * @param transactionId the transaction_id of the picked accession.
		 * @param accnLabel the collection and number to show in the opener.
		 */
		function pickAccn(transactionId, accnLabel) {
			var form = opener.document.forms['#encodeForJavaScript(variables.formName)#'];
			form.elements['#encodeForJavaScript(variables.AccnNumFld)#'].value = accnLabel;
			form.elements['#encodeForJavaScript(variables.AccnIdFld)#'].value = transactionId;
			form.elements['#encodeForJavaScript(variables.AccnNumFld)#'].style.background = '##8BFEB9';
			self.close();
		}
	</script>
	<cfif variables.action EQ "entryPoint">
		<cfquery name="ctcollection" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			select collection_id,collection from collection order by collection
		</cfquery>
		<form name="searchForAccn" action="findAccn.cfm" method="post">
			<input type="hidden" name="action" value="srch">
			<input type="hidden" name="AccnNumFld" value="#encodeForHtmlAttribute(variables.AccnNumFld)#">
			<input type="hidden" name="AccnIdFld" value="#encodeForHtmlAttribute(variables.AccnIdFld)#">
			<input type="hidden" name="formName" value="#encodeForHtmlAttribute(variables.formName)#">
			<label for="collection_id">Collection</label>
			<select name="collection_id" id="collection_id">
				<option value=""></option>
				<cfloop query="ctcollection">
					<option value="#encodeForHtmlAttribute(ctcollection.collection_id)#">#encodeForHtml(ctcollection.collection)#</option>
				</cfloop>
			</select>
			<label for="accn_number">Accn Number</label>
			<input type="text" name="accn_number" id="accn_number">
			<input type="submit"
				value="Search"
				class="lnkBtn"
				onmouseover="this.className='lnkBtn btnhov'"
				onmouseout="this.className='lnkBtn'">
		</form>
	</cfif>
	<cfif variables.action EQ "srch">
		<cfquery name="getAccn" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT
				collection,
				accn_number,
				accn.transaction_id
			FROM
				accn,
				trans,
				collection
			WHERE
				accn.transaction_id=trans.transaction_id and
				trans.collection_id=collection.collection_id and
				<cfif len(form.collection_id) gt 0>
					collection.collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#form.collection_id#"> and
				</cfif>
				upper(accn_number) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(form.accn_number)#%">
			ORDER BY
				collection,
				accn_number
		</cfquery>
		<cfif getAccn.recordcount EQ 0>
			<cfset variables.searchAgain = "findAccn.cfm?formName=#encodeForUrl(variables.formName)#&AccnNumFld=#encodeForUrl(variables.AccnNumFld)#&AccnIdFld=#encodeForUrl(variables.AccnIdFld)#">
			Nothing matched. <a href="#encodeForHtmlAttribute(variables.searchAgain)#">Try again.</a>
		<cfelseif getAccn.recordcount EQ 1>
			<script>
				pickAccn('#encodeForJavaScript(getAccn.transaction_id)#', '#encodeForJavaScript("#getAccn.collection# #getAccn.accn_number#")#');
			</script>
		<cfelse>
			<table border>
				<tr>
					<td>Accn</td>
				</tr>
				<cfloop query="getAccn">
					<cfset variables.accnLabel = "#getAccn.collection# #getAccn.accn_number#">
					<tr>
						<td>
							<a href="##" onClick="pickAccn('#encodeForJavaScript(getAccn.transaction_id)#', '#encodeForJavaScript(variables.accnLabel)#'); return false;">#encodeForHtml(variables.accnLabel)#</a>
						</td>
					</tr>
				</cfloop>
			</table>
		</cfif>
	</cfif>
</cfoutput>
<cfinclude template="../includes/_pickFooter.cfm">
