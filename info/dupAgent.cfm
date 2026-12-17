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
<!--- Lists pairs of agents that may be duplicates, with what each agent is used for, so that one can be
	marked as a bad duplicate of the other and merged.  The form submits by GET. --->
<cfset variables.REQUEST_PARAMETERS = "action,page,hideRelated">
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
<!--- pairs already related in some way are hidden unless the user asks to see them --->
<cfif variables.hideRelated NEQ "false">
	<cfset variables.hideRelated = "true">
</cfif>
<cfset variables.PAGE_SIZE = 25>
<cfset variables.BAD_DUPLICATE = "bad duplicate of">

<cfset pageTitle = "Duplicate Agents">
<cfinclude template="/shared/_header.cfm">
<cfset variables.canFlag = false>
<cfif isDefined("session.roles") AND listFindNoCase(session.roles, "manage_agents")>
	<cfset variables.canFlag = true>
</cfif>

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
					When two agents are different people, record that in their remarks.
				</p>
				<p>
					Each pair is listed once. An agent that shares a name with several others appears in a pair with each of them.
					Agents already marked as a bad duplicate of another agent are left out.
				</p>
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
					<cfset variables.checkedHideRelated = "">
					<cfif variables.hideRelated EQ "true">
						<cfset variables.checkedHideRelated = "checked">
					</cfif>
					<!--- the hidden field sends false when the box is cleared, as an unchecked box sends nothing --->
					<input type="hidden" name="hideRelated" value="false">
					<div class="form-check mt-2">
						<input class="form-check-input" type="checkbox" name="hideRelated" id="hideRelated" value="true" #variables.checkedHideRelated#>
						<label class="form-check-label" for="hideRelated">Hide pairs that already have a relationship to each other</label>
					</div>
					<div class="mt-2">
						<input type="submit" class="btn btn-xs btn-primary" value="Find Pairs">
						<a href="/info/dupAgent.cfm" class="btn btn-xs btn-warning">New Search</a>
					</div>
				</form>
			</div>
		</section>

		<cfif variables.action NEQ "entryPoint">
			<cfset variables.startRow = ((variables.page - 1) * variables.PAGE_SIZE) + 1>
			<cfset variables.endRow = variables.page * variables.PAGE_SIZE>
			<!--- id1 < id2 lists each pair once; total_pairs counts the pairs before paging --->
			<cfquery name="pairs" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="pairs_result">
				SELECT id1, id2, shared_name, shared_name_count, total_pairs, rnum
				FROM (
					SELECT candidates.*, rownum rnum
					FROM (
						<cfif variables.action EQ "fullDup">
							SELECT
								a.agent_id id1,
								b.agent_id id2,
								MIN(a.agent_name) shared_name,
								COUNT(*) shared_name_count,
								COUNT(*) OVER () total_pairs
							FROM
								agent_name a
								JOIN agent_name b ON a.agent_name = b.agent_name AND a.agent_id < b.agent_id
						<cfelse>
							SELECT
								a.person_id id1,
								b.person_id id2,
								MIN(a.first_name || ' ' || a.last_name || ' / ' || b.first_name || ' ' || b.last_name) shared_name,
								COUNT(*) shared_name_count,
								COUNT(*) OVER () total_pairs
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
						</cfif>
						WHERE
							NOT EXISTS (
								SELECT 1 FROM agent_relations bd
								WHERE bd.agent_relationship = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.BAD_DUPLICATE#">
									AND bd.agent_id IN (<cfif variables.action EQ "fullDup">a.agent_id, b.agent_id<cfelse>a.person_id, b.person_id</cfif>)
							)
							<cfif variables.hideRelated EQ "true">
								AND NOT EXISTS (
									SELECT 1 FROM agent_relations ar
									WHERE
									<cfif variables.action EQ "fullDup">
										(ar.agent_id = a.agent_id AND ar.related_agent_id = b.agent_id)
										OR (ar.agent_id = b.agent_id AND ar.related_agent_id = a.agent_id)
									<cfelse>
										(ar.agent_id = a.person_id AND ar.related_agent_id = b.person_id)
										OR (ar.agent_id = b.person_id AND ar.related_agent_id = a.person_id)
									</cfif>
								)
							</cfif>
						<cfif variables.action EQ "fullDup">
							GROUP BY a.agent_id, b.agent_id
							ORDER BY upper(MIN(a.agent_name)), a.agent_id, b.agent_id
						<cfelse>
							GROUP BY a.person_id, b.person_id
							ORDER BY upper(MIN(a.last_name || ' ' || a.first_name)), a.person_id, b.person_id
						</cfif>
					) candidates
					WHERE rownum <= <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.endRow#">
				)
				WHERE rnum >= <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.startRow#">
				ORDER BY rnum
			</cfquery>
			<cfset variables.totalPairs = 0>
			<cfif pairs.recordcount GT 0>
				<cfset variables.totalPairs = pairs.total_pairs[1]>
			</cfif>
			<cfset variables.pageCount = ceiling(variables.totalPairs / variables.PAGE_SIZE)>

			<!--- every agent on this page, for the detail queries below, which run once for the page rather than once per agent --->
			<cfset variables.pageAgentIds = "">
			<cfloop query="pairs">
				<cfif listFind(variables.pageAgentIds, pairs.id1) EQ 0>
					<cfset variables.pageAgentIds = listAppend(variables.pageAgentIds, pairs.id1)>
				</cfif>
				<cfif listFind(variables.pageAgentIds, pairs.id2) EQ 0>
					<cfset variables.pageAgentIds = listAppend(variables.pageAgentIds, pairs.id2)>
				</cfif>
			</cfloop>
			<cfset variables.agentInfo = structNew()>
			<cfset variables.agentNames = structNew()>
			<cfset variables.agentUses = structNew()>
			<cfset variables.agentCollecting = structNew()>
			<cfset variables.pairRelations = structNew()>
			<cfif len(variables.pageAgentIds) GT 0>
				<cfloop list="#variables.pageAgentIds#" index="variables.oneAgentId">
					<cfset variables.agentNames[variables.oneAgentId] = arrayNew(1)>
					<cfset variables.agentUses[variables.oneAgentId] = arrayNew(1)>
					<cfset variables.agentCollecting[variables.oneAgentId] = arrayNew(1)>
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
						min(substr(collecting_event.began_date,1,4)) first_year,
						max(substr(collecting_event.ended_date,1,4)) last_year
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
				<cfloop query="collecting">
					<cfset variables.yearRange = collecting.first_year>
					<cfif collecting.last_year NEQ collecting.first_year>
						<cfset variables.yearRange = "#collecting.first_year##chr(8211)##collecting.last_year#">
					</cfif>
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
			<cfset variables.pagingBase = "/info/dupAgent.cfm?action=#encodeForUrl(variables.action)#&hideRelated=#encodeForUrl(variables.hideRelated)#">
			<section class="row" aria-labelledby="pairsHeading">
				<div class="col-12">
					<h2 class="h3" id="pairsHeading">
						#encodeForHtml(variables.modeDescription)#:
						<cfif variables.totalPairs EQ 0>
							no pairs found
						<cfelse>
							pairs #pairs.rnum[1]# to #pairs.rnum[pairs.recordcount]# of #variables.totalPairs#
						</cfif>
					</h2>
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
					<cfloop query="pairs">
						<cfset variables.pairKey = "#pairs.id1#_#pairs.id2#">
						<section class="border rounded my-2 px-2 pb-2" aria-labelledby="pairHeading_#pairs.rnum#">
							<h3 class="h4 mt-2" id="pairHeading_#pairs.rnum#">
								#pairs.rnum#. #encodeForHtml(pairs.shared_name)#
								<cfif pairs.shared_name_count GT 1>
									<span class="small">(and #pairs.shared_name_count - 1# more shared name<cfif pairs.shared_name_count GT 2>s</cfif>)</span>
								</cfif>
							</h3>
							<cfif structKeyExists(variables.pairRelations, variables.pairKey)>
								<p class="mb-1 text-danger">
									Already related:
									<cfloop array="#variables.pairRelations[variables.pairKey]#" index="variables.oneRelation">
										#encodeForHtml(variables.oneRelation)#.
									</cfloop>
								</p>
							</cfif>
							<div class="form-row">
								<cfloop list="#pairs.id1#,#pairs.id2#" index="variables.thisId">
									<cfif variables.thisId EQ pairs.id1>
										<cfset variables.otherId = pairs.id2>
									<cfelse>
										<cfset variables.otherId = pairs.id1>
									</cfif>
									<div class="col-12 col-md-6">
										<cfif structKeyExists(variables.agentInfo, variables.thisId)>
											<cfset variables.thisAgent = variables.agentInfo[variables.thisId]>
											<!--- a string, as it is written into the onclick below --->
											<cfset variables.vetted = "false">
											<cfif variables.thisAgent.edited EQ "1">
												<cfset variables.vetted = "true">
											</cfif>
											<h4 class="h5 mb-1">
												<a href="/agents/Agent.cfm?agent_id=#variables.thisId#" target="_blank">#encodeForHtml(variables.thisAgent.preferred_name)#</a>
												<cfif variables.vetted EQ "true"><span class="text-danger" aria-hidden="true">*</span></cfif>
												<span class="small">(#encodeForHtml(variables.thisAgent.agent_type)#, agent_id #variables.thisId#)</span>
											</h4>
											<ul class="list-unstyled small mb-1">
												<cfif variables.vetted EQ "true">
													<li class="text-danger">Vetted</li>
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
													<button type="button" class="btn btn-xs btn-secondary pairButton_#pairs.rnum#"
														onclick="flagBadDuplicate(#variables.thisId#, #variables.otherId#, #variables.vetted#, 'pairFeedback_#pairs.rnum#', 'pairButton_#pairs.rnum#');">#variables.thisId# is a bad duplicate of #variables.otherId#</button>
												</cfif>
											</div>
										<cfelse>
											<p>Agent #variables.thisId# was not found.</p>
										</cfif>
									</div>
								</cfloop>
							</div>
							<output id="pairFeedback_#pairs.rnum#" class="d-block small"></output>
						</section>
					</cfloop>
					#variables.pagingLinks#
				</div>
			</section>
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
