<!--- rdf/Occurrence.cfm

Copyright 2019-2026 President and Fellows of Harvard College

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
<!--- RDF delivery of dwc:Occurrence records (both cataloged items and specimen parts with identification histories) from MCZbase --->
<!--- Escaping for the values written into each serialization below lives in a shared
	component, which the other linked data templates use too.  Instantiated rather than
	included: this page sets its content type with cfheader, which does not reset the output
	buffer, so an include's whitespace would land in a document that has to parse. --->
<cfset variables.rdfEscape = createObject("component","rdf.component.public")>
<!--- Places below the decimal point to render dec_lat and dec_long to when the georeference does
	not state a precision of its own. --->
<cfset COORDINATE_PRECISION_DEFAULT = 5>
<cfset referencedRecordDeleted = false>
<cfif NOT isDefined("deliver")>
	<cfset deliver = 'application/rdf+xml'>
	<cfheader name="Vary" value="Accept">
	<cftry>
		<cfset accept = GetHttpRequestData().Headers['accept'] >
	<cfcatch>
		<cfset accept = "application/rdf+xml">
	</cfcatch>
	</cftry>
<cfelse>
	<cfset accept = deliver>
	<cfif accept IS "json" OR accept IS "json-ld">
		<cfset accept = "application/ld+json">
	<cfelseif accept IS "turtle">
		<cfset accept = "text/turtle">
	</cfif>
</cfif>
<!--- support direct request for page without paramters for testing, returns as if lookup=guid, guid=MCZ:IP:100000 --->
<cfif NOT isDefined("lookup")>
	<cfset lookup = "guid">
</cfif>
<cfset lookupDetermination = false>
<cfif lookup EQ "guid">
	<cfif NOT isdefined("guid")>
		<cfset guid="MCZ:IP:100000">
	</cfif>
<cfelseif lookup EQ "uuid">
	<cfif NOT isDefined("uuid")>
		<cfset uuid = "">
	</cfif>
	<cfquery name="lookupUUID" datasource="cf_dbuser" timeout="#Application.short_timeout#">
		SELECT target_table, guid_our_thing_id, co_collection_object_id, guid_is_a, disposition, assembled_resolvable,
			TO_CHAR(last_modified, 'YYYY-MM-DD"T"HH24:MI:SS"Z"') AS xsd_modified
		FROM guid_our_thing
		<!--- Compared without regard to case: existing rows hold identifiers in both cases.  The
			value is uppercased in ColdFusion rather than in SQL because a bind inside upper()
			leaves this driver without a column type to resolve the parameter against. --->
		WHERE upper(local_identifier) = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ucase(uuid)#">
			AND scheme = 'urn' 
			AND type = 'uuid'
	</cfquery>
	<!--- if target table is coll_object and guid_is_a is occurrenceID then lookup institution code, collection code, cat num and redirect to /guid/ --->
	<cfif lookupUUID.recordcount EQ 0>
		<cfthrow message="UUID not found" detail="No record found in guid_our_thing table for UUID #uuid#">
	<cfelseif lookupUUID.recordcount GT 0>
		<cfif lookupUUID.disposition IS "exists" AND lookupUUID.target_table IS "COLL_OBJECT" AND lookupUUID.guid_is_a IS "occurrenceID">
			<!--- lookup the cataloged item for the occurrence and redirect to it with /guid/{institution_code}:{collection_code}:{catalog_number} --->
			<!--- type of coll_object should be "SP", check this and lookup from parent cataloged item --->
			<cfquery name="getCatItem" datasource="uam_god" timeout="#Application.short_timeout#" result="getCatItem.result">
				SELECT coll_object.coll_object_type, 
					coll.institution_acronym || ':' || coll.collection_cde || ':' || ci.cat_num guid
				FROM coll_object 
				left join specimen_part on coll_object.collection_object_id = specimen_part.collection_object_id
				left join cataloged_item ci on specimen_part.derived_from_cat_item = ci.collection_object_id
				LEFT JOIN collection coll ON ci.collection_id = coll.collection_id
				WHERE coll_object.collection_object_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#lookupUUID.co_collection_object_id#">
			</cfquery>
			<cfset guid = getCatItem.guid>
			<cfset lookupDetermination = true>
		<cfelseif lookupUUID.disposition IS "exists" AND lookupUUID.target_table IS "SPECIMEN_PART" AND lookupUUID.guid_is_a IS "materialSampleID">
			<!--- use materialSampleID RDF handler --->
			<cfinclude template="/rdf/MaterialSample.cfm">
			<cfabort>
		<cfelseif lookupUUID.disposition IS "deleted">
			<cfset referencedRecordDeleted = true>
		<cfelse>
			<cfthrow message = "unsupported dispostion or other condition">
		</cfif>
	</cfif>
<cfelse>
	<cfthrow message="Unknown Lookup Type"> 
</cfif>
<cfsilent><cfinclude template="/shared/component/contentNegotiation.cfc" runOnce="true"></cfsilent>
<cfset deliver = negotiateMediaType(accept, "application/rdf+xml,text/turtle,application/ld+json", "application/rdf+xml")>

<cfheader name="Content-type" value=#deliver# >

<cfif referencedRecordDeleted>
<cfif deliver IS 'application/rdf+xml'>
<cfoutput><rdf:RDF
  xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns##"
  xmlns:dwc="http://rs.tdwg.org/dwc/terms/"
  xmlns:prov="http://www.w3.org/ns/prov##"
  xmlns:xsd="http://www.w3.org/2001/XMLSchema##"
>
  <dwc:Occurrence rdf:about="#xmlFormat(lookupUUID.assembled_resolvable)#">
    <prov:invalidatedAtTime rdf:datatype="xsd:dateTime">#xmlFormat(lookupUUID.xsd_modified)#</prov:invalidatedAtTime>
    <prov:wasInvalidatedBy rdf:resource="##deleteActivity"/>
  </dwc:Occurrence>

  <prov:Activity rdf:about="##deleteActivity">
    <prov:endedAtTime rdf:datatype="xsd:dateTime">#xmlFormat(lookupUUID.xsd_modified)#</prov:endedAtTime>
    <prov:type>deletion</prov:type>
  </prov:Activity>
</rdf:RDF>
</cfoutput>
<cfabort>
<cfelseif deliver IS 'text/turtle'>
<cfoutput>@prefix dwc: <http://rs.tdwg.org/dwc/terms/> .
@prefix prov: <http://www.w3.org/ns/prov##> .
@prefix xsd: <http://www.w3.org/2001/XMLSchema##> .

<#variables.rdfEscape.escapeForIri(lookupUUID.assembled_resolvable)#> a dwc:Occurrence ;
    prov:invalidatedAtTime "#variables.rdfEscape.escapeForTurtle(lookupUUID.xsd_modified)#"^^xsd:dateTime ;
    prov:wasInvalidatedBy <##deleteActivity> .

<##deleteActivity> a prov:Activity ;
    prov:endedAtTime "#variables.rdfEscape.escapeForTurtle(lookupUUID.xsd_modified)#"^^xsd:dateTime ;
    prov:type "deletion" .
</cfoutput>
<cfabort>
<cfelseif deliver IS 'application/ld+json'>
<cfoutput>{
  "@context": { 
	  "dwc": "http://rs.tdwg.org/dwc/terms/",
	  "prov": "http://www.w3.org/ns/prov##",
	  "xsd": "http://www.w3.org/2001/XMLSchema##"
  },
  "@graph": [
    {
      "@id": "#variables.rdfEscape.escapeForJson(lookupUUID.assembled_resolvable)#",
      "@type":"dwc:Occurrence",
      "prov:invalidatedAtTime": {
        "@value": "#variables.rdfEscape.escapeForJson(lookupUUID.xsd_modified)#",
        "@type": "xsd:dateTime"
      },
      "prov:wasInvalidatedBy": {
        "@id": "##deleteActivity"
      }
    },
    {
      "@id": "##deleteActivity",
      "@type":"prov:Activity",
      "prov:endedAtTime": {
         "@value": "#variables.rdfEscape.escapeForJson(lookupUUID.xsd_modified)#",
         "@type": "xsd:dateTime"
      },
      "prov:type":"deletion"
    }
  ]
}
</cfoutput>
<cfabort>
</cfif><!--- end deliver choices --->
</cfif><!--- end referencedRecordDeleted --->

