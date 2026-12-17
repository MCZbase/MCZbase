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

/** Give a paired guid text input and guid anchor controls with a button to toggle between 
 * Edit and Find GUID modes (Edit, show anchor, Find Guid, show text input), on a click of
 * the buttion switch the set of controls from the display the guid in a link with an Edit 
 * button state to the display the set of controls with the guid in a text input with a 
 * find guid button which opens a window to do a lookup for the guid.
 * Assumes the use of 'editGuidButton' and 'findGuidButton' classes to distinguish state 
 * of the searchControl.
 * Example invocation: 
 * <pre>
   $(document).ready(function () { 
     $('#taxonid_search').click(function (evt) { 
		 switchGuidEditToFind('taxonid','taxonid_search','taxonid_link',evt);
	  };
   }
 * </pre>
 *
 * @param inputControl the id for the input of type text that alows the GUID to be editied, without # id selector.
 * @param searchControl the id for the butten which displays Edit or Find Guid, without # id selector.
 * @param linkControl the id for the anchor tag which displays the guid as a hyperlink, without # id selector.
 * @param evt the button click event passed from a click event in the searchControl.
 * @see getGuidTypeInfo
 */
function switchGuidEditToFind(inputControl,searchControl,linkControl,evt) {
	if ($('#'+searchControl).hasClass('editGuidButton')) { 
		evt.preventDefault();
		$('#'+inputControl).show();
		$('#'+linkControl).hide();
		$('#'+searchControl).html('Find GUID');
		$('#'+searchControl).addClass('findGuidButton external');
		$('#'+searchControl).removeClass('editGuidButton');
	}
};

/** Given a paired guid text input and guid anchor control, and a guid type, look up the metadata on the guid type,
 *  validate the content of the guid text input with the pattern for that guid type, set the placeholder for the 
 *  input, and construct a resolvable link for the href of the anchor from the text input of the guid, and update
 *  a search link for text on the guid provider.
 *
 *  @param guid_type a value from ctguid_type for the current type of guid expected to be found in inputControl.
 *  @param inputControl the id for the guid text input (without a leading # selector).
 *  @param linkControl the id for the anchor that is to take the resolvable guid as an href (without a leading # selector).
 *  @param searchControl the id for the anchor that is to take a guid search link as an href (without a leading # selector).
 *  @param searchText the text to append to the end of the search_uri in the searchControl href to lookup a guid.
 *  @see switchGuidEditToFind
 */
function getGuidTypeInfo(guid_type, inputControl, linkControl, searchControl, searchText) {
	$.ajax({
		url: "/shared/component/vocab_control.cfc",
		data: { 
			guid_type: guid_type, 
			method: 'getGuidTypeInfo' 
		},
		dataType: 'json',
		success : function (data) {
			console.log(data);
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
				var regex = new RegExp(data[0].resolver_regex);
				var replacement = data[0].resolver_replacement; 
				var newlink = guid.replace(regex,replacement);
				console.log(regex);
				console.log(newlink);
				if (valid===true) { 
					// update link
					$('#'+linkControl).show(); 
					$('#'+linkControl).attr("href",newlink); 
					$('#'+linkControl).html(guid); 
					// hide input
					$('#'+inputControl).hide();
				} 
				$('#'+searchControl).attr("href",data[0].search_uri + encodeURIComponent(searchText)); 
			}
			if (searchText && searchText.length > 0) { 
				if (guid.length > 0) { 
					$('#'+searchControl).html("Edit"); 
					$('#'+searchControl).addClass("editGuidButton"); 
					$('#'+searchControl).removeClass("findGuidButton external"); 
				} else { 
					$('#'+searchControl).html("Find GUID");
					$('#'+searchControl).removeClass("editGuidButton"); 
					$('#'+searchControl).addClass("findGuidButton external"); 
				}
				$('#'+searchControl).addClass("btn btn-xs btn-secondary");
			} else {
				$('#'+searchControl).html(""); 
				$('#'+searchControl).removeClass("btn btn-xs btn-secondary external");
			}
			if ($.isArray(data) && data.length > 0) {
				setGuidSearchVisibility(searchControl);
			} else {
				// no guid type selected, so no search target
				$('#'+searchControl).hide();
			}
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


/** Set which of a set of guid controls are visible when a page loads: the text input is hidden
 * when it holds a valid guid (shown as a link instead) or when both it and the guid type are
 * empty, and shown otherwise, including when the guid fails the pattern for its type so that it
 * can be corrected.  A link or search control without text or target is hidden, as it would
 * otherwise still take keyboard focus.
 *
 * @param typeControl the id for the select of guid types, without # id selector.
 * @param inputControl the id for the guid text input, without # id selector.
 * @param linkControl the id for the anchor showing the guid as a link, without # id selector.
 * @param searchControl the id for the Edit/Find GUID anchor, without # id selector.
 * @see changeGuidType
 * @see setGuidSearchVisibility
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
	$('#'+linkControl).toggle(!showInput && $('#'+linkControl).text().trim().length > 0);
	setGuidSearchVisibility(searchControl);
};

/** Hide an Edit/Find GUID anchor that has no text, or that is a Find GUID link without a target
 * (as when the guid type is empty), and show it otherwise.
 *
 * @param searchControl the id for the Edit/Find GUID anchor, without # id selector.
 */
function setGuidSearchVisibility(searchControl) {
	var search = $('#'+searchControl);
	var hasText = search.text().trim().length > 0;
	var hasTarget = search.hasClass('editGuidButton') || (search.attr('href') || "").length > 0;
	search.toggle(hasText && hasTarget);
};

/** Handle a change of guid type: remove the existing guid, which belongs to the old type, show
 * the guid input if a type is selected (hide it if not), and look up the pattern, placeholder
 * and search link for the new type.
 *
 * @param typeControl the id for the select of guid types, without # id selector.
 * @param inputControl the id for the guid text input, without # id selector.
 * @param linkControl the id for the anchor showing the guid as a link, without # id selector.
 * @param searchControl the id for the Edit/Find GUID anchor, without # id selector.
 * @param searchText the text to search for on the guid provider, passed to getGuidTypeInfo.
 * @see getGuidTypeInfo
 */
function changeGuidType(typeControl, inputControl, linkControl, searchControl, searchText) {
	var hasType = ($('#'+typeControl).val() || "").length > 0;
	$('#'+inputControl).val("");
	$('#'+inputControl).toggle(hasType);
	$('#'+linkControl).html("").attr("href", "").hide();
	$('#'+searchControl).toggle(hasType);
	getGuidTypeInfo($('#'+typeControl).val(), inputControl, linkControl, searchControl, searchText);
};
