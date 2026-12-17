<!--
media/SharedDrive.cfm

add media from the shared drive

Copyright 2008-2017 Contributors to Arctos
Copyright 2008-2026 President and Fellows of Harvard College

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

-->

<cfinclude template="/media/component/functions.cfc" runOnce="true"><!--- for autocompletes --->
<cfinclude template="/media/component/public.cfc" runOnce="true"><!--- for media widget --->

<!--- Values that may prefill the form: url parameters, or the form posted back to this page. --->
<cfset variables.PREFILL_PARAMETERS = "protocol,path,filename,extension">
<cfparam name="url.action" default="new">
<cfloop list="#variables.PREFILL_PARAMETERS#" index="parameterName">
	<cfparam name="url.#variables.parameterName#" default="">
	<cfparam name="form.#variables.parameterName#" default="">
	<cfset variables[variables.parameterName] = url[variables.parameterName]>
	<cfif len(form[variables.parameterName]) GT 0>
		<cfset variables[variables.parameterName] = form[variables.parameterName]>
	</cfif>
</cfloop>
<cfset variables.action = url.action>
<cfif NOT listFind("new,newMedia,edit", variables.action)>
	<cfset variables.action = "new">
</cfif>
<cfswitch expression="#variables.action#">
	<cfcase value="newMedia">
		<cfset pageTitle = "New Shared Drive Media Metadata">
	</cfcase>
	<cfcase value="edit">
		<cfset pageTitle = "Edit Media">
	</cfcase>
	<cfdefaultcase>
		<cfset pageTitle = "New Shared Drive Media">
	</cfdefaultcase>
</cfswitch>

<cfinclude template = "/shared/_header.cfm">
<cfquery name="ctcollection" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	select COLLECTION_CDE, COLLECTION from collection order by collection
</cfquery>
<cfquery name="ctmedia_relationship" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	select media_relationship from ctmedia_relationship order by media_relationship
</cfquery>
<cfquery name="ctmedia_label" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	select media_label from ctmedia_label order by media_label
</cfquery>
<cfquery name="ctmedia_type" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	select media_type from ctmedia_type order by media_type
</cfquery>
<cfquery name="ctmime_type" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	select mime_type from ctmime_type order by mime_type
</cfquery>
<cfquery name="mid" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
	select sq_media_id.nextval nv from dual
</cfquery>
<!---<cfquery name="ctmedia_license" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
	select media_license_id,display media_license from ctmedia_license order by media_license_id
</cfquery>--->
<!--- Note, jqxcombobox doesn't properly handle options that vary only in trailing whitespace, so using trim() here --->
<cfquery name="distinctExtensions" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" timeout="#Application.short_timeout#">
	select trim(auto_extension) as extension, count(*) as ct
	from media
	where auto_extension is not null
	group by trim(auto_extension)
	order by upper(trim(auto_extension))
</cfquery>
<!---------------------------------------------------------------------------------------------------->


