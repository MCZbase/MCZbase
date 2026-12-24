<!---
create table bad_taxonomy (
	taxon_name_id number,
	chkDate date default sysdate,
	scientific_name varchar2(255) not null,
	species varchar2(255),
	problem varchar2(255),
	probcode varchar2(20),
	used_in_id number
);

alter table bad_taxonomy add subspecies varchar2(255);

alter table bad_taxonomy add genus varchar2(255);

alter table bad_taxonomy add family varchar2(255);

alter table bad_taxonomy add family varchar2(255);

--->
<cfparam name="url.action" default="nothing">
<cfset variables.action = url.action>
<cfinclude template="/includes/_header.cfm">
<script src="/lib/misc/sorttable.js"></script>
<cfif variables.action is "nothing">
<cfoutput>
	This form provides a means to locate taxon names which do not fit the rules implemented
	on table Taxonomy (enforced at UPDATE and INSERT). You can manually fix stuff, or request global updates.
	<br>Some stuff is still here because it is unfixable but has not yet been detached from specimens and deleted.
	Carex #chr(215)#physocarpoides already exists, so Carex X_physocarpoides cannot be modified, for example.
	<p>
		First, you'll probably want to delete everything from the table to make sure you're looking at fresh data.
		<br><a href="bad_taxonomy.cfm?action=resetAll">resetAll</a>
	</p>
	<p>
		Second, you'll want to look for bad data in one or more of these categories.
		<br><a href="bad_taxonomy.cfm?action=findBadSpecies">findBadSpecies</a>
		<br><a href="bad_taxonomy.cfm?action=findBadSubspecies">findBadSubspecies</a>
		<br><a href="bad_taxonomy.cfm?action=findBadGenus">findBadGenus</a>
		<br><a href="bad_taxonomy.cfm?action=findBadFamily">findBadFamily</a>
	</p>
	<p>
		Third, you'll want to flag those records that are used in Identifications.
		<br><a href="bad_taxonomy.cfm?action=setUsedInIds">setUsedInIds</a>

	</p>
	<p>
		Finally, take a look at the table containing the records you found in Step 2.
		<br><a href="bad_taxonomy.cfm?action=showBad">showBad</a>
	</p>
</cfoutput>
</cfif>
<cfif variables.action is "showBad">
	<cfoutput>
		<cfquery name="d" datasource="uam_god">
			select * from bad_taxonomy
		</cfquery>
		Da Rulez:
		<ol>
			<li>genus must start with #chr(215)# + uppercase A-Z, or an uppercase A-Z character</li>
			<li>genus must contain only #chr(215)#, upper- and lowercase A-Z characters, and -</li>
			<li>genus must end with a lowercase a-z character</li>
		</ol>
		<ol>
			<li>species/subspecies must start with #chr(215)# or a lowercase a-z character</li>
			<li>species/subspecies must contain only #chr(215)#, lowercase a-z characters, and -</li>
			<li>species/subspecies must end with a lowercase a-z character</li>
		</ol>
		
		<ol>
			<li>higher taxa must start with uppercase A-Z</li>
			<li>all subsequent characters must be lowercase a-z</li>
		</ol>
		<ul>
			<li>Nomenclatural code is ignored here</li>
			<li>Check leading/trailing spaces and nonprinting characters if something doesn't make sense</li>
		</ul>	
		
		<table border id="t" class="sortable">
			<tr>
				<th>edit</th>
				<th>name</th>
				<th>problem</th>
				<th>family</th>
				<th>genus</th>
				<th>species</th>
				<th>subspecies</th>
				<th>used?</th>
			</tr>
			<cfloop query="d">
				<tr>
					<td><a href="/taxonomy/Taxonomy.cfm?action=edit&taxon_name_id=#encodeForUrl(d.taxon_name_id)#">edit</a></td>
					<td><a href="/name/#encodeForUrl(d.scientific_name)#">#encodeForHtml(d.scientific_name)#</a></td>
					<td>#encodeForHtml(d.probcode)#</td>
					<td>
						<div 
						<cfif d.probcode is "badfamily">
							style="color:red;"
						</cfif>
						>#encodeForHtml(d.family)#</div>
					</td>
					<td>
						<div 
						<cfif d.probcode is "badgenus">
							style="color:red;"
						</cfif>
						>#encodeForHtml(d.genus)#</div>
					</td>
					<td>
						<div 
						<cfif d.probcode is "badspecies">
							style="color:red;"
						</cfif>
						>#encodeForHtml(d.species)#</div>
					</td>
					<td>
						<div 
						<cfif d.probcode is "badsubspecies">
							style="color:red;"
						</cfif>
						>#encodeForHtml(d.subspecies)#</div>
					</td>
					<td>#encodeForHtml(d.used_in_id)#</td>
				</tr>
			</cfloop>
		</table>
	</cfoutput>
</cfif>

<cfif variables.action contains "findBad">
<cfoutput>
	<cfset variables.rank = replace(variables.action,"findBad","")>
	<cfif NOT listFind("Genus,Subspecies,Species,Family", variables.rank)>
		Unknown check.
		<cfabort>
	</cfif>
	<cfset variables.probcode = "bad" & lcase(variables.rank)>
	<!--- the test for each rank is fixed SQL, chosen here rather than built as a string --->
	<cfquery name="i" datasource="uam_god">
		insert into bad_taxonomy (
			taxon_name_id,
			scientific_name,
			family,
			genus,
			species,
			subspecies,
			probcode
		) (
			select
				taxon_name_id,
				scientific_name,
				family,
				genus,
				species,
				subspecies,
				<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.probcode#">
			from taxonomy
			where
				<cfif variables.rank EQ "Genus">
					not (
						regexp_like(genus,'^[A-Z][a-z-]*[a-z]+$') or
						(substr(genus,1,1) = CHR (215 USING NCHAR_CS) and regexp_like(genus,'^.[A-Z][a-z-]*[a-z]+$')))
				<cfelseif variables.rank EQ "Subspecies">
					not(regexp_like(replace(subspecies,CHR (215 USING NCHAR_CS)),'^[a-z][a-z-]*[a-z]$'))
				<cfelseif variables.rank EQ "Species">
					not(regexp_like(replace(SPECIES,CHR (215 USING NCHAR_CS)),'^[a-z][a-z-]*[a-z]$'))
				<cfelse>
					not (regexp_like(family,'^[A-Z][a-z]*$'))
				</cfif>
		)
	</cfquery>
	spiffy. Use your back button
</cfoutput>	
</cfif>
<cfif variables.action is "resetAll">
	<cfquery name="d" datasource="uam_god">
		delete from bad_taxonomy
	</cfquery>
	spiffy. Use your back button
</cfif>
<cfif variables.action is "setUsedInIds">
	<cfquery name="d" datasource="uam_god">
		update bad_taxonomy set used_in_id=1 where 
		taxon_name_id in (select taxon_name_id from identification_taxonomy)
	</cfquery>
	spiffy. Use your back button
</cfif>
<cfinclude template="/includes/_footer.cfm">
