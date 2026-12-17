<!---
/info/Citations.cfm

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
<!--- Citation statistics by collection, and citations by cited and current taxon.  The form and links on this page use GET. --->
<cfset variables.REQUEST_PARAMETERS = "action,collection_id,ismatch">
<cfloop list="#variables.REQUEST_PARAMETERS#" index="parameterName">
	<cfparam name="url.#variables.parameterName#" default="">
	<cfset variables[variables.parameterName] = url[variables.parameterName]>
</cfloop>
<cfif variables.action NEQ "byTaxon">
	<cfset variables.action = "entryPoint">
</cfif>
<cfif len(variables.collection_id) GT 0 AND NOT isValid("integer", variables.collection_id)>
	<cfset variables.collection_id = "">
</cfif>
<cfif listFind("0,1", variables.ismatch) EQ 0>
	<cfset variables.ismatch = "">
</cfif>

<cfset pageTitle = "Citation Statistics">
<cfinclude template="/shared/_header.cfm">
<script src="/lib/misc/sorttable.js"></script>

<cfquery name="ctcollection" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="ctcollection_result">
	SELECT collection_id, collection, collection_cde
	FROM collection
	ORDER BY collection
</cfquery>
<cfset variables.collectionName = "">
<cfloop query="ctcollection">
	<cfif ctcollection.collection_id EQ variables.collection_id>
		<cfset variables.collectionName = ctcollection.collection>
	</cfif>
</cfloop>

