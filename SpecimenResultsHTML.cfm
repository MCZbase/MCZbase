<cfinclude template="/includes/_header.cfm">
<!--- Parameters this page reads from the request, put in the variables scope explicitly
	rather than resolved implicitly across the url and form scopes, which is deprecated.
	A name that was not supplied is omitted, so the defaults below still apply. --->
<cfset REQUEST_PARAMETERS = "action,cbifurl,cnt,collobjidlist,detail_level,displayrows,exclCollObjId,goWhere,
	mapurl,newQuery,newSearch,oidOper,order_by,order_order,returnURL,
	sciNameOper,startRow,transaction_id">
<cfset structAppend(variables,requestScopeValues(REQUEST_PARAMETERS),true)>
<!--- Defaults for names the request omits. --->
<cfparam name="variables.action" default="">
<cfparam name="variables.collobjidlist" default="">
<!--- searchParams holds markup for hidden fields, so it is only ever built on this page, never
	taken from the request; a request without it recovers the criteria from mapurl below. --->
<cfset variables.searchParams = "">
<cfparam name="variables.displayrows" default="#session.displayrows#">
<cfparam name="variables.newQuery" default="1">
<cfparam name="variables.newSearch" default="0">
<cfparam name="variables.sciNameOper" default="LIKE">
<cfparam name="variables.oidOper" default="LIKE">
<cfparam name="variables.mapurl" default="null">
<cfparam name="variables.detail_level" default="">
<cfparam name="variables.order_by" default="">
<cfparam name="variables.order_order" default="">
<cfparam name="variables.startRow" default="1">
<cfif NOT isNumeric(variables.startRow)>
	<cfset variables.startRow = 1>
</cfif>
<cfif NOT isNumeric(variables.displayrows)>
	<cfset variables.displayrows = session.displayrows>
</cfif>
<script>
 function checkUncheck(formName,CollObjValue)
 {
 	var newStr;
	 {
         //if ( document.remove.exclCollObjId.checked )
		 // this works if ( document.forms['remove'].exclCollObjId.checked )
		 if ( document.forms[formName].exclCollObjId.checked )
		  //if ( document["formName"].exclCollObjId.checked )
		 //orms[\\''\''+tid+\''\\''].eleme  [\''''+tid+''\''
		 	{
              newStr = document.reloadThis.exclCollObjId.value + "," + CollObjValue + ",";
			  document.reloadThis.exclCollObjId.value=newStr;
			  //alert(newStr);
			 }
         else
		 	{
              newStr=replaceSubstring(document.reloadThis.exclCollObjId.value, "," + CollObjValue + ",", "");
			  document.reloadThis.exclCollObjId.value=newStr;
			  //alert(newStr);
			 }
     }
 }

</script>
<cfif len(variables.detail_level) is 0>
	<cfif isdefined("session.detailLevel") AND #session.detailLevel# gt 0>
		<cfset variables.detail_level = #session.detailLevel#>
	<cfelse>
		<cfset variables.detail_level = 1>
	</cfif>
</cfif>
<cfoutput>
</cfoutput>
<cfset title="Specimen Results">
<cfif #variables.action# contains ",">
	<cfset variables.action = #left(variables.action,find(",",variables.action)-1)#>
</cfif>
<cfif #variables.detail_level# contains ",">
	<cfset variables.detail_level = #left(variables.detail_level,find(",",variables.detail_level)-1)#>
</cfif>