<cfif variables.action EQ "new">
	<cfoutput>
		<section class="jumbotron pb-3 bg-white text-center">
			<div class="container">
				<h1 class="jumbotron-heading">Shared Drive</h1>
				<p class="lead text-muted">
					Save the largest size of the media available to the shared drive. A thumbnail will be created for you. 
					<br>The Shared Drive is MCZ media storage managed by Collections Operations and Research Computing (RC). Account questions can go into a RC ticket with a cc to Brendan Haley. 
				</p>
			</div>
		</section>
		<div class="album pb-5 bg-light">
			<form name="newMedia" id="newMedia" action="/media/SharedDrive.cfm" method="post" required>
				<div class="container">
					<div class="row">
						<div class="col-12 pt-4 pb-1">
							<div class="col-12 col-md-2 float-left">
								<div class="form-group mb-2">
									<label for="keywords" class="data-entry-label mb-0" id="keywords_label">Protocol<span></span></label>
									<select id="protocol" name="protocol" class="data-entry-select">
										<option>https://</option>
										<cfif variables.protocol EQ "http://"><cfset variables.sel = "selected='true'"><cfelse><cfset variables.sel = ""></cfif>
										<option value="http://" #variables.sel#>http://</option>
										<cfif variables.protocol EQ "https://"><cfset variables.sel = "selected='true'"><cfelse><cfset variables.sel = ""></cfif>
										<option value="https://" #variables.sel#>https://</option>
										<cfif variables.protocol EQ "httphttps"><cfset variables.sel = "selected='true'"><cfelse><cfset variables.sel = ""></cfif>
										<option value="httphttps" #variables.sel#>http or https</option>
										<cfif variables.protocol EQ "NULL"><cfset variables.sel = "selected='true'"><cfelse><cfset variables.sel = ""></cfif>
										<option value="NULL" #variables.sel#>NULL</option>
									</select>
								</div>
							</div>
							<div class="col-12 col-md-2 float-left">
								<div class="form-group mb-2"><!---will it ever change? hard coded value --could remove autofill maybe--->
									<label for="hostname" class="data-entry-label mb-0" id="hostname_label">Host<span></span></label>
									<input type="text" id="hostname" name="hostname" class="data-entry-input" value="mczbase.mcz.harvard.edu" aria-labelledby="hostname_label" >
								</div>
								<script>
									$(document).ready(function() {
										makeMediaURIPartAutocomplete("hostname","hostname");
									});
								</script>
							</div>
							<div class="col-12 col-md-4 float-left">
								<div class="form-group mb-2">
									<label for="path" class="data-entry-label mb-0">Path<span class="text-italic"> (e.g., "/specimen_images/herpetology/large/")</span></label>
									<input type="text" id="path" name="path" placeholder="/specimen_images/+collection+/+folder+/" class="data-entry-input" value="#encodeForHtml(variables.path)#">
								</div>
								<script>
									$(document).ready(function() {
										makeMediaURIPartAutocomplete("path","path");
									});
								</script>
							</div>
							<div class="col-12 col-md-4 float-left">
								<div class="form-group mb-2">
									<label for="filename" class="data-entry-label mb-0">Filename (e.g., A139491_Bufo_fustiger_d_4.jpg ) <span></span></label>
								<input type="text" id="filename" name="filename" placeholder="name of file on the shared drive" class="data-entry-input" value="#encodeForHtml(variables.filename)#">
								</div>
								<script>
									$(document).ready(function() {
										makeMediaURIPartAutocomplete("filename","filename");
									});
								</script>
							</div>
							<div class="float-left d-none">
								<div class="form-group mb-2">
									<label for="extension" class="data-entry-label mb-0">Extension<span></span></label>
									<cfset variables.selectedextensionlist = "">
									<select id="extension" name="extension" class="data-entry-select" multiple="true">
										<option></option>
										<cfloop query="distinctExtensions">
											<cfif listFind(variables.extension, distinctExtensions.extension) GT 0>
												<cfset variables.selected="">
												<cfset variables.selectedextensionlist = listAppend(variables.selectedextensionlist, distinctExtensions.extension)>
											<cfelse>
												<cfset variables.selected="">
											</cfif>
											<option value="#encodeForHtml(distinctExtensions.extension)#" #variables.selected#>#encodeForHtml(distinctExtensions.extension)# (#distinctExtensions.ct#)</option>
										</cfloop>
										<option value="Select All">Select All</option>
										<option value="NULL">NULL</option>
										<option value="NOT NULL">NOT NULL</option>
									</select>
									<script>
										$(document).ready(function () {
											$("##extension").jqxComboBox({  multiSelect: false, width: '100%', enableBrowserBoundsDetection: true });  
											mczMakeComboBoxAccessible("extension", "Extension");
											<cfloop list="#variables.selectedextensionlist#" index="ext">
												$("##extension").jqxComboBox('selectItem', '#encodeForJavaScript(variables.ext)#');
											</cfloop>
											$("##extension").jqxComboBox().on('select', function (event) {
												var args = event.args;
												if (args) {
													var item = args.item;
													if (item.label == 'Select All') { 
														for (i=0;i<args.index;i++) { 
															$("##extension").jqxComboBox('selectIndex', i);
														}
														$("##extension").jqxComboBox('unselectIndex', args.index);
													}
												}
											});
										});
									</script>
								</div>
							</div>
						</div>
					</div>
					<div class="row">
						<div class="col-2 mx-auto mb-2">
							<input id="Preview" type="button" class="btn btn-xs mr-2 btn-primary d-inline-block" value="Preview Image(s)" onclick="getImg();getTable();"/>
							<input type="button" class="btn btn-xs ml-2 btn-warning ml-2 d-inline-block" onClick="clearInput();" value="Reset Form"/>
						</div>
					</div>
					<div class="row">
						<div id="images" class="col-9 float-left py-3">
	