<cfset singleOccurrence = true>
<cfset scientificName = "">
<cfset dateIdentified = "">
<cfset identifiedby = "">
<cfset identifiedByID = "">
<cfset taxonid = "">
<cfset scientificnameid = "">
<cfset author_text = "">
<cfset kingdom = "">
<cfset phylum = "">
<cfset phylclass = "">
<cfset phylorder = "">
<cfset superfamily = "">
<cfset family = "">
<cfset subfamily = "">
<cfset tribe = "">
<cfset genus = "">
<cfset nomenclatural_code = "">
<cfset identification_id = "">
<cfif lookup EQ "guid">
	<cfquery name="checkMultiple" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		SELECT count(distinct identification.collection_object_id) ct
		FROM specimen_part 
			join <cfif ucase(#session.flatTableName#) EQ 'FLAT'>FLAT<cfelse>FILTERED_FLAT</cfif> flat on specimen_part.derived_from_cat_item = flat.collection_object_id
			join identification on specimen_part.collection_object_id = identification.collection_object_id
		WHERE
			flat.guid = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#guid#">
	</cfquery>
	<cfif checkMultiple.ct GT 0>
		<cfset singleOccurrence = false>
	</cfif>
<cfelse>
	<cfquery name="checkMultiple" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		SELECT count(distinct identification.collection_object_id) ct
		FROM coll_object 
			left join specimen_part on coll_object.collection_object_id = specimen_part.collection_object_id
			left join cataloged_item ci on specimen_part.derived_from_cat_item = ci.collection_object_id
			left join specimen_part sp2 on ci.collection_object_id = sp2.derived_from_cat_item
			join identification on sp2.collection_object_id = identification.collection_object_id
		WHERE
			coll_object.collection_object_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#lookupUUID.co_collection_object_id#">
	</cfquery>
	<cfif checkMultiple.ct GT 0>
		<cfset singleOccurrence = false>
		<cfquery name="getCurrentIdentificationSP" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" timeout="#Application.short_timeout#">
			SELECT scientific_name, taxa_formula, identification_id, made_date,
				concatidagent(identification_id) as identified_by, get_sole_determiner_guid(identification.collection_object_id) as identified_by_id
			FROM identification
			WHERE collection_object_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#lookupUUID.co_collection_object_id#">
			   AND accepted_id_fg = 1
		</cfquery>
		<cfif getCurrentIdentificationSP.recordCount GT 0>
			<cfset scientificName = getCurrentIdentificationSP.scientific_name>
			<cfset dateIdentified = dateFormat(getCurrentIdentificationSP.made_date, "yyyy-mm-dd")>
			<cfset identifiedBy = getCurrentIdentificationSP.identified_by>
			<cfset identifiedByID = getCurrentIdentificationSP.identified_by_id>
			<cfset identification_id = getCurrentIdentificationSP.identification_id>
			<cfif NOT getCurrentIdentificationSP.taxa_formula CONTAINS 'B'>
				<!--- lookup taxonomy from the sole taxon in the identification --->
				<cfquery name="getTaxonomy" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" timeout="#Application.short_timeout#">
					SELECT taxonomy.taxon_name_id, taxonid, scientificnameid, author_text,
						kingdom, phylum, phylclass, phylorder, superfamily, family, subfamily,
						tribe, genus, nomenclatural_code
					FROM
						identification_taxonomy	
						join taxonomy on identification_taxonomy.taxon_name_id = taxonomy.taxon_name_id
					WHERE identification_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#getCurrentIdentificationSP.identification_id#">
				</cfquery>
				<cfif getTaxonomy.recordcount EQ 1>
					<cfset taxonid = getTaxonomy.taxonid>
					<cfset scientificnameid = getTaxonomy.scientificnameid>
					<cfset author_text = getTaxonomy.author_text>
					<cfset kingdom = getTaxonomy.kingdom>
					<cfset phylum = getTaxonomy.phylum>
					<cfset phylclass = getTaxonomy.phylclass>
					<cfset phylorder = getTaxonomy.phylorder>
					<cfset superfamily = getTaxonomy.superfamily>
					<cfset family = getTaxonomy.family>
					<cfset subfamily = getTaxonomy.subfamily>
					<cfset tribe = getTaxonomy.tribe>
					<cfset genus = getTaxonomy.genus>
					<cfset nomenclatural_code = getTaxonomy.nomenclatural_code>
				</cfif>
			</cfif>
		</cfif>
	</cfif>
</cfif>
<cfquery name="occur" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
	SELECT distinct 
		flat.collection_object_id,
		flat.cat_num, 
		flat.collection_cde, 
		<cfif lookup EQ "guid">
			'https://mczbase.mcz.harvard.edu/guid/' || flat.guid resolvable_guid, 
		<cfelse>
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#lookupUUID.assembled_resolvable#"> as resolvable_guid,
		</cfif>
		flat.basisofrecord,	
		flat.country, 
		flat.state_prov, 
		flat.county, 
		flat.spec_locality,
		flat.highergeographyid,
		<cfif singleOccurrence or lookup EQ 'guid'>
			trim(flat.scientific_name || ' ' || flat.author_text) as scientific_name,
			flat.taxonid,
			flat.scientificnameid,
			flat.identifiedby,
			flat.identifiedbyid,
			flat.made_date as date_identified,
			REPLACE(REPLACE(flat.typestatusplain,'<i>'),'</i>') AS typestatus,
			flat.author_text,
			flat.kingdom,
			flat.phylum,
			flat.phylclass,
			flat.phylorder,
			flat.superfamily,
			flat.family,
			flat.subfamily,
			flat.tribe,
			flat.genus,
			flat.nomenclatural_code,
		<cfelse>
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#scientificName#"> as scientific_name,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#taxonId#"> as taxonid,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#scientificNameId#"> as scientificnameid,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#identifiedBy#"> as identifiedby,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#identifiedByID#"> as identifiedbyid,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#dateIdentified#"> as date_identified,
			'' AS typestatus,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#author_text#"> as author_text,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#kingdom#"> as kingdom,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#phylum#"> as phylum,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#phylclass#"> as phylclass,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#phylorder#"> as phylorder,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#superfamily#"> as superfamily,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#family#"> as family,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#subfamily#"> as subfamily,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#tribe#"> as tribe,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#genus#"> as genus,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#nomenclatural_code#"> as nomenclatural_code,
		</cfif>
		flat.collectors,
		flat.recordedbyid,
		(case when began_date > '1700-01-01' then began_date else '' end) as began_date,
		(case when began_date > '1700-01-01' then ended_date else '' end) as ended_date,
		flat.geol_group,
		flat.formation,
		flat.member,
		flat.bed,
		flat.EARLIESTERAORLOWESTERATHEM,
		flat.LATESTERAORHIGHESTERATHEM,
		flat.EARLIESTPERIODORLOWESTSYSTEM,
		flat.LATESTPERIODORHIGHESTSYSTEM,
		flat.EARLIESTEPOCHORLOWESTSERIES,
		flat.LATESTEPOCHORHIGHESTSERIES,
		flat.EARLIESTAGEORLOWESTSTAGE,
		flat.LATESTAGEORHIGHESTSTAGE,
		flat.LITHOSTRATIGRAPHICTERMS,
		flat.dec_lat,
		flat.dec_long,
		flat.coordinate_precision,
		flat.datum as geodeticdatum,
		flat.coordinateuncertaintyinmeters,
		flat.georeferencedbyid,
		flat.field_num,
		flat.individualcount,
		flat.associatedsequences,
		flat.higher_geog,
		flat.continent,
		flat.waterbody,
		flat.island_group,
		flat.island,
		flat.countrycode,
		flat.verbatimlocality,
		flat.locality_remarks,
		flat.min_elev_in_m,
		flat.max_elev_in_m,
		flat.verbatimelevation,
		flat.min_depth_in_m,
		flat.max_depth_in_m,
		flat.verbatim_date,
		flat.collecting_time,
		flat.habitat,
		flat.collecting_method,
		flat.verbatimlatitude,
		flat.verbatimlongitude,
		flat.verbatimsrs,
		flat.georefmethod,
		flat.lat_long_ref_source,
		flat.lat_long_remarks,
		flat.pointradiusspatialfit,
		flat.earliesteonorlowesteonothem,
		flat.latesteonorhighesteonothem,
		flat.last_edit_date
	FROM coll_object 
		left join specimen_part on coll_object.collection_object_id = specimen_part.collection_object_id
		left join cataloged_item ci on specimen_part.derived_from_cat_item = ci.collection_object_id
		left join <cfif ucase(#session.flatTableName#) EQ 'FLAT'>FLAT<cfelse>FILTERED_FLAT</cfif> flat on ci.collection_object_id = flat.collection_object_id
	WHERE
		<cfif lookup EQ 'guid'>
			flat.guid = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#guid#"> 
		<cfelse> 
			coll_object.collection_object_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#lookupUUID.co_collection_object_id#">
		</cfif>
		and rownum < 2
</cfquery>

<cfif occur.began_date EQ occur.ended_date OR len(occur.ended_date) EQ 0>
	<cfset eventDate = occur.began_date>
<cfelse>
	<cfset eventDate = "#occur.began_date#/#occur.ended_date#">
</cfif>

<cfloop query=occur>
<cfquery name="colls" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
	SELECT 
		agentguid
	FROM
		collector
		left join agent on collector.agent_id = agent.agent_id
	WHERE
		collector.collection_object_id = <cfqueryparam CFSQLTYPE="CF_SQL_DECIMAL" value="#occur.collection_object_id#">
		and collector.collector_role = 'c'
		and agentguid is not null
	ORDER BY 
		collector.coll_order
</cfquery>
<!--- Get the parts that are material samples, but only get the parts that belong to the occurrence if multiple occurrences on specimen --->
<cfquery name="parts" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
	SELECT 
		part_name, preserve_method, 
		assembled_resolvable materialSampleID
	FROM
		specimen_part
		join guid_our_thing on specimen_part.collection_object_id = guid_our_thing.sp_collection_object_id
	WHERE
		derived_from_cat_item = <cfqueryparam CFSQLTYPE="CF_SQL_DECIMAL" value="#occur.collection_object_id#">
		<cfif NOT singleOccurrence>
			<cfif lookup EQ "guid">
				AND specimen_part.collection_object_id not in (SELECT collection_object_id FROM identification)
			<cfelse>
				AND specimen_part.collection_object_id in (SELECT collection_object_id FROM identification where identification_id = <cfqueryparam CFSQLTYPE="CF_SQL_DECIMAL" value="#identification_id#">)
			</cfif>
		</cfif>
</cfquery>
<cfsilent>
<!--- FLAT.COORDINATE_PRECISION records how many digits below the decimal point are significant for
	dec_lat and dec_long, so the coordinates are rendered to that many places rather than to the ten
	the column stores.  A georeference that does not state one is rendered to the default above.  A
	record with no coordinates is emitted as held.  cfsilent because this page sets its content
	type with cfheader, which does not reset the output buffer. --->
<cfset variables.coordinatePrecision = COORDINATE_PRECISION_DEFAULT>
<cfif isNumeric(occur.coordinate_precision)>
	<cfset variables.coordinatePrecision = occur.coordinate_precision>
</cfif>
<cfif variables.coordinatePrecision GT 0>
	<cfset variables.coordinateMask = "0." & repeatString("0",variables.coordinatePrecision)>
<cfelse>
	<cfset variables.coordinateMask = "0">
</cfif>
<!--- MCZbase joins the levels of higher geography with ": "; Darwin Core recommends " | ". --->
<cfset variables.higherGeography = replace(occur.higher_geog, ": ", " | ", "all")>
<!--- dwc:year, dwc:month and dwc:day are given only where the event date lies within a single
	year, month or day, as in the BDQ amendment AMENDMENT_EVENT_FROM_EVENTDATE
	(710fe118-17e1-440f-b428-88ba3f547d6d); a began date taken alone would claim a day and month
	for an event known only to a range. --->
<cfset variables.eventYear = "">
<cfset variables.eventMonth = "">
<cfset variables.eventDay = "">
<cfset variables.eventEnd = occur.ended_date>
<cfif len(variables.eventEnd) EQ 0>
	<cfset variables.eventEnd = occur.began_date>
</cfif>
<cfset ISO_DATE_PATTERN = "^[0-9]{4}(-(0[1-9]|1[0-2])(-(0[1-9]|[12][0-9]|3[01]))?)?$">
<cfif REFind(ISO_DATE_PATTERN, occur.began_date) GT 0 AND REFind(ISO_DATE_PATTERN, variables.eventEnd) GT 0>
	<cfset variables.beginParts = listToArray(occur.began_date, "-")>
	<cfset variables.endParts = listToArray(variables.eventEnd, "-")>
	<cfif compare(variables.beginParts[1], variables.endParts[1]) EQ 0>
		<cfset variables.eventYear = variables.beginParts[1]>
		<cfif arrayLen(variables.beginParts) GE 2 AND arrayLen(variables.endParts) GE 2>
			<cfif compare(variables.beginParts[2], variables.endParts[2]) EQ 0>
				<cfset variables.eventMonth = variables.beginParts[2]>
				<cfif arrayLen(variables.beginParts) GE 3 AND arrayLen(variables.endParts) GE 3>
					<cfif compare(variables.beginParts[3], variables.endParts[3]) EQ 0>
						<cfset variables.eventDay = variables.beginParts[3]>
					</cfif>
				</cfif>
			</cfif>
		</cfif>
	</cfif>
</cfif>
<cfset variables.outDecLat = occur.dec_lat>
<cfset variables.outDecLong = occur.dec_long>
<!--- The sign is applied here rather than left to the mask.  A mask that got it wrong would put a
	coordinate in the opposite hemisphere without erroring, which is not a failure worth risking on
	a reading of how numberFormat treats a negative. --->
<cfif isNumeric(occur.dec_lat)>
	<cfset variables.outDecLat = numberFormat(abs(occur.dec_lat),variables.coordinateMask)>
	<cfif occur.dec_lat LT 0>
		<cfset variables.outDecLat = "-" & variables.outDecLat>
	</cfif>
</cfif>
<cfif isNumeric(occur.dec_long)>
	<cfset variables.outDecLong = numberFormat(abs(occur.dec_long),variables.coordinateMask)>
	<cfif occur.dec_long LT 0>
		<cfset variables.outDecLong = "-" & variables.outDecLong>
	</cfif>
</cfif>
</cfsilent>
<cfif deliver IS 'application/rdf+xml'>
<cfoutput><rdf:RDF
  xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns##"
  xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema##"
  xmlns:dwc="http://rs.tdwg.org/dwc/terms/"
  xmlns:dwciri="http://rs.tdwg.org/dwc/iri/"
  xmlns:dcterms="http://purl.org/dc/terms/"
  >
<dwc:Occurrence rdf:about="#xmlFormat(resolvable_guid)#">
   <dwc:institutionCode>MCZ</dwc:institutionCode>
<cfif variables.rdfEscape.hasValue(collection_cde)>   <dwc:collectionCode>#xmlFormat(collection_cde)#</dwc:collectionCode>
</cfif><cfif variables.rdfEscape.hasValue(cat_num)>   <dwc:catalogNumber>#xmlFormat(cat_num)#</dwc:catalogNumber>
</cfif><cfif variables.rdfEscape.hasValue(basisofrecord)>   <dwc:basisOfRecord>#xmlFormat(basisofrecord)#</dwc:basisOfRecord>
</cfif>   <dcterms:rightsHolder>President and Fellows of Harvard College</dcterms:rightsHolder>
<cfif variables.rdfEscape.hasValue(scientific_name)>   <dwc:scientificName>#xmlFormat(scientific_name)#</dwc:scientificName>
</cfif><cfif variables.rdfEscape.hasValue(author_text)>   <dwc:scientificNameAuthorship>#xmlFormat(author_text)#</dwc:scientificNameAuthorship>
</cfif><cfif variables.rdfEscape.hasValue(taxonid)>   <dwc:taxonID>#xmlFormat(taxonid)#</dwc:taxonID>
</cfif><cfif variables.rdfEscape.hasValue(scientificnameid)>   <dwc:scientificNameID>#xmlFormat(scientificnameid)#</dwc:scientificNameID>
</cfif><cfif variables.rdfEscape.hasValue(occur.kingdom)>   <dwc:kingdom>#xmlFormat(occur.kingdom)#</dwc:kingdom>
</cfif><cfif variables.rdfEscape.hasValue(occur.phylum)>   <dwc:phylum>#xmlFormat(occur.phylum)#</dwc:phylum>
</cfif><cfif variables.rdfEscape.hasValue(occur.phylclass)>   <dwc:class>#xmlFormat(occur.phylclass)#</dwc:class>
</cfif><cfif variables.rdfEscape.hasValue(occur.phylorder)>   <dwc:order>#xmlFormat(occur.phylorder)#</dwc:order>
</cfif><cfif variables.rdfEscape.hasValue(occur.superfamily)>   <dwc:superfamily>#xmlFormat(occur.superfamily)#</dwc:superfamily>
</cfif><cfif variables.rdfEscape.hasValue(occur.family)>   <dwc:family>#xmlFormat(occur.family)#</dwc:family>
</cfif><cfif variables.rdfEscape.hasValue(occur.subfamily)>   <dwc:subfamily>#xmlFormat(occur.subfamily)#</dwc:subfamily>
</cfif><cfif variables.rdfEscape.hasValue(occur.tribe)>   <dwc:tribe>#xmlFormat(occur.tribe)#</dwc:tribe>
</cfif><cfif variables.rdfEscape.hasValue(occur.genus)>   <dwc:genus>#xmlFormat(occur.genus)#</dwc:genus>
</cfif><cfif variables.rdfEscape.hasValue(occur.nomenclatural_code)>   <dwc:nomenclaturalCode>#xmlFormat(occur.nomenclatural_code)#</dwc:nomenclaturalCode>
</cfif><cfif variables.rdfEscape.hasValue(identifiedby)>   <dwc:identifiedBy>#xmlFormat(identifiedby)#</dwc:identifiedBy>
</cfif><cfif variables.rdfEscape.hasValue(identifiedbyid)>   <dwciri:identifiedBy rdf:resource="#xmlFormat(identifiedbyid)#"/>
</cfif><cfif variables.rdfEscape.hasValue(date_identified)>   <dwc:dateIdentified>#xmlFormat(date_identified)#</dwc:dateIdentified>
</cfif><cfif variables.rdfEscape.hasValue(typestatus)>   <dwc:typeStatus>#xmlFormat(typestatus)#</dwc:typeStatus>
</cfif><cfif singleOccurrence AND variables.rdfEscape.hasValue(occur.individualcount)>   <dwc:individualCount>#xmlFormat(occur.individualcount)#</dwc:individualCount>
</cfif><cfif variables.rdfEscape.hasValue(occur.associatedsequences)>   <dwc:associatedSequences>#xmlFormat(occur.associatedsequences)#</dwc:associatedSequences>
</cfif><cfif variables.rdfEscape.hasValue(occur.highergeographyid)>   <dwc:higherGeographyID>#xmlFormat(occur.highergeographyid)#</dwc:higherGeographyID>
</cfif><cfif variables.rdfEscape.hasValue(variables.higherGeography)>   <dwc:higherGeography>#xmlFormat(variables.higherGeography)#</dwc:higherGeography>
</cfif><cfif variables.rdfEscape.hasValue(occur.continent)>   <dwc:continent>#xmlFormat(occur.continent)#</dwc:continent>
</cfif><cfif variables.rdfEscape.hasValue(occur.waterbody)>   <dwc:waterBody>#xmlFormat(occur.waterbody)#</dwc:waterBody>
</cfif><cfif variables.rdfEscape.hasValue(occur.island_group)>   <dwc:islandGroup>#xmlFormat(occur.island_group)#</dwc:islandGroup>
</cfif><cfif variables.rdfEscape.hasValue(occur.island)>   <dwc:island>#xmlFormat(occur.island)#</dwc:island>
</cfif><cfif variables.rdfEscape.hasValue(occur.countrycode)>   <dwc:countryCode>#xmlFormat(occur.countrycode)#</dwc:countryCode>
</cfif><cfif variables.rdfEscape.hasValue(occur.county)>   <dwc:county>#xmlFormat(occur.county)#</dwc:county>
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimlocality)>   <dwc:verbatimLocality>#xmlFormat(occur.verbatimlocality)#</dwc:verbatimLocality>
</cfif><cfif variables.rdfEscape.hasValue(occur.locality_remarks)>   <dwc:locationRemarks>#xmlFormat(occur.locality_remarks)#</dwc:locationRemarks>
</cfif><cfif variables.rdfEscape.hasValue(occur.min_elev_in_m)>   <dwc:minimumElevationInMeters>#xmlFormat(occur.min_elev_in_m)#</dwc:minimumElevationInMeters>
</cfif><cfif variables.rdfEscape.hasValue(occur.max_elev_in_m)>   <dwc:maximumElevationInMeters>#xmlFormat(occur.max_elev_in_m)#</dwc:maximumElevationInMeters>
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimelevation)>   <dwc:verbatimElevation>#xmlFormat(occur.verbatimelevation)#</dwc:verbatimElevation>
</cfif><cfif variables.rdfEscape.hasValue(occur.min_depth_in_m)>   <dwc:minimumDepthInMeters>#xmlFormat(occur.min_depth_in_m)#</dwc:minimumDepthInMeters>
</cfif><cfif variables.rdfEscape.hasValue(occur.max_depth_in_m)>   <dwc:maximumDepthInMeters>#xmlFormat(occur.max_depth_in_m)#</dwc:maximumDepthInMeters>
</cfif><cfif variables.rdfEscape.hasValue(country)>   <dwc:country>#xmlFormat(country)#</dwc:country>
</cfif><cfif variables.rdfEscape.hasValue(state_prov)>   <dwc:stateProvince>#xmlFormat(state_prov)#</dwc:stateProvince>
</cfif><cfif variables.rdfEscape.hasValue(spec_locality)>   <dwc:locality>#xmlFormat(spec_locality)#</dwc:locality>
</cfif><cfif variables.rdfEscape.hasValue(collectors)>   <dwc:recordedBy>#xmlFormat(collectors)#</dwc:recordedBy>
</cfif><cfif colls.recordcount GT 0><cfloop query="colls">   <dwciri:recordedBy rdf:resource="#xmlFormat(colls.agentguid)#"/>
</cfloop></cfif><cfif variables.rdfEscape.hasValue(eventDate)>   <dwc:eventDate>#xmlFormat(eventDate)#</dwc:eventDate>
</cfif><cfif variables.rdfEscape.hasValue(variables.eventDay)>   <dwc:day>#xmlFormat(variables.eventDay)#</dwc:day>
</cfif><cfif variables.rdfEscape.hasValue(variables.eventMonth)>   <dwc:month>#xmlFormat(variables.eventMonth)#</dwc:month>
</cfif><cfif variables.rdfEscape.hasValue(variables.eventYear)>   <dwc:year>#xmlFormat(variables.eventYear)#</dwc:year>
</cfif><cfif variables.rdfEscape.hasValue(variables.outDecLat)>   <dwc:decimalLatitude>#xmlFormat(variables.outDecLat)#</dwc:decimalLatitude>
</cfif><cfif variables.rdfEscape.hasValue(variables.outDecLong)>   <dwc:decimalLongitude>#xmlFormat(variables.outDecLong)#</dwc:decimalLongitude>
</cfif><cfif variables.rdfEscape.hasValue(geodeticdatum)>   <dwc:geodeticDatum>#xmlFormat(geodeticdatum)#</dwc:geodeticDatum>
</cfif><cfif variables.rdfEscape.hasValue(coordinateuncertaintyinmeters)>   <dwc:coordinateUncertaintyInMeters>#xmlFormat(coordinateuncertaintyinmeters)#</dwc:coordinateUncertaintyInMeters>
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatim_date)>   <dwc:verbatimEventDate>#xmlFormat(occur.verbatim_date)#</dwc:verbatimEventDate>
</cfif><cfif variables.rdfEscape.hasValue(occur.collecting_time)>   <dwc:eventTime>#xmlFormat(occur.collecting_time)#</dwc:eventTime>
</cfif><cfif variables.rdfEscape.hasValue(occur.field_num)>   <dwc:fieldNumber>#xmlFormat(occur.field_num)#</dwc:fieldNumber>
</cfif><cfif variables.rdfEscape.hasValue(occur.habitat)>   <dwc:habitat>#xmlFormat(occur.habitat)#</dwc:habitat>
</cfif><cfif variables.rdfEscape.hasValue(occur.collecting_method)>   <dwc:samplingProtocol>#xmlFormat(occur.collecting_method)#</dwc:samplingProtocol>
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimlatitude)>   <dwc:verbatimLatitude>#xmlFormat(occur.verbatimlatitude)#</dwc:verbatimLatitude>
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimlongitude)>   <dwc:verbatimLongitude>#xmlFormat(occur.verbatimlongitude)#</dwc:verbatimLongitude>
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimsrs)>   <dwc:verbatimSRS>#xmlFormat(occur.verbatimsrs)#</dwc:verbatimSRS>
</cfif><cfif variables.rdfEscape.hasValue(occur.georefmethod)>   <dwc:georeferenceProtocol>#xmlFormat(occur.georefmethod)#</dwc:georeferenceProtocol>
</cfif><cfif variables.rdfEscape.hasValue(occur.lat_long_ref_source)>   <dwc:georeferenceSources>#xmlFormat(occur.lat_long_ref_source)#</dwc:georeferenceSources>
</cfif><cfif variables.rdfEscape.hasValue(occur.lat_long_remarks)>   <dwc:georeferenceRemarks>#xmlFormat(occur.lat_long_remarks)#</dwc:georeferenceRemarks>
</cfif><cfif variables.rdfEscape.hasValue(occur.pointradiusspatialfit)>   <dwc:pointRadiusSpatialFit>#xmlFormat(occur.pointradiusspatialfit)#</dwc:pointRadiusSpatialFit>
</cfif><cfif variables.rdfEscape.hasValue(georeferencedbyid)>   <dwciri:georeferencedBy rdf:resource="#xmlFormat(georeferencedbyid)#"/>
</cfif><cfif basisofrecord IS "FossilSpecimen"><cfif variables.rdfEscape.hasValue(geol_group)>   <dwc:group>#xmlFormat(geol_group)#</dwc:group>
</cfif><cfif variables.rdfEscape.hasValue(formation)>   <dwc:formation>#xmlFormat(formation)#</dwc:formation>
</cfif><cfif variables.rdfEscape.hasValue(member)>   <dwc:member>#xmlFormat(member)#</dwc:member>
</cfif><cfif variables.rdfEscape.hasValue(bed)>   <dwc:bed>#xmlFormat(bed)#</dwc:bed>
</cfif><cfif variables.rdfEscape.hasValue(lithostratigraphicterms)>   <dwc:lithostratigraphicTerms>#xmlFormat(lithostratigraphicterms)#</dwc:lithostratigraphicTerms>
</cfif><cfif variables.rdfEscape.hasValue(occur.earliesteonorlowesteonothem)>   <dwc:earliestEonOrLowestEonothem>#xmlFormat(occur.earliesteonorlowesteonothem)#</dwc:earliestEonOrLowestEonothem>
</cfif><cfif variables.rdfEscape.hasValue(occur.latesteonorhighesteonothem)>   <dwc:latestEonOrHighestEonothem>#xmlFormat(occur.latesteonorhighesteonothem)#</dwc:latestEonOrHighestEonothem>
</cfif><cfif variables.rdfEscape.hasValue(earliesteraorlowesterathem)>   <dwc:earliestEraOrLowestErathem>#xmlFormat(earliesteraorlowesterathem)#</dwc:earliestEraOrLowestErathem>
</cfif><cfif variables.rdfEscape.hasValue(latesteraorhighesterathem)>   <dwc:latestEraOrHighestErathem>#xmlFormat(latesteraorhighesterathem)#</dwc:latestEraOrHighestErathem>
</cfif><cfif variables.rdfEscape.hasValue(earliestperiodorlowestsystem)>   <dwc:earliestPeriodOrLowestSystem>#xmlFormat(earliestperiodorlowestsystem)#</dwc:earliestPeriodOrLowestSystem>
</cfif><cfif variables.rdfEscape.hasValue(latestperiodorhighestsystem)>   <dwc:latestPeriodOrHighestSystem>#xmlFormat(latestperiodorhighestsystem)#</dwc:latestPeriodOrHighestSystem>
</cfif><cfif variables.rdfEscape.hasValue(earliestepochorlowestseries)>   <dwc:earliestEpochOrLowestSeries>#xmlFormat(earliestepochorlowestseries)#</dwc:earliestEpochOrLowestSeries>
</cfif><cfif variables.rdfEscape.hasValue(latestepochorhighestseries)>   <dwc:latestEpochOrHighestSeries>#xmlFormat(latestepochorhighestseries)#</dwc:latestEpochOrHighestSeries>
</cfif><cfif variables.rdfEscape.hasValue(earliestageorloweststage)>   <dwc:earliestAgeOrLowestStage>#xmlFormat(earliestageorloweststage)#</dwc:earliestAgeOrLowestStage>
</cfif><cfif variables.rdfEscape.hasValue(latestageorhigheststage)>   <dwc:latestAgeOrHighestStage>#xmlFormat(latestageorhigheststage)#</dwc:latestAgeOrHighestStage>
</cfif></cfif>
<cfif parts.recordcount GT 0><cfloop query="parts">
	<dwciri:materialSampleID rdf:resource="#xmlFormat(parts.materialSampleID)#"/>
