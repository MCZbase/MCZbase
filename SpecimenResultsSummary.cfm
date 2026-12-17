<cfinclude template = "/includes/_header.cfm">
<!--- Parameters this page reads from the request, put in the variables scope explicitly
	rather than resolved implicitly across the url and form scopes, which is deprecated.
	A name that was not supplied is omitted, so the defaults below still apply. --->
<cfset REQUEST_PARAMETERS = "groupBy,newQuery,newSearch,oidOper,sciNameOper">
<cfset structAppend(variables,requestScopeValues(REQUEST_PARAMETERS),true)>
<!--- Defaults for names the request omits. --->
<cfparam name="variables.downloadFile" default="">
<cfparam name="variables.order_by" default="">
<!--- searchParams holds markup for hidden fields, so it is only ever built on this page, never
	taken from the request. --->
<cfset variables.searchParams = "">
<cfparam name="variables.groupBy" default="">
<cfparam name="variables.newQuery" default="1">
<cfparam name="variables.newSearch" default="0">
<cfparam name="variables.sciNameOper" default="LIKE">
<cfparam name="variables.oidOper" default="LIKE">
<cfparam name="variables.mapurl" default="null">
     <div style="width: 70em;margin: 0 auto; padding: 2em 0 3em 0;">
<cfset title="Specimen Results">


<!--- set up the basic SQL, tack qualifiers on below ><cfset thisUserCols = "#thisUserCols#,attribute_detail">--->


<!--- The progress bar --->
<cfif #variables.newQuery# is 1>
 <cfset basSelect = "SELECT COUNT(distinct(flatTableName.collection_object_id)) CountOfCatalogedItem">
 <cfset basJoin = "INNER JOIN cataloged_item ON (flatTableName.collection_object_id = cataloged_item.collection_object_id)">
 <cfset basFrom = " FROM #session.flatTableName# flatTableName">
<cfset basGroup = "">
<cfif listfindnocase(variables.groupBy,"scientific_name") GT 0>
	 <cfset basSelect = "#basSelect#,flatTableName.scientific_name">
	 <cfset basGroup = "#basGroup#,flatTableName.scientific_name">
</cfif>

<cfif listfindnocase(variables.groupBy,"continent_ocean") GT 0>
	 <cfset basSelect = "#basSelect#,flatTableName.continent_ocean">
	 <cfset basGroup = "#basGroup#,flatTableName.continent_ocean">
</cfif>
<cfif listfindnocase(variables.groupBy,"country") GT 0>
	 <cfset basSelect = "#basSelect#,flatTableName.country">
	 <cfset basGroup = "#basGroup#,flatTableName.country">
</cfif>
<cfif listfindnocase(variables.groupBy,"state_prov") GT 0>
	 <cfset basSelect = "#basSelect#,flatTableName.state_prov">
	 <cfset basGroup = "#basGroup#,flatTableName.state_prov">
</cfif>
<cfif listfindnocase(variables.groupBy,"county") GT 0>
	 <cfset basSelect = "#basSelect#,flatTableName.county">
	 <cfset basGroup = "#basGroup#,flatTableName.county">
</cfif>
<cfif listfindnocase(variables.groupBy,"quad") GT 0>
	 <cfset basSelect = "#basSelect#,flatTableName.quad">
	 <cfset basGroup = "#basGroup#,flatTableName.quad">
</cfif>
<cfif listfindnocase(variables.groupBy,"feature") GT 0>
	 <cfset basSelect = "#basSelect#,flatTableName.feature">
	 <cfset basGroup = "#basGroup#,flatTableName.feature">
</cfif>
<cfif listfindnocase(variables.groupBy,"water_feature") GT 0>
	 <cfset basSelect = "#basSelect#,flatTableName.water_feature">
	 <cfset basGroup = "#basGroup#,flatTableName.water_feature">
</cfif>
<cfif listfindnocase(variables.groupBy,"island_group") GT 0>
	 <cfset basSelect = "#basSelect#,flatTableName.island_group">
	 <cfset basGroup = "#basGroup#,flatTableName.island_group">
