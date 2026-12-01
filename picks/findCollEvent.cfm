<cfinclude template="/includes/_frameHeader.cfm">
<cfparam name="url.collIdFld" default="">
<cfparam name="form.collIdFld" default="">
<cfparam name="url.dispField" default="">
<cfparam name="form.dispField" default="">
<cfparam name="url.formName" default="">
<cfparam name="form.formName" default="">
<cfparam name="form.action" default="">
<cfset variables.action = "entryPoint">
<cfif form.action EQ "findem">
	<cfset variables.action = "findem">
</cfif>
<!--- the opener's form and fields the pick fills in; only names, as they are written into script --->
<cfset variables.formName = form.formName>
<cfif len(variables.formName) EQ 0><cfset variables.formName = url.formName></cfif>
<cfset variables.collIdFld = form.collIdFld>
<cfif len(variables.collIdFld) EQ 0><cfset variables.collIdFld = url.collIdFld></cfif>
<cfset variables.dispField = form.dispField>
<cfif len(variables.dispField) EQ 0><cfset variables.dispField = url.dispField></cfif>
<cfloop list="formName,collIdFld,dispField" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfabort>
	</cfif>
</cfloop>
<cfoutput>
	<script>
		/** Fill in the opener's collecting event fields with the picked collecting event and close this window.
		 * @param collectingEventId the collecting_event_id of the picked collecting event.
		 * @param verbatimLocality the verbatim locality to show in the opener.
		 */
		function pickCollEvent(collectingEventId, verbatimLocality) {
			var form = opener.document.forms['#encodeForJavaScript(variables.formName)#'];
			form.elements['#encodeForJavaScript(variables.collIdFld)#'].value = collectingEventId;
			form.elements['#encodeForJavaScript(variables.dispField)#'].value = verbatimLocality;
			self.close();
		}
	</script>
</cfoutput>
<div style="width:900px; padding: 1em; margin:0;">
	<cfif variables.action EQ "entryPoint">
		<cfoutput>
			<cfset showLocality=1>
			<cfset showEvent=1>
			<form name="findCollEvent" method="post" action="findCollEvent.cfm">
				<input type="hidden" name="action" value="findem">
				<input type="hidden" name="dispField" value="#encodeForHtmlAttribute(variables.dispField)#">
				<input type="hidden" name="formName" value="#encodeForHtmlAttribute(variables.formName)#">
				<input type="hidden" name="collIdFld" value="#encodeForHtmlAttribute(variables.collIdFld)#">
			 	<cfinclude template="/includes/frmFindLocation_guts.cfm">
			</form>
		</cfoutput>
	</cfif>
	<!----------------------------------------------------------------------->
	<cfif variables.action EQ "findem">
		<cfoutput>
			<cf_findLocality>
		
			<table border>
				<tr>
					<tr>
						<td rowspan="3"> <b>Geog</b></td>
						<td rowspan="3"><b>Locality</b></td>
						<td rowspan="3">&nbsp;</td>
						<td><b>Verb. Loc.</b></td>
						<td><strong>Coll Date</strong></td>
					</tr>
				<tr>
					<td>
						<strong>Feature</strong>
					</td>
					<td>
						<strong>Island</strong>
					</td>
				</tr>
				<tr>
					<td colspan="2">
						<strong>Coordinates</strong>
					</td>
				</tr>
				<cfloop query="localityResults">
					<cfif localityResults.currentRow MOD 2><cfset rclass="class='evenRow'"><cfelse><cfset rclass="class='oddRow'"></cfif>
					<tr #rclass#>
						<td rowspan="3">
							<font size="-2">
								#encodeForHtml(localityResults.higher_geog)#
								(<a href="/localities/viewHigherGeography.cfm?geog_auth_rec_id=#encodeForUrl(localityResults.geog_auth_rec_id)#" target="_blank">#encodeForHtml(localityResults.geog_auth_rec_id)#</a>)
							</font>
						</td>
						<td rowspan="3">
							<font size="-2">
								#encodeForHtml(localityResults.spec_locality)#
								(<a href="/localities/viewLocality.cfm?locality_id=#encodeForUrl(localityResults.locality_id)#" target="_blank">#encodeForHtml(localityResults.locality_id)#</a>)
							</font>
						</td>
						<td rowspan="3">
							<input type="button"
								value="Select"
								class="savBtn"
								onmouseover="this.className='savBtn btnhov'"
								onmouseout="this.className='savBtn'"
								onclick="pickCollEvent('#encodeForJavaScript(localityResults.collecting_event_id)#', '#encodeForJavaScript(localityResults.verbatim_locality)#');">
						</td>
						<td>#encodeForHtml(localityResults.verbatim_locality)#</td>
						<cfif (localityResults.verbatim_date is localityResults.began_date) AND (localityResults.verbatim_date is localityResults.ended_date)>
							<cfset thisDate = localityResults.began_date>
						<cfelseif (
								(localityResults.verbatim_date is not localityResults.began_date) OR
								(localityResults.verbatim_date is not localityResults.ended_date)
							)
							AND
							localityResults.began_date is localityResults.ended_date>
							<cfset thisDate = "#localityResults.verbatim_date# (#localityResults.began_date#)">
						<cfelse>
							<cfset thisDate = "#localityResults.verbatim_date# (#localityResults.began_date# - #localityResults.ended_date#)">
						</cfif>
						<td>#encodeForHtml(thisDate)#</td>
					</tr>
					<tr #rclass#>
						<td>
							#encodeForHtml(localityResults.feature)#
						</td>
						<td>
							#encodeForHtml(localityResults.island)#
						</td>
					</tr>
					<tr #rclass#>
						<td colspan="2">
							<font size="-1">
								#encodeForHtml(localityResults.LatitudeString)# / #encodeForHtml(localityResults.LongitudeString)# &plusmn; #encodeForHtml(localityResults.max_error_distance)# #encodeForHtml(localityResults.max_error_units)# <em><strong>Ref:</strong></em> #encodeForHtml(localityResults.lat_long_ref_source)#
							</font>
						</td>
					</tr>
				</cfloop>
			</table>
		</cfoutput>
	</cfif>
</div>
