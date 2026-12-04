<!---
/publications/Publication.cfm

Publication editor 

Copyright 2022-2026 President and Fellows of Harvard College
Copyright 2008-2017 Contributors to Arctos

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
<!--- GET: action (edit, new) and publication_id from links; POST: action (deletePub, createPub) from the forms below --->
<cfparam name="url.action" default="">
<cfparam name="form.action" default="">
<cfparam name="url.publication_id" default="">
<cfparam name="form.publication_id" default="">
<cfset variables.action = "edit">
<cfif len(url.action) GT 0><cfset variables.action = url.action></cfif>
<cfif len(form.action) GT 0><cfset variables.action = form.action></cfif>
<cfset variables.publication_id = url.publication_id>
<cfif len(form.publication_id) GT 0><cfset variables.publication_id = form.publication_id></cfif>
<cfif variables.action EQ "edit">
	<cfif len(variables.publication_id) EQ 0>
		<!--- redirect to publciations search page --->
		<cflocation url="/Publications.cfm" addtoken="false">
	</cfif>
</cfif>
<cfif variables.action EQ "new">
	<cfset pageTitle = "Create Publication">
<cfelse>
	<cfset shortCitation = "">
	<cfif len(variables.publication_id) GT 0 AND isNumeric(variables.publication_id)>
		<!--- lookup the short form of the citation to display in the page title. --->
		<cfquery name="lookupShort" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT
				formatted_publication as citation
			FROM
				formatted_publication
			WHERE
				publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
				and format_style = 'short'
		</cfquery>
		<cfif lookupShort.recordcount EQ 1>
			<cfset shortCitation = ": #lookupShort.citation#">
		</cfif>
	</cfif>
	<cfset pageTitle = "#shortCitation# | Edit Publication">
</cfif>
<cfset includeJQXEditor="true">
<cfinclude template="/shared/_header.cfm">

<cfset help_publication_title = "Capitalize first letter and proper nouns in title, all else is lower case.  Italicize genus and species combinations in the title by selecting the text and clicking the i button. If a genus appears alone it should also be italicized.  No period is needed at the end of the title.">

