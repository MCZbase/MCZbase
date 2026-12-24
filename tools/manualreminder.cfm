<!---
tools/manualreminder.cfm

Copyright 2008-2017 Contributors to Arctos
Copyright 2008-2026 President and Fellows of Harvard College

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
<!--- Send loan reminder notices on demand for a list of loan numbers.  The page is opened with a GET;
	its forms post back with action verify (list the notices that would be sent), then send.
	Notices are sent only from production with master checked out (see CustomTags/reminderMail.cfm);
	elsewhere each is shown instead. --->
<cfparam name="form.action" default="">
<cfparam name="form.loannumbers" default="">
<cfset variables.action = form.action>
<cfif NOT listFind("verify,send", variables.action)>
	<cfset variables.action = "entryPoint">
</cfif>
<!--- loan numbers as a plain comma separated list, bound as a list in the queries --->
<cfset variables.loanNumbers = REReplace(form.loannumbers, "\s", "", "all")>
<cfset variables.loanNumbers = REReplace(variables.loanNumbers, ",+", ",", "all")>
<cfset variables.loanNumbers = REReplace(variables.loanNumbers, "^,|,$", "", "all")>
<cfif variables.action NEQ "entryPoint" AND len(variables.loanNumbers) EQ 0>
	<cfset variables.action = "entryPoint">
</cfif>
<cfset variables.BCC_ADDRESS = "bhaley@oeb.harvard.edu">

<cfset pageTitle = "Send Loan Reminders">
<cfinclude template="/shared/_header.cfm">
<cfif NOT structKeyExists(variables, "isLiveEmailServer")>
	<cfinclude template="/shared/component/scheduledTasks.cfc" runOnce="true">
</cfif>

