<cfinclude template="../includes/_pickHeader.cfm">
<cfset title = "Cat Item Pick">
<cfparam name="url.collIdFld" default="">
<cfparam name="form.collIdFld" default="">
<cfparam name="url.CatNumStrFld" default="">
<cfparam name="form.CatNumStrFld" default="">
<cfparam name="url.formName" default="">
<cfparam name="form.formName" default="">
<cfparam name="url.oidType" default="">
<cfparam name="form.oidType" default="">
<cfparam name="url.oidNum" default="">
<cfparam name="form.oidNum" default="">
<cfparam name="url.collID" default="">
<cfparam name="form.collID" default="">
<cfparam name="form.agent_name" default="">
<!--- the opener's form and fields the pick fills in; only names, as they are written into script --->
<cfset variables.formName = form.formName>
<cfif len(variables.formName) EQ 0><cfset variables.formName = url.formName></cfif>
<cfset variables.collIdFld = form.collIdFld>
<cfif len(variables.collIdFld) EQ 0><cfset variables.collIdFld = url.collIdFld></cfif>
<cfset variables.CatNumStrFld = form.CatNumStrFld>
<cfif len(variables.CatNumStrFld) EQ 0><cfset variables.CatNumStrFld = url.CatNumStrFld></cfif>
<cfloop list="formName,collIdFld,CatNumStrFld" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfinclude template="../includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
</cfloop>
<!--- findCatalogedItem() in includes/ajax.js sends "undefined" for the search values its callers leave out --->
<cfloop list="oidType,oidNum,collID" index="searchName">
	<cfset variables[searchName] = form[searchName]>
	<cfif len(variables[searchName]) EQ 0><cfset variables[searchName] = url[searchName]></cfif>
	<cfif variables[searchName] EQ "undefined"><cfset variables[searchName] = ""></cfif>
</cfloop>
<cfif len(variables.oidType) EQ 0><cfset variables.oidType = "catalog_number"></cfif>
<cfquery name="ctcollection" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	select distinct(collection) from collection order by collection
</cfquery>
<cfquery name="ctOtherIdType" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" cachedwithin="#createtimespan(0,0,60,0)#">
	select distinct(other_id_type) FROM ctColl_Other_Id_Type ORDER BY other_Id_Type