</cfif>
<cfif listfindnocase(variables.groupBy,"island") GT 0>
	 <cfset basSelect = "#basSelect#,flatTableName.island">
	 <cfset basGroup = "#basGroup#,flatTableName.island">
</cfif>
<cfif listfindnocase(variables.groupBy,"sea") GT 0>
	 <cfset basSelect = "#basSelect#,flatTableName.sea">
	 <cfset basGroup = "#basGroup#,flatTableName.sea">
</cfif>
<cfif listfindnocase(variables.groupBy,"spec_locality") GT 0>
	 <cfset basSelect = "#basSelect#,flatTableName.spec_locality">
	 <cfset basGroup = "#basGroup#,flatTableName.spec_locality">
</cfif>
<cfif listfindnocase(variables.groupBy,"yr") GT 0>
	 <cfset basSelect = "#basSelect#,to_char(flatTableName.began_date,'yyyy') yr">
	 <cfset basGroup = "#basGroup#,to_char(flatTableName.began_date,'yyyy')">
</cfif>
<cfif len(basGroup) GT 0>
	<cfset basGroup = "GROUP BY #right(basGroup,len(basGroup)-1)#">
</cfif>



<!--------------------------------------------------------------->
	<cfset basWhere = " where 1=1 ">

	<cfset variables.mapurl="">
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

	<!--- wrap everything up in a string --->

		<cfset SqlString = "#basSelect# #basFrom# #basJoin# #basWhere# #whereClausesToSql(variables.whereClauses)# #basGroup#">

		<!-----

		<cfoutput>
	#preserveSingleQuotes(SqlString)#	</cfoutput>
	<cfflush>

		----->



	<!---
		get search parameters
		There is soem goofy stuff that applies to thei form ONLY -
		be careful pasting this code!!
		-- REMOVE SCIENTIFIC NAME
		-- REMOVE sciNameOper
	---->

	<cfset variables.searchParams = "">
	<cfoutput>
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
					and #key# is not "STARTROW"
					and #key# is not "sciNameOper"
					and #key# is not "scientific_name">
					<cfif len(#variables.searchParams#) is 0>
						<cfset variables.searchParams='<input type="hidden" name="#encodeForHtml(key)#" value="#encodeForHtml(form[key])#">'>
					<cfelse>
						<cfset variables.searchParams='#variables.searchParams#<input type="hidden" name="#encodeForHtml(key)#" value="#encodeForHtml(form[key])#">'>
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
					and #key# is not "sciNameOper"
					and #key# is not "scientific_name">
					<cfif len(#variables.searchParams#) is 0>
						<cfset variables.searchParams='<input type="hidden" name="#encodeForHtml(key)#" value="#encodeForHtml(url[key])#">'>
					<cfelse>
						<cfset variables.searchParams='#variables.searchParams#<input type="hidden" name="#encodeForHtml(key)#" value="#encodeForHtml(url[key])#">'>
					</cfif>
				</cfif>
		  </cfif>
		</cfloop>

		<cfset variables.searchParams = #replace(variables.searchParams,"'","","all")#>
	</cfoutput>


<cfset getData = queryExecute(SqlString,variables.sqlParams,{
	datasource = "user_login",
	username = session.dbuser,
	password = decrypt(session.epw,cookie.cfid)
})>
	<cfif getData.recordcount is 0>
	<CFSETTING ENABLECFOUTPUTONLY=0>
			<cfoutput>

		<font color="##FF0000" size="+2">Your search returned no results.</font>
		<p>Some possibilities include:</p>
		<ul>
			<li>
				If you searched by taxonomy, please consult the <a href="/Taxa.cfm" class="novisit">MCZbase Taxonomy</a>.			</li>
			<li>
				Try broadening your search criteria. Try the next-higher geographic element, remove criteria, etc.			</li>
			<li>
				Use dropdowns or partial word matches instead of text strings, which may be entered in unexpected ways. "Doe" is a good choice for a collector if "John P. Doe" didn't match anything.			</li>
			<li>
				Read the documentation for individual search fields (click the title of the field to see documentation). Arctos fields may not be what you expect them to be.			</li>
		</ul>
		</cfoutput>

		<cfabort>

	</cfif>

	<cfset variables.newQuery=0>
<cfset variables.newSearch = 1>
</cfif>
<!--- getBasic interpolates order_by into its order by clause.  The request's order_by is discarded
	here and the list rebuilt only from the fixed column names below, chosen by matching groupBy, so
	nothing from the request reaches it.  getBasic is a query of queries on SpecRes, not the database. --->
<cfset variables.order_by = "">
<cfif listfindnocase(variables.groupBy,"continent_ocean") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "continent_ocean">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,continent_ocean">
	 </cfif>
</cfif>
<cfif listfindnocase(variables.groupBy,"country") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "country">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,country">
	 </cfif>
</cfif>
<cfif listfindnocase(variables.groupBy,"state_prov") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "state_prov">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,state_prov">
	 </cfif>
</cfif>
<cfif listfindnocase(variables.groupBy,"county") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "county">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,county">
	 </cfif>
</cfif>
<cfif listfindnocase(variables.groupBy,"quad") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "quad">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,quad">
	 </cfif>
</cfif>
<cfif listfindnocase(variables.groupBy,"feature") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "feature">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,feature">
	 </cfif>
</cfif>
<cfif listfindnocase(variables.groupBy,"water_feature") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "water_feature">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,water_feature">
	 </cfif>
</cfif>
<cfif listfindnocase(variables.groupBy,"island") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "island">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,island">
	 </cfif>
</cfif>
<cfif listfindnocase(variables.groupBy,"island_group") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "island_group">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,island_group">
	 </cfif>
</cfif>
<cfif listfindnocase(variables.groupBy,"sea") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "sea">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,sea">
	 </cfif>
</cfif>
<cfif listfindnocase(variables.groupBy,"spec_locality") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "spec_locality">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,spec_locality">
	 </cfif>
</cfif>

<cfif listfindnocase(variables.groupBy,"yr") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "yr">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,yr">
	 </cfif>
</cfif>

<cfif listfindnocase(variables.groupBy,"scientific_name") GT 0>
	 <cfif len(#variables.order_by#) is 0>
		<cfset variables.order_by = "scientific_name">
	 <cfelse>
		<cfset variables.order_by = "#variables.order_by#,scientific_name">
	 </cfif>
</cfif>


<cfset variables.cfidAndToken = REReplace("#cookie.cfid##session.reencodedToken#", "[^A-Za-z0-9_]", "", "all")><!--- names in-memory queries; cookie.cfid comes from the browser --->
<cfif variables.newSearch is 1>
	<cfquery name="SpecRes#variables.cfidAndToken#" dbtype="query" cachedwithin="#createtimespan(0,0,0,0)#">
		select * from getData
	</cfquery>
</cfif>
<cfquery name="SpecRes#variables.cfidAndToken#" dbtype="query" cachedwithin="#createtimespan(0,0,60,0)#">
	select * from getData
</cfquery>


<cfoutput>
<cfquery name="getBasic" dbtype="query">
	select * from SpecRes#variables.cfidAndToken#
	<cfif len(variables.order_by) GT 0>
		order by #variables.order_by#
	</cfif>
</cfquery>

<cfquery name="s" dbtype="query">
	select sum(COUNTOFCATALOGEDITEM) c from getBasic
</cfquery>
    <h3>Returned #s.c# specimens in #getBasic.recordcount# rows.</h3>
</cfoutput>

<cfquery name="cnt" dbtype="query">
	select CountOfCatalogedItem from getBasic
</cfquery>

<table border="1">
<tr>




	<!---- always on --->

	<td nowrap><strong>Count</strong>	</td>

	<cfif listfindnocase(variables.groupBy,"scientific_name") GT 0>
		<td nowrap><strong>Scientific Name</strong></td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"continent_ocean") GT 0>
		<td nowrap><strong>Continent</strong></td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"yr") GT 0>
		<td nowrap><strong>Year</strong></td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"country") GT 0>
		<td nowrap><strong>Country</strong></td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"state_prov") GT 0>
		<td nowrap><strong>State</strong></td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"county") GT 0>
		<td nowrap><strong>County</strong></td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"quad") GT 0>
		<td nowrap><strong>Map Name</strong></td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"feature") GT 0>
		<td nowrap><strong>Land Feature</strong></td>
	</cfif>
  <cfif listfindnocase(variables.groupBy,"water_feature") GT 0>
    <td nowrap><strong>Water Feature</strong></td>
  </cfif>
	<cfif listfindnocase(variables.groupBy,"island_group") GT 0>
		<td nowrap><strong>Island Group</strong></td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"island") GT 0>
		<td nowrap><strong>Island</strong></td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"sea") GT 0>
		<td nowrap><strong>Sea</strong></td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"spec_locality") GT 0>
		<td nowrap><strong>Specific Locality</strong></td>
	</cfif>
	<cfset i=1>