<cfoutput>
<main class="container py-3" id="content">
	<h1 class="h2">Send Loan Reminders</h1>
	<cfif variables.action EQ "entryPoint">
		<section class="row border rounded my-2 mx-0 p-3">
			<form name="getLoanNums" method="post" action="/tools/manualreminder.cfm" class="col-12 px-0">
				<input type="hidden" name="action" value="verify">
				<p>
					Enter the numbers of the loans to send reminders for, separated by commas.
					The next page lists the notice each loan would get and who it would go to, with a preview of each email, before anything is sent.
				</p>
				<label for="loannumbers" class="data-entry-label">Loan Numbers</label>
				<textarea name="loannumbers" id="loannumbers" rows="3" class="data-entry-textarea reqdClr w-100" placeholder="yyyy-n-Coll, yyyy-n-Coll" required>#encodeForHtml(form.loannumbers)#</textarea>
				<input type="submit" value="Review Reminders" class="btn btn-xs btn-primary mt-2">
			</form>
		</section>
	<cfelse>
		<cfquery name="expLoan" datasource="uam_god" result="expLoan_result">
			SELECT
				loan.transaction_id,
				loan.loan_number,
				loan.loan_type,
				loan.loan_status,
				trans.trans_date,
				loan.return_due_date,
				electronic_address.address,
				round(loan.return_due_date - sysdate) + 1 expires_in_days,
				trans_agent.trans_agent_role,
				preferred_agent_name.agent_name,
				collection.collection,
				collection.collection_id,
				trans.nature_of_material,
				addr.formatted_addr
			FROM
				loan
				JOIN trans ON loan.transaction_id = trans.transaction_id
				JOIN collection ON trans.collection_id = collection.collection_id
				JOIN trans_agent ON trans.transaction_id = trans_agent.transaction_id
				JOIN preferred_agent_name ON trans_agent.agent_id = preferred_agent_name.agent_id
				LEFT JOIN electronic_address
					ON preferred_agent_name.agent_id = electronic_address.agent_id
					AND electronic_address.address_type = 'email'
				LEFT JOIN shipment ON loan.transaction_id = shipment.transaction_id
				LEFT JOIN addr ON shipment.shipped_to_addr_id = addr.addr_id
			WHERE
				trans_agent.trans_agent_role IN ('in-house contact', 'additional in-house contact', 'additional outside contact', 'for use by', 'received by')
				AND loan.loan_number IN (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.loanNumbers#" list="yes">)
		</cfquery>
		<cfquery name="loan" dbtype="query">
			SELECT
				transaction_id, loan_number, loan_type, loan_status, trans_date, return_due_date,
				expires_in_days, collection, nature_of_material, collection_id
			FROM expLoan
			GROUP BY
				transaction_id, loan_number, loan_type, loan_status, trans_date, return_due_date,
				expires_in_days, collection, nature_of_material, collection_id
			ORDER BY loan_number
		</cfquery>
		<!--- loan numbers given that matched no loan with any of the contact roles --->
		<cfset variables.notFound = "">
		<cfloop list="#variables.loanNumbers#" index="variables.enteredNumber">
			<cfif listFindNoCase(valueList(loan.loan_number), variables.enteredNumber) EQ 0>
				<cfset variables.notFound = listAppend(variables.notFound, variables.enteredNumber, ", ")>
			</cfif>
		</cfloop>
		<cfset variables.liveEmail = isLiveEmailServer()>

		<cfif variables.action EQ "verify">
			<p>
				#loan.recordcount# loan<cfif loan.recordcount NEQ 1>s</cfif> found.
				Review each notice below, then send them all, or <a href="/tools/manualreminder.cfm">start again</a>.
			</p>
		<cfelse>
			<cfif variables.liveEmail>
				<div class="alert alert-success">Reminders sent for the loans listed below.</div>
			<cfelse>
				<div class="alert alert-warning">
					This server does not send email (only production with master checked out does).
					Each notice is shown below instead, followed by the summary.
				</div>
			</cfif>
		</cfif>
		<cfif len(variables.notFound) GT 0>
			<div class="alert alert-danger">
				No loan with contacts was found for: #encodeForHtml(variables.notFound)#
			</div>
		</cfif>

		<cfif loan.recordcount GT 0>
			<cfset variables.summaryRows = arrayNew(1)>
			<cfloop query="loan">
				<cfquery name="cc_agents" dbtype="query">
					SELECT address, agent_name
					FROM expLoan
					WHERE transaction_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#loan.transaction_id#">
						AND trans_agent_role IN ('in-house contact', 'additional in-house contact')
						AND address IS NOT NULL
					GROUP BY address, agent_name
				</cfquery>
				<cfquery name="inhouse" dbtype="query">
					SELECT address, agent_name
					FROM expLoan
					WHERE transaction_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#loan.transaction_id#">
						AND trans_agent_role IN ('in-house contact')
						AND address IS NOT NULL
					GROUP BY address, agent_name
				</cfquery>
				<cfquery name="to_agents" dbtype="query">
					SELECT address, agent_name
					FROM expLoan
					WHERE transaction_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#loan.transaction_id#">
						AND trans_agent_role IN ('additional outside contact', 'for use by', 'received by')
						AND address IS NOT NULL
					GROUP BY address, agent_name
				</cfquery>
				<cfquery name="receivedBy" dbtype="query">
					SELECT agent_name
					FROM expLoan
					WHERE transaction_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#loan.transaction_id#">
						AND trans_agent_role = 'received by'
					GROUP BY agent_name
				</cfquery>
				<cfquery name="forUseBy" dbtype="query">
					SELECT agent_name
					FROM expLoan
					WHERE transaction_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#loan.transaction_id#">
						AND trans_agent_role = 'for use by'
					GROUP BY agent_name
				</cfquery>
				<cfquery name="shippedTo" dbtype="query">
					SELECT formatted_addr
					FROM expLoan
					WHERE transaction_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#loan.transaction_id#">
						AND formatted_addr IS NOT NULL
					GROUP BY formatted_addr
				</cfquery>
				<cfquery name="counts" datasource="uam_god" result="counts_result">
					SELECT
						sum(coll_object.lot_count) total
					FROM
						loan_item
						JOIN coll_object ON loan_item.collection_object_id = coll_object.collection_object_id
					WHERE
						loan_item.transaction_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#loan.transaction_id#">
				</cfquery>

				<!--- Who the notice goes to: the outside contacts, copied to the in-house contacts.  With no
					outside contact, or a loan under review, it goes only to the in-house contacts, marked so. --->
				<cfset variables.noticeType = "reminder">
				<cfif loan.loan_status EQ "open under-review">
					<cfset variables.toAddresses = valueList(cc_agents.address, ";")>
					<cfset variables.ccAddresses = "">
					<cfset variables.noticeType = "underReview">
				<cfelseif to_agents.recordcount EQ 0>
					<cfset variables.toAddresses = valueList(cc_agents.address, ";")>
					<cfset variables.ccAddresses = "">
					<cfset variables.noticeType = "noOutsideContacts">
				<cfelse>
					<cfset variables.toAddresses = valueList(to_agents.address, ";")>
					<cfset variables.ccAddresses = valueList(cc_agents.address, ";")>
				</cfif>
				<cfset variables.replyTo = valueList(inhouse.address, ";")>
				<cfset variables.subject = "MCZbase Notification for Loan Number: #loan.loan_number#">
				<cfset variables.fromAddress = "no_reply_loan_notification@#Application.fromEmail#">

				<cfset variables.shippedToHtml = "">
				<cfloop query="shippedTo">
					<cfset variables.addressLines = arrayNew(1)>
					<cfloop list="#shippedTo.formatted_addr#" delimiters="#chr(10)##chr(13)#" index="variables.addressLine">
						<cfset arrayAppend(variables.addressLines, encodeForHtml(variables.addressLine))>
					</cfloop>
					<cfset variables.shippedToHtml = variables.shippedToHtml & arrayToList(variables.addressLines, "<br>") & "<br>">
				</cfloop>

				<cfsavecontent variable="variables.messageBody">
					<cfif variables.noticeType EQ "noOutsideContacts">
						<font color="red">
						&lt;&lt;&lt; MCZbase UNABLE TO SEND THE FOLLOWING LOAN NOTIFICATION &gt;&gt;&gt;<br>
						&lt;&lt;&lt; ENTER EXTERNAL CONTACTS FOR THIS LOAN &gt;&gt;&gt;<br>
						</font>
					<cfelseif variables.noticeType EQ "underReview">
						<font color="red">
						&lt;&lt;&lt; MCZbase UNABLE TO SEND THE FOLLOWING LOAN NOTIFICATION &mdash; LOAN "OPEN UNDER-REVIEW" &gt;&gt;&gt;<br>
						&lt;&lt;&lt; ENTER EXTERNAL CONTACTS FOR THIS LOAN. ORIGINAL BORROWER IS NOT VALID &gt;&gt;&gt;<br>
						</font>
					</cfif>
					<br>
					<p>---------------------------------------------------------------------<br>
					MUSEUM OF COMPARATIVE ZOOLOGY<br>
					HARVARD UNIVERSITY<br>
					<br>
					LOAN NOTIFICATION REPORT FOR #DateFormat(Now(),"DD-mmmm-YYYY")#
					<br><br>
					Dear Colleague,
					<br><br>
					This is an MCZbase notification report regarding an MCZ Loan due for RETURN to the #encodeForHtml(loan.collection)# Collection.
					<br><br>
					LOAN DUE TO BE RETURNED:
					<br><br>
					Loan Number: #encodeForHtml(loan.loan_number)#
					<br>
					Loan Type: #encodeForHtml(loan.loan_type)#
					<br>
					Loan Date: #DateFormat(loan.trans_date, "DD-mmmm-YYYY")#
					<br>
					Due Date: #DateFormat(loan.return_due_date, "DD-mmmm-YYYY")#
					<br><br>
					Approved Borrower: #encodeForHtml(valueList(receivedBy.agent_name, ", "))#
					<br>
					<br>
					Shipped to:<br>
					#variables.shippedToHtml#
					<br>
					<cfif forUseBy.recordcount GT 0>
						For Use By: #encodeForHtml(valueList(forUseBy.agent_name, ", "))#
						<br>
					</cfif>
					<br>
					Nature of Material: #encodeForHtml(loan.nature_of_material)#
					<br>
					Original Total Number of Items: #encodeForHtml(counts.total)#
					<br>
					Partial Return of Loaned Items: <cfif loan.loan_status EQ "open partially returned">Yes<cfelse>No</cfif>
					<br><br>
					We request that you please return the above loan by the Due Date. For more information on this loan, contact the #encodeForHtml(loan.collection)# Collection (#encodeForHtml(valueList(inhouse.address, ", "))#). Your attention to this matter will be greatly appreciated. Thank you.
					<br>
					---------------------------------------------------------------------</p>
				</cfsavecontent>

				<cfif len(variables.toAddresses) EQ 0>
					<cfset variables.outcome = "Not sent: no email address for any contact">
				<cfelseif variables.action EQ "send">
					<cf_reminderMail
						to="#variables.toAddresses#"
						cc="#variables.ccAddresses#"
						bcc="#variables.BCC_ADDRESS#"
						subject="#variables.subject#"
						from="#variables.fromAddress#"
						replyto="#variables.replyTo#"
						type="html">#variables.messageBody#</cf_reminderMail>
					<cfif variables.liveEmail>
						<cfset variables.outcome = "Sent">
					<cfelse>
						<cfset variables.outcome = "Shown above, not sent">
					</cfif>
				<cfelse>
					<cfset variables.outcome = "Ready to send">
				</cfif>
				<cfset arrayAppend(variables.summaryRows, {
					transactionId = loan.transaction_id,
					loanNumber = loan.loan_number,
					collection = loan.collection,
					loanType = loan.loan_type,
					loanStatus = loan.loan_status,
					dueDate = DateFormat(loan.return_due_date, "yyyy-mm-dd"),
					expiresInDays = loan.expires_in_days,
					noticeType = variables.noticeType,
					toAddresses = variables.toAddresses,
					ccAddresses = variables.ccAddresses,
					replyTo = variables.replyTo,
					subject = variables.subject,
					fromAddress = variables.fromAddress,
					messageBody = variables.messageBody,
					outcome = variables.outcome
				})>
			</cfloop>

			<section class="mt-3" aria-labelledby="noticesHeading">
				<h2 class="h3" id="noticesHeading">
					<cfif variables.action EQ "verify">Notices to Send<cfelse>Summary</cfif>
				</h2>
				<table class="table table-responsive d-xl-table table-sm">
					<thead class="thead-light">
						<tr>
							<th scope="col">Loan</th>
							<th scope="col">Due</th>
							<th scope="col">Notice</th>
							<th scope="col">Recipients</th>
							<th scope="col">Status</th>
						</tr>
					</thead>
					<tbody>
						<cfset variables.rowNumber = 0>
						<cfloop array="#variables.summaryRows#" index="variables.row">
							<cfset variables.rowNumber = variables.rowNumber + 1>
							<cfif variables.row.noticeType EQ "underReview">
								<cfset variables.noticeText = "In-house only: loan is open under-review">
								<cfset variables.noticeClass = "text-danger">
							<cfelseif variables.row.noticeType EQ "noOutsideContacts">
								<cfset variables.noticeText = "In-house only: loan has no outside contact with an email address">
								<cfset variables.noticeClass = "text-danger">
							<cfelse>
								<cfset variables.noticeText = "Reminder to borrower">
								<cfset variables.noticeClass = "">
							</cfif>
							<cfif NOT isNumeric(variables.row.expiresInDays)>
								<cfset variables.dueText = "no due date">
							<cfelseif variables.row.expiresInDays LT 0>
								<cfset variables.dueText = "overdue by #abs(variables.row.expiresInDays)# days">
							<cfelse>
								<cfset variables.dueText = "in #variables.row.expiresInDays# days">
							</cfif>
							<tr>
								<td>
									<a href="/transactions/Loan.cfm?action=editLoan&transaction_id=#encodeForUrl(variables.row.transactionId)#">#encodeForHtml(variables.row.loanNumber)#</a>
									<div class="small">#encodeForHtml(variables.row.collection)#, #encodeForHtml(variables.row.loanType)#, #encodeForHtml(variables.row.loanStatus)#</div>
								</td>
								<td>
									#encodeForHtml(variables.row.dueDate)#
									<div class="small">#encodeForHtml(variables.dueText)#</div>
								</td>
								<td class="#variables.noticeClass#">#encodeForHtml(variables.noticeText)#</td>
								<td class="small">
									<div><strong>To:</strong> #encodeForHtml(replace(variables.row.toAddresses, ";", "; ", "all"))#</div>
									<cfif len(variables.row.ccAddresses) GT 0>
										<div><strong>Cc:</strong> #encodeForHtml(replace(variables.row.ccAddresses, ";", "; ", "all"))#</div>
									</cfif>
									<div><strong>Reply to:</strong> #encodeForHtml(replace(variables.row.replyTo, ";", "; ", "all"))#</div>
									<div><strong>Bcc:</strong> #encodeForHtml(variables.BCC_ADDRESS)#</div>
								</td>
								<td>
									#encodeForHtml(variables.row.outcome)#
									<cfif variables.action EQ "verify">
										<div>
											<button type="button" id="previewButton#variables.rowNumber#" class="btn btn-xs btn-info mt-1"
												aria-expanded="false" aria-controls="previewRow#variables.rowNumber#"
												onClick="toggleReminderPreview('previewButton#variables.rowNumber#','previewRow#variables.rowNumber#');">Preview Email</button>
										</div>
									</cfif>
								</td>
							</tr>
							<cfif variables.action EQ "verify">
								<tr id="previewRow#variables.rowNumber#" class="d-none">
									<td colspan="5">
										<div class="border rounded bg-light p-2">
											<dl class="row small mb-2">
												<dt class="col-2 col-xl-1">From</dt>
												<dd class="col-10 col-xl-11 mb-0">#encodeForHtml(variables.row.fromAddress)#</dd>
												<dt class="col-2 col-xl-1">To</dt>
												<dd class="col-10 col-xl-11 mb-0">#encodeForHtml(replace(variables.row.toAddresses, ";", "; ", "all"))#</dd>
												<cfif len(variables.row.ccAddresses) GT 0>
													<dt class="col-2 col-xl-1">Cc</dt>
													<dd class="col-10 col-xl-11 mb-0">#encodeForHtml(replace(variables.row.ccAddresses, ";", "; ", "all"))#</dd>
												</cfif>
												<dt class="col-2 col-xl-1">Bcc</dt>
												<dd class="col-10 col-xl-11 mb-0">#encodeForHtml(variables.BCC_ADDRESS)#</dd>
												<dt class="col-2 col-xl-1">Reply to</dt>
												<dd class="col-10 col-xl-11 mb-0">#encodeForHtml(replace(variables.row.replyTo, ";", "; ", "all"))#</dd>
												<dt class="col-2 col-xl-1">Subject</dt>
												<dd class="col-10 col-xl-11 mb-0">#encodeForHtml(variables.row.subject)#</dd>
											</dl>
											<div class="bg-white border p-2">#variables.row.messageBody#</div>
										</div>
									</td>
								</tr>
							</cfif>
						</cfloop>
					</tbody>
				</table>
			</section>

			<cfif variables.action EQ "verify">
				<form name="sendReminders" method="post" action="/tools/manualreminder.cfm" class="mb-4">
					<input type="hidden" name="action" value="send">
					<input type="hidden" name="loannumbers" value="#encodeForHtml(variables.loanNumbers)#">
					<cfif variables.liveEmail>
						<input type="submit" value="Send These Reminders" class="btn btn-xs btn-primary">
					<cfelse>
						<input type="submit" value="Show What Would Be Sent" class="btn btn-xs btn-primary">
						<span class="small ml-2">This server does not send email.</span>
					</cfif>
					<a href="/tools/manualreminder.cfm" class="btn btn-xs btn-warning">Start Again</a>
				</form>
			<cfelse>
				<p class="mb-4"><a href="/tools/manualreminder.cfm" class="btn btn-xs btn-secondary">Send More Reminders</a></p>
			</cfif>
		</cfif>
	</cfif>
</main>
<script>
	/** Show or hide the preview of one reminder email.
	 * @param buttonId id of the button that toggles the preview.
	 * @param previewId id of the table row holding the preview.
	 */
	function toggleReminderPreview(buttonId, previewId) {
		var preview = $("##" + previewId);
		preview.toggleClass("d-none");
		var shown = !preview.hasClass("d-none");
		$("##" + buttonId).attr("aria-expanded", shown ? "true" : "false").text(shown ? "Hide Email" : "Preview Email");
	}
</script>
</cfoutput>
<cfinclude template="/shared/_footer.cfm">
