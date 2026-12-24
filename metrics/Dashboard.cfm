<!---

* /metrics/Dashbord.cfm

Copyright 2024 President and Fellows of Harvard College

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

* Dashboard for obtaining annual reporting and other collections metrics.

--->
<cf_rolecheck>

<cfinclude template="/metrics/component/functions.cfc">
<!--- Reached only by GET: the report forms load their results from the component by ajax, and
	the Export Table links come back here with a download action. --->
<cfparam name="url.action" default="">
<cfparam name="url.beginDate" default="">
<cfparam name="url.endDate" default="">
<cfparam name="url.annualReport" default="no">
<cfset variables.action = url.action>
<cfif len(variables.action) EQ 0>
	<cfset variables.action = "showMetrics">
</cfif>
<cfset variables.beginDate = url.beginDate>
<cfset variables.endDate = url.endDate>
<cfset variables.annualReport = url.annualReport>

<!--- If not provided, Set to most recent full fiscal year  --->
<cfset variables.currentYear = DateFormat(now(), "yyyy")>
<cfset variables.previousYear = DateFormat(DateAdd("yyyy", -1, now()),"yyyy")>
<cfif len(variables.endDate) EQ 0>
	<cfif DateCompare(now(),createDate(variables.currentYear,7,1)) LT 0>
		<!--- before the end of the fiscal year, go to end of previous full fiscal year--->
		<cfset variables.endDate = "#variables.previousYear#-06-30">
	<cfelse>
		<cfset variables.endDate = "#variables.currentYear#-06-30">
	</cfif>
	<!--- if we weren't provided a date range in the API call, set the end date for the arbitrary range to today --->
	<cfset variables.currentDate = DateFormat(now(), "yyyy-mm-dd")>
<cfelse>
	<cfset variables.currentDate = variables.endDate>
</cfif>
<cfif len(variables.beginDate) EQ 0>
	<cfset variables.beginDate = '#DateFormat(DateAdd("d",1,DateAdd("yyyy", -1, variables.endDate)),"yyyy-mm-dd")#'>
</cfif>
<!--- store most recent full fiscal year in variables available as defaults for form --->
<cfif DateCompare(now(),createDate(variables.currentYear,7,1)) LT 0>
	<!--- before the end of the fiscal year, go to end of previous full fiscal year--->
	<cfset variables.endDateFiscal = "#variables.previousYear#-06-30">
<cfelse>
	<cfset variables.endDateFiscal = "#variables.currentYear#-06-30">
</cfif>
<cfset variables.beginDateFiscal = '#DateFormat(DateAdd("d",1,DateAdd("yyyy", -1, variables.endDateFiscal)),"yyyy-mm-dd")#'>

