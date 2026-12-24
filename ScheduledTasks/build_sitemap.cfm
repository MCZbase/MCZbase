<!--- 
	create table cf_sitemaps (
		collection_id number,
		filename varchar2(20),
		lastdate date
	);
--->
<cfparam name="url.action" default="nothing">
<cfset variables.action = url.action>
<cfinclude template="/includes/_header.cfm">
<cfif variables.action is "nothing">
<br><a href="build_sitemap.cfm?action=build_map">build_map</a>
<br><a href="build_sitemap.cfm?action=build_index">build_index</a>
<br><a href="build_sitemap.cfm?action=build_sitemaps_spec">build_sitemaps_spec</a>
<br><a href="build_sitemap.cfm?action=build_sitemaps_tax">build_sitemaps_tax</a>
<br><a href="build_sitemap.cfm?action=build_sitemaps_pub">build_sitemaps_pub</a>
<br><a href="build_sitemap.cfm?action=build_sitemaps_proj">build_sitemaps_proj</a>
<br><a href="build_sitemap.cfm?action=build_sitemaps_stat">build_sitemaps_stat</a>
<br><a href="build_sitemap.cfm?action=build_sitemaps_media">build_sitemaps_media</a>
</cfif>
<cfset variables.chunkSize=45000>
<cfif variables.action is "build_map">
<cfoutput>
	<cfquery name="kcf_sitemaps" datasource="uam_god">
		delete from cf_sitemaps
	</cfquery>
	<cfquery name="t" datasource="uam_god">
		select count(*) c from filtered_flat
	</cfquery>
	<cfset variables.numSiteMaps=Ceiling(t.c/variables.chunkSize)>
	<cfloop from="1" to="#variables.numSiteMaps#" index="l">
		<cfset variables.thisFileName="specimen#variables.l#.xml">
		<cfquery name="i" datasource="uam_god">
			insert into cf_sitemaps (filename) values (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.thisFileName#">)
		</cfquery>
	</cfloop>
	<cfquery name="t" datasource="uam_god">
		select count(*) c from taxonomy
	</cfquery>
	<cfset variables.numSiteMaps=Ceiling(t.c/variables.chunkSize)>
	<cfloop from="1" to="#variables.numSiteMaps#" index="l">
		<cfset variables.thisFileName="taxonomy#variables.l#.xml">
		<cfquery name="i" datasource="uam_god">
			insert into cf_sitemaps (filename) values (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.thisFileName#">)
		</cfquery>
	</cfloop>
	<cfquery name="t" datasource="uam_god">
		select count(*) c from publication
	</cfquery>
	<cfset variables.numSiteMaps=Ceiling(t.c/variables.chunkSize)>
	<cfloop from="1" to="#variables.numSiteMaps#" index="l">
		<cfset variables.thisFileName="publication#variables.l#.xml">
		<cfquery name="i" datasource="uam_god">
			insert into cf_sitemaps (filename) values (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.thisFileName#">)
		</cfquery>
	</cfloop>
	<cfquery name="t" datasource="uam_god">
		select count(*) c from project
	</cfquery>
	<cfset variables.numSiteMaps=Ceiling(t.c/variables.chunkSize)>
	<cfloop from="1" to="#variables.numSiteMaps#" index="l">
		<cfset variables.thisFileName="project#variables.l#.xml">
		<cfquery name="i" datasource="uam_god">
			insert into cf_sitemaps (filename) values (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.thisFileName#">)
		</cfquery>
	</cfloop>
	<cfquery name="t" datasource="uam_god">
		select count(*) c from media
	</cfquery>
	<cfset variables.numSiteMaps=Ceiling(t.c/variables.chunkSize)>
	<cfloop from="1" to="#variables.numSiteMaps#" index="l">
		<cfset variables.thisFileName="media#variables.l#.xml">
		<cfquery name="i" datasource="uam_god">
			insert into cf_sitemaps (filename) values (<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.thisFileName#">)
		</cfquery>
	</cfloop>
	<cfquery name="i" datasource="uam_god">
		insert into cf_sitemaps (filename) values ('static1.xml')
	</cfquery>
</cfoutput>	
</cfif>
<!------------------------------->
<cfif variables.action is "build_index">
	<cfquery name="colls" datasource="uam_god">
		select filename from cf_sitemaps
	</cfquery>
	<cfset variables.smi='<?xml version="1.0" encoding="UTF-8"?>'><!--- ' --->
	<cfset variables.smi=variables.smi & chr(10) & chr(9) & '<sitemapindex xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://www.sitemaps.org/schemas/sitemap/0.9	http://www.sitemaps.org/schemas/sitemap/0.9/siteindex.xsd">'>
	<cfloop query="colls"><!--- ' --->
		<cfset variables.smi=variables.smi & chr(10) & chr(9) & chr(9) & '<sitemap>'>
		<cfset variables.smi=variables.smi & chr(10) & chr(9) & chr(9) & chr(9) & "<loc>#application.serverRootUrl#/#colls.filename#.gz</loc>">
		<cfset variables.smi=variables.smi & chr(10) & chr(9) & chr(9) & chr(9) & "<lastmod>#dateformat(now(),'yyyy-mm-dd')#</lastmod>">
		<cfset variables.smi=variables.smi & chr(10) & chr(9) & chr(9) & '</sitemap>'>					
	</cfloop><!--- ' --->
	<cfset variables.smi=variables.smi & chr(10) & chr(9) & '</sitemapindex>'><!--- ' --->
	<cffile action="write" file="#Application.webDirectory#/sitemapindex.xml" addnewline="no" output="#variables.smi#">
	<!--- load from component/Zip.cfc --->
	<cfscript>
		variables.zip = CreateObject("component", "/component.Zip");
		variables.status = variables.zip.gzipAddFile("#Application.webDirectory#", "#Application.webDirectory#/sitemapindex.xml"); 
	</cfscript>
	<cffile action="delete" file="#Application.webDirectory#/sitemapindex.xml">
</cfif>
<!--------------------------------->
<cfif variables.action is "build_sitemaps_stat">
<cfoutput>
	<cfquery name="colls" datasource="uam_god">
		select filename
		from cf_sitemaps
		 where
		 filename like 'static%' and
		 rownum=1 and (lastdate is null or sysdate-LASTDATE > 1)
	</cfquery>
	<cfif colls.recordcount is 0>
		<cfabort>
	</cfif>
	<cfset variables.formList="Specimens.cfm">
	<cfset variables.formList=listAppend(variables.formList,"specimens/browseSpecimens.cfm")>
	<cfset variables.formList=listAppend(variables.formList,"Projects.cfm")>
	<cfset variables.formList=listAppend(variables.formList,"Taxa.cfm")>
	<cfset variables.formList=listAppend(variables.formList,"MediaSearch.cfm")>
	<cfset variables.formList=listAppend(variables.formList,"login.cfm")>
	<cfset variables.formList=listAppend(variables.formList,"home.cfm")>
	<cfset variables.formList=listAppend(variables.formList,"collections/index.cfm")>	
	<cfset variables.chunkNum=replace(colls.filename,".xml","","all")>
	<cfset variables.chunkNum=replace(variables.chunkNum,"static","","all")>
	<cfset variables.maxRN=variables.chunkNum*variables.chunkSize>
	<cfset variables.minRN=variables.maxRN-variables.chunkSize>
	<cfset variables.fileName="#Application.webDirectory#/#colls.filename#">
	<cfset variables.encoding="UTF-8">
	<cfscript>
		variables.joFileWriter = createObject('Component', '/component.FileWriter').init(variables.fileName, variables.encoding, 32768);
	</cfscript>
	<cfscript>
		variables.a='<?xml version="1.0" encoding="UTF-8"?>' & chr(10) & 
		'<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://www.sitemaps.org/schemas/sitemap/0.9 http://www.sitemaps.org/schemas/sitemap/0.9/sitemap.xsd">';
		variables.joFileWriter.writeLine(variables.a);
	</cfscript>			
	<cfloop list="#variables.formList#" index="fn">
		<cfscript>
			variables.a=chr(9) & "<url>" & chr(10) & 
			chr(9) & chr(9) & "<loc>#application.serverRootUrl#/#variables.fn#</loc>" & chr(10) &
			chr(9) & chr(9) & "<changefreq>monthly</changefreq>" & chr(10) & 
			chr(9) & "</url>";
			variables.joFileWriter.writeLine(variables.a);
		</cfscript>
	</cfloop>	
	<cfscript>
		variables.a="</urlset>";
		variables.joFileWriter.writeLine(variables.a);
		variables.joFileWriter.close();
		variables.zip = CreateObject("component", "/component.Zip");
		variables.status = variables.zip.gzipAddFile("#Application.webDirectory#", "#Application.webDirectory#/#colls.filename#"); 
	</cfscript>
	<cffile action="delete" file="#Application.webDirectory#/#colls.filename#">
	<cfquery name="u" datasource="uam_god">
		update cf_sitemaps set lastdate=sysdate where filename=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#colls.filename#">
	</cfquery>
</cfoutput>
</cfif>
<!--------------------------------->
<cfif variables.action is "build_sitemaps_media">
<cfoutput>
	<cfquery name="colls" datasource="uam_god">
		select filename
		from cf_sitemaps
		 where
		 filename like 'media%' and
		 rownum=1 and (lastdate is null or sysdate-LASTDATE > 1)
	</cfquery>
	<cfif colls.recordcount is 0>
		<cfabort>
	</cfif>
	<cfset variables.chunkNum=replace(colls.filename,".xml","","all")>
	<cfset variables.chunkNum=replace(variables.chunkNum,"media","","all")>
	<cfset variables.maxRN=variables.chunkNum*variables.chunkSize>
	<cfset variables.minRN=variables.maxRN-variables.chunkSize>
	<cfquery name="d" datasource="uam_god">
		 select * from (
         	select a.*, rownum rnum from (
            	select                
                	media_id
				from 
					media 
				order by media_id
			) a
		where rownum <= <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.maxRN#">)
		where rnum >=<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.minRN#">
	</cfquery>
	<cfset variables.fileName="#Application.webDirectory#/#colls.filename#">
	<cfset variables.encoding="UTF-8">
	<cfscript>
		variables.joFileWriter = createObject('Component', '/component.FileWriter').init(variables.fileName, variables.encoding, 32768);
	</cfscript>
	<cfscript>
		variables.a='<?xml version="1.0" encoding="UTF-8"?>' & chr(10) & 
		'<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://www.sitemaps.org/schemas/sitemap/0.9 http://www.sitemaps.org/schemas/sitemap/0.9/sitemap.xsd">';
		variables.joFileWriter.writeLine(variables.a);
	</cfscript>			
	<cfloop query="d">
		<cfscript>
			variables.a=chr(9) & "<url>" & chr(10) & 
			chr(9) & chr(9) & "<loc>#application.serverRootUrl#/media/#d.media_id#</loc>" & chr(10) &
			chr(9) & chr(9) & "<changefreq>weekly</changefreq>" & chr(10) & 
			chr(9) & "</url>";
			variables.joFileWriter.writeLine(variables.a);
		</cfscript>
	</cfloop>	
	<cfscript>
		variables.a="</urlset>";
		variables.joFileWriter.writeLine(variables.a);
		variables.joFileWriter.close();
		variables.zip = CreateObject("component", "/component.Zip");
		variables.status = variables.zip.gzipAddFile("#Application.webDirectory#", "#Application.webDirectory#/#colls.filename#"); 
	</cfscript>
	<cffile action="delete" file="#Application.webDirectory#/#colls.filename#">
	<cfquery name="u" datasource="uam_god">
		update cf_sitemaps set lastdate=sysdate where filename=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#colls.filename#">
	</cfquery>
</cfoutput>
</cfif>
<!--------------------------------->
<cfif variables.action is "build_sitemaps_proj">
<cfoutput>
	<cfquery name="colls" datasource="uam_god">
		select filename
		from cf_sitemaps
		 where
		 filename like 'project%' and
		 rownum=1 and (lastdate is null or sysdate-LASTDATE > 1)
	</cfquery>
	<cfif colls.recordcount is 0>
		<cfabort>
	</cfif>
	<cfset variables.chunkNum=replace(colls.filename,".xml","","all")>
	<cfset variables.chunkNum=replace(variables.chunkNum,"project","","all")>
	<cfset variables.maxRN=variables.chunkNum*variables.chunkSize>
	<cfset variables.minRN=variables.maxRN-variables.chunkSize>
	<cfquery name="d" datasource="uam_god">
		 select * from (
         	select a.*, rownum rnum from (
            	select                
                	niceURL(project_name) project_name
				from 
					project 
				where
					project.mask_project_fg = 0
				order by niceURL(project_name)
			) a
		where rownum <= <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.maxRN#">)
		where rnum >=<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.minRN#">
	</cfquery>
	<cfset variables.fileName="#Application.webDirectory#/#colls.filename#">
	<cfset variables.encoding="UTF-8">
	<cfscript>
		variables.joFileWriter = createObject('Component', '/component.FileWriter').init(variables.fileName, variables.encoding, 32768);
	</cfscript>
	<cfscript>
		variables.a='<?xml version="1.0" encoding="UTF-8"?>' & chr(10) & 
		'<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://www.sitemaps.org/schemas/sitemap/0.9 http://www.sitemaps.org/schemas/sitemap/0.9/sitemap.xsd">';
		variables.joFileWriter.writeLine(variables.a);
	</cfscript>			
	<cfloop query="d">
		<cfscript>
			variables.a=chr(9) & "<url>" & chr(10) & 
			chr(9) & chr(9) & "<loc>#application.serverRootUrl#/project/#xmlFormat(d.project_name)#</loc>" & chr(10) &
			chr(9) & chr(9) & "<changefreq>weekly</changefreq>" & chr(10) & 
			chr(9) & "</url>";
			variables.joFileWriter.writeLine(variables.a);
		</cfscript>
	</cfloop>	
	<cfscript>
		variables.a="</urlset>";
		variables.joFileWriter.writeLine(variables.a);
		variables.joFileWriter.close();
		variables.zip = CreateObject("component", "/component.Zip");
		variables.status = variables.zip.gzipAddFile("#Application.webDirectory#", "#Application.webDirectory#/#colls.filename#"); 
	</cfscript>
	<cffile action="delete" file="#Application.webDirectory#/#colls.filename#">
	<cfquery name="u" datasource="uam_god">
		update cf_sitemaps set lastdate=sysdate where filename=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#colls.filename#">
	</cfquery>
</cfoutput>
</cfif>
<!--------------------------------->
<cfif variables.action is "build_sitemaps_pub">
<cfoutput>
	<cfquery name="colls" datasource="uam_god">
		select filename
		from cf_sitemaps
		 where
		 filename like 'publication%' and
		 rownum=1 and (lastdate is null or sysdate-LASTDATE > 1)
	</cfquery>
	<cfif colls.recordcount is 0>
		<cfabort>
	</cfif>
	<cfset variables.chunkNum=replace(colls.filename,".xml","","all")>
	<cfset variables.chunkNum=replace(variables.chunkNum,"publication","","all")>
	<cfset variables.maxRN=variables.chunkNum*variables.chunkSize>
	<cfset variables.minRN=variables.maxRN-variables.chunkSize>
	<cfquery name="d" datasource="uam_god">
		 select * from (
         	select a.*, rownum rnum from (
            	select                
                	publication_id
				from 
					publication 
				order by publication_id
			) a
		where rownum <= <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.maxRN#">)
		where rnum >=<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.minRN#">
	</cfquery>
	<cfset variables.fileName="#Application.webDirectory#/#colls.filename#">
	<cfset variables.encoding="UTF-8">
	<cfscript>
		variables.joFileWriter = createObject('Component', '/component.FileWriter').init(variables.fileName, variables.encoding, 32768);
	</cfscript>
	<cfscript>
		variables.a='<?xml version="1.0" encoding="UTF-8"?>' & chr(10) & 
		'<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://www.sitemaps.org/schemas/sitemap/0.9 http://www.sitemaps.org/schemas/sitemap/0.9/sitemap.xsd">';
		variables.joFileWriter.writeLine(variables.a);
	</cfscript>			
	<cfloop query="d">
		<cfscript>
			variables.a=chr(9) & "<url>" & chr(10) & 
			chr(9) & chr(9) & "<loc>#application.serverRootUrl#/publication/#d.publication_id#</loc>" & chr(10) &
			chr(9) & chr(9) & "<changefreq>weekly</changefreq>" & chr(10) & 
			chr(9) & "</url>";
			variables.joFileWriter.writeLine(variables.a);
		</cfscript>
	</cfloop>	
	<cfscript>
		variables.a="</urlset>";
		variables.joFileWriter.writeLine(variables.a);
		variables.joFileWriter.close();
		variables.zip = CreateObject("component", "/component.Zip");
		variables.status = variables.zip.gzipAddFile("#Application.webDirectory#", "#Application.webDirectory#/#colls.filename#"); 
	</cfscript>
	<cffile action="delete" file="#Application.webDirectory#/#colls.filename#">
	<cfquery name="u" datasource="uam_god">
		update cf_sitemaps set lastdate=sysdate where filename=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#colls.filename#">
	</cfquery>
</cfoutput>
</cfif>
<!--------------------------------->
<cfif variables.action is "build_sitemaps_tax">
<cfoutput>
	<cfquery name="colls" datasource="uam_god">
		select filename
		from cf_sitemaps
		 where
		 filename like 'taxonomy%' and
		 rownum=1 and (lastdate is null or sysdate-LASTDATE > 3)
	</cfquery>
	<cfif colls.recordcount is 0>
		<cfabort>
	</cfif>
	<cfset variables.chunkNum=replace(colls.filename,".xml","","all")>
	<cfset variables.chunkNum=replace(variables.chunkNum,"taxonomy","","all")>
	<cfset variables.maxRN=variables.chunkNum*variables.chunkSize>
	<cfset variables.minRN=variables.maxRN-variables.chunkSize>
	<cfquery name="d" datasource="uam_god">
		 select * from (
         	select a.*, rownum rnum from (
            	select                
                	scientific_name
				from 
					taxonomy
				where scientific_name not like '?%'
				order by scientific_name
			) a
		where rownum <= <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.maxRN#">)
		where rnum >=<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.minRN#">
	</cfquery>
	<cfset variables.fileName="#Application.webDirectory#/#colls.filename#">
	<cfset variables.encoding="UTF-8">
	<cfscript>
		variables.joFileWriter = createObject('Component', '/component.FileWriter').init(variables.fileName, variables.encoding, 32768);
	</cfscript>
	<cfscript>
		variables.a='<?xml version="1.0" encoding="UTF-8"?>' & chr(10) & 
		'<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://www.sitemaps.org/schemas/sitemap/0.9 http://www.sitemaps.org/schemas/sitemap/0.9/sitemap.xsd">';
		variables.joFileWriter.writeLine(variables.a);
	</cfscript>			
	<cfloop query="d">
		<cfscript>
			variables.a=chr(9) & "<url>" & chr(10) & 
			chr(9) & chr(9) & "<loc>#application.serverRootUrl#/name/#URLEncodedFormat(d.scientific_name)#</loc>" & chr(10) &
			chr(9) & chr(9) & "<changefreq>monthly</changefreq>" & chr(10) & 
			chr(9) & "</url>";
			variables.joFileWriter.writeLine(variables.a);
		</cfscript>
	</cfloop>	
	<cfscript>
		variables.a="</urlset>";
		variables.joFileWriter.writeLine(variables.a);
		variables.joFileWriter.close();
		variables.zip = CreateObject("component", "/component.Zip");
		variables.status = variables.zip.gzipAddFile("#Application.webDirectory#", "#Application.webDirectory#/#colls.filename#"); 
	</cfscript>
	<cffile action="delete" file="#Application.webDirectory#/#colls.filename#">
	<cfquery name="u" datasource="uam_god">
		update cf_sitemaps set lastdate=sysdate where filename=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#colls.filename#">
	</cfquery>
</cfoutput>
</cfif>
<!--------------------------------->
<cfif variables.action is "build_sitemaps_spec">
<cfoutput>
	<cfquery name="colls" datasource="uam_god">
		select filename
		from cf_sitemaps
		 where
		 filename like 'specimen%' and
		 rownum=1 and (lastdate is null or sysdate-LASTDATE > 3)
	</cfquery>
	<cfif colls.recordcount is 0>
		<cfabort>
	</cfif>
	<cfset variables.chunkNum=replace(colls.filename,".xml","","all")>
	<cfset variables.chunkNum=replace(variables.chunkNum,"specimen","","all")>
	<cfset variables.maxRN=variables.chunkNum*variables.chunkSize>
	<cfset variables.minRN=variables.maxRN-variables.chunkSize>
	<cfquery name="d" datasource="uam_god">
		 select * from (
         	select a.*, rownum rnum from (
            	select                
                	guid,
                	to_char(LAST_EDIT_DATE,'yyyy-mm-dd') lastMod
				from 
					filtered_flat
				where guid is not null
				order by guid
			) a
		where rownum <= <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.maxRN#">)
		where rnum >=<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.minRN#">
	</cfquery>
	<cfset variables.fileName="#Application.webDirectory#/#colls.filename#">
	<cfset variables.encoding="UTF-8">
	<cfscript>
		variables.joFileWriter = createObject('Component', '/component.FileWriter').init(variables.fileName, variables.encoding, 32768);
	</cfscript>
	<cfscript>
		variables.a='<?xml version="1.0" encoding="UTF-8"?>' & chr(10) & 
		'<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://www.sitemaps.org/schemas/sitemap/0.9 http://www.sitemaps.org/schemas/sitemap/0.9/sitemap.xsd">';
		variables.joFileWriter.writeLine(variables.a);
	</cfscript>			
	<cfloop query="d">
		<cfscript>
			variables.a=chr(9) & "<url>" & chr(10) & 
			chr(9) & chr(9) & "<loc>#application.serverRootUrl#/guid/#xmlFormat(d.guid)#</loc>" & chr(10) &
			chr(9) & chr(9) & "<lastmod>#d.lastMod#</lastmod>" & chr(10) &
			chr(9) & chr(9) & "<changefreq>weekly</changefreq>" & chr(10) & 
			chr(9) & "</url>";
			variables.joFileWriter.writeLine(variables.a);
		</cfscript>
	</cfloop>	
	<cfscript>
		variables.a="</urlset>";
		variables.joFileWriter.writeLine(variables.a);
		variables.joFileWriter.close();
		variables.zip = CreateObject("component", "/component.Zip");
		variables.status = variables.zip.gzipAddFile("#Application.webDirectory#", "#Application.webDirectory#/#colls.filename#"); 
	</cfscript>
	<cffile action="delete" file="#Application.webDirectory#/#colls.filename#">
	<cfquery name="u" datasource="uam_god">
		update cf_sitemaps set lastdate=sysdate where filename=<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#colls.filename#">
	</cfquery>
</cfoutput>
</cfif>
