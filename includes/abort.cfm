<!--- Delete confirmation popup opened by confirmDelete() in includes/ajax.js with formName and msg
	in the url; its buttons post back with action go (submit the opener's form) or abort. --->
<cfparam name="url.formName" default="">
<cfparam name="url.msg" default="">
<cfparam name="form.formName" default="">
<cfparam name="form.action" default="">
<cfset variables.formName = url.formName>
<cfif len(form.formName) GT 0>
	<cfset variables.formName = form.formName>
</cfif>
<cfset variables.msg = url.msg>
<cfif len(variables.msg) EQ 0>
	<cfset variables.msg = "this record">
</cfif>
<cfset variables.action = form.action>
<cfinclude template="alwaysInclude.cfm">
<!--- formName names a form on the opener page, so it must be a plain identifier --->
<cfif REFind("^[A-Za-z_][A-Za-z0-9_]*$", variables.formName) EQ 0>
	<p style="color:#FF0000; font-size:14px;">
		This form was not called properly - aborting....
	</p>
	<cfabort>
</cfif>
<cfoutput>
<div align="center">
<b><font color="##FF0000" size="+1">Are you sure you want to delete #encodeForHtml(variables.msg)#?</font></b><br>
<form name="abort" method="post" action="/includes/abort.cfm">
	<input type="hidden" name="formName" value="#encodeForHtml(variables.formName)#">
	<input type="hidden" name="action">
	 <input type="button"
				value="Delete" 
				class="delBtn"
				onmouseover="this.className='delBtn btnhov'"
				onmouseout="this.className='delBtn'"
				onClick="abort.action.value='go';submit();">
	 <input type="button"
				value="Do Nothing" 
				class="savBtn"
				onmouseover="this.className='savBtn btnhov'"
				onmouseout="this.className='savBtn'"
				onClick="abort.action.value='abort';submit();">	
</form>
<cfif variables.action is "go">
	<script>
		window.opener.document.forms['#encodeForJavaScript(variables.formName)#'].submit();
		self.close();
	</script>
<cfelseif variables.action is "abort">
	<script>
		self.close();
	</script>
</cfif>
</div>
</cfoutput>