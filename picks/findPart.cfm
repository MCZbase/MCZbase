<cfinclude template="../includes/_pickHeader.cfm">
<cfparam name="url.partFld" default="">
<cfparam name="form.partFld" default="">
<cfparam name="url.collCde" default="">
<cfparam name="form.collCde" default="">
<cfparam name="url.part_name" default="">
<cfparam name="form.part_name" default="">
<!--- the id of the opener's field the pick fills in; only a name, as it is written into script --->
<cfset variables.partFld = form.partFld>
<cfif len(variables.partFld) EQ 0><cfset variables.partFld = url.partFld></cfif>
<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables.partFld)>
	This picker was opened without a valid partFld.
	<cfinclude template="../includes/_pickFooter.cfm">
	<cfabort>
</cfif>
<cfset variables.collCde = form.collCde>
<cfif len(variables.collCde) EQ 0><cfset variables.collCde = url.collCde></cfif>
<cfset variables.part_name = form.part_name>
<cfif len(variables.part_name) EQ 0><cfset variables.part_name = url.part_name></cfif>
<cfoutput>
	<script>
		/** Fill in the opener's part name field with the picked part name and close this window.
		 * @param partName the picked part name.
		 */
		function pickPart(partName) {
			opener.document.getElementById('#encodeForJavaScript(variables.partFld)#').value = partName;
			self.close();
		}
	</script>
	<form name="s" action="findPart.cfm" method="post">
		<br><label for="part_name">Part Name:</label> <input type="text" name="part_name" id="part_name" value="#encodeForHtmlAttribute(variables.part_name)#">
		<br><input type="submit" value="Find Matches">
		<input type="hidden" name="collCde" value="#encodeForHtmlAttribute(variables.collCde)#">
		<input type="hidden" name="partFld" value="#encodeForHtmlAttribute(variables.partFld)#">
	</form>
	<cfif len(variables.part_name) GT 0>
		<cfquery name="gp" datasource="uam_god">
			select
				part_name
			from
				ctspecimen_part_name,
				ctspecimen_part_list_order
			where
				ctspecimen_part_name.collection_cde=trim(<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.collCde#">) and
				ctspecimen_part_name.part_name =  ctspecimen_part_list_order.partname (+) and
				upper(part_name) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(variables.part_name)#%">
			order by partname, part_name
		</cfquery>
		<cfif gp.recordcount EQ 0>Nothing Found</cfif>
		<cfloop query="gp">
			<br><a href="##" onClick="pickPart('#encodeForJavaScript(gp.part_name)#'); return false;">#encodeForHtml(gp.part_name)#</a>
		</cfloop>
	</cfif>
</cfoutput>
<cfinclude template="../includes/_pickFooter.cfm">
