<!---
bnhmMaps/mapFooter.cfm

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

Footer that BerkeleyMapper fetches and shows below a map (Application.mapFooterUrl).
An HTML fragment, not a page: no shared footer.
--->
<cfoutput>
<center>
<hr>
These data are provided by <a href="#encodeForHtmlAttribute(Application.serverRootUrl)#/">#encodeForHtml(Application.application_name)#</a>, the database of the
<a href="#encodeForHtmlAttribute(Application.institution_url)#/">#encodeForHtml(Application.old_institution_link_text)#</a>.
<br>
<a href="#encodeForHtmlAttribute(Application.serverRootUrl)#/Specimens.cfm">#encodeForHtml(Application.application_name)# Specimen Search</a>
~&nbsp;
</center>
</cfoutput>