</cfloop></cfif>
   <dcterms:modified rdf:datatype="http://www.w3.org/2001/XMLSchema##dateTime">#dateformat(last_edit_date, "yyyy-mm-dd")#T#timeformat(last_edit_date, "HH:mm:ss")#</dcterms:modified>
</dwc:Occurrence>
<cfif parts.recordcount GT 0><cfloop query="parts">
<dwc:MaterialSample rdf:about="#xmlFormat(parts.materialSampleID)#">
	<dwc:preparations>#xmlFormat(parts.part_name)# (#xmlFormat(parts.preserve_method)#)</dwc:preparations>
</dwc:MaterialSample>
</cfloop></cfif>
</rdf:RDF> </cfoutput>
</cfif><!--- RDF/XML --->
<cfif deliver IS 'text/turtle'>
<cfoutput>@prefix rdf: <http://www.w3.org/1999/02/22-rdf-syntax-ns##> .
@prefix rdfs: <http://www.w3.org/2000/01/rdf-schema##> .
@prefix dwc: <http://rs.tdwg.org/dwc/terms/> .
@prefix dwciri: <http://rs.tdwg.org/dwc/iri/> .
@prefix dcterms: <http://purl.org/dc/terms/> .
@prefix xsd: <http://www.w3.org/2001/XMLSchema##> .
<#variables.rdfEscape.escapeForIri(resolvable_guid)#>
   a dwc:Occurrence;
   dwc:institutionCode "MCZ";
