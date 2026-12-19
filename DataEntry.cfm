<cfheader name="Cache-Control" value="no-cache, must-revalidate">
<cfset usealternatehead="DataEntry">
<!--- Request parameters: each arrives by GET (links, the address DEAjax.js records) or by POST (the
	start page's form).  CFGRIDKEY is the bulkloader grid's name for collection_object_id. --->
<cfloop list="action,collection_object_id,CFGRIDKEY,pMode" index="parameterName">
	<cfparam name="url.#parameterName#" default="">
	<cfparam name="form.#parameterName#" default="">
	<cfset variables[parameterName] = url[parameterName]>
	<cfif len(form[parameterName]) GT 0><cfset variables[parameterName] = form[parameterName]></cfif>
</cfloop>
<cfif len(variables.action) EQ 0><cfset variables.action = "nothing"></cfif>
<cfinclude template="/includes/_header.cfm">
<div id="msg"></div>
<!--- Set MAXTEMPLATE to the largest value of a collection_id that is used as bulkloader.collection_object_id as a template --->
<!--- --->
<cfset MAXTEMPLATE="14">
<cfset title="Enter Data">
<link rel="stylesheet" type="text/css" href="/includes/_DEstyle.css">
<!---
--->
<script type='text/javascript' src='/includes/DEAjax.js'></script>
<script type='text/javascript' language="javascript" src='/includes/internalAjax.js'></script>

<!--cfinclude template="/includes/functionLib.cfm"-->
<!---
Group Setup:

Two groups are required to complete data entry using this form:

	x Data Entry Group, and
	x Data Admin Group

x can be any string. There must be a space between x and "Data." Acceptable entries:

UAM Mammals Data.....
UAM Data .....
Some Totally Random String Data .....

--->
<cf_setDataEntryGroups>

<!--- What record set the caller is asking to navigate.  A statement of intent that carries no
	authority of its own: whether it is honoured is decided from the roles the database grants,
	below.  It travels in the request, and in a hidden field so it survives a save, which is safe
	because it is revalidated on every request. --->
<cfparam name="url.showAllUsers" default="">
<cfparam name="form.showAllUsers" default="">
<cfset variables.showAllUsers = false>
<cfset variables.showAllUsersField = "false">
<cfif url.showAllUsers IS "true" OR form.showAllUsers IS "true">
	<cfset variables.showAllUsers = true>
	<cfset variables.showAllUsersField = "true">
</cfif>
<!--- inAdminGroups is the collections this user manages, set by cf_setDataEntryGroups above.  Non
	empty means they hold manage_collection somewhere, which is what permits working on records
	entered by other people. --->
<cfset variables.mayEditOthers = false>
<cfif isDefined("inAdminGroups") AND len(inAdminGroups) GT 0>
	<cfset variables.mayEditOthers = true>
</cfif>
<!--- A request for other people's records is honoured only where the roles allow it, and otherwise
	falls back to the caller's own records rather than failing. --->
<cfset variables.recordSetIsAllUsers = false>
<cfif variables.showAllUsers AND variables.mayEditOthers>
	<cfset variables.recordSetIsAllUsers = true>
</cfif>
<!--- The users whose records this caller may navigate: the data entry users in the collections they
	manage, which cf_setDataEntryGroups put in adminForUsers above, or themselves.  getPage in
	component/Bulkloader.cfc narrows its grid to the same list, so the set navigated here and the
	set the grid buttons open agree.  Managing a collection is not licence to reach every record in
	the table. --->
<cfset variables.permittedUsers = session.username>
<cfif variables.mayEditOthers AND isDefined("adminForUsers") AND len(adminForUsers) GT 0>
	<cfset variables.permittedUsers = adminForUsers>
</cfif>
<cfif len(variables.collection_object_id) EQ 0 AND len(variables.CFGRIDKEY) GT 0>
	<cfset variables.collection_object_id = variables.CFGRIDKEY>
</cfif>
<cfset collid = 1>
<cfif len(variables.pMode) EQ 0>
	<!--- pModes are "enter" for new records, and "edit" for existing records --->
	<!--- There are three expected states affecting actions that can be taken on a record:
	      pMode=enter, unfixedRequiredElement=false
	      pMode=edit, unfixedRequiredElement=false (validation tests passed)
	      pMode=enter, unfixedRequiredElement=true (validation tests failed)
	--->
	<cfset variables.pMode = "enter">
	<cfset variables.unfixedRequiredElement = "false"><!--- Flag indicating a problem with a required element of this record. --->
</cfif>
<!--- TODO:  Refactor all of the dateformat statements to use a single configuration constant specific to the installation rather than a hardcoded date format "yyyy-mm-dd" for Arctos and  "dd mm yyyy" for MCZbase.  --->
<!--cfset thisDate = #dateformat(now(),"dd mmm yyyy")#-->
<cfset thisDate = #dateformat(now(),"yyyy-mm-dd")#>
<!--------------------------------   default page    ---------------------------------------------------->
<cfif variables.action EQ "nothing">

    <div class="welcome">
	<cfoutput>
		<cfquery name="d" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT * FROM cf_dataentry_settings WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
		</cfquery>
		<cfif d.recordcount is not 1>
			<cfquery name="seed" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
				INSERT INTO cf_dataentry_settings (
					username
				) VALUES (
					<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
				)
			</cfquery>
		</cfif>
		<!--- If a collection isn't showing up, check collection for a row, bulkloader for a template row, and set MAXTEMPLATE above. --->
		<cfquery name="c" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			select * from collection where collection_id <= <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#MAXTEMPLATE#"> ORDER BY COLLECTION
		</cfquery>
		<cfloop query="c">
			<cfquery  name="isBL" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
				select * from bulkloader where collection_object_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#c.collection_id#">
			</cfquery>
			<cfif isBl.recordcount is 0>
                <!--- use this to set up DEFAULTS and "prime" the bulkloader ---->
				<cfquery name="prime" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					insert into bulkloader (
						collection_object_id,
						institution_acronym,
						collection_cde,
						loaded) VALUES (
						<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#c.collection_id#">,
						<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#institution_acronym#">,
						<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#collection_cde#">,
						<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ucase(institution_acronym)# #ucase(collection_cde)# TEMPLATE">)
				</cfquery>
			<cfelseif isBL.loaded is not "#ucase(institution_acronym)# #ucase(collection_cde)# TEMPLATE">
			    <!--- it is not our template --->
			    <!--- move the barged-in record and create template --->
				<cfquery name="move" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					update bulkloader set collection_object_id = bulkloader_PKEY.nextval
					where collection_object_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#c.collection_id#">
				</cfquery>
				<cfquery name="prime" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					insert into bulkloader (
						collection_object_id,
						institution_acronym,
						collection_cde,
						loaded) VALUES (
						<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#c.collection_id#">,
						<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#institution_acronym#">,
						<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#collection_cde#">,
						<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ucase(institution_acronym)# #ucase(collection_cde)# TEMPLATE">)
				</cfquery>
			</cfif>
		</cfloop>
        <div class="basic_box">

        <div class="welcomeback" style="padding-top: 2em;margin-left:0;">
		<h3>Welcome to the data entry (and edit) application, #encodeForHtml(session.username)#</h3>
            <br/>
		<ul>
			<li><span style="color:##9cca4b">Green Screen</span>: You are entering data to a new record.</li>
			<li><span style="color:##00CCCC">Teal Screen</span>: you are editing an unloaded record that you have previously entered.</li>
			<!---  TODO: Validate that the css sets this screen to red, not yellow --->
            <li><span style="color:##b58aa5">Mauve Screen</span>: A record has been saved but has errors that must be corrected. Fix and save to continue.</li>
		</ul>
            If you have data to enter in bulk, use the <a href="/Bulkloader/">bulkload</a> feature.
            </div>
    	<p><a href="/Bulkloader/cloneWithBarcodes.cfm">Clone records by Container Unique ID</a></p>
		<cfif isdefined("session.roles") AND listFindNoCase(session.roles,"manage_specimens")>
			<p>To clone a cataloged item into the bulkloader, for example to split a lot or to make a related record such as of a parasite:</p>
			<ol>
				<li>Open the cataloged item&##39;s record (its /guid/ page).</li>
				<li>Click <strong>Catalog/Clone</strong> in the row of edit buttons at the top of the record (on smaller screens, <strong>Edit/Clone</strong> in the Cataloged Item heading).</li>
				<li>In the dialog, under <strong>Clone into Bulkloader</strong>, click <strong>Show Instructions</strong> and then <strong>Clone into Bulkloader</strong>.</li>
				<li>When it finishes, follow the <strong>View Clone In Bulkloader</strong> link to the new record here, in Data Entry. It is linked to the original as a child record.</li>
				<li>Check the new record&##39;s specimen remarks for anything the clone could not copy; agents, identifiers, attributes and parts are copied only in part. Edit the record further, or flag it to load, as with any other new record.</li>
			</ol>
		</cfif>
		<cfquery name="theirLast" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			select
				max(collection_object_id) theId,
				collection_cde collnCde,
				institution_acronym instAc
			from bulkloader where enteredby = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
			GROUP BY
				collection_cde,
				institution_acronym
		</cfquery>
		<p>Begin at....</p>
		<form name="begin" method="post" action="DataEntry.cfm">
			<input type="hidden" name="action" value="editEnterData" />
			<select name="collection_object_id" size="1" style="padding: 3px;font-size: 13px;">
				<cfif #theirLast.recordcount# gt 0>
					<cfloop query="theirLast">
						<cfquery name="temp" dbtype="query">
							select collection from c where institution_acronym=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#instAc#"> and collection_cde=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#collnCde#">
						</cfquery>
						<option value="#encodeForHtml(theId)#">Your Last #encodeForHtml(temp.collection)#</option>
					</cfloop>
				</cfif>
				<cfloop query="c">
					<option value="#encodeForHtml(collection_id)#">Enter a new  #encodeForHtml(institution_acronym)# #encodeForHtml(collection)# Record</option>
				</cfloop>
			</select>
			<input class="lnkBtn" type="submit" onmouseover="this.className='lnkBtn btnhov'"
							onmouseout="this.className='lnkBtn'"
							value="Enter Data"/>
		</form>
            </div>
	</cfoutput>
    </div>
</cfif>
<!------------ editEnterData --------------------------------------------------------------------------------------------->
<cfif variables.action EQ "editEnterData">
    <cf_showMenuOnly>
	<cfoutput>
		<!---#collection_object_id#--->
		<cfif len(variables.collection_object_id) EQ 0>
			you don't have an ID. <cfabort>
		</cfif>
		<!--- Checked here because the key is compared numerically against MAXTEMPLATE below. --->
		<cfif NOT isNumeric(variables.collection_object_id)>
			<cfthrow type="InvalidParameter" message="collection_object_id must be numeric.">
		</cfif>
		<cfquery name="data" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT * 
			FROM bulkloader 
			WHERE collection_object_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.collection_object_id#">
			<cfif variables.collection_object_id GT MAXTEMPLATE>
				<!--- A caller who manages no collection may open only their own staged records.  The
					key arrives in the request, so without this any staged record could be loaded by
					id whatever the browse page offered.  Templates, whose key is at or below
					MAXTEMPLATE, are shared and not scoped.

					A row with no enteredby at all is matched by neither test and would be stranded,
					openable by nobody and so unrepairable.  It belongs to no one, so it stays
					reachable; the form above now stamps a name on it at the next save. --->
				AND (
					enteredby IN (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.permittedUsers#" list="yes">)
					OR enteredby IS NULL
				)
			</cfif>
		</cfquery>
		<cfif data.recordCount EQ 0>
			<cfthrow type="InvalidParameter" message="No staged record with that id that you may work on.">
		</cfif>
		<!---  Was hard coded magic number, value of 50 in v3.9 then 30 in v2.5.1  --->
		<cfif variables.collection_object_id GT MAXTEMPLATE>
			<cfquery name="chk" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
				select bulk_check_one(<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.collection_object_id#">) rslt from dual
			</cfquery>
			<cfset loadedMsg=chk.rslt>
		<cfelse>
			<cfset loadedMsg = "">
		</cfif>

<!--- TODO: Evaluate if hybrid handling is present in bulk_check_one.  --->
<!--- Code from v2.5.1 DataEntry.cfm line 175.  --->
        <!--- Handle hybrids as a special case. --->
        <!---  If the only problem is a taxon name that is a hybrid, treat as acceptable --->
        <!---
        <cfset hybridMatch = REMatch("taxon_name:: \(.+ x .+\) not found", #loadedMsg#)>
        <cfif ArrayLen(#hybridMatch#) gt 0>
           <cfset unfixedRequiredElement = "false">
           <cfset loadedMsg = replace(#loadedMsg#,"::taxon_name::","Probable Hybrid Taxon Name")>
           <cfset pageTitle = #loadedMsg#>
        --->
<!--- End code from v2.5.1 --->

	</cfoutput>
	<cfoutput query="data">
		<cfquery name="ctInst" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			SELECT institution_acronym || ' ' || collection_cde as instcoll, collection_id FROM collection
				<cfif len(#collection_cde#) gt 0>
					WHERE collection_cde = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#collection_cde#">
				</cfif>
		</cfquery>
		<cfquery name="ctcollection" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			select collection_cde,institution_acronym,collection from collection order by collection
		</cfquery>
		<cfquery name="ctnature" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			select nature_of_id from ctnature_of_id order by nature_of_id
		</cfquery>
		<cfquery name="ctunits" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	       select ORIG_LAT_LONG_UNITS from ctLAT_LONG_UNITS order by orig_lat_long_units
	    </cfquery>
		<cfquery name="ctflags" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	       select flags from ctflags order by flags
	    </cfquery>
		<cfquery name="CTCOLL_OBJ_DISP" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	       select COLL_OBJ_DISPOSITION from CTCOLL_OBJ_DISP order by coll_obj_DISPOSITION
	    </cfquery>
		<cfquery name="cterror" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	    	select LAT_LONG_ERROR_UNITS from ctLAT_LONG_ERROR_UNITS order by lat_long_error_units
	    </cfquery>
		<cfquery name="ctdatum" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			select datum from ctdatum order by datum
	    </cfquery>
		<cfquery name="ctgeorefmethod" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	       	select georefmethod from ctgeorefmethod order by georefmethod
	    </cfquery>
		<cfquery name="ctverificationstatus" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	       	select verificationstatus from ctverificationstatus order by verificationstatus
	    </cfquery>
		<cfquery name="ctcollecting_source" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	       	select collecting_source from ctcollecting_source order by collecting_source
	    </cfquery>
        <cfquery name="ctspecpart_attribute_type" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
               select attribute_type from ctspecpart_attribute_type order by attribute_type
        </cfquery>
	    <cfquery name="ctew" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	    	select e_or_w from ctew order by e_or_w
	    </cfquery>
	    <cfquery name="ctns" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	       	select n_or_s from ctns order by n_or_s
	    </cfquery>
		<cfquery name="ctOtherIdType" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			SELECT distinct(other_id_type) FROM ctColl_Other_id_type
			order by lower(other_id_type)
	    </cfquery>
		<cfquery name="ctSex_Cde" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			SELECT distinct(sex_cde) as sex_cde FROM ctSex_Cde
			<cfif len(collection_cde) gt 0>
				WHERE collection_cde = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#collection_cde#">
			</cfif>
			order by sex_cde
		</cfquery>
		<cfquery name="underscoreCollections" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			SELECT underscore_collection_id, collection_name
			FROM underscore_collection
			ORDER BY collection_name
		</cfquery>
		<cfquery name="ctOrigElevUnits" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	       	select orig_elev_units from ctorig_elev_units
	    </cfquery>
		<cfquery name="ctDepthUnits" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
        	select depth_units from ctdepth_units
        </cfquery>
		<cfquery name="ctbiol_relations" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	      	select BIOL_INDIV_RELATIONSHIP from ctbiol_relations
			order by BIOL_INDIV_RELATIONSHIP
	    </cfquery>
	    <cfquery name="ctAge_class" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			select age_class from ctAge_class where collection_cde = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#collection_cde#"> order by age_class
		</cfquery>
		<cfquery name="ctLength_Units" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			select length_units from ctLength_Units order by length_units
		</cfquery>
		<cfquery name="ctWeight_Units" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			select Weight_Units from ctWeight_Units order by weight_units
		</cfquery>
		<cfquery name="ctPartName" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#"  cachedwithin="#createtimespan(0,0,60,0)#">
			SELECT distinct(part_name) FROM ctSpecimen_part_name
				<cfif len(#collection_cde#) gt 0>
					WHERE collection_cde = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#collection_cde#">
				</cfif>
				order by part_name
        </cfquery>
		<cfquery name="ctModifiers" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			select modifier from ctnumeric_modifiers order by modifier desc
		</cfquery>
		<cfquery name="ctPartModifier" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#"  cachedwithin="#createtimespan(0,0,60,0)#">
			SELECT distinct(part_modifier) FROM ctSpecimen_part_modifier
			order by part_modifier
        </cfquery>
		<cfquery name="ctPresMeth" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#"  cachedwithin="#createtimespan(0,0,60,0)#">
			select preserve_method from ctspecimen_preserv_method
				<cfif len(#collection_cde#) gt 0>
					WHERE collection_cde = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#collection_cde#">
				</cfif>
				order by preserve_method
		</cfquery>
		<!-------->
		<cfquery name="ctAttributeType" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#"  cachedwithin="#createtimespan(0,0,60,0)#">
			select distinct(attribute_type) from ctattribute_type
				<cfif len(#collection_cde#) gt 0>
					WHERE collection_cde = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#collection_cde#">
				</cfif>
				order by attribute_type
		</cfquery>

		<cfquery name="ctAttributeType" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			SELECT attribute_type FROM ctattribute_type
			<cfif len(#collection_cde#) gt 0>
				WHERE collection_cde = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#collection_cde#">
			</cfif>
			order by attribute_type
		</cfquery>
		<cfquery name="ctgeology_attribute" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			select geology_attribute from ctgeology_attribute order by ordinal
		</cfquery>
		<cfquery name="ctCodes" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
			select
				attribute_type,
				value_code_table,
				units_code_table
		 	from ctattribute_code_tables
		</cfquery>

		<!----------------- end dropdowns --------------------->

        <!--- Note: MAXTEMPLATE is the largest collection_id used for a template in bulkloader by using the collection_id as the value in bulkloader.collection_object_id --->

		<!--- These three arrive as url parameters from Bulkloader/browseBulk.cfm:443, which wraps
			each element of each list in single quotes.  The quotes were SQL string delimiters while this
			statement was assembled as text; bound as lists they would become part of an element instead
			of delimiting it, so they are stripped.

			These three are read from the url only, because the form does not post them.  showAllUsers
			does travel in a hidden field, so after a save a caller who had asked for a filtered set
			keeps the request for other people's records but loses the accession, collection and user
			that narrowed it: the set widens to every user they may act for.  That is the shape the
			page had before this branch, where ImAGod survived a save and the filters did not.

			They are read from both scopes and posted back in hidden fields alongside showAllUsers, so
			the set a caller is navigating survives a save whole rather than widening to every user
			they may act for.  A link supplies them in the url; a post supplies them in the form. --->
		<cfparam name="url.accn2" default="">
		<cfparam name="form.accn2" default="">
		<cfparam name="url.colln2" default="">
		<cfparam name="form.colln2" default="">
		<cfparam name="url.enteredby2" default="">
		<cfparam name="form.enteredby2" default="">
		<cfset variables.accn2 = url.accn2>
		<cfif len(variables.accn2) EQ 0>
			<cfset variables.accn2 = form.accn2>
		</cfif>
		<cfset variables.colln2 = url.colln2>
		<cfif len(variables.colln2) EQ 0>
			<cfset variables.colln2 = form.colln2>
		</cfif>
		<cfset variables.enteredby2 = url.enteredby2>
		<cfif len(variables.enteredby2) EQ 0>
			<cfset variables.enteredby2 = form.enteredby2>
		</cfif>
		<cfset variables.accn2 = replace(variables.accn2,"'","","All")>
		<cfset variables.colln2 = replace(variables.colln2,"'","","All")>
		<cfset variables.enteredby2 = replace(variables.enteredby2,"'","","All")>
		<!--- enteredby2 is intent, narrowed to the users the roles permit, the same three steps getPage
			takes: a named user is kept only if permitted, naming none means all the permitted ones, and
			naming only users out of scope leaves the caller their own records. --->
		<cfset variables.navigableUsers = "">
		<cfloop list="#variables.enteredby2#" index="variables.oneUser">
			<cfif listfindnocase(variables.permittedUsers,variables.oneUser)>
				<cfset variables.navigableUsers = listappend(variables.navigableUsers,variables.oneUser)>
			</cfif>
		</cfloop>
		<cfif len(variables.enteredby2) EQ 0>
			<cfset variables.navigableUsers = variables.permittedUsers>
		</cfif>
		<cfif len(variables.navigableUsers) EQ 0>
			<cfset variables.navigableUsers = session.username>
		</cfif>
		<cfquery name="whatIds" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT collection_object_id
			FROM bulkloader
			WHERE collection_object_id > <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#MAXTEMPLATE#">
			<!--- An accession or a collection only narrows the set and names no user, so it carries
				no privilege and applies to whichever set of users is in play.  Putting these behind
				the same gate as the user filter meant asking for your own records silently dropped
				them: showAllUsers=false with accn2 set returned every record you had entered rather
				than the ones in that accession, which is a wider set than the same request with
				showAllUsers=true. --->
			<cfif len(variables.accn2) GT 0>
				AND accn IN (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.accn2#" list="yes">)
			</cfif>
			<cfif len(variables.colln2) GT 0>
				AND institution_acronym || ':' || collection_cde IN (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.colln2#" list="yes">)
			</cfif>
			<!--- Which users, on the other hand, is the privileged part.  enteredby2 rather than
				enteredby in the request, as DataEntry.cfm overwrites enteredby. --->
			<cfif NOT variables.recordSetIsAllUsers>
				AND enteredby = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
			<cfelse>
				AND enteredby IN (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.navigableUsers#" list="yes">)
			</cfif>
			ORDER BY collection_object_id
		</cfquery>

		<cfset idList=valuelist(whatIds.collection_object_id)>
		<cfset currentPos = listFind(idList,data.collection_object_id)>
		<cfif len(loadedMsg) gt 0>
			<cfset pageTitle = replace(loadedMsg,"::","","all")>
		<cfelse>
			<cfset pageTitle = "Passed Checks!">
		</cfif>
		<cfif not isdefined("inEntryGroups") OR len(inEntryGroups) eq 0>
			You have group issues! You must be in a Data Entry group to use this form.
			<cfabort>
		</cfif>
		<form name="dataEntry" method="post" action="DataEntry.cfm" onsubmit="return cleanup(); return noEnter();" id="dataEntry">
			<input type="hidden" name="action" value="" id="action">
			<input type="hidden" name="nothing" value="" id="nothing"/><!--- trashcan for picks - don't delete --->
			<!--- The literal rather than the boolean: ColdFusion renders a boolean as YES, and the
				reads above test for "true", so the round trip would rest on YES and true comparing
				equal.  Which record set to navigate; revalidated against roles on each request. --->
			<input type="hidden" name="showAllUsers" value="#encodeForHtml(variables.showAllUsersField)#" id="showAllUsers">
			<!--- The filters that narrow that set, posted back so it survives a save whole.  They are
				re-read and re-validated on arrival like any other request value, and they carry the
				quote stripped form, which stripping again leaves alone. --->
			<input type="hidden" name="accn2" value="#encodeForHtml(variables.accn2)#" id="accn2">
			<input type="hidden" name="colln2" value="#encodeForHtml(variables.colln2)#" id="colln2">
			<input type="hidden" name="enteredby2" value="#encodeForHtml(variables.enteredby2)#" id="enteredby2">
			<input type="hidden" name="collection_cde" value="#encodeForHtml(collection_cde)#" id="collection_cde">
			<input type="hidden" name="institution_acronym" value="#encodeForHtml(institution_acronym)#" id="institution_acronym">
			<input type="hidden" name="collection_object_id" value="#encodeForHtml(collection_object_id)#"  id="collection_object_id"/>
			<input type="hidden" name="loaded" value="waiting approval"  id="loaded"/>
            <table width="100%" id="theTable" style="display:show;height: auto; ">
                <!--- whole page table --->
				<tr>
					<td colspan="2" style="border-bottom: 1px solid black; " align="center">
						<div id="loadedMsgDiv">#encodeForHtml(loadedMsg)#</div>
					</td>
				</tr>
				<tr><td width="50%" valign="top"><!--- left top of page --->
					<table class="fs">
                        <!--- cat item IDs --->
						<tr>
                            <td valign="top" <cfif collection_cde is "Mala">style="background-color: ##5698e2;padding-bottom: 4px;"</cfif><cfif collection_cde is "IZ">style="background-color: ##cd991c;padding-bottom: 4px;"</cfif><cfif collection_cde is "Mamm">style="background-color: ##eff2a4;padding-bottom: 4px;"</cfif><cfif collection_cde is "Ich">style="background-color: ##98c9eb;padding-bottom: 4px;"</cfif><cfif collection_cde is "Orn">style="background-color: ##e68250;padding-bottom: 4px;"</cfif><cfif collection_cde is "IP">style="background-color: ##b8a4bc"</cfif><cfif collection_cde is "VP">style="background-color: ##b9b69e;padding-bottom: 4px;"</cfif><cfif collection_cde is "Herp">style="background-color: ##92a462;padding-bottom: 4px;"</cfif><cfif collection_cde is "Cryo">style="background-color: ##cbd9ee;padding-bottom: 4px;"</cfif><cfif collection_cde is "Ent">style="background-color: ##eedecb;padding-bottom: 4px;"</cfif><cfif collection_cde is "MCZ">style="background-color: ##a5acbf"</cfif><cfif collection_cde is "SC">style="background-color: ##c8bee8;padding-bottom: 4px;"</cfif>>
								<div id="modeDisplayDiv"><cfif len(#loadedMsg#)gt 0>FIX<cfelse>#encodeForHtml(ucase(variables.pMode))#</cfif></div>
                                    &nbsp;&nbsp;<b>#encodeForHtml(institution_acronym)#:#encodeForHtml(collection_cde)#</b>

								<!---
								<span class="f11a">Coll:</span>
								<select name="colln" id="colln" class="reqdClr" onchange="changeCollection(this.value)">
									<cfloop query="ctcollection">
										<option <cfif data.collection_cde is ctcollection.collection_cde and data.institution_acronym is ctcollection.institution_acronym> selected="selected"</cfif>
											value="#institution_acronym#:#collection_cde#">#collection#</option>
									</cfloop>
								</select>
								--->
								<span id="catNumLbl" class="f11a">Cat##</span>
								<input type="text" name="cat_num" value="#encodeForHtml(cat_num)#" title="CAT_NUM" size="11" id="cat_num">
								<cfif isdefined("session.CustomOtherIdentifier") and len(#session.CustomOtherIdentifier#) gt 0>
									<span id="d_other_id_num_type_5">
										<span class="f11a">#encodeForHtml(session.CustomOtherIdentifier)#</span>
										<input type="hidden" name="other_id_num_type_5" value="#encodeForHtml(session.CustomOtherIdentifier)#" id="other_id_num_type_5" />
										<input type="text" name="other_id_num_5" value="#encodeForHtml(other_id_num_5)#" size="8" id="other_id_num_5">
									<!---	<span id="rememberLastId">
											<cfif isdefined("session.rememberLastOtherId") and session.rememberLastOtherId is 1>
												<span class="infoLink" onclick="rememberLastOtherId(0)">Nevermind</span>
											<cfelse>
												<span class="infoLink" onclick="rememberLastOtherId(1)">Increment this</span>
											</cfif>
										</span>--->
									</span>
								</cfif>
								<span class="f11a">Accn</span>
								<input type="text" name="accn" title="ACCN" value="#encodeForHtml(accn)#" size="9" class="reqdClr" id="accn" onchange="isGoodAccn();">
								<!--- TODO: link /dataentry/customizeDataEntry.cfm here, with id customizeForm, which changeMode
									shows only in entry mode, once that page is opened to data_entry. --->
                            <cfif isdefined("session.CustomOtherIdentifier") and len(#session.CustomOtherIdentifier#) gt 0><br></cfif> &nbsp;<input type="hidden" name="mask_record" value="0" />
                                     <span class="f11a">
                                    <input type="checkbox" style="vertical-align: bottom;" name="mask_record" value="1" <cfif #mask_record# EQ "1">checked</cfif>> mask record</input>
                                </span>
							</td>
						</tr>
					</table>
                    <!---------------------------------- / cat item IDs ---------------------------------------------->
				<table class="fs">
                        <!--- agents --->
						<tr>
							<td rowspan="99" valign="top">
								<img src="/images/info.gif" onClick="getMCZDocs('Agent-Data Entry')" class="likeLink" alt="[ help ]">
							</td>
							<cfloop from="1" to="8" index="i">
								<cfif i is 1 or i is 3 or i is 5 or i is 7><tr></cfif>
								<td id="d_collector_role_#i#" align="right">
									<select name="collector_role_#i#" title="COLLECTOR_ROLE_#i#" size="1" <cfif i is 1>class="reqdClr"</cfif> id="collector_role_#i#">
										<option <cfif evaluate("data.collector_role_" & i) is "c">selected="selected"</cfif> value="c">Collector&nbsp;&nbsp;&nbsp; </option>
										<cfif i gt 1>
											<option <cfif evaluate("data.collector_role_" & i) is "p">selected="selected"</cfif> value="p">Preparator</option>
										</cfif>
									</select>
								</td>
								<td  id="d_collector_agent_#i#" nowrap="nowrap">
									<span class="f11a">#i#</span>
									<input title="COLLECTOR_AGENT_#i#" type="text" name="collector_agent_#i#" value="#encodeForHtml(evaluate("data.collector_agent_" & i))#"
										<cfif i is 1>class="reqdClr"</cfif> id="collector_agent_#i#"
										onchange="getAgent('nothing',this.id,'dataEntry',this.value);"
										onkeypress="return noenter(event);">
									<span class="infoLink" onclick="copyAllAgents('collector_agent_#i#');">Copy2All</span>
								</td>
								<cfif i is 2 or i is 4 or i is 6 or i is 8></tr></cfif>
							</cfloop>
					</table><!---- / agents------------->

					<table class="fs">
					    <!------ other IDs ------------------->
						<tr>
							<td rowspan="99" valign="top">
								<img src="/images/info.gif" border="0" onClick="getMCZDocs('Other ID - Data Entry')" class="likeLink" alt="[ help ]">
							</td>
						</tr>
						<cfloop from="1" to="4" index="i">
							<tr>
								<td id="d_other_id_num_#i#">
									<span class="f11a">OtherID #i#</span>
									<select name="other_id_num_type_#i#" title="OTHER_ID_NUM_TYPE_#i#" style="width:250px"
										id="other_id_num_type_#i#"
										onChange="this.className='reqdClr';dataEntry.other_id_num_#i#.className='reqdClr';dataEntry.other_id_num_#i#.focus();">
										<option value=""></option>
										<cfloop query="ctOtherIdType">
											<option <cfif evaluate("data.other_id_num_type_" & i) is ctOtherIdType.other_id_type> selected="selected" </cfif>
												value="#encodeForHtml(other_id_type)#">#encodeForHtml(other_id_type)#</option>
										</cfloop>
									</select>
									<input type="text" name="other_id_num_#i#" title="OTHER_ID_NUM_#i#" value="#encodeForHtml(evaluate("data.other_id_num_" & i))#" id="other_id_num_#i#">
								</td>
							</tr>
						</cfloop>
					</table>
                    <!---- /other IDs ---->
					<table class="fs">
					    <!----- identification ----->
						<tr>
							<td rowspan="99" valign="top">
								<img src="/images/info.gif" onClick="getMCZDocs('Identification')" class="likeLink" alt="[ help ]">
							</td>
							<td align="right">
								<span class="f11a">Scientific&nbsp;Name</span>
							</td>
							<td width="100%">
								<input type="text" title="TAXON_NAME" name="taxon_name" value="#encodeForHtml(taxon_name)#" class="reqdClr" size="40"
									id="taxon_name"
									onchange="taxaPickOptional('nothing',this.id,'dataEntry',this.value)">
							</td>
						</tr>
						<tr>
							<td align="right"><span class="f11a">ID By</span></td>
							<td>
								<input type="text" name="id_made_by_agent" value="#encodeForHtml(id_made_by_agent)#" class="reqdClr" size="40"
									id="id_made_by_agent" title="ID_MADE_BY_AGENT"
									onchange="getAgent('nothing',this.id,'dataEntry',this.value);"
									onkeypress="return noenter(event);">
								<span class="infoLink" onclick="copyAllAgents('id_made_by_agent');">Copy2All</span>
							</td>
						</tr>
						<tr>
							<td align="right"><span class="f11a">Nature</span></td>
							<td>
								<select name="nature_of_id" class="reqdClr" id="NATURE_OF_ID" title="NATURE_OF_ID">
									<cfloop query="ctnature">
										<option <cfif data.nature_of_id is ctnature.nature_of_id> selected="selected" </cfif>
											value="#encodeForHtml(ctnature.nature_of_id)#">#encodeForHtml(ctnature.nature_of_id)#</option>
									</cfloop>
								</select>
							</td>
						</tr>
						<tr>
							<td align="right"><span class="f11a">Date</span></td>
							<td>
								<input type="text" name="made_date" value="#encodeForHtml(made_date)#" id="made_date" title="MADE_DATE" style="width: 154px;">
								<span class="infoLink" onclick="copyAllDates('made_date');">Copy2All</span>
							</td>
						</tr>
						<tr id="d_identification_remarks">
							<td align="right"><span class="f11a">ID Remark</span></td>
							<td><input type="text" name="identification_remarks" title="IDENTIFICATION_REMARKS" value="#encodeForHTML(identification_remarks)#"
								id="identification_remarks" size="75">
							</td>
						</tr>
					</table><!------ /identification -------->
					<table class="fs"><!----- locality ---------->
					 	<tr>
							<td rowspan="99" valign="top">
								<img src="/images/info.gif" onClick="getMCZDocs('Locality - Data Entry')" class="likeLink" alt="[ help ]">
							</td>
							<td align="right"><span class="f11a">Higher Geog</span></td>
							<td>
								<input type="text" name="higher_geog" title="HIGHER_GEOG" class="reqdClr" id="higher_geog" value="#encodeForHtml(higher_geog)#" size="75"
									onchange="getGeog('nothing',this.id,'dataEntry',this.value)">
							</td>
						</tr>
						<tr>
							<td align="right"><span class="f11a">Spec&nbsp;Locality&nbsp;</span></td>
							<td nowrap="nowrap">
								<input type="text" name="spec_locality" title="SPEC_LOCALITY" class="reqdClr"
									id="spec_locality"	value="#encodeForHtml(spec_locality)#" size="75">
							</td>
						</tr>

						<tr>
							<td align="right"><span class="f11a">Verbatim Locality</span></td>
							<td>
								<input type="text"  name="verbatim_locality"
									class="reqdClr" size="75"
									id="verbatim_locality" title="VERBATIM_LOCALITY" value="#encodeForHTML(verbatim_locality)#">
							<!---	<span class="infoLink" onclick="document.getElementById('verbatim_locality').value=document.getElementById('spec_locality').value;">
									&nbsp;Use&nbsp;Specloc
								</span>--->
							</td>
						</tr>
						<tr>
							<td align="right"><span class="f11a">Verbatim Depth</span></td>
							<td>
								<input type="text"  name="verbatimdepth"
									class="" size="75"
									id="verbatimdepth" title="VERBATIM Depth" value="#encodeForHTML(verbatimdepth)#">
							</td>
						</tr>
						<tr>
							<td align="right"><span class="f11a">Verbatim Elevation</span></td>
							<td>
								<input type="text"  name="verbatimelevation"
									class="" size="75"
									id="verbatimelevation" title="VERBATIM Elevation" value="#encodeForHTML(verbatimelevation)#">
							</td>
						</tr>
						<tr>
						<tr>
							<td align="right"><span class="f11a">Verbatim Date</span></td>
							<td>
								<input type="text" name="verbatim_date" title="VERBATIM_DATE" class="reqdClr" value="#encodeForHTML(verbatim_date)#" id="verbatim_date" size="14">
								<span class="infoLink"
									onClick="copyVerbatim($('##verbatim_date').val());"> >> </span>
								<span class="f11a">Begin</span>
								<input type="text" name="began_date" class="reqdClr" title="BEGAN_DATE" value="#encodeForHtml(began_date)#" id="began_date" size="10">
								<span class="infoLink" onclick="copyAllDates('began_date');">Copy2All</span>
								<span class="f11a">End</span>
								<input type="text" name="ended_date" title="ENDED_DATE" class="reqdClr" value="#encodeForHtml(ended_date)#" id="ended_date" size="10">
								<span class="infoLink" onclick="copyAllDates('ended_date');">Copy2All</span>
							</td>
						</tr>
                         <tr>
                            <td align="right"><span class="f11a">Collecting Time</span></td>
                            <td><input type="text" name="collecting_time" title="COLLECTING_TIME" value="#encodeForHtml(collecting_time)#" id="collecting_time" size="14"></td>
						</tr>
						<tr>
						<tr>
							<td colspan="2" id="dateConvertStatus"></td>
						</tr>
						<tr>
							<td align="right"><span class="f11a">Collecting Method</span></td>
							<td>
								<table>
									<tr>
										<td>
											<input type="text" name="collecting_method" value="#encodeForHtml(collecting_method)#" title="COLLECTING_METHOD" id="collecting_method">
										</td>
										<td align="right"><span class="f11a">Collecting Source</span></td>
										<td>
											<cfif len(collecting_source) gt 0>
												<cfset thisCollSrc=collecting_source>
											<cfelse>
												<cfif collection_cde is "VP" OR collection_cde is "IP" >
													<cfset thisCollSrc="rock/outcrop">
												<cfelse>
													<cfset thisCollSrc="wild caught">
												</cfif>
											</cfif>
											<select name="collecting_source"
												size="1"
												id="collecting_source" title="COLLECTING_SOURCE"
												class="reqdClr">
												<option value=""></option>
												<cfloop query="ctcollecting_source">
													<option
														<cfif collecting_source is thisCollSrc> selected </cfif>
														value="#encodeForHtml(collecting_source)#">#encodeForHtml(collecting_source)#</option>
												</cfloop>
											</select>
										</td>
									</tr>
								</table>
							</td>
						</tr>
						<tr id="d_habitat_desc">
							<td align="right"><span class="f11a">Habitat</span></td>
							<td>
								<input type="text" name="habitat_desc" title="HABITAT_DESC" size="50" id="habitat_desc" value="#encodeForHtml(habitat_desc)#">
							</td>
						</tr>
						<tr id="d_associated_species">
							<td align="right"><span class="f11a">Associated&nbsp;Species</span></td>
							<td>
								<input type="text" title="ASSOCIATED_SPECIES" name="associated_species" size="75" id="associated_species" value="#encodeForHtml(associated_species)#">
							</td>
						</tr>
						<tr id="d_coll_object_habitat">
							<td align="right"><span class="f11a">Microhabitat</span></td>
							<td>
								<input type="text" title="COLL_OBJECT_HABITAT" name="coll_object_habitat" size="75" id="coll_object_habitat" value="#encodeForHtml(coll_object_habitat)#">
							</td>
						</tr>
                          <tr>
                        <td align="right"><span class="f11a">Verbatim Coordinates</span></td>
                        <td>
                        <input type="text" title="verbatimcoordinates" name="verbatimcoordinates" size="75" id="verbatimcoordinates" value="#encodeForHTML(verbatimcoordinates)#"><span class="f11a">(summary as given)</span></td></tr>
     <td align="right"><span class="f11a">Verbatim Latitude</span></td>
                      <td><input type="text" title="verbatimLatitude" name="verbatimlatitude" size="14" id="verbatimlatitude" value="#encodeForHTML(verbatimlatitude)#">
                        <span class="f11a">Verbatim Longitude</span>
                       <input type="text" title="verbatimlongitude" name="verbatimlongitude" size="14" id="verbatimlongitude" value="#encodeForHTML(verbatimlongitude)#"></td></tr>

                      <tr><td align="right"><span class="f11a">Verbatim Coordinate System</span></td>
                       <td><input type="text" title="verbatimcoordinatesystem" name="verbatimcoordinatesystem" size="24" id="verbatimcoordinatesystem" value="#encodeForHtml(verbatimcoordinatesystem)#"><span class="f11a">(e.g., decimal degrees, degrees minutes seconds, etc.)</span></td></tr>
                        <td align="right"><span class="f11a">Verbatim SRS or Datum</span></td>
                        <td><input type="text" title="verbatimsrs" name="verbatimsrs" size="24" id="verbatimsrs" value="#encodeForHtml(verbatimsrs)#"><span class="f11a">(e.g., WGS84, Clark 1866, etc.)</span></td>
                        </tr>
						<tr>
						<tr id="d_orig_elev_units">
							<td align="right">

                                <span class="f11a">Elevation between</span></td>
								<td><input type="text" title="MINIMUM_ELEVATION" name="minimum_elevation" size="4" value="#encodeForHtml(minimum_elevation)#" id="minimum_elevation">
								<span class="infoLink"
									onclick="document.getElementById('maximum_elevation').value=document.getElementById('minimum_elevation').value";>&nbsp;>>&nbsp;</span>
								<input type="text" title="MAXIMUM_ELEVATION" name="maximum_elevation" size="4" value="#encodeForHtml(maximum_elevation)#" id="maximum_elevation">
								<select name="orig_elev_units" size="1" title="ORIG_ELEV_UNITS" id="orig_elev_units" style="width: 47px;">
									<option value=""></option>
									<cfloop query="ctOrigElevUnits">
										<option
											<cfif data.orig_elev_units is ctOrigElevUnits.orig_elev_units> selected="selected" </cfif>
											value="#encodeForHtml(orig_elev_units)#">#encodeForHtml(orig_elev_units)#</option>
									</cfloop>
								</select>
                        <span class="f11a">(minimum-maximum)</span>
							</td>
						</tr>
<!---Hide depth from this form for some departments (it is still accessible if needed on the grid views)--->
						<cfif collection_cde is not "VP" and collection_cde is not "IP" and collection_cde is not "Orn" and collection_cde is not "Model">
						<tr id="d_depth_units">
							<td align="right">

                                <span class="f11a">Depth between</span></td>
								<td><input type="text" name="min_depth" size="4" title="MIN_DEPTH" value="#encodeForHtml(min_depth)#" id="min_depth">
								<span class="infoLink"	onclick="document.getElementById('max_depth').value=document.getElementById('min_depth').value";>&nbsp;>>&nbsp;</span>

								<input type="text" name="max_depth" size="4" title="MAX_DEPTH" value="#encodeForHtml(max_depth)#" id="max_depth">

								<select name="depth_units" title="DEPTH_UNITS" size="1"  style="width: 47px;" id="depth_units">
									<option value=""></option>
									<cfloop query="ctDepthUnits">
										<option
											<cfif data.depth_units is ctDepthUnits.depth_units> selected="selected" </cfif>
											value="#encodeForHtml(depth_units)#">#encodeForHtml(depth_units)#</option>
									</cfloop>
								</select>

                       <span class="f11a">(shallowest-deepest)</span>
							</td>
						</tr>
						</cfif>
						<tr id="d_coll_event_remarks">
							<td align="right"><span class="f11a">Coll.&nbsp;Event&nbsp;Remark</span></td>
							<td>
								<input type="text" title="COLL_EVENT_REMARKS" name="coll_event_remarks" size="75" value="#encodeForHTML(coll_event_remarks)#" id="coll_event_remarks">
							</td>
						</tr>
						<tr id="d_locality_remarks">
							<td align="right"><span class="f11a" onclick="checkPicked()">Locality Remark</span></td>
							<td>
								<input type="text" title="LOCALITY_REMARKS" name="locality_remarks" size="75" value="#encodeForHTML(locality_remarks)#" id="locality_remarks">
							</td>
						</tr>
        	<tr>
							<td colspan="3">
								<table>
								  <tr>
                                    <td><span class="f11a">OR only use ID</span></td>
                                        <td id="d_locality_id" class="extLoc">
											<label style="float: left;padding-left: 1em;" for="fetched_locid">Existing Locality ID</label>
											<input type="hidden" id="fetched_locid">
											<input type="text" name="locality_id" title="LOCALITY_ID" id="locality_id" value="#encodeForHtml(locality_id)#" readonly class="readClr" size="8">
											<span class="infoLink" id="localityPicker"
												onclick="LocalityPick('locality_id','spec_locality','dataEntry','turnSaveOn'); return false;">
												Pick&nbsp;Locality&nbsp;&nbsp;
											</span>
											<span class="infoLink"
												id="localityUnPicker"
												style="display:none;"
												onclick="unpickLocality()">
												Depick&nbsp;Locality
											</span>
										</td>
										<td id="d_collecting_event_id" class="extLoc">
											<label style="text-align: right;padding-left:3px;" for="collecting_event_id">Existing Event ID</label>
											<input title="EXISTING_EVENT_ID" type="text" name="collecting_event_id" id="collecting_event_id" value="#encodeForHtml(collecting_event_id)#" readonly class="readClr" size="8"
                                                style="margin-right: 3px;">
											<input type="hidden" id="fetched_eventid">
											<span class="infoLink" id="eventPicker" onclick="findCollEvent('collecting_event_id','dataEntry','verbatim_locality'); return false;">
												Pick Event&nbsp;
											</span>
											<span class="infoLink" id="eventUnPicker" style="display:none;" onclick="unpickEvent()">
												Depick&nbsp;Event
											</span>
										</td>
									</tr>
								</table>
							</td>
						</tr>
					</table><!----- /locality ---------->
				</td> <!---- end top left --->

				<td valign="top">
				<!----- right column ---->
				<table class="fs" id="d_orig_lat_long_units">
				    <!------- coordinates ------->
					<tr>
						<td rowspan="99" valign="top">
							<img src="/images/info.gif" border="0" onClick="getMCZDocs('Georeferencing - Data Entry')" class="likeLink" alt="[ help ]">
						</td>
						<td>
							<table>
								<tr>
									<td align="right"><span class="f11a">Original&nbsp;lat/long&nbsp;Units</span></td>
									<td colspan="99" width="100%">
										<cfset thisLLUnits=#ORIG_LAT_LONG_UNITS#>
										<select name="orig_lat_long_units" title="ORIG_LAT_LONG_UNITS" id="orig_lat_long_units"
											onChange="switchActive(this.value);dataEntry.max_error_distance.focus();">
											<option value=""></option>
											<cfloop query="ctunits">
											  <option <cfif data.orig_lat_long_units is ctunits.orig_lat_long_units> selected="selected" </cfif>
												value="#encodeForHtml(ctunits.ORIG_LAT_LONG_UNITS)#">#encodeForHtml(ctunits.ORIG_LAT_LONG_UNITS)#</option>
											</cfloop>
										</select>
									</td>
									<td valign="top">
                                            <span style="font-size:small" class="likeLink" onclick="geolocate()">GEOLOCATE</span>
                                                                        </td>
                                                                        <td valign="top">
                                                                        	<div id="geoLocateResults" style="font-size:small"></div>
                                                                        </td>
								</tr>
							</table>
						</td>
					</tr>
					<tr>
						<td>
							<div id="lat_long_meta" class="noShow">
								<table>
									<tr>
										<td align="right"><span class="f11a">Max Error</span></td>
										<td>
											<input type="text" title="MAX_ERROR_DISTANCE" name="max_error_distance" id="max_error_distance" value="#encodeForHtml(max_error_distance)#" size="10">
											<select name="max_error_units" title="MAX_ERROR_UNITS" size="1" id="max_error_units">
												<option value=""></option>
												<cfloop query="cterror">
												  <option
												  <cfif cterror.LAT_LONG_ERROR_UNITS is data.max_error_units> selected="selected" </cfif>
													value="#encodeForHtml(cterror.LAT_LONG_ERROR_UNITS)#">#encodeForHtml(cterror.LAT_LONG_ERROR_UNITS)#</option>
												</cfloop>
											</select>
										</td>
										<td align="right"><span class="f11a">Extent</span></td>
										<td>
											<input type="text" title="EXTENT" name="extent" id="extent" value="#encodeForHtml(extent)#" size="10">
										</td>
									</tr>
									<tr>
										<td align="right"><span class="f11a">GPS Accuracy</span></td>
										<td>
											<input type="text" title="GPSACCURACY" name="gpsaccuracy" id="gpsaccuracy" value="#encodeForHtml(gpsaccuracy)#" size="10">
										</td>
										<td align="right"><span class="f11a">Datum</span></td>
										<td>
											<select name="datum" title="DATUM" size="1" class="reqdClr" id="datum">
												<option value=""></option>
												<cfloop query="ctdatum">
													<option <cfif data.datum is ctdatum.datum> selected="selected" </cfif>
														value="#encodeForHtml(datum)#">#encodeForHtml(datum)#</option>
												</cfloop>
											</select>
										</td>
									</tr>
									<tr>
										<td align="right">
											<span class="f11a">Determiner</span>
										</td>
										<td>
											<input type="text" name="determined_by_agent" value="#encodeForHtml(determined_by_agent)#" class="reqdClr"
												id="determined_by_agent"
												onchange="getAgent('nothing',this.id,'dataEntry',this.value);"
												onkeypress="return noenter(event);">
										</td>
										<td align="right"><span class="f11a"> Date</span></td>
										<td>
											<input type="text" title="DETERMINED_DATE" name="determined_date" class="reqdClr" value="#encodeForHtml(determined_date)#" id="determined_date">
											<span class="infoLink" onclick="copyAllDates('determined_date');">Copy2All</span>
										</td>
									</tr>
									<tr>
										<td align="right"><span class="f11a">Reference</span></td>
										<td colspan="3" nowrap="nowrap">
											<input type="text" title="LAT_LONG_REF_SOURCE" name="lat_long_ref_source" id="lat_long_ref_source"  class="reqdClr"
												size="60" value="#encodeForHtml(lat_long_ref_source)#">
										        <script>
										            $(function() {
      											         $("##lat_long_ref_source").autocomplete({source:"component//functions.cfc?method=getLatLonRefSourceFilter",minLength:2 });
											    });
										        </script>
										</td>
									</tr>
									<tr>
										<td align="right"><span class="f11a">Georef Meth</span></td>
										<td>
											<select name="georefmethod" size="1" title="GEOREFMETHOD" class="reqdClr" style="width:130px" id="georefmethod">
												<cfloop query="ctgeorefmethod">
													<option <cfif data.georefmethod is ctgeorefmethod.georefmethod> selected="selected" </cfif>
														value="#encodeForHtml(ctgeorefmethod.georefmethod)#">#encodeForHtml(ctgeorefmethod.georefmethod)#</option>
												</cfloop>
											</select>
										</td>
										<td align="right"><span class="f11a">Verification</span></td>
										<td>
											<cfset thisverificationstatus = #verificationstatus#>
											<select title="VERIFICATIONSTATUS" name="verificationstatus" size="1" class="reqdClr" id="verificationstatus">
												<cfloop query="ctverificationstatus">
													<option <cfif data.verificationstatus is ctverificationstatus.verificationstatus> selected="selected" </cfif>
														value="#encodeForHtml(ctverificationstatus.verificationstatus)#">#encodeForHtml(ctverificationstatus.verificationstatus)#</option>
												</cfloop>
											</select>
										</td>
									</tr>
									<tr id="d_lat_long_remarks">
										<td align="right"><span class="f11a">LatLongRemk</span></td>
										<td colspan="3">
											<input type="text" name="lat_long_remarks" size="80" value="#encodeForHTML(lat_long_remarks)#" id="lat_long_remarks">
										</td>
									</tr>
								</table>
							</div>
							<div id="dms" class="noShow">
								<table>
									<tr>
										<td align="right"><span class="f11a">Lat Deg</span></td>
										<td>
											<input type="text" title="LATDEG" name="latdeg" size="4" id="latdeg" class="reqdClr" value="#encodeForHtml(latdeg)#">
										</td>
										<td align="right"><span class="f11a">Min</span></td>
										<td>
											<input type="text"
												 name="LATMIN"
												size="4"
												id="latmin"
												class="reqdClr"
												value="#encodeForHtml(LATMIN)#"
                                                title="LATMIN">
										</td>
										<td align="right"><span class="f11a">Sec</span></td>
										<td>
											<input type="text"
												 name="latsec"
												size="6"
												id="latsec"
												class="reqdClr"
												value="#encodeForHtml(latsec)#"
                                                title="LATSEC">
											</td>
										<td align="right"><span class="f11a">Dir</span></td>
										<td>
											<select name="latdir" title="LATDIR" size="1" id="latdir" class="reqdClr">
												<option value=""></option>
												<option <cfif #LATDIR# is "N"> selected </cfif>value="N">N</option>
												<option <cfif #LATDIR# is "S"> selected </cfif>value="S">S</option>
											  </select>
										</td>
									</tr>
									<tr>
										<td align="right"><span class="f11a">Long Deg</span></td>
										<td>
											<input type="text"
												name="longdeg"
												size="4"
												id="longdeg"
												class="reqdClr"
												value="#encodeForHtml(longdeg)#"
                                                title="LONGDEG">
										</td>
										<td align="right"><span class="f11a">Min</span></td>
										<td>
											<input type="text"
												name="longmin"
												size="4"
												id="longmin"
												class="reqdClr"
												value="#encodeForHtml(longmin)#"
                                                title="LONGMIN">
										</td>
										<td align="right"><span class="f11a">Sec</span></td>
										<td>
											<input type="text"
												 name="longsec"
												size="6"
												id="longsec"
												class="reqdClr"
												value="#encodeForHtml(longsec)#"
                                                title="LONGSEC">
										</td>
										<td align="right"><span class="f11a">Dir</span></td>
										<td>
											<select name="longdir" size="1" title="LONGDIR" id="longdir" class="reqdClr">
												<option value=""></option>
												<option <cfif #LONGDIR# is "E"> selected </cfif>value="E">E</option>
												<option <cfif #LONGDIR# is "W"> selected </cfif>value="W">W</option>
											  </select>
										</td>
									</tr>
								</table>
							</div>
							<div id="ddm" class="noShow">
								<table>
									<tr>
										<td align="right"><span class="f11a">Lat Deg</span></td>
										<td>
											<input type="text"
												 name="decLAT_DEG"
												size="4"
												id="decLAT_DEG"
												class="reqdClr"
												value="#encodeForHtml(latdeg)#"
                                                title="DEC_LAT_DEG"
												onchange="dataEntry.latdeg.value=this.value;">
										</td>
										<td align="right"><span class="f11a">Dec Min</span></td>
										<td>
											<input type="text"
												name="dec_lat_min"
												 size="8"
												id="dec_lat_min"
                                                title="DEC_LAT_MIN"
												class="reqdClr"
												value="#encodeForHtml(dec_lat_min)#">
										</td>
										<td align="right"><span class="f11a">Dir</span></td>
										<td>
											<select name="decLAT_DIR"
												size="1"
												id="decLAT_DIR"
												class="reqdClr"
                                                title="LATDIR"
												onchange="dataEntry.latdir.value=this.value;">
												<option value=""></option>
												<option <cfif #LATDIR# is "N"> selected </cfif>value="N">N</option>
												<option <cfif #LATDIR# is "S"> selected </cfif>value="S">S</option>
											</select>
										</td>
									</tr>
									<tr>
										<td align="right"><span class="f11a">Long Deg</span></td>
										<td>
											<input type="text"
												name="decLONGDEG"
												size="4"
												id="decLONGDEG"
                                                title="LONGDEG"
												class="reqdClr"
												value="#encodeForHtml(longdeg)#"
												onchange="dataEntry.longdeg.value=this.value;">
										</td>
										<td align="right"><span class="f11a">Dec Min</span></td>
										<td>
											<input type="text"
												name="DEC_LONG_MIN"
												size="8"
												id="dec_long_min"
												class="reqdClr"
												value="#encodeForHtml(DEC_LONG_MIN)#">
										</td>
										<td align="right"><span class="f11a">Dir</span></td>
										<td>
											<select name="decLONGDIR"
												 size="1"
												id="decLONGDIR"
												class="reqdClr"
                                                title="LONGDIR"
												onchange="dataEntry.longdir.value=this.value;">
												<option value=""></option>
												<option <cfif #LONGDIR# is "E"> selected </cfif>value="E">E</option>
												<option <cfif #LONGDIR# is "W"> selected </cfif>value="W">W</option>
											</select>
										</td>
									</tr>
								</table>
							</div>
							<div id="dd" class="noShow">
								<span class="f11a">Dec Lat</span>
								<input type="text"
									 name="dec_lat"
									size="8"
									id="dec_lat"
                                    title="DEC_LAT"
									class="reqdClr"
									value="#encodeForHtml(dec_lat)#">
								<span class="f11a">Dec Long</span>
									<input type="text"
										 name="dec_long"
										size="8"
                                        title="DEC_LONG"
										id="dec_long"
										class="reqdClr"
										value="#encodeForHtml(dec_long)#">
							</div>
							<div id="utm" class="noShow">
								<span class="f11a">UTM Zone</span>
								<input type="text"
									 name="utm_zone"
									size="8"
									id="utm_zone"
                                    title="UTM_ZONE"
									class="reqdClr"
									value="#encodeForHtml(utm_zone)#">
								<span class="f11a">UTM E/W</span>
								<input type="text"
									 name="utm_ew"
                                     title="UTM_EW"
									size="8"
									id="utm_ew"
									class="reqdClr"
									value="#encodeForHtml(utm_ew)#">
								<span class="f11a">UTM N/S</span>
								<input type="text"
									 name="utm_ns"
									size="8"
									id="utm_ns"
                                    title="UTM_NS"
									class="reqdClr"
									value="#encodeForHtml(utm_ns)#">
							</div>
						</td>
					</tr>
				</table><!---- /coordinates ---->

				<cfif collection_cde is "ES" or collection_cde is "VP" or collection_cde is "IP">
				    <!---------- geology ---------->
					<div id="geolCell">
						<table class="fs">
							<tr>
								<td>
									<img src="/images/info.gif" border="0" onClick="getMCZDocs('Geology Attributes - Data Entry')" class="likeLink" alt="[ help ]">
									<table>
										<tr>
											<th nowrap="nowrap"><span class="f11a">Geol Att.</span></th>
											<th><span class="f11a">Geol Att. Value</span></th>
											<th><span class="f11a">Determiner</span></th>
											<th><span class="f11a">Date</span></th>
											<th><span class="f11a">Method</span></th>
											<th><span class="f11a">Remark</span></th>
										</tr>
										<cfloop from="1" to="6" index="i">
											<cfset thisAttribute= evaluate("data.geology_attribute_" & i)>
											<cfset thisVal= evaluate("data.geo_att_value_" & i)>
											<cfset thisDeterminer= evaluate("data.geo_att_determiner_" & i)>
											<cfset thisDate= evaluate("data.geo_att_determined_date_" & i)>
											<cfset thisMeth= evaluate("data.geo_att_determined_method_" & i)>
											<cfset thisRemark= evaluate("data.geo_att_remark_" & i)>
											<div id="#i#">
											<tr id="d_geology_attribute_#i#">
												<td>
													<select name="geology_attribute_#i#" id="geology_attribute_#i#" size="1" title="GEOLOGY_ATTRIBUTE_#i#" onchange="populateGeology(this.id);">
														<option value=""></option>
														<cfloop query="ctgeology_attribute">
															<option
																<cfif thisAttribute is geology_attribute> selected="selected" </cfif>
																	value="#encodeForHtml(geology_attribute)#">#encodeForHtml(geology_attribute)#</option>
														</cfloop>
													</select>
												</td>
												<td>
													<select title="GEO_ATT_VALUE_#i#" name="geo_att_value_#i#" id="geo_att_value_#i#">
														<option value="#encodeForHtml(thisVal)#">#encodeForHtml(thisVal)#</option>
													</select>
												</td>
												<td>
													<input type="text"
														name="geo_att_determiner_#i#"
														id="geo_att_determiner_#i#"
														value="#encodeForHtml(thisDeterminer)#"
                                                        title="GEO_ATT_DETERMINER_#i#"
														onchange="getAgent('nothing',this.id,'dataEntry',this.value);"
														onkeypress="return noenter(event);">
												</td>
												<td>
													<input type="text"
                                                    title="GEO_ATT_DETERMINED_DATE_#i#"
														name="geo_att_determined_date_#i#"
														id="geo_att_determined_date_#i#"
														value="#encodeForHtml(thisDate)#"
														size="10">
												</td>
												<td>
													<input type="text"
														name="geo_att_determined_method_#i#"
                                                        title="GEO_ATT_DETERMINED_METHOD_#i#"
														id="geo_att_determined_method_#i#"
														value="#encodeForHtml(thisMeth)#"
														size="15">
												</td>
												<td>
													<input type="text"
                                                    title="GEO_ATT_REMARK_#i#"
														name="geo_att_remark_#i#"
														id="geo_att_remark_#i#"
														value="#encodeForHtml(thisRemark)#"
														size="15">
												</td>
											</tr>
											</div>
										</cfloop>
									</table>
								</td>
							</tr>
						</table>
					</div>
				</cfif><!---- /geology ------->

				<table class="fs">
				    <!----- attributes ------->
					<tr>
						<td>
                     <img src="/images/info.gif" onClick="getMCZDocs('Attributes - Data Entry')" class="likeLink" alt="[ help ]">
							<cfif collection_cde is not "Ich" AND collection_cde is not "HerpOBS">
								<table cellpadding="0" cellspacing="0">
									<tr>
										<td nowrap="nowrap">
											<span class="f11a">Sex</span>
											 <input type="hidden" name="attribute_1" value="sex">
											 <select title="ATTRIBUTE_VALUE_1" name="attribute_value_1" size="1"
												id="attribute_value_1"
												<cfif #collection_cde# NEQ "IP" and #collection_cde# NEQ "VP" And #collection_cde# NEQ "IZ" And #collection_cde# NEQ "Mala" And #collection_cde# NEQ "Orn" And #collection_cde# NEQ "Herp" And #collection_cde# NEQ "HerpOBS" And #collection_cde# NEQ "Ich" And #collection_cde# NEQ "SC" And #collection_cde# NEQ "Cryo" And #collection_cde# NEQ "Ent">
													class="reqdClr d11a"
												<cfelse>
													class="d11a"
												</cfif>
												class="reqdClr"
												style="width: 80px">
												<option value=""></option>
												<cfloop query="ctSex_Cde">
													<option
														<cfif data.attribute_value_1 is #Sex_Cde#> selected </cfif>value="#encodeForHtml(Sex_Cde)#">#encodeForHtml(Sex_Cde)#</option>
												</cfloop>
											 </select>
											<span class="f11a">Date</span>
											<input type="text" title="ATTRIBUTE_DATE_1" name="attribute_date_1" value="#encodeForHtml(attribute_date_1)#" id="attribute_date_1" size="10"
											<cfif #collection_cde# NEQ "IP" and #collection_cde# NEQ "VP" And #collection_cde# NEQ "IZ" And #collection_cde# NEQ "Mala" And #collection_cde# NEQ "Orn" And #collection_cde# NEQ "Herp" And #collection_cde# NEQ "HerpOBS" And #collection_cde# NEQ "Ich" And #collection_cde# NEQ "SC" And #collection_cde# NEQ "Cryo" And #collection_cde# NEQ "Ent">
														class="reqdClr"
											</cfif>
											>
											<span class="infoLink" onclick="copyAttributeDates('attribute_date_1');">Sync Att.</span>
											<span class="f11a">Detr</span>
											<input type="text"
                                            title="ATTRIBUTE_DETERMINER_1"
												name="attribute_determiner_1"
												value="#encodeForHtml(attribute_determiner_1)#"
												<cfif #collection_cde# NEQ "IP" and #collection_cde# NEQ "VP" And #collection_cde# NEQ "IZ" And #collection_cde# NEQ "Mala" And #collection_cde# NEQ "Orn" And #collection_cde# NEQ "Herp" And #collection_cde# NEQ "HerpOBS" And #collection_cde# NEQ "Ich" And #collection_cde# NEQ "SC" And #collection_cde# NEQ "Cryo" And #collection_cde# NEQ "Ent">
													class="reqdClr"
												</cfif>
												onchange="getAgent('nothing',this.id,'dataEntry',this.value);"
												onkeypress="return noenter(event);"
												onblur="doAttributeDefaults();"
												id="attribute_determiner_1" />
											<span class="infoLink" onclick="copyAttributeDetr('attribute_determiner_1');">Sync Att.</span>
											<span class="f11a">Meth</span>
											<input
                                            size="15"
                                            title="ATTRIBUTE_DET_METH_1" type="text" name="attribute_det_meth_1"
												value="#encodeForHtml(attribute_det_meth_1)#"
												id="attribute_det_meth_1">
										</td>
									</tr>
									<cfif collection_cde is "Herp"><!--- " --->
										<tr>
											<td nowrap="nowrap">
												<input type="hidden" name="attribute_2" value="weight" />
												<span class="f11a">Weight&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;</span>
												<input type="text" name="attribute_value_2" value="#encodeForHtml(attribute_value_2)#" size="4" id="attribute_value_2">
												<select name="attribute_units_2" size="1" id="attribute_units_2" style="width: 40px;">
													<option value=""></option>
													<cfloop query="ctWeight_Units">
														<option <cfif #data.attribute_units_2# is #Weight_Units#> selected </cfif>value="#encodeForHtml(Weight_Units)#">#encodeForHtml(Weight_Units)#</option>
													</cfloop>
												</select>
												<span class="f11a">Date</span>
												<input type="text" title="ATTRIBUTE_DATE_2" name="attribute_date_2" value="#encodeForHtml(attribute_date_2)#" id="attribute_date_2" size="10" >
												<span class="f11a">Detr</span>
												<input type="text" title="ATTRIBUTE_DETERMINER_2" name="attribute_determiner_2" value="#encodeForHtml(attribute_determiner_2)#" size="12"
													onchange="getAgent('nothing',this.id,'dataEntry',this.value);"
													onkeypress="return noenter(event);"
													onblur="doAttributeDefaults();"
													id="attribute_determiner_2" />
												<span class="f11a">Meth</span>
												<input size="12" title="ATTRIBUTE_DET_METH_2" type="text" name="attribute_det_meth_2" value="#encodeForHtml(attribute_det_meth_2)#" id="attribute_det_meth_2">
												<span class="f11a">Rem</span>
												<input type="text" title="ATTRIBUTE_REMARKS_2" name="attribute_remarks_2" id="attribute_remarks_2" value="#encodeForHtml(attribute_remarks_2)#">
											</td>
										</tr>
										<tr>
											<td nowrap="nowrap">
												<input type="hidden" name="attribute_3" value="snout-vent length" />
												<span class="f11a">Snout-vent Length</span>
												<input type="text" name="attribute_value_3" value="#encodeForHtml(attribute_value_3)#" size="4" id="attribute_value_3">
												<select name="attribute_units_3" size="1" id="attribute_units_3" style="width: 40px;">
													<option value=""></option>
													<cfloop query="ctLength_Units">
														<option <cfif #data.attribute_units_3# is #length_units#> selected </cfif>value="#encodeForHtml(Length_Units)#">#encodeForHtml(length_units)#</option>
													</cfloop>
												</select>
												<span class="f11a">Date</span>
												<input type="text" title="ATTRIBUTE_DATE_3" name="attribute_date_3" value="#encodeForHtml(attribute_date_3)#" id="attribute_date_3" size="10" >
												<span class="f11a">Detr</span>
												<input type="text" title="ATTRIBUTE_DETERMINER_3" name="attribute_determiner_3" value="#encodeForHtml(attribute_determiner_3)#" size="12"
													onchange="getAgent('nothing',this.id,'dataEntry',this.value);"
													onkeypress="return noenter(event);"
													onblur="doAttributeDefaults();"
													id="attribute_determiner_3" />
												<span class="f11a">Meth</span>
												<input size="12" title="ATTRIBUTE_DET_METH_3" type="text" name="attribute_det_meth_3" value="#encodeForHtml(attribute_det_meth_3)#" id="attribute_det_meth_3">
												<span class="f11a">Rem</span>
												<input type="text" title="ATTRIBUTE_REMARKS_4" name="attribute_remarks_3" id="attribute_remarks_3" value="#encodeForHtml(attribute_remarks_3)#">
											</td>
										</tr>
										<tr>
											<td nowrap="nowrap">
												<input type="hidden" name="attribute_4" value="tail length" />
												<span class="f11a">Tail Length&nbsp;&nbsp;&nbsp;</span>
												<input type="text" name="attribute_value_4" value="#encodeForHtml(attribute_value_4)#" size="4" id="attribute_value_4">
												<select name="attribute_units_4" size="1" id="attribute_units_4" style="width: 40px;">
													<option value=""></option>
													<cfloop query="ctLength_Units">
														<option <cfif #data.attribute_units_4# is #length_units#> selected </cfif>value="#encodeForHtml(Length_Units)#">#encodeForHtml(length_units)#</option>
													</cfloop>
												</select>
												<span class="f11a">Date</span>
												<input type="text" title="ATTRIBUTE_DATE_4" name="attribute_date_4" value="#encodeForHtml(attribute_date_4)#" id="attribute_date_4" size="10" >
												<span class="f11a">Detr</span>
												<input type="text" title="ATTRIBUTE_DETERMINER_4" name="attribute_determiner_4" value="#encodeForHtml(attribute_determiner_4)#" size="12"
													onchange="getAgent('nothing',this.id,'dataEntry',this.value);"
													onkeypress="return noenter(event);"
													onblur="doAttributeDefaults();"
													id="attribute_determiner_4" />
												<span class="f11a">Meth</span>
												<input size="12" title="ATTRIBUTE_DET_METH_4" type="text" name="attribute_det_meth_4" value="#encodeForHtml(attribute_det_meth_4)#" id="attribute_det_meth_4">
												<span class="f11a">Rem</span>
												<input type="text" title="ATTRIBUTE_REMARKS_4" name="attribute_remarks_4" id="attribute_remarks_4" value="#encodeForHtml(attribute_remarks_4)#">
											</td>
										</tr>
									</cfif>
								</table>
							<cfelse>
								<input type="hidden" name="attribute_1" id="attribute_1" value="">
								<input type="hidden" name="attribute_value_1"  id="attribute_value_1" value="">
								<input type="hidden" name="attribute_date_1"  id="attribute_date_1" value="">
								<input type="hidden" name="attribute_determiner_1"  id="attribute_determiner_1" value="">
								<input type="hidden" name="attribute_det_meth_1"  id="attribute_det_meth_1" value="">
							</cfif>
							<table cellpadding="1">
								<cfif collection_cde is "Mamm">
									<tr>
										<td><span class="f11a">len</span></td>
										<td><span class="f11a">tail</span></td>
										<td><span class="f11a">Hind Foot</span></td>
										<td><span class="f11a">Ear From Notch</span></td>
										<td><span class="f11a">Units</span></td>
										<td colspan="2" align="center"><span class="f11a">Weight</span></td>
										<td><span class="f11a">Date</span></td>
										<td><span class="f11a">Determiner</span></td>
									</tr>
									<tr>
										<td>
											<input type="hidden" name="attribute_2" value="total length" />
											<input type="text" title="ATTRIBUTE_VALUE_2" name="attribute_value_2" value="#encodeForHtml(attribute_value_2)#" size="3" id="attribute_value_2">
										</td>
										<td>
											<input type="hidden" name="attribute_units_3" value="#encodeForHtml(attribute_units_3)#" id="attribute_units_3" />
											<input type="hidden" name="attribute_date_3" value="#encodeForHtml(attribute_date_3)#" id="attribute_date_3" />
											<input type="hidden" name="attribute_determiner_3" value="#encodeForHtml(attribute_determiner_3)#" id="attribute_determiner_3" />
											<input type="hidden" name="attribute_3" value="tail length" />
											<input type="text" title="ATTRIBUTE_VALUE_3" name="attribute_value_3" value="#encodeForHtml(attribute_value_3)#" size="3" id="attribute_value_3">
										</td>
										<td align='center'>
											<input type="hidden" name="attribute_units_4" value="#encodeForHtml(attribute_units_4)#" id="attribute_units_4" />
											<input type="hidden" name="attribute_date_4" value="#encodeForHtml(attribute_date_4)#" id="attribute_date_4" />
											<input type="hidden" name="attribute_determiner_4" value="#encodeForHtml(attribute_determiner_4)#" id="attribute_determiner_4" />
											<input type="hidden" name="attribute_4" value="hind foot with claw" />
											<input type="text"  name="attribute_value_4" value="#encodeForHtml(attribute_value_4)#" title="ATTRIBUTE_VALUE_4" size="3" id="attribute_value_4">
										</td>
										<td align='center'>
											<input type="hidden" name="attribute_units_5" value="#encodeForHtml(attribute_units_5)#" id="attribute_units_5" />
											<input type="hidden" name="attribute_date_5" value="#encodeForHtml(attribute_date_5)#" id="attribute_date_5" />
											<input type="hidden" name="attribute_determiner_5" value="#encodeForHtml(attribute_determiner_5)#" id="attribute_determiner_5" />
											<input type="hidden" name="attribute_5" value="ear from notch" />
											<input type="text" title="ATTRIBUTE_VALUE_5" name="attribute_value_5" value="#encodeForHtml(attribute_value_5)#" size="3" id="attribute_value_5">
										</td>
										<td>
											<select name="attribute_units_2" size="1" id="attribute_units_2">
												<option value=""></option>
												<cfloop query="ctLength_Units">
													<option <cfif #data.attribute_units_2# is #Length_Units#> selected </cfif>
													value="#encodeForHtml(Length_Units)#">#encodeForHtml(Length_Units)#</option>
												</cfloop>
											</select>
										</td>
										<td>
											<input type="hidden" name="attribute_date_6" value="#encodeForHtml(attribute_date_6)#" id="attribute_date_6" />
											<input type="hidden" name="attribute_determiner_6" value="#encodeForHtml(attribute_determiner_6)#" id="attribute_determiner_6" />
											<input type="hidden" name="attribute_6" value="weight" />
											<input type="text" title="ATTRIBUTE_VALUE_6" name="attribute_value_6" value="#encodeForHtml(attribute_value_6)#" size="3" id="attribute_value_6">
										</td>
										<td>
											<select name="attribute_units_6" title="ATTRIBUTE_UNITS_6" size="1" id="attribute_units_6">
												<option value=""></option>
												<cfloop query="ctWeight_Units">
													<option <cfif #data.attribute_units_6# is #Weight_Units#> selected </cfif>value="#encodeForHtml(Weight_Units)#">#encodeForHtml(Weight_Units)#</option>
												</cfloop>
											</select>
										</td>
										<td>
											<input type="text" title="ATTRIBUTE_DATE_2" name="attribute_date_2" id="attribute_date_2" value="#encodeForHtml(attribute_date_2)#">
										</td>
										<td>
											<input type="text" title="ATTRIBUTE_DETERMINER_2" name="attribute_determiner_2" id="attribute_determiner_2"
												value="#encodeForHtml(attribute_determiner_2)#"
                                                title="ATTRIBUTE_DETERMINER_2"
												onchange="getAgent('nothing',this.id,'dataEntry',this.value);"
												onkeypress="return noenter(event);">

										</td>
									</tr>
								<cfelseif collection_cde is "Herp">
                           <!--- maintain attributes 5-6 as hiddens to not break the JS --->
									<cfloop from="5" to="6" index="i">
										<input type="hidden" name="attribute_#i#" id="attribute_#i#" value="">
										<input type="hidden" name="attribute_value_#i#"  id="attribute_value_#i#" value="">
										<input type="hidden" name="attribute_date_#i#"  id="attribute_date_#i#" value="">
										<input type="hidden" name="attribute_determiner_#i#"  id="attribute_determiner_#i#" value="">
										<input type="hidden" name="attribute_det_meth_#i#"  id="attribute_det_meth_#i#" value="">
									</cfloop>
								<cfelseif collection_cde is "Orn">
									<tr>
										<td><span class="f11a">Age Class</span></td>
										<td><span class="f11a">Fat Deposition</span></td>
										<td><span class="f11a">Molt Condition</span></td>
										<td><span class="f11a">Ossification</span></td>
										<td colspan="2" align="center"><span class="f11a">Weight</span></td>
										<td><span class="f11a">Date</span></td>
										<td><span class="f11a">Determiner</span></td>
									</tr>
									<tr>
										<td>
											<input type="hidden" name="attribute_2" value="age class" />
											<select name="attribute_value_2" size="1" id="attribute_value_2" >
												<option></option>
												<cfloop query="ctAge_Class">
													<option <cfif #data.attribute_value_2# is #Age_Class#> selected </cfif>value="#encodeForHtml(Age_class)#">#encodeForHtml(Age_class)#</option>
												</cfloop>
											</select>
										</td>
										<td>
											<input type="hidden" name="attribute_date_3" value="#encodeForHtml(attribute_date_3)#" id="attribute_date_3" />
											<input type="hidden" name="attribute_determiner_3" value="#encodeForHtml(attribute_determiner_3)#" id="attribute_determiner_3" />
											<input type="hidden" name="attribute_3" value="fat deposition" />
											<input type="text" name="attribute_value_3" value="#encodeForHtml(attribute_value_3)#" size="12" id="attribute_value_3">
										</td>
										<td>
											<input type="hidden" name="attribute_date_4" value="#encodeForHtml(attribute_date_4)#" id="attribute_date_4" />
											<input type="hidden" name="attribute_determiner_4" value="#encodeForHtml(attribute_determiner_4)#" id="attribute_determiner_4" />
											<input type="hidden" name="attribute_4" value="molt condition" />
											<input type="text" name="attribute_value_4" value="#encodeForHtml(attribute_value_4)#" size="12" id="attribute_value_4">
										</td>
										<td>
											<input type="hidden" name="attribute_date_5" value="#encodeForHtml(attribute_date_5)#" id="attribute_date_5" />
											<input type="hidden" name="attribute_determiner_5" value="#encodeForHtml(attribute_determiner_5)#" id="attribute_determiner_5" />
											<input type="hidden" name="attribute_5" value="ossification" />
											<input type="text" name="attribute_value_5" value="#encodeForHtml(attribute_value_5)#" size="13" id="attribute_value_5">
										</td>
										<td>
											<input type="hidden" name="attribute_date_6" value="#encodeForHtml(attribute_date_6)#" id="attribute_date_6" />
											<input type="hidden" name="attribute_determiner_6" value="#encodeForHtml(attribute_determiner_6)#" id="attribute_determiner_6" />
											<input type="hidden" name="attribute_6" value="weight" />
											<input type="text" name="attribute_value_6" value="#encodeForHtml(attribute_value_6)#" size="2" id="attribute_value_6">
										</td>
										<td>
											<select name="attribute_units_6" size="1" id="attribute_units_6" style="width: 35px;">
												<cfloop query="ctWeight_Units">
													<option <cfif #data.attribute_units_6# is #Weight_Units#> selected </cfif>value="#encodeForHtml(Weight_Units)#">#encodeForHtml(Weight_Units)#</option>
												</cfloop>
											</select>
										</td>
										<td>
											<input type="text" name="attribute_date_2" id="attribute_date_2" value="#encodeForHtml(attribute_date_2)#" size="9">
										</td>
										<td>
											<input type="text"
											size="14"	name="attribute_determiner_2"
												id="attribute_determiner_2"
												value="#encodeForHtml(attribute_determiner_2)#"
        onchange="getAgent('nothing',this.id,'dataEntry',this.value);"
												onkeypress="return noenter(event);">
										</td>
									</tr>
								<cfelse>
                                    <!--- maintain attributes 2-6 as hiddens to not break the JS --->
									<cfloop from="2" to="6" index="i">
										<input type="hidden" name="attribute_#i#" id="attribute_#i#" value="">
										<input type="hidden" name="attribute_value_#i#"  id="attribute_value_#i#" value="">
										<input type="hidden" name="attribute_date_#i#"  id="attribute_date_#i#" value="">
										<input type="hidden" name="attribute_determiner_#i#"  id="attribute_determiner_#i#" value="">
										<input type="hidden" name="attribute_det_meth_#i#"  id="attribute_det_meth_#i#" value="">
									</cfloop>
								</cfif>
							</table>
							<table>
								<tr>
									<th><span class="f11a">Attribute</span></th>
									<th><span class="f11a">Value</span></th>
									<th><span class="f11a">Units</span></th>
									<th><span class="f11a">Date</span></th>
									<th><span class="f11a">Determiner</span></th>
									<th><span class="f11a">Method</span></th>
									<th><span class="f11a">Remarks</span></th>
								</tr>
								<cfloop from="7" to="14" index="i">
									<tr id="de_attribute_#i#">
										<td>
											<select title="ATTRIBUTE_#i#" name="attribute_#i#" onChange="getAttributeStuff(this.value,this.id);"
												style="width:100px;" id="attribute_#i#">
												<option value="">&nbsp;&nbsp;&nbsp;&nbsp;</option>
												<cfloop query="ctAttributeType">
													<option <cfif evaluate("data.attribute_" & i) is ctAttributeType.attribute_type> selected="selected" </cfif>
														value="#encodeForHtml(attribute_type)#">#encodeForHtml(attribute_type)#</option>
												</cfloop>
											</select>
										</td>
										<td>
											<div id="attribute_value_cell_#i#">
												<input type="text" title="ATTRIBUTE_VALUE_#i#" name="attribute_value_#i#" value="#encodeForHtml(evaluate("data.attribute_value_" & i))#"
													id="attribute_value_#i#" size="14" class="attributeValueControl">
											</div>
										</td>
										<td>
											<div id="attribute_units_cell_#i#">
											<input type="text" title="ATTRIBUTE_UNITS_#i#" name="attribute_units_#i#"  value="#encodeForHtml(evaluate("data.attribute_units_" & i))#"
												id="attribute_units_#i#" size="4" class="attributeUnitsControl">
											</div>
										</td>
										<td>
											<input type="text" title="ATTRIBUTE_DATE_#i#" name="attribute_date_#i#" value="#encodeForHtml(evaluate("data.attribute_date_" & i))#"
												id="attribute_date_#i#" size="9">
										</td>
										<td>
											 <input type="text" name="attribute_determiner_#i#"
												id="attribute_determiner_#i#" size="14"
                                                title="ATTRIBUTE_DETERMINER_#i#"
												value="#encodeForHtml(evaluate("data.attribute_determiner_" & i))#"
												onchange="getAgent('nothing',this.id,'dataEntry',this.value);"
												onkeypress="return noenter(event);">
										</td>
										<td>
											<input type="text" name="attribute_det_meth_#i#"
												title="ATTRIBUTE_DET_METH_#i#" id="attribute_det_meth_#i#" size="12" value="#encodeForHtml(evaluate("data.attribute_det_meth_" & i))#">
										</td>
										<td>
											<input type="text" title="ATTRIBUTE_REMARKS_#i#" name="attribute_remarks_#i#"
												id="attribute_remarks_#i#"
												value="#encodeForHtml(evaluate("data.attribute_remarks_" & i))#">
										</td>
									</tr>
								</cfloop>
							</table>
						</td>
					</tr>
				</table><!---- /attributes ----->

				<table class="fs">
				    <!--- random admin stuff ---->
					<tr>
						<td align="right"><span class="f11a">Entered&nbsp;By</span></td>
						<td width="100%">
							<!--- The record's own value, and the session user only where it has none, which is
								a new record or one started from a template.  Both branches take that default:
								keeping it in the read only branch alone left a manager with an empty editable
								field on a new record, so nothing was stamped and the saved row had no owner.
								Writing the session user unconditionally is the other error, and moved ownership
								of any record the caller opened. --->
							<cfset variables.recordEnteredBy = enteredby>
							<cfif len(trim(variables.recordEnteredBy)) EQ 0>
								<cfset variables.recordEnteredBy = session.username>
							</cfif>
							<cfif variables.mayEditOthers>
								<input type="text" name="enteredby" value="#encodeForHtml(variables.recordEnteredBy)#" id="enteredby"/>
							<cfelse>
								#encodeForHtml(variables.recordEnteredBy)#
								<input type="hidden" name="enteredby" value="#encodeForHtml(variables.recordEnteredBy)#" id="enteredby" class="readClr"/>
							</cfif>
						</td>
					</tr>
					<tr id="d_relationship">
						<td align="right"><span class="f11a">Relations</span></td>
						<td>
							<cfset thisRELATIONSHIP = RELATIONSHIP>
							<select name="relationship" size="1" id="relationship">
								<option value=""></option>
								<cfloop query="ctbiol_relations">
									<option
										<cfif thisRELATIONSHIP is BIOL_INDIV_RELATIONSHIP> selected="selected" </cfif>
									 value="#encodeForHtml(BIOL_INDIV_RELATIONSHIP)#">#encodeForHtml(BIOL_INDIV_RELATIONSHIP)#</option>
								</cfloop>
							</select>
							<cfset thisRELATED_TO_NUM_TYPE = RELATED_TO_NUM_TYPE>
							<select name="related_to_num_type" size="1" id="related_to_num_type" style="width:125px">
								<option value=""></option>
								<option <cfif thisRELATED_TO_NUM_TYPE is "catalog number">selected="selected"</cfif> value="catalog number">catalog number (UAM:Mamm:123 format)</option>
								<cfloop query="ctOtherIdType">
									<option
										<cfif thisRELATED_TO_NUM_TYPE is other_id_type> selected="selected" </cfif>
									 value="#encodeForHtml(other_id_type)#">#encodeForHtml(other_id_type)#</option>
								</cfloop>
							</select>
							<input type="text" value="#encodeForHtml(related_to_number)#" name="related_to_number" id="related_to_number" size="15" />
							<!--- input type="text" value="#BIOL_INDIV_RELATION_REMARKS#" name="BIOL_INDIV_RELATION_REMARKS" id="BIOL_INDIV_RELATION_REMARKS" size="33" / --->
						</td>
					</tr>
				</table><!------ random admin stuff ---------->

				<table class="fs">
				    <!------- remarks  ------->
					<tr id="d_coll_object_remarks">
						<td colspan="2">
							<span class="f11a">Spec Remark</span>
								<textarea name="coll_object_remarks" id="coll_object_remarks" rows="2" cols="60">#encodeForHtml(coll_object_remarks)#</textarea>
						</td>
					</tr>
					<tr>
						<td id="d_flags">
							<span class="f11a">Missing....</span>
							<cfset thisflags = flags>
							<select name="flags" size="1" style="width:120px" id="flags">
								<option  value=""></option>
								<cfloop query="ctflags">
									<option <cfif flags is thisflags> selected </cfif>
										value="#encodeForHtml(flags)#">#encodeForHtml(flags)#</option>
								</cfloop>
							</select>
						</td>
						<td>
							<span class="f11a">Status</span>
							#encodeForHtml(loaded)#
						</td>
					</tr>
				</table><!------- remarks --->
			</td><!--- end right column --->
		</tr><!---- end top row of page --->
		<tr><!---- start bottom row of page --->

			<td colspan="2">
			    <!-------- parts block ---------->
				<table class="fs" style="position: relative;"><tr>


				<th>  <img src="/images/info.gif" onClick="getMCZDocs('Parts - Data Entry')" class="likeLink" alt="[ help ]" style="position: absolute; left:3px;top: 3px;"><span class="f11a">Part Name</span> </th>
						<th><span class="f11a">Preserve Method</span></th>
						<th><span class="f11a">Condition</span></th>
						<th><span class="f11a">Disposition</span></th>
						<th><span class="f11a">## Mod.</span></th>
						<th><span class="f11a">##</span></th>
						<th><span class="f11a">Container Unique ID</span></th>
						<th><span class="f11a">Remark</span></th>
                        <th colspan="7"><span class="f11a">Part Attributes</th>
					</tr>
					<cfloop from="1" to="12" index="i">
						<tr id="d_part_name_#i#">
							<td>
								<cfset tpn=evaluate("data.part_name_" & i)>
								<input type="text" name="part_name_#i#" id="part_name_#i#" <cfif i is 1>class="reqdClr"</cfif>
									value="#encodeForHtml(tpn)#" size="20"
									onchange="findPart(this.id,this.value,'#encodeForJavaScript(collection_cde)#');requirePartAtts('#i#',this.value);"
									onkeypress="return noenter(event);">
							</td>
							<td>
								<cfset tprm=evaluate("data.preserv_method_" & i)>
								<select id="preserv_method_#i#" name="preserv_method_#i#" <cfif i is 1>class="reqdClr"</cfif>>
									<option value=""></option>
									<cfloop query="ctPresMeth">
										<option
											<cfif evaluate("data.preserv_method_" & i) is ctPresMeth.PRESERVE_METHOD> selected="selected" </cfif>
											value="#encodeForHtml(PRESERVE_METHOD)#">#encodeForHtml(PRESERVE_METHOD)#</option>
									</cfloop>
								</select>
							</td>
							<td>
								<input type="text" name="part_condition_#i#" id="part_condition_#i#" size="13"
									<cfif i is 1>class="reqdClr" </cfif>value="#encodeForHtml(evaluate("data.part_condition_" & i))#">
							</td>
							<td>
								<select id="part_disposition_#i#" name="part_disposition_#i#" <cfif i is 1>class="reqdClr"</cfif>>
									<option value=""></option>
									<cfloop query="CTCOLL_OBJ_DISP">
										<option
											<cfif evaluate("data.part_disposition_" & i) is CTCOLL_OBJ_DISP.COLL_OBJ_DISPOSITION> selected="selected" </cfif>
											value="#encodeForHtml(COLL_OBJ_DISPOSITION)#">#encodeForHtml(COLL_OBJ_DISPOSITION)#</option>
									</cfloop>
								</select>
							</td>
							<td>
								<select id="part_lot_cnt_mod_#i#" name="part_lot_cnt_mod_#i#">
									<option value=""></option>
									<cfloop query="ctModifiers">
										<option
											<cfif evaluate("data.part_lot_cnt_mod_" & i) is ctModifiers.MODIFIER> selected="selected" </cfif>
											value="#encodeForHtml(MODIFIER)#">#encodeForHtml(MODIFIER)#</option>
									</cfloop>
								</select>
							</td>
							<td>
								<input type="text" name="part_lot_count_#i#" id="part_lot_count_#i#" value="#encodeForHtml(evaluate("data.part_lot_count_" & i))#"
									<cfif i is 1>class="reqdClr" </cfif>size="1">
							</td>
							<td>
								<input type="text" name="part_container_unique_id_#i#" id="part_container_unique_id_#i#" value="#encodeForHtml(evaluate("data.part_container_unique_id_" & i))#"
									 size="20" onchange="part_container_name_#i#.className='reqdClr';setPartLabel(this.id);">
							</td>
							<td>
                 <!---         <textarea id="part_remark_#i#" value="#evaluate("data.part_remark_" & i)#" name="part_remark_#i#" size="100"></textarea>--->
                  <input type="text" name="part_remark_#i#" id="part_remark_#i#"
									value="#encodeForHtml(evaluate("data.part_remark_" & i))#" size="80">

							</td>
		                    <!---START Part Attribute Stuff --->
			                <td>
			                    <a class="part_att_btn" id="showDialog_#i#"><span style="font-size: 13px;">+</span></a>
			                       <script type='text/javascript'>
			                         $(function() {
			                            $('##dialog_#i#').dialog({
			                                autoOpen: false,
			                                minWidth: 600,
			                                minHeight: 350,
			                                appendTo: "form##dataEntry",
			                                buttons: [
			                                   {
			                                      text: "Ok",
			                                      icons: {
			                                         primary: "ui-icon-heart"
			                                      },
			                                      click: function() {
			                                         $( this ).dialog( "close" );
			                                      }
			                                   }
			                                ]
			                             });
			                         });

			                         $("##showDialog_#i#").click(function(event) {
			                             event.preventDefault();
			                             $("##dialog_#i#_head").html("Part #i# " + $("##part_name_#i#").val() + $("##preserv_method_#i#").val() );
			                             $( "##dialog_#i#" ).dialog( "open" );
			                         });

			                       </script>
			                   <div id="dialog_#i#" title="Attributes for Part #i# #encodeForHtml(tpn)# #encodeForHtml(tprm)#">
			                   <div id="dialog_#i#_head">Part #i# #encodeForHtml(tpn)# #encodeForHtml(tprm)#</div>
			                   <cfloop from="1" to="8" index="j">
			                      <cfset pan=evaluate("data.part_" & i & "_att_name_" & j)>
			                        <div class="div1">
			                        <ul class="atts">
			                        <li><span>Attribute #j#</span>
			                        <input class="part_at" type="text" name="part_#i#_att_name_#j#" id="part_#i#_att_name_#j#" value="#encodeForHtml(pan)#" size="25" onkeypress="return noenter(event);"><input type="hidden" name="step2" value="yes">
			                        </li>
			                         <cfset pav=evaluate("data.part_" & i & "_att_val_" & j)>
			                         <li>
			                         <span>Value #j#</span>
			                         <input class="part_at" type="text" name="part_#i#_att_val_#j#" id="part_#i#_att_val_#j#" value="#encodeForHtml(pav)#" size="25" onkeypress="return noenter(event);">
			                         </li>
			                         <cfset pau=evaluate("data.part_" & i & "_att_units_" & j)>
			                         <li>
			                         <span>Units #j#</span>
			                         <input class="part_at" type="text" name="part_#i#_att_units_#j#" id="part_#i#_att_units_#j#" value="#encodeForHtml(pau)#" size="25" onkeypress="return noenter(event);">
			                         </li>
			                         <cfset pad=evaluate("data.part_" & i & "_att_detby_" & j)>
			                         <li>
			                         <span>Det. By #j#</span>
			                         <input class="part_at" type="text" name="part_#i#_att_detby_#j#" id="part_#i#_att_detby_#j#" value="#encodeForHtml(pad)#" size="25" onkeypress="return noenter(event);">
			                         </li>
			                         <cfset pam=evaluate("data.part_" & i & "_att_madedate_" & j)>
			                         <li>
			                         <span>Made Date #j#</span>
			                         <input class="part_at" type="text" name="part_#i#_att_madedate_#j#" id="part_#i#_att_madedate_#j#" value="#encodeForHtml(pam)#" size="25" onkeypress="return noenter(event);">
			                         </li>
			                          <cfset par=evaluate("data.part_" & i & "_att_rem_" & j)>
			                          <li>
			                         <span>Remark #j#</span>
			                         <input class="part_at" type="text" name="part_#i#_att_rem_#j#" id="part_#i#_att_rem_#j#" value="#encodeForHtml(par)#" size="25" onkeypress="return noenter(event);">
			                         </li>
			                         </ul>
			                         </div>
			                      </cfloop>
			                      </div><!--- Popup attribute Dialog --->

			                 </td>
		                     <!---END Part Attribute stuff --->
						</tr>
					</cfloop>
				</table>
			</td><!--- end parts block --->
		</tr>
		<tr>
		<td colspan="2">
			<table width="100%" class="bottom_band">
				<tr>
					<td width="16%">
						<span id="theNewButton" style="display:none;">
							<input type="button" value="Save This As A New Record" class="insBtn" style="padding: 2px 10px;font-size: 13px;margin-left: 10px;"
								onclick="saveNewRecord();"/>
						 </span>
					</td>
					<td width="16%">
						<span id="enterMode" style="display:none;">
                            <input type="button"
								value="Edit Last Record"
                                style="padding: 2px 5px 2px 5px;"
								class="lnkBtn"

								onclick="editThis();">
						</span>
						<span id="editMode" style="display:none">
								<input type="button"
									value="Clone This Record"
									class="lnkBtn"
                                       style="font-size: 13px;padding: 2px 10px;"
									onclick="createClone();">
						</span>
					</td>
					<td width="16%" nowrap="nowrap">
						 <span id="theSaveButton" style="display:none;">
							<input type="button" value="Save Edits"
                                   style="font-size: 13px;padding: 2px 10px;" class="savBtn" onclick="saveEditedRecord();" />
							<input type="button" value="Delete Record" class="delBtn" onclick="deleteThisRec();" style="font-size:13px;padding: 2px 10px;" />
						</span>
					</td>
					<td width="16%">
						<!--- Two routes into the bulkloader grid.  Whether the second is worth drawing
							is decided on the set being navigated, not on whether the two urls differ as
							text: a caller who asked for all users but whose set resolves to just
							themselves is looking at their own records, however the url reads. --->
						<cfset variables.myRecordsUrl = "/Bulkloader/browseBulk.cfm?action=ajaxGrid&enteredby=" & urlEncodedFormat(session.username) & "&accn=&colln=">
						<cfset variables.setIsMyRecords = true>
						<cfif variables.recordSetIsAllUsers AND variables.navigableUsers IS NOT session.username>
							<cfset variables.setIsMyRecords = false>
						</cfif>
						<cfif len(variables.accn2) GT 0 OR len(variables.colln2) GT 0>
							<!--- Narrowed by accession or collection, so not the plain my-records set even
								when it is only this caller's records. --->
							<cfset variables.setIsMyRecords = false>
						</cfif>
						<cfif variables.setIsMyRecords>
							<cfset variables.showInGridUrl = variables.myRecordsUrl>
						<cfelse>
							<cfset variables.showInGridUrl = "/Bulkloader/browseBulk.cfm?action=ajaxGrid&enteredby="
								& urlEncodedFormat(variables.navigableUsers)
								& "&accn=" & urlEncodedFormat(variables.accn2)
								& "&colln=" & urlEncodedFormat(variables.colln2)>
							<cfif variables.recordSetIsAllUsers>
								<cfset variables.showInGridUrl = variables.showInGridUrl & "&showAllUsers=true">
							</cfif>
						</cfif>
						<cfif NOT variables.setIsMyRecords>
							<input type="button" value="My Records" class="lnkBtn"
								style="font-size: 13px;padding: 2px 10px;"
								onclick="window.location='#encodeForJavaScript(variables.myRecordsUrl)#';">
						</cfif>
					</td>
					<td align="right" width="16%" nowrap="nowrap">
						<span id="recCount">#whatIds.recordcount#</span> records
						<span id="browseThingy">
							 - Jump to
							<!-- span class="infoLink" id="pBrowse" onclick="browseTo('previous')">[ previous ]</span -->
							<select name="browseRecs" size="1" id="selectbrowse" onchange="loadRecord(this.value);">
								<cfset recposn=1>
								<cfloop query="whatIds">
									<option
										<cfif data.collection_object_id is whatIds.collection_object_id> selected="selected" </cfif>
										value="#encodeForHtml(collection_object_id)#">#encodeForHtml(collection_object_id)#</option>
									<cfset idList = "#idList#,">
									<cfset recposn=recposn+1>
								</cfloop>
							</select>
							<!-- span id="nBrowse" class="infoLink" onclick="browseTo('next')">[ next ]</span -->
						</span>
						<!--- Outside browseThingy, which DEAjax.js hides in entry mode, so this stays
							reachable there. --->
						<input type="button" value="Show in Grid" class="lnkBtn"
							style="font-size: 13px;padding: 2px 10px;"
							onclick="window.location='#encodeForJavaScript(variables.showInGridUrl)#';">
					</td>
				</tr>
			</table>
   		</td>
	</tr>
</table>
</form>

<!--- TODO: Evaluate if the logic in v2.5.1 line 3417 to 3536 has been refactored out to supporting functions or if it needs to be incorporated --->

<cfif len(loadedMsg) gt 0>
	<cfset variables.pMode = 'edit'>
</cfif>

<cfset loadedMsg = replace(loadedMsg,"'","`","all")>
<script language="javascript" type="text/javascript">
	var MAXTEMPLATE = #MAXTEMPLATE#;
	switchActive('#encodeForJavaScript(orig_lat_long_units)#');
	highlightErrors('#encodeForJavaScript(trim(loadedMsg))#');
	changeMode('#encodeForJavaScript(variables.pMode)#', '#encodeForJavaScript(trim(loadedMsg))#');
	pickedLocality();
	setAttributeControls();
</script>
<cfif isdefined("session.rememberLastOtherId") and session.rememberLastOtherId is 1 and variables.pMode EQ "enter">
	<cftry>
		<cfset cVal="">
		<cfif isnumeric(other_id_num_5)>
			<cfset cVal = other_id_num_5 + 1>
		<cfelseif isnumeric(right(other_id_num_5,len(other_id_num_5)-1))>
			<cfset temp = (right(other_id_num_5,len(other_id_num_5)-1)) + 1>
			<cfset cVal = left(other_id_num_5,1) & temp>
		</cfif>
		<script language="javascript" type="text/javascript">
			var cid = document.getElementById('other_id_num_5').value='#encodeForJavaScript(cVal)#';
		</script>
	<cfcatch>
		<cfmail to="#Application.PageProblemEmail#" subject="data entry catch" from="wtf@#Application.fromEmail#" type="html">
			other_id_num_5: #encodeForHtml(other_id_num_5)#
			<cfdump var=#cfcatch#>
		</cfmail>
	</cfcatch>
	</cftry>
</cfif>
</cfoutput>
</cfif>
<cfinclude template="/includes/_footer.cfm">