<cfoutput query="getBasic">
    <tr	#iif(i MOD 2,DE("class='evenRow'"),DE("class='oddRow'"))#	>
	 <form name="theseSpecs#i#" method="post" action="/SpecimenResults.cfm">
	 #variables.searchparams#
		<cfif listfindnocase(variables.groupBy,"scientific_name") GT 0>
			<input type="hidden" name="Scientific_Name" value="#encodeForHtml(getBasic.Scientific_Name)#">
			<input type="hidden" name="sciNameOper" value="=">
		</cfif>

		<cfif listfindnocase(variables.groupBy,"yr") GT 0 and variables.searchparams does not contain 'name="yr"'>
			<cfif len(#yr#) gt 0>
				<input type="hidden" name="yr" value="#encodeForHtml(getBasic.yr)#">
			<cfelse>
				<input type="hidden" name="yr" value="NULL">
			</cfif>
		</cfif>
		<cfif listfindnocase(variables.groupBy,"continent_ocean") GT 0 and variables.searchparams does not contain 'name="continent_ocean"'>
			<cfif len(#continent_ocean#) gt 0>
				<input type="hidden" name="continent_ocean" value="#encodeForHtml(getBasic.continent_ocean)#">
			<cfelse>
				<input type="hidden" name="continent_ocean" value="NULL">
			</cfif>
		</cfif>
		<cfif listfindnocase(variables.groupBy,"country") GT 0 and variables.searchparams does not contain 'name="country"'>
			<cfif len(#country#) gt 0>
				<input type="hidden" name="country" value="#encodeForHtml(getBasic.country)#">
			<cfelse>
				<input type="hidden" name="country" value="NULL">
			</cfif>
		</cfif>
		<cfif listfindnocase(variables.groupBy,"state_prov") GT 0 and variables.searchparams does not contain 'name="state_prov"'>
			<cfif len(#state_prov#) gt 0>
				<input type="hidden" name="state_prov" value="#encodeForHtml(getBasic.state_prov)#">
			<cfelse>
				<input type="hidden" name="state_prov" value="NULL">
			</cfif>
		</cfif>
		<cfif listfindnocase(variables.groupBy,"county") GT 0 and variables.searchparams does not contain 'name="county"'>
			<cfif len(#county#) gt 0>
				<input type="hidden" name="county" value="#encodeForHtml(getBasic.county)#">
			<cfelse>
				<input type="hidden" name="county" value="NULL">
			</cfif>
		</cfif>
		<cfif listfindnocase(variables.groupBy,"quad") GT 0 and variables.searchparams does not contain 'name="quad"'>
			<cfif len(#quad#) gt 0>
				<input type="hidden" name="quad" value="#encodeForHtml(getBasic.quad)#">
			<cfelse>
				<input type="hidden" name="quad" value="NULL">
			</cfif>
		</cfif>
		<cfif listfindnocase(variables.groupBy,"feature") GT 0 and variables.searchparams does not contain 'name="feature"'>
			<cfif len(#feature#) gt 0>
				<input type="hidden" name="feature" value="#encodeForHtml(getBasic.feature)#">
			<cfelse>
				<input type="hidden" name="feature" value="NULL">
			</cfif>
		</cfif>
    <cfif listfindnocase(variables.groupBy,"water_feature") GT 0 and variables.searchparams does not contain 'name="water_feature"'>
      <cfif len(#water_feature#) gt 0>
        <input type="hidden" name="water_feature" value="#encodeForHtml(getBasic.water_feature)#">
      <cfelse>
        <input type="hidden" name="water_feature" value="NULL">
      </cfif>
    </cfif>
		<cfif listfindnocase(variables.groupBy,"island_group") GT 0 and variables.searchparams does not contain 'name="island_group"'>
			<cfif len(#island_group#) gt 0>
				<input type="hidden" name="island_group" value="#encodeForHtml(getBasic.island_group)#">
			<cfelse>
				<input type="hidden" name="island_group" value="NULL">
			</cfif>
		</cfif>
		<cfif listfindnocase(variables.groupBy,"island") GT 0 and variables.searchparams does not contain 'name="island"'>
			<cfif len(#island#) gt 0>
				<input type="hidden" name="island" value="#encodeForHtml(getBasic.island)#">
			<cfelse>
				<input type="hidden" name="island" value="NULL">
			</cfif>
		</cfif>
		<cfif listfindnocase(variables.groupBy,"sea") GT 0 and variables.searchparams does not contain 'name="sea"'>
			<cfif len(#sea#) gt 0>
				<input type="hidden" name="sea" value="#encodeForHtml(getBasic.sea)#">
			<cfelse>
				<input type="hidden" name="sea" value="NULL">
			</cfif>
		</cfif>
		<cfif listfindnocase(variables.groupBy,"spec_locality") GT 0 and variables.searchparams does not contain 'name="spec_locality"'>
			<cfif len(#spec_locality#) gt 0>
				<input type="hidden" name="spec_locality" value="#encodeForHtml(getBasic.spec_locality)#">
			<cfelse>
				<input type="hidden" name="spec_locality" value="NULL">
			</cfif>
		</cfif>
	  </form>
      <td nowrap>
	   <a href="javascript:void(0);"
	   	onClick="theseSpecs#i#.submit();"
		onMouseOver="self.status='Go to SpecimenRecords'"
		onMouseOut="self.status=''">
	 <div class="linkButton"
			onmouseover="this.className='linkButton btnhov'"
			onmouseout="this.className='linkButton'"
			>#countOfCatalogedItem#</div></a>	 </td>

	<cfif listfindnocase(variables.groupBy,"scientific_name") GT 0>
		<td nowrap><i>#encodeForHtml(getBasic.Scientific_Name)#</i></td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"continent_ocean") GT 0>
		<td nowrap>#encodeForHtml(getBasic.continent_ocean)#&nbsp;</td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"yr") GT 0>
		<td nowrap>#encodeForHtml(getBasic.yr)#&nbsp;</td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"country") GT 0>
		<td nowrap>#encodeForHtml(getBasic.country)#&nbsp;</td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"state_prov") GT 0>
		<td nowrap>#encodeForHtml(getBasic.state_prov)#&nbsp;</td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"county") GT 0>
		<td nowrap>#encodeForHtml(getBasic.county)#&nbsp;</td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"quad") GT 0>
		<td nowrap>#encodeForHtml(getBasic.quad)#&nbsp;</td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"feature") GT 0>
		<td nowrap>#encodeForHtml(getBasic.feature)#&nbsp;</td>
	</cfif>
  <cfif listfindnocase(variables.groupBy,"water_feature") GT 0>
    <td nowrap>#encodeForHtml(getBasic.water_feature)#&nbsp;</td>
  </cfif>
	<cfif listfindnocase(variables.groupBy,"island_group") GT 0>
		<td nowrap>#encodeForHtml(getBasic.island_group)#&nbsp;</td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"island") GT 0>
		<td nowrap>#encodeForHtml(getBasic.island)#&nbsp;</td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"sea") GT 0>
		<td nowrap>#encodeForHtml(getBasic.sea)#&nbsp;</td>
	</cfif>
	<cfif listfindnocase(variables.groupBy,"spec_locality") GT 0>
		<td nowrap>#encodeForHtml(getBasic.spec_locality)#&nbsp;</td>
	</cfif>
  </tr>
  <cfset i=#I#+1>
  </cfoutput>
</table>

<!------------------------------- download --------------------------------->


<cfset dlPath = "#Application.SpecimenDownloadPath#">
<cfset dlFile = "#session.DownloadFileName#">
 <cfset header ="Count">
	<cfif listfindnocase(variables.groupBy,"scientific_name") GT 0>
		<cfset header = "#header##chr(9)#Scientific_Name">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"continent_ocean") GT 0>
		 <cfset header = "#header##chr(9)#continent_ocean">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"country") GT 0>
		<cfset header = "#header##chr(9)#country">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"state_prov") GT 0>
		<cfset header = "#header##chr(9)#state_prov">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"county") GT 0>
		<cfset header = "#header##chr(9)#county">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"quad") GT 0>
		<cfset header = "#header##chr(9)#quad">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"feature") GT 0>
		<cfset header = "#header##chr(9)#feature">
	</cfif>
  <cfif listfindnocase(variables.groupBy,"water_feature") GT 0>
    <cfset header = "#header##chr(9)#water_feature">
  </cfif>
	<cfif listfindnocase(variables.groupBy,"island_group") GT 0>
		<cfset header = "#header##chr(9)#island_group">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"island") GT 0>
		<cfset header = "#header##chr(9)#island">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"sea") GT 0>
		<cfset header = "#header##chr(9)#sea">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"spec_locality") GT 0>
		<cfset header = "#header##chr(9)#spec_locality">
	</cfif>

<cfset header=#trim(header)#>
	<cfset header = "#header##chr(10)#"><!--- add one and only one line break back onto the end --->
<cffile action="write" file="#dlPath##dlFile#" addnewline="no" output="#header#">


<cfoutput query="getBasic">
 	 <cfset oneLine ="#countOfCatalogedItem#">
	<cfif listfindnocase(variables.groupBy,"scientific_name") GT 0>
		<cfset oneLine = "#oneLine##chr(9)##Scientific_Name#">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"continent_ocean") GT 0>
		 <cfset oneLine = "#oneLine##chr(9)##continent_ocean#">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"country") GT 0>
		<cfset oneLine = "#oneLine##chr(9)##country#">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"state_prov") GT 0>
		<cfset oneLine = "#oneLine##chr(9)##state_prov#">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"county") GT 0>
		<cfset oneLine = "#oneLine##chr(9)##county#">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"quad") GT 0>
		<cfset oneLine = "#oneLine##chr(9)##quad#">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"feature") GT 0>
		<cfset oneLine = "#oneLine##chr(9)##feature#">
	</cfif>
  <cfif listfindnocase(variables.groupBy,"water_feature") GT 0>
    <cfset oneLine = "#oneLine##chr(9)##water_feature#">
  </cfif>
	<cfif listfindnocase(variables.groupBy,"island_group") GT 0>
		<cfset oneLine = "#oneLine##chr(9)##island_group#">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"island") GT 0>
		<cfset oneLine = "#oneLine##chr(9)##island#">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"sea") GT 0>
		<cfset oneLine = "#oneLine##chr(9)##sea#">
	</cfif>
	<cfif listfindnocase(variables.groupBy,"spec_locality") GT 0>
		<cfset oneLine = "#oneLine##chr(9)##spec_locality#">
	</cfif>






<cfset oneLine = trim(#oneLine#)>
	<cffile action="append" file="#dlPath##dlFile#" addnewline="yes" output="#oneLine#">
</cfoutput>
	<cfoutput>
		<cfset variables.downloadFile = "/download/#dlFile#">
		<form name="download" method="post" action="/download_agree.cfm">
			<input type="hidden" name="cnt" value="#cnt.recordcount#">
			<input type="hidden" name="downloadFile" value="#encodeForHtml(variables.downloadFile)#">
            <br>
			<input type="submit" value="Download"
			class="lnkBtn"
   			onmouseover="this.className='lnkBtn btnhov'"
			onmouseout="this.className='lnkBtn'">
		</form>
	</cfoutput>
        </div>
<cfinclude template = "includes/_footer.cfm">
