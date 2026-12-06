<cfinclude template="/includes/_frameHeader.cfm">
<script src="/lib/misc/sorttable.js"></script>

	<form name="srch" method="post" action="sqlTaxonomy_browse.cfm">
				<input type="hidden" name="action" value="findem">
<table>
	<tr>
		<td>
		<label for="TAXON_NAME_ID">TAXON_NAME_ID</label>
				<input name="TAXON_NAME_ID" id="TAXON_NAME_ID" type="text">
				
				<label for="PHYLCLASS">PHYLCLASS</label>
				<input name="PHYLCLASS" id="PHYLCLASS" type="text">
				
				<label for="PHYLORDER">PHYLORDER</label>
				<input name="PHYLORDER" id="PHYLORDER" type="text">
				
				<label for="SUBORDER">SUBORDER</label>
				<input name="SUBORDER" id="SUBORDER" type="text">
				
				<label for="FAMILY">FAMILY</label>
				<input name="FAMILY" id="FAMILY" type="text">
				
				<label for="SUBFAMILY">SUBFAMILY</label>
				<input name="SUBFAMILY" id="SUBFAMILY" type="text">
				
				<label for="GENUS">GENUS</label>
				<input name="GENUS" id="GENUS" type="text">
				
				<label for="SUBGENUS">SUBGENUS</label>
				<input name="SUBGENUS" id="SUBGENUS" type="text">
				<label for="nomenclatural_code">nomenclatural_code</label>
				<input name="nomenclatural_code" id="nomenclatural_code" type="text">
				
		</td>
		<td>
		<label for="SPECIES">SPECIES</label>
				<input name="SPECIES" id="SPECIES" type="text">
				
				<label for="SUBSPECIES">SUBSPECIES</label>
				<input name="SUBSPECIES" id="SUBSPECIES" type="text">
				
				<label for="VALID_CATALOG_TERM_FG">VALID_CATALOG_TERM_FG</label>
				<input name="VALID_CATALOG_TERM_FG" id="VALID_CATALOG_TERM_FG" type="text">
				
				<label for="SOURCE_AUTHORITY">SOURCE_AUTHORITY</label>
				<input name="SOURCE_AUTHORITY" id="SOURCE_AUTHORITY" type="text">
				
				<label for="AUTHOR_TEXT">AUTHOR_TEXT</label>
				<input name="AUTHOR_TEXT" id="AUTHOR_TEXT" type="text">
				
				<label for="INFRASPECIFIC_RANK">INFRASPECIFIC_RANK</label>
				<input name="INFRASPECIFIC_RANK" id="INFRASPECIFIC_RANK" type="text">
				
				<label for="PHYLUM">PHYLUM</label>
				<input name="PHYLUM" id="PHYLUM" type="text">
				
				<label for="TRIBE">TRIBE</label>
				<input name="TRIBE" id="TRIBE" type="text">
		</td>
	</tr>
	<tr>
		<td colspan="2">
			<label for="FULL_TAXON_NAME">FULL_TAXON_NAME</label>
			<input name="FULL_TAXON_NAME" id="FULL_TAXON_NAME" type="text" size="80">
		</td>
	</tr>
</table>
		
				
				
			                                       
			<input type="submit" value="show in table below">
			</form>

<!--- Loaded by the frame in tools/sqlTaxonomy.cfm without parameters; the search form above posts back here. --->
<cfset REQUEST_PARAMETERS = "action,TAXON_NAME_ID,PHYLCLASS,PHYLORDER,SUBORDER,FAMILY,SUBFAMILY,GENUS,SPECIES,SUBGENUS,SUBSPECIES,SOURCE_AUTHORITY,AUTHOR_TEXT,INFRASPECIFIC_RANK,PHYLUM,TRIBE,VALID_CATALOG_TERM_FG,FULL_TAXON_NAME,nomenclatural_code">
<cfloop list="#REQUEST_PARAMETERS#" index="parameterName">
	<cfparam name="form.#parameterName#" default="">
	<cfset variables[parameterName] = form[parameterName]>
