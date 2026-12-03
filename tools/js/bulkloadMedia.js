/*
tools/js/bulkloadMedia.js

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

Runs the steps of /tools/BulkloadMedia.cfm (reading the uploaded file, checking the rows, loading them)
as a series of short requests to /tools/component/bulkloadMedia.cfc, so a long spreadsheet does not
time out, and shows their progress.
*/

var BULKLOAD_MEDIA_COMPONENT = "/tools/component/bulkloadMedia.cfc";
var BULKLOAD_MEDIA_PAGE = "/tools/BulkloadMedia.cfm";
// A batch of the same user may still be finishing (e.g. after a reload); wait for it this often, this many times.
var BULKLOAD_MEDIA_BUSY_RETRY_MS = 3000;
var BULKLOAD_MEDIA_BUSY_RETRY_LIMIT = 100;
// Links to loaded media records listed on the page, and the most media ids put in a media search link.
var BULKLOAD_MEDIA_LOADED_LINK_LIMIT = 200;

/** bulkloadMediaLowerKeys returns a copy of a parsed json value with the keys of its objects in lower case,
 * as ColdFusion may give struct keys in upper case.
 * @param value the parsed json value.
 * @return the copy.
 */
function bulkloadMediaLowerKeys(value) {
	if ($.isArray(value)) {
		return $.map(value, function (item) { return [bulkloadMediaLowerKeys(item)]; });
	}
	if (value !== null && typeof value === "object") {
		var copy = {};
		$.each(value, function (key, item) {
			copy[key.toLowerCase()] = bulkloadMediaLowerKeys(item);
		});
		return copy;
	}
	return value;
}

/** showBulkloadMediaProgress shows how far a step has got.
 * @param progressBarId the id of a progress element.
 * @param progressTextId the id of an output element for the progress as text.
 * @param verb what is done to each row, e.g. "Read".
 * @param processed the number of rows done.
 * @param total the number of rows.
 * @param running true while more batches are to come, to show the busy indicator.
 */
function showBulkloadMediaProgress(progressBarId, progressTextId, verb, processed, total, running) {
	var bar = $("#" + progressBarId);
	var text = $("#" + progressTextId);
	bar.attr("max", Math.max(total, 1));
	bar.val(processed);
	text.empty();
	if (running) {
		text.append($("<img>").attr({ src: "/shared/images/indicator.gif", alt: "" }).addClass("mr-1"));
	}
	text.append(document.createTextNode(verb + " " + processed.toLocaleString() + " of " + total.toLocaleString() + " rows."));
}

/** runBulkloadMediaBatches calls a batch method of bulkloadMedia.cfc again and again until it reports that it is
 * done or has met a problem; if a request fails, it offers a button to carry on, as the method continues from
 * where it stopped.
 * @param method the name of the batch method: stageRows, validateTable, validateRows or loadRows.
 * @param progressBarId the id of a progress element.
 * @param progressTextId the id of an output element for the progress as text.
 * @param verb what is done to each row, e.g. "Read".
 * @param onBatch function called with the result of each batch, or null.
 * @param onDone function called with the result of the last batch.
 * @param onError function called with a result reporting a problem (with a message).
 */
function runBulkloadMediaBatches(method, progressBarId, progressTextId, verb, onBatch, onDone, onError) {
	var busyRetries = 0;
	function runNextBatch() {
		$.ajax({
			url: BULKLOAD_MEDIA_COMPONENT,
			type: "POST",
			dataType: "json",
			data: {
				method: method,
				returnformat: "plain"
			},
			success: function (response) {
				var result = bulkloadMediaLowerKeys(response);
				if (result.status === "busy") {
					busyRetries = busyRetries + 1;
					if (busyRetries > BULKLOAD_MEDIA_BUSY_RETRY_LIMIT) {
						onError({ status: "error", message: "Another batch of this bulkload has not finished. Reload the page to try again." });
					} else {
						setTimeout(runNextBatch, BULKLOAD_MEDIA_BUSY_RETRY_MS);
					}
					return;
				}
				busyRetries = 0;
				if (result.status === "continue" || result.status === "done") {
					// validateTable is followed by validateRows, so the work is still running when it is done
					showBulkloadMediaProgress(progressBarId, progressTextId, verb, result.processed, result.total, result.status === "continue" || method === "validateTable");
				}
				if (onBatch) {
					onBatch(result);
				}
				if (result.status === "continue") {
					runNextBatch();
				} else if (result.status === "done") {
					onDone(result);
				} else {
					onError(result);
				}
			},
			error: function (jqXHR, textStatus, error) {
				var text = $("#" + progressTextId);
				var continueButton = $("<button>").attr("type", "button").addClass("btn btn-xs btn-primary ml-2").text("Continue");
				continueButton.on("click", function () {
					continueButton.remove();
					runNextBatch();
				});
				text.find("img").remove();
				text.append(document.createTextNode(" Stopped by an error; the work done so far is kept."));
				text.append(continueButton);
				handleFail(jqXHR, textStatus, error, "running a batch of the media bulkloader");
			}
		});
	}
	runNextBatch();
}

