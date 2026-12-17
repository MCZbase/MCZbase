/**  vocabulary_scripts.js
 * Place scripts that should be available to support GUIDs and other external controlled vocabularies here.

Copyright 2020 President and Fellows of Harvard College

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

*/

/* GUID controls.
 * A set of guid controls is rendered by getGuidControlHtml() in /shared/component/vocab_control.cfc,
 * with element ids derived from the name of the guid field:
 *   {fieldName}_guid_type      select of guid types
 *   {fieldName}_search         Edit/Find button: Edit shows the input, Find opens a search on the guid provider
 *   {fieldName}                text input for the guid
 *   {fieldName}_link           the guid as a link, shown in place of the input when the guid is valid
 *   {fieldName}_previous       the saved guid as a link, shown while the guid is being changed
 *   {fieldName}_previous_link  the link within {fieldName}_previous
 * Pages call initGuidControl() for each set, and guidSaved() after a successful save.
 */

/** Set up a set of guid controls rendered by getGuidControlHtml().
 *
 * @param fieldName the name of the guid field, from which the ids of the controls are derived.
 * @param searchTextFunction a function returning the name to search for on the guid provider.
 * @param nameSelector optional jQuery selector for the inputs that make up that name; when one
 *   changes, the Find search is updated.
 * @see getGuidControlHtml in /shared/component/vocab_control.cfc
 */
function initGuidControl(fieldName, searchTextFunction, nameSelector) {
	var typeControl = fieldName + '_guid_type';
	var searchControl = fieldName + '_search';
	var linkControl = fieldName + '_link';
	var previousControl = fieldName + '_previous';
	setGuidControlVisibility(typeControl, fieldName, linkControl, searchControl, previousControl);
	$('#'+searchControl).on('click', function (evt) {
		switchGuidEditToFind(fieldName, searchControl, linkControl, evt, previousControl);
	});
	$('#'+typeControl).on('change', function () {
		changeGuidType(typeControl, fieldName, linkControl, searchControl, searchTextFunction(), previousControl);
	});
	$('#'+fieldName).on('blur', function () {
		getGuidTypeInfo($('#'+typeControl).val(), fieldName, linkControl, searchControl, searchTextFunction(), previousControl);
	});
	if (nameSelector) {
		$(nameSelector).on('change', function () {
			updateGuidSearchLink(searchControl, searchTextFunction());
		});
	}
};

/** After a successful save, make the saved guid the previous value for the next edit, and hide
 * the previous value.
 *
 * @param fieldName the name of the guid field, as passed to initGuidControl().
 */
function guidSaved(fieldName) {
	var guid = $('#'+fieldName).val();
	var previousLink = $('#'+fieldName+'_previous_link');
	if (guid.length == 0) {
		previousLink.text("").attr("href", "");
	} else {
		var href = guid;
		if ($('#'+fieldName+'_link').text() == guid) {
			href = $('#'+fieldName+'_link').attr("href");
		}
		previousLink.text(guid).attr("href", href);
	}
	$('#'+fieldName+'_previous').hide();
};

/** Set which of a set of guid controls are visible when a page loads: the input is hidden when
 * it holds a valid guid (shown as a link instead) or when both it and the guid type are empty,
 * and is shown otherwise, with the previous value, when a saved guid fails the pattern for its
 * type, so that it can be corrected.  Links and buttons without text or target are hidden, as
 * they would otherwise still take keyboard focus.
 *
 * @param typeControl the id for the select of guid types, without # id selector.
 * @param inputControl the id for the guid text input, without # id selector.
 * @param linkControl the id for the anchor showing the guid as a link, without # id selector.
 * @param searchControl the id for the Edit/Find anchor, without # id selector.
 * @param previousControl the id for the element holding the previous value, without # id selector.
 */
