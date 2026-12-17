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
<cfset variables.REQUEST_PARAMETERS = "action,collection_id,ismatch,type_kind,type_status">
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
<cfquery name="cttype_status" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="cttype_status_result">
	SELECT type_status, category
	FROM ctcitation_type_status
	ORDER BY category, type_status
</cfquery>
<cfquery name="cttype_kind" dbtype="query">
	SELECT DISTINCT category
	FROM cttype_status
	ORDER BY category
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
					<div class="col-12 col-md-6 col-lg-3">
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
					<div class="col-12 col-md-6 col-lg-3">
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
					<div class="col-12 col-md-6 col-lg-3">
						<label for="type_kind" class="data-entry-label">Kind of type</label>
						<select name="type_kind" id="type_kind" class="data-entry-select">
							<option value="">Any</option>
							<cfloop query="cttype_kind">
								<cfset variables.selected = "">
								<cfif cttype_kind.category EQ variables.type_kind>
									<cfset variables.selected = "selected">
								</cfif>
								<option value="#encodeForHtml(cttype_kind.category)#" #variables.selected#>#encodeForHtml(cttype_kind.category)#</option>
							</cfloop>
						</select>
					</div>
					<div class="col-12 col-md-6 col-lg-3">
						<label for="type_status" class="data-entry-label">Type status</label>
						<select name="type_status" id="type_status" class="data-entry-select">
							<option value="">Any</option>
							<cfloop query="cttype_status" group="category">
								<optgroup label="#encodeForHtml(cttype_status.category)#">
									<cfloop>
										<cfset variables.selected = "">
										<cfif cttype_status.type_status EQ variables.type_status>
											<cfset variables.selected = "selected">
										</cfif>
										<option value="#encodeForHtml(cttype_status.type_status)#" #variables.selected#>#encodeForHtml(cttype_status.type_status)#</option>
									</cfloop>
								</optgroup>
							</cfloop>
						</select>
					</div>
					<div class="col-12 mt-2">
						<input type="submit" class="btn btn-xs btn-primary" value="Show Cited Taxon Names">
					</div>
				</form>
			</div>
		</section>
		<cfif variables.action EQ "byTaxon">
			<!--- the cited specimens of a row are linked by catalog number when there are few enough to fit in a link --->
			<cfset variables.MAX_LINKED_ITEMS = 100>
			<!--- and are listed by guid when there are only a few --->
			<cfset variables.MAX_LISTED_GUIDS = 3>
			<!--- and the publications are listed by their short citation, with the pages, when there are only one or two --->
			<cfset variables.MAX_LISTED_PUBLICATIONS = 2>
			<cfquery name="cit" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="cit_result">
				WITH cited AS (
					SELECT
						collection.collection,
						collection.collection_cde,
						identification.scientific_name current_name,
						taxonomy.scientific_name cited_name,
						taxonomy.taxon_name_id cited_taxon_name_id,
						taxonomy.author_text cited_author,
						citation.type_status,
						ctcitation_type_status.category type_kind,
						citation.collection_object_id,
						citation.publication_id,
						citation.occurs_page_number,
						<!--- the form the specimen search parses; a suffix is left off --->
						cataloged_item.cat_num_prefix || cataloged_item.cat_num_integer cat_num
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
						<cfif len(variables.type_kind) GT 0>
							AND ctcitation_type_status.category = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.type_kind#">
						</cfif>
						<cfif len(variables.type_status) GT 0>
							AND citation.type_status = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.type_status#">
						</cfif>
				),
				cited_groups AS (
					SELECT
						collection, collection_cde, current_name, cited_name, cited_taxon_name_id, cited_author, type_status, type_kind,
						count(*) citations,
						count(DISTINCT collection_object_id) cited_items,
						count(DISTINCT publication_id) publications
					FROM cited
					GROUP BY
						collection, collection_cde, current_name, cited_name, cited_taxon_name_id, cited_author, type_status, type_kind
				),
				cited_catalog_numbers AS (
					SELECT
						collection_cde, current_name, cited_taxon_name_id, type_status,
						listagg(cat_num, ',') WITHIN GROUP (ORDER BY cat_num) cat_nums
					FROM (
						SELECT DISTINCT cited.collection_cde, cited.current_name, cited.cited_taxon_name_id, cited.type_status, cited.cat_num
						FROM
							cited
							JOIN cited_groups ON cited.collection_cde = cited_groups.collection_cde
								AND cited.current_name = cited_groups.current_name
								AND cited.cited_taxon_name_id = cited_groups.cited_taxon_name_id
								AND nvl(cited.type_status, '-') = nvl(cited_groups.type_status, '-')
						WHERE
							cited_groups.cited_items <= <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.MAX_LINKED_ITEMS#">
					)
					GROUP BY
						collection_cde, current_name, cited_taxon_name_id, type_status
				),
				cited_guids AS (
					SELECT
						few_cited.collection_cde, few_cited.current_name, few_cited.cited_taxon_name_id, few_cited.type_status,
						listagg(flat.guid, ',') WITHIN GROUP (ORDER BY flat.guid) guids
					FROM (
						SELECT DISTINCT cited.collection_cde, cited.current_name, cited.cited_taxon_name_id, cited.type_status, cited.collection_object_id
						FROM
							cited
							JOIN cited_groups ON cited.collection_cde = cited_groups.collection_cde
								AND cited.current_name = cited_groups.current_name
								AND cited.cited_taxon_name_id = cited_groups.cited_taxon_name_id
								AND nvl(cited.type_status, '-') = nvl(cited_groups.type_status, '-')
						WHERE
							cited_groups.cited_items <= <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.MAX_LISTED_GUIDS#">
					) few_cited
						JOIN flat ON few_cited.collection_object_id = flat.collection_object_id
					GROUP BY
						few_cited.collection_cde, few_cited.current_name, few_cited.cited_taxon_name_id, few_cited.type_status
				)
				cited_publication_pages AS (
					SELECT
						collection_cde, current_name, cited_taxon_name_id, type_status, publication_id,
						listagg(occurs_page_number, ', ') WITHIN GROUP (ORDER BY occurs_page_number) pages
					FROM (
						SELECT DISTINCT cited.collection_cde, cited.current_name, cited.cited_taxon_name_id, cited.type_status, cited.publication_id, cited.occurs_page_number
						FROM
							cited
							JOIN cited_groups ON cited.collection_cde = cited_groups.collection_cde
								AND cited.current_name = cited_groups.current_name
								AND cited.cited_taxon_name_id = cited_groups.cited_taxon_name_id
								AND nvl(cited.type_status, '-') = nvl(cited_groups.type_status, '-')
						WHERE
							cited_groups.publications <= <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.MAX_LISTED_PUBLICATIONS#">
					)
					GROUP BY
						collection_cde, current_name, cited_taxon_name_id, type_status, publication_id
				),
				<!--- each publication as id, pages and short citation separated by chr(31), publications separated by chr(30) --->
				cited_publications AS (
					SELECT
						publication_pages.collection_cde, publication_pages.current_name, publication_pages.cited_taxon_name_id, publication_pages.type_status,
						listagg(publication_pages.publication_id || chr(31) || publication_pages.pages || chr(31) || formatted_publication.formatted_publication, chr(30))
							WITHIN GROUP (ORDER BY formatted_publication.formatted_publication) publication_list
					FROM
						cited_publication_pages publication_pages
						LEFT JOIN formatted_publication ON publication_pages.publication_id = formatted_publication.publication_id
							AND formatted_publication.format_style = 'short'
					GROUP BY
						publication_pages.collection_cde, publication_pages.current_name, publication_pages.cited_taxon_name_id, publication_pages.type_status
				)
				SELECT
					cited_groups.*,
					cited_catalog_numbers.cat_nums,
					cited_guids.guids,
					cited_publications.publication_list
				FROM
					cited_groups
					LEFT JOIN cited_catalog_numbers ON cited_groups.collection_cde = cited_catalog_numbers.collection_cde
						AND cited_groups.current_name = cited_catalog_numbers.current_name
						AND cited_groups.cited_taxon_name_id = cited_catalog_numbers.cited_taxon_name_id
						AND nvl(cited_groups.type_status, '-') = nvl(cited_catalog_numbers.type_status, '-')
					LEFT JOIN cited_guids ON cited_groups.collection_cde = cited_guids.collection_cde
						AND cited_groups.current_name = cited_guids.current_name
						AND cited_groups.cited_taxon_name_id = cited_guids.cited_taxon_name_id
						AND nvl(cited_groups.type_status, '-') = nvl(cited_guids.type_status, '-')
					LEFT JOIN cited_publications ON cited_groups.collection_cde = cited_publications.collection_cde
						AND cited_groups.current_name = cited_publications.current_name
						AND cited_groups.cited_taxon_name_id = cited_publications.cited_taxon_name_id
						AND nvl(cited_groups.type_status, '-') = nvl(cited_publications.type_status, '-')
				ORDER BY
					cited_groups.collection, cited_groups.current_name, cited_groups.cited_name, cited_groups.type_status
			</cfquery>
			<section class="row mb-4" aria-labelledby="taxonResultsHeading">
				<div class="col-12">
					<h2 class="h3" id="taxonResultsHeading">
						#cit.recordcount# combination<cfif cit.recordcount NEQ 1>s</cfif> of collection, cited name, type status and current identification
						<cfif len(variables.collectionName) GT 0>in #encodeForHtml(variables.collectionName)#</cfif>
						<cfif variables.ismatch EQ "1">that are the same<cfelseif variables.ismatch EQ "0">that differ</cfif>
						<cfif len(variables.type_kind) GT 0>, #encodeForHtml(variables.type_kind)# types</cfif>
						<cfif len(variables.type_status) GT 0>, type status #encodeForHtml(variables.type_status)#</cfif>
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
									<!--- by catalog number when there are few enough; otherwise, as the fixed specimen search cannot search on the
										cited name, by current identification and type status --->
									<cfif len(cit.cat_nums) GT 0>
										<cfset variables.citedSpecimens = "/Specimens.cfm?execute=true&action=fixedSearch&collection=#encodeForUrl(cit.collection_cde)#&cat_num=#encodeForUrl(cit.cat_nums)#">
									<cfelse>
										<cfset variables.citedSpecimens = "/Specimens.cfm?execute=true&action=fixedSearch&collection=#encodeForUrl(cit.collection_cde)#&scientific_name=#encodeForUrl('=' & cit.current_name)#&current_id_only=current&type_status=#encodeForUrl('=' & cit.type_status)#">
									</cfif>
									<tr>
										<td>#encodeForHtml(cit.collection)#</td>
										<td><a href="/Publications.cfm?execute=true&taxon_publication=#encodeForUrl('=' & cit.current_name)#" target="_blank">#encodeForHtml(cit.current_name)#</a></td>
										<td>
											<a href="/Publications.cfm?execute=true&cited_taxon=#encodeForUrl('=' & cit.cited_name)#" target="_blank">#encodeForHtml(cit.cited_name)#</a>
											#encodeForHtml(cit.cited_author)#
											<a href="/taxonomy/showTaxonomy.cfm?taxon_name_id=#cit.cited_taxon_name_id#" target="_blank" class="small" aria-label="taxon record for #encodeForHtml(cit.cited_name)#">[taxon record]</a>
										</td>
										<td class="#variables.sameClass#">#variables.sameName#</td>
										<td>#encodeForHtml(cit.type_status)#</td>
										<td>#encodeForHtml(cit.type_kind)#</td>
										<td>#cit.citations#</td>
										<td>
											<a href="#variables.citedSpecimens#" target="_blank">#cit.cited_items#</a>
											<cfif len(cit.guids) GT 0>
												<cfset variables.guidSeparator = "">
												(<cfloop list="#cit.guids#" index="variables.oneGuid">#variables.guidSeparator#<a href="/guid/#encodeForUrl(variables.oneGuid)#" target="_blank">#encodeForHtml(variables.oneGuid)#</a><cfset variables.guidSeparator = ", "></cfloop>)
											</cfif>
										</td>
										<td>
											<a href="/Publications.cfm?execute=true&cited_taxon=#encodeForUrl('=' & cit.cited_name)#&accepted_for_cited_taxon=#encodeForUrl('=' & cit.current_name)#&cites_collection=#encodeForUrl(cit.collection_cde)#" target="_blank">#cit.publications#</a>
											<cfif len(cit.publication_list) GT 0>
												<cfset variables.publicationSeparator = "">
												(<cfloop list="#cit.publication_list#" delimiters="#chr(30)#" index="variables.onePublication">
													<cfset variables.publicationParts = listToArray(variables.onePublication, chr(31), true)>
													<cfloop condition="arrayLen(variables.publicationParts) LT 3">
														<cfset arrayAppend(variables.publicationParts, "")>
													</cfloop>
													<!--- formatted citations may carry markup and entities; show them as plain text --->
													<cfset variables.shortCitation = reReplace(variables.publicationParts[3], "<[^>]*>", "", "all")>
													<cfset variables.shortCitation = trim(decodeForHtml(variables.shortCitation))>
													<cfif len(variables.shortCitation) EQ 0>
														<cfset variables.shortCitation = "publication #variables.publicationParts[1]#">
													</cfif>
													<cfset variables.pageText = "">
													<cfif len(variables.publicationParts[2]) GT 0>
														<cfset variables.pageText = ", p. #variables.publicationParts[2]#">
														<cfif find(",", variables.publicationParts[2]) GT 0>
															<cfset variables.pageText = ", pp. #variables.publicationParts[2]#">
														</cfif>
													</cfif>
													#variables.publicationSeparator#<a href="/publications/showPublication.cfm?publication_id=#encodeForUrl(variables.publicationParts[1])#" target="_blank">#encodeForHtml(variables.shortCitation)#</a>#encodeForHtml(variables.pageText)#<cfset variables.publicationSeparator = "; ">
												</cfloop>)
											</cfif>
										</td>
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
