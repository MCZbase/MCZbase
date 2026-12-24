<!--- rdf/MaterialSample.cfm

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
<!--- RDF delivery of dwc:MaterialSample (specimen part) records from MCZbase --->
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
<!--- Defaulted because the lookups below leave both unset on one path: if the material sample has
	an identification but no undeleted occurrenceID, neither the assignment nor the else that
	blanks them is reached, and the length test on them would then throw. --->
<cfset variables.scientificName = "">
<cfset variables.occurrenceID = "">
<cfif variables.lookup EQ "uuid">
	<cfquery name="lookupUUID" datasource="cf_dbuser" timeout="#Application.short_timeout#">
		SELECT target_table, guid_our_thing_id, sp_collection_object_id,  guid_is_a, disposition, local_identifier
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
		<cfif lookupUUID.guid_is_a NEQ 'materialSampleID'>
			<cfthrow message="UUID does not refer to a material sample">
		<cfelse>
			<cfif lookupUUID.disposition EQ 'deleted'>
				<cfthrow message="Record has been deleted">
			<cfelse>
				<!--- check if the material sample itself has an identification, and thus is an occurrence --->
				<cfquery name="getCurrentIdentificationSP" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" timeout="#Application.short_timeout#">
					SELECT scientific_name
					FROM identification
					WHERE collection_object_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#lookupUUID.sp_collection_object_id#">
					   AND accepted_id_fg = 1
				</cfquery>
				<cfif getCurrentIdentificationSP.recordCount GT 0>
					<cfset variables.scientificName = getCurrentIdentificationSP.scientific_name>
					<cfquery name="lookupOccurrenceID" datasource="cf_dbuser" timeout="#Application.short_timeout#">
						SELECT target_table, guid_our_thing_id, co_collection_object_id,  guid_is_a, disposition, local_identifier, assembled_identifier
						FROM guid_our_thing
						WHERE co_collection_object_id = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#lookupUUID.sp_collection_object_id#">
							AND guid_is_a = 'occurrenceID'
					</cfquery>
					<cfif lookupOccurrenceID.recordCount GT 0 AND lookupOccurrenceID.disposition NEQ 'deleted'>
						<cfset variables.occurrenceID = lookupOccurrenceID.assembled_identifier>
					</cfif>
				<cfelse>
					<cfset variables.scientificName = "">
					<cfset variables.occurrenceID = "">
				</cfif>
				<!--- TODO: Assumes cataloged item is the occurrence, not true for all material samples, need support for occurrence for  --->
				<cfquery name="getMaterialSample" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" timeout="#Application.short_timeout#">
					SELECT specimen_part.COLLECTION_OBJECT_ID COLLECTION_OBJECT_ID,
						specimen_part.PART_NAME PART_NAME,
						specimen_part.PART_MODIFIER PART_MODIFIER,
						specimen_part.SAMPLED_FROM_OBJ_ID SAMPLED_FROM_OBJ_ID,
						specimen_part.PRESERVE_METHOD PRESERVE_METHOD,
						specimen_part.IS_TISSUE IS_TISSUE,
						coll_object.COLL_OBJECT_TYPE COLL_OBJECT_TYPE,
						coll_object.ENTERED_PERSON_ID ENTERED_PERSON_ID,
						coll_object.COLL_OBJECT_ENTERED_DATE COLL_OBJECT_ENTERED_DATE,
						coll_object.LAST_EDITED_PERSON_ID LAST_EDITED_PERSON_ID,
						coll_object.LAST_EDIT_DATE LAST_EDIT_DATE,
						coll_object.COLL_OBJ_DISPOSITION COLL_OBJ_DISPOSITION,
						coll_object.LOT_COUNT LOT_COUNT,
						coll_object.CONDITION CONDITION,
						coll_object.LOT_COUNT_MODIFIER LOT_COUNT_MODIFIER,
						coll_object.CONDITION_REMARKS CONDITION_REMARKS,
						cataloged_item.CAT_NUM CAT_NUM,
						cataloged_item.ACCN_ID ACCN_ID,
						cataloged_item.COLLECTING_EVENT_ID COLLECTING_EVENT_ID,
						cataloged_item.COLLECTION_CDE COLLECTION_CDE,
						cataloged_item.CATALOGED_ITEM_TYPE CATALOGED_ITEM_TYPE,
						collection.institution_acronym institution_acronym,
						'https://mczbase.mcz.harvard.edu/guid/' || flat.guid AS guid_occurrence_id,
						flat.guid,
						flat.country,
						flat.state_prov state_province,
						flat.county,
						flat.spec_locality,
						flat.scientific_name AS flat_scientific_name
					FROM specimen_part 
						join coll_object on specimen_part.collection_object_id = coll_object.collection_object_id
						join cataloged_item on specimen_part.derived_from_cat_item = cataloged_item.collection_object_id
						join collection on cataloged_item.collection_id = collection.collection_id
						join <cfif ucase(session.flatTableName) EQ 'FLAT'>FLAT<cfelse>FILTERED_FLAT</cfif> flat on cataloged_item.collection_object_id = flat.collection_object_id
					WHERE specimen_part.collection_object_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#lookupUUID.sp_collection_object_id#">
				</cfquery>
				<cfif getMaterialSample.recordCount EQ 0>
					<cfthrow message="Material sample record not found">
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
<cfif NOT structKeyExists(variables, "getMaterialSample")>
	<cfthrow message="Error: No material sample record found">
