<!---
Admin/bad_taxonomy.cfm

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
<!--- Read-only report on BAD_TAXONOMY, the log the TRG_TAXON_COMPOUND_NAMES trigger writes when a change
	to a taxonomy record breaks its name rules, joined to the current taxonomy record and its use in
	identifications.  The filter form is a GET, so a filtered report can be linked to. --->
<cfparam name="url.scientific_name" default="">
<cfparam name="url.error_text" default="">
<cfparam name="url.kingdom" default="">
<cfparam name="url.phylclass" default="">
<cfparam name="url.phylorder" default="">
<cfparam name="url.family" default="">
<cfparam name="url.nomenclatural_code" default="">
<cfparam name="url.collection_id" default="">
<cfparam name="url.used" default="">
<cfparam name="url.fixed" default="">
<cfparam name="url.status" default="">
<cfparam name="url.problem" default="">
<cfset variables.scientific_name = trim(url.scientific_name)>
<cfset variables.error_text = trim(url.error_text)>
<cfset variables.kingdom = trim(url.kingdom)>
<cfset variables.phylclass = trim(url.phylclass)>
<cfset variables.phylorder = trim(url.phylorder)>
<cfset variables.family = trim(url.family)>
<cfset variables.nomenclatural_code = url.nomenclatural_code>
<cfset variables.collection_id = url.collection_id>
<cfif NOT isNumeric(variables.collection_id)>
	<cfset variables.collection_id = "">
</cfif>
<cfset variables.used = url.used>
<cfif NOT listFind("yes,no", variables.used)>
	<cfset variables.used = "">
</cfif>
<cfset variables.fixed = url.fixed>
<cfif NOT listFind("yes,no", variables.fixed)>
	<cfset variables.fixed = "">
</cfif>
<cfset variables.status = url.status>
<cfif NOT listFind("Unchanged,Changed,Taxon deleted,Unknown", variables.status)>
	<cfset variables.status = "">
</cfif>

<!--- kinds of problem interpretLoggedValue recognizes, in the order they are listed --->
<cfset variables.PROBLEM_KINDS = "Spaces,sp.,?,cf.,aff.,nr.,Infraspecific rank,Placeholder,More than one word,Other characters,Case">
<cfset variables.problem = url.problem>
<cfif NOT listFind(variables.PROBLEM_KINDS, variables.problem)>
	<cfset variables.problem = "">
</cfif>

<!--- taxonomy columns an error can name; the current value of the named column is compared with the logged one --->
<cfset variables.RANK_COLUMNS = "KINGDOM,PHYLUM,SUBPHYLUM,SUPERCLASS,PHYLCLASS,SUBCLASS,INFRACLASS,SUPERORDER,PHYLORDER,SUBORDER,INFRAORDER,SUPERFAMILY,FAMILY,SUBFAMILY,TRIBE,SUBSECTION,GENUS,SUBGENUS,SPECIES,SUBSPECIES,DIVISION,SUBDIVISION">

<!---
	Explain why a logged value broke the name rules, and how the record and identifications should hold it instead.
	Qualifiers such as sp., ?, and cf. belong in the identification's taxa formula, not in the taxon record.

	@param field the taxonomy column the error named, e.g. FAMILY.
	@param loggedValue the value of that column logged with the error, with its spaces.
	@return struct with KINDS (a list of the kinds of problem found, from PROBLEM_KINDS) and NOTES (an array of explanations).