<cfswitch expression="#variables.action#">
	<cfcase value="dowloadHoldings">
		<!--- download holdings table as csv  --->
		<cfset variables.csv = getNumbers(beginDate="#variables.beginDate#",endDate="#variables.endDate#",returnAs="csv",annualReport="#variables.annualReport#")>
		<cfheader name="Content-Type" value="text/csv">
		<cfset variables.beginDate = rereplace(variables.beginDate,'[^0-9]','','all')>
		<cfset variables.endDate = rereplace(variables.endDate,'[^0-9]','','all')>
		<cfset variables.targetFile = "Holdings_#variables.beginDate#_to_#variables.endDate#.csv">
		<cfheader name="Content-disposition" value="attachment;filename=#variables.targetFile#">
		<cfoutput>#variables.csv#</cfoutput>
		<cfabort>
	</cfcase>
	<cfcase value="dowloadAcquisitions">
		<!--- download accessions table as csv  --->
		<cfset variables.csv = getAcquisitions(beginDate="#variables.beginDate#",endDate="#variables.endDate#",returnAs="csv",annualReport="#variables.annualReport#")>
		<cfheader name="Content-Type" value="text/csv">
		<cfset variables.beginDate = rereplace(variables.beginDate,'[^0-9]','','all')>
		<cfset variables.endDate = rereplace(variables.endDate,'[^0-9]','','all')>
		<cfset variables.targetFile = "Acquisitions_#variables.beginDate#_to_#variables.endDate#.csv">
		<cfheader name="Content-disposition" value="attachment;filename=#variables.targetFile#">
		<cfoutput>#variables.csv#</cfoutput>
		<cfabort>
	</cfcase>
	<cfcase value="dowloadLoanActivity">
		<!--- download loan table as csv  --->
		<cfset variables.csv = getLoanNumbers(beginDate="#variables.beginDate#",endDate="#variables.endDate#",returnAs="csv",annualReport="#variables.annualReport#")>
		<cfheader name="Content-Type" value="text/csv">
		<cfset variables.beginDate = rereplace(variables.beginDate,'[^0-9]','','all')>
		<cfset variables.endDate = rereplace(variables.endDate,'[^0-9]','','all')>
		<cfset variables.targetFile = "Loan_Activity_#variables.beginDate#_to_#variables.endDate#.csv">
		<cfheader name="Content-disposition" value="attachment;filename=#variables.targetFile#">
		<cfoutput>#variables.csv#</cfoutput>
		<cfabort>
	</cfcase>
	<cfcase value="dowloadMediaActivity">
		<!--- download media table as csv  --->
		<cfset variables.csv = getMediaNumbers(beginDate="#variables.beginDate#",endDate="#variables.endDate#",returnAs="csv",annualReport="#variables.annualReport#")>
		<cfheader name="Content-Type" value="text/csv">
		<cfset variables.beginDate = rereplace(variables.beginDate,'[^0-9]','','all')>
		<cfset variables.endDate = rereplace(variables.endDate,'[^0-9]','','all')>
		<cfset variables.targetFile = "Media_Activity_#variables.beginDate#_to_#variables.endDate#.csv">
		<cfheader name="Content-disposition" value="attachment;filename=#variables.targetFile#">
		<cfoutput>#variables.csv#</cfoutput>
		<cfabort>
	</cfcase>
	<cfcase value="dowloadCitationActivity">
		<!--- download citation table as csv  --->
		<cfset variables.csv = getCitationNumbers(beginDate="#variables.beginDate#",endDate="#variables.endDate#",returnAs="csv",annualReport="#variables.annualReport#")>
		<cfheader name="Content-Type" value="text/csv">
		<cfset variables.beginDate = rereplace(variables.beginDate,'[^0-9]','','all')>
		<cfset variables.endDate = rereplace(variables.endDate,'[^0-9]','','all')>
		<cfset variables.targetFile = "Citation_Activity_#variables.beginDate#_to_#variables.endDate#.csv">
		<cfheader name="Content-disposition" value="attachment;filename=#variables.targetFile#">
		<cfoutput>#variables.csv#</cfoutput>
		<cfabort>
	</cfcase>
	<cfcase value="dowloadGeoreferenceActivity">
		<!--- download georeference activity table as csv  --->
		<cfset variables.csv = getGeorefNumbers(beginDate="#variables.beginDate#",endDate="#variables.endDate#",returnAs="csv",annualReport="#variables.annualReport#")>
		<cfheader name="Content-Type" value="text/csv">
		<cfset variables.beginDate = rereplace(variables.beginDate,'[^0-9]','','all')>
		<cfset variables.endDate = rereplace(variables.endDate,'[^0-9]','','all')>
		<cfset variables.targetFile = "Georef_Activity_#variables.beginDate#_to_#variables.endDate#.csv">
		<cfheader name="Content-disposition" value="attachment;filename=#variables.targetFile#">
		<cfoutput>#variables.csv#</cfoutput>
		<cfabort>
	</cfcase>
	<cfcase value="downloadVisitorsMediareqs">
		<!--- download Visitor and Media activity table as csv  --->
		<cfset variables.csv = getVisitorsMediaRequests(beginDate="#variables.beginDate#",endDate="#variables.endDate#",returnAs="csv",annualReport="#variables.annualReport#")>
		<cfheader name="Content-Type" value="text/csv">
		<cfset variables.beginDate = rereplace(variables.beginDate,'[^0-9]','','all')>
		<cfset variables.endDate = rereplace(variables.endDate,'[^0-9]','','all')>
		<cfset variables.targetFile = "VisitorMedia_Activity_#variables.beginDate#_to_#variables.endDate#.csv">
		<cfheader name="Content-disposition" value="attachment;filename=#variables.targetFile#">
		<cfoutput>#variables.csv#</cfoutput>
		<cfabort>
	</cfcase>

	
	<cfcase value="showMetrics">
		<cfset pageTitle="Metrics Dashboard">
		<cfinclude template="/shared/_header.cfm">
		<script type="text/javascript" src="/metrics/js/metrics.js"></script> 
		<cfoutput>
			<script>
				$(document).ready(function() {
					$("##beginDate").datepicker({ dateFormat: 'yy-mm-dd'});
					$("##endDate").datepicker({ dateFormat: 'yy-mm-dd'});
				});
				function toggleRow() {
					const cells = document.querySelectorAll('.toggle1');
					cells.forEach(function(cell) {
						cell.classList.toggle('hidden');
					});
				}
			</script>
		</cfoutput>
		<meta name="theme-color" content="#563d7c">
		<cfoutput>
			<div class="container-fluid" id="content" aria-label="Select report type and dates">
				<div class="row">
				<br clear="all">	
					<nav id="sidebarMenu" class="col-md-3 col-lg-2 d-md-block sidebar" style="background-color: ##efeded;border: ##e3e3e3;">
						<div class="sidebar-sticky py-4 px-2" style="background-color: ##efeded;">
							<div class="accordion" id="accordionExample">
								<div class="card">
									<div class="card-header" id="headingAnnual">
										<h2 class="mb-0">
										<button class="btn btn-link collapsed" type="button" data-toggle="collapse" data-target="##collapseAnnual" aria-expanded="true" aria-controls="collapseAnnual">
											Annual Reports
										</button>
										</h2>
									</div>
									<div id="collapseAnnual" class="collapse show" style="border: 2px solid ##deedec;" aria-labelledby="headingAnnual" data-parent="##accordionExample">
										<div class="card-body">
											<form class="py-2" id="loadReportFormAnnual">
												<div class="form-group">
													<input type="hidden" name="returnFormat" value="plain">
													<input type="hidden" name="annualReport" value="yes" class="data-entry-input">
													<!---Make sure the year before the existing year of collections_reported_metrics exists  ...Table outside of MCZBASE schema called ARCHIVES_<date> (eg., 20180701)--->
													<h3 class="h4 text-muted mt-1 mb-2">Select Fiscal Year</h3>
													<cfquery name="fyDates" datasource="uam_god" cachedwithin="#createtimespan(0,0,0,0)#">
														SELECT
															distinct 'FY' || to_char(reported_date, 'yyyy') as fiscal_year_option,reported_date,
														TO_CHAR(
															CASE 
																WHEN EXTRACT(MONTH FROM reported_date) >= 4 
																THEN TO_DATE((EXTRACT(YEAR FROM reported_date) - 1) || '-07-01', 'YYYY-MM-DD')
																ELSE TO_DATE((EXTRACT(YEAR FROM reported_date) - 1) || '-07-01', 'YYYY-MM-DD')
															END, 'YYYY-MM-DD'
														) AS beginDateFiscal,
														TO_CHAR(
															CASE 
																WHEN EXTRACT(MONTH FROM reported_date) >= 4 
																THEN TO_DATE((EXTRACT(YEAR FROM reported_date)) || '-06-30', 'YYYY-MM-DD')
																ELSE TO_DATE(EXTRACT(YEAR FROM reported_date) || '-06-30', 'YYYY-MM-DD')
															END, 'YYYY-MM-DD'
														) AS endDateFiscal
														FROM MCZBASE.collections_reported_metrics
														ORDER by reported_date DESC
													</cfquery>
													<select id="fiscalYear" name="fiscalYear" required class="data-entry-input my-1">
														
														<cfloop query = "fyDates">
															<option value="#fyDates.beginDateFiscal#,#fyDates.endDateFiscal#">#fyDates.fiscal_year_option#</option>
														</cfloop>
													</select>
													<!-- Hidden fields to store beginDate and endDate -->
													<input type="hidden" id="beginDateFiscal" name="beginDate" value="#fyDates.beginDateFiscal#">
													<input type="hidden" id="endDateFiscal" name="endDate" value="#fyDates.endDateFiscal#">
													
													<h3 class="h4 text-muted mt-3">Report to Show</h3>
													<label for="method" class="sr-only">Report To Show</label>
													
													<select id="method" name="method" class="my-1 data-entry-input">
														<option value="getNumbers" selected="selected">Annual Report: Holdings</option>
														<option value="getAcquisitions">Annual Report: Acquisitions</option>
														<option value="getLoanNumbers">Annual Report: Loan Activity</option>
														<option value="getMediaNumbers">Annual Report: Media</option>
														<option value="getCitationNumbers">Annual Report: Citations</option>
														<option value="getGeorefNumbers">Annual Report: Georeferences</option>
														<option value="getVisitorsMediaRequests">Annual Report: Visitors and Media Requests</option>
													</select>
												</div>
												<button type="submit" value="Show Report" id="loadReportFormAnnual" class="my-2 btn-xs btn btn-primary">Show Annual Report</button>
											</form>
											<!---This takes the two dates: beginDate and endDate from the dropdown to pass it to the hideen values so that it can become a --->
											<script>
												document.addEventListener('DOMContentLoaded', function() {
													document.getElementById('fiscalYear').addEventListener('change', function() {
														var combinedValue = this.value;
														var parts = combinedValue.split(',');
														document.getElementById('beginDateFiscal').value = parts[0]; // Sets the beginDate
														document.getElementById('endDateFiscal').value = parts[1]; // Sets the endDate
													});
												});
											</script>
										</div>
									</div>
								</div>
								<div class="card">
									<div class="card-header" id="headingArbitrary">
										<h2 class="mb-0">
										<button class="btn btn-link" type="button" data-toggle="collapse" data-target="##collapseArbitrary" aria-expanded="false" aria-controls="collapseArbitrary">
											Custom Reports
										</button>
										</h2>
									</div>
									<div id="collapseArbitrary" class="collapse" style="border: 2px solid ##deedec;" aria-labelledby="headingArbitrary" data-parent="##accordionExample">
										<div class="card-body">
											<form class="py-2" id="loadReportFormArbitrary">
												<div class="form-group">
													<h3 class="h4 text-muted mt-1 mb-0">Select Report Date Range</h3>
													<input type="hidden" name="returnFormat" value="plain">
													<input type="hidden" name="annualReport" value="no" class="data-entry-input">
													<div class="row mx-0">
														<div class="col-12 px-0">
															<div class="col-12 col-md-6 pl-0 pr-1 float-left">
																<label for="beginDate" class="data-entry-label mt-2">Begin Date</label>
																<input name="beginDate" id="beginDate" type="text" class="mb-1 datetimeinput data-entry-input" placeholder="yyyy-mm-dd" value="#encodeForHtml(variables.beginDate)#" aria-label="start of range for dates to display metrics.">
															</div>
															<div class="col-12 col-md-6 pl-1 pr-0 float-left">
																<label for="endDate" class="data-entry-label mt-2">End Date</label>
																<input name="endDate" id="endDate" type="text" class="mb-1 datetimeinput data-entry-input" placeholder="yyyy-mm-dd" value="#encodeForHtml(variables.currentDate)#" aria-label="end of range for dates to display metrics.">
															</div>
															<script>
																$(document).ready(function() {
																	$("##beginDate").datepicker({ dateFormat: 'yy-mm-dd'});
																	$("##endDate").datepicker({ dateFormat: 'yy-mm-dd'});
																});
															</script>
														</div>
													</div>
													<h3 class="h4 text-muted mt-3">Report to Show</h3>
													<label for="method" class="sr-only">Report To Show</label>
													<select id="method" name="method" class="my-1 data-entry-input">
														<option value="getNumbers" selected="selected">Holdings</option>
														<option value="getAcquisitions">Acquisitions</option>
														<option value="getLoanNumbers">Loan Activity</option>
														<option value="getMediaNumbers">Media</option>
														<option value="getCitationNumbers">Citations</option>
														<option value="getGeorefNumbers">Georeferences</option>
													</select>
												</div>
												<button type="submit" value="Show Report" id="loadReportFormArbitrary" class="btn btn-primary btn-xs my-2">Show Custom Report</button>
											</form>
										</div>
									</div>
								</div>

							</div>
							<script>
								$(document).ready(function() {
									$('##loadReportFormArbitrary').on('submit',function(event){ event.preventDefault(); loadReportArbitrary(); } );
								});
								function loadReportArbitrary(){
									$('##arbitraryNumbersDiv').html("Loading...");
									$.ajax(
										{
											url: '/metrics/component/functions.cfc',
											type: 'GET', 
											data: $('##loadReportFormArbitrary').serialize()
										}
									).done(
										function(response) {
											console.log(response);
											$('##arbitraryNumbersDiv').html(response);
											$('##arbitraryNumbersDiv').show();
										}
									).fail(function(jqXHR,textStatus,error){
										$('##annualNumbersDiv').html("Error Loading Metrics");
										handleFail(jqXHR,textStatus,error,"loading metrics for date range.");
									});
								}
							</script>
							<script>
								$(document).ready(function() {
									$('##loadReportFormAnnual').on('submit',function(event){ event.preventDefault(); loadReportAnnual(); } );
								});
								function loadReportAnnual(){
									$('##annualNumbersDiv').html("Loading...");
									$.ajax(
										{
											url: '/metrics/component/functions.cfc',
											type: 'GET', 
											data: $('##loadReportFormAnnual').serialize()
										}
									).done(
										function(response) {
											console.log(response);
											$('##annualNumbersDiv').html(response);
											$('##annualNumbersDiv').show();
										}
									).fail(function(jqXHR,textStatus,error){
										$('##annualNumbersDiv').html("Error Loading Metrics");
										handleFail(jqXHR,textStatus,error,"loading metrics for date range.");
									});
								}
							</script>
							<script>
								 document.addEventListener('DOMContentLoaded', function () {
									
									function checkFormVisibilityAnnual() {
										if ($('##collapseAnnual').hasClass('show')) {
											$('##divAnnualReportResults').css("display","block");
										} else {
											$('##divAnnualReportResults').css("display","none");
										}
									}
									
									function checkFormVisibilityArbitrary() {
										if ($('##collapseArbitrary').hasClass('show')) {
											$('##divArbitraryRangeResults').css("display","block");
										} else {
											$('##divArbitraryRangeResults').css("display","none");
										}
									}

									$('##collapseAnnual').on('hidden.bs.collapse', checkFormVisibilityAnnual);
									$('##collapseAnnual').on('shown.bs.collapse', checkFormVisibilityAnnual);
									 
									$('##collapseArbitrary').on('hidden.bs.collapse', checkFormVisibilityArbitrary);
									$('##collapseArbitrary').on('shown.bs.collapse', checkFormVisibilityArbitrary);

									checkFormVisibilityAnnual();
									checkFormVisibilityArbitrary();
								});

								function displayResultsAnnual() {
									$('##divAnnualReportResults').innerHTML = '<p>Results from CFC function query appear here.</p>';
									$('##divAnnualReportResults').style.display = 'block';
								}
								function displayResultsArbitrary() {
									$('##divArbitraryRangeResults').innerHTML = '<p>Results from CFC function query appear here.</p>';
									$('##divArbitraryRangeResults').style.display = 'block';
								}
							</script>
						</div>
					</nav>
					<main role="main" class="col-md-9 px-3 ml-sm-auto col-lg-10 mb-3" aria-live="assertive">
						<div class="card-body">
							<div class="col-12 px-0 mt-4">
								<h1 class="h2 mb-1 pb-2 px-2 pt-2 w-100">MCZbase Metrics </h1>
								<div id="divArbitraryRangeResults" class="px-4" style="border: 2px solid ##deedec;">
									<cfset variables.arbitraryRangeSummaryNumbersBlock=getNumbers(endDate="#variables.endDate#",beginDate="#variables.beginDate#",annualReport="no")>
									<div id="arbitraryNumbersDiv" class="py-2"> 
										#variables.arbitraryRangeSummaryNumbersBlock#
									</div>
								</div>
								<div id="divAnnualReportResults" class="px-4" style="border: 2px solid ##deedec;">
									<cfset variables.annualSummaryNumbersBlock=getNumbers(endDate="#variables.endDate#",beginDate="#variables.beginDate#",annualReport="yes")>
									<div id="annualNumbersDiv" class="py-2"> 
										#variables.annualSummaryNumbersBlock#
									</div>
								</div>
							</div>
						</div>
					</main>
				</div>
			</div>
		</cfoutput>
		<cfinclude template="/shared/_footer.cfm">
	</cfcase>
	<cfdefaultcase>
		<cfoutput>
			Error: Unknown action
		</cfoutput>
	</cfdefaultcase>
</cfswitch>
<script>
	function toggleRow() {
		const cells = document.querySelectorAll('.toggle1');
		cells.forEach(function(cell) {
			cell.classList.toggle('hidden');
		});
	}
</script>