</cfif>
<cfloop query="getMaterialSample">
<cfsilent>
<!--- The identifier and scientific name are either what the lookups above found or, failing
	that, what the record itself carries.  Chosen here rather than in the select list: these are
	page values, so sending them through the database only to read them back would put a bind in
	a select list, where the driver has no column to infer a type from.  cfsilent because this
	page sets its content type with cfheader, which does not reset the output buffer. --->
<!--- TODO: Under Redmine 997, supporting material sample IDs with part relationships, evaluate and test the logic in the following occurrenceID/scientificName assignments. --->
<cfif len(variables.occurrenceID) GT 0>
	<cfset variables.outOccurrenceID = variables.occurrenceID>
<cfelse>
	<cfset variables.outOccurrenceID = getMaterialSample.guid_occurrence_id>
</cfif>
<cfif len(variables.scientificName) GT 0>
	<cfset variables.outScientificName = variables.scientificName>
<cfelse>
	<cfset variables.outScientificName = getMaterialSample.flat_scientific_name>
</cfif>
</cfsilent>
<cfif variables.deliver IS 'application/rdf+xml'>
<cfoutput><rdf:RDF
  xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns##"
  xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema##"
  xmlns:dwc="http://rs.tdwg.org/dwc/terms/"
  xmlns:dwciri="http://rs.tdwg.org/dwc/iri/"
  xmlns:dcterms="http://purl.org/dc/terms/"
  >
<dwc:MaterialSample rdf:about="https://mczbase.mcz.harvard.edu/uuid/#xmlFormat(variables.uuid)#">
	<dwc:materialSampleID>#xmlFormat(variables.uuid)#</dwc:materialSampleID>
	<dwc:preparations>#xmlFormat(getMaterialSample.PART_NAME)# (#xmlFormat(getMaterialSample.preserve_method)#)</dwc:preparations>
	<dwc:institutionCode>#xmlFormat(getMaterialSample.institution_acronym)#</dwc:institutionCode>
	<dwc:collectionCode>#xmlFormat(getMaterialSample.COLLECTION_CDE)#</dwc:collectionCode>
	<dwc:catalogNumber>#xmlFormat(getMaterialSample.CAT_NUM)#</dwc:catalogNumber>
	<dwc:scientificName>#xmlFormat(variables.outScientificName)#</dwc:scientificName>
	<dcterms:rightsHolder>President and Fellows of Harvard College</dcterms:rightsHolder>
	<dwciri:occurrenceID rdf:resource="#xmlFormat(variables.outOccurrenceID)#"/>
	<dwc:locality>#xmlFormat(getMaterialSample.spec_locality)#</dwc:locality>
