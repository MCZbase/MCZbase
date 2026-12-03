/** Functions related to specimens used on any /specimens/ page */

/** Functions for loading result set summary information */

/** Load information about georeferences in a result set into a target div.
*/
function loadCatalogedItemCount (result_id,targetDivId,prefix,suffix) { 
	jQuery.ajax({
		url: "/specimens/component/manage.cfc",
		data : {
			method : "getCatalogedItemCount",
			result_id: result_id
		},
		success: function (result) {
			$("#" + targetDivId ).html(prefix + result + suffix);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading catalogedItem count");
		},
		dataType: "html"
	});
};

/** Load information about georeferences in a result set into a target div.
*/
function loadGeoreferenceSummaryHTML (result_id,targetDivId) { 
	jQuery.ajax({
		url: "/specimens/component/manage.cfc",
		data : {
			method : "getGeoreferenceSummaryHTML",
			result_id: result_id
		},
		success: function (result) {
			$("#" + targetDivId ).html(result);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading georeference summary");
		},
		dataType: "html"
	});
};

/** Load information about georeferences in a result set into a target div.
*/
function loadGeoreferenceCount (result_id,targetDivId,prefix,suffix) { 
	jQuery.ajax({
		url: "/specimens/component/manage.cfc",
		data : {
			method : "getGeoreferenceCount",
			result_id: result_id
		},
		success: function (result) {
			$("#" + targetDivId ).html(prefix + result + suffix);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading georeference count");
		},
		dataType: "html"
	});
};

/** Load information about collections in a result set into a target div.
*/
function loadCollectionsSummaryHTML (result_id,targetDivId) { 
	jQuery.ajax({
		url: "/specimens/component/manage.cfc",
		data : {
			method : "getCollectionsSummaryHTML",
			result_id: result_id
		},
		success: function (result) {
			$("#" + targetDivId ).html(result);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading collections summary");
		},
		dataType: "html"
	});
};

/** Load information about catalog number prefixes in a result set into a target div.
*/
function loadPrefixesSummaryHTML (result_id,targetDivId) { 
	jQuery.ajax({
		url: "/specimens/component/manage.cfc",
		data : {
			method : "getPrefixesSummaryHTML",
			result_id: result_id
		},
		success: function (result) {
			$("#" + targetDivId ).html(result);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading prefix summary");
		},
		dataType: "html"
	});
};

/** Load information about countries in a result set into a target div.
*/
function loadCountriesSummaryHTML (result_id,targetDivId) { 
	jQuery.ajax({
		url: "/specimens/component/manage.cfc",
		data : {
			method : "getCountriesSummaryHTML",
			result_id: result_id
		},
		success: function (result) {
			$("#" + targetDivId ).html(result);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading country summary");
		},
		dataType: "html"
	});
};

/** Load information about families in a result set into a target div.
*/
function loadFamiliesSummaryHTML (result_id,targetDivId) { 
	jQuery.ajax({
		url: "/specimens/component/manage.cfc",
		data : {
			method : "getFamiliesSummaryHTML",
			result_id: result_id
		},
		success: function (result) {
			$("#" + targetDivId ).html(result);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading family summary");
		},
		dataType: "html"
	});
};


/** Load information about accessions in a result set into a target div.
*/
function loadAccessionsSummaryHTML (result_id,targetDivId) { 
	jQuery.ajax({
		url: "/specimens/component/manage.cfc",
		data : {
			method : "getAccessionsSummaryHTML",
			result_id: result_id
		},
		success: function (result) {
			$("#" + targetDivId ).html(result);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading accession summary");
		},
		dataType: "html"
	});
};

/** Load information about localities in a result set into a target div.
*/
function loadLocalitiesSummaryHTML (result_id,targetDivId) { 
	jQuery.ajax({
		url: "/specimens/component/manage.cfc",
		data : {
			method : "getLocalitiesSummaryHTML",
			result_id: result_id
		},
		success: function (result) {
			$("#" + targetDivId ).html(result);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading locality summary");
		},
		dataType: "html"
	});
};