function setGuidControlVisibility(typeControl, inputControl, linkControl, searchControl, previousControl) {
	var input = $('#'+inputControl);
	var hasValue = input.val().length > 0;
	var hasType = ($('#'+typeControl).val() || "").length > 0;
	var showInput = true;
	if (hasValue && input.get(0).checkValidity()) {
		showInput = false;
	} else if (!hasValue && !hasType) {
		showInput = false;
	}
	input.toggle(showInput);
	$('#'+linkControl).toggle(!showInput && $('#'+linkControl).text().trim().length > 0);
	if (showInput) {
		setGuidSearchMode(searchControl, 'find');
		showPreviousGuid(previousControl);
	} else {
		$('#'+previousControl).hide();
	}
	setGuidSearchVisibility(searchControl);
};

/** Show the previous value of a guid, if there is one.
 *
 * @param previousControl the id for the element holding the previous value, without # id selector.
 */
function showPreviousGuid(previousControl) {
	$('#'+previousControl).toggle($('#'+previousControl+' a').text().trim().length > 0);
};

/** Set an Edit/Find anchor to Edit (shows the guid input) or Find (opens a search on the guid
 * provider).
 *
 * @param searchControl the id for the Edit/Find anchor, without # id selector.
 * @param mode 'edit' or 'find'.
 */
function setGuidSearchMode(searchControl, mode) {
	var search = $('#'+searchControl);
	search.addClass("btn btn-xs btn-secondary");
	if (mode == 'edit') {
		search.text("Edit");
		search.addClass("editGuidButton");
		search.removeClass("findGuidButton external");
	} else {
		search.text("Find");
		search.removeClass("editGuidButton");
		search.addClass("findGuidButton external");
	}
};

/** Hide an Edit/Find anchor that has no text, or that is a Find without a target (as when no
 * guid type is selected), and show it otherwise.
 *
 * @param searchControl the id for the Edit/Find anchor, without # id selector.
 */
function setGuidSearchVisibility(searchControl) {
	var search = $('#'+searchControl);
	var hasText = search.text().trim().length > 0;
	var hasTarget = search.hasClass('editGuidButton') || (search.attr('href') || "").length > 0;
	search.toggle(hasText && hasTarget);
};

/** Point the Find search at a new name, using the search uri of the selected guid type.
 *
 * @param searchControl the id for the Edit/Find anchor, without # id selector.
 * @param searchText the name to search for on the guid provider.
 */
function updateGuidSearchLink(searchControl, searchText) {
	var searchUri = $('#'+searchControl).attr('data-search-uri') || "";
	if (searchUri.length > 0) {
		$('#'+searchControl).attr("href", searchUri + encodeURIComponent(searchText));
	}
};

/** On a click of an Edit button, show the guid input, with the previous value beneath it, and
 * change the button to Find.  A click on Find follows its link to the guid provider's search.
 *
 * @param inputControl the id for the input of type text that allows the GUID to be edited, without # id selector.
 * @param searchControl the id for the button which displays Edit or Find, without # id selector.
 * @param linkControl the id for the anchor tag which displays the guid as a hyperlink, without # id selector.
 * @param evt the button click event passed from a click event in the searchControl.
 * @param previousControl optional id for the element holding the previous value, without # id selector.
 * @see getGuidTypeInfo
 */
function switchGuidEditToFind(inputControl, searchControl, linkControl, evt, previousControl) {
	if ($('#'+searchControl).hasClass('editGuidButton')) {
		evt.preventDefault();
		$('#'+linkControl).hide();
		if (previousControl) {
			showPreviousGuid(previousControl);
		}
		setGuidSearchMode(searchControl, 'find');
		setGuidSearchVisibility(searchControl);
		$('#'+inputControl).show();
	}
};

/** Handle a change of guid type: remove the existing guid, which belongs to the old type, show
 * the guid input if a type is selected (hide it if not), keep the previous value in view, and
 * look up the pattern, placeholder and search for the new type.
 *
 * @param typeControl the id for the select of guid types, without # id selector.
 * @param inputControl the id for the guid text input, without # id selector.
 * @param linkControl the id for the anchor showing the guid as a link, without # id selector.
 * @param searchControl the id for the Edit/Find anchor, without # id selector.
 * @param searchText the name to search for on the guid provider.
 * @param previousControl the id for the element holding the previous value, without # id selector.
 * @see getGuidTypeInfo
 */
