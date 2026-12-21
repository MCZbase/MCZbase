<!---
media/component/files.cfc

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

Reading media files on this server's storage: where a media URI's file is, and the file's dimensions and
checksum.  Included with <cfinclude template="/media/component/files.cfc" runOnce="true"> by the media
bulkloader and the media scheduled tasks, and called directly; none of these functions is remote.
--->
<cfcomponent>

<!--- Media on this server: files under the web directory are read on disk rather than over http. --->
<cfset variables.LOCAL_URI_PREFIX = "https://mczbase.mcz.harvard.edu/">
<!--- Files larger than these are not read into memory to find their size or hash. --->
<cfset variables.MAX_BYTES_FOR_CFIMAGE = 31457280><!--- 30 MB --->
<cfset variables.MAX_BYTES_FOR_HASH_IN_MEMORY = 3145728><!--- 3 MB --->
<cfset variables.MAX_BYTES_FOR_MD5SUM = 314572800><!--- 300 MB --->

<!--- localFilePath finds the file on this server for a media URI on this server.
	@param mediaUri the media URI.
	@return the path of the file, or an empty string if the URI is not on this server or names a path outside
		the web directory.
--->
<cffunction name="localFilePath" access="public" returntype="string">
	<cfargument name="mediaUri" type="string" required="yes">
	<cfset var uriPath = "">
	<cfif left(arguments.mediaUri, len(variables.LOCAL_URI_PREFIX)) NEQ variables.LOCAL_URI_PREFIX>
		<cfreturn "">
	</cfif>
	<!--- the path of the URI, with %-escapes decoded as the web server would; a URI that will not parse
		(e.g. with a space in it) is used as it is --->
	<cftry>
		<cfset uriPath = createObject("java", "java.net.URI").init(JavaCast("string", arguments.mediaUri)).getPath()>
	<cfcatch>
		<cfset uriPath = "/" & mid(arguments.mediaUri, len(variables.LOCAL_URI_PREFIX) + 1, len(arguments.mediaUri))>
	</cfcatch>
	</cftry>
	<!--- A path with a .. segment could leave the web directory, so it is not looked for on disk (the HEAD request
		checks it instead).  This is checked on the string rather than with java.nio.file.Path, whose methods
		ColdFusion can not call on Java 17 (sun.nio.fs is not opened to it), and rather than with getCanonicalPath(),
		which would follow the link to the shared storage out of the web directory. --->
	<cfif REFind("(^|[/\\])\.\.([/\\]|$)", uriPath) GT 0>
		<cfreturn "">
	</cfif>
	<cfreturn Application.webDirectory & uriPath>
</cffunction>

<!--- imageDimensions finds the height and width of an image file.
	@param filePath the image file.
	@return struct with height and width in pixels, both empty strings if they could not be found.
--->
<cffunction name="imageDimensions" access="public" returntype="struct">
	<cfargument name="filePath" type="string" required="yes">
	<cfset var dimensions = StructNew()>
	<cfset var standardOut = "">
	<cfset var errorOut = "">
	<cfset var geometry = "">
	<cfset var imgInfo = "">
	<cfset dimensions.height = "">
	<cfset dimensions.width = "">
	<cftry>
		<!--- ImageMagick identify with -ping reads only the file's header, so it is quick on large files; [0] takes the
			first image of a multi-image tiff.  Not installed on every server: the error is caught below. --->
		<cfexecute name="/usr/bin/identify" arguments="#['-ping', '-format', '%w %h', arguments.filePath & '[0]']#" variable="standardOut" errorVariable="errorOut" timeout="10">
		<cfset geometry = REMatch("^[0-9]+ [0-9]+$", trim(standardOut))>
		<cfif ArrayLen(geometry) GT 0>
			<cfset dimensions.width = listFirst(geometry[1], " ")>
			<cfset dimensions.height = listLast(geometry[1], " ")>
		</cfif>
	<cfcatch>
		<!--- fall back on ColdFusion below --->
	</cfcatch>
	</cftry>
	<cfif len(dimensions.height) EQ 0 AND getFileInfo(arguments.filePath).size LT variables.MAX_BYTES_FOR_CFIMAGE AND isImageFile(arguments.filePath)>
		<cftry>
			<cfimage action="info" source="#arguments.filePath#" structname="imgInfo">
			<cfset dimensions.height = imgInfo.height>
			<cfset dimensions.width = imgInfo.width>
		<cfcatch>
			<cfset dimensions.height = "">
			<cfset dimensions.width = "">
		</cfcatch>
		</cftry>
	</cfif>
	<cfreturn dimensions>
</cffunction>

<!--- fileMD5 finds the MD5 hash of a file, skipping files too large to hash in a reasonable time.
	@param filePath the file.
	@return the hash, or an empty string.
--->
<cffunction name="fileMD5" access="public" returntype="string">
	<cfargument name="filePath" type="string" required="yes">
	<cfset var size = getFileInfo(arguments.filePath).size>
	<cfset var standardOut = "">
	<cfset var errorOut = "">
	<cftry>
		<cfif size LT variables.MAX_BYTES_FOR_HASH_IN_MEMORY>
			<cfreturn Hash(fileReadBinary(arguments.filePath), "MD5")>
		<cfelseif size LT variables.MAX_BYTES_FOR_MD5SUM>
			<cfexecute name="/usr/bin/md5sum" arguments="#[arguments.filePath]#" variable="standardOut" errorVariable="errorOut" timeout="10">
			<cfif len(standardOut) GT 0>
				<cfreturn listFirst(standardOut, " ")>
			</cfif>
		</cfif>
	<cfcatch>
		<!--- may time out with large files on shared storage; the media is loaded without a hash --->
	</cfcatch>
	</cftry>
	<cfreturn "">
</cffunction>

</cfcomponent>
