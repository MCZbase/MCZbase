<!---
ScheduledTasks/fillMediaDimensions.cfm

Copyright 2026 President and Fellows of Harvard College

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

Adds missing width and height labels to IIIF source images (MCZBASE.IIIF_SOURCE_MEDIA), which the nightly
IIIF rendition job needs and the database can not find for itself.  Each run works for about 50 seconds,
continuing after the last media_id it finished.  Never changes an existing label.

Scheduled only on production: elsewhere, info.json from the IIIF server describes production's image for a
media_id, which may not be the image a record made on a copy of the database names.

url.dryRun=true reports the labels it would add, writes nothing and leaves the place it continues from unchanged.
--->
<cfparam name="url.dryRun" default="false">
<cfset variables.dryRun = isBoolean(url.dryRun) AND url.dryRun>

<cfset variables.RUN_MILLISECONDS = 50000>
<cfset variables.ROWS_PER_RUN = 2000>
<cfset variables.INFO_JSON_TIMEOUT_SECONDS = 3>
<!--- present whenever the shared storage is mounted under specimen_images --->
<cfset variables.STORAGE_CANARY = "#Application.webDirectory#/specimen_images/mount_check_canary.jpg">
<cfset variables.CURSOR_NAME = "fillMediaDimensionsLastMediaId">

<cfsetting requestTimeout="120">
<cfinclude template="/media/component/files.cfc" runOnce="true">

<cfset variables.startTick = getTickCount()>
<cfset variables.rowsRead = 0>
<cfset variables.labelsAdded = 0>
<cfset variables.fromFile = 0>
<cfset variables.fromInfoJson = 0>
<cfset variables.skippedNotMounted = 0>
<cfset variables.skippedNoFile = 0>
<cfset variables.skippedUnreadable = 0>
<cfset variables.ranToEnd = false>
<cfset variables.gotRunLock = false>

