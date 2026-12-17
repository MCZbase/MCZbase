<cfset pageTitle="Minimal Specimen Search">
<cfset addedMetaDescription="Minimal search for museum specimens and observations by taxonomy, identifications, specimen attributes, and usage history, works without javascript.">
<cfinclude template="/shared/_header.cfm">
<!--- The form is prefilled from url parameters, as the search it submits takes them. --->
<cfset variables.SEARCH_PARAMETERS = "collection_id,collection,cat_num,type_status,any_taxa_term,phylum,family,any_geography,continent_ocean,country,island_group,island,islands,spec_locality,date_collected,part_name">
<cfloop list="#variables.SEARCH_PARAMETERS#" index="parameterName">
	<cfparam name="url.#parameterName#" default="">
	<cfset variables[parameterName] = url[parameterName]>
</cfloop>
<cfoutput>
<cfquery name="getSpecimenCount" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
	SELECT count(collection_object_id) as cnt 
	FROM cataloged_item
</cfquery>
<cfquery name="ctInst" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
	SELECT institution_acronym, collection, collection_id FROM collection order by collection
</cfquery>
<main id="content">
	<section class="container-fluid" role="search" >
		<div class="row">
			<div class="col-12 px-4">
				<h1 class="h3 smallcaps mt-3">
					Minimal Search for Specimen Records 
					<span class="count font-italic color-green mx-0"><small> #getSpecimenCount.cnt# records</small><small class="sr-only">Tab into search form</small></span>
				</h1>
				<noscript>
					<p>You are searching MCZbase with the non-JavaScript form. Please consider turning JavaScript on and using the <a href="/Specimens.cfm">standard search form</a>.</p>
				</noscript>
				<form class="container-flex" method="get" action="/specimens/SpecimenResultsHTML.cfm" name="specimenSearchForm" id="specimenSearchForm">
					<div class="form-row my-2">
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<label for="collection" class="data-entry-label">Collection</label>
							<cfif len(variables.collection_id) GT 0>
								<cfquery name="lookupColl" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
									SELECT collection
									FROM collection
									WHERE collection_id = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.collection_id#">
								</cfquery>
								<cfif lookupColl.recordcount EQ 1>
									<cfset variables.collection = lookupColl.collection>
								</cfif>
							<cfelseif len(variables.collection) GT 0>
								<cfquery name="lookupCollId" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
									SELECT collection_id 
									FROM collection
									WHERE collection = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.collection#">
								</cfquery>
								<cfif lookupCollId.recordcount EQ 1>
									<cfset variables.collection_id = lookupCollId.collection_id>
								</cfif>
							</cfif>
							<cfif len(variables.collection_id) GT 0>
								<cfset variables.thisCollId = #variables.collection_id#>
							<cfelse>
								<cfset variables.thisCollId = "">
							</cfif>
							<select name="collection_id" id="collection_id" size="1" class="data-entry-select">
								<option value="">All</option>
								<cfloop query="ctInst">
									<option <cfif #variables.thisCollId# is #ctInst.collection_id#>	selected </cfif>
										value="#ctInst.collection_id#">#ctInst.collection#</option>
								</cfloop>
							</select>
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<label for="catalogNum" class="data-entry-label">Catalog Number</label>
							<input id="catalogNum" type="text" name="cat_num" class="data-entry-input" placeholder="1,1-4,A-1,R1-4" value="#encodeForHtml(variables.cat_num)#">
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<cfquery name="ctTypeStatus" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
								select type_status type_status_val from ctcitation_type_status
							</cfquery>
							<label for="type_status" class="data-entry-label">Basis of Citation</label>
							<select id="type_status" name="type_status" class="data-entry-select" size="1">
								<option value=""></option>
								<option value="any">Any</option>
								<option value="any primary">Any Primary Type</option>
								<option value="any type">Any Type</option>
								<cfloop query="ctTypeStatus">
									<cfif variables.type_status EQ ctTypeStatus.type_status_val><cfset variables.selected="selected"><cfelse><cfset variables.selected=""></cfif>
									<option value="#ctTypeStatus.type_status_val#" #variables.selected#>#ctTypeStatus.type_status_val#</option>
								</cfloop>
							</select>
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<label for="any_taxa_term" class="data-entry-label">Any Taxonomic Element</label>
							<input id="any_taxa_term" type="text" name="any_taxa_term" class="data-entry-input" value="#encodeForHtml(variables.any_taxa_term)#">
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<label for="phylum" class="data-entry-label">Phylum</label>
							<input id="phylum" type="text" name="phylum" class="data-entry-input" value="#encodeForHtml(variables.phylum)#">
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<label for="family" class="data-entry-label">Family</label>
							<input id="family" type="text" name="family" class="data-entry-input" value="#encodeForHtml(variables.family)#">
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<label for="any_geography" class="data-entry-label">Any Geographic Element</label>
							<input id="any_geography" type="text" name="any_geography" class="data-entry-input" value="#encodeForHtml(variables.any_geography)#">
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<label for="continent_ocean" class="data-entry-label">Continent/Ocean</label>
							<input id="continent_ocean" type="text" name="continent_ocean" class="data-entry-input" value="#encodeForHtml(variables.continent_ocean)#">
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<label for="country" class="data-entry-label">Country</label>
							<input id="country" type="text" name="country" class="data-entry-input" value="#encodeForHtml(variables.country)#">
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<label for="island_group" class="data-entry-label">Island Group</label>
							<input id="island_group" type="text" name="island_group" class="data-entry-input" value="#encodeForHtml(variables.island_group)#">
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<cfif len(variables.islands) GT 0><cfset variables.island = variables.islands></cfif>
							<label for="island" class="data-entry-label">Island</label>
							<input id="island" type="text" name="island" class="data-entry-input" value="#encodeForHtml(variables.island)#">
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<label for="spec_locality" class="data-entry-label">Specific Locality</label>
							<input id="spec_locality" type="text" name="spec_locality" class="data-entry-input" value="#encodeForHtml(variables.spec_locality)#">
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<label for="date_collected" class="data-entry-label">Date Collected</label>
							<input id="date_collected" type="text" name="date_collected" class="data-entry-input" value="#encodeForHtml(variables.date_collected)#" placeholder="yyyy-mm-dd/yyyy-mm-dd">
						</div>
						<div class="col-12 col-md-6 col-xl-4 mt-1">
							<label for="part_name" class="data-entry-label">Part Name</label>
							<input id="part_name" type="text" name="part_name" class="data-entry-input" value="#encodeForHtml(variables.part_name)#">
						</div>
					</div>
					<div class="form-row mb-2">
						<div class="col-12 col-xl-4">
							<button type="submit" class="btn btn-xs btn-primary col-auto px-5 mx-0 my-1 mr-3" aria-label="run the minimal search" id="submitButton">Search</button>
							<button type="button" class="btn btn-xs btn-warning col-auto px-3 mx-0 my-1" aria-label="Start a new specimen search with a clear page" onclick="window.location.href='#Application.serverRootUrl#/SpecimensHTML.cfm';">New Search</button>
						</div>
					</div>
				</form>
			</div>
		</div>
	</section>
</main>
</cfoutput>
<cfinclude template = "/shared/_footer.cfm">
