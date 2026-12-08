<!--- shared/loginFunctions.cfm login and session initiation functions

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

--->
<!----------------------------------------------------------->
<!---
	currentCfid the CFID of the current session, which keys the encryption of session.epw.

	@return session.cfid, which after sessionRotate at login is already the new id while cookie.cfid
		still holds the old one until the next request; cookie.cfid if the session has no cfid.
--->
<cffunction name="currentCfid" output="false" returntype="string">
	<cfif structKeyExists(session, "cfid") AND len(session.cfid) GT 0>
		<cfreturn session.cfid>
	</cfif>
	<cfreturn cookie.cfid>
</cffunction>
<!----------------------------------------------------------->
<cffunction name="setDbUser" output="true" returntype="boolean">
	<cfargument name="portal_id" type="string" required="false" default="">
	<!--- portal id may be provided from cf_users.exclusive_collection_id, obtained in initSession in getPrefs query --->
	
	<cfif len(arguments.portal_id) is 0 or not isnumeric(arguments.portal_id)>
		<cfset arguments.portal_id=0>
	</cfif>
	<!--- get the information for the portal --->
	<cfif session.roles does not contain "coldfusion_user">
		<!--- cached, as every new anonymous session, including each visit from a crawler that keeps no
			cookies, asks for the same row; a change to cf_collection applies within ten minutes --->
		<cfquery name="portalInfo" datasource="cf_dbuser" result="portalInfo_result" cachedWithin="#createTimeSpan(0,0,10,0)#">
			select * from cf_collection 
			where cf_collection_id = <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#portal_id#">
		</cfquery>
		<cfset session.dbuser=portalInfo.dbusername>
		<cfset session.epw = encrypt(portalInfo.dbpwd,currentCfid())>
		<cfset session.flatTableName = "filtered_flat">
	<cfelse>
		<cfset session.flatTableName = "flat">
	</cfif>
	<cfset session.portal_id=portal_id>
	<!--- set application-wide display parameters into session --->
	<!--- NOTE the option exists to use fields from cf_collection to set these values on a per user basis 
		based on cf_users.exclusive_collection_id, but we aren't currently doing this --->
	<cfset session.header_color = Application.header_color>
	<cfset session.header_image =  Application.header_image>
	<cfset session.header_image_alt = Application.header_image_alt>
	<cfset session.header_image_class = Application.header_image_class>
	<cfset session.collection_url =  Application.collection_url>
	<cfset session.collectionlinkcolor = Application.collectionlinkcolor>
	<cfset session.collection_link_text =  Application.collection_link_text>
	<cfset session.institution_url =  Application.institution_url>
	<cfset session.institution_link_text =  Application.institution_link_text>
	<cfset session.institutionlinkcolor = Application.institutionlinkcolor>
	<cfset session.meta_description =  Application.meta_description>
	<cfset session.meta_keywords =  Application.meta_keywords>
	<cfset session.stylesheet =  Application.stylesheet>
	<cfset session.header_credit = "">
	<!--- NOTE: old_ values below are for use on the old includes/_header.cfm page, values above are shared or for redesigned shared/_header.cfm page --->
	<cfset session.old_header_color = Application.old_header_color>
	<cfset session.old_institutionlinkcolor = Application.old_institutionlinkcolor>
	<cfset session.old_institution_link_text =  Application.old_institution_link_text>
	<cfset session.old_collectionlinkcolor = Application.old_collectionlinkcolor >
	<cfset session.old_collection_link_text = Application.old_collection_link_text >
	<cfset session.old_header_image = Application.old_header_image>
	<cfset session.old_header_image = Application.old_header_image>
	<cfreturn true>
</cffunction>
<!----------------------------------------------------------->
<!---
	localReturnPath check a page to return to after logging in, so the login can only send the user
	to a page on this site (CWE-601).

	@param target a path, or a URL starting with Application.serverRootUrl.
	@return the site relative path and query string, without CFID and CFTOKEN, or an empty string if
		the target is not a page on this site, or is the login page or an error page.
