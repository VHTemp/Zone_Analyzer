/**
 * @name        correctZoi
 * @location    Fiji/macros/za_library/core/
 * @description Let the user check and correct the Zones Of Interest (ROIs of the ROI Manager) drawn on an image,
 *              then save them in zoiDir/imgTitle.zip. Each zone always has the same color (see setZoneColors).
 *              Zones cannot overlap: when a zone is redrawn or enlarged (Combine), the overlapping area is
 *              removed from the other zones. A zone that becomes empty is deleted (reported in the Log).
 *
 * @usage       actionStr = runMacro(coreDir + "correctZoi.ijm", "next,redraw,combine,remove,delete,previous,stop" + "||" + imgTitle + "||" + zoiDir);
 *              if (actionStr == "stop macro" || actionStr == "[aborted]") ...
 *
 * @param actionKeysStr  actions proposed to the user, separated by ",":
 *                         next     = validate the zones (continue / open the next image)
 *                         redraw   = redraw completely the chosen zone
 *                         combine  = add the drawn area to the chosen zone
 *                         remove   = remove the drawn area from the chosen zone
 *                         delete   = delete the ZOI file of the image (the image will be segmented again later)
 *                         previous = validate the zones and open the previous image
 *                         stop     = save the zones and stop the macro
 * @param imgTitle       title of the image on which the zones are displayed
 * @param zoiDir         folder where the zones are saved (imgTitle.zip)
 *
 * @return      "next", "previous", "delete" or "stop macro"
 *
 * @output      zoiDir/imgTitle.zip (except for "delete", which deletes this file)
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions
//    3.1 Correction actions (redraw, combine, remove)
//    3.2 Non-overlapping zones
//    3.3 ROI Manager tools

var macroNameStr = "correctZoi"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, imgTitle, zoiDir, actionKeyArray;

macro "correctZoi" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: correctZoi");
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 3) exit("correctZoi: 3 arguments expected (actionKeysStr||imgTitle||zoiDir)");
	actionKeyArray = split(toLowerCase(argArray[0]), ",");
	imgTitle = argArray[1];
	zoiDir = argArray[2];
	if (zoiDir == "") exit("correctZoi: zoiDir is empty");
	if (!endsWith(zoiDir, "/") && !endsWith(zoiDir, "\\")) zoiDir = zoiDir + "/";
	print("Get imgTitle: " + imgTitle);
	print("Get zoiDir: " + zoiDir);

	// Labels displayed in the dialog for each action
	actionLabelArray = newArray(actionKeyArray.length);
	for (a = 0; a < actionKeyArray.length; a++) {
		actionLabelArray[a] = getActionLabel(actionKeyArray[a]);
	}

	//===========================================================//
	// 2. Main code
	setBatchMode("exit and display");
	selectImage(imgTitle);
	// All the images at the same place, the image to correct in front: the other images of the segmenter (Mask...)
	// are hidden behind it
	runMacro(utilsDir + "setMultipleImagesLocation.ijm");
	selectImage(imgTitle);

	// Initial order of the zones (restored before saving)
	zoneOrderArray = getRoiNames();
	print("Zones: ");
	Array.print(zoneOrderArray);

	isLooping = true;
	actionStr = "";
	while (isLooping) {
		sortRoisByName(zoneOrderArray); // a corrected zone keeps its place in the list of the dialog
		zoneNameArray = getRoiNames();
		runMacro(utilsDir + "setZoneColors.ijm");
		selectImage(imgTitle);
		runMacro(utilsDir + "resetImgView.ijm", imgTitle); // at each step: whole image, centered, without zoom
		roiManager("deselect");
		run("Select None");
		roiManager("Show All without labels");
		setTool("freehand");

		// RadioButton for What do you want to do? 
		//actions on 2 columns (3 rows for 6 actions), zones on one column per group of 10 zones
		actionRowsInt = Math.ceil(actionLabelArray.length / 2);

		//RadioButton for zone:
		// a new column every 10 zones, so that the dialog does not get too high
		if (zoneNameArray.length > 0) {
			zoneColumnsInt = Math.ceil(zoneNameArray.length / 10);
			zoneRowsInt = Math.ceil(zoneNameArray.length / zoneColumnsInt);
		}

		Dialog.createNonBlocking("Check And Correct The Zones");
		Dialog.setLocation(screenWidth * 0.64, screenHeight * 0.12);
		Dialog.addMessage("Image: " + imgTitle);
		Dialog.addRadioButtonGroup("What do you want to do?", actionLabelArray, actionRowsInt, 2, actionLabelArray[0]);
		if (zoneNameArray.length > 0) {
			Dialog.addRadioButtonGroup("Zone (only for Redraw, Combine and Remove):", zoneNameArray, zoneRowsInt, zoneColumnsInt, zoneNameArray[0]);
		}
		Dialog.addMessage("______________________________________________________");
		if (isInArray("next", actionKeyArray)) Dialog.addMessage(getActionLabel("next") + ": the zones are correct. Save them and go to the next step / image.");
		if (isInArray("redraw", actionKeyArray)) Dialog.addMessage(getActionLabel("redraw") + ": draw the new outline of the zone on the image, then click OK.");
		if (isInArray("combine", actionKeyArray)) Dialog.addMessage(getActionLabel("combine") + ": draw an area overlapping the zone; it will be added to the zone.");
		if (isInArray("remove", actionKeyArray)) Dialog.addMessage(getActionLabel("remove") + ": draw an area overlapping the zone; it will be removed from the zone.");
		if (isInArray("delete", actionKeyArray)) Dialog.addMessage(getActionLabel("delete") + ": too complicated to fix. You can restart the macro later to draw the zones again.");
		if (isInArray("previous", actionKeyArray)) Dialog.addMessage(getActionLabel("previous") + ": save the zones, close the image and open the previous one.");
		if (isInArray("stop", actionKeyArray)) Dialog.addMessage(getActionLabel("stop") + ": save the zones and stop the plugin.");
		Dialog.addMessage("Note: zones cannot overlap. When a zone is redrawn or enlarged,\nthe overlapping area is removed from the other zones.");
		Dialog.addMessage("______________________________________________________");
		Dialog.show();

		actionStr = getActionKey(Dialog.getRadioButton());
		nameZoneStr = "";
		if (zoneNameArray.length > 0) nameZoneStr = Dialog.getRadioButton();
		print("User choice: " + actionStr + " (zone: " + nameZoneStr + ")");

		// Drawn selection (must be on imgTitle)
		selectImage(imgTitle);
		isSelectionDrawn = selectionType() != -1;
		roiManager("Show None");

		if (actionStr == "redraw" || actionStr == "combine" || actionStr == "remove") {
			if (!isSelectionDrawn) {
				showMessage("Zone Analyzer", "Please first draw a selection on the image " + imgTitle + ",\nthen choose the action.");
				continue;
			}
			if (nameZoneStr == "") {
				showMessage("Zone Analyzer", "There is no zone to correct.");
				continue;
			}
			if (actionStr == "redraw") redrawZone(nameZoneStr);
			if (actionStr == "combine") combineZone(nameZoneStr);
			if (actionStr == "remove") removeFromZone(nameZoneStr);

		} else if (actionStr == "delete") {
			deleteZoiFile();
			isLooping = false;

		} else if (actionStr == "next" || actionStr == "previous" || actionStr == "stop") {
			isLooping = false;
		}
	}

	// Save the zones
	roiManager("deselect");
	run("Select None");
	if (actionStr != "delete") {
		sortRoisByName(zoneOrderArray);
		runMacro(utilsDir + "setZoneColors.ijm");
		if (roiManager("count") > 0) {
			roiManager("deselect");
			roiManager("save", zoiDir + imgTitle + ".zip");
			print("Zones saved in: " + zoiDir + imgTitle + ".zip");
		} else {
			print("WARNING: no zone left for " + imgTitle + ": nothing saved");
		}
	}

	if (actionStr == "stop") return "stop macro";
	return actionStr;

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Correction actions (redraw, combine, remove)

	function redrawZone(nameZoneStr) {
		// Replace the zone by the drawn selection
		addSelectionAsRoi("za_drawn");
		deleteRoiByName(nameZoneStr);
		renameRoi("za_drawn", nameZoneStr);
		print("Zone " + nameZoneStr + " redrawn");
		removeOverlapFromOtherZones(nameZoneStr);
	}

	function combineZone(nameZoneStr) {
		// Add the drawn selection to the zone (the drawn selection must overlap the zone)
		addSelectionAsRoi("za_drawn");
		zoneIndexInt = RoiManager.getIndex(nameZoneStr);
		drawnIndexInt = RoiManager.getIndex("za_drawn");
		roiManager("select", newArray(zoneIndexInt, drawnIndexInt));
		roiManager("AND");
		if (selectionType() == -1) {
			showMessage("Zone Analyzer", "The area you draw must overlap the zone " + nameZoneStr + ".");
			deleteRoiByName("za_drawn");
			return;
		}
		roiManager("select", newArray(zoneIndexInt, drawnIndexInt));
		roiManager("Combine");
		addSelectionAsRoi("za_new");
		deleteRoiByName("za_drawn");
		deleteRoiByName(nameZoneStr);
		renameRoi("za_new", nameZoneStr);
		print("Drawn area added to " + nameZoneStr);
		removeOverlapFromOtherZones(nameZoneStr);
	}

	function removeFromZone(nameZoneStr) {
		// Remove the drawn selection from the zone (the drawn selection must overlap the zone)
		addSelectionAsRoi("za_drawn");
		zoneIndexInt = RoiManager.getIndex(nameZoneStr);
		drawnIndexInt = RoiManager.getIndex("za_drawn");
		roiManager("select", newArray(zoneIndexInt, drawnIndexInt));
		roiManager("AND");
		if (selectionType() == -1) {
			showMessage("Zone Analyzer", "The area you draw must overlap the zone " + nameZoneStr + ".");
			deleteRoiByName("za_drawn");
			return;
		}
		addSelectionAsRoi("za_inter");
		roiManager("select", newArray(RoiManager.getIndex(nameZoneStr), RoiManager.getIndex("za_inter")));
		roiManager("XOR");
		if (selectionType() == -1) {
			showMessage("Zone Analyzer", "The zone " + nameZoneStr + " would be empty.\nUse 'Redraw' or 'Delete' instead.");
			deleteRoiByName("za_drawn");
			deleteRoiByName("za_inter");
			return;
		}
		addSelectionAsRoi("za_new");
		deleteRoiByName("za_drawn");
		deleteRoiByName("za_inter");
		deleteRoiByName(nameZoneStr);
		renameRoi("za_new", nameZoneStr);
		print("Drawn area removed from " + nameZoneStr);
	}

	function deleteZoiFile() {
		// Delete the saved ZOI of the image
		zoiPath = zoiDir + imgTitle + ".zip";
		if (!File.exists(zoiPath)) {
			print("ZOI not deleted because it does not exist (yet)");
			return;
		}
		isDeleted = File.delete(zoiPath);
		if (isDeleted) {
			print("ZOI deleted: " + zoiPath);
		} else {
			print("Problem: ZOI NOT deleted");
			waitForUser("Please note that an issue has occurred and the ZOI has not been deleted:\n" + zoiPath);
		}
	}

	//------------------------------------------------------------
	// 3.2 Non-overlapping zones

	function removeOverlapFromOtherZones(priorityZoneStr) {
		// Remove from all the other zones the area that overlaps priorityZoneStr
		otherZoneArray = getRoiNames();
		for (z = 0; z < otherZoneArray.length; z++) {
			otherZoneStr = otherZoneArray[z];
			if (otherZoneStr == priorityZoneStr) continue;
			priorityIndexInt = RoiManager.getIndex(priorityZoneStr);
			otherIndexInt = RoiManager.getIndex(otherZoneStr);
			roiManager("select", newArray(otherIndexInt, priorityIndexInt));
			roiManager("AND");
			if (selectionType() == -1) continue; // no overlap

			addSelectionAsRoi("za_inter");
			roiManager("select", newArray(RoiManager.getIndex(otherZoneStr), RoiManager.getIndex("za_inter")));
			roiManager("XOR");
			if (selectionType() == -1) {
				print("WARNING: zone " + otherZoneStr + " was completely covered by " + priorityZoneStr + ": it is deleted");
				deleteRoiByName("za_inter");
				deleteRoiByName(otherZoneStr);
				continue;
			}
			addSelectionAsRoi("za_new");
			deleteRoiByName("za_inter");
			deleteRoiByName(otherZoneStr);
			renameRoi("za_new", otherZoneStr);
			print("Overlap with " + priorityZoneStr + " removed from " + otherZoneStr);
		}
		roiManager("deselect");
		run("Select None");
	}

	//------------------------------------------------------------
	// 3.3 ROI Manager tools

	function getRoiNames() {
		// Return the names of all ROIs of the ROI Manager
		nameArray = newArray(roiManager("count"));
		for (r = 0; r < roiManager("count"); r++) {
			nameArray[r] = RoiManager.getName(r);
		}
		return nameArray;
	}

	function addSelectionAsRoi(nameStr) {
		// Add the current selection to the ROI Manager with the name nameStr
		roiManager("add");
		roiManager("select", roiManager("count") - 1);
		roiManager("rename", nameStr);
	}

	function deleteRoiByName(nameStr) {
		// Delete the first ROI named nameStr (if any)
		indexInt = RoiManager.getIndex(nameStr);
		if (indexInt < 0) return;
		roiManager("select", indexInt);
		roiManager("delete");
	}

	function renameRoi(oldNameStr, newNameStr) {
		// Rename the first ROI named oldNameStr
		indexInt = RoiManager.getIndex(oldNameStr);
		if (indexInt < 0) return;
		roiManager("select", indexInt);
		roiManager("rename", newNameStr);
	}

	function sortRoisByName(orderArray) {
		// Reorder the ROIs of the ROI Manager according to orderArray (ROIs not in orderArray are put at the end)
		currentArray = getRoiNames();
		sortedArray = newArray();
		countInt = 0;
		for (o = 0; o < orderArray.length; o++) {
			if (isInArray(orderArray[o], currentArray)) {
				sortedArray[countInt] = orderArray[o];
				countInt++;
			}
		}
		for (c = 0; c < currentArray.length; c++) {
			if (!isInArray(currentArray[c], sortedArray)) {
				sortedArray[countInt] = currentArray[c];
				countInt++;
			}
		}
		sortedNamesStr = String.join(sortedArray, "||");
		currentNamesStr = String.join(currentArray, "||");
		if (sortedNamesStr == currentNamesStr) return; // already sorted

		initialCountInt = roiManager("count");
		for (s = 0; s < sortedArray.length; s++) {
			roiManager("select", RoiManager.getIndex(sortedArray[s]));
			roiManager("add");
			roiManager("select", roiManager("count") - 1);
			roiManager("rename", "za_sorted_" + s);
		}
		roiManager("select", Array.getSequence(initialCountInt));
		roiManager("delete");
		for (s = 0; s < sortedArray.length; s++) {
			renameRoi("za_sorted_" + s, sortedArray[s]);
		}
		roiManager("deselect");
		run("Select None");
	}

	function isInArray(valueStr, inputArray) {
		// Return 1 if valueStr is an element of inputArray
		for (i = 0; i < inputArray.length; i++) {
			if (inputArray[i] == valueStr) return 1;
		}
		return 0;
	}

	function getActionLabel(actionKeyStr) {
		// Label displayed in the dialog for an action key
		if (actionKeyStr == "next") return "Continue / Open Next Image";
		if (actionKeyStr == "redraw") return "Redraw Manually";
		if (actionKeyStr == "combine") return "Combine";
		if (actionKeyStr == "remove") return "Remove";
		if (actionKeyStr == "delete") return "Delete";
		if (actionKeyStr == "previous") return "Open Previous Image";
		if (actionKeyStr == "stop") return "Stop Macro";
		return actionKeyStr;
	}

	function getActionKey(actionLabelStr) {
		// Action key (lower case) corresponding to a label of the dialog
		// Note: a function returning a text cannot be the first term of a comparison: its result is stored first
		for (a = 0; a < actionKeyArray.length; a++) {
			labelStr = getActionLabel(actionKeyArray[a]);
			if (labelStr == actionLabelStr) return actionKeyArray[a];
		}
		return toLowerCase(actionLabelStr);
	}
}
