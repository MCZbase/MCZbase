<cfinclude template="/includes/_header.cfm">
	<div style="width: 56em; margin: 0 auto; padding: 2em 0 6em 0;">
<cfset title="Download Agreement">
<!--- make sure they have an account --->
<cfparam name="url.cnt" default="">
<cfparam name="form.cnt" default="">
<cfset variables.cnt = 0>
<cfif len(form.cnt) GT 0>
	<cfset variables.cnt = form.cnt>
<cfelseif len(url.cnt) GT 0>
	<cfset variables.cnt = url.cnt>
</cfif>
<cfparam name="url.tableName" default="">
<cfparam name="form.tableName" default="">
<cfparam name="form.action" default="">
<cfif len(form.tableName) GT 0>
	<cfset variables.tableName = form.tableName>
<cfelse>
	<cfset variables.tableName = url.tableName>
</cfif>
<cfif form.action EQ "continue">
	<cfset variables.action = "continue">
<cfelse>
	<cfset variables.action = "nothing">
</cfif>
<cfif not isdefined("session.username") OR len(#session.username#) is 0>
	<cfoutput>
		<span style="color: ##FF0000">You must be a registered user to download data!</span>  <br>
		Click <a href="/login.cfm">here</a> to log in or create a user account, then run your search again to download its results.
	</cfoutput>
	<cfinclude template="/includes/_footer.cfm">
	<cfabort>
</cfif>
<!--- Only this session's own specimen or taxonomy results table may be downloaded.  Logging in or a new
	session renames the session's tables, so a results page opened before then names a table that is no
	longer this session's; ask for the search to be run again rather than failing. --->
<cfset checkedTableName = "">
<cfif variables.tableName EQ session.SpecSrchTab OR variables.tableName EQ session.TaxSrchTab>
	<cfquery name="resultsTable" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#" result="resultsTable_result">
		SELECT count(*) AS ct
		FROM user_tables
		WHERE
			table_name = upper(<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.tableName#">)
	</cfquery>
	<cfif resultsTable.ct EQ 1>
		<cfset checkedTableName = variables.tableName>
	</cfif>
</cfif>
<cfif len(checkedTableName) EQ 0>
	<cfoutput>
		<p>There are no search results in your current session to download.  If you logged in after searching, or your session expired, please <a href="/Specimens.cfm">run your search again</a>, then use Download on its results.</p>
	</cfoutput>
	<cfinclude template="/includes/_footer.cfm">
	<cfabort>
</cfif>

<cfif variables.action is "nothing">
<cfquery name="getUserData" datasource="cf_dbuser">
	SELECT 
		cf_users.user_id,
		first_name,
		middle_name,
		last_name,
		affiliation,
		email
	FROM 
		cf_user_data left join cf_users on cf_user_data.user_id = cf_users.user_id 
	WHERE
		username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
</cfquery>
<cfoutput>
<table>

<form method="post" action="SpecimenResultsDownload.cfm" name="dlForm">
	<input type="hidden" name="tableName" value="#encodeForHtml(checkedTableName)#">
	
	<input type="hidden" name="action" value="continue">
	<input type="hidden" name="cnt" value="#encodeForHtml(variables.cnt)#">
	<tr>
		<td colspan="2"><span style="font-weight: bold; font-style: italic;">
			You must fill out this form before you may download data. Fields with a 
		    <input type="text" size="2" class="reqdClr"> 
		    background color are required.
	</span></td>
	</tr>
	<tr>
		<td align="right" width="20%">First Name</td>
		<td> <input type="text" name="first_name" value="#encodeForHtml(getUserData.first_name)#" class="reqdClr"></td>
	</tr>
	<tr>
		<td align="right">Middle Name</td>
		<td><input type="text" name="middle_name" value="#encodeForHtml(getUserData.middle_name)#"></td>
	</tr>
	<tr>
		<td align="right">Last Name</td>
		<td><input type="text" name="last_name" value="#encodeForHtml(getUserData.last_name)#" class="reqdClr"></td>
	</tr>
	<tr>
		<td align="right">Affiliation</td>
		<td><input type="text" name="affiliation" value="#encodeForHtml(getUserData.affiliation)#" class="reqdClr"></td>
	</tr>
	<tr>
		<td align="right">Purpose of Download</td>
		<cfquery name="ctPurpose" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			select * from ctdownload_purpose
		</cfquery>
		<td>
		<select name="download_purpose" size="1" class="reqdClr">
			<cfloop query="ctPurpose">
				<option value="#ctPurpose.download_purpose#">#ctPurpose.download_purpose#</option>
			</cfloop>
		</select>
		</td>
	</tr>
	<tr>
		<td align="right">Email</td>
		<td><input type="email" name="email" value="#encodeForHtml(getUserData.email)#"></td>
	</tr>
	<tr>
		<td align="right">File Format</td>
		<td>
			<select name="fileFormat" size="1">
				<option value="csv">CSV</option>
				<option value="text">tab-delimited text</option>
				<option value="xml">XML</option>
			</select>
		</td>
	</tr>
	<tr>
		<td colspan="2">
		These data are intended for use in education and research and may not be repackaged, redistributed, or sold in any form 
		without prior written consent from the Museum. Those wishing to include these data in analyses or reports must acknowledge 
		the provenance of the original data and notify the appropriate curator prior to publication. These are secondary data, and
		 their accuracy is not guaranteed. Citation of the data is no substitute for examination of specimens. The Museum and its staff 
		 are not responsible for loss or damages due to use of these data.
		</td>
		
	</tr>
	<tr>
		<td colspan="2">
		<input type="radio" name="agree" value="yes">
		<a href="javascript: void(0);" onClick="dlForm.agree[0].checked='true'"><font color="##00FF00" size="+1">I agree that the data that I am now downloading are for my own use 
and will not be repackaged, redistributed, or sold.</font></a>
		
		</td>
		
	</tr>
	<tr>
		<td colspan="2">
		
<input type="radio" name="agree" value="no" checked>
<a href="javascript: void(0);" onClick="dlForm.agree[1].checked='true'"><font color="##FF0000" size="+1">I
do not agree</font>.</a>
 
		</td>
		
	</tr>
	<tr>
		<td colspan="2" align="center">
		<input type="submit" value="Continue" 
			class="savBtn"
   			onmouseover="this.className='savBtn btnhov'" 
			onmouseout="this.className='savBtn'">
		</td>
		
	</tr>
</form>

</table>
</cfoutput>
</cfif>

<cfif variables.action is "continue">
	<cfparam name="form.first_name" default="">
	<cfparam name="form.middle_name" default="">
	<cfparam name="form.last_name" default="">
	<cfparam name="form.affiliation" default="">
	<cfparam name="form.download_purpose" default="">
	<cfparam name="form.fileFormat" default="">
	<cfparam name="form.agree" default="no">
	<cfset variables.first_name = form.first_name>
	<cfset variables.middle_name = form.middle_name>
	<cfset variables.last_name = form.last_name>
	<cfset variables.affiliation = form.affiliation>
	<cfset variables.download_purpose = form.download_purpose>
	<cfset variables.fileFormat = form.fileFormat>
	<cfset variables.agree = form.agree>
	<cfif len(#variables.first_name#) is 0 OR
		len(#variables.last_name#) is 0 OR
		len(#variables.download_purpose#) is 0 OR
		len(#variables.affiliation#) is 0>
		You haven't filled in all required values! Please use your browser's back button to try again.
		<cfabort>
	</cfif>
	<!--- The address is checked here as well as by type="email" on the input, since annotation
		and password recovery rely on it. --->
	<cfparam name="form.email" default="">
	<cfset variables.email = trim(form.email)>
	<cfif len(variables.email) GT 0 AND NOT isValid("email", variables.email)>
		The email address you entered is not a validly formed address. Please use your browser's back button to try again.
		<cfabort>
	</cfif>
	<!--- lookup user_id from session.username --->
	<cfquery name="getUserID" datasource="cf_dbuser">
		SELECT cf_users.user_id
		FROM cf_users
		WHERE
			username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
	</cfquery>
	<cfset variables.user_id = getUserID.user_id>
	<cfquery name="isUser" datasource="cf_dbuser">
		select * from cf_user_data where user_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.user_id#">
	</cfquery>
		<!---- already have a user_data entry ---->
		<cfif #isUser.recordcount# is 1>
			<cfquery name="upUser" datasource="cf_dbuser">
				UPDATE cf_user_data SET
					first_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.first_name#">,
					last_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.last_name#">,
					affiliation = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.affiliation#">
					<cfif len(#variables.middle_name#) gt 0>
						,middle_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.middle_name#">
					</cfif>
					<cfif len(variables.email) gt 0>
						,email = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.email#">
					</cfif>
				WHERE
					user_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.user_id#">
			</cfquery>
		</cfif>
		<cfif #isUser.recordcount# is not 1>
			<cfquery name="newUser" datasource="cf_dbuser">
				INSERT INTO cf_user_data (
					user_id,
					first_name,
					last_name,
					affiliation
					<cfif len(#variables.middle_name#) gt 0>
						,middle_name
					</cfif>
					<cfif len(variables.email) gt 0>
						,email
					</cfif>
					)
				VALUES (
					<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.user_id#">,
					<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.first_name#">,
					<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.last_name#">,
					<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.affiliation#">
					<cfif len(#variables.middle_name#) gt 0>
						,<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.middle_name#">
					</cfif>
					<cfif len(variables.email) gt 0>
						,<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.email#">
					</cfif>
					)
			</cfquery>
		</cfif>
	<!--- if they agree to the terms, send them to their download --->
	<cfif #variables.agree# is "yes">
		<cfquery name="cols" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			select 
				user_tab_cols.column_name 
			from 
				user_tab_cols
				left outer join 
					cf_spec_res_cols on 
					(upper(user_tab_cols.column_name) = upper(cf_spec_res_cols.column_name)) 
			where 
				upper(table_name)=upper(<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#checkedTableName#">) 
			order by DISP_ORDER
		</cfquery>
		<cfquery name="getData" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
			select * from #checkedTableName#
		</cfquery>
		<cfquery name="dl" datasource="cf_dbuser">
		INSERT INTO cf_download (
			user_id,
			download_purpose,
			download_date,
			num_records,
			agree_to_terms)
		VALUES (
			<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.user_id#">,
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.download_purpose#">,
			sysdate,
			nvl(<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#getData.recordcount#">,0),
			<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.agree#">)
	</cfquery>
		<cfset ac = valuelist(cols.column_name)>
		<!--- strip internal columns --->
		<cfif ListFindNoCase(ac,'COLLECTION_OBJECT_ID')>
				<cfset ac = ListDeleteAt(ac, ListFindNoCase(ac,'COLLECTION_OBJECT_ID'))>
		</cfif>
		<cfif ListFindNoCase(ac,'CUSTOMIDINT')>
			<cfset ac = ListDeleteAt(ac, ListFindNoCase(ac,'CUSTOMIDINT'))>
		</cfif>
		<cfif ListFindNoCase(ac,'COLLECTION_ID')>
			<cfset ac = ListDeleteAt(ac, ListFindNoCase(ac,'COLLECTION_ID'))>
		</cfif>
		<cfif ListFindNoCase(ac,'TAXON_NAME_ID')>
			<cfset ac = ListDeleteAt(ac, ListFindNoCase(ac,'TAXON_NAME_ID'))>
		</cfif>
		<cfif ListFindNoCase(ac,'COLLECTION_CDE')>
			<cfset ac = ListDeleteAt(ac, ListFindNoCase(ac,'COLLECTION_CDE'))>
		</cfif>
		<cfif ListFindNoCase(ac,'INSTITUTION_ACRONYM')>
			<cfset ac = ListDeleteAt(ac, ListFindNoCase(ac,'INSTITUTION_ACRONYM'))>
		</cfif>
		
		
		<cfset fileDir = "#Application.webDirectory#">
		
		<!--- add one and only one line break back onto the end --->
		
		<cfoutput>
			<cfset variables.encoding="UTF-8">
			<cfif #variables.fileFormat# is "csv">
				<cfset fname = "MCZbaseData_#session.DownloadFileID#.csv">
				<cfset variables.fileName="#Application.webDirectory#/download/#fname#">
				<cfset header=trim(ac)>
				<cfscript>
					variables.joFileWriter = createObject('Component', '/component.FileWriter').init(variables.fileName, variables.encoding, 32768);
					variables.joFileWriter.writeLine(header); 
				</cfscript>
				<cfloop query="getData">
					<cfset oneLine = "">
					<cfloop list="#ac#" index="c">
						<cfset thisData = evaluate(c)>
						<cfif c is "MEDIA">
							<cfset thisData='#application.serverRootUrl#/MediaSearch.cfm?collection_object_id=#collection_object_id#'>
						</cfif>
					    <cfif #c# is "BEGAN_DATE" or #c# is "ENDED_DATE">
							<cfset thisData=dateformat(thisData,"yyyy-mm-dd")>
						</cfif>
						<cfif len(oneLine) is 0>
							<cfset oneLine = '"#thisData#"'>
						<cfelse>
							<cfset thisData=replace(thisData,'"','""','all')>
							<cfset oneLine = '#oneLine#,"#thisData#"'>
						</cfif>
					</cfloop>
					<cfset oneLine = trim(oneLine)>
					<cfscript>
						variables.joFileWriter.writeLine(oneLine);
					</cfscript>
				</cfloop>
				<cfscript>	
					variables.joFileWriter.close();
				</cfscript>
				<cflocation url="/download.cfm?file=#fname#" addtoken="false">
				<a href="/download/#fname#">Click here if your file does not automatically download.</a>
			<cfelseif #variables.fileFormat# is "text">
				<cfset fname = "ArctosData_#session.DownloadFileID#.txt">
				<cfset variables.fileName="#Application.webDirectory#/download/#fname#">
				<cfset header = replace(ac,",","#chr(9)#","all")>
				<cfset header=#trim(header)#>
				<cfscript>
					variables.joFileWriter = createObject('Component', '/component.FileWriter').init(variables.fileName, variables.encoding, 32768);
					variables.joFileWriter.writeLine(header); 
				</cfscript>
				<cfloop query="getData">
					<cfset oneLine = "">
					<cfloop list="#ac#" index="c">
						<cfset thisData = #evaluate(c)#>
						<cfif c is "MEDIA">
							<cfset thisData='#application.serverRootUrl#/MediaSearch.cfm?collection_object_id=#collection_object_id#'>
						</cfif>
						<cfif #c# is "BEGAN_DATE" or #c# is "ENDED_DATE">
							<cfset thisData=dateformat(thisData,"yyyy-mm-dd")>
						</cfif>						
						<cfif len(#oneLine#) is 0>
							<cfset oneLine = '#thisData#'>
						<cfelse>
							<cfset oneLine = '#oneLine##chr(9)##thisData#'>
						</cfif>
					</cfloop>
					<cfset oneLine = trim(oneLine)>
					<cfscript>
						variables.joFileWriter.writeLine(oneLine);
					</cfscript>
				</cfloop>
				<cfscript>	
					variables.joFileWriter.close();
				</cfscript>
				<cflocation url="/download.cfm?file=#fname#" addtoken="false">
				<a href="/download/#fname#">Click here if your file does not automatically download.</a>
			
			<cfelseif #variables.fileFormat# is "xml">
				<cfset fname = "MCZbaseData_#session.DownloadFileID#.xml">
				<cfset variables.fileName="#Application.webDirectory#/download/#fname#">
				<cfset header = "<result>">
				<cfscript>
					variables.joFileWriter = createObject('Component', '/component.FileWriter').init(variables.fileName, variables.encoding, 32768);
					variables.joFileWriter.writeLine(header); 
				</cfscript>
				<cfloop query="getData">
					<cfset oneLine = "<record>">
					<cfloop list="#ac#" index="c">
						<cfset thisData = #evaluate(c)#>
						<cfif c is "MEDIA">
							<cfset thisData='#application.serverRootUrl#/MediaSearch.cfm?collection_object_id=#collection_object_id#'>
						</cfif>
						<cfif #c# is "BEGAN_DATE" or #c# is "ENDED_DATE">
							<cfset thisData=dateformat(thisData,"yyyy-mm-dd")>
						</cfif>						
						<cfif len(#oneLine#) is 0>
							<cfset oneLine = '<#c#>#xmlformat(thisData)#</#c#>'>
						<cfelse>
							<cfset oneLine = '#oneLine#<#c#>#xmlformat(thisData)#</#c#>'>
						</cfif>
					</cfloop>
					<cfset oneLine = "#oneLine#</record>">
					<cfset oneLine = trim(oneLine)>
					<cfscript>
						variables.joFileWriter.writeLine(oneLine);
					</cfscript>
				</cfloop>
				<cfset oneLine = "</result>">				
				<cfscript>	
					variables.joFileWriter.writeLine(oneLine);
					variables.joFileWriter.close();
				</cfscript>
				<cflocation url="/download.cfm?file=#fname#" addtoken="false">
				<a href="/download/#fname#">Click here if your file does not automatically download.</a>
			<cfelse>
				That file format doesn't seem to be supported yet!
			</cfif>
		</cfoutput>
	</cfif>
	<cfif #variables.agree# is "no">
		<cfoutput>
		You must agree to the terms of usage to download these data.
		<ul>
			<li>New <a href="/SpecimenSearch.cfm" style="background-color: ##99ccff;padding: 2px 5px; margin: 0 3px;">Specimen Search</a>.</li>
			<li>Use your browser's back button or click <a href="javascript: history.back();">here</a> 
				if you wish to agree to the terms and proceed with the download.</li>
			<li>Email <a href="mailto: #Application.bugReportEmail#">#Application.bugReportEmail#</a> if you wish to discuss the terms of
				usage.</li>
		</ul>
		<br>
		<br>
		</cfoutput>
	</cfif>
</cfif>
                                </div>
<cfinclude template="/includes/_footer.cfm">