<!--- a run still going when the next is due is left to finish --->
<cflock name="fillMediaDimensionsRun" type="exclusive" timeout="1" throwOnTimeout="no">
	<cfset variables.gotRunLock = true>
	<cflock scope="application" type="readonly" timeout="5">
		<cfif structKeyExists(Application, variables.CURSOR_NAME)>
			<cfset variables.lastMediaId = Application[variables.CURSOR_NAME]>
		<cfelse>
			<cfset variables.lastMediaId = 0>
		</cfif>
	</cflock>
	<cfset variables.storageMounted = fileExists(variables.STORAGE_CANARY)>

	<cfquery name="getIiifBase" datasource="uam_god" result="getIiifBase_result">
		SELECT base_uri
		FROM MCZBASE.ctmedia_access_point_type
		WHERE access_point_type = 'iiif image'
	</cfquery>
	<cfset variables.iiifBaseUri = getIiifBase.base_uri>

	<!--- A label that exists but isn't a whole number reads as null in the view; it is left for the label
		report, so only rows lacking a width or a height label at all are taken. --->
	<cfquery name="getMissing" datasource="uam_god" result="getMissing_result">
		SELECT
			src.media_id,
			src.source_uri,
			CASE WHEN EXISTS (
				SELECT 1 FROM MCZBASE.media_labels l WHERE l.media_id = src.media_id AND l.media_label = 'width'
			) THEN 1 ELSE 0 END AS has_width_label,
			CASE WHEN EXISTS (
				SELECT 1 FROM MCZBASE.media_labels l WHERE l.media_id = src.media_id AND l.media_label = 'height'
			) THEN 1 ELSE 0 END AS has_height_label
		FROM MCZBASE.iiif_source_media src
		WHERE
			src.media_id > <cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#variables.lastMediaId#">
			AND (
				NOT EXISTS (
					SELECT 1 FROM MCZBASE.media_labels l WHERE l.media_id = src.media_id AND l.media_label = 'width'
				)
				OR NOT EXISTS (
					SELECT 1 FROM MCZBASE.media_labels l WHERE l.media_id = src.media_id AND l.media_label = 'height'
				)
			)
		ORDER BY src.media_id
		FETCH FIRST <cfqueryparam cfsqltype="CF_SQL_INTEGER" value="#variables.ROWS_PER_RUN#"> ROWS ONLY
	</cfquery>

	<cfloop query="getMissing">
		<cfif getTickCount() - variables.startTick GT variables.RUN_MILLISECONDS>
			<cfbreak>
		</cfif>
		<cfset variables.rowsRead = variables.rowsRead + 1>
		<cfset variables.width = "">
		<cfset variables.height = "">
		<cfset variables.source = "">
		<cfset variables.fileFound = false>

		<cfset variables.filePath = localFilePath(getMissing.source_uri)>
		<cfif len(variables.filePath) GT 0 AND fileExists(variables.filePath)>
			<cfset variables.fileFound = true>
			<cfset variables.dimensions = imageDimensions(variables.filePath)>
			<cfif isValid("integer", variables.dimensions.width) AND isValid("integer", variables.dimensions.height)>
				<cfset variables.width = variables.dimensions.width>
				<cfset variables.height = variables.dimensions.height>
				<cfset variables.source = "file">
			</cfif>
		</cfif>
		<cfif variables.source EQ "" AND len(variables.iiifBaseUri) GT 0>
			<cftry>
				<cfhttp url="#variables.iiifBaseUri##encodeForURL(getMissing.media_id)#/info.json" method="GET" result="variables.infoJson" redirect="yes" throwOnError="no" timeout="#variables.INFO_JSON_TIMEOUT_SECONDS#">
				<cfif left(variables.infoJson.statusCode, 3) EQ "200" AND isJSON(variables.infoJson.fileContent)>
					<cfset variables.info = deserializeJSON(variables.infoJson.fileContent)>
					<cfif isStruct(variables.info) AND structKeyExists(variables.info, "width") AND structKeyExists(variables.info, "height") AND isValid("integer", variables.info.width) AND isValid("integer", variables.info.height)>
						<cfset variables.width = variables.info.width>
						<cfset variables.height = variables.info.height>
						<cfset variables.source = "info.json">
					</cfif>
				</cfif>
			<cfcatch>
				<!--- an IIIF server that can't read the image is reported as a skipped row below --->
			</cfcatch>
			</cftry>
		</cfif>

		<cfif variables.source EQ "">
			<cfif NOT variables.storageMounted>
				<cfset variables.skippedNotMounted = variables.skippedNotMounted + 1>
			<cfelseif variables.fileFound>
				<cfset variables.skippedUnreadable = variables.skippedUnreadable + 1>
			<cfelse>
				<cfset variables.skippedNoFile = variables.skippedNoFile + 1>
			</cfif>
		<cfelse>
			<cfif variables.source EQ "file">
				<cfset variables.fromFile = variables.fromFile + 1>
			<cfelse>
				<cfset variables.fromInfoJson = variables.fromInfoJson + 1>
			</cfif>
			<cfif NOT variables.dryRun>
				<cftransaction>
					<cfif getMissing.has_width_label EQ 0>
						<cfquery name="addWidth" datasource="uam_god" result="addWidth_result">
							INSERT INTO MCZBASE.media_labels (
								media_id,
								media_label,
								label_value,
								assigned_by_agent_id
							) VALUES (
								<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#getMissing.media_id#">,
								'width',
								<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.width#">,
								0
							)
						</cfquery>
					</cfif>
					<cfif getMissing.has_height_label EQ 0>
						<cfquery name="addHeight" datasource="uam_god" result="addHeight_result">
							INSERT INTO MCZBASE.media_labels (
								media_id,
								media_label,
								label_value,
								assigned_by_agent_id
							) VALUES (
								<cfqueryparam cfsqltype="CF_SQL_DECIMAL" value="#getMissing.media_id#">,
								'height',
								<cfqueryparam cfsqltype="CF_SQL_VARCHAR" value="#variables.height#">,
								0
							)
						</cfquery>
					</cfif>
				</cftransaction>
			</cfif>
			<cfset variables.labelsAdded = variables.labelsAdded + (1 - getMissing.has_width_label) + (1 - getMissing.has_height_label)>
		</cfif>
		<cfset variables.lastMediaId = getMissing.media_id>
	</cfloop>
	<cfif variables.rowsRead EQ getMissing.recordcount AND getMissing.recordcount LT variables.ROWS_PER_RUN>
		<cfset variables.ranToEnd = true>
		<cfset variables.lastMediaId = 0>
	</cfif>

	<cfif NOT variables.dryRun>
		<cflock scope="application" type="exclusive" timeout="5">
			<cfset Application[variables.CURSOR_NAME] = variables.lastMediaId>
		</cflock>
	</cfif>
</cflock>

<cfoutput>
	<cfif NOT variables.gotRunLock>
		fillMediaDimensions: another run is still in progress, nothing done.
	<cfelse>
		<cfif variables.dryRun><cfset variables.addedWord = "would be added"><cfelse><cfset variables.addedWord = "added"></cfif>
		<cfif variables.dryRun>
			<cfset variables.nextStart = "where it was, as this was a dry run">
		<cfelseif variables.ranToEnd>
			<cfset variables.nextStart = "the start">
		<cfelse>
			<cfset variables.nextStart = "after media_id #variables.lastMediaId#">
		</cfif>
		fillMediaDimensions<cfif variables.dryRun> (dry run)</cfif>: #variables.rowsRead# rows read, #variables.labelsAdded# labels #variables.addedWord# (#variables.fromFile# images from files, #variables.fromInfoJson# from info.json); skipped #variables.skippedNotMounted# storage not mounted, #variables.skippedNoFile# no file, #variables.skippedUnreadable# file not readable; next run starts from #variables.nextStart#.
	</cfif>
</cfoutput>