<cfif variables.rdfEscape.hasValue(collection_cde)>   dwc:collectionCode "#variables.rdfEscape.escapeForTurtle(collection_cde)#";
</cfif><cfif variables.rdfEscape.hasValue(cat_num)>   dwc:catalogNumber "#variables.rdfEscape.escapeForTurtle(cat_num)#";
</cfif><cfif variables.rdfEscape.hasValue(basisofrecord)>   dwc:basisOfRecord "#variables.rdfEscape.escapeForTurtle(basisofrecord)#";
</cfif>   dcterms:rightsHolder "President and Fellows of Harvard College";
<cfif variables.rdfEscape.hasValue(scientific_name)>   dwc:scientificName "#variables.rdfEscape.escapeForTurtle(scientific_name)#";
</cfif><cfif variables.rdfEscape.hasValue(author_text)>   dwc:scientificNameAuthorship "#variables.rdfEscape.escapeForTurtle(author_text)#";
</cfif><cfif variables.rdfEscape.hasValue(taxonid)>   dwc:taxonID "#variables.rdfEscape.escapeForTurtle(taxonid)#";
</cfif><cfif variables.rdfEscape.hasValue(scientificnameid)>   dwc:scientificNameID "#variables.rdfEscape.escapeForTurtle(scientificnameid)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.kingdom)>   dwc:kingdom "#variables.rdfEscape.escapeForTurtle(occur.kingdom)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.phylum)>   dwc:phylum "#variables.rdfEscape.escapeForTurtle(occur.phylum)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.phylclass)>   dwc:class "#variables.rdfEscape.escapeForTurtle(occur.phylclass)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.phylorder)>   dwc:order "#variables.rdfEscape.escapeForTurtle(occur.phylorder)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.superfamily)>   dwc:superfamily "#variables.rdfEscape.escapeForTurtle(occur.superfamily)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.family)>   dwc:family "#variables.rdfEscape.escapeForTurtle(occur.family)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.subfamily)>   dwc:subfamily "#variables.rdfEscape.escapeForTurtle(occur.subfamily)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.tribe)>   dwc:tribe "#variables.rdfEscape.escapeForTurtle(occur.tribe)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.genus)>   dwc:genus "#variables.rdfEscape.escapeForTurtle(occur.genus)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.nomenclatural_code)>   dwc:nomenclaturalCode "#variables.rdfEscape.escapeForTurtle(occur.nomenclatural_code)#";
</cfif><cfif variables.rdfEscape.hasValue(identifiedby)>   dwc:identifiedBy "#variables.rdfEscape.escapeForTurtle(identifiedby)#";
</cfif><cfif variables.rdfEscape.hasValue(identifiedbyid)>   dwciri:identifiedBy <#variables.rdfEscape.escapeForIri(identifiedbyid)#>;
</cfif><cfif variables.rdfEscape.hasValue(date_identified)>   dwc:dateIdentified "#variables.rdfEscape.escapeForTurtle(date_identified)#";
</cfif><cfif variables.rdfEscape.hasValue(typestatus)>   dwc:typeStatus "#variables.rdfEscape.escapeForTurtle(typeStatus)#";
</cfif><cfif singleOccurrence AND variables.rdfEscape.hasValue(occur.individualcount)>   dwc:individualCount "#variables.rdfEscape.escapeForTurtle(occur.individualcount)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.associatedsequences)>   dwc:associatedSequences "#variables.rdfEscape.escapeForTurtle(occur.associatedsequences)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.highergeographyid)>   dwc:higherGeographyID "#variables.rdfEscape.escapeForTurtle(occur.highergeographyid)#";
</cfif><cfif variables.rdfEscape.hasValue(variables.higherGeography)>   dwc:higherGeography "#variables.rdfEscape.escapeForTurtle(variables.higherGeography)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.continent)>   dwc:continent "#variables.rdfEscape.escapeForTurtle(occur.continent)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.waterbody)>   dwc:waterBody "#variables.rdfEscape.escapeForTurtle(occur.waterbody)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.island_group)>   dwc:islandGroup "#variables.rdfEscape.escapeForTurtle(occur.island_group)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.island)>   dwc:island "#variables.rdfEscape.escapeForTurtle(occur.island)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.countrycode)>   dwc:countryCode "#variables.rdfEscape.escapeForTurtle(occur.countrycode)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.county)>   dwc:county "#variables.rdfEscape.escapeForTurtle(occur.county)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimlocality)>   dwc:verbatimLocality "#variables.rdfEscape.escapeForTurtle(occur.verbatimlocality)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.locality_remarks)>   dwc:locationRemarks "#variables.rdfEscape.escapeForTurtle(occur.locality_remarks)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.min_elev_in_m)>   dwc:minimumElevationInMeters "#variables.rdfEscape.escapeForTurtle(occur.min_elev_in_m)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.max_elev_in_m)>   dwc:maximumElevationInMeters "#variables.rdfEscape.escapeForTurtle(occur.max_elev_in_m)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimelevation)>   dwc:verbatimElevation "#variables.rdfEscape.escapeForTurtle(occur.verbatimelevation)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.min_depth_in_m)>   dwc:minimumDepthInMeters "#variables.rdfEscape.escapeForTurtle(occur.min_depth_in_m)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.max_depth_in_m)>   dwc:maximumDepthInMeters "#variables.rdfEscape.escapeForTurtle(occur.max_depth_in_m)#";
</cfif><cfif variables.rdfEscape.hasValue(country)>   dwc:country "#variables.rdfEscape.escapeForTurtle(country)#";
</cfif><cfif variables.rdfEscape.hasValue(state_prov)>   dwc:stateProvince "#variables.rdfEscape.escapeForTurtle(state_prov)#";
</cfif><cfif variables.rdfEscape.hasValue(spec_locality)>   dwc:locality "#variables.rdfEscape.escapeForTurtle(spec_locality)#";
</cfif><cfif variables.rdfEscape.hasValue(collectors)>   dwc:recordedBy "#variables.rdfEscape.escapeForTurtle(collectors)#";
</cfif><cfif colls.recordcount GT 0><cfloop query="colls">   dwciri:recordedBy <#variables.rdfEscape.escapeForIri(colls.agentguid)#>;
</cfloop></cfif><cfif variables.rdfEscape.hasValue(eventDate)>   dwc:eventDate "#variables.rdfEscape.escapeForTurtle(eventDate)#";
</cfif><cfif variables.rdfEscape.hasValue(variables.eventDay)>   dwc:day "#variables.rdfEscape.escapeForTurtle(variables.eventDay)#";
</cfif><cfif variables.rdfEscape.hasValue(variables.eventMonth)>   dwc:month "#variables.rdfEscape.escapeForTurtle(variables.eventMonth)#";
</cfif><cfif variables.rdfEscape.hasValue(variables.eventYear)>   dwc:year "#variables.rdfEscape.escapeForTurtle(variables.eventYear)#";
</cfif><cfif variables.rdfEscape.hasValue(variables.outDecLat)>   dwc:decimalLatitude "#variables.rdfEscape.escapeForTurtle(variables.outDecLat)#";
</cfif><cfif variables.rdfEscape.hasValue(variables.outDecLong)>   dwc:decimalLongitude "#variables.rdfEscape.escapeForTurtle(variables.outDecLong)#";
</cfif><cfif variables.rdfEscape.hasValue(geodeticdatum)>   dwc:geodeticDatum "#variables.rdfEscape.escapeForTurtle(geodeticdatum)#";
</cfif><cfif variables.rdfEscape.hasValue(coordinateuncertaintyinmeters)>   dwc:coordinateUncertaintyInMeters "#variables.rdfEscape.escapeForTurtle(coordinateuncertaintyinmeters)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatim_date)>   dwc:verbatimEventDate "#variables.rdfEscape.escapeForTurtle(occur.verbatim_date)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.collecting_time)>   dwc:eventTime "#variables.rdfEscape.escapeForTurtle(occur.collecting_time)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.field_num)>   dwc:fieldNumber "#variables.rdfEscape.escapeForTurtle(occur.field_num)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.habitat)>   dwc:habitat "#variables.rdfEscape.escapeForTurtle(occur.habitat)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.collecting_method)>   dwc:samplingProtocol "#variables.rdfEscape.escapeForTurtle(occur.collecting_method)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimlatitude)>   dwc:verbatimLatitude "#variables.rdfEscape.escapeForTurtle(occur.verbatimlatitude)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimlongitude)>   dwc:verbatimLongitude "#variables.rdfEscape.escapeForTurtle(occur.verbatimlongitude)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimsrs)>   dwc:verbatimSRS "#variables.rdfEscape.escapeForTurtle(occur.verbatimsrs)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.georefmethod)>   dwc:georeferenceProtocol "#variables.rdfEscape.escapeForTurtle(occur.georefmethod)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.lat_long_ref_source)>   dwc:georeferenceSources "#variables.rdfEscape.escapeForTurtle(occur.lat_long_ref_source)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.lat_long_remarks)>   dwc:georeferenceRemarks "#variables.rdfEscape.escapeForTurtle(occur.lat_long_remarks)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.pointradiusspatialfit)>   dwc:pointRadiusSpatialFit "#variables.rdfEscape.escapeForTurtle(occur.pointradiusspatialfit)#";
</cfif><cfif variables.rdfEscape.hasValue(georeferencedbyid)>   dwciri:georeferencedBy <#variables.rdfEscape.escapeForIri(georeferencedbyid)#>;
</cfif><cfif basisofrecord IS "FossilSpecimen"><cfif variables.rdfEscape.hasValue(geol_group)>   dwc:group "#variables.rdfEscape.escapeForTurtle(geol_group)#";
</cfif><cfif variables.rdfEscape.hasValue(formation)>   dwc:formation "#variables.rdfEscape.escapeForTurtle(formation)#";
</cfif><cfif variables.rdfEscape.hasValue(member)>   dwc:member "#variables.rdfEscape.escapeForTurtle(member)#";
</cfif><cfif variables.rdfEscape.hasValue(bed)>   dwc:bed "#variables.rdfEscape.escapeForTurtle(bed)#";
</cfif><cfif variables.rdfEscape.hasValue(lithostratigraphicterms)>   dwc:lithostratigraphicTerms "#variables.rdfEscape.escapeForTurtle(lithostratigraphicterms)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.earliesteonorlowesteonothem)>   dwc:earliestEonOrLowestEonothem "#variables.rdfEscape.escapeForTurtle(occur.earliesteonorlowesteonothem)#";
</cfif><cfif variables.rdfEscape.hasValue(occur.latesteonorhighesteonothem)>   dwc:latestEonOrHighestEonothem "#variables.rdfEscape.escapeForTurtle(occur.latesteonorhighesteonothem)#";
</cfif><cfif variables.rdfEscape.hasValue(earliesteraorlowesterathem)>   dwc:earliestEraOrLowestErathem "#variables.rdfEscape.escapeForTurtle(earliesteraorlowesterathem)#";
</cfif><cfif variables.rdfEscape.hasValue(latesteraorhighesterathem)>   dwc:latestEraOrHighestErathem "#variables.rdfEscape.escapeForTurtle(latesteraorhighesterathem)#";
</cfif><cfif variables.rdfEscape.hasValue(earliestperiodorlowestsystem)>   dwc:earliestPeriodOrLowestSystem "#variables.rdfEscape.escapeForTurtle(earliestperiodorlowestsystem)#";
</cfif><cfif variables.rdfEscape.hasValue(latestperiodorhighestsystem)>   dwc:latestPeriodOrHighestSystem "#variables.rdfEscape.escapeForTurtle(latestperiodorhighestsystem)#";
</cfif><cfif variables.rdfEscape.hasValue(earliestepochorlowestseries)>   dwc:earliestEpochOrLowestSeries "#variables.rdfEscape.escapeForTurtle(earliestepochorlowestseries)#";
</cfif><cfif variables.rdfEscape.hasValue(latestepochorhighestseries)>   dwc:latestEpochOrHighestSeries "#variables.rdfEscape.escapeForTurtle(latestepochorhighestseries)#";
</cfif><cfif variables.rdfEscape.hasValue(earliestageorloweststage)>   dwc:earliestAgeOrLowestStage "#variables.rdfEscape.escapeForTurtle(earliestageorloweststage)#";
</cfif><cfif variables.rdfEscape.hasValue(latestageorhigheststage)>   dwc:latestAgeOrHighestStage "#variables.rdfEscape.escapeForTurtle(latestageorhigheststage)#";
</cfif></cfif>
<cfif parts.recordcount GT 0>   dwciri:materialSampleID <cfloop query="parts">#chr(60)##variables.rdfEscape.escapeForIri(parts.materialSampleID)##chr(62)# <cfif parts.currentRow LT parts.recordcount>,
      </cfif></cfloop>;