/** showBulkloadMediaProblem shows a problem reported by a batch method.
 * @param resultId the id of the element to show it in.
 * @param result the result reporting the problem, with a message.
 * @param advice html giving what to do next, written by this file.
 */
function showBulkloadMediaProblem(resultId, result, advice) {
	var target = $("#" + resultId);
	target.empty();
	target.append($("<p>").addClass("h4 text-danger").text(result.message));
	target.append($("<p>").html(advice));
}

/** buildBulkloadMediaHeaderWarning builds a message asking the user to fix column headers that are probably
 * misspelled or missing, as found by headerProblems in bulkloadMedia.cfc.
 * @param unrecognized array of the file's headers that are not columns of the bulkloader.
 * @param missing array of columns missing from a relationship or label pair the file has the other half of.
 * @return a jQuery element, or null if there is nothing to fix.
 */
function buildBulkloadMediaHeaderWarning(unrecognized, missing) {
	unrecognized = unrecognized || [];
	missing = missing || [];
	if (unrecognized.length === 0 && missing.length === 0) {
		return null;
	}
	var warning = $("<div>").addClass("alert alert-warning").attr("role", "alert");
	warning.append($("<p>").addClass("font-weight-bold mb-1").text("Check the column headers of your file."));
	var list = $("<ul>").addClass("mb-1");
	if (unrecognized.length > 0) {
		list.append($("<li>").text("Not columns of the bulkloader, so their values were ignored: " + unrecognized.join(", ") + ". If one of these is a misspelling of a column in the template, correct it."));
	}
	if (missing.length > 0) {
		list.append($("<li>").text("Missing: " + missing.join(", ") + ". The file has the other column of each pair; add the missing column, or correct the spelling of the header meant for it."));
	}
	warning.append(list);
	warning.append($("<p>").addClass("mb-0").html('Fix the headers and <a href="' + BULKLOAD_MEDIA_PAGE + '">upload the file again</a>; otherwise those values will not be loaded.'));
	return warning;
}

/** runBulkloadMediaStaging reads the uploaded file into the bulkloader table.
 * @param progressBarId the id of a progress element.
 * @param progressTextId the id of an output element for the progress as text.
 * @param resultId the id of the element in which to show the outcome.
 */
function runBulkloadMediaStaging(progressBarId, progressTextId, resultId) {
	runBulkloadMediaBatches("stageRows", progressBarId, progressTextId, "Read", null,
		function (result) {
			var target = $("#" + resultId);
			target.empty();
			if (result.processed === 0) {
				target.append($("<p>").addClass("h4").html('Loaded no rows from the CSV file. The file appears to be just a header with no data. Fix the file and <a href="' + BULKLOAD_MEDIA_PAGE + '">reload</a>.'));
				return;
			}
			if (result.highcharacterexamples && result.highcharacterexamples.length > 0) {
				target.append($("<h3>").addClass("h5").text("Found characters where the encoding is probably important in the input data."));
				target.append($("<p>").html('If these do not appear as the correct characters, the file likely has a different encoding from the one you selected and you probably want to <strong><a href="' + BULKLOAD_MEDIA_PAGE + '">reload</a></strong> this file selecting a different encoding. If these appear as expected, then you selected the correct encoding and can continue to validate.'));
				var examples = $("<ul>").addClass("pb-1 h4 list-unstyled");
				$.each(result.highcharacterexamples, function (i, example) {
					examples.append($("<li>").addClass("text-danger font-weight-bold").text(example));
				});
				target.append(examples);
			}
			if (result.skipped > 0) {
				var rowWord = result.skipped === 1 ? " row" : " rows";
				target.append($("<p>").text("Skipped " + result.skipped.toLocaleString() + rowWord + " of the file with no values in any column (e.g. blank spreadsheet rows saved as lines of commas)."));
			}
			var headerWarning = buildBulkloadMediaHeaderWarning(result.unrecognizedheaders, result.missingheaders);
			if (headerWarning) {
				target.append(headerWarning);
			}
			var recordWord = result.processed === 1 ? " record" : " records";
			var success = $("<div>").addClass("alert alert-success");
			success.append($("<p>").text("Successfully read " + result.processed.toLocaleString() + recordWord + " from the CSV file. Next, check the rows before they are loaded."));
			success.append($("<a>").addClass("btn btn-xs btn-primary").attr("href", BULKLOAD_MEDIA_PAGE + "?action=validate").text("Validate"));
			target.append(success);
		},
		function (result) {
			showBulkloadMediaProblem(resultId, result, 'Fix the errors in the file and <a href="' + BULKLOAD_MEDIA_PAGE + '">reload</a>.');
			if (result.header) {
				var target = $("#" + resultId);
				target.append($("<div>").addClass("mt-1").append($("<strong>").text("Header: ")).append(document.createTextNode("[" + result.header + "]")));
				target.append($("<div>").addClass("mt-1").append($("<strong>").text("Row: ")).append(document.createTextNode("[" + (result.values || []).join(",") + "]")));
			}
		}
	);
}

