<!---
/info/part_data_download.cfm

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
<!--- Each part of the cataloged items in a specimen search result, with its accession, container, and loan and
	deaccession history.  Reached by GET from specimens/manageSpecimens.cfm with a result_id. --->
<cfset variables.REQUEST_PARAMETERS = "action,result_id,loanedOnly">
<cfloop list="#variables.REQUEST_PARAMETERS#" index="parameterName">
	<cfparam name="url.#variables.parameterName#" default="">
	<cfset variables[variables.parameterName] = url[variables.parameterName]>
</cfloop>
<cfif variables.action NEQ "csv">
	<cfset variables.action = "entryPoint">
</cfif>
<cfif variables.loanedOnly NEQ "true">
	<cfset variables.loanedOnly = "false">
</cfif>
<cfset variables.customIdentifier = "">
<cfif isDefined("session.CustomOtherIdentifier")>
	<cfset variables.customIdentifier = session.CustomOtherIdentifier>
</cfif>

<cfif len(variables.result_id) GT 0>
	<!--- user_search_table is in the user's own schema, so this must run as the user --->
	<cfquery name="parts" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="parts_result">
		SELECT
			flat.guid,
			loans.loan_history,
			deaccessions.deaccession_history,
			coll_object.coll_obj_disposition part_disposition,
			flat.scientific_name,
			specimen_part.part_name,
			specimen_part.preserve_method,
			CASE WHEN specimen_part.sampled_from_obj_id IS NULL THEN '' ELSE 'yes' END subsample,
			coll_object.lot_count_modifier || coll_object.lot_count lot_count,
			parent_container.barcode container_barcode,
			flat.began_date,
			flat.ended_date,
			flat.verbatim_date,
			flat.accession,
			to_char(accn.received_date, 'yyyy-mm-dd') accession_received_date
			<cfif len(variables.customIdentifier) GT 0>
				, concatSingleOtherId(flat.collection_object_id, <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.customIdentifier#">) custom_id
			</cfif>
		FROM
			user_search_table
			JOIN flat ON user_search_table.collection_object_id = flat.collection_object_id
			LEFT JOIN accn ON flat.accn_id = accn.transaction_id
			JOIN specimen_part ON flat.collection_object_id = specimen_part.derived_from_cat_item
			JOIN coll_object ON specimen_part.collection_object_id = coll_object.collection_object_id
			LEFT JOIN coll_obj_cont_hist ON specimen_part.collection_object_id = coll_obj_cont_hist.collection_object_id
				AND coll_obj_cont_hist.current_container_fg = 1
			LEFT JOIN container part_container ON coll_obj_cont_hist.container_id = part_container.container_id
			LEFT JOIN container parent_container ON part_container.parent_container_id = parent_container.container_id
			LEFT JOIN (
				SELECT
					loan_item.collection_object_id,
					listagg(loan.loan_number || ' (' || to_char(trans.trans_date, 'yyyy-mm-dd') || ', ' || loan.loan_status || ')', '; ')
						WITHIN GROUP (ORDER BY trans.trans_date) loan_history
				FROM
					loan_item
					JOIN loan ON loan_item.transaction_id = loan.transaction_id
					JOIN trans ON loan.transaction_id = trans.transaction_id
					JOIN specimen_part result_part ON loan_item.collection_object_id = result_part.collection_object_id
					JOIN user_search_table result_items ON result_part.derived_from_cat_item = result_items.collection_object_id
				WHERE
					result_items.result_id = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.result_id#">
				GROUP BY
					loan_item.collection_object_id
			) loans ON specimen_part.collection_object_id = loans.collection_object_id
			LEFT JOIN (
				SELECT
					deacc_item.collection_object_id,
					listagg(deaccession.deacc_number || ' (' || to_char(trans.trans_date, 'yyyy-mm-dd') || ', ' || deaccession.deacc_status || ')', '; ')
						WITHIN GROUP (ORDER BY trans.trans_date) deaccession_history
				FROM
					deacc_item
					JOIN deaccession ON deacc_item.transaction_id = deaccession.transaction_id
					JOIN trans ON deaccession.transaction_id = trans.transaction_id
					JOIN specimen_part result_part ON deacc_item.collection_object_id = result_part.collection_object_id
					JOIN user_search_table result_items ON result_part.derived_from_cat_item = result_items.collection_object_id
				WHERE
					result_items.result_id = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.result_id#">
				GROUP BY
					deacc_item.collection_object_id
			) deaccessions ON specimen_part.collection_object_id = deaccessions.collection_object_id
		WHERE
			user_search_table.result_id = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.result_id#">
			<cfif variables.loanedOnly EQ "true">
				AND loans.loan_history IS NOT NULL
			</cfif>
		ORDER BY
			flat.collection, flat.cat_num_prefix, flat.cat_num_integer, flat.cat_num, specimen_part.part_name, specimen_part.preserve_method
	</cfquery>
</cfif>

<cfif variables.action EQ "csv" AND len(variables.result_id) GT 0>
	<!--- the file is sent before the shared header runs, so this needs its own role check --->
	<cf_rolecheck>
	<cfinclude template="/shared/component/functions.cfc" runOnce="true">
	<cfset variables.csv = queryToCSV(parts)>
	<cfheader name="Content-Type" value="text/csv">
	<cfheader name="Content-Disposition" value="attachment; filename=PartLoanHistory.csv">
	<cfoutput>#variables.csv#</cfoutput>
	<cfabort>
</cfif>

<cfset pageTitle = "Part Loan History">
<cfinclude template="/shared/_header.cfm">
<script src="/lib/misc/sorttable.js"></script>
<cfoutput>
	<main class="container-fluid py-3" id="content">
		<section class="row mx-0">
			<div class="col-12">
				<h1 class="h2">Part Loan History</h1>
				<cfif len(variables.result_id) EQ 0>
					<p>No specimen search was given. Open this report from the Manage page of a specimen search.</p>
				<cfelse>
					<p>Each part of the cataloged items in the search, with its accession, container, and the loans and deaccessions it has been in.</p>
					<cfset variables.thisReport = "/info/part_data_download.cfm?result_id=#encodeForUrl(variables.result_id)#">
					<form name="partLoanForm" id="partLoanForm" method="get" action="/info/part_data_download.cfm" class="mb-2">
						<input type="hidden" name="result_id" value="#encodeForHtml(variables.result_id)#">
						<cfset variables.checkedLoanedOnly = "">
						<cfif variables.loanedOnly EQ "true">
							<cfset variables.checkedLoanedOnly = "checked">
						</cfif>
						<div class="form-check form-check-inline">
							<input class="form-check-input" type="checkbox" name="loanedOnly" id="loanedOnly" value="true" #variables.checkedLoanedOnly#>
							<label class="form-check-label" for="loanedOnly">Only parts that have been on loan</label>
						</div>
						<input type="submit" class="btn btn-xs btn-primary" value="Show Parts">
						<a class="btn btn-xs btn-secondary" href="#variables.thisReport#&loanedOnly=#variables.loanedOnly#&action=csv">Download as CSV</a>
					</form>
					<h2 class="h3" id="partsHeading">#parts.recordcount# part<cfif parts.recordcount NEQ 1>s</cfif></h2>
					<cfif parts.recordcount GT 0>
						<table id="partsTable" class="table table-sm table-responsive table-striped sortable" aria-labelledby="partsHeading">
							<thead>
								<tr>
									<th scope="col">Cataloged Item</th>
									<th scope="col">Loans</th>
									<th scope="col">Deaccessions</th>
									<th scope="col">Disposition</th>
									<th scope="col">Scientific Name</th>
									<th scope="col">Part</th>
									<th scope="col">Preservation</th>
									<th scope="col">Count</th>
									<th scope="col">In Container</th>
									<th scope="col">Began</th>
									<th scope="col">Ended</th>
									<th scope="col">Verbatim Date</th>
									<th scope="col">Accession</th>
									<th scope="col">Received</th>
									<cfif len(variables.customIdentifier) GT 0>
										<th scope="col">#encodeForHtml(variables.customIdentifier)#</th>
									</cfif>
								</tr>
							</thead>
							<tbody>
								<cfloop query="parts">
									<tr>
										<td><a href="/guid/#encodeForUrl(parts.guid)#" target="_blank">#encodeForHtml(parts.guid)#</a></td>
										<td>#encodeForHtml(parts.loan_history)#</td>
										<td>#encodeForHtml(parts.deaccession_history)#</td>
										<td>#encodeForHtml(parts.part_disposition)#</td>
										<td>#encodeForHtml(parts.scientific_name)#</td>
										<td>#encodeForHtml(parts.part_name)#<cfif parts.subsample EQ "yes"> (subsample)</cfif></td>
										<td>#encodeForHtml(parts.preserve_method)#</td>
										<td>#encodeForHtml(parts.lot_count)#</td>
										<td>#encodeForHtml(parts.container_barcode)#</td>
										<td>#encodeForHtml(parts.began_date)#</td>
										<td>#encodeForHtml(parts.ended_date)#</td>
										<td>#encodeForHtml(parts.verbatim_date)#</td>
										<td>#encodeForHtml(parts.accession)#</td>
										<td>#encodeForHtml(parts.accession_received_date)#</td>
										<cfif len(variables.customIdentifier) GT 0>
											<td>#encodeForHtml(parts.custom_id)#</td>
										</cfif>
									</tr>
								</cfloop>
							</tbody>
						</table>
					</cfif>
				</cfif>
			</div>
		</section>
	</main>
</cfoutput>
<cfinclude template="/shared/_footer.cfm">
