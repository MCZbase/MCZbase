<!---
bnhmMaps/mapHeader.cfm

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

Header that BerkeleyMapper fetches and shows above a map (Application.mapHeaderUrl).
An HTML fragment, not a page: no shared header, and BerkeleyMapper expects this layout.
--->
<cfset MCZ_CONTACT_URL = "https://mcz.harvard.edu/database">
<!--- HUHbase has no contact page of its own to name, so links to its institution. --->
<cfif Application.application_name EQ "MCZbase">
	<cfset contactUrl = MCZ_CONTACT_URL>
<cfelse>
	<cfset contactUrl = Application.institution_url>
</cfif>
<cfoutput>
<table border width="100%" style="background-color:##E7E7E7;">
	<tr>
		<td>
			<a href="#encodeForHtmlAttribute(Application.serverRootUrl)#/"><img src="#encodeForHtmlAttribute(Application.serverRootUrl)#/images/harvard_logo_sm.png" alt="Harvard University" height="56" border="0"></a>
		</td>
		<td>
			<table>
				<tr>
					<td width="95">
						<span style="font-family:Arial, Helvetica, sans-serif;  font-size:24px; color:##000066;">
							<a href="#encodeForHtmlAttribute(Application.serverRootUrl)#/">#encodeForHtml(Application.application_name)#</a>
						</span>
					</td>
				</tr>
				<tr>
					<td>
						<span style="font-family:Arial, Helvetica, sans-serif;color:##000066; font-weight:bold;">
							#encodeForHtml(Application.meta_description)#
						</span>
					</td>
				</tr>
			</table>
		</td>
		<td align="right" valign="top">
		<table border cellpadding="0" cellspacing="0" style="background-color:##FFFFFF; position:relative; top:0px; right:0px; font-size:12px;">
		<tr>
			<td>&nbsp;<a href="#encodeForHtmlAttribute(Application.serverRootUrl)#/" target="_top">Home</a>&nbsp;</td>
			<td>&nbsp;<a href="#encodeForHtmlAttribute(Application.serverRootUrl)#/users/UserProfile.cfm" target="_top">Preferences</a>&nbsp;</td>
		</tr>
		<tr>
			<td>&nbsp;<a href="#encodeForHtmlAttribute(Application.serverRootUrl)#/specimens/browseSpecimens.cfm" target="_top">Browse Specimens</a>&nbsp;</td>
			<td>&nbsp;<a href="#encodeForHtmlAttribute(contactUrl)#" target="_top">Contact Us</a>&nbsp;</td>
			<td>&nbsp;<a href="#encodeForHtmlAttribute(Application.serverRootUrl)#/collections/index.cfm" target="_top">Collections</a>&nbsp;</td>
		</tr>
	</table>
		</td>
	</tr>
</table>
</cfoutput>
