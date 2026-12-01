<cfinclude template="/includes/_frameHeader.cfm">
<cfif not isDefined("action") OR action="nothing"><cfset action="entryPoint"></cfif>
<div style="width:900px; padding: 1em; margin:0;">
	<cfif #action# is "entryPoint">
		<cfoutput>
			<cfset showLocality=1>
			<cfset showEvent=1>
			<form name="findCollEvent" method="post" action="findCollEvent.cfm">
				<input type="hidden" name="action" value="findem">
				<input type="hidden" name="dispField" value="#dispField#">
				<input type="hidden" name="formName" value="#formName#">
				<input type="hidden" name="collIdFld" value="#collIdFld#">
			 	<cfinclude template="/includes/frmFindLocation_guts.cfm">
			</form>
		</cfoutput>
	</cfif>
	<!----------------------------------------------------------------------->
	<cfif #action# is "findem">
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
				<cfset i = 1>
				<cfloop query="localityResults">
					<cfif i MOD 2><cfset rclass="class='evenRow'"><cfelse><cfset rclass="class='oddRow'"></cfif>
					<tr #rowClass#>
						<td rowspan="3">
							<font size="-2">
								#higher_geog#
								(<a href="/localities/viewHigherGeography.cfm?geog_auth_rec_id=#geog_auth_rec_id#" target="_blank">#geog_auth_rec_id#</a>)
							</font>
						</td>
						<td rowspan="3">
							<font size="-2">
								#spec_locality#
								(<a href="/localities/viewLocality.cfm?locality_id=#locality_id#" target="_blank">#locality_id#</a>)
							</font>
						</td>
						<td rowspan="3">
							<form name="coll#i#" method="post" action="">
								<input type="hidden" name="formName" value="#formName#">
								<input type="hidden" name="collIdFld" value="#collIdFld#">
								<input type="hidden" name="dispField" value="#dispField#">
								<input type="hidden" name="action" value="updateCollEvent">
								<table>
									<tr>
										<td>
											<input type="button"
												value="Select"
												class="savBtn"
												onmouseover="this.className='savBtn btnhov'"
												onmouseout="this.className='savBtn'"
												onclick="javascript: opener.document.#formName#.#collIdFld#.value='#collecting_event_id#';
													opener.document.#formName#.#dispField#.value='#URLEncodedFormat(verbatim_locality)#';
													self.close();">
										</td>
									</tr>
								</table>
							</form>
						</td>
						<td>#verbatim_locality#</td>
						<cfif (verbatim_date is began_date) AND (verbatim_date is ended_date)>
							<cfset thisDate = began_date>
						<cfelseif (
								(verbatim_date is not began_date) OR
					 			(verbatim_date is not ended_date)
							)
							AND
							began_date is ended_date>
							<cfset thisDate = "#verbatim_date# (#began_date#)">
						<cfelse>
							<cfset thisDate = "#verbatim_date# (#began_date# - #ended_date#)">
						</cfif>
						<td>#thisDate#</td>
					</tr>
					<tr #rclass#>
						<td>
							#feature#
						</td>
						<td>
							#island#
						</td>
					</tr>
					<tr #rowClass#>
						<td colspan="2">
							<font size="-1">
								#LatitudeString# / #LongitudeString# &plusmn; #max_error_distance# #max_error_units# <em><strong>Ref:</strong></em> #lat_long_ref_source#
							</font>
						</td>
					</tr>
					<cfset i=#i#+1>
				</cfloop>
			</table>
		</cfoutput>
	</cfif>
</div>