<cfoutput>
	<main class="container py-3" id="content">
		<section class="row">
			<div class="col-12">
				<h1 class="h2">Citation Statistics</h1>
				<cfquery name="citColl" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="citColl_result">
					SELECT
						collection.collection,
						collection.collection_cde,
						count(*) citations,
						count(DISTINCT citation.collection_object_id) cited_items,
						count(DISTINCT citation.publication_id) publications,
						count(DISTINCT CASE WHEN ctcitation_type_status.category IN ('Primary','Secondary') THEN citation.collection_object_id END) type_items,
						count(DISTINCT CASE WHEN ctcitation_type_status.category = 'Primary' THEN citation.collection_object_id END) primary_type_items
					FROM
						citation
						JOIN cataloged_item ON citation.collection_object_id = cataloged_item.collection_object_id
						JOIN collection ON cataloged_item.collection_id = collection.collection_id
						LEFT JOIN ctcitation_type_status ON citation.type_status = ctcitation_type_status.type_status
					GROUP BY
						collection.collection, collection.collection_cde
					ORDER BY
						collection.collection
				</cfquery>
				<cfquery name="citTotal" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="citTotal_result">
					SELECT
						count(*) citations,
						count(DISTINCT citation.collection_object_id) cited_items,
						count(DISTINCT citation.publication_id) publications,
						count(DISTINCT CASE WHEN ctcitation_type_status.category IN ('Primary','Secondary') THEN citation.collection_object_id END) type_items,
						count(DISTINCT CASE WHEN ctcitation_type_status.category = 'Primary' THEN citation.collection_object_id END) primary_type_items
					FROM
						citation
						LEFT JOIN ctcitation_type_status ON citation.type_status = ctcitation_type_status.type_status
				</cfquery>
				<h2 class="h3" id="summaryHeading">Citations by collection</h2>
				<p>
					Type specimens are cataloged items with at least one primary or secondary type citation (holotypes, paratypes and the like).
					Counts link to the matching specimens or publications.
				</p>
				<table id="summaryTable" class="table table-sm table-responsive d-lg-table sortable" aria-labelledby="summaryHeading">
					<thead>
						<tr>
							<th scope="col">Collection</th>
							<th scope="col">Citations</th>
							<th scope="col">Cited Specimens</th>
							<th scope="col">Publications</th>
							<th scope="col">Type Specimens</th>
							<th scope="col">Primary Type Specimens</th>
						</tr>
					</thead>
					<tbody>
						<cfloop query="citColl">
							<cfset variables.specimenSearch = "/Specimens.cfm?execute=true&action=fixedSearch&collection=#encodeForUrl(citColl.collection_cde)#">
							<tr>
								<td>#encodeForHtml(citColl.collection)#</td>
								<td>#citColl.citations#</td>
								<td><a href="#variables.specimenSearch#&type_status=any" target="_blank">#citColl.cited_items#</a></td>
								<td><a href="/Publications.cfm?execute=true&cites_collection=#encodeForUrl(citColl.collection_cde)#" target="_blank">#citColl.publications#</a></td>
								<td><a href="#variables.specimenSearch#&type_status=#encodeForUrl('any type')#" target="_blank">#citColl.type_items#</a></td>
								<td><a href="#variables.specimenSearch#&type_status=#encodeForUrl('any primary type')#" target="_blank">#citColl.primary_type_items#</a></td>
							</tr>
						</cfloop>
					</tbody>
					<tfoot>
						<tr class="sortbottom">
							<th scope="row">All collections</th>
							<td>#citTotal.citations#</td>
							<td>#citTotal.cited_items#</td>
							<td>#citTotal.publications#</td>
							<td>#citTotal.type_items#</td>
							<td>#citTotal.primary_type_items#</td>
						</tr>
					</tfoot>
				</table>
			</div>
		</section>
		<section class="row" aria-labelledby="byTaxonHeading">
			<div class="col-12">
				<h2 class="h3" id="byTaxonHeading">Cited taxon names by collection</h2>
				<p>
					The names specimens were cited as, with their type status, compared with the current identification of each specimen,
					for example to find citations whose cited name differs from the current identification.
				</p>
				<form name="citationsByTaxon" id="citationsByTaxon" method="get" action="/info/Citations.cfm" class="form-row align-items-end mb-3">
					<input type="hidden" name="action" value="byTaxon">
					<div class="col-12 col-md-4">
						<label for="collection_id" class="data-entry-label">Collection</label>
						<select name="collection_id" id="collection_id" class="data-entry-select">
							<option value="">Any</option>
							<cfloop query="ctcollection">
								<cfset variables.selected = "">
								<cfif ctcollection.collection_id EQ variables.collection_id>
									<cfset variables.selected = "selected">
								</cfif>
								<option value="#ctcollection.collection_id#" #variables.selected#>#encodeForHtml(ctcollection.collection)#</option>
							</cfloop>
						</select>
					</div>
					<div class="col-12 col-md-4">
						<cfset variables.selectedAll = "">
						<cfset variables.selectedMatch = "">
						<cfset variables.selectedDiffer = "">
						<cfif variables.ismatch EQ "1">
							<cfset variables.selectedMatch = "selected">
						<cfelseif variables.ismatch EQ "0">
							<cfset variables.selectedDiffer = "selected">
						<cfelse>
							<cfset variables.selectedAll = "selected">
						</cfif>
						<label for="ismatch" class="data-entry-label">Cited name and current identification</label>
						<select name="ismatch" id="ismatch" class="data-entry-select">
							<option value="" #variables.selectedAll#>All</option>
							<option value="1" #variables.selectedMatch#>Same</option>
							<option value="0" #variables.selectedDiffer#>Different</option>
						</select>
					</div>
					<div class="col-12 col-md-4">
						<input type="submit" class="btn btn-xs btn-primary" value="Show Cited Taxon Names">
					</div>
				</form>
			</div>
		</section>
		<cfif variables.action EQ "byTaxon">
			<cfquery name="cit" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="cit_result">
				SELECT
					collection.collection,
					collection.collection_cde,
					identification.scientific_name current_name,
					taxonomy.scientific_name cited_name,
					taxonomy.taxon_name_id cited_taxon_name_id,
					citation.type_status,
					ctcitation_type_status.category type_kind,
					count(*) citations,
					count(DISTINCT citation.collection_object_id) cited_items,
					count(DISTINCT citation.publication_id) publications
				FROM
					citation
					JOIN cataloged_item ON citation.collection_object_id = cataloged_item.collection_object_id
					JOIN collection ON cataloged_item.collection_id = collection.collection_id
					LEFT JOIN ctcitation_type_status ON citation.type_status = ctcitation_type_status.type_status
					JOIN identification ON cataloged_item.collection_object_id = identification.collection_object_id
						AND identification.accepted_id_fg = 1
					JOIN taxonomy ON citation.cited_taxon_name_id = taxonomy.taxon_name_id
				WHERE
					1 = 1
					<cfif len(variables.collection_id) GT 0>
						AND cataloged_item.collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.collection_id#">
					</cfif>
					<cfif variables.ismatch EQ "0">
						AND identification.scientific_name <> taxonomy.scientific_name
					<cfelseif variables.ismatch EQ "1">
						AND identification.scientific_name = taxonomy.scientific_name
					</cfif>
				GROUP BY
					collection.collection, collection.collection_cde, identification.scientific_name, taxonomy.scientific_name, taxonomy.taxon_name_id,
					citation.type_status, ctcitation_type_status.category
				ORDER BY
					collection.collection, identification.scientific_name, taxonomy.scientific_name, citation.type_status
			</cfquery>
			<section class="row mb-4" aria-labelledby="taxonResultsHeading">
				<div class="col-12">
					<h2 class="h3" id="taxonResultsHeading">
						#cit.recordcount# combination<cfif cit.recordcount NEQ 1>s</cfif> of collection, cited name, type status and current identification
						<cfif len(variables.collectionName) GT 0>in #encodeForHtml(variables.collectionName)#</cfif>
						<cfif variables.ismatch EQ "1">that are the same<cfelseif variables.ismatch EQ "0">that differ</cfif>
					</h2>
					<cfif cit.recordcount GT 0>
						<table id="taxonResultsTable" class="table table-sm table-responsive d-xl-table table-striped sortable" aria-labelledby="taxonResultsHeading">
							<thead>
								<tr>
									<th scope="col">Collection</th>
									<th scope="col">Current Identification</th>
									<th scope="col">Cited As</th>
									<th scope="col">Same?</th>
									<th scope="col">Type Status</th>
									<th scope="col">Kind of Type</th>
									<th scope="col">Citations</th>
									<th scope="col">Cited Specimens</th>
									<th scope="col">Publications</th>
								</tr>
							</thead>
							<tbody>
								<cfloop query="cit">
									<cfset variables.sameName = "no">
									<cfset variables.sameClass = "text-danger">
									<cfif cit.current_name EQ cit.cited_name>
										<cfset variables.sameName = "yes">
										<cfset variables.sameClass = "">
									</cfif>
									<!--- the fixed specimen search cannot search on the cited name, so the link finds the specimens by current identification and type status --->
									<cfset variables.citedSpecimens = "/Specimens.cfm?execute=true&action=fixedSearch&collection=#encodeForUrl(cit.collection_cde)#&scientific_name=#encodeForUrl('=' & cit.current_name)#&current_id_only=current&type_status=#encodeForUrl('=' & cit.type_status)#">
									<tr>
										<td>#encodeForHtml(cit.collection)#</td>
										<td>#encodeForHtml(cit.current_name)#</td>
										<td><a href="/taxonomy/showTaxonomy.cfm?taxon_name_id=#cit.cited_taxon_name_id#" target="_blank">#encodeForHtml(cit.cited_name)#</a></td>
										<td class="#variables.sameClass#">#variables.sameName#</td>
										<td>#encodeForHtml(cit.type_status)#</td>
										<td>#encodeForHtml(cit.type_kind)#</td>
										<td>#cit.citations#</td>
										<td><a href="#variables.citedSpecimens#" target="_blank">#cit.cited_items#</a></td>
										<td><a href="/Publications.cfm?execute=true&cited_taxon=#encodeForUrl('=' & cit.cited_name)#&accepted_for_cited_taxon=#encodeForUrl('=' & cit.current_name)#&cites_collection=#encodeForUrl(cit.collection_cde)#" target="_blank">#cit.publications#</a></td>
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
