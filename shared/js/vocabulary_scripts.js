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
 *   {fieldName}_guid_type  select of guid types
 *   {fieldName}_search     Edit/Find button: Edit shows the input, Find opens a search on the guid provider
 *   {fieldName}            text input for the guid
 *   {fieldName}_link       the guid as a link: in place of the input when the guid is valid, and
 *                          beneath the input, showing the saved guid, while the guid is edited.
 * The link holds the saved guid and its resolvable link in data-saved-guid and data-saved-href.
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
	setGuidControlVisibility(typeControl, fieldName, linkControl, searchControl);
	$('#'+searchControl).on('click', function (evt) {
		switchGuidEditToFind(fieldName, searchControl, linkControl, evt);
	});
	$('#'+typeControl).on('change', function () {
		changeGuidType(typeControl, fieldName, linkControl, searchControl, searchTextFunction());
	});
	$('#'+fieldName).on('blur', function () {
		getGuidTypeInfo($('#'+typeControl).val(), fieldName, linkControl, searchControl, searchTextFunction());
	});
	if (nameSelector) {
		$(nameSelector).on('change', function () {
			updateGuidSearchLink(searchControl, searchTextFunction());
		});
	}
};

/** After a successful save, record the guid in the input as the saved guid, and show it as the
 * link (hidden if the guid was removed).
 *
 * @param fieldName the name of the guid field, as passed to initGuidControl().
 */
function guidSaved(fieldName) {
	var guid = $('#'+fieldName).val();
	var link = $('#'+fieldName+'_link');
	var href = guid;
	if (link.text() == guid) {
		href = link.attr("href");
	}
	link.attr("data-saved-guid", guid).attr("data-saved-href", href);
	showSavedGuidLink(fieldName+'_link');
};

/** Show the saved guid as a link, or hide the link if there is no saved guid.
 *
 * @param linkControl the id for the anchor showing the guid as a link, without # id selector.
 */
function showSavedGuidLink(linkControl) {
	var link = $('#'+linkControl);
	var savedGuid = link.attr("data-saved-guid") || "";
	link.text(savedGuid).attr("href", link.attr("data-saved-href") || "");
	link.toggle(savedGuid.length > 0);
};

/** Set which of a set of guid controls are visible when a page loads: the input is hidden when
 * it holds a valid guid (shown as the link instead) or when both it and the guid type are empty,
 * and is shown otherwise, with the saved guid as the link beneath it when that guid fails the
 * pattern for its type, so that it can be corrected.  Buttons without text or target are hidden,
 * as they would otherwise still take keyboard focus.
 *
 * @param typeControl the id for the select of guid types, without # id selector.
 * @param inputControl the id for the guid text input, without # id selector.
 * @param linkControl the id for the anchor showing the guid as a link, without # id selector.
 * @param searchControl the id for the Edit/Find anchor, without # id selector.
 */
function setGuidControlVisibility(typeControl, inputControl, linkControl, searchControl) {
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
	showSavedGuidLink(linkControl);
	if (showInput) {
		setGuidSearchMode(searchControl, 'find');
	}
	setGuidSearchVisibility(searchControl);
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

/** On a click of an Edit button, show the guid input, with the saved guid as the link beneath
 * it, and change the button to Find.  A click on Find follows its link to the guid provider's
 * search.
 *
 * @param inputControl the id for the input of type text that allows the GUID to be edited, without # id selector.
 * @param searchControl the id for the button which displays Edit or Find, without # id selector.
 * @param linkControl the id for the anchor tag which displays the guid as a hyperlink, without # id selector.
 * @param evt the button click event passed from a click event in the searchControl.
 * @see getGuidTypeInfo
 */
function switchGuidEditToFind(inputControl, searchControl, linkControl, evt) {
	if ($('#'+searchControl).hasClass('editGuidButton')) {
		evt.preventDefault();
		$('#'+inputControl).show();
		showSavedGuidLink(linkControl);
		setGuidSearchMode(searchControl, 'find');
		setGuidSearchVisibility(searchControl);
	}
};

/** Handle a change of guid type: remove the existing guid, which belongs to the old type, and
 * look up the pattern, placeholder and search for the new type.  With a type selected, the input
 * is shown with the saved guid as the link beneath it; with no type, both are hidden, as the
 * guid will be removed on save and the saved guid shown alone would look as if it were kept.
 *
 * @param typeControl the id for the select of guid types, without # id selector.
 * @param inputControl the id for the guid text input, without # id selector.
 * @param linkControl the id for the anchor showing the guid as a link, without # id selector.
 * @param searchControl the id for the Edit/Find anchor, without # id selector.
 * @param searchText the name to search for on the guid provider.
 * @see getGuidTypeInfo
 */
function changeGuidType(typeControl, inputControl, linkControl, searchControl, searchText) {
	var guidType = $('#'+typeControl).val() || "";
	$('#'+inputControl).val("");
	$('#'+inputControl).toggle(guidType.length > 0);
	setGuidSearchMode(searchControl, 'find');
	if (guidType.length > 0) {
		showSavedGuidLink(linkControl);
		getGuidTypeInfo(guidType, inputControl, linkControl, searchControl, searchText);
	} else {
		$('#'+linkControl).hide();
		$('#'+inputControl).removeAttr("pattern").attr("placeholder", "").attr("title", "Enter a guid");
		$('#'+searchControl).attr("href", "").attr("data-search-uri", "").hide();
	}
};

/** Given a set of guid controls and a guid type, look up the metadata on the guid type, set the
 * pattern and placeholder of the guid input, and validate the guid in it.  A valid guid is shown
 * as the link in place of the input, with an Edit button; with no valid guid the button is Find,
 * a search on the guid provider for searchText.
 *
 * @param guid_type a value from ctguid_type for the current type of guid expected to be found in inputControl.
 * @param inputControl the id for the guid text input (without a leading # selector).
 * @param linkControl the id for the anchor that is to take the resolvable guid as an href (without a leading # selector).
 * @param searchControl the id for the Edit/Find anchor (without a leading # selector).
 * @param searchText the name to search for on the guid provider.
 * @see switchGuidEditToFind
 */
function getGuidTypeInfo(guid_type, inputControl, linkControl, searchControl, searchText) {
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
