<cfinclude template="../includes/_pickHeader.cfm">
<cfparam name="url.taxonIdFld" default="">
<cfparam name="form.taxonIdFld" default="">
<cfparam name="url.taxonNameFld" default="">
<cfparam name="form.taxonNameFld" default="">
<cfparam name="url.formName" default="">
<cfparam name="form.formName" default="">
<cfparam name="url.scientific_name" default="">
<cfparam name="form.scientific_name" default="">
<cfparam name="url.keepValue" default="0">
<cfparam name="form.keepValue" default="0">
<!--- the opener's form and fields the pick fills in; only names, as they are written into script --->
<cfset variables.formName = form.formName>
<cfif len(variables.formName) EQ 0><cfset variables.formName = url.formName></cfif>
<cfset variables.taxonIdFld = form.taxonIdFld>
<cfif len(variables.taxonIdFld) EQ 0><cfset variables.taxonIdFld = url.taxonIdFld></cfif>
<cfset variables.taxonNameFld = form.taxonNameFld>
<cfif len(variables.taxonNameFld) EQ 0><cfset variables.taxonNameFld = url.taxonNameFld></cfif>
<cfloop list="formName,taxonIdFld,taxonNameFld" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfinclude template="../includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
</cfloop>
<!--- taxaPickOptional() in includes/ajax.js asks to keep the typed name when nothing matches, for hybrids and formulae --->
<cfset variables.keepValue = 0>
<cfif url.keepValue EQ 1 OR form.keepValue EQ 1>
	<cfset variables.keepValue = 1>