/** Load information about collecting events in a result set into a target div.
*/
function loadCollEventsSummaryHTML (result_id,targetDivId) { 
	jQuery.ajax({
		url: "/specimens/component/manage.cfc",
		data : {
			method : "getCollEventsSummaryHTML",
			result_id: result_id
		},
		success: function (result) {
			$("#" + targetDivId ).html(result);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading collecting event summary");
		},
		dataType: "html"
	});
};

/** Load information about parts in a result set into a target div.
*/
function loadPartsSummaryHTML (result_id,targetDivId) { 
	jQuery.ajax({
		url: "/specimens/component/manage.cfc",
		data : {
			method : "getPartsSummaryHTML",
			result_id: result_id
		},
		success: function (result) {
			$("#" + targetDivId ).html(result);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading part summary");
		},
		dataType: "html"
	});
};

/** Load information about parts in a result set into a target div.
*/
function loadPreservationsSummaryHTML (result_id,targetDivId) { 
	jQuery.ajax({
		url: "/specimens/component/manage.cfc",
		data : {
			method : "getPreservationsSummaryHTML",
			result_id: result_id
		},
		success: function (result) {
			$("#" + targetDivId ).html(result);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading preserve type summary");
		},
		dataType: "html"
	});
};

/** Create a dialog for displaying container placement of a specimen part. 
  * 
  * @param collection_object_id the specimen part for which to retrieve the container placement.
  * @param dialogid the id of the div that is to contain the dialog, without a leading # selector.
  */
function openPartContainersDialog(collection_object_id, dialogid) { 
	var title = "Part Container Placement";
	console.log(dialogid);
	var dialogElement = $("#" + dialogid);

	// Check if dialog already exists and close it first if it does
	if (dialogElement.hasClass('ui-dialog-content')) {
		try {
			dialogElement.dialog('close');
			dialogElement.dialog('destroy');
		} catch (e) {}
	}

	var content = '<div id="'+dialogid+'_div" class="col-12 px-1 px-xl-2" style="overflow: scroll-y;">Loading....</div>';
	var thedialog = dialogElement.html(content)
	.dialog({
		title: title,
		autoOpen: false,
		dialogClass: 'ui-widget-header left-3',
		modal: false,
		stack: true,
		height: 'auto',
		width: 'auto',
		maxWidth: 600,
		minHeight: 500,
      maxHeight: window.innerHeight,
		draggable:true,
		buttons: {
			"Close Dialog": function() {
				$(this).dialog('close');
			}
		},
		open: function (event, ui) {
			// center the dialog in the viewport
			var dialog = $(this).dialog('widget');
			dialog.css({
				'position': 'fixed',
				'top': '50%',
				'left': '50%',
				'transform': 'translate(0%, -50%)'
			});

			if (typeof(getMaxZIndex) === "function") { 
				// force the dialog to lay above any other elements in the page.
				var maxZindex = getMaxZIndex();
				$('.ui-dialog').css({'z-index': maxZindex + 6 });
				$('.ui-widget-overlay').css({'z-index': maxZindex + 5 });
			}; 
		},
		close: function(event,ui) {
			setTimeout(function() { 
				$("#"+dialogid+"_div").remove();
			}, 100);
		}
	});
	thedialog.dialog('open');
	jQuery.ajax({
		url: "/specimens/component/functions.cfc",
		type: "get",
		data: {
			method: "getPartContainersHTML",
			returnformat: "plain",
			collection_object_id: collection_object_id
		},
		success: function(data) {
			console.log("data loaded");
			console.log($("#"+dialogid+"_div").length);
			console.log($("#"+dialogid).length);
			$("#"+dialogid+"_div").html(data);
		},
		error: function (jqXHR, status, error) {
			var message = "";
			if (error == 'timeout') { 
				message = ' Server took too long to respond.';
			} else { 
				message = jqXHR.responseText;
			}
			$("#"+dialogid+"_div").html("Error (" + error + "): " + message );
		}
	});
}

/** Create a dialog for displaying container history of a specimen part. 
  * 
  * @param container_id the primary key for the container for which to retrieve the container 
  *   placement history.
  * @param dialogid the id of the div that is to contain the dialog, without a leading # selector.
  */