<!---						<div class="col-3 pt-4 float-left">
							<div id="commonData" class="d-inline">
								<input type="button" class="btn btn-xs btn-secondary" style="display: none;" value="Create Media Records" onClick="window.location='/media/SharedDrive.cfm?action=newMedia&media_id=1335'">
			
							</div>
						</div>--->
					</div>
				</div>
			</form>
		</div>	
		
		<script>
			function clearInput() {
				document.getElementById("newMedia").reset();
			}
		</script>
		<script>
			
			function getImg(){
				var url=document.getElementById('protocol').value;
				url+=document.getElementById('hostname').value;
				url+=document.getElementById('path').value;
				url+=document.getElementById('filename').value;
				var div=document.createElement('div');
				div.className="imagewrapper float-left clearfix col-4 text-center my-0";
				document.getElementById('images').appendChild(div);
				var span=document.createElement('span');
				span.className="close";
				span.innerHTML="&times;";
				document.getElementById('images').appendChild(span);
				var img=document.createElement('img');
				img.classList.add('imageFeatures');
				img.src=url;
				div.appendChild(span);
				div.appendChild(img);
				var p=document.createElement('p');
				p.className="text-dark text-center";
				p.innerHTML=document.getElementById('filename').value;
				div.appendChild(p);
				span.addEventListener('click', () => {
					//alert('Oh, you clicked me!');
					let childDivs = document.querySelectorAll("div##images > .imagewrapper");
					for(var i = 0; i < childDivs.length; i++){
						childDivs[i].remove();
					};
				});
				return false;
			}
			
			
			
			function getTable() {
				const form = document.createElement("form");
				form.setAttribute("method", "post");
				form.setAttribute("action", "submit");
				form.className = "metaform float-left col-6 clearfix"
				document.getElementById('images').appendChild(form);
				// creates a <table> element and a <tbody> element
				const tbl = document.createElement("table");
				tbl.className="table float-left";
				const tblHead = document.createElement("thead");
				tblHead.className="thead-light";
					// creates a table row
					const row = document.createElement("tr");
						const thcell = document.createElement("th");
						const cellLabel = document.createTextNode('Label');
						thcell.appendChild(cellLabel);
						row.appendChild(thcell);
						const thcell2 = document.createElement("th");
						const cellLabel2 = document.createTextNode('Value');
						thcell2.appendChild(cellLabel2);
						row.appendChild(thcell2);
					// add the row to the end of the table body
					tblHead.appendChild(row);
				// put the <tbody> in the <table>
				tbl.appendChild(tblHead);
				const tblBody = document.createElement("tbody");
					// creates a table row
					const row2 = document.createElement("tr");
						const cell1 = document.createElement("td");
						const cellText1 = document.createTextNode(`MIME Type`);
						cell1.appendChild(cellText1);
						row2.appendChild(cell1);
						const cell2 = document.createElement("td");
						const cellText2 = document.createElement("input");
						cellText2.setAttribute("placeholder", "MIME Type");
						cellText2.className="w-100";
						cell2.appendChild(cellText2);
						row2.appendChild(cell2);
						// add the row to the end of the table body
						tblBody.appendChild(row2);
					const row3 = document.createElement("tr");
						const cell3 = document.createElement("td");
						const cellText3 = document.createTextNode(`Media Type`);
						cell3.appendChild(cellText3);
						row3.appendChild(cell3);
						const cell4 = document.createElement("td");
						const cellText4 = document.createElement("input");
						cellText4.setAttribute("placeholder", "Media Type");
						cellText4.className="w-100";
						cell4.appendChild(cellText4);
						row3.appendChild(cell4);
						// add the row to the end of the table body
						tblBody.appendChild(row3);
					const row4 = document.createElement("tr");
						const cell5 = document.createElement("td");
						const cellText5 = document.createTextNode(`License`);
						cell5.appendChild(cellText5);
						row4.appendChild(cell5);
						const cell6 = document.createElement("td");
						const cellText6 = document.createElement("select");
						cellText6.setAttribute("placeholder", "Media Type");
						cellText6.className="w-100";
						cell6.appendChild(cellText6);
						row4.appendChild(cell6);
						// add the row to the end of the table body
						tblBody.appendChild(row4);
					const row5 = document.createElement("tr");
						const cell7 = document.createElement("td");
						const cellText7 = document.createTextNode(`Media Record Visibility`);
						cell7.appendChild(cellText7);
						row5.appendChild(cell7);
						const cell8 = document.createElement("td");
						const cellText8 = document.createElement("select");
						cellText8.setAttribute("placeholder", "Public");
						cellText8.className="w-100";
						cell8.appendChild(cellText8);
						row5.appendChild(cell8);
						// add the row to the end of the table body
						tblBody.appendChild(row5);
					const row6 = document.createElement("tr");
						const cell9 = document.createElement("td");
						const cellText9 = document.createTextNode(`Show Cataloged Items`);
						cell9.appendChild(cellText9);
						row6.appendChild(cell9);
						const cell10 = document.createElement("td");
						const cellText10 = document.createElement("input");
						cellText10.setAttribute("placeholder", "cat_num");
						cellText10.className="w-100";
						cell10.appendChild(cellText10);
						row6.appendChild(cell10);
						// add the row to the end of the table body
						tblBody.appendChild(row6);
					const row7 = document.createElement("tr");
						const cell11 = document.createElement("td");
						const cellText11 = document.createTextNode(`Description`);
						cell11.appendChild(cellText11);
						row7.appendChild(cell11);
						const cell12 = document.createElement("td");
						const cellText12 = document.createElement("input");
						cellText12.setAttribute("placeholder", "text");
						cellText12.className="w-100";
						cell12.appendChild(cellText12);
						row7.appendChild(cell12);
						// add the row to the end of the table body
						tblBody.appendChild(row7);
					const row8 = document.createElement("tr");
						const cell13 = document.createElement("td");
						const cellText13 = document.createTextNode(`Description`);
						cell13.appendChild(cellText13);
						row8.appendChild(cell13);
						const cell14 = document.createElement("td");
						const cellText14 = document.createElement("input");
						cellText14.setAttribute("placeholder", "text");
						cellText14.className="w-100";
						cell14.appendChild(cellText14);
						row8.appendChild(cell14);
						// add the row to the end of the table body
						tblBody.appendChild(row8);
				// put the <tbody> in the <table>
				tbl.appendChild(tblBody);
				// appends <table> into <body>
				document.body.appendChild(tbl);
				// sets the border attribute of tbl to '2'
				tbl.setAttribute("border", "2");
				form.appendChild(tbl);
			}

		</script>
	</cfoutput>