function changeGuidType(typeControl, inputControl, linkControl, searchControl, searchText, previousControl) {
	var guidType = $('#'+typeControl).val() || "";
	$('#'+inputControl).val("");
	$('#'+inputControl).toggle(guidType.length > 0);
	$('#'+linkControl).text("").attr("href", "").hide();
	showPreviousGuid(previousControl);
	setGuidSearchMode(searchControl, 'find');
	if (guidType.length > 0) {
		getGuidTypeInfo(guidType, inputControl, linkControl, searchControl, searchText, previousControl);
	} else {
		$('#'+inputControl).removeAttr("pattern").attr("placeholder", "").attr("title", "Enter a guid");
		$('#'+searchControl).attr("href", "").attr("data-search-uri", "").hide();
	}
};

/** Given a set of guid controls and a guid type, look up the metadata on the guid type, set the
 * pattern and placeholder of the guid input, and validate the guid in it.  A valid guid is shown
 * as a link in place of the input, with an Edit button, and the previous value is hidden; with
 * no valid guid the button is Find, a search on the guid provider for searchText.
 *
 * @param guid_type a value from ctguid_type for the current type of guid expected to be found in inputControl.
 * @param inputControl the id for the guid text input (without a leading # selector).
 * @param linkControl the id for the anchor that is to take the resolvable guid as an href (without a leading # selector).
 * @param searchControl the id for the Edit/Find anchor (without a leading # selector).
 * @param searchText the name to search for on the guid provider.
 * @param previousControl optional id for the element holding the previous value (without a leading # selector).
 * @see switchGuidEditToFind
 */
function getGuidTypeInfo(guid_type, inputControl, linkControl, searchControl, searchText, previousControl) {
	if (!guid_type) {
		// no guid type, so no pattern or search
		$('#'+searchControl).attr("href", "").attr("data-search-uri", "");
		setGuidSearchVisibility(searchControl);
		return;
	}
	$.ajax({
		url: "/shared/component/vocab_control.cfc",
		data: {
			guid_type: guid_type,
			method: 'getGuidTypeInfo'
		},
		dataType: 'json',
		success : function (data) {
			var guid = $('#'+inputControl).val();
			if ($.isArray(data) && data.length > 0) {
				$('#'+inputControl).attr("pattern",data[0].pattern_regex);
				$('#'+inputControl).attr("placeholder",data[0].placeholder);
				$('#'+inputControl).attr("title","Enter a guid in the form " +  data[0].placeholder);
				var valid = false;
				if (guid != "") {
					// validate input control content against the regex
					valid = $('#'+inputControl).get(0).reportValidity();
				};
				$('#'+searchControl).attr("data-search-uri", data[0].search_uri);
				$('#'+searchControl).attr("href", data[0].search_uri + encodeURIComponent(searchText || ""));
				if (valid===true) {
					var newlink = guid;
					if (data[0].resolver_regex) {
						newlink = guid.replace(new RegExp(data[0].resolver_regex), data[0].resolver_replacement || "");
					}
					$('#'+linkControl).attr("href",newlink).text(guid).show();
					$('#'+inputControl).hide();
					if (previousControl) {
						$('#'+previousControl).hide();
					}
					setGuidSearchMode(searchControl, 'edit');
				} else {
					setGuidSearchMode(searchControl, 'find');
				}
			}
			setGuidSearchVisibility(searchControl);
		},
		error : function (jqXHR, status, error) {
			var message = "";
			if (error == 'timeout') {
				message = ' Server took too long to respond.';
			} else {
				message = jqXHR.responseText;
			}
			if (message=="" && error =="") {
				// Case of empty error when guid input is modal and save is pressed, closing page
				// and triggering empty error dialog briefly before page closes (at least on firefox)
				console.log(status);
				console.log("ajax request for getGuidTypeInfo failed with no error or message");
			} else {
				messageDialog('Error:' + message ,'Error: ' + error.substring(0,50));
			}
		}
	});
};