</cfloop>
<cfif variables.action is "findem">
	<cfoutput>
		<cfquery name="getData" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			select * from taxonomy where
			1=1
			<cfif len(TAXON_NAME_ID) gt 0>
				and TAXON_NAME_ID IN ( <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#replace(TAXON_NAME_ID, ' ', '', 'all')#" list="yes"> )
			</cfif>
			<cfif len(PHYLCLASS) gt 0>
				and upper(PHYLCLASS) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(PHYLCLASS)#%">
			</cfif>
			<cfif len(PHYLORDER) gt 0>
				and upper(PHYLORDER) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(PHYLORDER)#%">
			</cfif>
			<cfif len(SUBORDER) gt 0>
				and upper(SUBORDER) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(SUBORDER)#%">
			</cfif>
			<cfif len(FAMILY) gt 0>
				and upper(FAMILY) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(FAMILY)#%">
			</cfif>
			<cfif len(SUBFAMILY) gt 0>
				and upper(SUBFAMILY) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(SUBFAMILY)#%">
			</cfif>
			<cfif len(GENUS) gt 0>
				and upper(GENUS) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(GENUS)#%">
			</cfif>
			<cfif len(SPECIES) gt 0>
				and upper(SPECIES) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(SPECIES)#%">
			</cfif>
			<cfif len(SUBGENUS) gt 0>
				and upper(SUBGENUS) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(SUBGENUS)#%">
			</cfif>
			<cfif len(SUBSPECIES) gt 0>
				and upper(SUBSPECIES) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(SUBSPECIES)#%">
			</cfif>
			<cfif len(SOURCE_AUTHORITY) gt 0>
				and upper(SOURCE_AUTHORITY) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(SOURCE_AUTHORITY)#%">
			</cfif>
			<cfif len(AUTHOR_TEXT) gt 0>
				and upper(AUTHOR_TEXT) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(AUTHOR_TEXT)#%">
			</cfif>
			<cfif len(INFRASPECIFIC_RANK) gt 0>
				and upper(INFRASPECIFIC_RANK) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(INFRASPECIFIC_RANK)#%">
			</cfif>
			<cfif len(PHYLUM) gt 0>
				and upper(PHYLUM) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(PHYLUM)#%">
			</cfif>
			<cfif len(TRIBE) gt 0>
				and upper(TRIBE) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(TRIBE)#%">
			</cfif>
			<cfif len(VALID_CATALOG_TERM_FG) gt 0>
				and VALID_CATALOG_TERM_FG = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#VALID_CATALOG_TERM_FG#">
			</cfif>
			<cfif len(FULL_TAXON_NAME) gt 0>
				and upper(FULL_TAXON_NAME) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(FULL_TAXON_NAME)#%">
			</cfif>
			<cfif len(nomenclatural_code) gt 0>
				and upper(nomenclatural_code) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(nomenclatural_code)#%">
			</cfif>
			
		</cfquery>
		<table id="t" class="sortable" border="1">
			<tr>
				<th>TAXON_NAME_ID</th>
				<th>PHYLUM</th>
				<th>PHYLCLASS</th>
				<th>PHYLORDER</th>
				<th>SUBORDER</th>
				<th>FAMILY</th>
				<th>SUBFAMILY</th>
				<th>TRIBE</th>
				<th>GENUS</th>
				<th>SUBGENUS</th>
				<th>SPECIES</th>
				<th>INFRASPECIFIC_RANK</th>
				<th>SUBSPECIES</th>
				<th>VALID_CATALOG_TERM_FG</th>
				<th>AUTHOR_TEXT</th>
				<th>SOURCE_AUTHORITY</th>
				<th>TAXON_REMARKS</th>
				<th>SCIENTIFIC_NAME</th>				
				<th>nomenclatural_code</th>
			</tr>
		<cfloop query="getData">
			<tr>
				<td>#TAXON_NAME_ID#</td>
				<td>#PHYLUM#</td>
				<td>#PHYLCLASS#</td>
				<td>#PHYLORDER#</td>
				<td>#SUBORDER#</td>
				<td>#FAMILY#</td>
				<td>#SUBFAMILY#</td>
				<td>#TRIBE#</td>
				<td>#GENUS#</td>
				<td>#SUBGENUS#</td>
				<td>#SPECIES#</td>
				<td>#INFRASPECIFIC_RANK#</td>
				<td>#SUBSPECIES#</td>
				<td>#VALID_CATALOG_TERM_FG#</td>
				<td>#AUTHOR_TEXT#</td>
				<td>#SOURCE_AUTHORITY#</td>
				<td>#TAXON_REMARKS#</td>
				<td>#SCIENTIFIC_NAME#</td>
				<td>#nomenclatural_code#</td>
			</tr>
		</cfloop>
		</table>
	</cfoutput>
</cfif>