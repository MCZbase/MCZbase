<cfinclude template="../includes/_pickHeader.cfm">
<cfparam name="url.LoanNumFld" default="">
<cfparam name="form.LoanNumFld" default="">
<cfparam name="url.LoanIdFld" default="">
<cfparam name="form.LoanIdFld" default="">
<cfparam name="url.formName" default="">
<cfparam name="form.formName" default="">
<cfparam name="form.action" default="">
<cfparam name="form.collection_id" default="">
<cfparam name="form.loan_number" default="">
<cfset variables.action = "entryPoint">
<cfif form.action EQ "srch">
	<cfset variables.action = "srch">
</cfif>
<!--- the opener's form and fields the pick fills in; only names, as they are written into script --->
<cfset variables.formName = form.formName>
<cfif len(variables.formName) EQ 0><cfset variables.formName = url.formName></cfif>
<cfset variables.LoanNumFld = form.LoanNumFld>
<cfif len(variables.LoanNumFld) EQ 0><cfset variables.LoanNumFld = url.LoanNumFld></cfif>
<cfset variables.LoanIdFld = form.LoanIdFld>
<cfif len(variables.LoanIdFld) EQ 0><cfset variables.LoanIdFld = url.LoanIdFld></cfif>
<cfloop list="formName,LoanNumFld,LoanIdFld" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfinclude template="../includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
</cfloop>
<cfoutput>
	<script>
		/** Fill in the opener's loan fields with the picked loan and close this window.
		 * @param transactionId the transaction_id of the picked loan.
		 * @param loanLabel the collection and number to show in the opener.
		 */
		function pickLoan(transactionId, loanLabel) {
			var form = opener.document.forms['#encodeForJavaScript(variables.formName)#'];
			form.elements['#encodeForJavaScript(variables.LoanNumFld)#'].value = loanLabel;
			form.elements['#encodeForJavaScript(variables.LoanIdFld)#'].value = transactionId;
			form.elements['#encodeForJavaScript(variables.LoanNumFld)#'].style.background = '##8BFEB9';
			self.close();
		}
	</script>
	<cfif variables.action EQ "entryPoint">
		<cfquery name="ctcollection" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			select collection_id,collection from collection order by collection
		</cfquery>
		<form name="searchForLoan" action="findLoan.cfm" method="post">
			<input type="hidden" name="action" value="srch">
			<input type="hidden" name="LoanNumFld" value="#encodeForHtmlAttribute(variables.LoanNumFld)#">
			<input type="hidden" name="LoanIdFld" value="#encodeForHtmlAttribute(variables.LoanIdFld)#">
			<input type="hidden" name="formName" value="#encodeForHtmlAttribute(variables.formName)#">
			<label for="collection_id">Collection</label>
			<select name="collection_id" id="collection_id">
				<option value=""></option>
				<cfloop query="ctcollection">
					<option value="#encodeForHtmlAttribute(ctcollection.collection_id)#">#encodeForHtml(ctcollection.collection)#</option>
				</cfloop>
			</select>
			<label for="loan_number">Loan Number</label>
			<input type="text" name="loan_number" id="loan_number">
			<input type="submit"
				value="Search"
				class="lnkBtn"
				onmouseover="this.className='lnkBtn btnhov'"
				onmouseout="this.className='lnkBtn'">
		</form>
	</cfif>
	<cfif variables.action EQ "srch">
		<cfquery name="getLoan" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT
				collection,
				loan_number,
				loan.transaction_id
			FROM
				loan,
				trans,
				collection
			WHERE
				loan.transaction_id=trans.transaction_id and
				trans.collection_id=collection.collection_id and
				<cfif len(form.collection_id) gt 0>
					collection.collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#form.collection_id#"> and
				</cfif>
				upper(loan_number) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(form.loan_number)#%">
			ORDER BY
				collection,
				loan_number
		</cfquery>
		<cfif getLoan.recordcount EQ 0>
			<cfset variables.searchAgain = "findLoan.cfm?formName=#encodeForUrl(variables.formName)#&LoanNumFld=#encodeForUrl(variables.LoanNumFld)#&LoanIdFld=#encodeForUrl(variables.LoanIdFld)#">
			Nothing matched. <a href="#encodeForHtmlAttribute(variables.searchAgain)#">Try again.</a>
		<cfelseif getLoan.recordcount EQ 1>
			<script>
				pickLoan('#encodeForJavaScript(getLoan.transaction_id)#', '#encodeForJavaScript("#getLoan.collection# #getLoan.loan_number#")#');
			</script>
		<cfelse>
			<table border>
				<tr>
					<td>Loan</td>
				</tr>
				<cfloop query="getLoan">
					<cfset variables.loanLabel = "#getLoan.collection# #getLoan.loan_number#">
					<tr>
						<td>
							<a href="##" onClick="pickLoan('#encodeForJavaScript(getLoan.transaction_id)#', '#encodeForJavaScript(variables.loanLabel)#'); return false;">#encodeForHtml(variables.loanLabel)#</a>
						</td>
					</tr>
				</cfloop>
			</table>
		</cfif>
	</cfif>
</cfoutput>
<cfinclude template="../includes/_pickFooter.cfm">