--->
<cffunction name="interpretLoggedValue" access="private" returntype="struct">
	<cfargument name="field" type="string" required="yes">
	<cfargument name="loggedValue" type="string" required="yes">
	<cfset var result = { KINDS = "", NOTES = arrayNew(1) }>
	<cfset var value = trim(arguments.loggedValue)>
	<cfset var fieldName = lcase(arguments.field)>
	<cfset var rankMatch = "">
	<cfset var rankWord = "">
	<cfset var rankValue = "">
	<cfif len(arguments.field) EQ 0>
		<cfreturn result>
	</cfif>
	<cfif compare(arguments.loggedValue, value) NEQ 0>
		<cfset result.KINDS = listAppend(result.KINDS, "Spaces")>
		<cfset arrayAppend(result.NOTES, "A space before or after the name breaks the rules: remove it from #fieldName#.")>
	<cfelseif REFind("\s\s", value) GT 0>
		<cfset result.KINDS = listAppend(result.KINDS, "Spaces")>
		<cfset arrayAppend(result.NOTES, "Repeated spaces between words: use a single space.")>
	</cfif>
	<cfif REFindNoCase("(^|[\s(])spp?\.?($|[\s)])", value) GT 0>
		<cfset result.KINDS = listAppend(result.KINDS, "sp.")>
		<cfif REFindNoCase("sp\.?\s*nov", value) GT 0>
			<cfset arrayAppend(result.NOTES, "sp. nov. is not part of a name: the taxon record should hold the genus alone, and identifications of the new species use the formula A sp. nov.")>
		<cfelse>
			<cfset arrayAppend(result.NOTES, "sp. (or spp.) is not part of a name: the taxon record should hold the genus alone, and identifications of an unnamed species use the formula A sp. (or A spp.)")>
		</cfif>
	</cfif>
	<cfif find("?", value) GT 0>
		<cfset result.KINDS = listAppend(result.KINDS, "?")>
		<cfset arrayAppend(result.NOTES, "A question mark is not part of a name: the taxon record should be without it, and uncertain identifications use the formula A ? (A sp. ? for an unnamed species in the genus).")>
	</cfif>
	<cfif REFindNoCase("(^|[\s(])cf\.?($|[\s)])", value) GT 0>
		<cfset result.KINDS = listAppend(result.KINDS, "cf.")>
		<cfset arrayAppend(result.NOTES, "cf. is not part of a name: the taxon record should be without it, and identifications use the formula A cf.")>
	</cfif>
	<cfif REFindNoCase("(^|[\s(])aff\.?($|[\s)])", value) GT 0>
		<cfset result.KINDS = listAppend(result.KINDS, "aff.")>
		<cfset arrayAppend(result.NOTES, "aff. is not part of a name: the taxon record should be without it, and identifications use the formula A aff.")>
	</cfif>
	<cfif REFindNoCase("(^|[\s(])nr\.?($|[\s)])", value) GT 0>
		<cfset result.KINDS = listAppend(result.KINDS, "nr.")>
		<cfset arrayAppend(result.NOTES, "nr. is not part of a name: the taxon record should be without it, and identifications use the formula A nr. (or A nr. B).")>
	</cfif>
	<cfset rankMatch = REFindNoCase("(^|\s)(var|subsp|ssp|forma|fo|f|ab)\.?($|\s)", value, 1, true)>
	<cfif arrayLen(rankMatch.match) GTE 3 AND len(rankMatch.match[1]) GT 0>
		<cfset rankWord = lcase(rankMatch.match[3])>
		<cfswitch expression="#rankWord#">
			<cfcase value="var"><cfset rankValue = "var."></cfcase>
			<cfcase value="subsp,ssp"><cfset rankValue = "subsp."></cfcase>
			<cfcase value="forma,fo,f"><cfset rankValue = "fo."></cfcase>
			<cfcase value="ab"><cfset rankValue = "ab."></cfcase>
		</cfswitch>
		<cfset result.KINDS = listAppend(result.KINDS, "Infraspecific rank")>
		<cfset arrayAppend(result.NOTES, "#rankWord# is an infraspecific rank, not part of the epithet: put the epithet alone in subspecies, and #rankValue# in infraspecific rank.")>
	</cfif>
	<cfif find("[", value) GT 0 OR REFindNoCase("unassigned|incertae|unknown", value) GT 0>
		<cfset result.KINDS = listAppend(result.KINDS, "Placeholder")>
		<cfset arrayAppend(result.NOTES, "Placeholder text is not a name: leave #fieldName# blank, and note an uncertain placement in the remarks.")>
	</cfif>
	<cfif len(result.KINDS) EQ 0>
		<cfif REFind("[\s:;,]", value) GT 0>
			<cfset result.KINDS = listAppend(result.KINDS, "More than one word")>
			<cfset arrayAppend(result.NOTES, "#fieldName# holds more than one name: it takes a single name.")>
		<cfelseif REFind("[^A-Za-z#chr(215)#-]", value) GT 0>
			<cfset result.KINDS = listAppend(result.KINDS, "Other characters")>
			<cfset arrayAppend(result.NOTES, "Characters other than letters (and a hyphen or hybrid sign) are not allowed in #fieldName#.")>
		<cfelseif listFind("SPECIES,SUBSPECIES", arguments.field) GT 0>
			<cfset result.KINDS = listAppend(result.KINDS, "Case")>
			<cfset arrayAppend(result.NOTES, "Epithets are written all in lowercase.")>
		<cfelse>
			<cfset result.KINDS = listAppend(result.KINDS, "Case")>
			<cfset arrayAppend(result.NOTES, "Names above species are written with an initial capital and the rest lowercase.")>
		</cfif>
	</cfif>
	<cfreturn result>