--->
<cffunction name="localReturnPath" output="false" returntype="string">
	<cfargument name="target" type="string" required="yes">
	<cfset var path = trim(arguments.target)>
	<cfset var basePath = "">
	<cfset var queryString = "">
	<cfif len(path) GT len(Application.serverRootUrl) AND left(path, len(Application.serverRootUrl)) EQ Application.serverRootUrl>
		<cfset path = mid(path, len(Application.serverRootUrl) + 1, len(path))>
	</cfif>
	<!--- // and /\ are read by browsers as a link to another host --->
	<cfif left(path, 1) NEQ "/" OR left(path, 2) EQ "//" OR find("\", path) GT 0 OR REFind("[[:cntrl:]]", path) GT 0>
		<cfreturn "">
	</cfif>
	<cfif REFindNoCase("^/(login\.cfm|errors/)", path) GT 0>
		<cfreturn "">
	</cfif>
	<cfif find("?", path) GT 0>
		<cfset basePath = left(path, find("?", path) - 1)>
		<cfset queryString = mid(path, find("?", path) + 1, len(path))>
		<cfset queryString = REReplaceNoCase(queryString, "(^|&)(CFID|CFTOKEN)=[^&]*", "", "all")>
		<cfset queryString = REReplace(REReplace(queryString, "&{2,}", "&", "all"), "^&+|&+$", "", "all")>
		<cfset path = basePath>
		<cfif len(queryString) GT 0>
			<cfset path = "#basePath#?#queryString#">
		</cfif>
	</cfif>
	<cfreturn path>
</cffunction>
<!----------------------------------------------------------->
<!---
	noteLoginFailure count a failed login with the login throttle, where the calling page includes it
	(/shared/component/loginThrottle.cfc, with /shared/component/clientAddress.cfc).

	@param username the username typed.
--->
<cffunction name="noteLoginFailure" output="false" returntype="void">
	<cfargument name="username" type="string" required="yes">
	<cfif isDefined("recordLoginFailure") AND isDefined("clientAddress")>
		<cfset recordLoginFailure(arguments.username, clientAddress())>
	</cfif>
</cffunction>
<!----------------------------------------------------------->
<cffunction name="initSession" output="true" returntype="boolean">
	<cfargument name="username" type="string" required="false" default="">
	<cfargument name="pwd" type="string" required="false" default="">
	<cfargument name="gotopage" type="string" required="false" default="">
	<!--- carried through a failed login, so the retry still returns to the page --->
	<cfset var returnParam = "">
	<cfif len(arguments.gotopage) GT 0>
		<cfset returnParam = "&gotopage=#encodeForURL(arguments.gotopage)#">
	</cfif>
	<cfset var sessionKey = "">
	<cfoutput>
	<!------------------------ logout ------------------------------------>
	<!--- keep ColdFusion's own keys (cfid, cftoken, sessionid, urltoken), which identify the session,
		and sessionReturned, so Application.cfc counts the session as returning only once --->
	<cfloop list="#structKeyList(session)#" index="sessionKey">
		<cfif NOT listFindNoCase("cfid,cftoken,sessionid,urltoken,sessionReturned", sessionKey)>
			<cfset structDelete(session, sessionKey)>
		</cfif>
	</cfloop>
	<cflogout>
	<!--- Names the session's download and report files, which are served as static files without
		a session check: random, so the names can't be guessed and don't reveal the session cookies. --->
	<cfset session.DownloadFileID = lcase(left(hash(generateSecretKey("AES", 256), "SHA-256"), 32))>
	<cfset session.DownloadFileName = "MCZbaseData_#session.DownloadFileID#.txt">
	<cfset session.roles="public">
	<cfset session.showObservations="">
	<cfset session.result_sort="">
	<cfset session.username="">
	<cfset session.myAgentId="">
	<cfset session.killrow="0">
	<cfset session.searchBy="">
	<cfset session.fancyCOID="">
	<cfset session.last_login="">
	<cfset session.customOtherIdentifier="">
	<cfset session.displayrows="20">
	<cfset session.resultColumnList="">
	<cfset session.schParam = "">
	<cfset session.target=''>
	<cfset session.block_suggest=1>
	<cfset session.meta_description=''>
	<!--- cookie.cftoken may be a uuid, table names need to be limited to 30 characters --->
	<cfset rand = RandRange(0,9999)>
	<cfset lenTaken = len("MediaSrch#cookie.cfid#_#rand#_")>
	<cfset DBOBJECTNAME_MAX_LEN = 30>
	<cfset maxavailable = DBOBJECTNAME_MAX_LEN - lenTaken>
	<!--- prefered way of shortening a hash is to truncate on right, reencode cookie.cftoken from hex to base64 (reduces to 22 characters), then truncate that --->
	<!--- if cookie.cftoken is an integer, this will change it to a shorter alphanumeric string which likely wont be long enought to need to be truncated --->
	<cfset reencodedToken = binaryencode(binarydecode(replace(cookie.cftoken,"-","","All"),"Hex"),"Base64Url")>
	<!--- Base64Url is ^[A-Za-z0-9_-]+$, oracle table names are ^[A-Za-z0-9_#\$]+$, so replace - with # --->
	<cfset reencodedToken = replace(reencodedToken,"-","##","All")>
	<!--- but this gets used as a coldfusion variable name so it needs to be letters, numbers, and underscores only --->
	<cfset reencodedToken = replace(reencodedToken,"##","_","All")>
	<!--- truncate to max available characters --->
	<cfset temp=cookie.cfid & '_' & left(replace(reencodedToken,"-",""),maxavailable) & '_' & rand>
	<!--- These names are interpolated into SQL, including DDL, and cookie.cfid arrives from the browser:
		keep only the characters a server issued CFID contains, so the names are plain identifiers. --->
	<cfset temp = REReplace(temp, "[^A-Za-z0-9_]", "", "all")>
	<cfset session.reencodedToken = reencodedToken>
	<cfset session.SpecSrchTab="SpecSrch" & temp>
	<cfset session.MediaSrchTab="MediaSrch" & temp>
	<cfset session.TaxSrchTab="TaxSrch" & temp>
	<cfset session.exclusive_collection_id="">
	<cfset session.mczmediafail=0>
	<cfset session.specimens_default_action="fixedSearch">
	<cfset session.specimens_pin_guid="0">
	<cfset session.specimens_pagesize="25">
	<cfset session.gridenablemousewheel = "true">
	<cfset session.gridscrolltotop = "true">
	<!--- determine which git branch is currently checked out --->
	<cftry>
		<!--- assuming a git repository and readable by coldfusion, determine the checked out branch by reading HEAD --->
		<cfset gitBranch = trim(fileRead("#Application.webDirectory#/.git/HEAD"))>
	<cfcatch>
		<cfset gitBranch = "unknown">
	</cfcatch>
	</cftry>
	<cfset Session.gitBranch = gitBranch>

	<!---------------------------- login ------------------------------------------------>
	<cfif len(arguments.username) gt 0 and len(arguments.pwd) gt 0>
		<cfquery name="checkUser" datasource="uam_god">
			SELECT count(*) as ct
			FROM cf_users 
				LEFT JOIN dba_users on upper(cf_users.username)=upper(dba_users.username)
			WHERE upper(cf_users.username) = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ucase(username)#">
				and (dba_users.username is null or 
                (
				        dba_users.default_tablespace = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#Application.allowed_tablespace#">
						  and ( dba_users.profile = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#Application.allowed_profile#"> or dba_users.user_id < 100 )
					 )
            )
		</cfquery>
		<cfif checkUser.ct NEQ 1>
			<cfset session.username = "">
			<cfset session.epw = "">
			<cfset noteLoginFailure(username)>
			<cflocation url="/login.cfm?badPW=true&username=#encodeForURL(username)##returnParam#" addtoken="false">
		</cfif>
		<cfquery name="getPrefs" datasource="cf_dbuser">
			select * 
			from cf_users 
			where 
				username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#username#"> 
				and password = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#hash(pwd)#">
		</cfquery>
		<cfif getPrefs.recordcount is 0>
			<cfset session.username = "">
			<cfset session.epw = "">
			<cfset noteLoginFailure(username)>
			<cflocation url="/login.cfm?badPW=true&username=#encodeForURL(username)##returnParam#" addtoken="false">
		</cfif>
		<!--- The password is checked against cf_users, not the database, so a locked database account must be
			refused here, or its user could still log in and use the pages that do not query as the user. --->
		<cfquery name="getAccountStatus" datasource="uam_god">
			SELECT account_status
			FROM dba_users
			WHERE username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ucase(getPrefs.username)#">
		</cfquery>
		<cfif getAccountStatus.recordcount EQ 1 AND findNoCase("LOCKED", getAccountStatus.account_status) GT 0>
			<cfset session.username = "">
			<cfset session.epw = "">
			<cfset noteLoginFailure(username)>
			<cflocation url="/login.cfm?locked=true&username=#encodeForURL(username)##returnParam#" addtoken="false">
		</cfif>
		<!--- A new session id once the password is accepted, so an id planted in the browser before login
			(session fixation, CWE-384) is useless afterwards.  The session's data moves to the new id.
			Anything encrypted with the id below uses currentCfid(), the new one; cookie.cfid still holds
			the old one until the browser's next request. --->
		<cfset sessionRotate()>
		<!--- onRequestStart gave the full lifetime to the session replaced here, not to the new one --->
		<cfset session.setMaxInactiveInterval(javaCast("long", Application.SESSION_SECONDS))>
		<cfif isDefined("recordLoginSuccess")>
			<cfset recordLoginSuccess(username)>
		</cfif>
		<cfset session.username=username>
		<cfquery name="dbrole" datasource="uam_god">
			select upper(granted_role) role_name
			from
				dba_role_privs,
				cf_ctuser_roles
			where
				upper(dba_role_privs.granted_role) = upper(cf_ctuser_roles.role_name) and
				upper(grantee) = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#ucase(getPrefs.username)#">
		</cfquery>
		<cfset session.roles = valuelist(dbrole.role_name)>
		<cfset session.roles=listappend(session.roles,"public")>
		<cfset session.last_login = "#getPrefs.last_login#">
		<cfset session.displayrows = "#getPrefs.displayRows#">
		<cfset session.showObservations = "#getPrefs.showObservations#">
		<cfset session.resultcolumnlist = "#getPrefs.resultcolumnlist#">
		<cfset session.specimens_default_action = "#getPrefs.specimens_default_action#">
		<cfset session.specimens_pin_guid = "#getPrefs.specimens_pin_guid#">
		<cfset session.specimens_pagesize = "#getPrefs.specimens_pagesize#">
		<cfset session.gridenablemousewheel = "#getPrefs.gridenablemousewheel#">
		<cfset session.gridscrolltotop = "#getPrefs.gridscrolltotop#">
		<cfif len(getPrefs.fancyCOID) gt 0>
			<cfset session.fancyCOID = getPrefs.fancyCOID>
		<cfelse>
			<cfset session.fancyCOID = "">
		</cfif>
		<cfif len(getPrefs.block_suggest) gt 0>
			<!---cfset session.block_suggest = getPrefs.block_suggest--->
			<cfset session.block_suggest = 1>
		</cfif>
		<cfif len(getPrefs.result_sort) gt 0>
			<cfset session.result_sort = getPrefs.result_sort>
		<cfelse>
			<cfset session.result_sort = "">
		</cfif>
		<cfif len(getPrefs.CustomOtherIdentifier) gt 0>
			<!--- a stored type no longer in the code table, or set before types were checked, is dropped --->
			<cfquery name="knownType" datasource="uam_god" result="knownType_result">
				SELECT other_id_type
				FROM ctcoll_other_id_type
				WHERE other_id_type = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#getPrefs.CustomOtherIdentifier#">
			</cfquery>
			<cfset session.customOtherIdentifier = "">
			<cfif knownType.recordcount GT 0>
				<cfset session.customOtherIdentifier = getPrefs.CustomOtherIdentifier>
			</cfif>
		<cfelse>
			<cfset session.customOtherIdentifier = "">
		</cfif>
		<cfif getPrefs.bigsearchbox is 1>
			<cfset session.searchBy="bigsearchbox">
		<cfelse>
			<cfset session.searchBy="">
		</cfif>
		<cfif getPrefs.killRow is 1>
			<cfset session.killRow=1>
		<cfelseif getPrefs.killRow is 2>
			<cfset session.killRow=2>
		<cfelse>
			<cfset session.killRow=0>
		</cfif>
		<cfset session.locSrchPrefs=getPrefs.locSrchPrefs>
		<cfquery name="logLog" datasource="cf_dbuser">
			update cf_users 
			set last_login = sysdate 
			where username = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
		</cfquery>
		<cfif listcontainsnocase(session.roles,"coldfusion_user")>
			<cfset session.dbuser = "#getPrefs.username#">
			<cfset session.epw = encrypt(pwd,currentCfid())>
			<cftry>
				<cfquery name="ckUserName" datasource="uam_god">
					select agent_id 
					from agent_name 
					where agent_name = <cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#session.username#">
						and agent_name_type = 'login'
				</cfquery>
				<cfcatch>
					<div class="error">
						Your Oracle login has issues. Contact a DBA.
					</div>
					<cfabort>
				</cfcatch>
			</cftry>
			<cfif len(ckUserName.agent_id) is 0>
				<div class="error">
					You must have an agent_name of type login that matches your Arctos username.
				</div>
				<cfabort>
			</cfif>
			<cfset session.myAgentId=ckUserName.agent_id>
		<cfset pwtime =  round(now() - getPrefs.pw_change_date)>
		<cfset pwage = Application.max_pw_age - pwtime>
		<cfif pwage lte 0>
			<cfset session.force_password_change = "yes">
			<cflocation url="/users/changePassword.cfm" addtoken="false">
		</cfif>
		<!--- An expired database password stops the user's database pages working; setting a new password
			on changePassword.cfm clears the expiry, and cf_rolecheck sends the user there until they do. --->
		<cfif findNoCase("EXPIRED", getAccountStatus.account_status) GT 0>
			<cfset session.force_password_change = "yes">
		</cfif>
		</cfif>
	</cfif>
	<cfif isdefined("getPrefs.exclusive_collection_id") and len(getPrefs.exclusive_collection_id) gt 0>
		<cfset ecid=getPrefs.exclusive_collection_id>
		<!---  TODO:  has exclusive_collection_id been renamed ecid?  --->
        <cfset session.exclusive_collection_id=getPrefs.exclusive_collection_id>
	<cfelse>
		<cfset ecid="">
	</cfif>
	<cfset setDbUser(ecid)>
	<!--- determine which git branch is currently checked out --->
	<cftry>
		<!--- assuming a git repository and readable by coldfusion, determine the checked out branch by reading HEAD --->
		<cfset gitBranch = trim(fileRead("#Application.webDirectory#/.git/HEAD"))>
	<cfcatch>
		<cfset gitBranch = "unknown">
	</cfcatch>
	</cftry>
	<cfset Session.gitBranch = gitBranch>
	</cfoutput>
	<cfreturn true>
</cffunction>

