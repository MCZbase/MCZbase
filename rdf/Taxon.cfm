<!--- rdf/Taxon.cfm

Copyright 2025 President and Fellows of Harvard College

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
<!--- RDF delivery of dwc:Taxon (taxon_name) records from MCZbase --->
<!--- Escaping for the values written into each serialization below.  Instantiated rather than
	included: this page sets its content type with cfheader, which does not reset the output
	buffer, so an include's whitespace would land in a document that has to parse. --->
<cfset variables.rdfEscape = createObject("component","rdf.component.public")>

<!--- errors/missing.cfm sets deliver, lookup and uuid before including this page; a direct
	request gives them as url parameters. --->
<cfparam name="url.deliver" default="">
<cfparam name="url.lookup" default="">
<cfparam name="url.uuid" default="">
<cfif NOT structKeyExists(variables, "deliver") AND len(url.deliver) GT 0>
	<cfset variables.deliver = url.deliver>
</cfif>
<cfif NOT structKeyExists(variables, "lookup")>
	<cfset variables.lookup = url.lookup>
</cfif>
<cfif NOT structKeyExists(variables, "uuid")>
	<cfset variables.uuid = url.uuid>
</cfif>
<cfif NOT structKeyExists(variables, "deliver")>
	<cfset variables.deliver = 'application/rdf+xml'>
	<cfheader name="Vary" value="Accept">
	<cftry>
		<cfset variables.accept = GetHttpRequestData().Headers['accept'] >
	<cfcatch>
		<cfset variables.accept = "application/rdf+xml">
	</cfcatch>
	</cftry>
<cfelse>
	<cfset variables.accept = variables.deliver>
	<cfif variables.accept IS "json" OR variables.accept IS "json-ld">
		<cfset variables.accept = "application/ld+json">
	<cfelseif variables.accept IS "turtle">
		<cfset variables.accept = "text/turtle">
	</cfif>
</cfif>
<cfif variables.lookup EQ "uuid">
	<cfquery name="lookupUUID" datasource="cf_dbuser" timeout="#Application.short_timeout#">
		SELECT target_table, guid_our_thing_id, taxon_name_id,  guid_is_a, disposition, assembled_resolvable
		FROM guid_our_thing
		<!--- Compared without regard to case: existing rows hold identifiers in both cases.  The
			value is uppercased in ColdFusion rather than in SQL because a bind inside upper()
			leaves this driver without a column type to resolve the parameter against. --->
		WHERE upper(local_identifier) = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ucase(variables.uuid)#">
			AND scheme = 'urn' 
			AND type = 'uuid'
	</cfquery>
	<cfif lookupUUID.recordCount EQ 0>
		<cfthrow message="UUID not found">
	<cfelse>
		<cfif lookupUUID.guid_is_a NEQ 'taxonId'>
			<cfthrow message="UUID does not refer to a taxon">
		<cfelse>
			<cfif lookupUUID.disposition EQ 'deleted'>
				<cfthrow message="Record has been deleted">
			<cfelse>
				<cfquery name="getTaxon" datasource="cf_dbuser" timeout="#Application.short_timeout#">
					SELECT TAXON_NAME_ID,
						PHYLCLASS,
						PHYLORDER,
						SUBORDER,
						FAMILY,
						SUBFAMILY,
						GENUS,
						SUBGENUS,
						SPECIES,
						SUBSPECIES,
						VALID_CATALOG_TERM_FG,
						SOURCE_AUTHORITY,
						FULL_TAXON_NAME,
						SCIENTIFIC_NAME,
						AUTHOR_TEXT,
						TRIBE,
						INFRASPECIFIC_RANK,
						TAXON_REMARKS,
						PHYLUM,
						SUPERFAMILY,
						SUBPHYLUM,
						SUBCLASS,
						KINGDOM,
						NOMENCLATURAL_CODE,
						INFRASPECIFIC_AUTHOR,
						INFRAORDER,
						SUPERORDER,
						DIVISION,
						SUBDIVISION,
						SUPERCLASS,
						DISPLAY_NAME,
						TAXON_STATUS,
						GUID,
						INFRACLASS,
						SUBSECTION,
						TAXONID_GUID_TYPE,
						TAXONID,
						SCIENTIFICNAMEID_GUID_TYPE,
						SCIENTIFICNAMEID,
						YEAR_OF_PUBLICATION,
						ZOOLOGICAL_CHANGED_COMBINATION  
					FROM taxonomy
					WHERE TAXON_NAME_ID = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#lookupUUID.taxon_name_id#">
				</cfquery>
				<cfif getTaxon.recordCount EQ 0>
					<cfthrow message="Taxon record not found">
				</cfif>
			</cfif>
		</cfif>
	</cfif>