<cfif len(getMaterialSample.country) GT 0>	<dwc:country>#xmlFormat(getMaterialSample.country)#</dwc:country>
</cfif><cfif len(getMaterialSample.state_province) GT 0>	<dwc:stateProvince>#xmlFormat(getMaterialSample.state_province)#</dwc:stateProvince>
</cfif><cfif len(getMaterialSample.county) GT 0>	<dwc:county>#xmlFormat(getMaterialSample.county)#</dwc:county>
</cfif></dwc:MaterialSample>
</rdf:RDF> </cfoutput>
</cfif><!--- end RDF/XML --->
<cfif variables.deliver IS 'text/turtle'>
<cfoutput>@prefix rdf: <http://www.w3.org/1999/02/22-rdf-syntax-ns##> .
@prefix rdfs: <http://www.w3.org/2000/01/rdf-schema##> .
@prefix dwc: <http://rs.tdwg.org/dwc/terms/> .
@prefix dwciri: <http://rs.tdwg.org/dwc/iri/> .
@prefix dcterms: <http://purl.org/dc/terms/> .
<https://mczbase.mcz.harvard.edu/uuid/#variables.rdfEscape.escapeForIri(variables.uuid)#>
   a dwc:MaterialSample;
	dwc:materialSampleID "#variables.rdfEscape.escapeForTurtle(variables.uuid)#";
	dwc:preparations "#variables.rdfEscape.escapeForTurtle(getMaterialSample.PART_NAME)# (#variables.rdfEscape.escapeForTurtle(getMaterialSample.preserve_method)#)";
	dwc:institutionCode "#variables.rdfEscape.escapeForTurtle(getMaterialSample.institution_acronym)#";
	dwc:collectionCode "#variables.rdfEscape.escapeForTurtle(getMaterialSample.COLLECTION_CDE)#";
	dwc:catalogNumber "#variables.rdfEscape.escapeForTurtle(getMaterialSample.CAT_NUM)#";
	dwc:scientificName "#variables.rdfEscape.escapeForTurtle(variables.outScientificName)#";
	dwciri:occurrenceID <#variables.rdfEscape.escapeForIri(variables.outOccurrenceID)#>;
	dwc:locality "#variables.rdfEscape.escapeForTurtle(getMaterialSample.spec_locality)#";
<cfif len(getMaterialSample.country) GT 0>	dwc:country "#variables.rdfEscape.escapeForTurtle(getMaterialSample.country)#";
</cfif><cfif len(getMaterialSample.state_province) GT 0>	dwc:stateProvince "#variables.rdfEscape.escapeForTurtle(getMaterialSample.state_province)#";
</cfif><cfif len(getMaterialSample.county) GT 0>	dwc:county "#variables.rdfEscape.escapeForTurtle(getMaterialSample.county)#";
</cfif>	dcterms:rightsHolder "President and Fellows of Harvard College".
</cfoutput>
</cfif><!--- end Turtle --->
<cfif variables.deliver IS 'application/ld+json'>
<cfoutput>{
  "@context": { 
     "dwc": "http://rs.tdwg.org/dwc/terms/",
     "dwciri": "http://rs.tdwg.org/dwc/iri/",
     "dcterms": "http://purl.org/dc/terms/"
  },
  "@id": "https://mczbase.mcz.harvard.edu/uuid/#variables.rdfEscape.escapeForJson(variables.uuid)#",
  "@type":"dwc:MaterialSample",
  "dwc:materialSampleID": "#variables.rdfEscape.escapeForJson(variables.uuid)#",
  "dwc:preparations": "#variables.rdfEscape.escapeForJson(getMaterialSample.PART_NAME)# (#variables.rdfEscape.escapeForJson(getMaterialSample.preserve_method)#)",
  "dwc:institutionCode": "#variables.rdfEscape.escapeForJson(getMaterialSample.institution_acronym)#",
  "dwc:collectionCode": "#variables.rdfEscape.escapeForJson(getMaterialSample.COLLECTION_CDE)#",
  "dwc:catalogNumber": "#variables.rdfEscape.escapeForJson(getMaterialSample.CAT_NUM)#",
  "dwc:scientificName": "#variables.rdfEscape.escapeForJson(variables.outScientificName)#",
  "dwciri:occurrenceID": { "@id": "#variables.rdfEscape.escapeForJson(variables.outOccurrenceID)#" },
  "dwc:locality": "#variables.rdfEscape.escapeForJson(getMaterialSample.spec_locality)#",
<cfif len(getMaterialSample.country) GT 0>  "dwc:country": "#variables.rdfEscape.escapeForJson(getMaterialSample.country)#",
</cfif><cfif len(getMaterialSample.state_province) GT 0>  "dwc:stateProvince": "#variables.rdfEscape.escapeForJson(getMaterialSample.state_province)#",
</cfif><cfif len(getMaterialSample.county) GT 0>  "dwc:county": "#variables.rdfEscape.escapeForJson(getMaterialSample.county)#",
</cfif>  "dcterms:rightsHolder": "President and Fellows of Harvard College"
}
</cfoutput>
</cfif><!--- end JSON-LD --->
</cfloop>
