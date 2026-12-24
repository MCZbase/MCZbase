<!--- The search form posts with action srch; links from results and elsewhere give action srch by GET. --->
<cfparam name="url.action" default="">
<cfparam name="form.action" default="">
<cfset variables.action = "nothing">
<cfif len(url.action) GT 0><cfset variables.action = url.action></cfif>
<cfif len(form.action) GT 0><cfset variables.action = form.action></cfif>
<cfset variables.title="Explore Localities">
<cfinclude template="includes/_header.cfm">
<script src="/lib/misc/sorttable.js"></script>
<script>
	function removeDetail(){
		$("#bgDiv").remove();
		$("#customDiv").remove();
	}
	function expandGeog(geogID){
		jQuery.getJSON("/component/functions.cfc",
			{
				method : "getGeogDetails",
				geogID : geogID,
				returnformat : "json",
				queryformat : 'column'
			},
			function (r) {
				if (r.ROWCOUNT){
 					var d='<div align="right" class="infoLink" onclick="removeDetail()">close</div>';
 					d+="Detail for geography <strong>" + r.DATA.HIGHER_GEOG[0] + '</strong>';
 					if(r.DATA.CONTINENT_OCEAN[0]){
 						 d+='<br>Continent or Ocean: <strong>' + r.DATA.CONTINENT_OCEAN[0] + '</strong>';
 					}
 					if(r.DATA.COUNTRY[0]){
 						d+='<br>Country: <strong>' + r.DATA.COUNTRY[0] + '</strong>';
 					}
 					if(r.DATA.STATE_PROV[0]){
 						d+='<br>State or Province: <strong>' + r.DATA.STATE_PROV[0] + '</strong>';
 					}
 					if(r.DATA.COUNTY[0]){
 						d+='<br>County: <strong>' + r.DATA.COUNTY[0] + '</strong>';
 					}
 					if(r.DATA.QUAD[0]){
 						d+='<br>USGS Quad: <strong>' + r.DATA.QUAD[0] + '</strong>';
 					}
 					if(r.DATA.FEATURE[0]){
 						d+='<br>Land Feature: <strong>' + r.DATA.FEATURE[0] + '</strong>';
 					}
					if(r.DATA.WATER_FEATURE[0]){
						d+='<br>Water Feature: <strong>' + r.DATA.WATER_FEATURE[0] + '</strong>';
					}
 					if(r.DATA.ISLAND_GROUP[0]){
 						d+='<br>Island Group: <strong>' + r.DATA.ISLAND_GROUP[0] + '</strong>';
 					}
 					if(r.DATA.ISLAND[0]){
 						d+='<br>Island: <strong>' + r.DATA.ISLAND[0] + '</strong>';
 					}
 					if(r.DATA.SEA[0]){
 						d+='<br>Sea: <strong>' + r.DATA.SEA[0] + '</strong>';
 					}
 					if(r.DATA.SOURCE_AUTHORITY[0]){
 						d+='<br>Source: <strong>' + r.DATA.SOURCE_AUTHORITY[0] + '</strong>';
 					}
					$('<div />').addClass('bgDiv').attr("id","bgDiv").bind("click",removeDetail).appendTo('body').show();
		            $('<div />').html(d).attr("id","customDiv").addClass('infoPop').appendTo('body');
					viewport.init("#customDiv");
					viewport.init("#bgDiv");
				} else {
					alert('An error occurred. \n' + r);
				}
			}
		);
	}

	function expand(variable, value){
		$('<div />').addClass('bgDiv').attr("id","bgDiv").bind("click",removeDetail).appendTo('body').show();
		$('<div />').attr("id","customDiv").addClass('infoPop').appendTo('body');
		var ptl="/includes/forms/locationDetail.cfm?" + variable + "=" + value;
		jQuery("#customDiv").load(ptl,{},function(){
			viewport.init("#customDiv");
			viewport.init("#bgDiv");
		});
	}
</script>
<!---------------------------------------------------------------------------------------------------->
<cfif variables.action is "nothing">
<cfoutput>
	<cfset variables.showLocality=1>
	<cfset variables.showEvent=1>
    <div class="basic_search_box" style="width: 52em;">
	<h2 class="wikilink">Search Places
	<cfif isdefined("session.roles") and listfindnocase(session.roles,"coldfusion_user")>
    <img src="/images/info_i_2.gif" onClick="getMCZDocs('Find Locality')" class="likeLink" alt="[ help ]" style="vertical-align:top;">
    </cfif>
    </h2>
    <form name="getCol" method="post" action="showLocality.cfm" style="margin-top: 0">
		<input type="hidden" name="action" value="srch">
		<cfinclude template="/includes/frmFindLocation_guts.cfm">
    </form>
    </div>
</cfoutput>
</cfif>