function openPartContainerHistoryDialog(container_id, dialogid) { 
	var title = "Part Container Placement History";
	console.log(dialogid);
	var dialogElement = $("#" + dialogid);

	// Check if dialog already exists and close it first if it does
	if (dialogElement.hasClass('ui-dialog-content')) {
		try {
			dialogElement.dialog('close');
			dialogElement.dialog('destroy');
		} catch (e) {}
	}

	var content = '<div id="'+dialogid+'_div" class="col-12 px-1 px-xl-2" style="overflow: scroll-y;">Loading....</div>';
	var thedialog = dialogElement.html(content)
	.dialog({
		title: title,
		autoOpen: false,
		dialogClass: 'ui-widget-header left-3',
		modal: false,
		stack: true,
		height: 'auto',
		width: 'auto',
		maxWidth: 800,
		minHeight: 500,
      maxHeight: window.innerHeight,
		draggable:true,
		buttons: {
			"Close Dialog": function() {
				$(this).dialog('close');
			}
		},
		open: function (event, ui) {
			// center the dialog in the viewport
			var dialog = $(this).dialog('widget');
			dialog.css({
				'position': 'fixed',
				'top': '50%',
				'left': '50%',
				'transform': 'translate(0%, -50%)'
			});

			if (typeof(getMaxZIndex) === "function") { 
				// force the dialog to lay above any other elements in the page.
				var maxZindex = getMaxZIndex();
				$('.ui-dialog').css({'z-index': maxZindex + 6 });
				$('.ui-widget-overlay').css({'z-index': maxZindex + 5 });
			}; 
		},
		close: function(event,ui) {
			setTimeout(function() { 
				$("#"+dialogid+"_div").remove();
			}, 100);
		}
	});
	thedialog.dialog('open');
	jQuery.ajax({
		url: "/containers/component/public.cfc",
		type: "get",
		data: {
			method: "getContainerHistoryHTML",
			returnformat: "plain",
			container_id: container_id
		},
		success: function(data) {
			console.log("data loaded");
			$("#"+dialogid+"_div").html(data);
		},
		error: function (jqXHR, textStatus, error) {
			handleFail(jqXHR,textStatus,error,"loading container history");
		}
	});
}

/** Stop a form being submitted when a pick field wasn't picked from its list, as only the
 * picked id is saved.
 * @param pickFields array of { name: id of the text input, id: id of its hidden id input,
 *   label: what to call the field in the message, required: optional, true if an item must be
 *   picked even when the text input is empty }; disabled text inputs are skipped.
 * @param feedbackId the id of the output element for the list of problems.
 * @return true if the form can be submitted, false otherwise.
 */
function checkPickFields(pickFields, feedbackId) {
	var problems = [];
	var firstProblem = null;
	$.each(pickFields, function(i, field) {
		var nameInput = $('#' + field.name);
		nameInput.removeClass('is-invalid').removeAttr('aria-invalid');
		if (nameInput.length == 0 || nameInput.prop('disabled')) { return; }
		var hasText = $.trim(nameInput.val()).length > 0;
		var hasId = $.trim($('#' + field.id).val()).length > 0;
		if (!hasId && (hasText || field.required === true)) {
			nameInput.addClass('is-invalid').attr('aria-invalid', 'true');
			problems.push(field.label);
			if (firstProblem == null) { firstProblem = nameInput; }
		}
	});
	var feedback = $('#' + feedbackId);
	feedback.empty();
	if (problems.length == 0) { return true; }
	feedback.append($('<span>').text('Select an item from the pick list that appears as you type for: '));
	var list = $('<ul>');
	$.each(problems, function(i, label) { list.append($('<li>').text(label)); });
	feedback.append(list);
	firstProblem.focus();
	return false;
}

/** Clear a pick field's id when its text is typed into after a pick, so an edited name isn't
 * saved with the id of the item picked before; picking again sets the id.
 * @param nameId the id of the text input.
 * @param idId the id of its hidden id input.
 * @param onClear optional function to call when the id is cleared.
 */
function clearPickedIdOnEdit(nameId, idId, onClear) {
	$('#' + nameId).on('input', function() {
		if ($('#' + idId).val() != '') {
			$('#' + idId).val('');
			if (typeof onClear === 'function') { onClear(); }
		}
	});
}