</cffunction>

<cfset pageTitle = "Non-conforming Taxonomy">
<cfinclude template="/shared/_header.cfm">

<cfquery name="ctnomenclatural_code" datasource="uam_god" result="ctnomenclatural_code_result">
	SELECT nomenclatural_code
	FROM ctnomenclatural_code
	ORDER BY sort_order
</cfquery>
<cfquery name="collections" datasource="uam_god" result="collections_result">
	SELECT collection_id, collection
	FROM collection
	ORDER BY collection
</cfquery>
<!--- the log repeats an error each time the same change is tried, so rows are grouped --->
<cfquery name="getLogged" datasource="uam_god" result="getLogged_result">
	WITH logged AS (
		SELECT
			taxon_name_id,
			scientific_name,
			error_text,
			fixed,
			error_type,
			count(*) log_count
		FROM bad_taxonomy
		GROUP BY taxon_name_id, scientific_name, error_text, fixed, error_type
	),
	usage AS (
		SELECT
			identification_taxonomy.taxon_name_id,
			collection.collection_id,
			collection.collection,
			count(*) id_count
		FROM identification_taxonomy
			JOIN identification ON identification_taxonomy.identification_id = identification.identification_id
			JOIN cataloged_item ON identification.collection_object_id = cataloged_item.collection_object_id
			JOIN collection ON cataloged_item.collection_id = collection.collection_id
		WHERE identification_taxonomy.taxon_name_id IN (SELECT taxon_name_id FROM logged)
		GROUP BY identification_taxonomy.taxon_name_id, collection.collection_id, collection.collection
	),
	usage_summary AS (
		SELECT
			taxon_name_id,
			sum(id_count) id_count,
			LISTAGG(collection, ', ') WITHIN GROUP (ORDER BY collection) collections
		FROM usage
		GROUP BY taxon_name_id
	)
	SELECT
		logged.taxon_name_id,
		logged.scientific_name logged_name,
		logged.error_text,
		logged.fixed,
		logged.error_type,
		logged.log_count,
		taxonomy.taxon_name_id current_taxon_name_id,
		taxonomy.scientific_name,
		taxonomy.nomenclatural_code,
		taxonomy.kingdom, taxonomy.phylum, taxonomy.subphylum, taxonomy.superclass, taxonomy.phylclass,
		taxonomy.subclass, taxonomy.infraclass, taxonomy.superorder, taxonomy.phylorder, taxonomy.suborder,
		taxonomy.infraorder, taxonomy.superfamily, taxonomy.family, taxonomy.subfamily, taxonomy.tribe,
		taxonomy.subsection, taxonomy.genus, taxonomy.subgenus, taxonomy.species, taxonomy.subspecies,
		taxonomy.division, taxonomy.subdivision,
		nvl(usage_summary.id_count, 0) id_count,
		usage_summary.collections
	FROM logged
		LEFT JOIN taxonomy ON logged.taxon_name_id = taxonomy.taxon_name_id
		LEFT JOIN usage_summary ON logged.taxon_name_id = usage_summary.taxon_name_id
	WHERE 1 = 1
		<cfif len(variables.scientific_name) GT 0>
			AND (
				upper(logged.scientific_name) LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(variables.scientific_name)#%">
				OR upper(taxonomy.scientific_name) LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(variables.scientific_name)#%">
			)
		</cfif>
		<cfif len(variables.error_text) GT 0>
			AND upper(logged.error_text) LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(variables.error_text)#%">
		</cfif>
		<cfif len(variables.kingdom) GT 0>
			AND upper(taxonomy.kingdom) LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(variables.kingdom)#%">
		</cfif>
		<cfif len(variables.phylclass) GT 0>
			AND upper(taxonomy.phylclass) LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(variables.phylclass)#%">
		</cfif>
		<cfif len(variables.phylorder) GT 0>
			AND upper(taxonomy.phylorder) LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(variables.phylorder)#%">
		</cfif>
		<cfif len(variables.family) GT 0>
			AND upper(taxonomy.family) LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(variables.family)#%">
		</cfif>
		<cfif len(variables.nomenclatural_code) GT 0>
			AND taxonomy.nomenclatural_code = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.nomenclatural_code#">
		</cfif>
		<cfif len(variables.collection_id) GT 0>
			AND logged.taxon_name_id IN (
				SELECT taxon_name_id
				FROM usage
				WHERE collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.collection_id#">
			)
		</cfif>
		<cfif variables.used EQ "yes">
			AND usage_summary.id_count > 0
		<cfelseif variables.used EQ "no">
			AND usage_summary.id_count IS NULL
		</cfif>
		<cfif variables.fixed EQ "yes">
			AND logged.fixed IS NOT NULL
		<cfelseif variables.fixed EQ "no">
			AND logged.fixed IS NULL
		</cfif>
	ORDER BY taxonomy.family, logged.scientific_name, logged.error_text