/** runBulkloadMediaValidation checks the rows in the bulkloader table, then opens the page showing the results.
 * @param progressBarId the id of a progress element.
 * @param progressTextId the id of an output element for the progress as text.
 * @param resultId the id of the element in which to show a problem.
 */
function runBulkloadMediaValidation(progressBarId, progressTextId, resultId) {
	var onError = function (result) {
		showBulkloadMediaProblem(resultId, result, '<a href="' + BULKLOAD_MEDIA_PAGE + '">Start again</a>.');
	};
	runBulkloadMediaBatches("validateTable", progressBarId, progressTextId, "Checked", null,
		function () {
			runBulkloadMediaBatches("validateRows", progressBarId, progressTextId, "Checked", null,
				function () {
					window.location.href = BULKLOAD_MEDIA_PAGE + "?action=validationResults";
				},
				onError
			);
		},
		onError
	);
}

/** runBulkloadMediaLoad loads the checked rows into media records, listing the records created.
 * @param progressBarId the id of a progress element.
 * @param progressTextId the id of an output element for the progress as text.
 * @param resultId the id of the element in which to show the outcome.
 * @param loadedListId the id of a list element for links to the media records created.
 */
function runBulkloadMediaLoad(progressBarId, progressTextId, resultId, loadedListId) {
	var loadedIds = [];
	var addLoaded = function (result) {
		var list = $("#" + loadedListId);
		$.each(result.loaded || [], function (i, loaded) {
			loadedIds.push(loaded.media_id);
			if (loadedIds.length <= BULKLOAD_MEDIA_LOADED_LINK_LIMIT) {
				var item = $("<li>").addClass("my-1");
				item.append($("<a>").attr({ href: "/media/" + encodeURIComponent(loaded.media_id), target: "_blank" }).text(loaded.media_id));
				var summary = loaded.subject;
				if (loaded.description && loaded.description !== loaded.subject) {
					summary = summary + " | " + loaded.description;
				}
				item.append(document.createTextNode(" " + summary));
				list.append(item);
			}
		});
	};
	runBulkloadMediaBatches("loadRows", progressBarId, progressTextId, "Loaded", addLoaded,
		function (result) {
			var target = $("#" + resultId);
			target.empty();
			target.append($("<p>").addClass("h3 text-success").text("Success - loaded " + result.processed.toLocaleString() + " media records"));
			target.append($("<div>").addClass("mt-2").html('<a href="' + BULKLOAD_MEDIA_PAGE + '">Bulkload More Media Records</a>'));
			if (loadedIds.length <= BULKLOAD_MEDIA_LOADED_LINK_LIMIT) {
				target.append($("<div>").addClass("mt-2").append(
					$("<a>").attr("href", "/media/findMedia.cfm?execute=true&method=getMedia&media_id=" + encodeURIComponent(loadedIds.join(","))).text("Show in media search")
				));
			} else {
				target.append($("<p>").addClass("mt-2").text("The first " + BULKLOAD_MEDIA_LOADED_LINK_LIMIT + " media records created are listed below."));
			}
		},
		function (result) {
			var advice = "";
			if (result.processed > 0) {
				advice = result.processed.toLocaleString() + " rows were loaded before the problem and stay loaded; they are listed below. ";
			}
			advice = advice + 'The rows not yet loaded, including the one with the problem, are in the bulkloader table: <a href="' + BULKLOAD_MEDIA_PAGE + '?action=dumpProblems">download them</a>, fix the problem, and upload them to <a href="' + BULKLOAD_MEDIA_PAGE + '">start again</a>.';
			showBulkloadMediaProblem(resultId, result, advice);
			if (result.media_uri) {
				$("#" + resultId).append($("<p>").append($("<strong>").text("MEDIA_URI of the row: ")).append(document.createTextNode(result.media_uri)));
			}
		}
	);
}
