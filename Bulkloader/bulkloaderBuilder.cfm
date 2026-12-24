<cfset pageTitle="Build Bulkloadersheet">
<cfinclude template="/shared/_header.cfm">
<!--- The page is opened with a GET; its template form posts back with action getTemplate. --->
<cfparam name="url.action" default="">
<cfparam name="form.action" default="">
<cfparam name="form.fld" default="">
<cfparam name="form.fileFormat" default="">
<cfparam name="form.guidance" default="">
<cfset variables.action = "nothing">
<cfif len(url.action) GT 0><cfset variables.action = url.action></cfif>
<cfif len(form.action) GT 0><cfset variables.action = form.action></cfif>
<cfif variables.action is "nothing">
	<cfquery name="blt" datasource="uam_god">
		SELECT all_tab_columns.column_name, comments
		FROM all_tab_columns
			left join all_col_comments 
				on all_tab_columns.table_name = all_col_comments.table_name
				and all_tab_columns.column_name = all_col_comments.column_name
				and all_col_comments.owner = 'MCZBASE'
		WHERE all_tab_columns.table_name='BULKLOADER_STAGE' AND all_tab_columns.owner='MCZBASE'
			and all_tab_columns.column_name <> 'STAGING_USER'
		ORDER BY column_id
	</cfquery>
	<cfoutput>
		<cfset variables.everything=valuelist(blt.column_name)>
		<cfset variables.inListItems="">
		<cfset variables.required="COLLECTION_OBJECT_ID,ENTEREDBY,ACCN,CAT_NUM,TAXON_NAME,NATURE_OF_ID,ID_MADE_BY_AGENT,MADE_DATE,VERBATIM_DATE,BEGAN_DATE,ENDED_DATE,HIGHER_GEOG,SPEC_LOCALITY,VERBATIM_LOCALITY,COLLECTION_CDE,INSTITUTION_ACRONYM,COLLECTOR_AGENT_1,COLLECTOR_ROLE_1,PART_NAME_1,PRESERV_METHOD_1,PART_CONDITION_1,PART_LOT_COUNT_1,PART_DISPOSITION_1,COLLECTING_METHOD,COLLECTING_SOURCE">
		<cfset variables.inListItems=listappend(variables.inListItems,variables.required)>
		<cfset variables.basicCoords="ORIG_LAT_LONG_UNITS, DATUM,LAT_LONG_REF_SOURCE,MAX_ERROR_DISTANCE,MAX_ERROR_UNITS,GEOREFMETHOD,DETERMINED_BY_AGENT,DETERMINED_DATE,LAT_LONG_REMARKS,VERIFICATIONSTATUS,GPSACCURACY,EXTENT,DATUM">
		<cfset variables.inListItems=listappend(variables.inListItems,variables.basicCoords)>
		<cfset variables.dms="LATDEG,LATMIN,LATSEC,LATDIR,LONGDEG,LONGMIN,LONGSEC,LONGDIR">
		<cfset variables.inListItems=listappend(variables.inListItems,variables.dms)>
		<cfset variables.ddm="LATDEG,DEC_LAT_MIN,LATDIR,LONGDEG,DEC_LONG_MIN,LONGDIR">
		<cfset variables.inListItems=listappend(variables.inListItems,variables.ddm)>
		<cfset variables.dd="DEC_LAT,DEC_LONG">
		<cfset variables.inListItems=listappend(variables.inListItems,variables.dd)>
		<cfset variables.utm="UTM_ZONE,UTM_EW,UTM_NS">
		<cfset variables.inListItems=listappend(variables.inListItems,variables.utm)>
		<cfset variables.geological="">
		<cfset variables.n=5>
		<cfset variables.oid="CAT_NUM">
		<cfloop from="1" to="#variables.n#" index="i">
			<cfset variables.oid=listappend(variables.oid,"OTHER_ID_NUM_" & variables.i)>
			<cfset variables.oid=listappend(variables.oid,"OTHER_ID_NUM_TYPE_" & variables.i)>
		</cfloop>
		<cfset variables.inListItems=listappend(variables.inListItems,variables.oid)>
		<cfset variables.n=8>
		<cfset variables.coll="">
		<cfloop from="1" to="#variables.n#" index="i">
			<cfset variables.coll=listappend(variables.coll,"COLLECTOR_AGENT_" & variables.i)>
			<cfset variables.coll=listappend(variables.coll,"COLLECTOR_ROLE_" & variables.i)>
		</cfloop>
		<cfset variables.inListItems=listappend(variables.inListItems,variables.coll)>
		<cfset variables.n=12>
		<cfset variables.part="">
		<cfloop from="1" to="#variables.n#" index="i">
			<cfset variables.part=listappend(variables.part,"PART_NAME_" & variables.i)>
			<cfset variables.part=listappend(variables.part,"PART_CONDITION_" & variables.i)>
			<cfset variables.part=listappend(variables.part,"PART_CONTAINER_UNIQUE_ID_" & variables.i)>
			<cfset variables.part=listappend(variables.part,"PART_CONTAINER_NAME_" & variables.i)>
			<cfset variables.part=listappend(variables.part,"PART_LOT_COUNT_" & variables.i)>
			<cfset variables.part=listappend(variables.part,"PART_DISPOSITION_" & variables.i)>
			<cfset variables.part=listappend(variables.part,"PART_REMARK_" & variables.i)>
		</cfloop>
		<cfset variables.inListItems=listappend(variables.inListItems,variables.part)>
		<cfset variables.n=10>
		<cfset variables.attr="">
		<cfloop from="1" to="#variables.n#" index="i">
			<cfset variables.attr=listappend(variables.attr,"ATTRIBUTE_" & variables.i)>
			<cfset variables.attr=listappend(variables.attr,"ATTRIBUTE_VALUE_" & variables.i)>
			<cfset variables.attr=listappend(variables.attr,"ATTRIBUTE_UNITS_" & variables.i)>
			<cfset variables.attr=listappend(variables.attr,"ATTRIBUTE_REMARKS_" & variables.i)>
			<cfset variables.attr=listappend(variables.attr,"ATTRIBUTE_DATE_" & variables.i)>
			<cfset variables.attr=listappend(variables.attr,"ATTRIBUTE_DET_METH_" & variables.i)>
			<cfset variables.attr=listappend(variables.attr,"ATTRIBUTE_DETERMINER_" & variables.i)>
		</cfloop>
		<cfset variables.inListItems=listappend(variables.inListItems,variables.attr)>
		<cfset variables.n=6>
		<cfset variables.geol="">
		<cfloop from="1" to="#variables.n#" index="i">
			<cfset variables.geol=listappend(variables.geol,"GEOLOGY_ATTRIBUTE_" & variables.i)>
			<cfset variables.geol=listappend(variables.geol,"GEO_ATT_VALUE_" & variables.i)>
			<cfset variables.geol=listappend(variables.geol,"GEO_ATT_DETERMINER_" & variables.i)>
			<cfset variables.geol=listappend(variables.geol,"GEO_ATT_DETERMINED_DATE_" & variables.i)>
			<cfset variables.geol=listappend(variables.geol,"GEO_ATT_DETERMINED_METHOD_" & variables.i)>
			<cfset variables.geol=listappend(variables.geol,"GEO_ATT_REMARK_" & variables.i)>
		</cfloop>
		<cfset variables.inListItems=listappend(variables.inListItems,variables.geol)>
		<cfset variables.leftovers=variables.everything>
		<cfloop list="#variables.inListItems#" index="thisElement">
			<cfset variables.lPos=listfind(variables.leftovers,variables.thisElement)>
			<cfif variables.lPos gt 0>
				<cfset variables.leftovers=listdeleteat(variables.leftovers,variables.lPos)>
			</cfif>
		</cfloop>
		<div class="container">
			<div class="row">
				<div class="col-12 pt-4 col-md-4 float-left">
					<h1 class="h2">Specimen Bulkload Builder</h1>
					<p>
						Build your own Specimen Bulkloader template and download it in a tab-delimited text or csv format.
						You may toggle groups on and off below or click on individual items on the right. Scroll down to review everything checked before clicking download.
					</p>
				<form name="controls" id="controls">
					<table class="table">
						<thead class="thead-light">
						<tr>
							<th>Group</th>
							<th>
								<span class="btn-xs btn btn-primary float-left"  onclick="checkAll(1)">All On</span>
								<span class="btn-xs btn btn-secondary float-left" onclick="checkAll(0)">All Off</span>
							</th>
						</tr>
						</thead>
						<tbody>
						<tr>
							<td>Required</td>
							<td><input type="checkbox" name="required" onchange="checkList(this.name, this.checked)"></td>
						</tr>
						<tr>
							<td>Coordinate Meta</td>
							<td><input type="checkbox" name="basicCoords" onchange="checkList(this.name, this.checked)"></td>
						</tr>
						<tr>
							<td>DMS Coordinates</td>
							<td><input type="checkbox" name="dms" onchange="checkList(this.name, this.checked)"></td>
						</tr>
						<tr>
							<td>DM.m Coordinates</td>
							<td><input type="checkbox" name="ddm" onchange="checkList(this.name, this.checked)"></td>
						</tr>
						<tr>
							<td>D.d Coordinates</td>
							<td><input type="checkbox" name="dd" onchange="checkList(this.name, this.checked)"></td>
						</tr>
						<tr>
							<td>UTM Coordinates</td>
							<td><input type="checkbox" name="utm" onchange="checkList(this.name, this.checked)"></td>
						</tr>
						<tr>
							<td>Identifiers</td>
							<td><input type="checkbox" name="oid" onchange="checkList(this.name, this.checked)"></td>
						</tr>
						<tr>
							<td>Agents</td>
							<td><input type="checkbox" name="coll" onchange="checkList(this.name, this.checked)"></td>
						</tr>
						<tr>
							<td>Parts</td>
							<td><input type="checkbox" name="part" onchange="checkList(this.name, this.checked)"></td>
						</tr>
						<tr>
							<td>Attributes</td>
							<td><input type="checkbox" name="attr" onchange="checkList(this.name, this.checked)"></td>
						</tr>
						<tr>
							<td>Geology</td>
							<td><input type="checkbox" name="geol" onchange="checkList(this.name, this.checked)"></td>
						</tr>
						<tr>
							<td>The Rest</td>
							<td><input type="checkbox" name="leftovers" onchange="checkList(this.name, this.checked)"></td>
						</tr>
						</tbody>
					</table>
					</form>
					<script>
						var l_everything='#encodeForJavaScript(variables.everything)#';
						var l_required='#encodeForJavaScript(variables.required)#';
						var l_basicCoords='#encodeForJavaScript(variables.basicCoords)#';
						var l_dms='#encodeForJavaScript(variables.dms)#';
						var l_ddm='#encodeForJavaScript(variables.ddm)#';
						var l_dd='#encodeForJavaScript(variables.dd)#';
						var l_utm='#encodeForJavaScript(variables.utm)#';
						var l_oid='#encodeForJavaScript(variables.oid)#';
						var l_coll='#encodeForJavaScript(variables.coll)#';
						var l_part='#encodeForJavaScript(variables.part)#';
						var l_attr='#encodeForJavaScript(variables.attr)#';
						var l_geol='#encodeForJavaScript(variables.geol)#';
						var l_leftovers='#encodeForJavaScript(variables.leftovers)#';
	
						function checkAll(v){
							var radios = document.getElementById ('controls');
							if (radios) {
								var inputs = radios.getElementsByTagName ('input');
									if (inputs) {
										for (var i = 0; i < inputs.length; ++i) {
											inputs[i].checked = inputs[i].value == v;
											//console.log('checkAll: ' + inputs[i].name + ' ' + v);
											checkList2(inputs[i].name,v);
										}
									}
							}
						}
						function checkList(list, v) {
							//console.log('i am checklist');
							var theList=window['l_' + list];
							var a = theList.split(',');
							for (i=0; i<a.length; ++i) {
								//console.log('i: ' + i);
								//alert(eid);
								if (document.getElementById(a[i])) {
									//alert(eid);
									if (v=='1'){
										document.getElementById(a[i]).checked=true;
									} else {
										document.getElementById(a[i]).checked=false;
									}
								}
							}
							var cStr=document.controls[list];
	
							if (v=='1'){
								cStr.checked=true;
							} else {
								cStr.checked=false;
							}
	
							if (list=='ddm' || list=='dms' || list=='dd' || list=='utm'){
								if (v=='1'){
									checkList('basicCoords',v);
									}
								else {
									if(document.controls.ddm.checked==false && document.controls.dms.checked==false && document.controls.dd.checked==false && document.controls.utm.checked==false )
										{checkList('basicCoords',v);}
									}
	
								}
							if (list=='basicCoords'){
								if(document.controls.ddm.checked==true || document.controls.dms.checked==true || document.controls.dd.checked==true || document.controls.utm.checked==true )
										{checkList('basicCoords',1);}
								}
	
						}
	
						function checkList2(list, v) {
							//console.log('i am checklist');
							var theList=window['l_' + list];
							var a = theList.split(',');
							for (i=0; i<a.length; ++i) {
								//console.log('i: ' + i);
								//alert(eid);
								if (document.getElementById(a[i])) {
									//alert(eid);
									if (v=='1'){
										document.getElementById(a[i]).checked=true;
									} else {
										document.getElementById(a[i]).checked=false;
									}
								}
							}
							var cStr=document.controls[list];
	
							if (v=='1'){
								cStr.checked=true;
							} else {
								cStr.checked=false;
							}
						}
					</script>
				</div>
		
				<div class="col-12 col-md-8 pt-4 mt-0 mt-md-5 float-left">
					<form name="f" method="post" action="bulkloaderBuilder.cfm">
						<input type="hidden" name="action" value="getTemplate">
						<div class="border form-row mx-0 p-3">
							<div class="col-12 col-md-4">
								<label for="fileFormat" class="data-entry-label">Format:</label>
								<select name="fileFormat" id="fileFormat" class="data-entry-select">
									<option value="txt">Tab-delimited text</option>
									<option value="csv" selected>CSV</option>
								</select>
							</div>
							<div class="col-12 col-md-4">
								<label for="guidance" class="data-entry-label">Include Guidance:</label>
								<select name="guidance" id="guidance" class="data-entry-select float-left">
									<option value="yes" selected>Yes, second line.</option>
									<option value="no">No, just headers</option>
								</select>
							</div>
							<div class="col-12 col-md-4">
								<label for="submitButton" class="data-entry-label">&nbsp;</label>
								<input type="submit" id="submitButton" value="Download Template" class="btn-xs btn-primary float-left">
							</div>
						</div>
						<table class="table">
							<thead class="thead-light">
								<tr>
									<th>Individual Fields</th>
									<th>Include?</th>
									<th>Guidance for Use</th>
								</tr>
							</thead>
							<tbody>
								<cfloop query="blt">
									<tr>
										<td>#encodeForHtml(blt.column_name)#</td>
										<td><input type="checkbox" name="fld" id="#encodeForHtml(blt.column_name)#" value="#encodeForHtml(blt.column_name)#"></td>
										<td>#encodeForHtml(blt.comments)#</td>
									</tr>
								</cfloop>
							</tbody>
						</table>
					</form>
					<script>
						checkAll(0);
						checkList('required',1);
					</script>
				</div>
			</div>
		</div>
	</cfoutput>