</cfif>
<cfif variables.action EQ "newMedia">
	<cfoutput>
		<div class="container">
			<div class="row">
				<div class="col-12 mt-4">
					<h1>Create Media Record</h1>
					<p>Metadata form with the media ID and URL in place.</p>
				</div>
				<div class="col-12 px-0 my-0">
					<table class="table table-responsive-sm mb-3 border-none small90">
						<thead class="thead-dark">
							<tr>
								<th scope="col" style="width: 150px;">Label</th>
								<th scope="col">Value</th>
							</tr>
						</thead>
						<tbody>
							<tr><th scope="row">Media Type:</th><td></td></tr>
							<tr><th scope="row">MIME Type:</th><td></td></tr>
							<tr><th scope="row">Credit:</th><td></td></tr>
							<tr><th scope="row">Copyright:</th><td></td></tr>
							<tr><th scope="row">License:</th><td> <a href="" target="_blank" class="external"> </a></td></tr>
							<tr><th scope="row">Keywords: </span></th><td> </td></tr>
							<tr class="border mt-2 p-2"><th scope="row">Media URI </th><td><a target="_blank" href=""></a></td></tr>
						</tbody>
					</table>
				</div>
			</div>
		</div>
	</cfoutput>
</cfif>
<cfif variables.action EQ "edit">
	<cfoutput>
		<div class="container">
			<div class="row">
				<div class="col-12 mt-4">
					<h1>Edit Media Record</h1>
					<p>Metadata form with the media ID and URL in place and any other data that was filled out previously.</p>
				</div>
			</div>
		</div>
	</cfoutput>
</cfif>



<cfinclude template="/shared/_footer.cfm">