</cfquery>

<!--- Compare the value the error named with the record's current value, to show whether it has been changed since. --->
<cfset variables.reportRows = arrayNew(1)>
<cfloop query="getLogged">
	<cfset variables.field = "">
	<cfset variables.loggedValue = "">
	<cfset variables.currentValue = "">
	<cfset variables.parsed = REFind("^ORA-20001: ([A-Za-z_]+) \((.*)\) must be", getLogged.error_text, 1, true)>
	<cfif arrayLen(variables.parsed.match) EQ 3 AND len(variables.parsed.match[1]) GT 0>
		<cfset variables.field = ucase(variables.parsed.match[2])>
		<cfset variables.loggedValue = variables.parsed.match[3]>
	</cfif>
	<cfif len(getLogged.current_taxon_name_id) EQ 0>
		<cfset variables.rowStatus = "Taxon deleted">
	<cfelseif listFind(variables.RANK_COLUMNS, variables.field) EQ 0>
		<cfset variables.rowStatus = "Unknown">
	<cfelse>
		<cfset variables.currentValue = getLogged[variables.field][getLogged.currentRow]>
		<cfif compare(variables.currentValue, variables.loggedValue) EQ 0>
			<cfset variables.rowStatus = "Unchanged">
		<cfelse>
			<cfset variables.rowStatus = "Changed">
		</cfif>
	</cfif>
	<cfset variables.interpretation = interpretLoggedValue(field=variables.field, loggedValue=variables.loggedValue)>
	<cfset variables.include = true>
	<cfif len(variables.status) GT 0 AND variables.status NEQ variables.rowStatus>
		<cfset variables.include = false>
	</cfif>
	<cfif len(variables.problem) GT 0 AND listFind(variables.interpretation.KINDS, variables.problem) EQ 0>
		<cfset variables.include = false>
	</cfif>
	<cfif variables.include>
		<cfset arrayAppend(variables.reportRows, {
			taxon_name_id = getLogged.taxon_name_id,
			currentTaxonNameId = getLogged.current_taxon_name_id,
			loggedName = getLogged.logged_name,
			scientific_name = getLogged.scientific_name,
			errorText = REReplace(getLogged.error_text, "^ORA-20001: ", ""),
			field = variables.field,
			loggedValue = variables.loggedValue,
			currentValue = variables.currentValue,
			rowStatus = variables.rowStatus,
			notes = variables.interpretation.NOTES,
			logCount = getLogged.log_count,
			fixed = getLogged.fixed,
			error_type = getLogged.error_type,
			nomenclatural_code = getLogged.nomenclatural_code,
			phylclass = getLogged.phylclass,
			phylorder = getLogged.phylorder,
			family = getLogged.family,
			idCount = getLogged.id_count,
			collections = getLogged.collections
		})>
	</cfif>
