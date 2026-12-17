<!---
/info/noParts.cfm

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
<!--- Report of cataloged items that have no parts.  The form and the links on this page use GET. --->
<cfset variables.REQUEST_PARAMETERS = "action,collection_id">
<cfloop list="#variables.REQUEST_PARAMETERS#" index="parameterName">
	<cfparam name="url.#variables.parameterName#" default="">
	<cfset variables[variables.parameterName] = url[variables.parameterName]>
</cfloop>
<cfif listFind("show,csv", variables.action) EQ 0>
	<cfset variables.action = "entryPoint">
</cfif>
<cfif len(variables.collection_id) GT 0 AND NOT isValid("integer", variables.collection_id)>
	<cfset variables.collection_id = "">
</cfif>

<cfif variables.action EQ "show" OR variables.action EQ "csv">
	<cfquery name="partless" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="partless_result">
		SELECT
			flat.guid,
			flat.collection,
			flat.cat_num,
			flat.scientific_name,
			flat.coll_obj_disposition,
			flat.accession,
			to_char(coll_object.coll_object_entered_date, 'yyyy-mm-dd') entered_date,
			entered_by.agent_name entered_by,
			coll_object_remark.coll_object_remarks,
			coll_object_remark.disposition_remarks
		FROM
			flat
			JOIN coll_object ON flat.collection_object_id = coll_object.collection_object_id
			LEFT JOIN preferred_agent_name entered_by ON coll_object.entered_person_id = entered_by.agent_id
			LEFT JOIN coll_object_remark ON flat.collection_object_id = coll_object_remark.collection_object_id
		WHERE
			NOT EXISTS (
				SELECT 1 FROM specimen_part
				WHERE specimen_part.derived_from_cat_item = flat.collection_object_id
			)
			<cfif len(variables.collection_id) GT 0>
				AND flat.collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.collection_id#">
			</cfif>
		ORDER BY
			flat.collection, flat.cat_num_prefix, flat.cat_num_integer, flat.cat_num
	</cfquery>
</cfif>

<cfif variables.action EQ "csv">
	<!--- the file is sent before the shared header runs, so this needs its own role check --->
	<cf_rolecheck>
	<cfinclude template="/shared/component/functions.cfc" runOnce="true">
	<cfset variables.csv = queryToCSV(partless)>
	<cfheader name="Content-Type" value="text/csv">
	<cfheader name="Content-Disposition" value="attachment; filename=PartlessSpecimens.csv">
	<cfoutput>#variables.csv#</cfoutput>
	<cfabort>
</cfif>

<cfset pageTitle = "Partless Specimens">
<cfinclude template="/shared/_header.cfm">
<script src="/lib/misc/sorttable.js"></script>

<cfquery name="summary" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="summary_result">
	SELECT
		collection.collection_id,
		collection.collection,
		count(*) ct
	FROM
		cataloged_item
		JOIN collection ON cataloged_item.collection_id = collection.collection_id
	WHERE
		NOT EXISTS (
			SELECT 1 FROM specimen_part
			WHERE specimen_part.derived_from_cat_item = cataloged_item.collection_object_id
		)
	GROUP BY
		collection.collection_id, collection.collection
	ORDER BY
		collection.collection
</cfquery>
<cfquery name="ctcollection" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="ctcollection_result">
	SELECT collection_id, collection
	FROM collection
	ORDER BY collection
</cfquery>

<cfoutput>
	<main class="container py-3" id="content">
		<section class="row">
			<div class="col-12">
				<h1 class="h2">Partless Specimen Records</h1>
				<p>Cataloged items that have no parts. Every cataloged item should have at least one part.</p>
				<form name="noPartsForm" id="noPartsForm" method="get" action="/info/noParts.cfm" class="form-row align-items-end mb-3">
					<input type="hidden" name="action" value="show">
					<div class="col-12 col-md-6 col-xl-4">
						<label for="collection_id" class="data-entry-label">Collection</label>
						<select name="collection_id" id="collection_id" class="data-entry-select">
							<option value="">All</option>
							<cfloop query="ctcollection">
								<cfset variables.selected = "">
								<cfif ctcollection.collection_id EQ variables.collection_id>
									<cfset variables.selected = "selected">
								</cfif>
								<option value="#ctcollection.collection_id#" #variables.selected#>#encodeForHtml(ctcollection.collection)#</option>
							</cfloop>
						</select>
					</div>
					<div class="col-12 col-md-6 col-xl-4">
						<input type="submit" class="btn btn-xs btn-primary" value="List Partless Specimens">
					</div>
				</form>
			</div>
		</section>
		<section class="row" aria-labelledby="summaryHeading">
			<div class="col-12">
				<h2 class="h3" id="summaryHeading">Partless specimens by collection</h2>
				<cfif summary.recordcount EQ 0>
					<p>No cataloged items lack parts.</p>
				<cfelse>
					<table id="summaryTable" aria-labelledby="summaryHeading" class="table table-sm table-responsive d-md-table sortable">
						<thead>
							<tr>
								<th scope="col">Collection</th>
								<th scope="col">Cataloged items with no parts</th>
							</tr>
						</thead>
						<tbody>
							<cfloop query="summary">
								<tr>
									<td>#encodeForHtml(summary.collection)#</td>
									<td><a href="/info/noParts.cfm?action=show&collection_id=#summary.collection_id#">#summary.ct#</a></td>
								</tr>
							</cfloop>
						</tbody>
					</table>
				</cfif>
			</div>
		</section>
		<cfif variables.action EQ "show">
			<section class="row mb-4" aria-labelledby="partlessHeading">
				<div class="col-12">
					<h2 class="h3" id="partlessHeading">
						#partless.recordcount# cataloged item<cfif partless.recordcount NEQ 1>s</cfif> with no parts
						<cfif len(variables.collection_id) GT 0 AND partless.recordcount GT 0>in #encodeForHtml(partless.collection[1])#</cfif>
					</h2>
					<cfif partless.recordcount GT 0>
						<a class="btn btn-xs btn-secondary mb-2" href="/info/noParts.cfm?action=csv&collection_id=#encodeForUrl(variables.collection_id)#">Download as CSV</a>
						<table id="partlessTable" aria-labelledby="partlessHeading" class="table table-sm table-responsive d-xl-table table-striped sortable">
							<thead>
								<tr>
									<th scope="col">Cataloged Item</th>
									<th scope="col">Scientific Name</th>
									<th scope="col">Disposition</th>
									<th scope="col">Accession</th>
									<th scope="col">Entered</th>
									<th scope="col">Entered By</th>
									<th scope="col">Remarks</th>
									<th scope="col">Disposition Remarks</th>
								</tr>
							</thead>
							<tbody>
								<cfloop query="partless">
									<tr>
										<td><a href="/guid/#encodeForUrl(partless.guid)#" target="_blank">#encodeForHtml(partless.guid)#</a></td>
										<td>#encodeForHtml(partless.scientific_name)#</td>
										<td>#encodeForHtml(partless.coll_obj_disposition)#</td>
										<td>#encodeForHtml(partless.accession)#</td>
										<td>#encodeForHtml(partless.entered_date)#</td>
										<td>#encodeForHtml(partless.entered_by)#</td>
										<td>#encodeForHtml(partless.coll_object_remarks)#</td>
										<td>#encodeForHtml(partless.disposition_remarks)#</td>
									</tr>
								</cfloop>
							</tbody>
						</table>
					</cfif>
				</div>
			</section>
		</cfif>
	</main>
</cfoutput>
<cfinclude template="/shared/_footer.cfm">