<!---------------------------------------------------------------------------------------------------->
<cfif variables.action is "srch">
	<cfoutput>
		<cf_findLocality>

		<cfquery name="localityResults" dbtype="query">
			select
				collecting_event_id,
				higher_geog,
				geog_auth_rec_id,
				spec_locality,
				geolAtts,
				LatitudeString,
				LongitudeString,
				nogeorefbecause,
				locality_id,
				verbatim_locality,
				began_date,
				ended_date,
				verbatim_date,
				collecting_source,
				collecting_method,
  				collcountlocality
			from localityResults
			order by higher_geog, spec_locality
		</cfquery>
		<a href="showLocality.cfm">Search Again</a>
		<table border id="t" class="sortable">
			<tr>
				<th>Geography</th>
				<th>Locality</th>
				<th>Event</th>
			</tr>
			<cfloop query="localityResults">
		        <cfif (localityResults.verbatim_date is localityResults.began_date) AND (localityResults.verbatim_date is localityResults.ended_date)>
					<cfset variables.thisDate = localityResults.began_date>
				<cfelseif (
							(localityResults.verbatim_date is not localityResults.began_date) OR
				 			(localityResults.verbatim_date is not localityResults.ended_date)
						)
						AND
						localityResults.began_date is localityResults.ended_date>
						<cfset variables.thisDate = "#localityResults.verbatim_date# (#localityResults.began_date#)">
				<cfelse>
						<cfset variables.thisDate = "#localityResults.verbatim_date# (#localityResults.began_date# - #localityResults.ended_date#)">
				</cfif>
		        <tr>
					<td>
						[<span class="infoLink" onclick="expand('geog_auth_rec_id', #localityResults.geog_auth_rec_id#)">&nbsp;details&nbsp;</span>]
						[<a class="infoLink" href="/SpecimenResults.cfm?geog_auth_rec_id=#encodeForUrl(localityResults.geog_auth_rec_id)#">&nbsp;specimens&nbsp;</a>]
						<a href="showLocality.cfm?action=srch&geog_auth_rec_id=#encodeForUrl(localityResults.geog_auth_rec_id)#">#encodeForHtml(localityResults.higher_geog)#</a>
					</td>
					<td>
						<cfif len(localityResults.locality_id) gt 0>
							[<span class="infoLink" onclick="expand('locality_id', #localityResults.locality_id#)">&nbsp;details&nbsp;</span>]
							[<a class="infoLink" href="/SpecimenResults.cfm?locality_id=#encodeForUrl(localityResults.locality_id)#">&nbsp;specimens&nbsp;</a>#encodeForHtml(localityResults.collcountlocality)#]
							<cfif len(localityResults.spec_locality) gt 0>
								<a href="showLocality.cfm?action=srch&locality_id=#encodeForUrl(localityResults.locality_id)#">#encodeForHtml(localityResults.spec_locality)#</a>
							<cfelse>
								[null]
							</cfif>
							<cfif len(localityResults.geolAtts) gt 0>[#encodeForHtml(localityResults.geolAtts)#]</cfif>
							<cfif len(localityResults.LatitudeString) gt 0>
								<cfquery name="isMaskCoord" datasource="uam_god">
									select MCZBASE.IS_MASK_LOC_COORD(<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#localityResults.locality_id#">) as mask_loc_coord from dual
								</cfquery>
								<cfif isMaskCoord.mask_loc_coord EQ 0>
									<br>#encodeForHtml(localityResults.LatitudeString)#/#encodeForHtml(localityResults.LongitudeString)#
								<cfelse>
									<br>[coordinates redacted]
								</cfif>
							<cfelse>
								<br>#encodeForHtml(localityResults.nogeorefbecause)#
							</cfif>
						<cfelse>
							[no localities]
						</cfif>
					<td>
						<cfif len(localityResults.collecting_event_id) gt 0>
							<span class="infoLink" onclick="expand('collecting_event_id', #localityResults.collecting_event_id#)">[&nbsp;details&nbsp;]</span>
							<a class="infoLink" href="/SpecimenResults.cfm?collecting_event_id=#encodeForUrl(localityResults.collecting_event_id)#">[&nbsp;specimens&nbsp;]</a>
							<a href="/localities/viewCollectingEvent.cfm?collecting_event_id=#encodeForUrl(localityResults.collecting_event_id)#">
							<cfif len(localityResults.verbatim_locality) gt 0>
								#encodeForHtml(localityResults.verbatim_locality)#
							<cfelse>
								[null]
							</cfif>
							</a>
							<br>#encodeForHtml(variables.thisDate)#; #encodeForHtml(localityResults.collecting_source)#
							<cfif len(localityResults.collecting_method) gt 0>
								(#encodeForHtml(localityResults.collecting_method)#)
							</cfif>
						<cfelse>
							[no events]
						</cfif>
					</td>
				</tr>
			</cfloop>
		</table>
	</cfoutput>
</cfif>
<!---------------------------------------------------------------------------------------------------->
<cfinclude template="includes/_footer.cfm">
