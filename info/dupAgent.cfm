<!---
/info/dupAgent.cfm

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
<!--- Lists pairs of agents that may be duplicates, scored by how likely they are to be the same agent, with what each
	agent is used for, so that one can be marked as a bad duplicate of the other and merged.  The form submits by GET. --->
<cfset variables.REQUEST_PARAMETERS = "action,page,hideRelated,hideDistinct,name,agent_type,vetted,collection_id,sort,band,score,scoreMode,longSpan,letter">
<cfloop list="#variables.REQUEST_PARAMETERS#" index="parameterName">
	<cfparam name="url.#variables.parameterName#" default="">
	<cfset variables[variables.parameterName] = url[variables.parameterName]>
</cfloop>
<cfset variables.SEARCH_ACTIONS = "fullDup,shareFL,shareInitial">
<cfif listFind(variables.SEARCH_ACTIONS, variables.action) EQ 0>
	<cfset variables.action = "entryPoint">
</cfif>
<cfif NOT isValid("integer", variables.page) OR variables.page LT 1>
	<cfset variables.page = 1>
</cfif>
<!--- pairs already related in some way, and pairs with evidence that they are different agents, are hidden unless asked for --->
<cfif variables.hideRelated NEQ "false">
	<cfset variables.hideRelated = "true">
</cfif>
<cfif variables.hideDistinct NEQ "false">
	<cfset variables.hideDistinct = "true">
</cfif>
<cfset variables.VETTED_CHOICES = "any,both,one,notBoth,neither">
<cfif listFind(variables.VETTED_CHOICES, variables.vetted) EQ 0>
	<cfset variables.vetted = "any">
</cfif>
<cfif NOT isValid("integer", variables.collection_id)>
	<cfset variables.collection_id = "">
</cfif>
<cfif listFind("score,name", variables.sort) EQ 0>
	<cfset variables.sort = "score">
</cfif>
<cfset variables.BANDS = "likely,possible,unlikely">
<cfif listFind(variables.BANDS, variables.band) EQ 0>
	<cfset variables.band = "">
</cfif>
<cfif NOT isValid("integer", variables.score)>
	<cfset variables.score = "">
</cfif>
<cfif variables.scoreMode NEQ "exact">
	<cfset variables.scoreMode = "atLeast">
</cfif>
<cfset variables.LONG_SPAN_CHOICES = "any,either,neither">
<cfif listFind(variables.LONG_SPAN_CHOICES, variables.longSpan) EQ 0>
	<cfset variables.longSpan = "any">
</cfif>
<cfif len(variables.letter) NEQ 1>
	<cfset variables.letter = "">
</cfif>
<cfset variables.name = trim(variables.name)>
<cfset variables.PAGE_SIZE = 25>
<cfset variables.BAD_DUPLICATE = "bad duplicate of">
<!--- scoring: see the explanation shown on the page, which must be kept in step with these values --->
<cfset variables.LIKELY_SCORE = 5>
<cfset variables.POSSIBLE_SCORE = 2>
<cfset variables.THIN_USES = 5>
<cfset variables.NEAR_YEARS = 10>
<cfset variables.FAR_YEARS = 50>
<!--- a collecting event whose date range is this many years or less is weaker evidence than one known to a year, but still evidence --->
<cfset variables.NARROW_RANGE_YEARS = 10>
<!--- an agent whose dated collecting spans more than this many years is probably more than one person --->
<cfset variables.LONG_SPAN_YEARS = 80>
<!--- written into agent remarks by recordNotSameAgent in /agents/component/functions.cfc, as
	[not the same agent as person 'J. D. Smith' (Agent ID: 51120)] --->
<cfset variables.NOT_SAME_MARKER = "[not the same agent as ">
<cfset variables.AGENT_ID_MARKER = "(Agent ID: ">

<cfset pageTitle = "Duplicate Agents">
<cfinclude template="/shared/_header.cfm">
<cfset variables.canFlag = false>
<cfif isDefined("session.roles") AND listFindNoCase(session.roles, "manage_agents")>
	<cfset variables.canFlag = true>
