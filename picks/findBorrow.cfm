<cfinclude template="../includes/_pickHeader.cfm">
<cfparam name="url.BorrowNumFld" default="">
<cfparam name="form.BorrowNumFld" default="">
<cfparam name="url.BorrowIdFld" default="">
<cfparam name="form.BorrowIdFld" default="">
<cfparam name="url.formName" default="">
<cfparam name="form.formName" default="">
<cfparam name="form.action" default="">
<cfparam name="form.collection_id" default="">
<cfparam name="form.borrow_number" default="">
<cfset variables.action = "entryPoint">
<cfif form.action EQ "srch">
	<cfset variables.action = "srch">
</cfif>
<!--- the opener's form and fields the pick fills in; only names, as they are written into script --->
<cfset variables.formName = form.formName>
<cfif len(variables.formName) EQ 0><cfset variables.formName = url.formName></cfif>
<cfset variables.BorrowNumFld = form.BorrowNumFld>
<cfif len(variables.BorrowNumFld) EQ 0><cfset variables.BorrowNumFld = url.BorrowNumFld></cfif>
<cfset variables.BorrowIdFld = form.BorrowIdFld>
<cfif len(variables.BorrowIdFld) EQ 0><cfset variables.BorrowIdFld = url.BorrowIdFld></cfif>
<cfloop list="formName,BorrowNumFld,BorrowIdFld" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfinclude template="../includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
</cfloop>
<cfoutput>
	<script>
		/** Fill in the opener's borrow fields with the picked borrow and close this window.
		 * @param transactionId the transaction_id of the picked borrow.
		 * @param borrowLabel the collection and number to show in the opener.
		 */
		function pickBorrow(transactionId, borrowLabel) {
			var form = opener.document.forms['#encodeForJavaScript(variables.formName)#'];
			form.elements['#encodeForJavaScript(variables.BorrowNumFld)#'].value = borrowLabel;
			form.elements['#encodeForJavaScript(variables.BorrowIdFld)#'].value = transactionId;
			form.elements['#encodeForJavaScript(variables.BorrowNumFld)#'].style.background = '##8BFEB9';
			self.close();
		}
	</script>
	<cfif variables.action EQ "entryPoint">
		<cfquery name="ctcollection" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			select collection_id,collection from collection order by collection
		</cfquery>
		<form name="searchForBorrow" action="findBorrow.cfm" method="post">
			<input type="hidden" name="action" value="srch">
			<input type="hidden" name="BorrowNumFld" value="#encodeForHtmlAttribute(variables.BorrowNumFld)#">
			<input type="hidden" name="BorrowIdFld" value="#encodeForHtmlAttribute(variables.BorrowIdFld)#">
			<input type="hidden" name="formName" value="#encodeForHtmlAttribute(variables.formName)#">
			<label for="collection_id">Collection</label>
			<select name="collection_id" id="collection_id">
				<option value=""></option>
				<cfloop query="ctcollection">
					<option value="#encodeForHtmlAttribute(ctcollection.collection_id)#">#encodeForHtml(ctcollection.collection)#</option>
				</cfloop>
			</select>
			<label for="borrow_number">Borrow Number</label>
			<input type="text" name="borrow_number" id="borrow_number" placeholder="Byyyy-n-Col">
			<input type="submit"
				value="Search"
				class="lnkBtn"
				onmouseover="this.className='lnkBtn btnhov'"
				onmouseout="this.className='lnkBtn'">
		</form>
	</cfif>
	<cfif variables.action EQ "srch">
		<cfquery name="getBorrow" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT
				collection,
				borrow_number,
				borrow.transaction_id
			FROM
				borrow,
				trans,
				collection
			WHERE
				borrow.transaction_id=trans.transaction_id and
				trans.collection_id=collection.collection_id and
				<cfif len(form.collection_id) gt 0>
					collection.collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#form.collection_id#"> and
				</cfif>
				upper(borrow_number) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(form.borrow_number)#%">
			ORDER BY
				collection,
				borrow_number
		</cfquery>
		<cfif getBorrow.recordcount EQ 0>
			<cfset variables.searchAgain = "findBorrow.cfm?formName=#encodeForUrl(variables.formName)#&BorrowNumFld=#encodeForUrl(variables.BorrowNumFld)#&BorrowIdFld=#encodeForUrl(variables.BorrowIdFld)#">
			Nothing matched. <a href="#encodeForHtmlAttribute(variables.searchAgain)#">Try again.</a>
		<cfelseif getBorrow.recordcount EQ 1>
			<script>
				pickBorrow('#encodeForJavaScript(getBorrow.transaction_id)#', '#encodeForJavaScript("#getBorrow.collection# #getBorrow.borrow_number#")#');
			</script>
		<cfelse>
			<table border>
				<tr>
					<td>Borrow</td>
				</tr>
				<cfloop query="getBorrow">
					<cfset variables.borrowLabel = "#getBorrow.collection# #getBorrow.borrow_number#">
					<tr>
						<td>
							<a href="##" onClick="pickBorrow('#encodeForJavaScript(getBorrow.transaction_id)#', '#encodeForJavaScript(variables.borrowLabel)#'); return false;">#encodeForHtml(variables.borrowLabel)#</a>
						</td>
					</tr>
				</cfloop>
			</table>
		</cfif>
	</cfif>
</cfoutput>
<cfinclude template="../includes/_pickFooter.cfm">
