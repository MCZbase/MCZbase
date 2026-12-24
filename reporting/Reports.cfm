<!---
/reporting/Reports.cfm

Copyright 2021 President and Fellows of Harvard College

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
<!---
Landing pad page with lists of various self service reports.
--->
<cfset pageTitle = "Reports">
<cfinclude template = "/shared/_header.cfm">
<cfif NOT isdefined("session.roles") OR NOT listfindnocase(session.roles,"coldfusion_user")>
	<cflocation url="/errors/forbidden.cfm" addtoken="false">
</cfif>

<cfoutput>
	<main class="container py-3" id="content">
		<section class="row">
			<div class="col-12">
				<h1 class="h2">Reports</h1>

				<h2 class="h3 mt-3">Specimens and Parts</h2>
				<ul>
					<cfif listFindNoCase(session.roles,"manage_specimens")>
						<li class="py-1"><a href="/reporting/CryoCounts.cfm">Cryogenic Collecton Count Summary</a> &ndash; Cataloged items, tissue vials, and part counts per collection</li>
					</cfif>
					<li class="py-1"><a href="/info/collnHoldgByClass.cfm">Holdings by Class</a> &ndash; Report lists collection alphabetically in the first column; lists class alphabetically in the second column; sum of parts with that name in MCZbase in the third column; count of part name used per collection with link to specimen results</li>
					<li class="py-1"><a href="/info/noParts.cfm">Partless Specimen Records</a> &ndash; Find specimens with no parts per collection (or in all collections) </li>
					<li class="py-1"><a href="/reporting/PartUsageReport.cfm">Part Usage</a> &ndash; Distribution of Part name usage by collection. &ndash; Part names (e.g., partial animal, cast, whole animal); <em>is Tissue</em> codings of that part name; with sums of parts by name and; count of part name by collection with links to specimens.</li>
					<li class="py-1"><a href="/tools/findGap.cfm">Catalog Number Gaps</a> &ndash; Show gaps in Catalog Number series</li>
					<li class="py-1"><a href="/specimens/PrimaryTypes.cfm">Primary Types</a> &ndash; Obtain reports by collection.</li>
				</ul>

				<h2 class="h3 mt-3">Taxonomy</h2>
				<ul>
					<li class="py-1"><a href="/Taxa.cfm?execute=true&method=getTaxa&action=search&kingdom=NULL&phylum=NULL&phylclass=NULL&phylorder=NULL&family=NULL">Missing Higher Taxonomy</a> &ndash; No kingdom, phylumn, class, order, or family (using "Null" in a query on Taxa.cfm)</li>
					<li class="py-1"><a href="/tools/TaxonomyGaps.cfm">Potentially Problematic Taxonomy</a> &ndash; Check for Scientific Names containing unexpected characters, potential homonyms and higher taxa with more than one placement, and a No kingdom, phylum, class, etc. report like the above query on Taxa.cfm.</li>
					<cfif listFindNoCase(session.roles,"manage_taxonomy")>
						<li class="py-1"><a href="/Admin/bad_taxonomy.cfm">Non-conforming Taxonomy</a> &ndash; Changes to taxonomy records refused because a name did not conform to the rules for how name strings are formed, with the current value of each field and its use in identifications.</li>
					</cfif>
				</ul>

				<h2 class="h3 mt-3">Localities and Collecting Events</h2>
				<ul>
					<li class="py-1"><a href="/info/recentgeorefs.cfm">Recently Georeferenced Localities</a> &ndash; Listed by collection or timeframe; sort by oldest, newest; links to each locality georeferenced</li>
					<cfif listFindNoCase(session.roles,"manage_locality")>
						<li class="py-1"><a href="/reporting/UnknownSovereignNation.cfm">Unknown Sovereign Nation</a> &ndash; Find localities with [unknown] Sovereign Nation for cleanup.</li>
						<li class="py-1"><a href="/reporting/ProblemCollectingEventDates.cfm">Problematic Collecting Dates</a> &ndash; Find collecting events with out of range dates.</li>
					</cfif>
				</ul>

				<h2 class="h3 mt-3">Publications and Projects</h2>
				<ul>
					<li class="py-1"><a href="/info/slacker.cfm?action=projCounts">Counts of Transactions and Publications for Projects</a></li>
					<cfif listFindNoCase(session.roles,"manage_publications")>
						<li class="py-1"><a href="/info/slacker.cfm?action=pubNoAuth">Publications without Authors</a></li>
						<li class="py-1"><a href="/info/Citations.cfm">Citation Statistics</a> &ndash; Citations, cited specimens, publications and type specimens per collection; citations by cited name and current identification</li>
					</cfif>
				</ul>

				<cfif listFindNoCase(session.roles,"manage_agents")>
					<h2 class="h3 mt-3">Agents</h2>
					<ul>
						<li class="py-1"><a href="/info/dupAgent.cfm">Duplicate Agents</a> &ndash; Pairs of agents that share a name, with the uses of each, to mark bad duplicates for merging</li>
					</ul>
				</cfif>

				<cfif listFindNoCase(session.roles,"manage_transactions")>
					<h2 class="h3 mt-3">Transactions</h2>
					<ul>
						<li class="py-1"><a href="/transactions/ShipmentReport.cfm">Shipment Report</a> &ndash; Report on Shipments and costs by transaction type and collection.</li>
					</ul>
				</cfif>

				<cfif listFindNoCase(session.roles,"global_admin")>
					<h2 class="h3 mt-3">Broken or Problematic Reports</h2>
					<ul class="mb-4">
						<li class="py-1"><a href="/info/mia_in_genbank.cfm">Genbank Missing Data</a></li>
						<li class="py-1"><a href="/info/slacker.cfm">Suspect Data in publications, projects, etc</a></li>
					</ul>
				</cfif>
			</div>
		</section>
	</main>
</cfoutput>
<cfinclude template = "/shared/_footer.cfm">
