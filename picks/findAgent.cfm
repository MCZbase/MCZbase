<cfinclude template="/includes/_pickHeader.cfm">
<cfparam name="url.agentIdFld" default="">
<cfparam name="form.agentIdFld" default="">
<cfparam name="url.agentNameFld" default="">
<cfparam name="form.agentNameFld" default="">
<cfparam name="url.formName" default="">
<cfparam name="form.formName" default="">
<cfparam name="url.agent_name" default="">
<cfparam name="form.agent_name" default="">
<!--- the opener's form and fields the pick fills in; only names, as they are written into script --->
<cfset variables.formName = form.formName>
<cfif len(variables.formName) EQ 0><cfset variables.formName = url.formName></cfif>
<cfset variables.agentIdFld = form.agentIdFld>
<cfif len(variables.agentIdFld) EQ 0><cfset variables.agentIdFld = url.agentIdFld></cfif>
<cfset variables.agentNameFld = form.agentNameFld>
<cfif len(variables.agentNameFld) EQ 0><cfset variables.agentNameFld = url.agentNameFld></cfif>
<cfloop list="formName,agentIdFld,agentNameFld" index="targetName">
	<cfif NOT REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables[targetName])>
		<cfoutput>This picker was opened without a valid #targetName#.</cfoutput>
		<cfinclude template="/includes/_pickFooter.cfm">
		<cfabort>
	</cfif>
</cfloop>
<cfset variables.agent_name = form.agent_name>
<cfif len(variables.agent_name) EQ 0><cfset variables.agent_name = url.agent_name></cfif>
<!--- Data Entry may look an agent up by its agent_id, and then shows the agent_id in the name field --->
<cfset variables.byAgentId = false>
<cfif ucase(variables.formName) EQ "DATAENTRY" AND REFind("^[0-9]+$", variables.agent_name)>
	<cfset variables.byAgentId = true>
</cfif>
<cfoutput>
	<script>
		/** Fill in the opener's agent fields with the picked agent and close this window.
		 * @param agentId the agent_id of the picked agent.
		 * @param agentName the name to show in the opener.
		 */
		function pickAgent(agentId, agentName) {
			var form = opener.document.forms['#encodeForJavaScript(variables.formName)#'];
			if (form == null) {
				form = opener.document.getElementById('#encodeForJavaScript(variables.formName)#');
			}
			form.elements['#encodeForJavaScript(variables.agentIdFld)#'].value = agentId;
			form.elements['#encodeForJavaScript(variables.agentNameFld)#'].value = agentName;
			form.elements['#encodeForJavaScript(variables.agentNameFld)#'].style.background = '##8BFEB9';
			window.opener.jQuery('##' + '#encodeForJavaScript(variables.agentIdFld)#').trigger('change');
			self.close();
		}
	</script>
	<cfif len(variables.agent_name) EQ 0>
		<form name="searchForAgent" action="findAgent.cfm" method="post">
			<label for="agent_name">Agent Name</label>
			<input type="text" name="agent_name" id="agent_name">
			<input type="submit"
				value="Search"
				class="lnkBtn"
				onmouseover="this.className='lnkBtn btnhov'"
				onmouseout="this.className='lnkBtn'">
			<input type="hidden" name="agentIdFld" value="#encodeForHtmlAttribute(variables.agentIdFld)#">
			<input type="hidden" name="agentNameFld" value="#encodeForHtmlAttribute(variables.agentNameFld)#">
			<input type="hidden" name="formName" value="#encodeForHtmlAttribute(variables.formName)#">
		</form>
	<cfelse>
		<cfquery name="getAgentId" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			SELECT
				preferred_agent_name.agent_name, agent.agent_id, agent.edited
			FROM
				preferred_agent_name
				JOIN agent_name on preferred_agent_name.agent_id = agent_name.agent_id
				JOIN agent on agent_name.agent_id = agent.agent_id
				LEFT JOIN person on agent.agent_id = person.person_id
			WHERE
				<cfif variables.byAgentId>
					preferred_agent_name.agent_id = <cfqueryparam value="#variables.agent_name#" cfsqltype="CF_SQL_DECIMAL">
				<cfelse>
					UPPER(agent_name.agent_name) LIKE <cfqueryparam value="%#ucase(variables.agent_name)#%" cfsqltype="CF_SQL_VARCHAR">
				</cfif>
				AND agent_type != 'verbatim agent'
			GROUP BY preferred_agent_name.agent_name, agent.agent_id, agent.edited
			ORDER BY preferred_agent_name.agent_name
		</cfquery>
		<cfif getAgentId.recordcount EQ 1>
			<cfif variables.byAgentId>
				<cfset variables.pickedName = getAgentId.agent_id>
			<cfelse>
				<cfset variables.pickedName = getAgentId.agent_name>
			</cfif>
			<script>
				pickAgent('#encodeForJavaScript(getAgentId.agent_id)#', '#encodeForJavaScript(variables.pickedName)#');
			</script>
		<cfelseif getAgentId.recordcount EQ 0>
			<cfset variables.searchAgain = "findAgent.cfm?formName=#encodeForUrl(variables.formName)#&agentIdFld=#encodeForUrl(variables.agentIdFld)#&agentNameFld=#encodeForUrl(variables.agentNameFld)#">
			Nothing matched <strong>#encodeForHtml(variables.agent_name)#</strong>.
			<br>
			<a href="#encodeForHtmlAttribute(variables.searchAgain)#">Search again.</a>
		<cfelse>
			<cfloop query="getAgentId">
				<br>
				<a href="##" onClick="pickAgent('#encodeForJavaScript(getAgentId.agent_id)#', '#encodeForJavaScript(getAgentId.agent_name)#'); return false;">#encodeForHtml(getAgentId.agent_name)# (#encodeForHtml(getAgentId.agent_id)#)</a> <cfif getAgentId.edited EQ 1>*</cfif>
			</cfloop>
		</cfif>
	</cfif>
</cfoutput>
<cfinclude template="/includes/_pickFooter.cfm">