<cfelse>
	<cfthrow type="InvalidParameter" message="Invalid lookup type">
</cfif>
<cfsilent><cfinclude template="/shared/component/contentNegotiation.cfc" runOnce="true"></cfsilent>
<cfset variables.deliver = negotiateMediaType(variables.accept, "application/rdf+xml,text/turtle,application/ld+json", "application/rdf+xml")>
<!--- return RDF in requested format --->
<cfheader name="Content-type" value="#variables.deliver#">
<cfif NOT structKeyExists(variables, "getTaxon")>
	<cfthrow message="Error: No material sample record found">
</cfif>
<cfloop query="getTaxon">
<cfif variables.deliver IS 'application/rdf+xml'>
<cfoutput><rdf:RDF
  xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns##"
  xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema##"
  xmlns:dwc="http://rs.tdwg.org/dwc/terms/"
  xmlns:dwciri="http://rs.tdwg.org/dwc/iri/"
  xmlns:dcterms="http://purl.org/dc/terms/"
  >
<dwc:Taxon rdf:about="#xmlFormat(lookupUUID.assembled_resolvable)#">
   <dwc:scientificName>#xmlFormat(getTaxon.scientific_name)#</dwc:scientificName>
   <dwc:scientificNameAuthorship>#xmlFormat(getTaxon.author_text)#</dwc:scientificNameAuthorship>
</dwc:Taxon>
</rdf:RDF> </cfoutput>
</cfif><!--- end RDF/XML --->
<cfif variables.deliver IS 'text/turtle'>
<cfoutput>@prefix rdf: <http://www.w3.org/1999/02/22-rdf-syntax-ns##>.  
@prefix rdfs: <http://www.w3.org/2000/01/rdf-schema##>.  
@prefix dwc: <http://rs.tdwg.org/dwc/terms/>.
@prefix dwciri: <http://rs.tdwg.org/dwc/iri/>.
@prefix dcterms: <http://purl.org/dc/terms/>. 
<#variables.rdfEscape.escapeForIri(lookupUUID.assembled_resolvable)#>
   a dwc:Taxon;
   dwc:scientificName "#variables.rdfEscape.escapeForTurtle(getTaxon.scientific_name)#"<cfif len(getTaxon.author_text) GT 0>;
   dwc:scientificNameAuthorship "#variables.rdfEscape.escapeForTurtle(getTaxon.author_text)#"</cfif> .
</cfoutput>
</cfif><!--- end Turtle --->
<cfif variables.deliver IS 'application/ld+json'>
<cfoutput>{
  "@context": { 
     "dwc": "http://rs.tdwg.org/dwc/terms/",
     "dwciri": "http://rs.tdwg.org/dwc/iri/",
     "dcterms": "http://purl.org/dc/terms/"
  },
  "@id": "#variables.rdfEscape.escapeForJson(lookupUUID.assembled_resolvable)#",
  "@type":"dwc:Taxon",
  "dwc:scientificName":"#variables.rdfEscape.escapeForJson(getTaxon.scientific_name)#"<cfif len(getTaxon.author_text) GT 0>,
  "dwc:scientificNameAuthorship":"#variables.rdfEscape.escapeForJson(getTaxon.author_text)#"</cfif>
}
</cfoutput>
</cfif><!--- end JSON-LD --->
</cfloop>
