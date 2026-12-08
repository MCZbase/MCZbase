<cfif len(#CGI.HTTP_REFERER#) is 0 OR #CGI.HTTP_REFERER# does not contain #Application.ServerRootUrl#>
	Illegal use of form.
	<cfabort>
</cfif>
<!--- opened by a GET link from specimen results with collection_object_id; save is posted from the report form --->
<cfset REQUEST_PARAMETERS = "action,collection_object_id">
<cfloop list="#REQUEST_PARAMETERS#" index="parameterName">
	<cfparam name="url.#parameterName#" default="">
	<cfparam name="form.#parameterName#" default="">
	<cfset variables[parameterName] = url[parameterName]>
	<cfif len(form[parameterName]) GT 0>
		<cfset variables[parameterName] = form[parameterName]>
	</cfif>
</cfloop>
<cfif len(variables.action) EQ 0>
	<cfset variables.action = "entryPoint">
</cfif>
<cfinclude template="/includes/_header.cfm">
<cfif NOT structKeyExists(variables,"recaptchaWidget")>
	<cfinclude template="/shared/component/captcha.cfc" runOnce="true">
</cfif>
<cfif NOT structKeyExists(variables,"clientAddress")>
	<cfinclude template="/shared/component/clientAddress.cfc" runOnce="true">
</cfif>
<!--- TODO: Bugzilla no longer accepts bugs by email, so this page no longer files a bug.  Replace its links from SpecimenResults.cfm and SpecimenResultsHTML.cfm with /info/bugs.cfm and remove this page; SpecimenResults.cfm is linked from the loan reminder emails, assess that use first. --->
<!--- Reports email curators and file Bugzilla bugs, so visitors who aren't logged in answer a CAPTCHA. --->
<cfset variables.needsCaptcha = NOT (isDefined("session.username") AND len(session.username) GT 0)>
<cfif variables.action is "entryPoint">
<cfset title="Report Data Problems">
<h2>Report Data Errors</h2>
<table>
<tr>
	<td colspan="2">
		All fields are optional. 
		<br>Include your email address if you would like us to contact you when the issue you submit has been addressed. 
		Your email address will <b>not</b> be released or publicly displayed on our site.
		<br>Scroll down to view the data you are reporting.
	</td>
</tr>

<cfif len(collection_object_id) GT 0>
	<!--- get summary data ---->
	<cfquery name="data" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		select 
			cataloged_item.collection_object_id id,
			scientific_name, 
			cat_num, 
			collection.collection, 
			higher_geog,
			spec_locality
		FROM
			cataloged_item,
			identification,
			collection,
			collecting_event,
			locality,
			geog_auth_rec
		WHERE
			cataloged_item.collection_object_id = identification.collection_object_id AND
			identification.accepted_id_fg = 1 AND
			cataloged_item.collection_id = collection.collection_id AND
			cataloged_item.collecting_event_id = collecting_event.collecting_event_id AND
			collecting_event.locality_id = locality.locality_id AND
			locality.geog_auth_rec_id = geog_auth_rec.geog_auth_rec_id AND
			cataloged_item.collection_object_id IN (<cfqueryparam list="yes" separator="," value="#collection_object_id#" cfsqltype="CF_SQL_DECIMAL">)
	</cfquery>
</cfif>
<cfoutput>
	<form name="bug" method="post" action="reportBadData.cfm">
		<input type="hidden" name="action" value="save">
		<input type="hidden" name="collection_object_id" value="#encodeForHtml(collection_object_id)#">
		<tr>
			<td valign="top">
				<strong>Name:</strong>&nbsp;<input type="text" name="reported_name" size="20">
				&nbsp;&nbsp;&nbsp;
				<strong>Email:</strong>&nbsp;<input type="text" name="user_email" size="30">
			</td>
		</tr>
		
		<tr>
			<td>
				<strong>Problem:</strong><br>
				<textarea name="suggested_solution" rows="6" cols="100"></textarea>		
			</td>
		</tr>
		
		<tr>
			<td>
				<strong>Remarks:</strong><br>
				<textarea name="user_remarks" rows="6" cols="100"></textarea></td>
		</tr>
		<cfif variables.needsCaptcha>
			<tr>
				<td>
					#recaptchaWidget()#
				</td>
			</tr>
		</cfif>
		<tr>
			
			<td align="center">
				<input type="submit" value="Submit Report" class="insBtn">	
			</td>
		</tr>
		<tr>
			<td>
			The following records will be reported. Uncheck any which you do not wish to include:<br>
			<a href="#Application.ServerRootUrl#/SpecimenResults.cfm?collection_object_id=#encodeForUrl(collection_object_id)#">
			View All Specimens</a>
			
				<table border>
					<tr>
						<td nowrap align="center"><strong>Report</strong></td>
						<td nowrap align="center"><strong>Catalog Number</strong></td>
						<td nowrap align="center"><strong>Scientific Name</strong></td>
						<td nowrap align="center"><strong>Higher Geog</strong></td>
						<td nowrap align="center"><strong>Locality</strong></td>
					</tr>
                                <cfset counter=0>
				<cfloop query="data">
                                     <cfset counter=counter+1>
					<tr>
						<td>
							<input type="checkbox" name="newCollObjId#counter#" value="#id#" checked>
						</td>
						<td>
							<a href="#Application.ServerRootUrl#/specimens/Specimen.cfm?collection_object_id=#id#">#collection# #cat_num#</a>
					    </td>
						<td>#scientific_name#</td>
						<td>#higher_geog#</td>
						<td>#spec_locality#</td>
					</tr>
				</cfloop>
				<input type="hidden" name="counter" value="#counter#">
				</table>
			</td>
		</tr>
	</form>
	</cfoutput>
</table>
</cfif>
<!------------------------------------------------------------>
<cfif action is "save">
	<cfset POSTED_FIELDS = "counter,reported_name,suggested_solution,user_email,user_remarks">
	<cfloop list="#POSTED_FIELDS#" index="parameterName">
		<cfparam name="form.#parameterName#" default="">
		<cfset variables[parameterName] = form[parameterName]>
	</cfloop>
	<cfif variables.needsCaptcha AND NOT isRecaptchaCorrect("info/reportBadData.cfm")>
		The "I'm not a robot" check was not completed. Please go back, reload the page, and try again.
		<cfabort>
	</cfif>
    <cfif isNumeric(counter) and counter gt 0>
         <cfset collection_object_id = "">
         <cfset separator = "">
         <cfloop from="1" to="#counter#" index="i">
             <cfif structKeyExists(form,"newCollObjId#i#")>
                <cfset col_obj_id = Form["newCollObjId" & i] >
                <cfset collection_object_id = "#collection_object_id##separator##col_obj_id#" >
                <cfset separator = ",">
             </cfif>
         </cfloop>
         <cfif separator EQ "">
            <cfoutput>
            <h2>No Records selected to annotate.</h2>
            </cfoutput>
            <cfabort>
         </cfif>
    <cfelse>
       <cfoutput>
       <h2>No Records selected to annotate.</h2>
       </cfoutput>
       <cfabort>
    </cfif>
    
    <cfquery name="data" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
        select 
            guid
        FROM
            #session.flatTableName#
        WHERE
            collection_object_id IN (<cfqueryparam list="yes" separator="," value="#collection_object_id#" cfsqltype="CF_SQL_DECIMAL">)
    </cfquery>
    <cfset guids = "">
    <cfset recordCount = 0>
    <cfloop query="data">
        <cfset recordCount = recordCount + 1>
        <cfset guids = guids & " " & data.guid>
    </cfloop>

<cfoutput>
[#guids#]
<cfset user_id=0>
<cfif isdefined("session.username") and len(session.username) gt 0>
	<cfquery name="isUser" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		SELECT user_id FROM cf_users WHERE username = <cfqueryparam value="#session.username#" cfsqltype="CF_SQL_VARCHAR" >
	</cfquery>
	<cfset user_id = isUser.user_id>
</cfif>
	<cfquery name="bugID" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		select max(bug_id) + 1 as id from cf_bugs
	</cfquery>
	<!--- strip out the crap....--->
	<cfset badStuff = "---a href,---script,[link,[url">
	<cfset concatSub = "#reported_name# #suggested_solution# #user_remarks# #user_email#">
	<cfset concatSub = replace(concatSub,"#chr(60)#","---","all")>
	
	<cfif #ucase(concatSub)# contains "invalidTag">
			Bug reports may not contain markup or script.
			<cfabort>
		</cfif>
	<cfloop list="#badStuff#" index="i">
		<cfif #ucase(concatSub)# contains #ucase(i)#>
			Bug reports may not contain markup or script.
			<cfabort>
		</cfif>
	</cfloop>
	<cfset specIRI = '#Application.ServerRootUrl#/SpecimenResults.cfm?collection_object_id=#encodeForUrl(collection_object_id)#'>
	<cfquery name="newBug" datasource="cf_dbuser">
		INSERT INTO cf_bugs (
			bug_id,
			user_id,
			reported_name,
			complaint,
			suggested_solution,
			user_remarks,
			user_email,
			submission_date)
		VALUES (
			<cfqueryparam value="#bugID.id#" cfsqltype="CF_SQL_DECIMAL">,
			<cfqueryparam value="#user_id#" cfsqltype="CF_SQL_DECIMAL">,
			<cfqueryparam value="#reported_name#" cfsqltype="CF_SQL_VARCHAR">,
			<cfqueryparam value="#specIRI#" cfsqltype="CF_SQL_VARCHAR">,
			<cfqueryparam value="#suggested_solution#" cfsqltype="CF_SQL_VARCHAR">,
			<cfqueryparam value="#user_remarks#" cfsqltype="CF_SQL_VARCHAR">,
			<cfqueryparam value="#user_email#" cfsqltype="CF_SQL_VARCHAR">,
			sysdate)				
	</cfquery>
	
	<!--- get the proper emails to report this to --->
    <!--- As of July 2018, MCZbase does not have any entries in collection_contacts for 'data quality'.  --->
    <!--- Issue reports are expected to be filtered through collections operations to relevant collections staff --->
	<cfquery name="whatEmails" datasource="user_login" username="#session.dbuser#" password="#decrypt(session.epw,cookie.cfid)#">
		select address from
			electronic_address,
			collection_contacts,
			cataloged_item
		WHERE
			electronic_address.agent_id = collection_contacts.contact_agent_id AND
			collection_contacts.collection_id = cataloged_item.collection_id AND
			<!--- TODO: Broken: ctelectronic_addr_type holds 'email', not 'e-mail', so this matches
				no row: whatEmails is empty, the report reaches Application.DataProblemReportEmail
				alone, and no collection contact is notified. --->
			address_type='e-mail' AND
			contact_role='data quality' AND
			cataloged_item.collection_object_id IN (<cfqueryparam list="yes" separator="," value="#collection_object_id#" cfsqltype="CF_SQL_DECIMAL">)
		GROUP BY address
	</cfquery>
	<cfset thisAddress = #Application.DataProblemReportEmail#><!--- always send data problems to SOMEONE, even if we don't 
		find additional contacts --->
	<cfloop query="whatEmails">
		<cfset thisAddress = "#thisAddress#,#address#">
	</cfloop>
	
	<cfmail to="#thisAddress#" subject="Arctos Bad Data Report" from="BadData@#Application.fromEmail#" type="html">
		<p>Reported Name: #reported_name# (Username: #session.username#) submitted a data report.</p>
		
		<p><a href="#specIRI#">Specimens</a></p>
		<p>#guids#</p>
		
		<P>Solution: #suggested_solution#</P>
		
		<P>Remarks: #user_remarks#</P>
		
		<P>Email: #user_email#</P>
	</cfmail>

     <!--- create a bugzilla bug from the bad data report --->
    <cfset complaint="#suggested_solution# #user_remarks#">
    <cfset summary=left(#complaint#,60)><!--- obtain the begining of the complaint as a bug summary --->
        <cfset bugzilla_mail="#Application.bugzillaToEmail#"><!--- address to access email_in.pl script --->
        <!--cfset bugzilla_user="#Application.bugzillaToEmail#"--><!--- bugs submitted by email can only come from a registered bugzilla user --->
        <!--cfset bugzilla_user="test@example.com"--><!-- bugzilla user for testing integration as bugreport@software can have alias resolution problems -->
        <cfset bugzilla_user="#Application.bugzillaFromEmail#"><!--- bugs submitted by email can only come from a registered bugzilla user --->
        <cfset bugzilla_component="Data">
        <cfset bugzilla_priority="@priority = P3">
        <cfset bugzilla_severity="@bug_severity = normal">
        <cfset newline= Chr(13) & Chr(10)>
        <cfmail to="#bugzilla_mail#" subject="#summary#" from="#bugzilla_user#" type="text">@rep_platform = PC
@op_sys = Linux
@product = MCZbase
@component = Data
@version = 2.5.1merge
#bugzilla_priority##newline#
#bugzilla_severity#

Bug report by: #reported_name# (Username: #session.username#)
Email: #user_email#
Complaint: #complaint#
SpecimenRecords: #guids#
#newline##newline#
        </cfmail>


	<div align="center">Your report has been successfully submitted.</div>
	<P align="center">Thank you for helping to improve the quality of our data.</p>
	<p align="center">
		<a href="/SpecimenResults.cfm?collection_object_id=#encodeForUrl(collection_object_id)#">Return</a>to these records.
	</p>
	<p align="center">
		<a href="/SpecimenSearch.cfm">New Specimen search</a>.
	</p>
</cfoutput>
</cfif>
<cfinclude template="/includes/_footer.cfm">