</cfloop>

<cfoutput>
<main class="container-fluid py-3 px-xl-5" id="content">
	<h1 class="h2">Non-conforming Taxonomy</h1>
	<p>
		Changes to taxonomy records whose names did not conform to the rules for how name strings are formed, as logged by the database when the change was refused.
		Status compares the value the error named with the record's current value: Unchanged means the record still holds the
		logged value, Changed means it has been edited since.
		Interpretation suggests how the record, or the identifications that use it, should hold what the logged value was trying to say:
		qualifiers such as sp., ?, cf., and aff. belong in an identification's taxa formula, not in the taxon record.
	</p>
	<section role="search" class="border rounded bg-light p-2 mb-3" aria-labelledby="filterHeading">
		<h2 class="h4" id="filterHeading">Filter</h2>
		<form name="filterForm" id="filterForm" method="get" action="/Admin/bad_taxonomy.cfm">
			<div class="form-row">
				<div class="col-12 col-md-4 col-xl-3 mb-1">
					<label for="scientific_name" class="data-entry-label">Scientific Name</label>
					<input type="text" id="scientific_name" name="scientific_name" class="data-entry-input" value="#encodeForHtml(variables.scientific_name)#">
				</div>
				<div class="col-12 col-md-4 col-xl-3 mb-1">
					<label for="error_text" class="data-entry-label">Error Text</label>
					<input type="text" id="error_text" name="error_text" class="data-entry-input" value="#encodeForHtml(variables.error_text)#" placeholder="e.g. FAMILY">
				</div>
				<div class="col-12 col-md-4 col-xl-2 mb-1">
					<label for="kingdom" class="data-entry-label">Kingdom</label>
					<input type="text" id="kingdom" name="kingdom" class="data-entry-input" value="#encodeForHtml(variables.kingdom)#">
				</div>
				<div class="col-12 col-md-4 col-xl-2 mb-1">
					<label for="phylclass" class="data-entry-label">Class</label>
					<input type="text" id="phylclass" name="phylclass" class="data-entry-input" value="#encodeForHtml(variables.phylclass)#">
				</div>
				<div class="col-12 col-md-4 col-xl-2 mb-1">
					<label for="phylorder" class="data-entry-label">Order</label>
					<input type="text" id="phylorder" name="phylorder" class="data-entry-input" value="#encodeForHtml(variables.phylorder)#">
				</div>
				<div class="col-12 col-md-4 col-xl-3 mb-1">
					<label for="family" class="data-entry-label">Family</label>
					<input type="text" id="family" name="family" class="data-entry-input" value="#encodeForHtml(variables.family)#">
				</div>
				<div class="col-12 col-md-4 col-xl-3 mb-1">
					<label for="nomenclatural_code" class="data-entry-label">Nomenclatural Code</label>
					<select id="nomenclatural_code" name="nomenclatural_code" class="data-entry-select">
						<option value=""></option>
						<cfloop query="ctnomenclatural_code">
							<cfset variables.selected = "">
							<cfif ctnomenclatural_code.nomenclatural_code EQ variables.nomenclatural_code>
								<cfset variables.selected = "selected">
							</cfif>
							<option value="#encodeForHtml(ctnomenclatural_code.nomenclatural_code)#" #variables.selected#>#encodeForHtml(ctnomenclatural_code.nomenclatural_code)#</option>
						</cfloop>
					</select>
				</div>
				<div class="col-12 col-md-4 col-xl-3 mb-1">
					<label for="collection_id" class="data-entry-label">Used in Identifications in</label>
					<select id="collection_id" name="collection_id" class="data-entry-select">
						<option value=""></option>
						<cfloop query="collections">
							<cfset variables.selected = "">
							<cfif collections.collection_id EQ variables.collection_id>
								<cfset variables.selected = "selected">
							</cfif>
							<option value="#encodeForHtml(collections.collection_id)#" #variables.selected#>#encodeForHtml(collections.collection)#</option>
						</cfloop>
					</select>
				</div>
				<div class="col-12 col-md-4 col-xl-1 mb-1">
					<label for="used" class="data-entry-label">Used in IDs</label>
					<select id="used" name="used" class="data-entry-select">
						<option value=""></option>
						<cfloop list="yes,no" index="variables.option">
							<cfset variables.selected = "">
							<cfif variables.option EQ variables.used>
								<cfset variables.selected = "selected">
							</cfif>
							<option value="#variables.option#" #variables.selected#>#variables.option#</option>
						</cfloop>
					</select>
				</div>
				<div class="col-12 col-md-4 col-xl-1 mb-1">
					<label for="fixed" class="data-entry-label">Marked Fixed</label>
					<select id="fixed" name="fixed" class="data-entry-select">
						<option value=""></option>
						<cfloop list="yes,no" index="variables.option">
							<cfset variables.selected = "">
							<cfif variables.option EQ variables.fixed>
								<cfset variables.selected = "selected">
							</cfif>
							<option value="#variables.option#" #variables.selected#>#variables.option#</option>
						</cfloop>
					</select>
				</div>
				<div class="col-12 col-md-4 col-xl-1 mb-1">
					<label for="status" class="data-entry-label">Status</label>
					<select id="status" name="status" class="data-entry-select">
						<option value=""></option>
						<cfloop list="Unchanged,Changed,Taxon deleted,Unknown" index="variables.option">
							<cfset variables.selected = "">
							<cfif variables.option EQ variables.status>
								<cfset variables.selected = "selected">
							</cfif>
							<option value="#variables.option#" #variables.selected#>#variables.option#</option>
						</cfloop>
					</select>
				</div>
				<div class="col-12 col-md-4 col-xl-2 mb-1">
					<label for="problem" class="data-entry-label">Problem</label>
					<select id="problem" name="problem" class="data-entry-select">
						<option value=""></option>
						<cfloop list="#variables.PROBLEM_KINDS#" index="variables.option">
							<cfset variables.selected = "">
							<cfif variables.option EQ variables.problem>
								<cfset variables.selected = "selected">
							</cfif>
							<option value="#encodeForHtml(variables.option)#" #variables.selected#>#encodeForHtml(variables.option)#</option>
						</cfloop>
					</select>
				</div>
			</div>
			<div class="mt-2">
				<input type="submit" value="Filter" class="btn btn-xs btn-primary">
				<a href="/Admin/bad_taxonomy.cfm" class="btn btn-xs btn-warning">Show All</a>
			</div>
		</form>
	</section>

	<section class="mb-4" aria-labelledby="resultsHeading">
		<h2 class="h3" id="resultsHeading">#arrayLen(variables.reportRows)# Logged Error<cfif arrayLen(variables.reportRows) NEQ 1>s</cfif></h2>
		<cfif arrayLen(variables.reportRows) GT 0>
			<table class="table table-responsive d-xl-table table-sm table-striped sortable">
				<thead class="thead-light">
					<tr>
						<th scope="col">Name</th>
						<th scope="col">Error</th>
						<th scope="col">Logged Value</th>
						<th scope="col">Current Value</th>
						<th scope="col">Status</th>
						<th scope="col">Interpretation</th>
						<th scope="col">Times Logged</th>
						<th scope="col">Fixed</th>
						<th scope="col">Error Type</th>
						<th scope="col">Code</th>
						<th scope="col">Class</th>
						<th scope="col">Order</th>
						<th scope="col">Family</th>
						<th scope="col">Identifications</th>
						<th scope="col">Collections</th>
					</tr>
				</thead>
				<tbody>
					<cfloop array="#variables.reportRows#" index="variables.reportRow">
						<tr>
							<td>
								<cfif len(variables.reportRow.currentTaxonNameId) GT 0>
									<a href="/taxonomy/showTaxonomy.cfm?taxon_name_id=#encodeForUrl(variables.reportRow.taxon_name_id)#" target="_blank">#encodeForHtml(variables.reportRow.scientific_name)#</a>
									<a href="/taxonomy/Taxonomy.cfm?action=edit&taxon_name_id=#encodeForUrl(variables.reportRow.taxon_name_id)#" target="_blank" class="btn btn-xs btn-outline-primary ml-1" aria-label="Edit #encodeForHtml(variables.reportRow.scientific_name)#">Edit</a>
									<cfif compare(variables.reportRow.scientific_name, variables.reportRow.loggedName) NEQ 0>
										<div class="small">logged as #encodeForHtml(variables.reportRow.loggedName)#</div>
									</cfif>
								<cfelse>
									#encodeForHtml(variables.reportRow.loggedName)#
								</cfif>
							</td>
							<td>#encodeForHtml(variables.reportRow.errorText)#</td>
							<!--- brackets show leading and trailing spaces, a common cause of these errors --->
							<td><cfif len(variables.reportRow.field) GT 0>[#encodeForHtml(variables.reportRow.loggedValue)#]</cfif></td>
							<td><cfif len(variables.reportRow.field) GT 0 AND len(variables.reportRow.currentTaxonNameId) GT 0>[#encodeForHtml(variables.reportRow.currentValue)#]</cfif></td>
							<td>#encodeForHtml(variables.reportRow.rowStatus)#</td>
							<td class="small">
								<cfloop array="#variables.reportRow.notes#" index="variables.note">
									<div>#encodeForHtml(variables.note)#</div>
								</cfloop>
							</td>
							<td>#encodeForHtml(variables.reportRow.logCount)#</td>
							<td>#encodeForHtml(variables.reportRow.fixed)#</td>
							<td>#encodeForHtml(variables.reportRow.error_type)#</td>
							<td>#encodeForHtml(variables.reportRow.nomenclatural_code)#</td>
							<td>#encodeForHtml(variables.reportRow.phylclass)#</td>
							<td>#encodeForHtml(variables.reportRow.phylorder)#</td>
							<td>#encodeForHtml(variables.reportRow.family)#</td>
							<td>#encodeForHtml(variables.reportRow.idCount)#</td>
							<td>#encodeForHtml(variables.reportRow.collections)#</td>
						</tr>
					</cfloop>
				</tbody>
			</table>
		</cfif>
	</section>
</main>
<script src="/lib/misc/sorttable.js"></script>
</cfoutput>
<cfinclude template="/shared/_footer.cfm">
