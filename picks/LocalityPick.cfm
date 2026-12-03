<cfinclude template="../includes/_pickHeader.cfm">
<cfset title = "Locality Pick Search">
<cfparam name="url.localityIdFld" default="">
<cfparam name="form.localityIdFld" default="">
<cfparam name="url.speclocFld" default="">
<cfparam name="form.speclocFld" default="">
<cfparam name="url.formName" default="">
<cfparam name="form.formName" default="">
<cfparam name="url.fireEvent" default="">
<cfparam name="form.fireEvent" default="">
<cfparam name="form.action" default="">
<cfset variables.action = "entryPoint">
<cfif form.action EQ "findLocality">
	<cfset variables.action = "findLocality">
</cfif>
<!--- the opener's form and fields the pick fills in; only names, as they are written into script --->
<cfset variables.formName = form.formName>
<cfif len(variables.formName) EQ 0><cfset variables.formName = url.formName></cfif>
<cfset variables.localityIdFld = form.localityIdFld>
<cfif len(variables.localityIdFld) EQ 0><cfset variables.localityIdFld = url.localityIdFld></cfif>
<cfset variables.speclocFld = form.speclocFld>
<cfif len(variables.speclocFld) EQ 0><cfset variables.speclocFld = url.speclocFld></cfif>
<cfset variables.fireEvent = form.fireEvent>
<cfif len(variables.fireEvent) EQ 0><cfset variables.fireEvent = url.fireEvent></cfif>
<cfloop list="formName,localityIdFld,speclocFld" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfinclude template="../includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
</cfloop>
<cfoutput>
	<script>
		/** Fill in the opener's locality fields with the picked locality and close this window.
		 * @param localityId the locality_id of the picked locality.
		 * @param specLocality the specific locality to show in the opener.
		 */
		function pickLocality(localityId, specLocality) {
			var form = opener.document.forms['#encodeForJavaScript(variables.formName)#'];
			form.elements['#encodeForJavaScript(variables.localityIdFld)#'].value = localityId;
			form.elements['#encodeForJavaScript(variables.speclocFld)#'].value = specLocality;
			self.close();
		}
	</script>
</cfoutput>
<cfif variables.action EQ "entryPoint">
	<cfoutput>
		<cfset showLocality=1>
		<form name="getLoc" method="post" action="LocalityPick.cfm">
			<input type="hidden" name="action" value="findLocality">
			<input type="hidden" name="localityIdFld" value="#encodeForHtmlAttribute(variables.localityIdFld)#">
			<input type="hidden" name="speclocFld" value="#encodeForHtmlAttribute(variables.speclocFld)#">
			<input type="hidden" name="formName" value="#encodeForHtmlAttribute(variables.formName)#">
			<input type="hidden" name="fireEvent" value="#encodeForHtmlAttribute(variables.fireEvent)#">
			<cfset showSpecimenCounts = false>
			<cfinclude template="/includes/frmFindLocation_guts.cfm">
		</form>
	</cfoutput>
</cfif>
<!-------------------------------------------------------------------->
<cfif variables.action EQ "findLocality">
	<cfset title = "Select a Locality">
	<cfoutput>
	<cf_findLocality>
	<cfquery name="localityResults" dbtype="query">
		select distinct
			locality_id,geog_auth_rec_id,locality_id,spec_locality,higher_geog,
			locality_remarks,
			LatitudeString,LongitudeString,NoGeorefBecause,
			minimum_elevation,maximum_elevation,orig_elev_units,
			min_depth,max_depth,depth_units,
			coordinateDeterminer,
			determined_date,
			lat_long_ref_source,
			geolAtts,
			sovereign_nation,
			township, township_direction, range, range_direction, plss_section, section_part,
			curated_fg
		from localityResults
	</cfquery>
	<table border>
		<tr>
			<td><b>&nbsp;</b></td>
			<td><b>Spec Locality</b></td>
		</tr>
		<cfloop query="localityResults">
			<tr #iif(currentrow MOD 2,DE("class='evenRow'"),DE("class='oddRow'"))#>
				<td>
					<input type="button" value="Accept" class="lnkBtn"
						onmouseover="this.className='lnkBtn btnhov'" onmouseout="this.className='lnkBtn'"
						onClick="pickLocality('#encodeForJavaScript(localityResults.locality_id)#', '#encodeForJavaScript(localityResults.spec_locality)#');">
					<cfif localityResults.curated_fg EQ 1>*</cfif>
				</td>
				<td>
					<span style="font-size:.7em">#encodeForHtml(localityResults.higher_geog)#</span>
					<br>#encodeForHtml(localityResults.spec_locality)#
					<cfif len(localityResults.geolAtts) gt 0> [#encodeForHtml(localityResults.geolAtts)#] </cfif>
					<br>
					<span style="font-size:.7em">
						<cfif len(localityResults.LatitudeString) gt 0 and len(localityResults.LongitudeString) gt 0>
							#encodeForHtml(localityResults.LatitudeString)# #encodeForHtml(localityResults.LongitudeString)#
							(#encodeForHtml(localityResults.coordinateDeterminer)# on #dateformat(localityResults.determined_date,"yyyy-mm-dd")# ref. #encodeForHtml(localityResults.lat_long_ref_source)#)
						<cfelse>
							#encodeForHtml(localityResults.NoGeorefBecause)#
						</cfif>
					</span>
					<cfif len(localityResults.township) gt 0>
						<br>
						<span style="font-size:.7em">
							PLSS: T#encodeForHtml(localityResults.township)##encodeForHtml(localityResults.township_direction)# R#encodeForHtml(localityResults.range)##encodeForHtml(localityResults.range_direction)# #encodeForHtml(localityResults.section_part)# Sec #encodeForHtml(localityResults.plss_section)#
						</span>
					</cfif>
					<cfif len(localityResults.orig_elev_units) gt 0>
						<br>
						<span style="font-size:.7em">
							Elevation: #encodeForHtml(localityResults.minimum_elevation)#<cfif len(localityResults.maximum_elevation) GT 0 AND localityResults.maximum_elevation NEQ localityResults.minimum_elevation>-#encodeForHtml(localityResults.maximum_elevation)#</cfif> #encodeForHtml(localityResults.orig_elev_units)#
						</span>
					</cfif>
					<cfif len(localityResults.depth_units) gt 0>
						<br>
						<span style="font-size:.7em">
							Depth: #encodeForHtml(localityResults.min_depth)#<cfif len(localityResults.max_depth) GT 0 AND localityResults.max_depth NEQ localityResults.min_depth>-#encodeForHtml(localityResults.max_depth)#</cfif> #encodeForHtml(localityResults.depth_units)#
						</span>
					</cfif>
					<br>
					<span style="font-size:.7em">
						Sovereign Nation: #encodeForHtml(localityResults.sovereign_nation)#
					</span>
					<cfif len(localityResults.locality_remarks) gt 0>
						<br>
						<span style="font-size:.7em">Remarks: #encodeForHtml(localityResults.locality_remarks)#</span>
					</cfif>
				</td>
			</tr>
		</cfloop>
	</table>
	</cfoutput>
</cfif>
<cfinclude template="../includes/_pickFooter.cfm">
