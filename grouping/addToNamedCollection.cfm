<!---
grouping/addToNamedCollection.cfm

For managing arbitrary groupings of collection objects.

Copyright 2020 President and Fellows of Harvard College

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
<cfset pageTitle = "Add Cataloged Items to Named Group">
<cfinclude template="/shared/_header.cfm">
<!--- reached by GET or POST from specimen results with collection_object_id or result_id; addItems is posted from the form below --->
<cfset REQUEST_PARAMETERS = "action,collection_object_id,result_id">
<cfloop list="#REQUEST_PARAMETERS#" index="parameterName">
	<cfparam name="url.#parameterName#" default="">
	<cfparam name="form.#parameterName#" default="">
	<cfset variables[parameterName] = url[parameterName]>
	<cfif len(form[parameterName]) GT 0>
		<cfset variables[parameterName] = form[parameterName]>
	</cfif>
</cfloop>
<cfif len(variables.action) EQ 0>
	<cfset variables.action="selectColl">
</cfif>
<cfswitch expression="#action#">
	<cfcase value="selectColl">
		<cfoutput>
			<!--- TODO: Remove session search --->
			<cfset pass = "">
			<cfif listlen(collection_object_id) is 1>
				<cfset pass = "collection_object">
			<cfelseif  listlen(collection_object_id) gt 1>
				<cfset pass = "collection_object list">
			<cfelseif len(result_id) GT 0>
				<cfset pass = "result_id">
			<cfelse>
				<cfset pass = "sessionsearch">
			</cfif>
			<cfquery name="getItems" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
				SELECT
					cataloged_item.collection_object_id,
					cataloged_item.cat_num,
					MCZBASE.concatcoll(cataloged_item.collection_object_id) as collectors,
					geog_auth_rec.higher_geog,
					locality.spec_locality,
					collecting_event.verbatim_date,
					identification.scientific_name,
					collection.institution_acronym,
					collection.collection
				FROM
					cataloged_item
					join collecting_event on cataloged_item.collecting_event_id = collecting_event.collecting_event_id 
					join locality on collecting_event.locality_id = locality.locality_id
					left outer join geog_auth_rec on locality.geog_auth_rec_id = geog_auth_rec.geog_auth_rec_id 
					left outer join identification on cataloged_item.collection_object_id = identification.collection_object_id
					join collection on cataloged_item.collection_id = collection.collection_id
					<cfif len(result_id) gt 1>
						join user_search_table on cataloged_item.collection_object_id = user_search_table.collection_object_id
					<cfelseif len(collection_object_id) EQ 0> 
						left outer join #session.SpecSrchTab# on cataloged_item.collection_object_id = #session.SpecSrchTab#.collection_object_id
					</cfif>
				WHERE
					identification.accepted_id_fg = 1 AND
					<cfif len(result_id) gt 1>
						result_id=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#result_id#">
					<cfelseif listlen(collection_object_id) is 1>
						cataloged_item.collection_object_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#collection_object_id#">
					<cfelseif  listlen(collection_object_id) gt 1>
						cataloged_item.collection_object_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#collection_object_id#" list="yes">)
					<cfelse>
						#session.SpecSrchTab#.collection_object_id is not null
					</cfif>
				ORDER BY cataloged_item.collection_object_id
			</cfquery>
			<div class="container mt-2 mb-3">
				<div class="row">
					<div class="col-12">
						<div role="region" aria-labeled-by="formheading">
							<h1 class="h2 mt-3" id="formheading">Add all the items (#getItems.recordcount#) listed below to the selected named group of cataloged items.</h1>
							<script>
								function addItemsSubmitHandler() { 
									if ($('##underscore_collection_id').val() == ''){ 
										messageDialog('Error: You must select a named group from the Select a Named Group picklist before you can add items.' ,'Error: Select a named group.');
									} else { 
										$('##addItemsForm').removeAttr('onsubmit'); 
										$('##addItemsForm').submit();
									}
								}
							</script>
							<form id="addItemsForm" name="addItems" method="post" action="addToNamedCollection.cfm" onsubmit="return noenter();">
								<input type="hidden" name="Action" value="addItems">
								<input type="hidden" name="recordcount" value="#getItems.recordcount#">
								<input type="hidden" name="pass" value="#pass#">
								<cfif len(collection_object_id) GT 0 >
									<input type="hidden" name="collection_object_id" value="#encodeForHtml(collection_object_id)#">
								</cfif>
								<cfif len(result_id) GT 0 >
									<input type="hidden" name="result_id" value="#encodeForHtml(result_id)#">
								</cfif>
								<div class="form-row mb-3">
									<div class="col-12 col-sm-8">
										<label for="underscore_collection" class="px-2">Select a Named Group</label>
										<input type="text" name="collection_name" id="collection_name" class="data-entry-input reqdClr" required>
										<input type="hidden" name="underscore_collection_id" id="underscore_collection_id">
										<script>
											$(document).ready(function() {
												makeNamedCollectionPicker('collection_name','underscore_collection_id');
											});
										</script>
									</div>					
									<div class="col-6 col-sm-2 mt-3" style="padding-top: 2px;">
										<input type="button" id="add_button" value="Add Items" class="btn btn-xs btn-primary" onclick=" addItemsSubmitHandler(); ">
									</div>
									<div class="col-6 col-sm-2 mt-2 mt-sm-4">
									<a href="/grouping/NamedCollection.cfm?action=new" target="_blank">Add new named group</a>
									</div>
								</div>
							</form>
						</div>
		
							<div class="form-row mb-5">
								<table class="table table-responsive-sm">
									<thead>
									<tr>
										<th>Cat Num</th>
										<th>Scientific Name</th>
										<th>Collectors</th>
										<th>Geog</th>
										<th>Spec Loc</th>
										<th>Date</th>
									</tr>
								</thead>
									<tbody>
									<cfloop query="getItems" group="collection_object_id">
									<tr>
										<td>#collection# #cat_num#</td>
										<td style="width: 200px;">#scientific_name#</td>
										<td style="width: 200px;">#collectors#</td>
										<td>#higher_geog#</td>
										<td>#spec_locality#</td>
										<td style="width:100px;">#verbatim_date#</td>
									</tr>
									</cfloop>
									</tbody>
								</table>
		
							</div>
						</div>
					</div>
				</div>
			</div>
		</cfoutput>
	</cfcase>
	<cfcase value="addItems">
		<cfset POSTED_FIELDS = "pass,recordcount,underscore_collection_id">
		<cfloop list="#POSTED_FIELDS#" index="parameterName">
			<cfparam name="form.#parameterName#" default="">
			<cfset variables[parameterName] = form[parameterName]>
		</cfloop>
		<cfif len(underscore_collection_id) EQ 0 >
			<cfthrow message="No named group selected (blank id value provided), unable to add cataloged items">
		</cfif>
		<cfif len(recordcount) EQ 0 OR recordcount EQ 0>
			<cfthrow message="No cataloged items to add to named group.">
		</cfif>
		<cfif len(pass) EQ 0>
			<cfthrow message="Error: No means included by which to add to named group.  File a bug report.">
		</cfif>
		<!--- TODO: Remove session search --->
		<cfif pass EQ "sessionsearch">
			<cftransaction>
				<cfquery name="countToAdd" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					select count(*) as ct from #session.SpecSrchTab# 
				</cfquery>
				<cfif countToAdd.ct NEQ recordcount>
					<cfthrow message="Add failed.  Discrepancy between the expected and actual number of records to add, user ran a new search before completing add to group.">
				</cfif>
				<cfquery name="unColl" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					SELECT underscore_collection.underscore_collection_id as id
					FROM underscore_collection
					WHERE underscore_collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#underscore_collection_id#">
				</cfquery>
				<cfset idToAdd = unColl.id>
				<cfif unColl.recordcount NEQ 1>
					<cfthrow message="No such named group found, unable to add cataloged items">
				</cfif>
				<cfquery name="addItemsToColl" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="add_result">
					INSERT /*+ ignore_row_on_dupkey_index ( underscore_relation (collection_object_id, underscore_collection_id ) ) */
						into underscore_relation (underscore_collection_id, collection_object_id)
					select <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#idToAdd#">, collection_object_id 
					from #session.SpecSrchTab# 
				</cfquery>
			</cftransaction>
		<cfelseif pass EQ "result_id">
			<cftransaction>
				<cfquery name="countToAdd" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					SELECT count(*) as ct 
					FROM user_search_table
					WHERE result_id = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#result_id#">
				</cfquery>
				<cfif countToAdd.ct NEQ recordcount>
					<cfthrow message="Add failed.  Discrepancy between the expected and actual number of records to add, result set modified since search was run.">
				</cfif>
				<cfquery name="unColl" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					SELECT underscore_collection.underscore_collection_id as id
					FROM underscore_collection
					WHERE underscore_collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#underscore_collection_id#">
				</cfquery>
				<cfset idToAdd = unColl.id>
				<cfif unColl.recordcount NEQ 1>
					<cfthrow message="No such named group found, unable to add cataloged items">
				</cfif>
				<cfquery name="addItemsToColl" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="add_result">
					INSERT /*+ ignore_row_on_dupkey_index ( underscore_relation (collection_object_id, underscore_collection_id ) ) */
						into underscore_relation (underscore_collection_id, collection_object_id)
					SELECT <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#idToAdd#">, collection_object_id 
						FROM user_search_table
						WHERE result_id = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#result_id#">
				</cfquery>
			</cftransaction>
		<cfelseif pass EQ "collection_object" OR pass EQ "collection_object list">
			<cfif listlen(collection_object_id) EQ 0>
				<cfthrow message="No cataloged items listed to add to named group.">
			</cfif>
			<cftransaction>
				<cfquery name="countToAdd" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					select count(*) as ct 
					from cataloged item 
					where 
						<cfif listlen(collection_object_id) is 1>
							cataloged_item.collection_object_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#collection_object_id#">
						<cfelseif  listlen(collection_object_id) gt 1>
							cataloged_item.collection_object_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#collection_object_id#" list="yes">)
						</cfif>
				</cfquery>
				<cfif countToAdd.ct NEQ recordcount>
					<cfthrow message="Add failed.  Discrepancy between the expected and actual number of records to add.">
				</cfif>
				<cfquery name="unColl" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					SELECT underscore_collection.underscore_collection_id as id
					FROM underscore_collection
					WHERE underscore_collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#underscore_collection_id#">
				</cfquery>
				<cfset idToAdd = unColl.id>
				<cfif unColl.recordcount NEQ 1>
					<cfthrow message="No such named group found, unable to add cataloged items">
				</cfif>
				<cfquery name="addItemsToColl" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="add_result">
					INSERT /*+ ignore_row_on_dupkey_index ( underscore_relation (collection_object_id, underscore_collection_id ) ) */
						into underscore_relation (underscore_collection_id, collection_object_id)
					select <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#idToAdd#">, collection_object_id 
						from cataloged item 
						where 
							<cfif listlen(collection_object_id) is 1>
								cataloged_item.collection_object_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#collection_object_id#">
							<cfelseif listlen(collection_object_id) gt 1>
								cataloged_item.collection_object_id IN (<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#collection_object_id#" list="yes">)
							</cfif>
				</cfquery>
			</cftransaction>
		<cfelse>
			<cfthrow message="Error: Unknown means by which to add to named group.  File a bug report.">
		</cfif>
		<cfoutput>
			<cflocation url="/grouping/NamedCollection.cfm?action=edit&underscore_collection_id=#underscore_collection_id#" addtoken="false">
		</cfoutput>
	</cfcase>
	<cfdefaultcase>
		<cfthrow message="Action for addToNamedCollection.cfm not recognized.">
	</cfdefaultcase>
</cfswitch>
<cfinclude template = "/shared/_footer.cfm">