</cfif>
<cfquery name="ctagent_type" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="ctagent_type_result">
	SELECT agent_type
	FROM ctagent_type
	ORDER BY agent_type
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
				<h1 class="h2">Duplicate Agents</h1>
				<p>
					Find pairs of agents that may be the same person or organization. Not every pair is a duplicate:
					two different people can share a name. Compare the names, dates and uses shown for each agent,
					and open the agent's page when in doubt. When two agents are the same, mark the one with less
					information and fewer uses as a bad duplicate of the other: the merge is then scheduled, and can be put on hold in
					<a href="/Admin/agentMergeReview.cfm">Review Pending Duplicate Agent Merges</a>.
					When two agents are different, record that with the Not the Same Agent button, which adds your reasons to the
					internal remarks of both agents; the pair is then no longer listed as a possible duplicate.
				</p>
				<p>
					Each pair is listed once. An agent that shares a name with several others appears in a pair with each of them.
					Agents already marked as a bad duplicate of another agent are left out.
				</p>
				<details class="mb-2">
					<summary>How pairs are scored</summary>
					<p class="mb-1">
						Active years are the years of the specimens an agent collected or prepared, counting only collecting events known to a year
						(began and ended in the same year), and the years of the identifications they made.
						Many collecting events are known only to a range of dates, often with a placeholder beginning, such as 1700, and an end that
						may be the date the specimen was cataloged or entered. The end of a range is still a firm upper bound, as the specimen was
						collected no later than that; the beginning of a broad range says nothing.
						An agent whose dated collecting spans more than #variables.LONG_SPAN_YEARS# years is marked as probably more than one person.
						Points for being the same agent:
					</p>
					<ul class="mb-1">
						<li>
							Active years overlap: 3; or are within #variables.NEAR_YEARS# years of each other: 2; or, failing these, overlap or are within
							#variables.NEAR_YEARS# years when collecting events with date ranges of #variables.NARROW_RANGE_YEARS# years or less are included: 1.
							Not counted when either agent's dated collecting spans more than #variables.LONG_SPAN_YEARS# years.
						</li>
						<li>Both collected or prepared for the same collection: 2.</li>
						<li>One agent is unvetted, has no GUID, and has #variables.THIN_USES# or fewer specimens and identifications: 2.</li>
						<li>The two share more than one name: 1 for each further name, up to 2.</li>
						<li>Both agents are vetted: minus 3.</li>
					</ul>
					<p class="mb-1">
						Likely duplicates score #variables.LIKELY_SCORE# or more, possible duplicates #variables.POSSIBLE_SCORE# to #variables.LIKELY_SCORE - 1#.
						Evidence that the two are different agents: their recorded birth or death dates differ, they have different GUIDs of the same type,
						both are collectors of the same specimen, one agent's earliest dated activity (known to a year, or the beginning of a range of
						#variables.NARROW_RANGE_YEARS# years or less) is more than #variables.FAR_YEARS# years after the end of the other agent's latest date range or identification,
						or they have been recorded in their remarks as not the same agent.
					</p>
				</details>
				<form name="dupAgentForm" id="dupAgentForm" method="get" action="/info/dupAgent.cfm" class="border rounded bg-light p-2 mb-3">
					<fieldset>
						<legend class="h6">Find agents that</legend>
						<cfset variables.checkedFullDup = "">
						<cfset variables.checkedShareFL = "">
						<cfset variables.checkedShareInitial = "">
						<cfif variables.action EQ "shareFL">
							<cfset variables.checkedShareFL = "checked">
						<cfelseif variables.action EQ "shareInitial">
							<cfset variables.checkedShareInitial = "checked">
						<cfelse>
							<cfset variables.checkedFullDup = "checked">
						</cfif>
						<div class="form-check">
							<input class="form-check-input" type="radio" name="action" id="action_fullDup" value="fullDup" #variables.checkedFullDup#>
							<label class="form-check-label" for="action_fullDup">share a name (any name of any type, exactly)</label>
						</div>
						<div class="form-check">
							<input class="form-check-input" type="radio" name="action" id="action_shareFL" value="shareFL" #variables.checkedShareFL#>
							<label class="form-check-label" for="action_shareFL">are people with the same first and last name (ignoring case)</label>
						</div>
						<div class="form-check">
							<input class="form-check-input" type="radio" name="action" id="action_shareInitial" value="shareInitial" #variables.checkedShareInitial#>
							<label class="form-check-label" for="action_shareInitial">are people with the same last name and first initial (ignoring case)</label>
						</div>
					</fieldset>
					<div class="form-row mt-2">
						<div class="col-12 col-md-6 col-lg-4">
							<label for="name" class="data-entry-label">Name contains</label>
							<input type="text" name="name" id="name" class="data-entry-input" value="#encodeForHtml(variables.name)#" aria-describedby="nameHelp">
							<small id="nameHelp" class="text-muted">the shared name, or the last name of people</small>
						</div>
						<div class="col-12 col-md-6 col-lg-4">
							<label for="agent_type" class="data-entry-label">Both agents of type</label>
							<select name="agent_type" id="agent_type" class="data-entry-select">
								<option value="">any type</option>
								<cfloop query="ctagent_type">
									<cfset variables.selected = "">
									<cfif ctagent_type.agent_type EQ variables.agent_type>
										<cfset variables.selected = "selected">
									</cfif>
									<option value="#encodeForHtml(ctagent_type.agent_type)#" #variables.selected#>#encodeForHtml(ctagent_type.agent_type)#</option>
								</cfloop>
							</select>
						</div>
						<div class="col-12 col-md-6 col-lg-4">
							<label for="collection_id" class="data-entry-label">One of them collected or prepared for</label>
							<select name="collection_id" id="collection_id" class="data-entry-select">
								<option value="">any collection, or none</option>
								<cfloop query="ctcollection">
									<cfset variables.selected = "">
									<cfif ctcollection.collection_id EQ variables.collection_id>
										<cfset variables.selected = "selected">
									</cfif>
									<option value="#ctcollection.collection_id#" #variables.selected#>#encodeForHtml(ctcollection.collection)#</option>
								</cfloop>
							</select>
						</div>
						<div class="col-12 col-md-6 col-lg-4">
							<label for="vetted" class="data-entry-label">Vetted</label>
							<select name="vetted" id="vetted" class="data-entry-select">
								<cfloop list="#variables.VETTED_CHOICES#" index="variables.oneChoice">
									<cfset variables.choiceLabel = "any">
									<cfif variables.oneChoice EQ "both">
										<cfset variables.choiceLabel = "both">
									<cfelseif variables.oneChoice EQ "one">
										<cfset variables.choiceLabel = "one vetted, the other not">
									<cfelseif variables.oneChoice EQ "notBoth">
										<cfset variables.choiceLabel = "not both (at least one unvetted)">
									<cfelseif variables.oneChoice EQ "neither">
										<cfset variables.choiceLabel = "neither">
									</cfif>
									<cfset variables.selected = "">
									<cfif variables.oneChoice EQ variables.vetted>
										<cfset variables.selected = "selected">
									</cfif>
									<option value="#variables.oneChoice#" #variables.selected#>#variables.choiceLabel#</option>
								</cfloop>
							</select>
						</div>
						<div class="col-12 col-md-6 col-lg-4">
							<label for="longSpan" class="data-entry-label">Dated collecting spans more than #variables.LONG_SPAN_YEARS# years</label>
							<select name="longSpan" id="longSpan" class="data-entry-select">
								<cfloop list="#variables.LONG_SPAN_CHOICES#" index="variables.oneChoice">
									<cfset variables.choiceLabel = "any">
									<cfif variables.oneChoice EQ "either">
										<cfset variables.choiceLabel = "for at least one of the pair">
									<cfelseif variables.oneChoice EQ "neither">
										<cfset variables.choiceLabel = "for neither of the pair">
									</cfif>
									<cfset variables.selected = "">
									<cfif variables.oneChoice EQ variables.longSpan>
										<cfset variables.selected = "selected">
									</cfif>
									<option value="#variables.oneChoice#" #variables.selected#>#variables.choiceLabel#</option>
								</cfloop>
							</select>
						</div>
						<div class="col-12 col-md-6 col-lg-4">
							<label for="sort" class="data-entry-label">Order</label>
							<cfset variables.selectedSortScore = "">
							<cfset variables.selectedSortName = "">
							<cfif variables.sort EQ "name">
								<cfset variables.selectedSortName = "selected">
							<cfelse>
								<cfset variables.selectedSortScore = "selected">
							</cfif>
							<select name="sort" id="sort" class="data-entry-select">
								<option value="score" #variables.selectedSortScore#>most likely duplicates first</option>
								<option value="name" #variables.selectedSortName#>by name</option>
							</select>
						</div>
						<div class="col-12 col-md-6 col-lg-4">
							<label for="band" class="data-entry-label">Likelihood</label>
							<select name="band" id="band" class="data-entry-select">
								<option value="">any</option>
								<cfloop list="#variables.BANDS#" index="variables.oneBand">
									<cfset variables.selected = "">
									<cfif variables.oneBand EQ variables.band>
										<cfset variables.selected = "selected">
									</cfif>
									<option value="#variables.oneBand#" #variables.selected#>#variables.oneBand#</option>
								</cfloop>
							</select>
						</div>
						<div class="col-12 col-md-6 col-lg-4">
							<label for="score" class="data-entry-label">Score</label>
							<div class="input-group">
								<cfset variables.selectedAtLeast = "selected">
								<cfset variables.selectedExact = "">
								<cfif variables.scoreMode EQ "exact">
									<cfset variables.selectedAtLeast = "">
									<cfset variables.selectedExact = "selected">
								</cfif>
								<select name="scoreMode" id="scoreMode" class="data-entry-select w-50" aria-label="Score comparison">
									<option value="atLeast" #variables.selectedAtLeast#>this score or better</option>
									<option value="exact" #variables.selectedExact#>exactly this score</option>
								</select>
								<input type="number" name="score" id="score" class="data-entry-input w-50" step="1" value="#encodeForHtml(variables.score)#">
							</div>
						</div>
					</div>
					<cfset variables.checkedHideRelated = "">
					<cfif variables.hideRelated EQ "true">
						<cfset variables.checkedHideRelated = "checked">
					</cfif>
					<cfset variables.checkedHideDistinct = "">
					<cfif variables.hideDistinct EQ "true">
						<cfset variables.checkedHideDistinct = "checked">
					</cfif>
					<!--- the hidden fields send false when a box is cleared, as an unchecked box sends nothing --->
					<input type="hidden" name="hideRelated" value="false">
					<input type="hidden" name="hideDistinct" value="false">
					<div class="form-check mt-2">
						<input class="form-check-input" type="checkbox" name="hideRelated" id="hideRelated" value="true" #variables.checkedHideRelated#>
						<label class="form-check-label" for="hideRelated">Hide pairs that already have a relationship to each other</label>
					</div>
					<div class="form-check">
						<input class="form-check-input" type="checkbox" name="hideDistinct" id="hideDistinct" value="true" #variables.checkedHideDistinct#>
						<label class="form-check-label" for="hideDistinct">Hide pairs with evidence that they are different agents</label>
					</div>
					<div class="mt-2">
						<input type="submit" class="btn btn-xs btn-primary" value="Find Pairs">
						<a href="/info/dupAgent.cfm" class="btn btn-xs btn-warning">New Search</a>
					</div>
				</form>
			</div>
		</section>

		<cfif variables.action NEQ "entryPoint">
			<cfset variables.namePattern = "%#ucase(variables.name)#%">
			<!--- Every candidate pair (id1 < id2, so each pair once) with the evidence for and against it being one agent.
				All pairs are returned, as short rows, so that the facets can be counted and the pairs paged here;
				the details are looked up below for the pairs on the page only. --->
			<cfquery name="pairs" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="pairs_result">
				WITH candidates AS (
					<cfif variables.action EQ "fullDup">
						SELECT /*+ MATERIALIZE */
							a.agent_id id1,
							b.agent_id id2,
							MIN(a.agent_name) shared_name,
							COUNT(*) shared_name_count,
							upper(MIN(a.agent_name)) sort_key
						FROM
							agent_name a
							JOIN agent_name b ON a.agent_name = b.agent_name AND a.agent_id < b.agent_id
						<cfif len(variables.name) GT 0>
							WHERE upper(a.agent_name) LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.namePattern#">
						</cfif>
						GROUP BY a.agent_id, b.agent_id
					<cfelse>
						SELECT /*+ MATERIALIZE */
							a.person_id id1,
							b.person_id id2,
							MIN(a.first_name || ' ' || a.last_name || ' / ' || b.first_name || ' ' || b.last_name) shared_name,
							COUNT(*) shared_name_count,
							upper(MIN(a.last_name || ' ' || a.first_name)) sort_key
						FROM
							person a
							<cfif variables.action EQ "shareFL">
								JOIN person b ON upper(a.first_name) = upper(b.first_name)
									AND upper(a.last_name) = upper(b.last_name)
									AND a.person_id < b.person_id
							<cfelse>
								JOIN person b ON upper(substr(a.first_name,1,1)) = upper(substr(b.first_name,1,1))
									AND upper(a.last_name) = upper(b.last_name)
									AND a.person_id < b.person_id
							</cfif>
						<cfif len(variables.name) GT 0>
							WHERE upper(a.last_name) LIKE <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.namePattern#">
						</cfif>
						GROUP BY a.person_id, b.person_id
					</cfif>
				),
				pair_agents AS (
					SELECT /*+ MATERIALIZE */ id1 agent_id FROM candidates
					UNION
					SELECT id2 FROM candidates
				),
				<!--- dated_first and dated_last include short date ranges; latest_year is the end of the agent's latest range or identification --->
				activity AS (
					SELECT /*+ MATERIALIZE */
						activity_years.*,
						least(nvl(first_year, range_first_year), nvl(range_first_year, first_year)) dated_first_year,
						greatest(nvl(last_year, range_last_year), nvl(range_last_year, last_year)) dated_last_year
					FROM (
						SELECT
							agent_id,
							MIN(first_year) first_year,
							MAX(last_year) last_year,
							MIN(collecting_first_year) collecting_first_year,
							MAX(collecting_last_year) collecting_last_year,
							MIN(range_first_year) range_first_year,
							MAX(range_last_year) range_last_year,
							MAX(latest_year) latest_year,
							SUM(ct) uses
						FROM (
							<!--- first and last years count only events known to a year, as a broad range may begin with a placeholder such as 1700; short ranges, and the end of any range as an upper bound, are kept separately --->
							SELECT
								collector.agent_id,
								MIN(CASE WHEN regexp_like(collecting_event.began_date, '^[0-9]{4}') AND substr(collecting_event.began_date,1,4) = substr(collecting_event.ended_date,1,4)
									THEN to_number(substr(collecting_event.began_date,1,4)) END) first_year,
								MAX(CASE WHEN regexp_like(collecting_event.began_date, '^[0-9]{4}') AND substr(collecting_event.began_date,1,4) = substr(collecting_event.ended_date,1,4)
									THEN to_number(substr(collecting_event.began_date,1,4)) END) last_year,
								MIN(CASE WHEN regexp_like(collecting_event.began_date, '^[0-9]{4}') AND substr(collecting_event.began_date,1,4) = substr(collecting_event.ended_date,1,4)
									THEN to_number(substr(collecting_event.began_date,1,4)) END) collecting_first_year,
								MAX(CASE WHEN regexp_like(collecting_event.began_date, '^[0-9]{4}') AND substr(collecting_event.began_date,1,4) = substr(collecting_event.ended_date,1,4)
									THEN to_number(substr(collecting_event.began_date,1,4)) END) collecting_last_year,
								MIN(CASE WHEN regexp_like(collecting_event.began_date, '^[0-9]{4}') AND regexp_like(collecting_event.ended_date, '^[0-9]{4}') AND to_number(substr(collecting_event.ended_date,1,4)) - to_number(substr(collecting_event.began_date,1,4)) BETWEEN 1 AND <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.NARROW_RANGE_YEARS#">
									THEN to_number(substr(collecting_event.began_date,1,4)) END) range_first_year,
								MAX(CASE WHEN regexp_like(collecting_event.began_date, '^[0-9]{4}') AND regexp_like(collecting_event.ended_date, '^[0-9]{4}') AND to_number(substr(collecting_event.ended_date,1,4)) - to_number(substr(collecting_event.began_date,1,4)) BETWEEN 1 AND <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.NARROW_RANGE_YEARS#">
									THEN to_number(substr(collecting_event.ended_date,1,4)) END) range_last_year,
								MAX(CASE WHEN regexp_like(collecting_event.ended_date, '^[0-9]{4}') THEN to_number(substr(collecting_event.ended_date,1,4)) END) latest_year,
								COUNT(*) ct
							FROM
								collector
								JOIN cataloged_item ON collector.collection_object_id = cataloged_item.collection_object_id
								JOIN collecting_event ON cataloged_item.collecting_event_id = collecting_event.collecting_event_id
							WHERE
								collector.agent_id IN (SELECT agent_id FROM pair_agents)
							GROUP BY collector.agent_id
							UNION ALL
							SELECT
								identification_agent.agent_id,
								MIN(CASE WHEN regexp_like(identification.made_date, '^[0-9]{4}') THEN to_number(substr(identification.made_date,1,4)) END),
								MAX(CASE WHEN regexp_like(identification.made_date, '^[0-9]{4}') THEN to_number(substr(identification.made_date,1,4)) END),
								NULL,
								NULL,
								NULL,
								NULL,
								MAX(CASE WHEN regexp_like(identification.made_date, '^[0-9]{4}') THEN to_number(substr(identification.made_date,1,4)) END),
								COUNT(*)
							FROM
								identification_agent
								JOIN identification ON identification_agent.identification_id = identification.identification_id
							WHERE
								identification_agent.agent_id IN (SELECT agent_id FROM pair_agents)
							GROUP BY identification_agent.agent_id
						)
						GROUP BY agent_id
					) activity_years
				),
				agent_collections AS (
					SELECT /*+ MATERIALIZE */ DISTINCT collector.agent_id, cataloged_item.collection_id
					FROM
						collector
						JOIN cataloged_item ON collector.collection_object_id = cataloged_item.collection_object_id
					WHERE
						collector.agent_id IN (SELECT agent_id FROM pair_agents)
				),
				<!--- two agents listed as collectors of the same specimen are two people --->
				co_collectors AS (
					SELECT DISTINCT first_collector.agent_id agent1, second_collector.agent_id agent2
					FROM
						collector first_collector
						JOIN collector second_collector ON first_collector.collection_object_id = second_collector.collection_object_id
							AND first_collector.agent_id < second_collector.agent_id
					WHERE
						first_collector.collector_role = 'c'
						AND second_collector.collector_role = 'c'
						AND first_collector.agent_id IN (SELECT agent_id FROM pair_agents)
						AND second_collector.agent_id IN (SELECT agent_id FROM pair_agents)
				),
				evidence AS (
					SELECT
						candidates.id1,
						candidates.id2,
						candidates.shared_name,
						candidates.shared_name_count,
						candidates.sort_key,
						activity1.first_year first_year1,
						nvl(activity1.last_year, activity1.first_year) last_year1,
						nvl(activity1.uses, 0) uses1,
						activity2.first_year first_year2,
						nvl(activity2.last_year, activity2.first_year) last_year2,
						nvl(activity2.uses, 0) uses2,
						CASE WHEN activity1.collecting_last_year - activity1.collecting_first_year > <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.LONG_SPAN_YEARS#">
							THEN 1 ELSE 0 END long_span1,
						CASE WHEN activity2.collecting_last_year - activity2.collecting_first_year > <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.LONG_SPAN_YEARS#">
							THEN 1 ELSE 0 END long_span2,
						CASE WHEN (instr(agent1.agent_remarks, <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.NOT_SAME_MARKER#">) > 0
									AND instr(agent1.agent_remarks, <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.AGENT_ID_MARKER#"> || candidates.id2 || ')]') > 0)
								OR (instr(agent2.agent_remarks, <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.NOT_SAME_MARKER#">) > 0
									AND instr(agent2.agent_remarks, <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.AGENT_ID_MARKER#"> || candidates.id1 || ')]') > 0)
							THEN 1 ELSE 0 END recorded_different,
						CASE WHEN activity1.first_year IS NOT NULL AND activity2.first_year IS NOT NULL
							THEN greatest(activity1.first_year - nvl(activity2.last_year, activity2.first_year), activity2.first_year - nvl(activity1.last_year, activity1.first_year), 0)
						END year_gap,
						activity1.dated_first_year dated_first_year1,
						activity1.dated_last_year dated_last_year1,
						activity1.latest_year latest_year1,
						activity2.dated_first_year dated_first_year2,
						activity2.dated_last_year dated_last_year2,
						activity2.latest_year latest_year2,
						CASE WHEN activity1.dated_first_year IS NOT NULL AND activity2.dated_first_year IS NOT NULL
							THEN greatest(activity1.dated_first_year - activity2.dated_last_year, activity2.dated_first_year - activity1.dated_last_year, 0)
						END range_gap,
						activity1.dated_first_year - activity2.latest_year bound_gap1,
						activity2.dated_first_year - activity1.latest_year bound_gap2,
						CASE WHEN EXISTS (
							SELECT 1
							FROM agent_collections collections1
								JOIN agent_collections collections2 ON collections1.collection_id = collections2.collection_id
							WHERE collections1.agent_id = candidates.id1 AND collections2.agent_id = candidates.id2
						) THEN 1 ELSE 0 END same_collection,
						CASE WHEN nvl(agent1.edited, '0') <> '1' AND agent1.agentguid IS NULL AND nvl(activity1.uses, 0) <= <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.THIN_USES#">
							THEN 1 ELSE 0 END thin1,
						CASE WHEN nvl(agent2.edited, '0') <> '1' AND agent2.agentguid IS NULL AND nvl(activity2.uses, 0) <= <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.THIN_USES#">
							THEN 1 ELSE 0 END thin2,
						CASE WHEN nvl(agent1.edited, '0') = '1' AND nvl(agent2.edited, '0') = '1' THEN 1 ELSE 0 END both_vetted,
						<!--- dates are YYYY, YYYY-MM or YYYY-MM-DD, so compare only as far as the shorter one goes --->
						CASE WHEN (person1.birth_date IS NOT NULL AND person2.birth_date IS NOT NULL
								AND substr(person1.birth_date, 1, least(length(person1.birth_date), length(person2.birth_date)))
									<> substr(person2.birth_date, 1, least(length(person1.birth_date), length(person2.birth_date))))
							OR (person1.death_date IS NOT NULL AND person2.death_date IS NOT NULL
								AND substr(person1.death_date, 1, least(length(person1.death_date), length(person2.death_date)))
									<> substr(person2.death_date, 1, least(length(person1.death_date), length(person2.death_date))))
							THEN 1 ELSE 0 END date_conflict,
						<!--- an ORCID and a Wikidata id differ without being a conflict, so only GUIDs of the same type are compared --->
						CASE WHEN agent1.agentguid IS NOT NULL AND agent2.agentguid IS NOT NULL
								AND agent1.agentguid_guid_type = agent2.agentguid_guid_type AND agent1.agentguid <> agent2.agentguid
							THEN 1 ELSE 0 END guid_conflict,
						CASE WHEN co_collectors.agent1 IS NOT NULL THEN 1 ELSE 0 END co_collected
					FROM
						candidates
						JOIN agent agent1 ON candidates.id1 = agent1.agent_id
						JOIN agent agent2 ON candidates.id2 = agent2.agent_id
						LEFT JOIN person person1 ON candidates.id1 = person1.person_id
						LEFT JOIN person person2 ON candidates.id2 = person2.person_id
						LEFT JOIN activity activity1 ON candidates.id1 = activity1.agent_id
						LEFT JOIN activity activity2 ON candidates.id2 = activity2.agent_id
						LEFT JOIN co_collectors ON candidates.id1 = co_collectors.agent1 AND candidates.id2 = co_collectors.agent2
					WHERE
						NOT EXISTS (
							SELECT 1 FROM agent_relations bad_duplicate
							WHERE bad_duplicate.agent_relationship = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.BAD_DUPLICATE#">
								AND bad_duplicate.agent_id IN (candidates.id1, candidates.id2)
						)
						<cfif variables.hideRelated EQ "true">
							AND NOT EXISTS (
								SELECT 1 FROM agent_relations related
								WHERE
									(related.agent_id = candidates.id1 AND related.related_agent_id = candidates.id2)
									OR (related.agent_id = candidates.id2 AND related.related_agent_id = candidates.id1)
							)
						</cfif>
						<cfif len(variables.agent_type) GT 0>
							AND agent1.agent_type = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.agent_type#">
							AND agent2.agent_type = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.agent_type#">
						</cfif>
						<cfif variables.vetted EQ "both">
							AND nvl(agent1.edited, '0') = '1'
							AND nvl(agent2.edited, '0') = '1'
						<cfelseif variables.vetted EQ "one">
							AND (CASE WHEN nvl(agent1.edited, '0') = '1' THEN 1 ELSE 0 END) + (CASE WHEN nvl(agent2.edited, '0') = '1' THEN 1 ELSE 0 END) = 1
						<cfelseif variables.vetted EQ "notBoth">
							AND NOT (nvl(agent1.edited, '0') = '1' AND nvl(agent2.edited, '0') = '1')
						<cfelseif variables.vetted EQ "neither">
							AND nvl(agent1.edited, '0') <> '1'
							AND nvl(agent2.edited, '0') <> '1'
						</cfif>
						<cfif len(variables.collection_id) GT 0>
							AND EXISTS (
								SELECT 1 FROM agent_collections
								WHERE agent_collections.agent_id IN (candidates.id1, candidates.id2)
									AND agent_collections.collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.collection_id#">
							)
						</cfif>
						<cfif variables.longSpan EQ "either">
							AND (activity1.collecting_last_year - activity1.collecting_first_year > <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.LONG_SPAN_YEARS#">
								OR activity2.collecting_last_year - activity2.collecting_first_year > <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.LONG_SPAN_YEARS#">)
						<cfelseif variables.longSpan EQ "neither">
							AND NOT nvl(activity1.collecting_last_year - activity1.collecting_first_year, 0) > <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.LONG_SPAN_YEARS#">
							AND NOT nvl(activity2.collecting_last_year - activity2.collecting_first_year, 0) > <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.LONG_SPAN_YEARS#">
						</cfif>
				)
				SELECT *
				FROM (
					SELECT
						evidence.*,
						CASE WHEN long_span1 = 1 OR long_span2 = 1 THEN 0
							WHEN year_gap = 0 THEN 3
							WHEN year_gap <= <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.NEAR_YEARS#"> THEN 2
							WHEN range_gap <= <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.NEAR_YEARS#"> THEN 1
							ELSE 0 END
						+ 2 * same_collection
						+ CASE WHEN thin1 = 1 OR thin2 = 1 THEN 2 ELSE 0 END
						+ least(shared_name_count - 1, 2)
						- 3 * both_vetted score,
						CASE WHEN date_conflict = 1 OR guid_conflict = 1 OR co_collected = 1 OR recorded_different = 1
							OR bound_gap1 > <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.FAR_YEARS#">
							OR bound_gap2 > <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.FAR_YEARS#">
							THEN 1 ELSE 0 END distinct_evidence
					FROM evidence
				)
				WHERE
					1 = 1
					<cfif variables.hideDistinct EQ "true">
						AND distinct_evidence = 0
					</cfif>
					<cfif len(variables.score) GT 0>
						<cfif variables.scoreMode EQ "exact">
							AND score = <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.score#">
						<cfelse>
							AND score >= <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.score#">
						</cfif>
					</cfif>
				ORDER BY
					<cfif variables.sort EQ "score">score DESC,</cfif>
					sort_key, id1, id2
			</cfquery>

			<!--- facets: each counts the pairs that pass the other facet's choice --->
			<cfset variables.bandCounts = { likely = 0, possible = 0, unlikely = 0 }>
			<cfset variables.bandTotal = 0>
			<cfset variables.letterCounts = structNew()>
			<cfset variables.letterTotal = 0>
			<cfset variables.pairRows = arrayNew(1)>
			<cfset variables.pairBands = arrayNew(1)>
			<cfloop query="pairs">
				<cfset variables.rowBand = "unlikely">
				<cfif pairs.score GTE variables.LIKELY_SCORE>
					<cfset variables.rowBand = "likely">
				<cfelseif pairs.score GTE variables.POSSIBLE_SCORE>
					<cfset variables.rowBand = "possible">
				</cfif>
				<cfset arrayAppend(variables.pairBands, variables.rowBand)>
				<cfset variables.rowLetter = left(pairs.sort_key, 1)>
				<cfif len(variables.rowLetter) EQ 0>
					<cfset variables.rowLetter = "?">
				</cfif>
				<cfset variables.letterMatches = true>
				<cfif len(variables.letter) GT 0 AND variables.rowLetter NEQ variables.letter>
					<cfset variables.letterMatches = false>
				</cfif>
				<cfset variables.bandMatches = true>
				<cfif len(variables.band) GT 0 AND variables.rowBand NEQ variables.band>
					<cfset variables.bandMatches = false>
				</cfif>
				<cfif variables.letterMatches>
					<cfset variables.bandCounts[variables.rowBand] = variables.bandCounts[variables.rowBand] + 1>
					<cfset variables.bandTotal = variables.bandTotal + 1>
				</cfif>
				<cfif variables.bandMatches>
					<cfif NOT structKeyExists(variables.letterCounts, variables.rowLetter)>
						<cfset variables.letterCounts[variables.rowLetter] = 0>
					</cfif>
					<cfset variables.letterCounts[variables.rowLetter] = variables.letterCounts[variables.rowLetter] + 1>
					<cfset variables.letterTotal = variables.letterTotal + 1>
				</cfif>
				<cfif variables.letterMatches AND variables.bandMatches>
					<cfset arrayAppend(variables.pairRows, pairs.currentRow)>
				</cfif>
			</cfloop>
			<cfset variables.letters = structKeyArray(variables.letterCounts)>
			<cfset arraySort(variables.letters, "textnocase")>
			<cfset variables.totalPairs = arrayLen(variables.pairRows)>
			<cfset variables.pageCount = ceiling(variables.totalPairs / variables.PAGE_SIZE)>
			<cfif variables.pageCount GT 0 AND variables.page GT variables.pageCount>
				<cfset variables.page = variables.pageCount>
			</cfif>
			<cfset variables.startRow = ((variables.page - 1) * variables.PAGE_SIZE) + 1>
			<cfset variables.endRow = min(variables.page * variables.PAGE_SIZE, variables.totalPairs)>

			<!--- every agent on this page, for the detail queries below, which run once for the page rather than once per agent --->
			<cfset variables.pageAgentIds = "">
			<cfloop from="#variables.startRow#" to="#variables.endRow#" index="variables.i">
				<cfset variables.row = variables.pairRows[variables.i]>
				<cfif listFind(variables.pageAgentIds, pairs.id1[variables.row]) EQ 0>
					<cfset variables.pageAgentIds = listAppend(variables.pageAgentIds, pairs.id1[variables.row])>
				</cfif>
				<cfif listFind(variables.pageAgentIds, pairs.id2[variables.row]) EQ 0>
					<cfset variables.pageAgentIds = listAppend(variables.pageAgentIds, pairs.id2[variables.row])>
				</cfif>
			</cfloop>
			<cfset variables.agentInfo = structNew()>
			<cfset variables.agentNames = structNew()>
			<cfset variables.agentUses = structNew()>
			<cfset variables.agentCollecting = structNew()>
			<cfset variables.agentSpan = structNew()>
			<cfset variables.pairRelations = structNew()>
			<cfif len(variables.pageAgentIds) GT 0>
				<cfloop list="#variables.pageAgentIds#" index="variables.oneAgentId">
					<cfset variables.agentNames[variables.oneAgentId] = arrayNew(1)>
					<cfset variables.agentUses[variables.oneAgentId] = arrayNew(1)>
					<cfset variables.agentCollecting[variables.oneAgentId] = arrayNew(1)>
					<cfset variables.agentSpan[variables.oneAgentId] = { first = "", last = "" }>
				</cfloop>
				<cfquery name="agentDetails" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="agentDetails_result">
					SELECT
						agent.agent_id,
						agent.agent_type,
						agent.edited,
						agent.agentguid,
						agent.agentguid_guid_type,
						agent.agent_remarks,
						preferred.agent_name preferred_name,
						person.birth_date,
						person.death_date,
						bad_dup_of.related_agent_id bad_duplicate_of
					FROM
						agent
						JOIN agent_name preferred ON agent.preferred_agent_name_id = preferred.agent_name_id
						LEFT JOIN person ON agent.agent_id = person.person_id
						LEFT JOIN agent_relations bad_dup_of ON agent.agent_id = bad_dup_of.agent_id
							AND bad_dup_of.agent_relationship = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.BAD_DUPLICATE#">
					WHERE
						agent.agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
				</cfquery>
				<cfloop query="agentDetails">
					<!--- remarks are saved as HTML by the rich text editor on the agent edit page; show them here as plain text --->
					<cfset variables.remarksText = reReplace(agentDetails.agent_remarks, "<[^>]*>", " ", "all")>
					<cfset variables.remarksText = trim(reReplace(decodeForHtml(variables.remarksText), "\s+", " ", "all"))>
					<cfset variables.agentInfo[agentDetails.agent_id] = {
						agent_type = agentDetails.agent_type,
						edited = agentDetails.edited,
						agentguid = agentDetails.agentguid,
						agentguid_guid_type = agentDetails.agentguid_guid_type,
						agent_remarks = variables.remarksText,
						preferred_name = agentDetails.preferred_name,
						birth_date = agentDetails.birth_date,
						death_date = agentDetails.death_date,
						bad_duplicate_of = agentDetails.bad_duplicate_of
					}>
				</cfloop>
				<cfquery name="otherNames" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="otherNames_result">
					SELECT
						agent_name.agent_id,
						agent_name.agent_name,
						agent_name.agent_name_type
					FROM
						agent_name
						JOIN agent ON agent_name.agent_id = agent.agent_id
					WHERE
						agent_name.agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						AND agent_name.agent_name_id <> agent.preferred_agent_name_id
					ORDER BY
						agent_name.agent_id, agent_name.agent_name_type, agent_name.agent_name
				</cfquery>
				<cfloop query="otherNames">
					<cfset arrayAppend(variables.agentNames[otherNames.agent_id], "#otherNames.agent_name# (#otherNames.agent_name_type#)")>
				</cfloop>
				<cfquery name="collecting" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="collecting_result">
					SELECT
						collector.agent_id,
						collector.collector_role,
						collection.collection,
						count(*) ct,
						min(CASE WHEN regexp_like(collecting_event.began_date, '^[0-9]{4}') AND substr(collecting_event.began_date,1,4) = substr(collecting_event.ended_date,1,4)
							THEN to_number(substr(collecting_event.began_date,1,4)) END) first_year,
						max(CASE WHEN regexp_like(collecting_event.began_date, '^[0-9]{4}') AND substr(collecting_event.began_date,1,4) = substr(collecting_event.ended_date,1,4)
							THEN to_number(substr(collecting_event.began_date,1,4)) END) last_year,
						sum(CASE WHEN NOT regexp_like(nvl(collecting_event.began_date, '-'), '^[0-9]{4}') AND NOT regexp_like(nvl(collecting_event.ended_date, '-'), '^[0-9]{4}')
							THEN 1 ELSE 0 END) undated_ct
					FROM
						collector
						JOIN cataloged_item ON collector.collection_object_id = cataloged_item.collection_object_id
						JOIN collection ON cataloged_item.collection_id = collection.collection_id
						JOIN collecting_event ON cataloged_item.collecting_event_id = collecting_event.collecting_event_id
					WHERE
						collector.agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
					GROUP BY
						collector.agent_id, collector.collector_role, collection.collection
					ORDER BY
						collector.agent_id, collector.collector_role, collection.collection
				</cfquery>
				<!--- the date ranges of collecting events not known to a year, with a year at either end, most used first --->
				<cfquery name="collectingRanges" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="collectingRanges_result">
					SELECT agent_id, collector_role, collection, began_year, ended_year, count(*) ct
					FROM (
						SELECT
							collector.agent_id,
							collector.collector_role,
							collection.collection,
							CASE WHEN regexp_like(collecting_event.began_date, '^[0-9]{4}') THEN to_number(substr(collecting_event.began_date,1,4)) END began_year,
							CASE WHEN regexp_like(collecting_event.ended_date, '^[0-9]{4}') THEN to_number(substr(collecting_event.ended_date,1,4)) END ended_year
						FROM
							collector
							JOIN cataloged_item ON collector.collection_object_id = cataloged_item.collection_object_id
							JOIN collection ON cataloged_item.collection_id = collection.collection_id
							JOIN collecting_event ON cataloged_item.collecting_event_id = collecting_event.collecting_event_id
						WHERE
							collector.agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
					)
					WHERE
						(began_year IS NOT NULL OR ended_year IS NOT NULL)
						AND (began_year IS NULL OR ended_year IS NULL OR began_year <> ended_year)
					GROUP BY
						agent_id, collector_role, collection, began_year, ended_year
					ORDER BY
						agent_id, collector_role, collection, count(*) DESC, ended_year
				</cfquery>
				<cfset variables.MAX_RANGES_SHOWN = 5>
				<cfset variables.rangesByCollection = structNew()>
				<cfloop query="collectingRanges">
					<cfset variables.rangeKey = "#collectingRanges.agent_id#|#collectingRanges.collector_role#|#collectingRanges.collection#">
					<cfif NOT structKeyExists(variables.rangesByCollection, variables.rangeKey)>
						<cfset variables.rangesByCollection[variables.rangeKey] = arrayNew(1)>
					</cfif>
					<cfset variables.rangeBegan = collectingRanges.began_year>
					<cfif len(variables.rangeBegan) EQ 0>
						<cfset variables.rangeBegan = "?">
					</cfif>
					<cfset variables.rangeEnded = collectingRanges.ended_year>
					<cfif len(variables.rangeEnded) EQ 0>
						<cfset variables.rangeEnded = "?">
					</cfif>
					<cfset arrayAppend(variables.rangesByCollection[variables.rangeKey], "#variables.rangeBegan##chr(8211)##variables.rangeEnded# (#collectingRanges.ct#)")>
				</cfloop>
				<cfloop query="collecting">
					<!--- dates known to a year, then date ranges, then undated, kept apart as they are evidence of different strength --->
					<cfset variables.dateParts = arrayNew(1)>
					<cfset variables.yearRange = "">
					<cfif len(collecting.first_year) GT 0>
						<cfset variables.yearRange = collecting.first_year>
						<cfif collecting.last_year NEQ collecting.first_year>
							<cfset variables.yearRange = "#collecting.first_year##chr(8211)##collecting.last_year#">
						</cfif>
						<cfset variables.span = variables.agentSpan[collecting.agent_id]>
						<cfif len(variables.span.first) EQ 0 OR collecting.first_year LT variables.span.first>
							<cfset variables.span.first = collecting.first_year>
						</cfif>
						<cfif len(variables.span.last) EQ 0 OR collecting.last_year GT variables.span.last>
							<cfset variables.span.last = collecting.last_year>
						</cfif>
					</cfif>
					<cfif len(variables.yearRange) GT 0>
						<cfset arrayAppend(variables.dateParts, "known to a year: #variables.yearRange#")>
					</cfif>
					<cfset variables.rangeKey = "#collecting.agent_id#|#collecting.collector_role#|#collecting.collection#">
					<cfif structKeyExists(variables.rangesByCollection, variables.rangeKey)>
						<cfset variables.ranges = variables.rangesByCollection[variables.rangeKey]>
						<cfset variables.rangesText = "">
						<cfloop from="1" to="#min(arrayLen(variables.ranges), variables.MAX_RANGES_SHOWN)#" index="variables.i">
							<cfset variables.rangesText = listAppend(variables.rangesText, variables.ranges[variables.i], chr(31))>
						</cfloop>
						<cfset variables.rangesText = replace(variables.rangesText, chr(31), ", ", "all")>
						<cfif arrayLen(variables.ranges) GT variables.MAX_RANGES_SHOWN>
							<cfset variables.rangesText = "#variables.rangesText#, and #arrayLen(variables.ranges) - variables.MAX_RANGES_SHOWN# more">
						</cfif>
						<cfset arrayAppend(variables.dateParts, "date ranges: #variables.rangesText#")>
					</cfif>
					<cfif collecting.undated_ct GT 0>
						<cfset arrayAppend(variables.dateParts, "undated: #collecting.undated_ct#")>
					</cfif>
					<cfset variables.yearRange = arrayToList(variables.dateParts, "; ")>
					<cfset arrayAppend(variables.agentCollecting[collecting.agent_id], {
						role = collecting.collector_role,
						collection = collecting.collection,
						ct = collecting.ct,
						years = variables.yearRange
					})>
				</cfloop>
				<!--- uam_god, as before this page was redesigned: these are counts only, over tables (addresses,
					permits, shipments) that a manage_agents user may not be able to read directly. --->
				<cfquery name="uses" datasource="uam_god" result="uses_result">
					SELECT agent_id, use_order, use_label, sum(ct) ct
					FROM (
						SELECT identification_agent.agent_id, 1 use_order, 'Identifications' use_label, count(*) ct
						FROM identification_agent
						WHERE identification_agent.agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY identification_agent.agent_id
						UNION ALL
						SELECT trans_agent.agent_id, 2, 'Transactions', count(DISTINCT trans_agent.transaction_id)
						FROM trans_agent
						WHERE trans_agent.agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY trans_agent.agent_id
						UNION ALL
						SELECT agent_name.agent_id, 3, 'Publications (author or editor)', count(*)
						FROM publication_author_name
							JOIN agent_name ON publication_author_name.agent_name_id = agent_name.agent_name_id
						WHERE agent_name.agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY agent_name.agent_id
						UNION ALL
						SELECT agent_name.agent_id, 4, 'Projects', count(*)
						FROM project_agent
							JOIN agent_name ON project_agent.agent_name_id = agent_name.agent_name_id
						WHERE agent_name.agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY agent_name.agent_id
						UNION ALL
						SELECT media_relations.related_primary_key, 5, 'Media', count(*)
						FROM media_relations
						WHERE media_relations.media_relationship LIKE '% agent'
							AND media_relations.related_primary_key IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY media_relations.related_primary_key
						UNION ALL
						SELECT permit_agent.agent_id, 6, 'Permits', count(*)
						FROM (
							SELECT issued_by_agent_id agent_id FROM permit
							WHERE issued_by_agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
							UNION ALL
							SELECT issued_to_agent_id FROM permit
							WHERE issued_to_agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
							UNION ALL
							SELECT contact_agent_id FROM permit
							WHERE contact_agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						) permit_agent
						GROUP BY permit_agent.agent_id
						UNION ALL
						SELECT shipment.packed_by_agent_id, 7, 'Shipments packed', count(*)
						FROM shipment
						WHERE shipment.packed_by_agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY shipment.packed_by_agent_id
						UNION ALL
						SELECT addr.agent_id, 8, 'Shipments to or from an address', count(*)
						FROM shipment
							JOIN addr ON shipment.shipped_to_addr_id = addr.addr_id OR shipment.shipped_from_addr_id = addr.addr_id
						WHERE addr.agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY addr.agent_id
						UNION ALL
						SELECT addr.agent_id, 9, 'Addresses', count(*)
						FROM addr
						WHERE addr.agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY addr.agent_id
						UNION ALL
						SELECT electronic_address.agent_id, 10, 'Phone numbers and email addresses', count(*)
						FROM electronic_address
						WHERE electronic_address.agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY electronic_address.agent_id
						UNION ALL
						SELECT lat_long.determined_by_agent_id, 11, 'Georeferences determined', count(*)
						FROM lat_long
						WHERE lat_long.determined_by_agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY lat_long.determined_by_agent_id
						UNION ALL
						SELECT encumbrance.encumbering_agent_id, 12, 'Encumbrances', count(*)
						FROM encumbrance
						WHERE encumbrance.encumbering_agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY encumbrance.encumbering_agent_id
						UNION ALL
						SELECT group_member.member_agent_id, 13, 'Member of groups', count(*)
						FROM group_member
						WHERE group_member.member_agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY group_member.member_agent_id
						UNION ALL
						SELECT underscore_collection_agent.agent_id, 14, 'Named groups', count(*)
						FROM underscore_collection_agent
						WHERE underscore_collection_agent.agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						GROUP BY underscore_collection_agent.agent_id
						UNION ALL
						SELECT related.agent_id, 15, 'Other relationships', count(*)
						FROM (
							SELECT agent_id, agent_relationship FROM agent_relations
							WHERE agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
							UNION ALL
							SELECT related_agent_id, agent_relationship FROM agent_relations
							WHERE related_agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						) related
						WHERE related.agent_relationship <> <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.BAD_DUPLICATE#">
						GROUP BY related.agent_id
					)
					GROUP BY agent_id, use_order, use_label
					ORDER BY agent_id, use_order
				</cfquery>
				<cfloop query="uses">
					<cfset arrayAppend(variables.agentUses[uses.agent_id], "#uses.use_label#: #uses.ct#")>
				</cfloop>
				<cfquery name="relationsBetween" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="relationsBetween_result">
					SELECT agent_id, related_agent_id, agent_relationship
					FROM agent_relations
					WHERE
						agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
						AND related_agent_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.pageAgentIds#" list="yes">)
				</cfquery>
				<cfloop query="relationsBetween">
					<cfset variables.pairKey = "#min(relationsBetween.agent_id, relationsBetween.related_agent_id)#_#max(relationsBetween.agent_id, relationsBetween.related_agent_id)#">
					<cfif NOT structKeyExists(variables.pairRelations, variables.pairKey)>
						<cfset variables.pairRelations[variables.pairKey] = arrayNew(1)>
					</cfif>
					<cfset arrayAppend(variables.pairRelations[variables.pairKey], "#relationsBetween.agent_id# #relationsBetween.agent_relationship# #relationsBetween.related_agent_id#")>
				</cfloop>
			</cfif>

			<cfset variables.modeDescription = "Agents that share a name">
			<cfif variables.action EQ "shareFL">
				<cfset variables.modeDescription = "People with the same first and last name">
			<cfelseif variables.action EQ "shareInitial">
				<cfset variables.modeDescription = "People with the same last name and first initial">
			</cfif>
			<cfset variables.searchBase = "/info/dupAgent.cfm?action=#encodeForUrl(variables.action)#&hideRelated=#encodeForUrl(variables.hideRelated)#&hideDistinct=#encodeForUrl(variables.hideDistinct)#&name=#encodeForUrl(variables.name)#&agent_type=#encodeForUrl(variables.agent_type)#&vetted=#encodeForUrl(variables.vetted)#&collection_id=#encodeForUrl(variables.collection_id)#&sort=#encodeForUrl(variables.sort)#&score=#encodeForUrl(variables.score)#&scoreMode=#encodeForUrl(variables.scoreMode)#&longSpan=#encodeForUrl(variables.longSpan)#">
			<cfset variables.pagingBase = "#variables.searchBase#&band=#encodeForUrl(variables.band)#&letter=#encodeForUrl(variables.letter)#">
			<section class="row" aria-labelledby="pairsHeading">
				<div class="col-12">
					<h2 class="h3" id="pairsHeading">
						#encodeForHtml(variables.modeDescription)#:
						<cfif variables.totalPairs EQ 0>
							no pairs found
						<cfelse>
							pairs #variables.startRow# to #variables.endRow# of #variables.totalPairs#
						</cfif>
					</h2>
					<p class="mb-1"><a href="#variables.pagingBase#">Link to this search</a></p>
					<cfif pairs.recordcount GT 0>
						<nav class="mb-1" aria-label="Likelihood of being duplicates">
							<span class="font-weight-bold">Likelihood:</span>
							<cfset variables.current = "">
							<cfif len(variables.band) EQ 0>
								<cfset variables.current = 'aria-current="true" class="font-weight-bold"'>
							</cfif>
							<a href="#variables.searchBase#&letter=#encodeForUrl(variables.letter)#" #variables.current#>all (#variables.bandTotal#)</a>
							<cfloop list="#variables.BANDS#" index="variables.oneBand">
								<cfset variables.current = "">
								<cfif variables.oneBand EQ variables.band>
									<cfset variables.current = 'aria-current="true" class="font-weight-bold"'>
								</cfif>
								&middot; <a href="#variables.searchBase#&band=#variables.oneBand#&letter=#encodeForUrl(variables.letter)#" #variables.current#>#variables.oneBand# (#variables.bandCounts[variables.oneBand]#)</a>
							</cfloop>
						</nav>
						<nav class="mb-2" aria-label="First letter of the name">
							<span class="font-weight-bold">Name starts with:</span>
							<cfset variables.current = "">
							<cfif len(variables.letter) EQ 0>
								<cfset variables.current = 'aria-current="true" class="font-weight-bold"'>
							</cfif>
							<a href="#variables.searchBase#&band=#encodeForUrl(variables.band)#" #variables.current#>any (#variables.letterTotal#)</a>
							<cfloop array="#variables.letters#" index="variables.oneLetter">
								<cfset variables.current = "">
								<cfif variables.oneLetter EQ variables.letter>
									<cfset variables.current = 'aria-current="true" class="font-weight-bold"'>
								</cfif>
								&middot; <a href="#variables.searchBase#&band=#encodeForUrl(variables.band)#&letter=#encodeForUrl(variables.oneLetter)#" #variables.current#>#encodeForHtml(variables.oneLetter)# (#variables.letterCounts[variables.oneLetter]#)</a>
							</cfloop>
						</nav>
					</cfif>
					<cfsavecontent variable="variables.pagingLinks">
						<cfif variables.pageCount GT 1>
							<nav class="my-2" aria-label="Pages of pairs">
								<cfif variables.page GT 1>
									<a class="btn btn-xs btn-secondary" href="#variables.pagingBase#&page=#variables.page - 1#">Previous #variables.PAGE_SIZE#</a>
								</cfif>
								<span class="mx-2">Page #variables.page# of #variables.pageCount#</span>
								<cfif variables.page LT variables.pageCount>
									<a class="btn btn-xs btn-secondary" href="#variables.pagingBase#&page=#variables.page + 1#">Next #variables.PAGE_SIZE#</a>
								</cfif>
							</nav>
						</cfif>
					</cfsavecontent>
					#variables.pagingLinks#
					<cfloop from="#variables.startRow#" to="#variables.endRow#" index="variables.pairNumber">
						<cfset variables.row = variables.pairRows[variables.pairNumber]>
						<cfset variables.id1 = pairs.id1[variables.row]>
						<cfset variables.id2 = pairs.id2[variables.row]>
						<cfset variables.pairKey = "#variables.id1#_#variables.id2#">
						<!--- the reasons behind the score, and any evidence that the two are different agents --->
						<cfset variables.reasonsFor = arrayNew(1)>
						<cfset variables.reasonsAgainst = arrayNew(1)>
						<cfset variables.yearGap = pairs.year_gap[variables.row]>
						<cfset variables.longSpanIds = "">
						<cfif pairs.long_span1[variables.row] EQ 1>
							<cfset variables.longSpanIds = listAppend(variables.longSpanIds, variables.id1)>
						</cfif>
						<cfif pairs.long_span2[variables.row] EQ 1>
							<cfset variables.longSpanIds = listAppend(variables.longSpanIds, variables.id2)>
						</cfif>
						<cfset variables.rangeGap = pairs.range_gap[variables.row]>
						<cfif len(variables.longSpanIds) GT 0 AND len(variables.rangeGap) GT 0 AND variables.rangeGap LTE variables.NEAR_YEARS>
							<cfset arrayAppend(variables.reasonsAgainst, "active years overlap, not counted as agent #listChangeDelims(variables.longSpanIds, ' and ')# is probably more than one person")>
						<cfelseif len(variables.yearGap) GT 0 AND variables.yearGap LTE variables.NEAR_YEARS>
							<cfset variables.years = "#pairs.first_year1[variables.row]##chr(8211)##pairs.last_year1[variables.row]# and #pairs.first_year2[variables.row]##chr(8211)##pairs.last_year2[variables.row]#">
							<cfif variables.yearGap EQ 0>
								<cfset arrayAppend(variables.reasonsFor, "active years overlap (#variables.years#)")>
							<cfelseif variables.yearGap LTE variables.NEAR_YEARS>
								<cfset arrayAppend(variables.reasonsFor, "active years #variables.yearGap# apart (#variables.years#)")>
							</cfif>
						<cfelseif len(variables.rangeGap) GT 0 AND variables.rangeGap LTE variables.NEAR_YEARS>
							<cfset variables.years = "#pairs.dated_first_year1[variables.row]##chr(8211)##pairs.dated_last_year1[variables.row]# and #pairs.dated_first_year2[variables.row]##chr(8211)##pairs.dated_last_year2[variables.row]#">
							<cfset arrayAppend(variables.reasonsFor, "active years overlap or are near when date ranges of #variables.NARROW_RANGE_YEARS# years or less are included (#variables.years#)")>
						<cfelseif len(variables.rangeGap) GT 0>
							<cfset variables.years = "#pairs.dated_first_year1[variables.row]##chr(8211)##pairs.dated_last_year1[variables.row]# and #pairs.dated_first_year2[variables.row]##chr(8211)##pairs.dated_last_year2[variables.row]#">
							<cfset arrayAppend(variables.reasonsAgainst, "dated active years #variables.rangeGap# apart, no points (#variables.years#)")>
						</cfif>
						<!--- the end of the latest date range is a firm upper bound, so a gap beyond it is evidence of different agents --->
						<cfloop list="1,2" index="variables.side">
							<cfif variables.side EQ 1>
								<cfset variables.laterId = variables.id1>
								<cfset variables.earlierId = variables.id2>
								<cfset variables.otherSide = 2>
							<cfelse>
								<cfset variables.laterId = variables.id2>
								<cfset variables.earlierId = variables.id1>
								<cfset variables.otherSide = 1>
							</cfif>
							<cfset variables.boundGap = pairs["bound_gap" & variables.side][variables.row]>
							<cfif len(variables.boundGap) GT 0 AND variables.boundGap GT variables.FAR_YEARS>
								<cfset variables.laterFirst = pairs["dated_first_year" & variables.side][variables.row]>
								<cfset variables.earlierLatest = pairs["latest_year" & variables.otherSide][variables.row]>
								<cfset arrayAppend(variables.reasonsAgainst, "agent #variables.laterId#'s earliest dated activity (#variables.laterFirst#) is #variables.boundGap# years after agent #variables.earlierId#'s latest possible date (#variables.earlierLatest#)")>
							</cfif>
						</cfloop>
						<cfif pairs.same_collection[variables.row] EQ 1>
							<cfset arrayAppend(variables.reasonsFor, "collected or prepared for the same collection")>
						</cfif>
						<cfif pairs.thin1[variables.row] EQ 1>
							<cfset arrayAppend(variables.reasonsFor, "agent #variables.id1# is unvetted, has no GUID and #pairs.uses1[variables.row]# specimens and identifications")>
						</cfif>
						<cfif pairs.thin2[variables.row] EQ 1>
							<cfset arrayAppend(variables.reasonsFor, "agent #variables.id2# is unvetted, has no GUID and #pairs.uses2[variables.row]# specimens and identifications")>
						</cfif>
						<cfif pairs.shared_name_count[variables.row] GT 1>
							<cfset arrayAppend(variables.reasonsFor, "share #pairs.shared_name_count[variables.row]# names")>
						</cfif>
						<cfif pairs.both_vetted[variables.row] EQ 1>
							<cfset arrayAppend(variables.reasonsAgainst, "both are vetted")>
						</cfif>
						<cfif pairs.date_conflict[variables.row] EQ 1>
							<cfset arrayAppend(variables.reasonsAgainst, "recorded birth or death dates differ")>
						</cfif>
						<cfif pairs.guid_conflict[variables.row] EQ 1>
							<cfset arrayAppend(variables.reasonsAgainst, "different GUIDs of the same type")>
						</cfif>
						<cfif pairs.recorded_different[variables.row] EQ 1>
							<cfset arrayAppend(variables.reasonsAgainst, "recorded in remarks as not the same agent")>
						</cfif>
						<cfif pairs.co_collected[variables.row] EQ 1>
							<cfset arrayAppend(variables.reasonsAgainst, "both are collectors of the same specimen")>
						</cfif>
						<section class="border rounded my-2 px-2 pb-2" aria-labelledby="pairHeading_#variables.pairNumber#">
							<h3 class="h4 mt-2" id="pairHeading_#variables.pairNumber#">
								#variables.pairNumber#. #encodeForHtml(pairs.shared_name[variables.row])#
								<cfif pairs.shared_name_count[variables.row] GT 1>
									<span class="small">(and #pairs.shared_name_count[variables.row] - 1# more shared name<cfif pairs.shared_name_count[variables.row] GT 2>s</cfif>)</span>
								</cfif>
								<span class="small">&ndash; score #pairs.score[variables.row]#, #variables.pairBands[variables.row]#</span>
							</h3>
							<cfif arrayLen(variables.reasonsFor) GT 0>
								<p class="mb-0 small">For: #encodeForHtml(arrayToList(variables.reasonsFor, "; "))#.</p>
							</cfif>
							<cfif arrayLen(variables.reasonsAgainst) GT 0>
								<p class="mb-0 small text-danger">Against: #encodeForHtml(arrayToList(variables.reasonsAgainst, "; "))#.</p>
							</cfif>
							<cfif structKeyExists(variables.pairRelations, variables.pairKey)>
								<p class="mb-1 small text-danger">
									Already related:
									<cfloop array="#variables.pairRelations[variables.pairKey]#" index="variables.oneRelation">
										#encodeForHtml(variables.oneRelation)#.
									</cfloop>
								</p>
							</cfif>
							<div class="form-row mt-1">
								<cfloop list="#variables.id1#,#variables.id2#" index="variables.thisId">
									<cfif variables.thisId EQ variables.id1>
										<cfset variables.otherId = variables.id2>
									<cfelse>
										<cfset variables.otherId = variables.id1>
									</cfif>
									<div class="col-12 col-md-6">
										<cfif structKeyExists(variables.agentInfo, variables.thisId)>
											<cfset variables.thisAgent = variables.agentInfo[variables.thisId]>
											<!--- a string, as it is written into the onclick below --->
											<cfset variables.agentVetted = "false">
											<cfif variables.thisAgent.edited EQ "1">
												<cfset variables.agentVetted = "true">
											</cfif>
											<h4 class="h5 mb-1">
												<a href="/agents/Agent.cfm?agent_id=#variables.thisId#" target="_blank">#encodeForHtml(variables.thisAgent.preferred_name)#</a>
												<cfif variables.agentVetted EQ "true"><span class="text-danger" aria-hidden="true">*</span></cfif>
												<span class="small">(#encodeForHtml(variables.thisAgent.agent_type)#, agent_id #variables.thisId#)</span>
											</h4>
											<ul class="list-unstyled small mb-1">
												<cfif variables.agentVetted EQ "true">
													<li class="text-danger">Vetted</li>
												</cfif>
												<cfset variables.span = variables.agentSpan[variables.thisId]>
												<cfif len(variables.span.first) GT 0 AND variables.span.last - variables.span.first GT variables.LONG_SPAN_YEARS>
													<li class="text-danger">Dated collecting spans #variables.span.last - variables.span.first# years (#variables.span.first#&ndash;#variables.span.last#): probably more than one person</li>
												</cfif>
												<cfif len(variables.thisAgent.birth_date) GT 0 OR len(variables.thisAgent.death_date) GT 0>
													<li>Born #encodeForHtml(variables.thisAgent.birth_date)#; died #encodeForHtml(variables.thisAgent.death_date)#</li>
												</cfif>
												<cfif len(variables.thisAgent.agentguid) GT 0>
													<li>#encodeForHtml(variables.thisAgent.agentguid_guid_type)#: #encodeForHtml(variables.thisAgent.agentguid)#</li>
												</cfif>
												<cfif arrayLen(variables.agentNames[variables.thisId]) GT 0>
													<li>Other names: #encodeForHtml(arrayToList(variables.agentNames[variables.thisId], "; "))#</li>
												</cfif>
												<cfif len(variables.thisAgent.agent_remarks) GT 0>
													<li>Remarks: #encodeForHtml(variables.thisAgent.agent_remarks)#</li>
												</cfif>
											</ul>
											<ul class="small mb-1 pl-3">
												<cfloop array="#variables.agentCollecting[variables.thisId]#" index="variables.oneCollecting">
													<cfif variables.oneCollecting.role EQ "c">
														<cfset variables.roleLabel = "Collector">
														<cfset variables.roleParameter = "collector_agent_id">
													<cfelse>
														<cfset variables.roleLabel = "Preparator">
														<cfset variables.roleParameter = "preparator_agent_id">
													</cfif>
													<li>
														#variables.roleLabel#, #encodeForHtml(variables.oneCollecting.collection)#:
														<a href="/Specimens.cfm?execute=true&action=fixedSearch&#variables.roleParameter#=#variables.thisId#" target="_blank">#variables.oneCollecting.ct#</a>
														(#encodeForHtml(variables.oneCollecting.years)#)
													</li>
												</cfloop>
												<cfloop array="#variables.agentUses[variables.thisId]#" index="variables.oneUse">
													<li>#encodeForHtml(variables.oneUse)#</li>
												</cfloop>
												<cfif arrayLen(variables.agentCollecting[variables.thisId]) EQ 0 AND arrayLen(variables.agentUses[variables.thisId]) EQ 0>
													<li>No uses found.</li>
												</cfif>
											</ul>
											<div>
												<a class="btn btn-xs btn-info" href="/agents/Agent.cfm?agent_id=#variables.thisId#" target="_blank">Agent #variables.thisId# Details</a>
												<a class="btn btn-xs btn-secondary" href="/agents/editAgent.cfm?agent_id=#variables.thisId#" target="_blank">Edit Agent #variables.thisId#</a>
												<cfif variables.canFlag>
													<button type="button" class="btn btn-xs btn-secondary pairButton_#variables.pairNumber#"
														onclick="flagBadDuplicate(#variables.thisId#, #variables.otherId#, #variables.agentVetted#, 'pairFeedback_#variables.pairNumber#', 'pairButton_#variables.pairNumber#');">#variables.thisId# is a bad duplicate of #variables.otherId#</button>
												</cfif>
											</div>
										<cfelse>
											<p>Agent #variables.thisId# was not found.</p>
										</cfif>
									</div>
								</cfloop>
							</div>
							<cfif variables.canFlag>
								<button type="button" class="btn btn-xs btn-secondary mt-1 pairButton_#variables.pairNumber#"
									onclick="openNotSameDialog(#variables.id1#, #variables.id2#, 'pairFeedback_#variables.pairNumber#', 'pairButton_#variables.pairNumber#');">Not the Same Agent</button>
							</cfif>
							<output id="pairFeedback_#variables.pairNumber#" class="d-block small"></output>
						</section>
					</cfloop>
					#variables.pagingLinks#
				</div>
			</section>
		</cfif>
		<cfif variables.canFlag>
			<div id="notSameDialog" class="d-none" title="Not the Same Agent">
				<p id="notSameDialogPair" class="mb-2"></p>
				<label for="notSameReason" class="data-entry-label">Why are these different agents? (required)</label>
				<textarea id="notSameReason" class="data-entry-textarea w-100" rows="5" maxlength="1000" aria-describedby="notSameReasonHelp"></textarea>
				<small id="notSameReasonHelp" class="d-block text-muted">
					At least 20 characters, for example: collected a malacology specimen in Georgia in 1855; the other collected an ichthyology specimen in Wisconsin in 1925.
					Your reasons, the date, and your name and login are added to the internal remarks of both agents, each naming the other.
				</small>
				<output id="notSameDialogFeedback" class="d-block small text-danger"></output>
			</div>
		</cfif>
	</main>
	<cfif variables.canFlag>
		<script>
			/** Mark one agent as a bad duplicate of another, which schedules the two to be merged.
			 * @param badAgentId the agent_id of the agent to be merged away.
			 * @param goodAgentId the agent_id of the agent to keep.
			 * @param isVetted true if the bad duplicate is a vetted agent, to ask for confirmation first.
			 * @param feedbackId the id of the output element for the result, without a leading ## selector.
			 * @param buttonClass the class shared by the pair's flag buttons, disabled on success.
			 */
			function flagBadDuplicate(badAgentId, goodAgentId, isVetted, feedbackId, buttonClass) {
				if (isVetted) {
					confirmDialog("Agent " + badAgentId + " is marked as vetted. Do you really want to mark it as a bad duplicate of agent " + goodAgentId + "?",
						"Confirm Bad Duplicate for Vetted Agent",
						function() { saveBadDuplicate(badAgentId, goodAgentId, feedbackId, buttonClass); }
					);
				} else {
					saveBadDuplicate(badAgentId, goodAgentId, feedbackId, buttonClass);
				}
			}
			/** Open a dialog asking why two agents are different, and on Save record that in the remarks of both.
			 * @param agentId the agent_id of one agent of the pair.
			 * @param otherAgentId the agent_id of the other agent of the pair.
			 * @param feedbackId the id of the output element for the pair's result, without a leading ## selector.
			 * @param buttonClass the class shared by the pair's buttons, disabled on success.
			 */
			function openNotSameDialog(agentId, otherAgentId, feedbackId, buttonClass) {
				var MIN_REASON = 20;
				$('##notSameDialogPair').text('Agent ' + agentId + ' and agent ' + otherAgentId + ' are not the same agent.');
				$('##notSameReason').val('');
				$('##notSameDialogFeedback').text('');
				$('##notSameDialog').removeClass('d-none').dialog({
					modal: true,
					width: 'auto',
					maxWidth: 600,
					buttons: {
						Save: function() {
							var reason = $.trim($('##notSameReason').val());
							if (reason.length < MIN_REASON) {
								$('##notSameDialogFeedback').text('Give the reasons in at least ' + MIN_REASON + ' characters.');
								$('##notSameReason').focus();
								return;
							}
							$(this).dialog('close');
							saveNotSameAgent(agentId, otherAgentId, reason, feedbackId, buttonClass);
						},
						Cancel: function() {
							$(this).dialog('close');
						}
					},
					open: function() {
						// lay the dialog above any other elements in the page, as confirmDialog does.
						var maxZindex = getMaxZIndex();
						$('.ui-dialog').css({'z-index': maxZindex + 6 });
						$('.ui-widget-overlay').css({'z-index': maxZindex + 5 });
						$('##notSameReason').focus();
					}
				});
			}
			/** Save the record that two agents are different, see openNotSameDialog.
			 * @param agentId the agent_id of one agent of the pair.
			 * @param otherAgentId the agent_id of the other agent of the pair.
			 * @param reason the reasons the two are different agents.
			 * @param feedbackId the id of the output element for the result, without a leading ## selector.
			 * @param buttonClass the class shared by the pair's buttons, disabled on success.
			 */
			function saveNotSameAgent(agentId, otherAgentId, reason, feedbackId, buttonClass) {
				$('##' + feedbackId).html('Saving...');
				$.ajax({
					url: "/agents/component/functions.cfc",
					type: "post",
					dataType: "json",
					data: {
						method: "recordNotSameAgent",
						agent_id: agentId,
						other_agent_id: otherAgentId,
						reason: reason,
						returnformat: "json",
						queryformat: "struct"
					},
					success: function(result) {
						if (result[0].STATUS == 1) {
							$('.' + buttonClass).prop('disabled', true);
							$('##' + feedbackId).text(result[0].MESSAGE);
						} else {
							$('##' + feedbackId).html('');
							messageDialog(result[0].MESSAGE, "Not recorded");
						}
					},
					error: function(jqXHR, textStatus, error) {
						$('##' + feedbackId).html('');
						handleFail(jqXHR, textStatus, error, "recording that two agents are not the same");
					}
				});
			}
			/** Save a bad duplicate relationship, see flagBadDuplicate.
			 * @param badAgentId the agent_id of the agent to be merged away.
			 * @param goodAgentId the agent_id of the agent to keep.
			 * @param feedbackId the id of the output element for the result, without a leading ## selector.
			 * @param buttonClass the class shared by the pair's flag buttons, disabled on success.
			 */
			function saveBadDuplicate(badAgentId, goodAgentId, feedbackId, buttonClass) {
				$('##' + feedbackId).html('Saving...');
				$.ajax({
					url: "/agents/component/functions.cfc",
					type: "post",
					dataType: "json",
					data: {
						method: "addRelationshipToAgent",
						agent_id: badAgentId,
						related_agent_id: goodAgentId,
						relationship: "#variables.BAD_DUPLICATE#",
						returnformat: "json",
						queryformat: "struct"
					},
					success: function(result) {
						if (result[0].STATUS == 1) {
							$('.' + buttonClass).prop('disabled', true);
							$('##' + feedbackId).html('Agent ' + badAgentId + ' marked as a bad duplicate of agent ' + goodAgentId + '. The merge is scheduled.');
						} else {
							$('##' + feedbackId).html('');
							messageDialog(result[0].MESSAGE, "Bad duplicate not added");
						}
					},
					error: function(jqXHR, textStatus, error) {
						$('##' + feedbackId).html('');
						handleFail(jqXHR, textStatus, error, "marking a bad duplicate agent");
					}
				});
			}
		</script>
	</cfif>
</cfoutput>
<cfinclude template="/shared/_footer.cfm">