</cfif>
<cfif variables.action is 'getTemplate'>
<cfoutput>
	<cfquery name="lookupColumns" datasource="uam_god" result="lookupColumns_result">
		SELECT all_tab_columns.column_name, comments
		FROM all_tab_columns
			left join all_col_comments 
				on all_tab_columns.table_name = all_col_comments.table_name
				and all_tab_columns.column_name = all_col_comments.column_name
				and all_col_comments.owner = 'MCZBASE'
		WHERE all_tab_columns.table_name='BULKLOADER_STAGE' AND all_tab_columns.owner='MCZBASE'
			and all_tab_columns.column_name <> 'STAGING_USER'
		ORDER BY column_id
	</cfquery>
	<cfset variables.separator="">
	<cfset variables.separatorTab="">
	<cfset variables.headerLine="">
	<cfset variables.headerLineTab="">
	<cfset variables.guidanceLine="">
	<cfset variables.guidanceLineTab="">
	<cfloop query="lookupColumns">
		<cfif listFindNoCase(form.fld, lookupColumns.column_name) GT 0>
			<cfset variables.headerLine = '#variables.headerLine##variables.separator#"#lookupColumns.column_name#"'>
			<cfset variables.headerLineTab = '#variables.headerLineTab##variables.separatorTab##lookupColumns.column_name#'>
			<cfset variables.quotesEscaped = replace(lookupColumns.comments,'"','""',"all")>
			<cfset variables.guidanceLine = '#variables.guidanceLine##variables.separator#"#variables.quotesEscaped#"'>
			<cfset variables.quotesRemoved = replace(lookupColumns.comments,'"','',"all")>
			<cfset variables.quotesRemoved = replace(variables.quotesRemoved,'#chr(9)#','',"all")>
			<cfset variables.guidanceLineTab = '#variables.guidanceLineTab##variables.separatorTab##trim(variables.quotesRemoved)#'>
			<cfset variables.separator=",">
			<cfset variables.separatorTab="#chr(9)#">
		</cfif>
	</cfloop>
	<cfset variables.fileDir = "#Application.webDirectory#">
		<cfif form.fileFormat is "csv">
			<cfset variables.fileName = "CustomBulkloaderTemplate.csv">
			<cffile action="write" file="#Application.webDirectory#/download/#variables.fileName#" addnewline="yes" output="#trim(variables.headerLine)#" charset="utf-8">
			<cfif form.guidance EQ "yes">
				<cffile action="append" file="#Application.webDirectory#/download/#variables.fileName#" addnewline="yes" output="#trim(variables.guidanceLine)#" charset="utf-8">
			</cfif>
			<cflocation url="/download.cfm?file=#variables.fileName#" addtoken="false">
			<a href="/download/#encodeForUrl(variables.fileName)#">Click here if your file does not automatically download.</a>
		<cfelseif form.fileFormat is "txt">
			<cfset variables.fileName = "CustomBulkloaderTemplate.txt">
			<cffile action="write" file="#Application.webDirectory#/download/#variables.fileName#" addnewline="yes" output="#trim(variables.headerLineTab)#" charset="utf-8">
			<cfif form.guidance EQ "yes">
				<cffile action="append" file="#Application.webDirectory#/download/#variables.fileName#" addnewline="yes" output="#variables.guidanceLineTab#" charset="utf-8">
			</cfif>
			<cflocation url="/download.cfm?file=#variables.fileName#" addtoken="false">
			<a href="/download/#encodeForUrl(variables.fileName)#">Click here if your file does not automatically download.</a>
		<cfelse>
			That file format is not supported.
		</cfif>
</cfoutput>
</cfif>


<cfinclude template="/shared/_footer.cfm">