</cfif>   dcterms:modified "#dateformat(last_edit_date, "yyyy-mm-dd")#T#timeformat(last_edit_date, "HH:mm:ss")#"^^xsd:dateTime .
<cfif parts.recordcount GT 0><cfloop query="parts">
<#variables.rdfEscape.escapeForIri(parts.materialSampleID)#>
   a dwc:MaterialSample;
   dwc:preparations "#variables.rdfEscape.escapeForTurtle(parts.part_name)# (#variables.rdfEscape.escapeForTurtle(parts.preserve_method)#)" .
</cfloop></cfif>
</cfoutput>
</cfif><!--- Turtle --->
<cfif deliver IS 'application/ld+json'>
<cfoutput>{
  "@context": { 
     "dwc": "http://rs.tdwg.org/dwc/terms/",
     "dwciri": "http://rs.tdwg.org/dwc/iri/",
     "dcterms": "http://purl.org/dc/terms/"
  },
  "@id": "#variables.rdfEscape.escapeForJson(resolvable_guid)#",
  "@type":"dwc:Occurrence",
  "dwc:institutionCode":"MCZ",
<cfif variables.rdfEscape.hasValue(collection_cde)>  "dwc:collectionCode":"#variables.rdfEscape.escapeForJson(collection_cde)#",
</cfif><cfif variables.rdfEscape.hasValue(cat_num)>  "dwc:catalogNumber":"#variables.rdfEscape.escapeForJson(cat_num)#",
</cfif><cfif variables.rdfEscape.hasValue(basisofrecord)>  "dwc:basisOfRecord":"#variables.rdfEscape.escapeForJson(basisofrecord)#",
</cfif>  "dcterms:rightsHolder":"President and Fellows of Harvard College",
<cfif variables.rdfEscape.hasValue(scientific_name)>  "dwc:scientificName":"#variables.rdfEscape.escapeForJson(scientific_name)#",
</cfif><cfif variables.rdfEscape.hasValue(author_text)>  "dwc:scientificNameAuthorship":"#variables.rdfEscape.escapeForJson(author_text)#",
</cfif><cfif variables.rdfEscape.hasValue(taxonid)>  "dwc:taxonID":"#variables.rdfEscape.escapeForJson(taxonid)#",
</cfif><cfif variables.rdfEscape.hasValue(scientificnameid)>  "dwc:scientificNameID":"#variables.rdfEscape.escapeForJson(scientificnameid)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.kingdom)>  "dwc:kingdom":"#variables.rdfEscape.escapeForJson(occur.kingdom)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.phylum)>  "dwc:phylum":"#variables.rdfEscape.escapeForJson(occur.phylum)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.phylclass)>  "dwc:class":"#variables.rdfEscape.escapeForJson(occur.phylclass)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.phylorder)>  "dwc:order":"#variables.rdfEscape.escapeForJson(occur.phylorder)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.superfamily)>  "dwc:superfamily":"#variables.rdfEscape.escapeForJson(occur.superfamily)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.family)>  "dwc:family":"#variables.rdfEscape.escapeForJson(occur.family)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.subfamily)>  "dwc:subfamily":"#variables.rdfEscape.escapeForJson(occur.subfamily)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.tribe)>  "dwc:tribe":"#variables.rdfEscape.escapeForJson(occur.tribe)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.genus)>  "dwc:genus":"#variables.rdfEscape.escapeForJson(occur.genus)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.nomenclatural_code)>  "dwc:nomenclaturalCode":"#variables.rdfEscape.escapeForJson(occur.nomenclatural_code)#",
</cfif><cfif variables.rdfEscape.hasValue(identifiedby)>  "dwc:identifiedBy":"#variables.rdfEscape.escapeForJson(identifiedby)#",
</cfif><cfif variables.rdfEscape.hasValue(identifiedbyid)>  "dwciri:identifiedBy": { "@id": "#variables.rdfEscape.escapeForJson(identifiedbyid)#" },
</cfif><cfif variables.rdfEscape.hasValue(date_identified)>  "dwc:dateIdentified":"#variables.rdfEscape.escapeForJson(date_identified)#",
</cfif><cfif variables.rdfEscape.hasValue(typestatus)>  "dwc:typeStatus":"#variables.rdfEscape.escapeForJson(typestatus)#",
</cfif><cfif singleOccurrence AND variables.rdfEscape.hasValue(occur.individualcount)>  "dwc:individualCount":"#variables.rdfEscape.escapeForJson(occur.individualcount)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.associatedsequences)>  "dwc:associatedSequences":"#variables.rdfEscape.escapeForJson(occur.associatedsequences)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.highergeographyid)>  "dwc:higherGeographyID":"#variables.rdfEscape.escapeForJson(occur.highergeographyid)#",
</cfif><cfif variables.rdfEscape.hasValue(variables.higherGeography)>  "dwc:higherGeography":"#variables.rdfEscape.escapeForJson(variables.higherGeography)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.continent)>  "dwc:continent":"#variables.rdfEscape.escapeForJson(occur.continent)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.waterbody)>  "dwc:waterBody":"#variables.rdfEscape.escapeForJson(occur.waterbody)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.island_group)>  "dwc:islandGroup":"#variables.rdfEscape.escapeForJson(occur.island_group)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.island)>  "dwc:island":"#variables.rdfEscape.escapeForJson(occur.island)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.countrycode)>  "dwc:countryCode":"#variables.rdfEscape.escapeForJson(occur.countrycode)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.county)>  "dwc:county":"#variables.rdfEscape.escapeForJson(occur.county)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimlocality)>  "dwc:verbatimLocality":"#variables.rdfEscape.escapeForJson(occur.verbatimlocality)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.locality_remarks)>  "dwc:locationRemarks":"#variables.rdfEscape.escapeForJson(occur.locality_remarks)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.min_elev_in_m)>  "dwc:minimumElevationInMeters":"#variables.rdfEscape.escapeForJson(occur.min_elev_in_m)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.max_elev_in_m)>  "dwc:maximumElevationInMeters":"#variables.rdfEscape.escapeForJson(occur.max_elev_in_m)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimelevation)>  "dwc:verbatimElevation":"#variables.rdfEscape.escapeForJson(occur.verbatimelevation)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.min_depth_in_m)>  "dwc:minimumDepthInMeters":"#variables.rdfEscape.escapeForJson(occur.min_depth_in_m)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.max_depth_in_m)>  "dwc:maximumDepthInMeters":"#variables.rdfEscape.escapeForJson(occur.max_depth_in_m)#",
</cfif><cfif variables.rdfEscape.hasValue(country)>  "dwc:country":"#variables.rdfEscape.escapeForJson(country)#",
</cfif><cfif variables.rdfEscape.hasValue(state_prov)>  "dwc:stateProvince":"#variables.rdfEscape.escapeForJson(state_prov)#",
</cfif><cfif variables.rdfEscape.hasValue(spec_locality)>  "dwc:locality":"#variables.rdfEscape.escapeForJson(spec_locality)#",
</cfif><cfif variables.rdfEscape.hasValue(collectors)>  "dwc:recordedBy":"#variables.rdfEscape.escapeForJson(collectors)#",
</cfif><cfif colls.recordcount GT 0>  "dwciri:recordedBy": [
<cfset separator=""><cfloop query="colls">    #separator#{ "@id": "#variables.rdfEscape.escapeForJson(colls.agentguid)#" }
<cfset separator=","></cfloop>  ],
</cfif><cfif variables.rdfEscape.hasValue(eventDate)>  "dwc:eventDate":"#variables.rdfEscape.escapeForJson(eventDate)#",
</cfif><cfif variables.rdfEscape.hasValue(variables.eventDay)>  "dwc:day":"#variables.rdfEscape.escapeForJson(variables.eventDay)#",
</cfif><cfif variables.rdfEscape.hasValue(variables.eventMonth)>  "dwc:month":"#variables.rdfEscape.escapeForJson(variables.eventMonth)#",
</cfif><cfif variables.rdfEscape.hasValue(variables.eventYear)>  "dwc:year":"#variables.rdfEscape.escapeForJson(variables.eventYear)#",
</cfif><cfif variables.rdfEscape.hasValue(variables.outDecLat)>  "dwc:decimalLatitude":"#variables.rdfEscape.escapeForJson(variables.outDecLat)#",
</cfif><cfif variables.rdfEscape.hasValue(variables.outDecLong)>  "dwc:decimalLongitude":"#variables.rdfEscape.escapeForJson(variables.outDecLong)#",
</cfif><cfif variables.rdfEscape.hasValue(geodeticdatum)>  "dwc:geodeticDatum":"#variables.rdfEscape.escapeForJson(geodeticdatum)#",
</cfif><cfif variables.rdfEscape.hasValue(coordinateuncertaintyinmeters)>  "dwc:coordinateUncertaintyInMeters":"#variables.rdfEscape.escapeForJson(coordinateuncertaintyinmeters)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatim_date)>  "dwc:verbatimEventDate":"#variables.rdfEscape.escapeForJson(occur.verbatim_date)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.collecting_time)>  "dwc:eventTime":"#variables.rdfEscape.escapeForJson(occur.collecting_time)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.field_num)>  "dwc:fieldNumber":"#variables.rdfEscape.escapeForJson(occur.field_num)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.habitat)>  "dwc:habitat":"#variables.rdfEscape.escapeForJson(occur.habitat)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.collecting_method)>  "dwc:samplingProtocol":"#variables.rdfEscape.escapeForJson(occur.collecting_method)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimlatitude)>  "dwc:verbatimLatitude":"#variables.rdfEscape.escapeForJson(occur.verbatimlatitude)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimlongitude)>  "dwc:verbatimLongitude":"#variables.rdfEscape.escapeForJson(occur.verbatimlongitude)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.verbatimsrs)>  "dwc:verbatimSRS":"#variables.rdfEscape.escapeForJson(occur.verbatimsrs)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.georefmethod)>  "dwc:georeferenceProtocol":"#variables.rdfEscape.escapeForJson(occur.georefmethod)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.lat_long_ref_source)>  "dwc:georeferenceSources":"#variables.rdfEscape.escapeForJson(occur.lat_long_ref_source)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.lat_long_remarks)>  "dwc:georeferenceRemarks":"#variables.rdfEscape.escapeForJson(occur.lat_long_remarks)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.pointradiusspatialfit)>  "dwc:pointRadiusSpatialFit":"#variables.rdfEscape.escapeForJson(occur.pointradiusspatialfit)#",
</cfif><cfif variables.rdfEscape.hasValue(georeferencedbyid)>  "dwciri:georeferencedBy": { "@id": "#variables.rdfEscape.escapeForJson(georeferencedbyid)#" },
</cfif><cfif basisofrecord IS "FossilSpecimen"><cfif variables.rdfEscape.hasValue(geol_group)>  "dwc:group":"#variables.rdfEscape.escapeForJson(geol_group)#",
</cfif><cfif variables.rdfEscape.hasValue(formation)>  "dwc:formation":"#variables.rdfEscape.escapeForJson(formation)#",
</cfif><cfif variables.rdfEscape.hasValue(member)>  "dwc:member":"#variables.rdfEscape.escapeForJson(member)#",
</cfif><cfif variables.rdfEscape.hasValue(bed)>  "dwc:bed":"#variables.rdfEscape.escapeForJson(bed)#",
</cfif><cfif variables.rdfEscape.hasValue(lithostratigraphicterms)>  "dwc:lithostratigraphicTerms":"#variables.rdfEscape.escapeForJson(lithostratigraphicterms)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.earliesteonorlowesteonothem)>  "dwc:earliestEonOrLowestEonothem":"#variables.rdfEscape.escapeForJson(occur.earliesteonorlowesteonothem)#",
</cfif><cfif variables.rdfEscape.hasValue(occur.latesteonorhighesteonothem)>  "dwc:latestEonOrHighestEonothem":"#variables.rdfEscape.escapeForJson(occur.latesteonorhighesteonothem)#",
</cfif><cfif variables.rdfEscape.hasValue(earliesteraorlowesterathem)>  "dwc:earliestEraOrLowestErathem":"#variables.rdfEscape.escapeForJson(earliesteraorlowesterathem)#",
</cfif><cfif variables.rdfEscape.hasValue(latesteraorhighesterathem)>  "dwc:latestEraOrHighestErathem":"#variables.rdfEscape.escapeForJson(latesteraorhighesterathem)#",
</cfif><cfif variables.rdfEscape.hasValue(earliestperiodorlowestsystem)>  "dwc:earliestPeriodOrLowestSystem":"#variables.rdfEscape.escapeForJson(earliestperiodorlowestsystem)#",
</cfif><cfif variables.rdfEscape.hasValue(latestperiodorhighestsystem)>  "dwc:latestPeriodOrHighestSystem":"#variables.rdfEscape.escapeForJson(latestperiodorhighestsystem)#",
</cfif><cfif variables.rdfEscape.hasValue(earliestepochorlowestseries)>  "dwc:earliestEpochOrLowestSeries":"#variables.rdfEscape.escapeForJson(earliestepochorlowestseries)#",
</cfif><cfif variables.rdfEscape.hasValue(latestepochorhighestseries)>  "dwc:latestEpochOrHighestSeries":"#variables.rdfEscape.escapeForJson(latestepochorhighestseries)#",
</cfif><cfif variables.rdfEscape.hasValue(earliestageorloweststage)>  "dwc:earliestAgeOrLowestStage":"#variables.rdfEscape.escapeForJson(earliestageorloweststage)#",
</cfif><cfif variables.rdfEscape.hasValue(latestageorhigheststage)>  "dwc:latestAgeOrHighestStage":"#variables.rdfEscape.escapeForJson(latestageorhigheststage)#",
</cfif></cfif><cfif parts.recordcount GT 0>
  "dwciri:materialSampleID": [ 
<cfset separator=""><cfloop query="parts">    #separator#{
    "@id": "#variables.rdfEscape.escapeForJson(parts.materialSampleID)#",
      "@type": "dwc:MaterialSample",
      "dwc:materialSampleID": "#variables.rdfEscape.escapeForJson(parts.materialSampleID)#",
      "dwc:preparations": "#variables.rdfEscape.escapeForJson(parts.part_name)# (#variables.rdfEscape.escapeForJson(parts.preserve_method)#)"
    }
<cfset separator=","></cfloop>  ],
</cfif>  "dcterms:modified": "#dateformat(last_edit_date, "yyyy-mm-dd")#T#timeformat(last_edit_date, "HH:mm:ss")#"
}
</cfoutput>
</cfif><!--- JSON-LD --->
</cfloop>