</cfquery>
<cfoutput>
	<script>
		/** Fill in the opener's cataloged item fields with the picked item and close this window.
		 * @param collectionObjectId the collection_object_id of the picked cataloged item, or a comma separated list of them.
		 * @param catalogedItemLabel the text to show in the opener.
		 */
		function pickCatalogedItem(collectionObjectId, catalogedItemLabel) {
			var form = opener.document.forms['#encodeForJavaScript(variables.formName)#'];
			form.elements['#encodeForJavaScript(variables.collIdFld)#'].value = collectionObjectId;
			form.elements['#encodeForJavaScript(variables.CatNumStrFld)#'].value = catalogedItemLabel;
			self.close();
		}
	</script>
	<form name="findCatItem" method="post" action="findCatalogedItem.cfm">
		<input type="hidden" name="collIdFld" value="#encodeForHtmlAttribute(variables.collIdFld)#">
		<input type="hidden" name="CatNumStrFld" value="#encodeForHtmlAttribute(variables.CatNumStrFld)#">
		<input type="hidden" name="formName" value="#encodeForHtmlAttribute(variables.formName)#">
		<label for="collID">Collection</label>
		<select name="collID" id="collID" size="1">
			<option value="">Any</option>
			<cfloop query="ctcollection">
				<cfset selected = "">
				<cfif variables.collID EQ ctcollection.collection><cfset selected = 'selected="selected"'></cfif>
				<option #selected# value="#encodeForHtmlAttribute(ctcollection.collection)#">#encodeForHtml(ctcollection.collection)#</option>
			</cfloop>
		</select>
		<label for="oidType">Other ID Type</label>
		<select name="oidType" id="oidType" size="1">
			<option value="catalog_number">Catalog Number</option>
			<cfloop query="ctOtherIdType">
				<cfset selected = "">
				<cfif variables.oidType EQ ctOtherIdType.other_id_type><cfset selected = 'selected="selected"'></cfif>
				<option #selected# value="#encodeForHtmlAttribute(ctOtherIdType.other_id_type)#">#encodeForHtml(ctOtherIdType.other_id_type)#</option>
			</cfloop>
		</select>
		<label for="oidNum">Other ID Num</label>
		<input type="text" name="oidNum" id="oidNum" value="#encodeForHtmlAttribute(variables.oidNum)#">
		<table>
			<tr>
				<td>
					<label for="collector_role">Coll/Prep</label>
					<select name="collector_role" id="collector_role">
						<option value="c">collector</option>
						<option value="p">preparator</option>
					</select>
				</td>
				<td>
					<label for="agent_name">Agent</label>
					<input type="text" id="agent_name" name="agent_name" value="#encodeForHtmlAttribute(form.agent_name)#">
				</td>
			</tr>
		</table>
		<br>
		<input type="submit" value="Search" class="schBtn">
	</form>
	<cfif len(variables.oidNum) EQ 0>
		<cfinclude template="/includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
	<cfquery name="getItems" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="getItems_result">
		SELECT
			cat_num,
			collection,
			cataloged_item.collection_object_id,
			scientific_name
		FROM
			cataloged_item,
			identification,
			collection
			<cfif len(form.agent_name) gt 0>
				,collector,agent_name
			</cfif>
			<cfif variables.oidType is not "catalog_number">
				,coll_obj_other_id_num
			</cfif>
		WHERE
			cataloged_item.collection_object_id = identification.collection_object_id AND
			cataloged_item.collection_id=collection.collection_id and
			identification.accepted_id_fg = 1
			<cfif len(form.agent_name) gt 0>
				and cataloged_item.collection_object_id=collector.collection_object_id and
				collector.agent_id=agent_name.agent_id and
				upper(agent_name) like <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="%#ucase(form.agent_name)#%">
			</cfif>
			<cfif variables.oidType is "catalog_number">
				AND cat_num IN (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.oidNum#" list="yes">)
			<cfelse>
				AND cataloged_item.collection_object_id = coll_obj_other_id_num.collection_object_id
				AND other_id_type = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.oidType#">
				AND display_value IN (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.oidNum#" list="yes">)
			</cfif>
			<cfif len(variables.collID) gt 0>
				AND collection = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.collID#">
			</cfif>
		GROUP BY cat_num,
			collection,
			cataloged_item.collection_object_id,
			scientific_name
	</cfquery>
	<cfif getItems.recordcount EQ 0>
		-foundNothing-
	<cfelseif getItems.recordcount EQ 1>
		<script>
			pickCatalogedItem('#encodeForJavaScript(getItems.collection_object_id)#', '#encodeForJavaScript("#getItems.collection# #getItems.cat_num# (#getItems.scientific_name#)")#');
		</script>
	<cfelse>
		<p>
			<br><a href="##" onClick="pickCatalogedItem('#encodeForJavaScript(valuelist(getItems.collection_object_id))#', 'MULTIPLE'); return false;">Select All</a>
		</p>
		<cfloop query="getItems">
			<cfset variables.catalogedItemLabel = "#getItems.collection# #getItems.cat_num# (#getItems.scientific_name#)">
			<br><a href="##" onClick="pickCatalogedItem('#encodeForJavaScript(getItems.collection_object_id)#', '#encodeForJavaScript(variables.catalogedItemLabel)#'); return false;">#encodeForHtml(getItems.collection)# #encodeForHtml(getItems.cat_num)# #encodeForHtml(getItems.scientific_name)#</a>
		</cfloop>
	</cfif>
</cfoutput>
<cfinclude template="/includes/_pickFooter.cfm">