<cfswitch expression="#variables.action#">
<cfcase value="edit">
	<cfinclude template="/publications/component/functions.cfc" runonce="true">
	<!---------------------------------------------------------------------------------------------------------->
	<cfquery name="ctpublication_type" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		select publication_type from ctpublication_type order by publication_type
	</cfquery>

	<cfquery name="pub" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		SELECT
			publication_id,
			published_year,
			publication_type,
			publication_loc,
			publication_title,
			publication_remarks,
			is_peer_reviewed_fg,
			doi,
			mczbase.getshortcitation(publication_id) as short_citation, 
			mczbase.get_citation(publication_id,'long',0) as full_citation,
			mczbase.get_citation(publication_id,'long',1) as full_citation_plain,
			get_publication_attribute(publication_id,'begin page') as spage,
			get_publication_attribute(publication_id,'journal name') as jtitle,
			get_publication_attribute(publication_id,'volume') as volume,
			get_publication_attribute(publication_id,'issue') as issue
		FROM publication
		WHERE publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
	</cfquery>
	<cfif pub.recordcount EQ 0>
		<cfthrow message="No publication found with the specified publication_id [#encodeForHtml(publication_id)#].">
	</cfif>
	<cfquery name="MCZpub" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="MCZpub_result">
		SELECT
			publication
		FROM
			ctmczp_publication
		WHERE
			publication = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#pub.jtitle#">
	</cfquery>
	<cfif MCZpub.recordcount EQ 1>
		<cfset isMCZpub = true>
	<cfelse>
		<cfset isMCZpub = false>
	</cfif>
	<cfquery name="uses" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		SELECT count(*) ct, 'cataloged item' as type 
		FROM citation
		WHERE publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
		UNION
		SELECT count(*) ct, 'named group' as type 
		FROM underscore_collection_citation
		WHERE publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
		UNION
		SELECT count(*) ct, 'taxon' as type 
		FROM taxonomy_publication
		WHERE publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
		UNION
		SELECT count(*) ct, 'project' as type 
		FROM project_publication
		WHERE publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
		UNION
		SELECT count(*) ct, 'identification sensu' as type 
		FROM identification
		WHERE publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
	</cfquery>
	<cfquery name="getAuthor" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		SELECT person.last_name as aulast
		FROM
			publication_author_name p
			join agent_name an on p.agent_name_id = an.agent_name_id
			join person on an.agent_id = person.person_id
		WHERE
			p.author_role = 'author' and p.author_position = 1 and
			publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
	</cfquery>
	<cfset useCount = 0>
	<cfloop query="uses">
		<cfset useCount = useCount + uses.ct>
	</cfloop>
	<!--- media shown in their own section below, counted separately from uses; while any show this publication it can't be deleted --->
	<cfquery name="getMediaCount" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getMediaCount_result">
		SELECT count(*) ct
		FROM media_relations
			JOIN ctmedia_relationship ON media_relations.media_relationship = ctmedia_relationship.media_relationship
		WHERE
			ctmedia_relationship.auto_table = 'publication'
			AND media_relations.related_primary_key = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
	</cfquery>
	<cfoutput>
		<main class="container py-3" id="content" >
			<section class="row border rounded pt-3 pb-2 my-2">
				<h1 class="h2 w-100 px-3">
					Edit Publication: <span id="shortCitationSpan">#pub.short_citation#</span> (Publication ID: #pub.publication_id#)
					<img src="/images/info_i_2.gif" onClick="getMCZDocs('Edit Publication')" class="likeLink" alt="[ help ]">
					<span class="d-inline-block float-right">
						<a class="btn btn-xs btn-primary text-decoration-none" href="/publications/showPublication.cfm?publication_id=#pub.publication_id#">View Publication Details</a>
						<a class="btn btn-xs btn-primary text-decoration-none" href="/Citation.cfm?publication_id=#pub.publication_id#">Manage Citations</a>
					</span>
				</h1>
				<div class="h2 px-3 mx-2" id="fullCitationDiv">#pub.full_citation#</div>
				<form class="col-12" name="editPubForm" id="editPubForm" method="post" action="/publications/Publication.cfm">
					<input type="hidden" name="publication_id" value="#pub.publication_id#">
					<input type="hidden" name="action" value="saveEdit">
					<input type="hidden" name="method" value="savePublication">
					<input type="hidden" name="fullCitationPlain" id="fullCitationPlain" value="#pub.full_citation_plain#">
					<div class="form-row mx-0 p-1 mb-2 bg-verylightteal">
						<div class="col-12 col-md-11 mr-0">
							<label for="publication_title" class="data-entry-label">Publication Title <span class="small">#help_publication_title#</span></label>
							<textarea name="publication_title" id="publication_title" class="reqdClr w-100" rows="3" required>#pub.publication_title#</textarea>
						</div>
						<div class="col-12 col-md-1 ml-0 row">
							<div class="col-6 ml-0 mr-0 px-0">
								<ul class="list-group pt-3">
									<li class="list-group-item px-0 pb-0">
										<button type="button" class="btn btn-xs btn-secondary m-0 w-100" onclick="markup('publication_title','i')" aria-label="italicize selected text"><i>i</i></button>
									</li>
									<li class="list-group-item px-0 pt-0">
										<button type="button" class="btn btn-xs btn-secondary m-0 w-100" onclick="markup('publication_title','b')" aria-label="make selected text bold"><strong>B</strong></button>
									</li>
								</ul>
							</div>
							<div class="col-6 ml-0 px-0">
								<ul class="list-group pt-3">
									<li class="list-group-item px-0 pb-0">
										<button type="button" class="btn btn-xs btn-secondary m-0 w-100" onclick="markup('publication_title','sub')" aria-label="make text subscript">A<sub>2</sub></button>
									</li>
									<li class="list-group-item px-0 pt-0">
										<button type="button" class="btn btn-xs btn-secondary m-0 w-100" onclick="markup('publication_title','sup')" aria-label="make selected text superscript">A<sup>2</sup></button>
									</li>
								</ul>
							</div>
						</div>
					</div>
					<div class="form-row mx-0 p-1 mb-2">
						<div class="col-12 col-md-6">
							<label for="publication_type" class="data-entry-label">Publication Type</label>
								<select name="publication_type" id="publication_type" class="reqdClr data-entry-select" required>
									<option value=""></option>
									<cfloop query="ctpublication_type">
										<cfif publication_type is pub.publication_type><cfset selected='selected="selected"'><cfelse><cfset selected=''> </cfif>
										<option value="#publication_type#" #selected#>#publication_type#</option>
									</cfloop>
							</select>
						</div>
						<div class="col-12 col-md-3">
							<label for="published_year" class="data-entry-label">Published Year (yyyy only)</label>
							<input type="text" name="published_year" id="published_year" class="data-entry-input" value="#pub.published_year#" placeholder="yyyy" pattern="[0-9]{4}" title="numeric four digit year of publication, use published year range attribute for ranges of years.">
						</div>
						<div class="col-12 col-md-3">
							<label for="is_peer_reviewed_fg" class="data-entry-label">Peer Reviewed?</label>
							<select name="is_peer_reviewed_fg" id="is_peer_reviewed_fg" class="reqdClr data-entry-select">
								<option <cfif pub.is_peer_reviewed_fg is 1> selected="selected" </cfif>value="1">yes</option>
								<option <cfif pub.is_peer_reviewed_fg is 0> selected="selected" </cfif>value="0">no</option>
							</select>
						</div>
					</div>
					<div class="form-row mx-0 p-1 mb-2">
						<div class="col-12 col-md-4">
							<label for="doi" class="data-entry-label">Digital Object Identifier (DOI)</label>
							<input type="text" id="doi" name="doi" value="#encodeForHtml(pub.doi)#" class="data-entry-input" placeholder="10.1000/xyz123">
						</div>
						<div class="col-12 col-md-4" id="doiLinkDiv">
							<cfset crossref = "guestquery/">
							<cfif pub.publication_type EQ "book" OR pub.publication_type EQ "book section">
								<cfset crossref = "#crossref#?search_type=books">
							<cfelse>
								<cfset crossref = "#crossref#?search_type=journal">
							</cfif>
							<cfif getAuthor.recordcount GT 0>
								<cfset crossref = "#crossref#&auth=#getAuthor.aulast#">
								<cfset crossref = "#crossref#&auth2=#getAuthor.aulast#">
							</cfif>
							<cfif len(pub.jtitle) GT 0>
								<cfset crossref = "#crossref#&title=#encodeForURL(pub.jtitle)#">
							</cfif>
							<cfif len(pub.volume) GT 0>
								<cfset crossref = "#crossref#&volume=#encodeForURL(pub.volume)#">
							</cfif>
							<cfif len(pub.issue) GT 0>
								<cfset crossref = "#crossref#&issue=#encodeForURL(pub.issue)#">
							</cfif>
							<cfif len(pub.spage) GT 0>
								<cfset crossref = "#crossref#&page=#encodeForURL(pub.spage)#">
							</cfif>
							<cfif len(pub.published_year) GT 0>
								<cfset crossref = "#crossref#&year=#encodeForURL(pub.published_year)#">
							</cfif>
							<cfif len(pub.publication_title) GT 0>
								<cfset crossref = "#crossref#&atitle=#encodeForURL(pub.publication_title)#">
								<cfset crossref = "#crossref#&atitle2=#encodeForURL(pub.publication_title)#">
							</cfif>
							<cfif len(pub.doi) GT 0>
								<cfset crossref = "#crossref#&doi=#encodeForURL(pub.doi)#">
							</cfif>
							<label class="data-entry-label"><a href="https://www.crossref.org/#crossref#" target="_blank">Search CrossRef</a></label>
							<cfif len(pub.doi) gt 0>
								<a class="external" target="_blank" href="https://doi.org/#pub.doi#">#pub.doi#</a>
							<cfelse>
								<a id="doiLookupButton" class="btn btn-xs btn-secondary" onclick="lookupDOI('#encodeForUrl(pub.publication_id)#','doi','doiLinkDiv')">find DOI</a>
							</cfif>
						</div>
						<div class="col-12 col-md-4">
							<label for="publication_loc" class="data-entry-label">Storage Location</label>
							<input type="text" name="publication_loc" id="publication_loc" class="data-entry-input" value="#encodeForHtml(pub.publication_loc)#">
						</div>
						<div class="col-12 col-md-12">
							<label for="publication_remarks" class="data-entry-label">Remark</label>
							<input type="text" name="publication_remarks" id="publication_remarks" class="data-entry-input" value="#encodeForHtml(pub.publication_remarks)#">
						</div>
					</div>
					<div class="form-row mx-0 px-1 mb-2">
						<div class="col-12 col-md-9">
							<input type="button" value="Save" class="btn btn-primary btn-xs" onclick=" if (checkFormValidity($('##editPubForm')[0])) { saveEdits(); }">
							<output id="saveResultDiv" class="text-danger">&nbsp;</output>	
						</div>
						<div class="col-12 col-md-3">
							<cfif useCount EQ 0 AND getMediaCount.ct EQ 0 AND NOT isMCZpub>
								<input type="button" value="Delete Publication" class="btn btn-danger btn-xs" onclick="editPubForm.action.value='deletePub'; confirmDialog('Delete this Publication?','Confirm Delete Publication', function() { $('##action').val('deletePub'); $('##editPubForm').removeAttr('onsubmit'); $('##editPubForm').submit(); } );" >
							<cfelse>
								<cfset deleteBlockers = "">
								<cfif isMCZpub>
									<cfset deleteBlockers = listAppend(deleteBlockers, "it is an MCZ publication", ";")>
								</cfif>
								<cfif useCount GT 0>
									<cfif useCount EQ 1><cfset citationWord = "citation"><cfelse><cfset citationWord = "citations"></cfif>
									<cfset deleteBlockers = listAppend(deleteBlockers, "it is used by #useCount# #citationWord#", ";")>
								</cfif>
								<cfif getMediaCount.ct GT 0>
									<cfset deleteBlockers = listAppend(deleteBlockers, "#getMediaCount.ct# media show it", ";")>
								</cfif>
								<input type="button" value="Delete Publication" class="float-right btn btn-danger btn-xs disabled" disabled aria-describedby="deleteDisabledNote">
								<p id="deleteDisabledNote" class="float-right w-100 text-right small text-muted mb-0">Can't be deleted: #replace(deleteBlockers, ";", "; ", "all")#.</p>
							</cfif>
						</div>
					</div>
					<script>
						function handleChange(){
							$('##saveResultDiv').html('Unsaved changes.');
							$('##saveResultDiv').addClass('text-danger');
							$('##saveResultDiv').removeClass('text-success');
							$('##saveResultDiv').removeClass('text-warning');
						};
						$(document).ready(function() {
							monitorForChanges('editPubForm',handleChange);
						});
						function saveEdits(){ 
							editPubForm.action.value='saveEdit';
							$('##saveResultDiv').html('Saving....');
							$('##saveResultDiv').addClass('text-warning');
							$('##saveResultDiv').removeClass('text-success');
							$('##saveResultDiv').removeClass('text-danger');
							jQuery.ajax({
								url : "/publications/component/functions.cfc",
								type : "post",
								dataType : "json",
								data : $('##editPubForm').serialize(),
								success : function (data) {
									$('##saveResultDiv').html('Saved.');
									$('##saveResultDiv').addClass('text-success');
									$('##saveResultDiv').removeClass('text-danger');
									$('##saveResultDiv').removeClass('text-warning');
									reloadAllAttributes();
								},
								error: function(jqXHR,textStatus,error){
									$('##saveResultDiv').html('Error.');
									$('##saveResultDiv').addClass('text-danger');
									$('##saveResultDiv').removeClass('text-success');
									$('##saveResultDiv').removeClass('text-warning');
									handleFail(jqXHR,textStatus,error,'saving loan record');
								}
							});
						};
					</script>
				</form>
			</section>

			<section name="authorsSection" class="row border rounded my-2 px-2" title="Authors of this publication">
				<script>
					function reloadAuthors(){ 
						loadAuthorsDivHTML(#publication_id#,'authorBlock');
						loadFullCitDivHTML(#publication_id#,'fullCitationDiv');
						loadPlainCitDivHTML(#publication_id#,'fullCitationPlain');
						loadShortCitDivHTML(#publication_id#,'shortCitationSpan');
					}
				</script>
				<cfset authorBlockContent = getAuthorsForPubHtml(publication_id = "#publication_id#")>
				<div id="authorBlock" class="row mx-0 w-100">#authorBlockContent#</div>
			</section>
			
			
			<section name="attributeControlsSection" class="row border rounded my-2 px-2" title="Attributes of this publication">
				<script>
					function reloadAllAttributes(){ 
						loadAttributeControls(#publication_id#,'attributeControls');
						loadAttributesDivHTML(#publication_id#,'attributesBlock');
						loadFullCitDivHTML(#publication_id#,'fullCitationDiv');
						loadPlainCitDivHTML(#publication_id#,'fullCitationPlain');
						loadShortCitDivHTML(#publication_id#,'shortCitationSpan');
					}
				</script>
				<cfset attribControlsContent = getPubAttControls(publication_id = "#publication_id#")>
				<div id="attributeControls" class="col-12">#attribControlsContent#</div>
			</section>

			<section name="attributesSection" class="row border rounded my-2 px-2" title="Attributes of this publication">
				<script>
					function reloadAttributes(){ 
						loadAttributesDivHTML(#publication_id#,'attributesBlock');
						loadFullCitDivHTML(#publication_id#,'fullCitationDiv');
						loadPlainCitDivHTML(#publication_id#,'fullCitationPlain');
						loadShortCitDivHTML(#publication_id#,'shortCitationSpan');
					}
				</script>
				<cfset attribBlockContent = getAttributesForPubHtml(publication_id = "#publication_id#")>
				<div id="attributesBlock" class="col-12">#attribBlockContent#</div>
			</section>

			<section name="mediaSection" class="row border rounded my-2 py-3 px-2" title="Media related to this publication">
				<script>
					function reloadPublicationMedia(){ 
						loadMediaDivHTML(#publication_id#,'mediaBlock');
					}
				</script>
				<cfset mediaBlockContent = getMediaForPubHtml(publication_id = "#publication_id#")>
				<div id="mediaBlock" class="col-12">#mediaBlockContent#</div>
			</section>

			<section name="useSection" class="row border rounded my-2 px-4 py-3" title="Citations and other uses of this publication">
				<cfif useCount EQ 0>
					<h2 class="h3 pt-0 mt-0 pr-1">This publication record is not linked to any MCZbase records</h2>
				<cfelse>
					<h2 class="h3 pt-0 mt-0 pr-1">This publication record is used in:</h2>
					<ul class="px-0 px-md-2 list-group">
						<cfloop query="uses">
							<li class="list-group-item">#uses.ct# citations of a #uses.type#</li>
						</cfloop>
					</ul>
				</cfif>
			</section>

			<section name="annotationSection" class="row border rounded my-2 p-2" title="Annotations of this publication record">
				<script>
					function reloadPublicationAnnotations(){ 
						loadAnnotationDivHTML(#publication_id#,'annotationsBlock');
					}
				</script>
				<cfset annotationsBlockContent = getAnnotationsForPubHtml(publication_id = "#publication_id#")>
				<div id="annotationsBlock" class="col-12">#annotationsBlockContent#</div>
			</section>

		</main>
	</cfoutput>
</cfcase>
<cfcase value="deletePub">
	<!---------------------------------------------------------------------------------------------------------->
	<cftransaction>
		<cftry>
			<cfquery name="pub" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
				SELECT
					publication_id,
					mczbase.getshortcitation(publication_id) as short_citation
				FROM publication
				WHERE publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
			</cfquery>
			<cfif pub.recordcount NEQ 1>
				<cfthrow message="Specified publication_id does not match a publication record.">
			<cfelse>
				<!--- not needed, on delete cascade fk on publication_attributes --->
				<!--- cfquery name="dformatted_publication" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					delete from formatted_publication 
					where publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
				</cfquery --->
				<!--- not needed, on delete cascade fk on publication_attributes --->
				<!--- cfquery name="dpublication_attributes" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					delete from publication_attributes 
					where publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
				</cfquery --->
				<cfquery name="dpublication_author_name" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					delete from publication_author_name 
					where publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
				</cfquery>
				<cfquery name="dpublication" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
					delete from publication 
					where publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
				</cfquery>
				<cftransaction action="commit">
				<cfoutput>
					<main class="container py-3" id="content" >
						<section class="row border rounded my-2">
							<h1 class="h2 w-100 px-2 pt-1">Publication Record Deleted</h1>
						</section>
					</main>
				</cfoutput>
			</cfif>
		<cfcatch>
			<cftransaction action="rollback">
			<cfset deleteProblem = cfcatch.message>
			<cfif findNoCase("ORA-02292", cfcatch.message & " " & cfcatch.detail) GT 0>
				<cfset deleteProblem = "Other records, such as media, are still linked to this publication; remove those links first.">
			</cfif>
			<cfoutput>
				<main class="container py-3" id="content" >
					<section class="row border rounded my-2 p-2">
						<h1 class="h2 w-100 px-2 pt-1">Publication Not Deleted</h1>
						<p class="px-2">#encodeForHtml(deleteProblem)#</p>
						<p class="px-2"><a href="/publications/Publication.cfm?publication_id=#encodeForUrl(publication_id)#">Return to the publication</a></p>
					</section>
				</main>
			</cfoutput>
		</cfcatch>
		</cftry>
	</cftransaction>
</cfcase>
<cfcase value="new">
	<!---------------------------------------------------------------------------------------------------------->
	<cfquery name="ctpublication_type" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		select publication_type from ctpublication_type order by publication_type
	</cfquery>
	<cfquery name="ctpublication_attribute" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		select publication_attribute from ctpublication_attribute order by publication_attribute
	</cfquery>
	<cfquery name="ctmedia_type" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		select media_type from ctmedia_type order by media_type
	</cfquery>
	<cfquery name="ctmime_type" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		select mime_type from ctmime_type order by mime_type
	</cfquery>
	<cfoutput>
		<main class="container-fluid container-xl py-3" id="content" >
			<section class="row">
				<div class="col-12">
					<h1 class="h2 mt-3 pl-1 ml-2">
						Create New Publication
						<i class="fas fa-info-circle" onClick="getMCZDocs('Publication-Data Entry')" aria-label="help link"></i>
					</h1>
					<div class="border rounded px-3 py-3">
						<form name="newPubForm" id="newPubForm" method="post" action="/publications/Publication.cfm">
							<input type="hidden" name="action" value="createPub">
							<div class="form-row">
								<div class="col-12 col-md-11 mb-0 mb-md-2">
									<label for="publication_title" class="data-entry-label">Publication Title <span class="small">(#help_publication_title#)</span></label>
									<textarea name="publication_title" id="publication_title" class="reqdClr w-100" rows="3" required></textarea>
								</div>
								<div class="col-12 col-md-1 px-sm-0 ml-0 row mb-0">
									<div class="col-2 col-md-6 ml-0 mr-0 px-0 my-0 mt-md-2 mt-xl-0 mb-md-2">
										<ul class="list-group pt-0 px-1 px-md-0 mt-md-3 mt-xl-2">
											<li class="list-group-item mr-1 ml-0 mx-md-1 mt-1 mb-0">
												<button type="button" class="btn btn-xs btn-secondary m-0 w-100" onclick="markup('publication_title','i')" aria-label="italicize selected text"><i>i</i></button>
											</li>
											<li class="list-group-item ml-0 mr-1 ml-0 mx-md-1 mt-0 mb-0">
												<button type="button" class="btn btn-xs btn-secondary m-0 w-100" onclick="markup('publication_title','b')" aria-label="make selected text bold"><strong>B</strong></button>
											</li>
										</ul>
									</div>
									<div class="col-2 col-md-6 ml-0 px-0 my-0 mt-md-2 mb-md-2 mt-xl-0">
										<ul class="list-group pt-0 px-1 px-md-0 mt-md-3 mt-xl-2">
											<li class="list-group-item mr-0 ml-1 mx-md-1 mt-1 mb-0">
												<button type="button" class="btn btn-xs btn-secondary m-0 w-100" onclick="markup('publication_title','sub')" aria-label="make text subscript">A<sub>2</sub></button>
											</li>
											<li class="list-group-item mr-0 ml-1 mx-md-1 mt-0 mb-0">
												<button type="button" class="btn btn-xs btn-secondary m-0 w-100" onclick="markup('publication_title','sup')" aria-label="make selected text superscript">A<sup>2</sup></button>
											</li>
										</ul>
									</div>
								</div>
								<div class="col-12 col-md-3 mb-2">
									<label for="publication_type" class="data-entry-label">Publication Type</label>
									<select name="publication_type" id="publication_type" class="reqdClr data-entry-select" 
										onChange="handlePublicationTypeChange();"
										required>
										<option value=""></option>
										<cfloop query="ctpublication_type">
											<option value="#publication_type#">#publication_type#</option>
										</cfloop>
									</select>
								<script>
									function handlePublicationTypeChange() { 
										loadAttributeControlsForNew($('##publication_type').val(),'attributesBlock');
										if ($("##publication_type").val()=="journal article") { 
											$("##addEditorButton").button("disable");			
										} else { 
											$("##addEditorButton").button("enable");			
										}
									};
								</script>
								</div>
								<div class="col-12 col-md-3 mb-2">
									<label for="published_year" class="data-entry-label">Published Year (yyyy only)</label>
									<input type="text" name="published_year" id="published_year" class="data-entry-input" placeholder="yyyy" pattern="[0-9]{4}" title="numeric four digit year of publication, for ranges of years, after saving record, add and use the published year range attribute.">
								</div>
								<div class="col-12 col-md-3 mb-2">
									<label for="doi" class="data-entry-label">Digital Object Identifier (<a target="_blank" href="https://dx.doi.org/" >DOI</a>)</label>
									<input type="text" name="doi" id="doi" class="data-entry-input" placeholder="10.1000/xyz123">
								</div>
								<div class="col-12 col-md-3 mb-2">
									<label for="publication_loc" class="data-entry-label">Storage Location</label>
									<input type="text" name="publication_loc" id="publication_loc" class="data-entry-input">
								</div>
								<div class="col-12 col-md-9 mb-2">
									<label for="publication_remarks" class="data-entry-label">Remark</label>
									<input type="text" name="publication_remarks" id="publication_remarks" class="data-entry-input">
								</div>	
								<div class="col-12 col-md-3 mb-2">
									<label for="is_peer_reviewed_fg" class="data-entry-label">Peer Reviewed?</label>
									<select name="is_peer_reviewed_fg" id="is_peer_reviewed_fg" class="data-entry-select" >
										<option value="1">yes</option>
										<option value="0">no</option>
									</select>
								</div>
								<!--- authors/editors --->
								<div class="col-12 form-row mx mb-3">
									<input type="hidden" name="author_count" id="author_count" value="0">
									<input type="hidden" name="editor_count" id="editor_count" value="0">
									<script>
										function launchAddAuthorDialog(author_count) { 
											console.log(author_count);
											openAddAuthorEditorDialogForNew('addAuthorEditorDialogDiv', author_count, 'authors');
										}
										function launchAddEditorDialog(editor_count) { 
											console.log(editor_count);
											openAddAuthorEditorDialogForNew('addAuthorEditorDialogDiv', editor_count, 'editors');
										}
										function addAuthorRow() { 
											var author_count = parseInt($('##author_count').val());
											author_count = author_count + 1;
											$('##author_count').val(author_count);
											$('##authorList').append(
												'<li>'+
												'	<input type="hidden" id="author_name_id_'+author_count+'" name="author_name_id_'+author_count+'" >'+
												'	<input type="text" class="btn btn-xs btn-light" id="author_name_'+author_count+'" name="author_name_'+author_count+'" onClick=" launchAddAuthorDialog('+author_count+');">'+
												'</li>'
												);
										};
										function addEditorRow() { 
											var editor_count = parseInt($('##editor_count').val());
											editor_count = editor_count + 1;
											$('##editor_count').val(editor_count);
											$('##editorList').append(
												'<li>'+
												'	<input type="hidden" id="editor_name_id_'+editor_count+'" name="editor_name_id_'+editor_count+'" >'+
												'	<input type="text" class="btn btn-xs btn-light" id="editor_name_'+editor_count+'" name="editor_name_'+editor_count+'" onClick=" launchAddEditorDialog('+editor_count+');">'+
												'</li>'
												);
										};
									</script>
									<div class="col-12 col-md-6">
										<h2 class="h4 px-1 mb-1">Authors</h2> 
										<button type="button" class="btn btn-xs btn-secondary my-2" onclick=" addAuthorRow(); ">Add Author</button>
										<ol id="authorList" class="mt-2"></ol>
									</div>
									<div class="col-12 col-md-6">
										<h2 class="h4 px-1 mb-1">Editors</h2> 
										<button type="button" class="btn btn-xs btn-secondary my-2" onclick=" addEditorRow(); " id="addEditorButton">Add Editor</button>
										<ol id="editorList" class="mt-2"></ol>
									</div>
									<div id="addAuthorEditorDialogDiv"></div>
								</div>
								<!--- attributes populated when publication type is selected --->
								<div class="col-12" id="attributesBlock"></div>
								<div class="col-12 col-md-3">
									<input type="button" class="btn btn-xs btn-primary" value="Create" 
										onClick="if (checkFormValidity($('##newPubForm')[0])) { submit();  } ">
								</div>
								<div class="col-12 col-md-9">
									Add additional attributes, media, or lookup DOI after saving.
								</div>
							</div>
						</form>
					</div>
				</div>
			</section>
		</main>
	</cfoutput>
</cfcase>
<cfcase value="createPub">
	<!---------------------------------------------------------------------------------------------------------->
	<cfparam name="form.published_year" default="">
	<cfparam name="form.publication_type" default="">
	<cfparam name="form.publication_loc" default="">
	<cfparam name="form.publication_title" default="">
	<cfparam name="form.publication_remarks" default="">
	<cfparam name="form.doi" default="">
	<cfparam name="form.is_peer_reviewed_fg" default="">
	<cfparam name="form.author_count" default="0">
	<cfparam name="form.editor_count" default="0">
	<cfset variables.author_count = 0>
	<cfif isNumeric(form.author_count)><cfset variables.author_count = form.author_count></cfif>
	<cfset variables.editor_count = 0>
	<cfif isNumeric(form.editor_count)><cfset variables.editor_count = form.editor_count></cfif>
	<cfoutput>
		<cftransaction>
			<cfquery name="seq" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
				select sq_publication_id.nextval id from dual
			</cfquery>
			<cfset variables.publication_id = seq.id>
			<cfquery name="pub" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
				INSERT INTO publication (
					publication_id,
					published_year,
					publication_type,
					publication_loc,
					publication_title,
					publication_remarks,
					doi,
					is_peer_reviewed_fg
				) values (
					<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">,
					<cfif len(form.published_year) GT 0>
						<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#form.published_year#">,
					<cfelse>
						NULL,
					</cfif>
					<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#form.publication_type#">,
					<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#form.publication_loc#">,
					<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#form.publication_title#">,
					<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#form.publication_remarks#">,
					<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#form.doi#">,
					<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#form.is_peer_reviewed_fg#">
				)
			</cfquery>

			<!--- Author names --->
			<cfif variables.author_count GT 0>
				<cfloop index="i" from="1" to="#variables.author_count#">
					<cfset author_name_id = "">
					<cfif structKeyExists(form, "author_name_id_#i#")><cfset author_name_id = form["author_name_id_#i#"]></cfif>
					<cfif len(author_name_id) GT 0>
						<cfquery name="insertAuthor" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="insertAuthor_result">
							INSERT INTO publication_author_name (
								publication_id,
								agent_name_id,
								author_position,
								author_role
							) VALUES (
								<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">,
								<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#author_name_id#">,
								<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#i#">,
								'author'
							)
						</cfquery>
						<cfif insertAuthor_result.recordcount eq 0>
							<cfthrow message="Failed to properly insert new publication_author_name record for an author">
						</cfif>
					</cfif>
				</cfloop>
			</cfif>

			<!--- Editor names --->
			<cfif variables.editor_count GT 0>
				<cfloop index="i" from="1" to="#variables.editor_count#">
					<cfset editor_name_id = ""><!--- 1 based, separate from author_position --->
					<cfif structKeyExists(form, "editor_name_id_#i#")><cfset editor_name_id = form["editor_name_id_#i#"]></cfif>
					<cfset position = i + variables.author_count><!--- author_position is single ordinal counter for both authors and editors --->
					<cfif len(editor_name_id) GT 0>
						<cfquery name="insertEditor" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="insertEditor_result">
							INSERT INTO publication_author_name (
								publication_id,
								agent_name_id,
								author_position,
								author_role
							) VALUES (
								<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">,
								<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#editor_name_id#">,
								<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#position#">,
								'editor'
							)
						</cfquery>
						<cfif insertEditor_result.recordcount eq 0>
							<cfthrow message="Failed to properly insert new publication_author_name record for an editor">
						</cfif>
					</cfif>
				</cfloop>
			</cfif>

			<!--- if there are any attributes, add them --->
			<!--- obtain form with spaces replaced with underscores for variable passed from form, and without for database value --->
			<cfquery name="getAttributes" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getAttributes_result">
				SELECT 
					distinct
					regexp_replace(publication_attribute,'[^A-Za-z]','_') as publication_attribute_name,
					publication_attribute
				FROM cf_pub_type_attribute
			</cfquery>
			<cfloop query="getAttributes">
				<cfif structKeyExists(form, getAttributes.publication_attribute_name)>
					<cfset attributeValue = form[getAttributes.publication_attribute_name]>
					<cfif len(attributeValue) GT 0>
						<cfquery name="addAtt" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="attAtt_result">
							INSERT INTO publication_attributes (
								publication_id,
								publication_attribute, 
								pub_att_value
							) VALUES (
								<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">,
								<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#getAttributes.publication_attribute#">,
								<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#attributeValue#">
							)
						</cfquery>
					</cfif>
				</cfif>
			</cfloop>
		</cftransaction>
		<cftransaction>
			<!--- trigger rebuld of formatted publication --->
			<cfquery name="rebuild" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="rebuild_result">
				UPDATE publication 
				SET last_update_date = CURRENT_TIMESTAMP
				WHERE publication_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#publication_id#">
			</cfquery>
		</cftransaction>
		<cflocation url="/publications/Publication.cfm?action=edit&publication_id=#publication_id#" addtoken="false">
	</cfoutput>
</cfcase>
</cfswitch>

<cfinclude template="/shared/_footer.cfm">