<cfif #variables.newQuery# is 1>	<!--- build and send the query--->
	<cfset basSelect = " SELECT
		flatTableName.collection_object_id,
		flatTableName.cat_num,
		flatTableName.institution_acronym,
		flatTableName.collection_cde,
		flatTableName.collection_id,
		flatTableName.parts,
		flatTableName.sex,
		flatTableName.scientific_name,
		flatTableName.country,
		flatTableName.state_prov,
		flatTableName.spec_locality,
		flatTableName.verbatim_date
		">
	<!--- this page builds its query as text; the type is one from ctcoll_other_id_type (checked when
		set), with any apostrophe doubled for the string --->
	<cfset variables.customIdSql = replace(session.CustomOtherIdentifier, "'", "''", "all")>
	<cfif len(#session.CustomOtherIdentifier#) gt 0>
		<cfset basSelect = "#basSelect#
			,concatSingleOtherId(flatTableName.collection_object_id,'#variables.customIdSql#') AS CustomID,
			to_number(ConcatSingleOtherIdInt(flatTableName.collection_object_id,'#variables.customIdSql#')) AS CustomIDInt">
	</cfif>
	<cfset basFrom = " FROM #session.flatTableName# flatTableName">
	<cfset basJoin = "INNER JOIN cataloged_item ON (flatTableName.collection_object_id =cataloged_item.collection_object_id)">
	<cfset basWhere = " WHERE flatTableName.collection_object_id IS NOT NULL ">
<!--------------------------------------------------------------->
	<!--- The criteria arrive in url or form and are carried between requests as the hidden fields
		held in searchParams, which is rebuilt only inside this newQuery block.  A request that
		skipped the rebuild passes an empty searchParams on, and the browse form posts searchParams
		as one field's value rather than as the fields themselves, so the next form here that sets
		NewQuery=1 can arrive carrying mapurl and no criteria at all.  SearchSql.cfm then records
		nothing and the guard below reports no search criteria over a result set that plainly had
		some.  mapurl is posted by every form on this page and is the record of the criteria that
		produced the current results, so recover them from it before it is cleared and rebuilt.
		Only a search criterion SearchSql.cfm reads, which the request did not supply and the page
		has not already set, is taken, so this can set nothing else and cannot overwrite a criterion
		that did arrive. --->
	<cfinclude template="/includes/SearchSqlCriteria.cfm">
	<cfset variables.postedMapurl = variables.mapurl>
	<cfset variables.mapurl="">
	<cfif variables.postedMapurl IS NOT "null" AND len(variables.postedMapurl) GT 0>
		<cfloop list="#variables.postedMapurl#" delimiters="&" index="mapPair">
			<cfif listlen(mapPair,"=") GT 1>
				<cfset variables.mapKey = listfirst(mapPair,"=")>
				<cfif listFindNoCase(variables.SEARCH_CRITERIA,variables.mapKey,", " & chr(9) & chr(10) & chr(13)) GT 0
					AND NOT structKeyExists(url,variables.mapKey)
					AND NOT structKeyExists(form,variables.mapKey)
					AND NOT structKeyExists(variables,variables.mapKey)>
					<cfset variables[variables.mapKey] = urldecode(listrest(mapPair,"="))>
				</cfif>
			</cfif>
		</cfloop>
	</cfif>
	<cfinclude template="includes/SearchSql.cfm">
<!--- require some actual searching --->
	<cfset srchTerms="">
	<cfloop list="#variables.mapurl#" delimiters="&" index="t">
		<cfset tt=listgetat(t,1,"=")>
		<cfset srchTerms=listappend(srchTerms,tt)>
	</cfloop>
	<!--- remove standard criteria that kill Oracle... --->
	<cfif listcontains(srchTerms,"ShowObservations")>
		<cfset srchTerms=listdeleteat(srchTerms,listfindnocase(srchTerms,'ShowObservations'))>
	</cfif>
	<cfif listcontains(srchTerms,"collection_id")>
		<cfset srchTerms=listdeleteat(srchTerms,listfindnocase(srchTerms,'collection_id'))>
	</cfif>
	<!--- ... and abort if there's nothing left --->
	<cfif len(srchTerms) is 0>
		<CFSETTING ENABLECFOUTPUTONLY=0>
		<font color="##FF0000" size="+2">You must enter some search criteria!</font>
		<cfabort>
	</cfif>

	<cfif #variables.detail_level# gte 2>
		<cfset basSelect = "#basSelect#,
			flatTableName.accession,
			flatTableName.coll_obj_disposition,
			flatTableName.county,
			flatTableName.feature,
      flatTableName.water_feature,
			flatTableName.quad,
			flatTableName.remarks,
			flatTableName.ISLAND,
			flatTableName.ISLAND_GROUP,
			flatTableName.associated_species,
			flatTableName.habitat,
			 round(MIN_ELEV_IN_M) MIN_ELEV_IN_M,
			 round(MAX_ELEV_IN_M) MAX_ELEV_IN_M">
	</cfif><!--- end detail_level 2---->
	<cfif #variables.detail_level# gte 3>
		<cfquery name="ctAtt" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			select distinct(attribute_type) from ctattribute_type
		</cfquery>
		<cfloop query="ctAtt">
			<cfset thisName = #ctAtt.attribute_type#>
			<cfset thisName = #replace(thisName," ","_","all")#>
			<cfset thisName = #replace(thisName,"-","_","all")#>
			<cfset thisName = #left(thisName,20)#>
			<cfif #thisName# is not "sex"><!--- already got it --->
				<cfset basSelect = "#basSelect# ,
							ConcatAttributeValue(flatTableName.collection_object_id,'#ctAtt.attribute_type#')
				""#thisName#""">
			</cfif>
		</cfloop>
		<cfset basSelect = "#basSelect# ,
					flatTableName.began_date,
						flatTableName.ended_date,
							get_scientific_name_auths(flatTableName.collection_object_id) sci_name_with_auth,
							concatAcceptedIdentifyingAgent(flatTableName.collection_object_id) identified_by">
	</cfif><!--- end detail_level 3---->
	<cfif #variables.detail_level# gte 4>
		<cfset basSelect = "#basSelect#,
			flatTableName.datum,
			flatTableName.orig_lat_long_units,
			flatTableName.lat_long_determiner,
			flatTableName.lat_long_ref_source,
			flatTableName.lat_long_remarks,
			flatTableName.COORDINATEUNCERTAINTYINMETERS,
			flatTableName.CONTINENT_OCEAN,
			flatTableName.SEA,
			get_taxonomy(cataloged_item.collection_object_id,'family') family,
			get_taxonomy(cataloged_item.collection_object_id,'phylorder') phylorder
		">
	</cfif><!--- end detail_level 4---->
		<cfset basSelect = "#basSelect#,dec_lat,dec_long">

		<cfif #variables.detail_level# gte 2>
			<cfset basSelect = "#basSelect#, collectors,VerbatimLatitude,VerbatimLongitude,OTHERCATALOGNUMBERS">
		</cfif>
	<!--- wrap everything up in a string --->
	<cfset SqlString = "#basSelect# #basFrom# #basJoin# #basWhere# #whereClausesToSql(variables.whereClauses)#">
	<!--- define the list of search paramaters that we need to get back here --->
	<cfoutput>
	<cfset variables.searchParams = "">
	<!--- set up hidden form variables to use when customizing.
			Explicitly exclude things we don't want --->
		<cfset variables.searchParams = "">
		<cfset variables.returnURL = "">
		<cfloop list="#StructKeyList(form)#" index="key">
			<cfif len(#form[key]#) gt 0>
					<cfif #key# is not "FIELDNAMES"
						AND #key# is not "SEARCHPARAMS"
						AND #key# is not "mapurl"
						AND #key# is not "cbifurl"
						and #key# is not "newquery"
						and #key# is not "ORDER_ORDER"
						and #key# is not "ORDER_BY"
						and #key# is not "newsearch"
						and #key# is not "STARTROW">
					<cfif len(#variables.returnURL#) is 0>
						<cfset variables.returnURL='SpecimenResultsHTML.cfm?#key#=#encodeForHTML(form[key])#'>
					<cfelse>
						<cfset variables.returnURL='#variables.returnURL#&#key#=#encodeForHTML(form[key])#'>
					</cfif>
					<cfif #key# is not "detail_level">
						<cfif len(#variables.searchParams#) is 0>
							<cfset variables.searchParams='<input type="hidden" name="#encodeForHTML(key)#" value="#encodeForHTML(form[key])#">'>
						<cfelse>
							<cfset variables.searchParams='#variables.searchParams#<input type="hidden" name="#encodeForHTML(key)#" value="#encodeForHTML(form[key])#">'>
						</cfif>
					</cfif>
				</cfif>
			 </cfif>
		</cfloop>
		<!---- also grab anything from the URL --->
		<cfloop list="#StructKeyList(url)#" index="key">
			 <cfif len(#url[key]#) gt 0>
				 <cfif #key# is not "FIELDNAMES"
					AND #key# is not "SEARCHPARAMS"
					AND #key# is not "mapurl"
					AND #key# is not "cbifurl"
					and #key# is not "newquery"
					and #key# is not "ORDER_ORDER"
					and #key# is not "ORDER_BY"
					and #key# is not "newsearch"
					and #key# is not "STARTROW"
					and #key# is not "detail_level">
				 <cfif len(#variables.returnURL#) is 0>
					<cfset variables.returnURL='SpecimenResultsHTML.cfm?#key#=#url[key]#'>
				<cfelse>
					<cfset variables.returnURL='#variables.returnURL#&#key#=#url[key]#'>
				</cfif>
				<cfif #key# is not "detail_level">
					<cfif len(#variables.searchParams#) is 0>
						<cfset variables.searchParams='<input type="hidden" name="#encodeForHTML(key)#" value="#encodeForHTML(url[key])#">'>
					<cfelse>
						<cfset variables.searchParams='#variables.searchParams#<input type="hidden" name="#encodeForHTML(key)#" value="#encodeForHTML(url[key])#">'>
					</cfif>
				</cfif>
				</cfif>
			 </cfif>
		</cfloop>
		<cfset variables.searchParams = '#variables.searchParams#<input type="hidden" name="returnURL" value="#encodeForHtml(variables.returnURL)#">'>


		<cfset variables.searchParams = #replace(variables.searchParams,"'","","all")#>

	</cfoutput>
		<cfif arrayLen(variables.whereClauses) EQ 0 AND basFrom does not contain "binary_object">
			<CFSETTING ENABLECFOUTPUTONLY=0>

			<font color="##FF0000" size="+2">You must enter some search criteria!</font>
			<cfabort>
		</cfif>
<!-------------------------- dlkm debug --


<cfif isdefined("session.username") and (#session.username# is "dlm" or #session.username# is "dusty")>

	<cfoutput>
	--#session.username#--
	#preserveSingleQuotes(SqlString)#
	<br>ReturnURL: #returnURL#
	<br>MapURL: #mapURL#
	<cfdump var=#variables#>
	</cfoutput>
	</cfif>


	---------------<--------------------->

	<!-------------------------- / dlm debug -------------------------------------->
	<!---cfoutput>#SqlString#</cfoutput--->
	<cfset getData = queryExecute(SqlString,variables.sqlParams,{
		datasource = "user_login",
		username = session.dbuser,
		password = decrypt(session.epw,cookie.cfid),
		cachedwithin = createtimespan(0,0,60,0)
	})>

	<cfif getData.recordcount is 0>
	<CFSETTING ENABLECFOUTPUTONLY=0>
			<cfoutput>
		<font color="##FF0000" size="+2">Your search returned no results.</font>
		<p>Some possibilities include:</p>
		<ul>
			<li>
				If you searched by taxonomy, please consult the <a href="/Taxa.cfm" class="novisit">MCZbase Taxonomy</a>.
			</li>
			<li>
				Try broadening your search criteria. Try the next-higher geographic element, remove criteria, etc. Don't assume we've accurately or predictably recorded data!
			</li>
			<li>
				Use dropdowns or partial word matches instead of text strings, which may be entered in unexpected ways. "Doe" is a good choice for a collector if "John P. Doe" didn't match anything.
			</li>
			<li>
				Read the documentation for individual search fields (click the title of the field to see documentation). Arctos fields may not be what you expect them to be.
			</li>
		</ul>
		</cfoutput>
		<cfabort>
	</cfif>
	<CFSETTING ENABLECFOUTPUTONLY=0>

	<cfset variables.cfidAndToken = REReplace("#cookie.cfid##session.reencodedToken#", "[^A-Za-z0-9_]", "", "all")><!--- names in-memory queries; cookie.cfid comes from the browser --->

	<!---- clear old queries from cache and cache flatquery ---->
	<cfquery name="SpecRes#variables.cfidAndToken#" dbtype="query" cachedwithin="#createtimespan(0,0,0,0)#">
		select * from getData where collection_object_id > 0
	</cfquery>
	<cfquery name="SpecRes#variables.cfidAndToken#" dbtype="query" cachedwithin="#createtimespan(0,0,120,0)#">
		select * from getData where collection_object_id > 0
	</cfquery>
	<cfquery name="uCollObj" dbtype="query">
		select distinct(collection_object_id) as collection_object_id from getData
		 where collection_object_id > 0
	</cfquery>
	<cfset variables.collObjIdList = valuelist(uCollObj.collection_object_id)>
<cfset variables.newQuery=0>
<cfset variables.newSearch = 1><!---- assign a variable that says we've destroyed the cached query
	and should destroy the cache of it used to navigate pages ---->
</cfif><!---- end newquery ---->

<cfif len(variables.order_by) is 0>
	<cfset variables.order_by = "cat_num">
</cfif>
<cfif len(variables.order_order) is 0>
	<cfset variables.order_order = "asc">
</cfif>

<!--- names in-memory queries; cookie.cfid comes from the browser --->
<cfset variables.cfidAndToken = REReplace("#cookie.cfid##session.reencodedToken#", "[^A-Za-z0-9_]", "", "all")>
<cfif variables.newSearch is 1>

	<cfquery name="SpecRes#variables.cfidAndToken#" dbtype="query" cachedwithin="#createtimespan(0,0,0,0)#">
		select * from SpecRes#variables.cfidAndToken#
	</cfquery>
	<cfquery name="mapCount#variables.cfidAndToken#" dbtype="query" cachedwithin="#createtimespan(0,0,0,0)#">
		select * from SpecRes#variables.cfidAndToken#
	</cfquery>
</cfif>
<cfquery name="SpecRes#variables.cfidAndToken#" dbtype="query" cachedwithin="#createtimespan(0,0,120,0)#">
	select * from SpecRes#variables.cfidAndToken#
</cfquery>

<!--- order_by and order_order arrive from the reorder form further down this page and name
	columns of the results query and a sort direction.  Neither a column name nor a sort
	direction can be bound, so both are checked against what the results query actually offers.
	A term that does not match is dropped rather than throwing, and an order_by left with
	nothing falls back to the default sort: this page is reachable without a login, and a stale
	bookmark or a changed set of result columns should not produce an error page. --->
<cfset variables.resultColumns = variables["SpecRes" & variables.cfidAndToken].columnList>
<cfset variables.safeOrderBy = "">
<cfloop list="#variables.order_by#" index="orderTerm">
	<cfif listfindnocase(variables.resultColumns,trim(orderTerm)) GT 0>
		<cfset variables.safeOrderBy = listappend(variables.safeOrderBy,trim(orderTerm))>
	</cfif>
</cfloop>
<cfif len(variables.safeOrderBy) EQ 0>
	<cfset variables.safeOrderBy = "cat_num">
</cfif>
<cfif listfindnocase("asc,desc",variables.order_order) GT 0>
	<cfset variables.safeOrderOrder = variables.order_order>
<cfelse>
	<cfset variables.safeOrderOrder = "asc">
</cfif>
<cfquery name="getBasic" dbtype="query">
	select * from SpecRes#variables.cfidAndToken# order by #variables.safeOrderBy# #variables.safeOrderOrder#
</cfquery>

<cfquery name="mappable" dbtype="query">
	select count(distinct(collection_object_id)) as cnt from getBasic where dec_long is not null and
	dec_lat is not null
</cfquery>
<cfset mapCount = #mappable.cnt#>
<!---- error reporting ---->
<cfquery name="collectionObjectIds" dbtype="query">
	select distinct(collection_object_id) from getBasic
</cfquery>
<cfif #getBasic.recordcount# lt 1000>
	<cfquery name="collectionObjectIds" dbtype="query">
		select distinct(collection_object_id) from getBasic
	</cfquery>
	<cfset collectionObjectIdList = "">
	<cfloop query="collectionObjectIds">
		<cfif len(#collectionObjectIdList#) is 0>
			<cfset collectionObjectIdList = #collection_object_id#>
		<cfelse>
			<cfset collectionObjectIdList = "#collectionObjectIdList#,#collection_object_id#">
		</cfif>
	</cfloop>
	<cfoutput>
	<div id="suggestOtherForm"></div>
	<script>
		document.getElementById('suggestOtherForm').innerHTML='We recommend <a href="/SpecimenResults.cfm?mapurl=#encodeForJavaScript(encodeForUrl(variables.mapurl))#">SpecimenResults</a> for JavaScript-capable browsers.';
	</script>
	<!--- TODO: info/reportBadData.cfm can no longer file bugs, as Bugzilla no longer accepts bugs by email; replace this link with /info/bugs.cfm and remove that page. --->
	<!--- logged in users only, as on SpecimenResults.cfm --->
	<cfif isDefined("session.username") AND len(session.username) gt 0>
		<span style="float:right; clear:left;">
			<span class="infoLink" onclick="document.location='/info/reportBadData.cfm?collection_object_id=#collectionObjectIdList#';">
				Report Bad Data
			</span>
		</span>
	</cfif>
	</cfoutput>
</cfif>
<CFOUTPUT>
<!---- define values used to browse records ---->
<CFSET ToRow = #variables.StartRow# + (#variables.DisplayRows# - 1)>
<CFIF ToRow GT collectionObjectIds.RecordCount>
    <CFSET ToRow = collectionObjectIds.RecordCount>
</CFIF>
<cfif ToRow lt collectionObjectIds.recordcount AND ToRow lt variables.displayRows>
	<cfset ToRow = variables.displayRows>
</cfif>
<cfif #variables.StartRow# lt 0>
	<cfset variables.StartRow = 1>
</cfif>
<CFSET LastRecs = #collectionObjectIds.RecordCount# - variables.DisplayRows + 1>
<CFSET Next = variables.StartRow + variables.DisplayRows>
<CFSET Previous = variables.StartRow - variables.DisplayRows>
<cfif  #collectionObjectIds.RecordCount# - #toRow#  lt #variables.DisplayRows#>
	<cfset nextRows = #collectionObjectIds.RecordCount# - #torow#>
<cfelse>
	<cfset nextRows = #variables.DisplayRows#>
</cfif>

<form name="map" method="post" action="/bnhmMaps/bnhmMapData.cfm?#encodeForHtml(variables.mapurl)#" target="_blank">

  <H4>List of specimens #encodeForHtml(variables.StartRow)# through #ToRow# of the #collectionObjectIds.RecordCount# records that matched your criteria.
  <br>Click on catalog numbers for individual details.

<cfset bnhmUrl="/bnhmMaps/bnhmMapData.cfm?#variables.mapurl#">
<br>Map #mapCount# of these #collectionObjectIds.RecordCount# records using
<input type="submit" value="BerkeleyMapper" class="lnkBtn" onmouseover="this.className='lnkBtn btnhov'" onmouseout="this.className='lnkBtn'">
</td>
   </H4>
</form>
<script>
function cForm(){
mywin=windowOpener('','myWin','height=300,width=400,resizable,location,menubar ,scrollbars ,status ,titlebar,toolbar');
document.getElementById('saveme').submit();
}
</script>
		<cfif structKeyExists(variables,"returnURL")>
		<form name="saveme" id="saveme" method="post" action="saveSearch.cfm" target="myWin">
			<cfset variables.saveReturnUrl = "#Application.ServerRootUrl#/SpecimenResultsHTML.cfm?#variables.mapURL#&detail_level=#encodeForURL(variables.detail_level)#">
			<input type="hidden" name="returnURL" value="#encodeForHtml(variables.saveReturnUrl)#" />
			<input type="button" value="Save This Search" onclick="cForm();" class="savBtn"
   					onmouseover="this.className='savBtn btnhov'" onmouseout="this.className='savBtn'">
		</form>
		</cfif>

<form name="browse" action="SpecimenResultsHTML.cfm" method="post">
				#variables.searchparams#


				<input type="hidden" name="searchParams" value='#variables.searchParams#'>
				<input name="mapurl" type="hidden" value="#encodeForHtml(variables.mapurl)#">
				<input name="StartRow" type="hidden" value="1">
				<input type="hidden" name="Action" value="#encodeForHtml(variables.Action)#">
				<input name="NewQuery" type="hidden" value="0">
				<input name="NewSearch" type="hidden" value="0">
				<input type="hidden" name="detail_level" value="#encodeForHtml(variables.detail_level)#">
				<input type="hidden" name="collobjidlist" value="#encodeForHtml(variables.collobjidlist)#">
				<input type="hidden" name="order_by" value="#encodeForHtml(variables.order_by)#">
				<input type="hidden" name="order_order" value="#encodeForHtml(variables.order_order)#">
				<input type="hidden" name="displayRows" value="#session.displayRows#">
				</form>



	<!---- browse buttons ---->
	<table cellpadding="10">
		<tr>
		<CFIF variables.startrow GT 1>
		<td width="20">
			<span class="infoLink" onclick="document.browse.StartRow.value='1';
				document.browse.submit();">First&nbsp;Page</span>
		</td>
		<td width="20">
			<span class="infoLink" onclick="document.browse.StartRow.value='#previous#';
				document.browse.submit();">Previous&nbsp;Page</span>
		</td>
	</CFIF>
	<CFIF Next LTE getBasic.RecordCount>
		<td width="20">
			<span class="infoLink" onclick="document.browse.StartRow.value='#Next#';
				document.browse.submit();">Next&nbsp;Page</span>
		</td>
		<td width="20">
			<span class="infoLink" onclick="document.browse.StartRow.value='#LastRecs#';
				document.browse.submit();">Last&nbsp;Page</span>
		</td>
	</CFIF>
	<CFIF variables.displayrows LT getBasic.RecordCount + 1>
		<td>
			<span class="infoLink" onclick="document.browse.StartRow.value='1';
				document.browse.displayRows.value='#getBasic.RecordCount#';
				document.browse.submit();">View&nbsp;All</span>
		</td>
	</CFIF>
	<CFIF variables.displayrows is getBasic.RecordCount>
		<td>
			<span class="infoLink" onclick="document.browse.StartRow.value='1';
				document.browse.displayRows.value='#session.displayRows#';
				document.browse.submit();">View&nbsp;Pages</span>
		</td>
	</CFIF>
		</tr>
	</table>
	<!---- end browse buttons ---------------------->




<table width="95%" border="1">
<tr>






<form name="reorder" action="SpecimenResultsHTML.cfm" method="post">
				#variables.searchParams#
				<input type="hidden" name="searchParams" value='#variables.searchParams#'>
				<input name="mapurl" type="hidden" value="#encodeForHtml(variables.mapurl)#">
				<input name="StartRow" type="hidden" value="1">
				<input type="hidden" name="Action" value="#encodeForHtml(variables.Action)#">
				<input name="NewQuery" type="hidden" value="0">
				<input type="hidden" name="detail_level" value="#encodeForHtml(variables.detail_level)#">
				<input name="NewSearch" type="hidden" value="0">
					<input type="hidden" name="order_by" value="#encodeForHtml(variables.order_by)#">
					<input type="hidden" name="order_order" value="#encodeForHtml(variables.order_order)#">
					<input type="hidden" name="collobjidlist" value="#encodeForHtml(variables.collobjidlist)#">


<cfquery name="ctAtt" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
	select distinct(attribute_type) from ctAttribute_type order by attribute_type
</cfquery>
<cfset attList = "">
<cfloop query="ctAtt">
	<cfif len(#attList#) is 0>
		<cfset attList = "#ctAtt.attribute_type#">
	<cfelse>
		<cfset attList = "#attList#,#ctAtt.attribute_type#">
	</cfif>
</cfloop>

<cfquery name="ctOID" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
	select distinct(other_id_type) from ctcoll_other_id_type order by other_id_type
</cfquery>
<cfset OIDlist = "">
<cfloop query="ctOID">
	<cfif len(#OIDlist#) is 0>
		<cfset OIDlist = "#ctOID.other_id_type#">
	<cfelse>
		<cfset OIDlist = "#OIDlist#,#ctOID.other_id_type#">
	</cfif>
</cfloop>
	<!---- always on --->
<cfif #variables.detail_level# gte 1>

<cfif #session.killrow# is 1>
	<td nowrap>
	<form name="UpSubRem" method="post" action="SpecimenResultsHTML.cfm">
		<img src="/images/delete.gif" border="0" width="24" onClick="reloadThis.submit();">
	</form>
	</td>
</cfif>
	<td nowrap><strong>Catalog ##</strong>
	<a href="##"
		onClick="reorder.order_by.value='cat_num';reorder.order_order.value='asc';reorder.submit();"
		onMouseOver="self.status='Sort Ascending.';catup.src='/images/up_mo.gif';return true;"
		onmouseout="self.status='';catup.src='/images/up.gif';return true;">
		<img src="/images/up.gif" border="0" name="catup"></a>
	<a href="##"
		onClick="reorder.order_by.value='cat_num';reorder.order_order.value='desc';reorder.submit();"
		onMouseOver="self.status='Sort Descending.';catdn.src='/images/down_mo.gif';return true;"
		onmouseout="self.status='';catdn.src='/images/down.gif';return true;">
		<img src="/images/down.gif" border="0" name="catdn"></a>
	</td>
	<cfif len(#session.CustomOtherIdentifier#) gt 0>
		<td nowrap>
			<strong>#session.CustomOtherIdentifier#</strong>
			<cfset thisTerm = "CustomID">
			<cfset thisName = #replace(thisTerm,",","_","all")#>
			<a href="##"
				onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='asc';reorder.submit();"
				onMouseOver="self.status='Sort Ascending.';#thisName#up.src='/images/up_mo.gif';return true;"
				onmouseout="self.status='';#thisName#up.src='/images/up.gif';return true;">
				<img src="/images/up.gif" border="0" name="#thisName#up"></a>
			<a href="##"
				onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='desc';reorder.submit();"
				onMouseOver="self.status='Sort Descending.';#thisName#dn.src='/images/down_mo.gif';return true;"
				onmouseout="self.status='';#thisName#dn.src='/images/down.gif';return true;">
				<img src="/images/down.gif" border="0" name="#thisName#dn"></a>
			<cfset thisTerm = "CustomIDInt">
			<cfset thisName = #replace(thisTerm,",","_","all")#>
			(
			<a href="##"
				onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='asc';reorder.submit();"
				onMouseOver="self.status='Sort Ascending.';#thisName#up.src='/images/up_mo.gif';return true;"
				onmouseout="self.status='';#thisName#up.src='/images/up.gif';return true;">
				<img src="/images/up.gif" border="0" name="#thisName#up"></a>
			<a href="##"
				onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='desc';reorder.submit();"
				onMouseOver="self.status='Sort Descending.';#thisName#dn.src='/images/down_mo.gif';return true;"
				onmouseout="self.status='';#thisName#dn.src='/images/down.gif';return true;">
				<img src="/images/down.gif" border="0" name="#thisName#dn"></a>
				)

		</td>

	</cfif>
	<td nowrap><strong>Identified As</strong>
		<a href="##"
		onClick="reorder.order_by.value='scientific_name';reorder.order_order.value='asc';reorder.submit();"
		onMouseOver="self.status='Sort Ascending.';sciup.src='/images/up_mo.gif';return true;"
		onmouseout="self.status='';sciup.src='/images/up.gif';return true;">
		<img src="/images/up.gif" border="0" name="sciup"></a>
	<a href="##"
		onClick="reorder.order_by.value='scientific_name';reorder.order_order.value='desc';reorder.submit();"
		onMouseOver="self.status='Sort Descending.';scidn.src='/images/down_mo.gif';return true;"
		onmouseout="self.status='';scidn.src='/images/down.gif';return true;">
		<img src="/images/down.gif" border="0" name="scidn"></a>
	</td>
</cfif>
<cfif #variables.detail_level# gte 3>
	<td nowrap><strong>Scientific Name</strong></td>
	<td nowrap><strong>Identified By</strong></td>
</cfif>
<cfif #variables.detail_level# gte 4>
	<td nowrap><strong>Order</strong></td>
	<td nowrap><strong>Family</strong></td>
</cfif>
<cfif #variables.detail_level# gte 2>
		<td nowrap>
			<strong>Other Identifiers</strong>
	<cfset thisTerm = "OTHERCATALOGNUMBERS">
	<cfset thisName = #replace(thisTerm,",","_","all")#>
	<a href="##"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='asc';reorder.submit();"
		onMouseOver="self.status='Sort Ascending.';#thisName#up.src='/images/up_mo.gif';return true;"
		onmouseout="self.status='';#thisName#up.src='/images/up.gif';return true;">
		<img src="/images/up.gif" border="0" name="#thisName#up"></a>
	<a href="##"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='desc';reorder.submit();"
		onMouseOver="self.status='Sort Descending.';#thisName#dn.src='/images/down_mo.gif';return true;"
		onmouseout="self.status='';#thisName#dn.src='/images/down.gif';return true;">
		<img src="/images/down.gif" border="0" name="#thisName#dn"></a>
		</td>

		<td nowrap>
			<strong>Accession</strong>
			<cfset thisTerm = "accession">
	<cfset thisName = #replace(thisTerm,",","_","all")#>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='asc';reorder.submit();"
		onMouseOver="self.status='Sort Ascending.';#thisName#up.src='/images/up_mo.gif';return true;"
		onmouseout="self.status='';#thisName#up.src='/images/up.gif';return true;">
		<img src="/images/up.gif" border="0" name="#thisName#up"></a>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='desc';reorder.submit();"
		onMouseOver="self.status='Sort Descending.';#thisName#dn.src='/images/down_mo.gif';return true;"
		onmouseout="self.status='';#thisName#dn.src='/images/down.gif';return true;">
		<img src="/images/down.gif" border="0" name="#thisName#dn"></a>
		</td>

		<td nowrap>
			<strong>Collectors</strong>
	<cfset thisTerm = "collectors">
	<cfset thisName = #replace(thisTerm,",","_","all")#>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='asc';reorder.submit();"
		onMouseOver="self.status='Sort Ascending.';#thisName#up.src='/images/up_mo.gif';return true;"
		onmouseout="self.status='';#thisName#up.src='/images/up.gif';return true;">
		<img src="/images/up.gif" border="0" name="#thisName#up"></a>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='desc';reorder.submit();"
		onMouseOver="self.status='Sort Descending.';#thisName#dn.src='/images/down_mo.gif';return true;"
		onmouseout="self.status='';#thisName#dn.src='/images/down.gif';return true;">
		<img src="/images/down.gif" border="0" name="#thisName#dn"></a>
		</td>
	<td nowrap>
	<strong>Latitude</strong>&nbsp;
	<cfset thisTerm = "verbatimlatitude">
	<cfset thisName = #replace(thisTerm,",","_","all")#>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='asc';reorder.submit();"
		onMouseOver="self.status='Sort Ascending.';#thisName#up.src='/images/up_mo.gif';return true;"
		onmouseout="self.status='';#thisName#up.src='/images/up.gif';return true;">
		<img src="/images/up.gif" border="0" name="#thisName#up"></a>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='desc';reorder.submit();"
		onMouseOver="self.status='Sort Descending.';#thisName#dn.src='/images/down_mo.gif';return true;"
		onmouseout="self.status='';#thisName#dn.src='/images/down.gif';return true;">
		<img src="/images/down.gif" border="0" name="#thisName#dn"></a>


		</td>
		<td nowrap>
		<strong>Longitude</strong>&nbsp;
		<cfset thisTerm = "verbatimlongitude">
	<cfset thisName = #replace(thisTerm,",","_","all")#>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='asc';reorder.submit();"
		onMouseOver="self.status='Sort Ascending.';#thisName#up.src='/images/up_mo.gif';return true;"
		onmouseout="self.status='';#thisName#up.src='/images/up.gif';return true;">
		<img src="/images/up.gif" border="0" name="#thisName#up"></a>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='desc';reorder.submit();"
		onMouseOver="self.status='Sort Descending.';#thisName#dn.src='/images/down_mo.gif';return true;"
		onmouseout="self.status='';#thisName#dn.src='/images/down.gif';return true;">
		<img src="/images/down.gif" border="0" name="#thisName#dn"></a>


		</td>
</cfif>
<cfif #variables.detail_level# gte 4>
				<td nowrap>
					<strong>Decimal Latitude</strong>
					<cfset thisTerm = "dec_lat">
	<cfset thisName = #replace(thisTerm,",","_","all")#>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='asc';reorder.submit();"
		onMouseOver="self.status='Sort Ascending.';#thisName#up.src='/images/up_mo.gif';return true;"
		onmouseout="self.status='';#thisName#up.src='/images/up.gif';return true;">
		<img src="/images/up.gif" border="0" name="#thisName#up"></a>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='desc';reorder.submit();"
		onMouseOver="self.status='Sort Descending.';#thisName#dn.src='/images/down_mo.gif';return true;"
		onmouseout="self.status='';#thisName#dn.src='/images/down.gif';return true;">
		<img src="/images/down.gif" border="0" name="#thisName#dn"></a>
				</td>
				<td nowrap>
					<strong>Decimal Longitude</strong>
					<cfset thisTerm = "dec_long">
	<cfset thisName = #replace(thisTerm,",","_","all")#>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='asc';reorder.submit();"
		onMouseOver="self.status='Sort Ascending.';#thisName#up.src='/images/up_mo.gif';return true;"
		onmouseout="self.status='';#thisName#up.src='/images/up.gif';return true;">
		<img src="/images/up.gif" border="0" name="#thisName#up"></a>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='desc';reorder.submit();"
		onMouseOver="self.status='Sort Descending.';#thisName#dn.src='/images/down_mo.gif';return true;"
		onmouseout="self.status='';#thisName#dn.src='/images/down.gif';return true;">
		<img src="/images/down.gif" border="0" name="#thisName#dn"></a>
				</td>
				<td nowrap>
				<cfset thisTerm = "COORDINATEUNCERTAINTYINMETERS">
	<cfset thisName = #replace(thisTerm,",","_","all")#>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='asc';reorder.submit();"
		onMouseOver="self.status='Sort Ascending.';#thisName#up.src='/images/up_mo.gif';return true;"
		onmouseout="self.status='';#thisName#up.src='/images/up.gif';return true;">
		<img src="/images/up.gif" border="0" name="#thisName#up"></a>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='desc';reorder.submit();"
		onMouseOver="self.status='Sort Descending.';#thisName#dn.src='/images/down_mo.gif';return true;"
		onmouseout="self.status='';#thisName#dn.src='/images/down.gif';return true;">
		<img src="/images/down.gif" border="0" name="#thisName#dn"></a>
					<strong>Max Error</strong>
				</td>
				<td nowrap>
					<strong>Datum</strong>
				</td>
				<td nowrap>
					<strong>Original Units</strong>
				</td>
				<td nowrap>
					<strong>Georeferenced By</strong>
				</td>
				<td nowrap>
					<strong>Reference</strong>
				</td>
				<td nowrap>
					<strong>Lat/Long Remarks</strong>
				</td>
</cfif>
<cfif #variables.detail_level# gte 4>
	<td nowrap><strong>Continent</strong></td>
</cfif>
<cfif #variables.detail_level# gte 1>
		<td nowrap><strong>Country</strong>
		<a href="##"
			onClick="reorder.order_by.value='country';reorder.order_order.value='asc';reorder.submit();"
			onMouseOver="self.status='Sort Ascending.';cntup.src='/images/up_mo.gif';return true;"
			onmouseout="self.status='';cntup.src='/images/up.gif';return true;">
			<img src="/images/up.gif" border="0" name="cntup"></a>
		<a href="##"
			onClick="reorder.order_by.value='country';reorder.order_order.value='desc';reorder.submit();"
			onMouseOver="self.status='Sort Descending.';cntdn.src='/images/down_mo.gif';return true;"
			onmouseout="self.status='';cntdn.src='/images/down.gif';return true;">
			<img src="/images/down.gif" border="0" name="cntdn">	</a>
		</td>

		<td nowrap><strong>State</strong>
		<a href="##"
			onClick="reorder.order_by.value='state_prov';reorder.order_order.value='asc';reorder.submit();"
			onMouseOver="self.status='Sort Ascending.';stup.src='/images/up_mo.gif';return true;"
			onmouseout="self.status='';stup.src='/images/up.gif';return true;">
			<img src="/images/up.gif" border="0" name="stup"></a>
		<a href="##"
			onClick="reorder.order_by.value='state_prov';reorder.order_order.value='desc';reorder.submit();"
			onMouseOver="self.status='Sort Descending.';stdn.src='/images/down_mo.gif';return true;"
			onmouseout="self.status='';stdn.src='/images/down.gif';return true;">
			<img src="/images/down.gif" border="0" name="stdn">	</a>
		</td>
</cfif>
<cfif #variables.detail_level# gte 4>
	<td nowrap><strong>Sea</strong></td>
</cfif>
<cfif #variables.detail_level# gte 2>
		<td nowrap><strong>Map Name</strong>
		<a href="javascript: void"
		onClick="reorder.order_by.value='quad';reorder.order_order.value='asc';reorder.submit();"
		onMouseOver="qdup.src='/images/up_mo.gif';return true;"
		onmouseout="qdup.src='/images/up.gif';return true;">
		<img src="/images/up.gif" border="0" name="qdup"></a>
	<a href="javascript: void"
		onClick="reorder.order_by.value='quad';reorder.order_order.value='desc';reorder.submit();"
		onMouseOver="self.status='Sort Descending.';qddn.src='/images/down_mo.gif';return true;"
		onmouseout="self.status='';qddn.src='/images/down.gif';return true;">
		<img src="/images/down.gif" border="0" name="qddn"></a>	</td>

		<td nowrap>
			<strong>Land Feature</strong>
		</td>
    <td nowrap>
      <strong>Water Feature</strong>
    </td>

		<td nowrap><strong>County</strong>
		<a href="javascript: void"
			onClick="reorder.order_by.value='county';reorder.order_order.value='asc';reorder.submit();"
			onMouseOver="self.status='Sort Ascending.';cotup.src='/images/up_mo.gif';return true;"
			onmouseout="self.status='';cotup.src='/images/up.gif';return true;">
			<img src="/images/up.gif" border="0" name="cotup"></a>
		<a href="javascript: void"
			onClick="reorder.order_by.value='county';reorder.order_order.value='desc';reorder.submit();"
			onMouseOver="self.status='Sort Descending.';cotdn.src='/images/down_mo.gif';return true;"
			onmouseout="self.status='';cotdn.src='/images/down.gif';return true;">
			<img src="/images/down.gif" border="0" name="cotdn"></a>
		</td>
		<td nowrap><strong>Island Group</strong></td>
		<td nowrap><strong>Island</strong></td>
		<td nowrap><strong>Associated Species</strong></td>
		<td nowrap><strong>Microhabitat</strong></td>
		<td nowrap><strong>Elevation in Meters</strong></td>
</cfif>
<cfif #variables.detail_level# gte 1>
	<td nowrap>
		<strong>Specific Locality</strong>
		<a href="javascript: void"
			onClick="reorder.order_by.value='spec_locality';reorder.order_order.value='asc';reorder.submit();"
			onMouseOver="self.status='Sort Ascending.';cotup.src='/images/up_mo.gif';return true;"
			onmouseout="self.status='';cotup.src='/images/up.gif';return true;">
			<img src="/images/up.gif" border="0" name="cotup"></a>
		<a href="javascript: void"
			onClick="reorder.order_by.value='spec_locality';reorder.order_order.value='desc';reorder.submit();"
			onMouseOver="self.status='Sort Descending.';cotdn.src='/images/down_mo.gif';return true;"
			onmouseout="self.status='';cotdn.src='/images/down.gif';return true;">
			<img src="/images/down.gif" border="0" name="cotdn"></a>
	</td>
	<td nowrap>
		<strong>Verbatim Date</strong>
		<cfset thisTerm = "verbatim_date">
		<cfset thisName = #replace(thisTerm,",","_","all")#>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='asc';reorder.submit();"
		onMouseOver="self.status='Sort Ascending.';#thisName#up.src='/images/up_mo.gif';return true;"
		onmouseout="self.status='';#thisName#up.src='/images/up.gif';return true;">
		<img src="/images/up.gif" border="0" name="#thisName#up"></a>
	<a href="javascript: void"
		onClick="reorder.order_by.value='#thisTerm#';reorder.order_order.value='desc';reorder.submit();"
		onMouseOver="self.status='Sort Descending.';#thisName#dn.src='/images/down_mo.gif';return true;"
		onmouseout="self.status='';#thisName#dn.src='/images/down.gif';return true;">
		<img src="/images/down.gif" border="0" name="#thisName#dn"></a>
	</td>
</cfif>
<cfif #variables.detail_level# gte 3>
	<td nowrap>
		<strong>
			Coll Date
		</strong>
	</td>
</cfif>
<cfif #variables.detail_level# gte 1>
	<td nowrap>
		<strong>Parts</strong>
	</td>
	<td nowrap>
		<strong>Sex</strong>&nbsp;
	</td>
</cfif>
<cfif #variables.detail_level# gte 3>
	<cfloop list="#attList#" index="val">
		<cfif #val# is not "sex">
			<td nowrap>
				<b>#val#</b>
			</td>
		</cfif>
	</cfloop>
</cfif>
<cfif #variables.detail_level# gte 2>
	<td nowrap>
		<strong>Specimen Remarks</strong>
	</td>
	<td nowrap>
		<strong>Specimen Disposition</strong>
	</td>
</cfif>
</cfoutput>
</form>

</tr>
<cfset i=1>
<cfquery name="colls" dbtype="query">
	select distinct(collection_cde) from getBasic
</cfquery>
<cfset coll="">
<cfloop query="colls">
	<cfif len(#coll#) is 0>
		<cfset coll = "#colls.collection_cde#">
	<cfelse>
		<cfset coll = "#coll#; #colls.collection_cde#">
	</cfif>
</cfloop>
<cfset orderedCollObjIdList = "">
<cfif #getBasic.RecordCount# lt 200>
<cfloop query="getBasic">
	<cfset orderedCollObjIdList="#orderedCollObjIdList#,#collection_object_id#">
</cfloop>
</cfif>

<cfoutput query="getBasic" StartRow="#variables.StartRow#" MaxRows="#variables.DisplayRows#" group="collection_object_id">

    <tr	#iif(i MOD 2,DE("class='evenRow'"),DE("class='oddRow'"))#	>

<cfif #session.killrow# is 1>
<td>

<form name="remove#i#" action="SpecimenResultsHTML.cfm" method="post">
	<input type="checkbox" name="exclCollObjId" value="#collection_object_id#" onchange="checkUncheck('remove#i#','#collection_object_id#');">
</form>

	</td>
</cfif>
      <td nowrap>

	  <a href="/specimens/Specimen.cfm?collection_object_id=#collection_object_id#&orderedCollObjIdList=#orderedCollObjIdList#">
	 <div class="linkButton"
			onmouseover="this.className='linkButton btnhov'"
			onmouseout="this.className='linkButton'"
			>
			<!---cfif #cgi.HTTP_HOST# contains "harvard.edu">
				<img src="images/#institution_acronym#_icon.gif" border="0" alt="" width="18" height="18">
			<cfelse>
				<img src="images/#institution_acronym#_icon.gif" border="0" alt="#institution_acronym#" width="18" height="18">
			</cfif--->
			#institution_acronym#&nbsp;#collection_cde#&nbsp;#cat_num#
								</div></a>

      	</td>
		<cfif len(#session.CustomOtherIdentifier#) gt 0>
		<td>
			#CustomID#
		</td>

	</cfif>
		<td nowrap>
			<i>#replace(Scientific_Name," or ","</i> or <i>")#</i>
		</td>
		<cfif #variables.detail_level# gte 3>
			<td nowrap>#sci_name_with_auth#</td>
			<td nowrap>#identified_by#</td>
		</cfif>
		<cfif #variables.detail_level# gte 4>
	<td>#phylorder#</td>
	<td>#family#</td>
</cfif>

<cfif #variables.detail_level# gte 2>

		<td nowrap>
		<cfset oid = #replace(OTHERCATALOGNUMBERS,";","<br>","all")#>
			<cfset oid = #replace(oid," ","&nbsp;","all")#>
			<cfset oid = #replace(oid,"<br>&nbsp;","<br>","all")#>
			#oid#&nbsp;
		</td>

		<td nowrap>
			#Accession#
		</td>



		<td nowrap>
			<cfset c = #replace(Collectors,",","<br>","all")#>
			<cfset c = #replace(c," ","&nbsp;","all")#>
			<cfset c = #replace(c,"<br>&nbsp;","<br>","all")#>
				#c#
		</td>
		</cfif>
	<cfif #variables.detail_level# gte 2>

			<td nowrap>


						#verbatimLatitude#&nbsp;

			</td>
			<td nowrap>

						#verbatimLongitude#&nbsp;
			</td>
	</cfif>
<cfif #variables.detail_level# gte 4>
				<td nowrap>


						#dec_lat#&nbsp;
				</td>
				<td nowrap>

						#dec_long#&nbsp;

				</td>
				<td nowrap>
					#COORDINATEUNCERTAINTYINMETERS#&nbsp;
				</td>
				<td nowrap>
					#datum#&nbsp;
				</td>
				<td nowrap>
					#orig_lat_long_units#&nbsp;
				</td>
				<td nowrap>
					#lat_long_determiner#&nbsp;
				</td>
				<td nowrap>
					#lat_long_ref_source#&nbsp;
				</td>
				<td>
					#encodeForHTML(lat_long_remarks)#&nbsp;
				</td>

</cfif>
<cfif #variables.detail_level# gte 4>
	<td>#CONTINENT_OCEAN#&nbsp;</td>
</cfif>

			<td>#Country#&nbsp;</td>

		 <td>#State_Prov#&nbsp;</td>
<cfif #variables.detail_level# gte 4>
	<td>#sea#&nbsp;</td>
</cfif>
<cfif #variables.detail_level# gte 2>
		 <td>#quad#&nbsp;</td>

		<td nowrap>
			#feature#&nbsp;
		</td>
    <td nowrap>
			#water_feature#&nbsp;
		</td>
		  <td>#county#&nbsp;</td>
		  <td>#island_group#&nbsp;</td>
			<td>#island#&nbsp;</td>
	<td nowrap>#associated_species#&nbsp;</td>
		<td nowrap>#habitat#&nbsp;</td>
		<td>
			<cfif len(#MIN_ELEV_IN_M#) gt 0 or len(#MAX_ELEV_IN_M#) gt 0>
				#MIN_ELEV_IN_M#&nbsp;-&nbsp;#MAX_ELEV_IN_M#
			</cfif>
		</td>

</cfif>
	<td>
			#spec_locality#&nbsp;
		</td>
		<td>
			#verbatim_date#&nbsp;
		</td>

<cfif #variables.detail_level# gte 3>
	<cfif began_date is ended_date AND len(began_date) gt 0>
		<cfset collDate = began_date>
	<cfelseif len(ended_date) is 0 AND len(began_date) is 0>
		<cfset collDate = "Not recorded.">
	<cfelse>
		<cfset collDate = "#began_date# - #ended_date#">
	</cfif>
	<td nowrap>
		#collDate#&nbsp;
	</td>
</cfif>
	<td>
		<cfset p = #replace(parts,";","<br>","all")#>
		<cfset p = #replace(p," ","&nbsp;","all")#>
		<cfset p = #replace(p,"<br>&nbsp;","<br>","all")#>
		#p#&nbsp;
	</td>
	<cfif #variables.detail_level# gte 1>
		<td nowrap>
			#sex#&nbsp;
		</td>
	</cfif>
	<cfif #variables.detail_level# gte 3>
		<cfloop list="#attList#" index="val">
			<cfset thisName = #val#>
			<cfset thisName = #replace(thisName," ","_","all")#>
			<cfset thisName = #replace(thisName,"-","_","all")#>
			<cfset thisName = #left(thisName,20)#>

			<cfif #thisName# is not "sex">
			<td nowrap="nowrap">
				#evaluate("getBasic." &  thisName)# &nbsp;
				</td>
			</cfif>
		</cfloop>
	</cfif>

	<cfif #variables.detail_level# gte 2>
		<td nowrap>
			#remarks#&nbsp;
		</td>
		<td nowrap>
			#coll_obj_disposition#
		</td>
	</cfif>
  </tr>

  <cfset i=#I#+1>
  </cfoutput>
<cfif #session.killrow# is 1>
  <tr>

	<td>

	<form name="DnSubRem" method="post" action="SpecimenResultsHTML.cfm">
		<img src="/images/delete.gif" border="0" width="24" onClick="reloadThis.submit();">
	</form>

	</td>

  </tr>
 </cfif>
</table>
<cfset maxI=#I#>



<cfoutput>
	<!---- browse buttons ---->
	<table cellpadding="10">
		<tr>
		<CFIF variables.startrow GT 1>
		<td width="20">
			<span class="infoLink" onclick="document.browse.StartRow.value='1';
				document.browse.submit();">First&nbsp;Page</span>
		</td>
		<td width="20">
			<span class="infoLink" onclick="document.browse.StartRow.value='#previous#';
				document.browse.submit();">Previous&nbsp;Page</span>
		</td>
	</CFIF>
	<CFIF Next LTE getBasic.RecordCount>
		<td width="20">
			<span class="infoLink" onclick="document.browse.StartRow.value='#Next#';
				document.browse.submit();">Next&nbsp;Page</span>
		</td>
		<td width="20">
			<span class="infoLink" onclick="document.browse.StartRow.value='#LastRecs#';
				document.browse.submit();">Last&nbsp;Page</span>
		</td>
	</CFIF>
	<CFIF variables.displayrows LT getBasic.RecordCount + 1>
		<td>
			<span class="infoLink" onclick="document.browse.StartRow.value='1';
				document.browse.displayRows.value='#getBasic.RecordCount#';
				document.browse.submit();">View&nbsp;All</span>
		</td>
	</CFIF>
	<CFIF variables.displayrows is getBasic.RecordCount>
		<td>
			<span class="infoLink" onclick="document.browse.StartRow.value='1';
				document.browse.displayRows.value='#session.displayRows#';
				document.browse.submit();">View&nbsp;Pages</span>
		</td>
	</CFIF>
		</tr>
	</table>
	<!---- end browse buttons ---------------------->
	<!---
<!---- browse buttons ---->
	<table>
		<CFIF variables.startrow GT 1>
		<td width="20">
			<img src="/images/first.gif"
				border="0"
				alt="First Records"
				class="likeLink"
				onClick="document.browse.StartRow.value='1';document.browse.submit();"
				onMouseOver="self.status='First Records';"
				onMouseOut="self.status='';">
		</td>
		<td width="20">
			<img src="/images/previous.gif"
				border="0"
				alt="previous"
				class="likeLink"
				onClick="document.browse.StartRow.value='#previous#';document.browse.submit();"
				onMouseOver="self.status='Previous Records';"
				onMouseOut="self.status='';">
		</td>
	<cfelse>
		<td width="20">
			<img src="/images/no_first.gif"
				border="0">
		</td>
		<td width="20">
			<img src="/images/no_previous.gif"
				border="0">
		</td>
	</CFIF>
	<CFIF Next LTE getBasic.RecordCount>
		<td width="20">
			<img src="/images/next.gif" border="0" alt="next" class="likeLink"
				onClick="document.browse.StartRow.value='#Next#';document.browse.submit();"
				onMouseOver="self.status='Next Records';"
				onMouseOut="self.status='';">
		</td>
		<td width="20">
			<img src="/images/last.gif" border="0" alt="last" class="likeLink"
				onClick="document.browse.StartRow.value='#LastRecs#';document.browse.submit();"
				onMouseOver="self.status='Last Records';"
				onMouseOut="self.status='';">
		</td>
	<cfelse>
		<td width="20">
			<img src="/images/no_next.gif"
				border="0">
		</td>
		<td width="20">
			<img src="/images/no_last.gif"
				border="0">
		</td>

	</CFIF>

	</table>
	<!---- end browse buttons ---------------------->
	---->
<form name="level" action="SpecimenResultsHTML.cfm" method="post">
#variables.searchParams#
				<input name="mapurl" type="hidden" value="#encodeForHtml(variables.mapurl)#">
				<input type="hidden" name="searchParams" value='#variables.searchParams#'>
				<input name="StartRow" type="hidden" value="1">
				<input type="hidden" name="Action" value="#encodeForHtml(variables.Action)#">
				<input name="NewQuery" type="hidden" value="1">
				<input type="hidden" name="detail_level">
				<input name="NewSearch" type="hidden" value="0">
				<input type="hidden" name="collobjidlist" value="#encodeForHtml(variables.collobjidlist)#">

				<!----
				<cfif isdefined("transaction_id")>
					<input type="hidden" name="transaction_id" value="#transaction_id#">
				</cfif>
				---->
				<table border>
					<tr>
						<td colspan="6" align="center" nowrap="nowrap">
							Detail Level&nbsp;&nbsp;
							<span class="infoLink" onclick="getHelp('detail_level');">
								What's this?
							</span>
						</td>
					</tr>
					<tr>
						<td><font size="-1">Less</font></td>
						<td>
							<div id="lev1" style="padding:2px; background-color:##6600CC ">
							<input type="button" value="1" class="lnkBtn"
							   onmouseover="this.className='lnkBtn btnhov'" onmouseout="this.className='lnkBtn'"
							   onClick="level.detail_level.value='1';submit();">
						  </div>
							  <cfif #variables.detail_level# is 1>
							  	<SCRIPT language="javascript" type="text/javascript">
									document.getElementById('lev1').style.backgroundColor = 'red';
								</script>
							  </cfif>
						</td>
						<td>
							<div id="lev2" style="padding:2px; background-color:##6600CC ">
							<input type="button" value="2" class="lnkBtn"
							   onmouseover="this.className='lnkBtn btnhov'" onmouseout="this.className='lnkBtn'"
							   onClick="level.detail_level.value='2';submit();">
						  </div>
							  <cfif #variables.detail_level# is 2>
							  	<SCRIPT language="javascript" type="text/javascript">
									document.getElementById('lev2').style.backgroundColor = 'red';
								</script>
							  </cfif>
						</td>
						<td>
							<div id="lev3" style="padding:2px; background-color:##6600CC ">
							<input type="button" value="3" class="lnkBtn"
							   onmouseover="this.className='lnkBtn btnhov'" onmouseout="this.className='lnkBtn'"
							   onClick="level.detail_level.value='3';submit();">
						  </div>
							  <cfif #variables.detail_level# is 3>
							  	<SCRIPT language="javascript" type="text/javascript">
									document.getElementById('lev3').style.backgroundColor = 'red';
								</script>
							  </cfif>
						</td>
						<td>
							<div id="lev4" style="padding:2px; background-color:##6600CC ">
							<input type="button" value="4" class="lnkBtn"
							   onmouseover="this.className='lnkBtn btnhov'" onmouseout="this.className='lnkBtn'"
							   onClick="level.detail_level.value='4';submit();">
						  </div>
							  <cfif #variables.detail_level# is 4>
							  	<SCRIPT language="javascript" type="text/javascript">
									document.getElementById('lev4').style.backgroundColor = 'red';
								</script>
							  </cfif>
						</td>
						<td><font size="-1">More</font></td>
					</tr>
				</table>

</form>
</cfoutput>
<!---------------------------- reload this page -------------------------------------------->
<cfoutput>
<cfif NOT structKeyExists(variables,"exclCollObjId") OR len(variables.exclCollObjId) is 0>
	<cfset passExclCollObjId = "">
<cfelse>
	<!---- append any passed values ---->
	<cfset passExclCollObjId = #variables.ExclCollObjId#>
	<cfset variables.ExclCollObjId = "">
	<cfset variables.searchParams = replace(variables.searchParams,"ExclCollObjId","nothing","all")>
</cfif>
<form name="reloadThis" action="SpecimenResultsHTML.cfm" method="post" id="reloadThis">
	<input type="hidden" name="exclCollObjId" value="#encodeForHtml(passExclCollObjId)#">
#variables.searchParams#
				<input name="mapurl" type="hidden" value="#encodeForHtml(variables.mapurl)#">
				<input type="hidden" name="searchParams" value='#variables.searchParams#'>
				<input name="StartRow" type="hidden" value="1">
				<input type="hidden" name="Action" value="#encodeForHtml(variables.Action)#">
				<input name="NewQuery" type="hidden" value="1">
				<input type="hidden" name="detail_level" value="#encodeForHtml(variables.detail_level)#">
				<input name="NewSearch" type="hidden" value="1">

				<!----
				<cfif isdefined("transaction_id")>
					<input type="hidden" name="transaction_id" value="#transaction_id#">
				</cfif>
				---->
				<input type="Submit" value="Refresh Form" class="lnkBtn"
							   onmouseover="this.className='lnkBtn btnhov'" onmouseout="this.className='lnkBtn'">

</form>
</cfoutput>
<!---------------------------- /reload this page -------------------------------------------->



<cfoutput>
<form name="dlData" action="SpecimenResultsHTML.cfm" method="post">
			<input type="hidden" name="searchParams" value='#variables.searchParams#'>
				<input type="hidden" name="detail_level" value="#encodeForHtml(variables.detail_level)#">
				<input name="mapurl" type="hidden" value="#encodeForHtml(variables.mapurl)#">
				<input type="hidden" name="cnt" value="#getBasic.recordcount#">
				<input type="hidden" name="Action" value="Download">
				<input name="NewQuery" type="hidden" value="0">
				<input name="NewSearch" type="hidden" value="0">
				<input type="hidden" name="detail_level" value="#encodeForHtml(variables.detail_level)#">
				<input type="hidden" name="order_by" value="#encodeForHtml(variables.order_by)#">
				<input type="hidden" name="order_order" value="#encodeForHtml(variables.order_order)#">
				<input type="hidden" name="collobjidlist" value="#encodeForHtml(variables.collobjidlist)#">
				<!----
				<cfif isdefined("transaction_id")>
					<input type="hidden" name="transaction_id" value="#transaction_id#">
				</cfif>
				---->
				<cfif isdefined("session.username") and len(#session.username#) gt 0>
					<input type="submit" value="Download" class="lnkBtn"
	   onmouseover="this.className='lnkBtn btnhov'" onmouseout="this.className='lnkBtn'">
   				<cfelse>
					<br /><a href="/login.cfm">Create an Account or Sign In</a> to download these data.
				</cfif>
				</form>
</cfoutput>
<!-----			one-size fits all management widget				------>
<cfif getBasic.recordcount lt 1000>
			<cfif isdefined("session.roles") and listfindnocase(session.roles,"coldfusion_user")>
	<cfoutput>
	<form name="goSomewhereElseNow" method="post">
		<select name="goWhere" size="1">
			<option value="/containers/Containers.cfm?collection_object_id=#encodeForHtml(variables.collObjIdList)#&execute=true">
				Part Locations
			</option>
			<cfif isdefined("session.roles") and listcontainsnocase(session.roles,"manage_specimens")>
				<option value="/grouping/addToNamedCollection.cfm">
					Add To Named Group
				</option>
			</cfif>
		</select>
		<input type="button"
			value="Go"
			class="lnkBtn"
   			onmouseover="this.className='lnkBtn btnhov'"
			onmouseout="this.className='lnkBtn'"
			onClick="document.location=goWhere.value">
	</form>
	</cfoutput>

</cfif>
<cfelse>
	Management functions only work when your search returns less than 1000 records.
</cfif>
<!-----			end one-size fits all management widget				------>
</div>

<!------------------------- make download ----------------------------------------------------------->
<cfif #variables.Action# is "download">
<cfset dlPath = "#Application.DownloadPath#">
<cfset dlFile = "#session.DownloadFileName#">
	<cfset header = "Catalog_Number">
	<cfif len(#session.CustomOtherIdentifier#) gt 0>
		<cfset header = "#header##chr(9)##session.CustomOtherIdentifier#">
	</cfif>
	<cfset header = "#header##chr(9)#Identified_As">
<cfif #variables.detail_level# gte 3>
	<cfset header = "#header##chr(9)#Scientific_Name#chr(9)#Identified_By">
</cfif>
<cfif #variables.detail_level# gte 4>
	<cfset header = "#header##chr(9)#Order#chr(9)#Family">
</cfif>
<cfif #variables.detail_level# gte 2>
	<cfset header = "#header##chr(9)#Other_Identifiers#chr(9)#Accession#chr(9)#Collectors#chr(9)#Latitude#chr(9)#Longitude">
</cfif>
<cfif #variables.detail_level# gte 4>
	<cfset header = "#header##chr(9)#Decimal_Latitude#chr(9)#Decimal_Longitude#chr(9)#Maximum_Error#chr(9)#Datum#chr(9)#Original_Lat_Long_Units#chr(9)#Georeferenced_By#chr(9)#Lat_Long_Reference#chr(9)#Lat_Long_Remarks">

</cfif>
<cfif #variables.detail_level# gte 4>
	<cfset header = "#header##chr(9)#Continent">
</cfif>
<cfif #variables.detail_level# gte 1>
	<cfset header = "#header##chr(9)#Country#chr(9)#State">
</cfif>
<cfif #variables.detail_level# gte 4>
	<cfset header = "#header##chr(9)#Sea">
</cfif>
<cfif #variables.detail_level# gte 2>
	<cfset header = "#header##chr(9)#Map_Name#chr(9)#Feature#chr(9)#Water_Feature#chr(9)#County#chr(9)#Island_Group#chr(9)#Island#chr(9)#Associated_Species#chr(9)#Microhabitat#chr(9)#Elevation_In_Meters">
</cfif>
<cfif #variables.detail_level# gte 1>
	<cfset header = "#header##chr(9)#Specific_Locality#chr(9)#Verbatim_Date">
</cfif>
<cfif #variables.detail_level# gte 3>
	<cfset header = "#header##chr(9)#Coll_Date">
</cfif>
<cfif #variables.detail_level# gte 1>
	<cfset header = "#header##chr(9)#Parts#chr(9)#Sex">
</cfif>

<cfif #variables.detail_level# gte 3>
	<cfloop list="#attList#" index="val">
		<cfif #val# is not "sex">
			<cfset val = #replace(val," ","_","all")#>
			<cfset header = "#header##chr(9)##val#">
		</cfif>
	</cfloop>
</cfif>

	<cfif #variables.detail_level# gte 2>
	<cfset header = "#header##chr(9)#Specimen_Remarks#chr(9)#Specimen_Disposition">

	</cfif>
<cfset header=#trim(header)#>
	<cfset header = "#header##chr(10)#"><!--- add one and only one line break back onto the end --->
<cffile action="write" file="#dlPath##dlFile#" addnewline="no" output="#header#">

 <cfoutput query="getBasic" group="collection_object_id">
 	<cfset oneLine = "#institution_acronym# #collection_cde# #cat_num#">
	<cfif len(#session.CustomOtherIdentifier#) gt 0>
		<cfset oneLine = "#oneLine##chr(9)##CustomID#">
	</cfif>
	<cfset oneLine = "#oneLine##chr(9)##Scientific_Name#">
	<cfif #variables.detail_level# gte 3>
		<cfset oneLine = "#oneLine##chr(9)##sci_name_with_auth##chr(9)##Identified_By#">
	</cfif>

<cfif #variables.detail_level# gte 4>
	<cfset oneLine = "#oneLine##chr(9)##phylorder##chr(9)##family#">
</cfif>
<cfif #variables.detail_level# gte 2>
	<cfset oneLine = "#oneLine##chr(9)##OTHERCATALOGNUMBERS##chr(9)##Accession##chr(9)##Collectors#">
</cfif>
<cfif #variables.detail_level# gte 2>
					<cfset oneLine = "#oneLine##chr(9)##verbatimLatitude##chr(9)##verbatimLongitude#">
</cfif>
<cfif #variables.detail_level# gte 4>
					<cfset oneLine = "#oneLine##chr(9)##dec_lat##chr(9)##dec_long##chr(9)##COORDINATEUNCERTAINTYINMETERS##chr(9)##datum##chr(9)##orig_lat_long_units##chr(9)##lat_long_determiner##chr(9)##lat_long_ref_source##chr(9)##lat_long_remarks#">
</cfif>
<cfif #variables.detail_level# gte 4>
	<cfset oneLine = "#oneLine##chr(9)##CONTINENT_OCEAN#">
</cfif>
<cfset oneLine = "#oneLine##chr(9)##Country##chr(9)##State_Prov#">
<cfif #variables.detail_level# gte 4>
	<cfset oneLine = "#oneLine##chr(9)##sea#">
</cfif>
<cfif #variables.detail_level# gte 2>
	<cfset oneLine = "#oneLine##chr(9)##quad##chr(9)##feature##chr(9)##water_feature##chr(9)##county##chr(9)##island_group##chr(9)##island##chr(9)##Associated_Species##chr(9)##habitat##chr(9)##MIN_ELEV_IN_M#-#MAX_ELEV_IN_M#">
</cfif>
<cfset oneLine = "#oneLine##chr(9)##spec_locality##chr(9)##verbatim_date#">
<cfif #variables.detail_level# gte 3>
	<cfif began_date is ended_date AND len(began_date) gt 0>
		<cfset collDate = "#began_date#">
	<cfelseif len(#ended_date#) is 0 AND len(#began_date#) is 0>
		<cfset collDate = "Not recorded.">
	<cfelse>
		<cfset collDate = "#began_date# - #ended_date#">
	</cfif>
	<cfset oneLine = "#oneLine##chr(9)##collDate#">
</cfif>
<cfset oneLine = "#oneLine##chr(9)##parts##chr(9)##sex#">
<cfif #variables.detail_level# gte 3>
		<cfloop list="#attList#" index="val">
			<cfset thisName = #val#>
			<cfset thisName = #replace(thisName," ","_","all")#>
			<cfset thisName = #replace(thisName,"-","_","all")#>
			<cfset thisName = #left(thisName,20)#>

			<cfif #thisName# is not "sex">
				<Cfset thisVal =#evaluate("getBasic." &  thisName)#>
				<cfset oneLine = "#oneLine##chr(9)##thisVal#">
			</cfif>
		</cfloop>
	</cfif>

<cfif #variables.detail_level# gte 2>
	<cfset oneLine = "#oneLine##chr(9)##remarks##chr(9)##coll_obj_disposition#">
</cfif>
<cfset oneLine = trim(#oneLine#)>
	<cffile action="append" file="#dlPath##dlFile#" addnewline="yes" output="#oneLine#">

	</cfoutput>
	<cfoutput>
	<cfset downloadFile = "/download/#dlFile#">
	<cflocation url="download_agree.cfm?cnt=#getBasic.recordcount#&downloadFile=#downloadFile#" addtoken="false">
	</cfoutput>
</cfif>

	<!------------------------------------- end download ----------------------------------->
<cfif #variables.Action# is "labels">

<cfset dlPath = "#Application.DownloadPath#">
<cfset dlFile = "#session.DownloadFileName#">
	<cfset header = "CatalogNumber#chr(9)#ScientificName#chr(9)#AfNumber#chr(9)#LatLong#chr(9)#Geog#chr(9)#VerbatimDate#chr(9)#Sex#chr(9)#Collectors#chr(9)#Parts#chr(9)#FieldNumber#chr(9)#Measurements#chr(9)#Accn#chr(9)#">

<cfset header=#trim(header)#>
	<cfset header = "#header##chr(10)#"><!--- add one and only one line break back onto the end --->
<cffile action="write" file="#dlPath##dlFile#" addnewline="no" output="#header#">

 <cfoutput query="getBasic" group="collection_object_id">
 	<cfset af = "">
	<cfif len(#af#) gt 0>
		<cfset af = "AF #af#">
	</cfif>
	<cfset coordinates = "">
	<cfif len(#verbatimLatitude#) gt 0 AND len(#verbatimLongitude#) gt 0>
		<cfset coordinates = "#verbatimLatitude# / #verbatimLongitude#">
		<cfset coordinates = replace(coordinates,"d","","all")>
		<cfset coordinates = replace(coordinates,"m","'","all")>
		<cfset coordinates = replace(coordinates,"s","''","all")>
	</cfif>
	<cfset geog = "">
		<cfif #state_prov# is "Alaska">
			<cfset geog = "Alaska">
			<cfif len(#island#) gt 0>
				<cfset geog = "#geog#, #island#">
			</cfif>
			<cfif len(#sea#) gt 0>
				<cfif len(#quad#) is 0>
					<cfset geog = "#geog#, #sea#">
				</cfif>
			</cfif>
			<cfif len(#quad#) gt 0>
					<cfif not #geog# contains " Quad">
						<cfset geog = "#geog#, #quad# Quad">
					</cfif>
			</cfif>

			<cfif len(#feature#) gt 0>
				<cfset geog = "#geog#, #feature#">
			</cfif>
      <cfif len(#water_feature#) gt 0>
        <cfset geog = "#geog#, #water_feature#">
      </cfif>
			<cfif len(#spec_locality#) gt 0>
				<cfset geog = "#geog#; #spec_locality#">
			</cfif>
		<cfelse>
		  	<cfif len(#country#) gt 0>
				<cfset geog = "#country#">
			</cfif>
			<cfif len(#sea#) gt 0>
				<cfset geog = "#geog#, #sea#">
			</cfif>
			<cfif len(#state_prov#) gt 0>
				<cfset geog = "#geog#, #state_prov#">
			</cfif>
			<cfif len(#island#) gt 0>
				<cfset geog = "#geog#, #island#">
			</cfif>
			<cfif len(#quad#) gt 0>
				<cfset geog = "#geog#, #quad# Quad">
			</cfif>
			<cfif len(#feature#) gt 0>
				<cfset geog = "#geog#, #feature#">
			</cfif>
      <cfif len(#water_feature#) gt 0>
        <cfset geog = "#geog#, #water_feature#">
      </cfif>
			<cfif len(#spec_locality#) gt 0>
				<cfset geog = "#geog#; #spec_locality#">
			</cfif>
		</cfif>
		<cfset sexcode = "">
		<cfif len(#trim(sex)#) gt 0>
			<cfif #trim(sex)# is "male">
				<cfset sexcode = "M">
			<cfelseif #trim(sex)# is "female">
				<cfset sexcode = "F">
			<cfelse>
				<cfset sexcode = "?">
			</cfif>
		</cfif>
		<cfset FieldNum = "">
		<cfloop list="#OIDlist#" index="val">
			<cfif #val# contains "original field number">
				<cfset FieldNum = "#val#">
			</cfif>
		</cfloop>
		<!---
		<cfif len(#sex#) gt 0>
			<cfif #sex# is "male">
				<cfset sexcode = "M">
			<cfelseif #sex# is "female">
				<cfset sexcode = "F">
			<cfelse>
				<cfset sexcode = "?">
			</cfif>
		</cfif>
		--->
		<cfif #collectors# contains ";">
			<Cfset spacePos = find(";",collectors)>
			<cfset thisColl = left(collectors,#SpacePos# - 1)>
			<cfset thisColl = "#thisColl# et al.">
		<cfelse>
			<cfset thisColl = #collectors#>
		</cfif>
		<cfset totlen = "">
		<cfset taillen = "">
		<cfset hf = "">
		<cfset efn = "">
		<cfset weight = "">
		<cfset totlen_val = "">
		<cfset taillen_val = "">
		<cfset hf_val = "">
		<cfset efn_val = "">
		<cfset weight_val = "">
		<cfset totlen_units = "">
		<cfset taillen_units = "">
		<cfset hf_units = "">
		<cfset efn_units = "">
		<cfset weight_units = "">

		<cfloop list="#attList#" index="val">
			<cfset thisName = #val#>
			<cfset thisName = #replace(thisName," ","_","all")#>
			<cfset thisName = #replace(thisName,"-","_","all")#>
			<cfset thisName = #left(thisName,20)#>

			<cfif #val# is "total length">
				<cfset totlen = "#evaluate("getBasic." &  thisName)#">
			</cfif>
			<cfif #val# is "tail length">
				<cfset taillen = "#evaluate("getBasic." &  thisName)#">
			</cfif>
			<cfif #val# is "hind foot with claw">
				<cfset hf = "#evaluate("getBasic." &  thisName)#">
			</cfif>
			<cfif #val# is "ear from notch">
				<cfset efn = "#evaluate("getBasic." &  thisName)#">
			</cfif>
			<cfif #val# is "weight">
				<cfset weight = "#evaluate("getBasic." &  thisName)#">
			</cfif>
		</cfloop>
		<cfif len(#totlen#) gt 0>
			<cfif #trim(totlen)# contains " ">
				<cfset spacePos = find(" ",totlen)>
				<cfset totlen_val = trim(left(totlen,#spacePos#))>
				<cfset totlen_Units = trim(right(totlen,len(totlen) - #spacePos#))>
			</cfif>
		</cfif>
		<cfif len(#taillen#) gt 0>
			<cfif #trim(taillen)# contains " ">
				<cfset spacePos = find(" ",taillen)>
				<cfset taillen_val = trim(left(taillen,#spacePos#))>
				<cfset taillen_Units = trim(right(taillen,len(taillen) - #spacePos#))>
			</cfif>
		</cfif>
		<cfif len(#hf#) gt 0>
			<cfif #trim(hf)# contains " ">
				<cfset spacePos = find(" ",hf)>
				<cfset hf_val = trim(left(hf,#spacePos#))>
				<cfset hf_Units = trim(right(hf,len(hf) - #spacePos#))>
			</cfif>
		</cfif>
		<cfif len(#efn#) gt 0>
			<cfif trim(#efn#) contains " ">
				<cfset spacePos = find(" ",efn)>
				<cfset efn_val = trim(left(efn,#spacePos#))>
				<cfset efn_Units = trim(right(efn,len(efn) - #spacePos#))>
			</cfif>
		</cfif>
		<cfif len(#weight#) gt 0>
			<cfif trim(#weight#) contains " ">
				<cfset spacePos = find(" ",weight)>
				<cfset weight_val = trim(left(weight,#spacePos#))>
				<cfset weight_Units = trim(right(weight,len(weight) - #spacePos#))>
			</cfif>
		</cfif>

			<cfif len(#totlen#) gt 0>
				<cfif #totlen_Units# is "mm">
					<cfset meas = "#totlen_val#-">
				<cfelse>
					<cfset meas = "#totlen_val# #totlen_units#-">
				</cfif>
			<cfelse>
				<cfset meas="X-">
			</cfif>

			<cfif len(#taillen#) gt 0>
				<cfif #taillen_Units# is "mm">
					<cfset meas = "#meas##taillen_val#-">
				<cfelse>
					<cfset meas = "#meas##taillen_val# #taillen_Units#-">
				</cfif>
			<cfelse>
				<cfset meas="#meas#X-">
			</cfif>

			<cfif len(#hf#) gt 0>
				<cfif #hf_Units# is "mm">
					<cfset meas = "#meas##hf_val#-">
				<cfelse>
					<cfset meas = "#meas##hf_val# #hf_Units#-">
				</cfif>
			<cfelse>
				<cfset meas="#meas#X-">
			</cfif>

			<cfif len(#efn#) gt 0>
				<cfif #efn_Units# is "mm">
					<cfset meas = "#meas##efn_val#-">
				<cfelse>
					<cfset meas = "#meas##efn_val# #efn_Units#=">
				</cfif>
			<cfelse>
				<cfset meas="#meas#X=">
			</cfif>

			<cfif len(#weight#) gt 0>
				<cfif #weight_Units# is "g">
					<cfset meas = "#meas##weight_val#">
				<cfelse>
					<cfset meas = "#meas##weight_val# #weight_Units#">
				</cfif>
			<cfelse>
				<cfset meas="#meas#X">
			</cfif>
 	<cfset oneLine = "#cat_num##chr(9)##Scientific_Name##chr(9)##af##chr(9)##coordinates##chr(9)##geog##chr(9)##verbatim_date##chr(9)##sexcode##chr(9)##thisColl##chr(9)##parts##chr(9)##FieldNum##chr(9)##meas##chr(9)##Accession#">

	<cfset oneLine = trim(#oneLine#)>
	<cffile action="append" file="#dlPath##dlFile#" addnewline="yes" output="#oneLine#">
	</cfoutput>
	<cfoutput>
	<cfset downloadFile = "/download/#dlFile#">
	<cflocation url="download_agree.cfm?cnt=#getBasic.recordcount#&downloadFile=#downloadFile#" addtoken="false">
	</cfoutput>
</cfif>
<cfinclude template="/includes/_footer.cfm">