</cfif>
<cfset variables.scientific_name = form.scientific_name>
<cfif len(variables.scientific_name) EQ 0><cfset variables.scientific_name = url.scientific_name></cfif>
<cfif variables.scientific_name EQ "undefined"><cfset variables.scientific_name = ""></cfif>
<cfoutput>
	<script>
		/** Fill in the opener's taxon fields and close this window.
		 * @param taxonNameId the taxon_name_id of the picked taxon, or empty to clear the fields.
		 * @param scientificName the scientific name to show in the opener, or empty to clear the fields.
		 */
		function pickTaxon(taxonNameId, scientificName) {
			var form = opener.document.forms['#encodeForJavaScript(variables.formName)#'];
			form.elements['#encodeForJavaScript(variables.taxonIdFld)#'].value = taxonNameId;
			form.elements['#encodeForJavaScript(variables.taxonNameFld)#'].value = scientificName;
			if (taxonNameId == '') {
				form.elements['#encodeForJavaScript(variables.taxonNameFld)#'].focus();
			} else {
				form.elements['#encodeForJavaScript(variables.taxonNameFld)#'].style.background = '##8BFEB9';
			}
			self.close();
		}
	</script>
	<cfif len(variables.scientific_name) EQ 0>
		<form name="s" method="post" action="TaxaPick.cfm">
			<input type="hidden" name="formName" value="#encodeForHtmlAttribute(variables.formName)#">
			<input type="hidden" name="taxonIdFld" value="#encodeForHtmlAttribute(variables.taxonIdFld)#">
			<input type="hidden" name="taxonNameFld" value="#encodeForHtmlAttribute(variables.taxonNameFld)#">
			<input type="hidden" name="keepValue" value="#encodeForHtmlAttribute(variables.keepValue)#">
			<label for="scientific_name">Scientific Name</label>
			<input type="text" name="scientific_name" id="scientific_name" size="50">
			<br><input type="submit" class="lnkBtn" value="Search">
		</form>
		<cfinclude template="../includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
	<cfquery name="getTaxa" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT
				scientific_name,
				author_text,
				taxon_name_id,
				valid_catalog_term_fg
			FROM (
				SELECT
					scientific_name,
					author_text,
					taxon_name_id,
					valid_catalog_term_fg
				from
					taxonomy
				where
					UPPER(scientific_name) LIKE <cfqueryparam cfsqltype='CF_SQL_VARCHAR' value='#ucase(variables.scientific_name)#%'>
					OR
					UPPER(scientific_name || ' ' || author_text) LIKE <cfqueryparam cfsqltype='CF_SQL_VARCHAR' value='#ucase(variables.scientific_name)#%'>
				UNION
				SELECT
					a.scientific_name,
					a.author_text,
					a.taxon_name_id,
					a.valid_catalog_term_fg
				from
					taxonomy a
					left join taxon_relations on a.taxon_name_id = taxon_relations.taxon_name_id
					left join taxonomy b on taxon_relations.related_taxon_name_id = b.taxon_name_id
				where
					UPPER(B.scientific_name) LIKE <cfqueryparam cfsqltype='CF_SQL_VARCHAR' value='#ucase(variables.scientific_name)#%'>
					OR
					UPPER(B.scientific_name || ' ' || B.author_text) LIKE <cfqueryparam cfsqltype='CF_SQL_VARCHAR' value='#ucase(variables.scientific_name)#%'>
				UNION
				SELECT
					b.scientific_name,
					b.author_text,
					b.taxon_name_id,
					b.valid_catalog_term_fg
				from
					taxonomy a
					left join taxon_relations on a.taxon_name_id = taxon_relations.taxon_name_id
					left join taxonomy b on taxon_relations.related_taxon_name_id = b.taxon_name_id
				where
					UPPER(a.scientific_name) LIKE <cfqueryparam cfsqltype='CF_SQL_VARCHAR' value='#ucase(variables.scientific_name)#%'>
					OR
					UPPER(a.scientific_name || ' ' || a.author_text) LIKE <cfqueryparam cfsqltype='CF_SQL_VARCHAR' value='#ucase(variables.scientific_name)#%'>
			)
			where scientific_name is not null
			ORDER BY scientific_name
	</cfquery>
	<cfif getTaxa.recordcount EQ 1>
		<cfif getTaxa.valid_catalog_term_fg EQ "1">
			<script>
				pickTaxon('#encodeForJavaScript(getTaxa.taxon_name_id)#', '#encodeForJavaScript(getTaxa.scientific_name)#');
			</script>
		<cfelse>
			<a href="##" onClick="pickTaxon('#encodeForJavaScript(getTaxa.taxon_name_id)#', '#encodeForJavaScript(getTaxa.scientific_name)#'); return false;"><font color="##FF0000"><i>#encodeForHtml(getTaxa.scientific_name)#</i> #encodeForHtml(getTaxa.author_text)# (unaccepted)</font></a>
		</cfif>
	<cfelseif getTaxa.recordcount EQ 0>
		Nothing matched #encodeForHtml(variables.scientific_name)#. <a href="javascript:void(0);" onClick="pickTaxon('', '');">Try again</a><cfif variables.keepValue EQ 1>, or <a href="javascript:void(0);" onClick="self.close();">Keep if #encodeForHtml(variables.scientific_name)# is a hybrid or or uses a taxonomic formula</a> (i.e., "?", "cf.", "sp.", "ssp." ,"or")<cfelse>.</cfif>
	<cfelse>
		<cfloop query="getTaxa">
			<cfif getTaxa.valid_catalog_term_fg EQ "1">
				<br><a href="##" onClick="pickTaxon('#encodeForJavaScript(getTaxa.taxon_name_id)#', '#encodeForJavaScript(getTaxa.scientific_name)#'); return false;"><i>#encodeForHtml(getTaxa.scientific_name)#</i> #encodeForHtml(getTaxa.author_text)#</a>
			<cfelse>
				<br><a href="##" onClick="pickTaxon('#encodeForJavaScript(getTaxa.taxon_name_id)#', '#encodeForJavaScript(getTaxa.scientific_name)#'); return false;"><font color="##FF0000"><i>#encodeForHtml(getTaxa.scientific_name)#</i> #encodeForHtml(getTaxa.author_text)#(unaccepted)</font></a>
			</cfif>
		</cfloop>
	</cfif>
</cfoutput>
<cfinclude template="../includes/_pickFooter.cfm">
