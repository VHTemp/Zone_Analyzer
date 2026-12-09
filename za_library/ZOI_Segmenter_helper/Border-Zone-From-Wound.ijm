/**
 * @name        Border-Zone-From-Wound
 * @location    Fiji/macros/za_library/ZOI_Segmenter_helper/
 * @description Segmenter defining border zones (BZ1, BZ2...) between the injured ("Wound") and uninjured
 *              ("Remote") regions of a tissue section. It starts from the ZOI of Remote-Injury:
 *                - ZOI/Remote-Injury/imgTitle.zip if it exists,
 *                - otherwise the Remote-Injury segmenter is run first (its ZOI is saved in ZOI/Remote-Injury/).
 *              The border zones are created automatically according to the settings chosen by the user for the
 *              first image (number of BZ, direction, size), then checked/corrected by the user.
 *              If the section is "Uninjured", no border zone is created.
 *
 * @usage       actionStr = runMacro(segmenterDir + "Border-Zone-From-Wound.ijm", zoiDir);
 *              The image to segment must be the active image.
 *
 * @param zoiDir  folder where the ZOI are saved (normally parentDir/ZOI/Border-Zone-From-Wound/)
 *
 * @return      "next", "delete", "stop macro" (stopped by the user) or "[aborted]" (error: windows left open)
 *
 * @output      zoiDir/imgTitle.zip, and ZOI/Remote-Injury/imgTitle.zip if Remote-Injury was run
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Settings of the border zones
//    2.2 ZOI of Remote-Injury
//    2.3 Creation of the border zones
//    2.4 The user checks and corrects the zones
// 3. Functions

var macroNameStr = "Border-Zone-From-Wound"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, segmenterDir, zoiDir, imgTitle;

macro "Border-Zone-From-Wound" {
	//===========================================================//
	// 1. Initialization
	print("");
	print("call: Border-Zone-From-Wound");
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";
	segmenterDir = getDirectory("macros") + "za_library/ZOI_Segmenter_helper/";

	zoiDir = getArgument();
	if (!endsWith(zoiDir, "/") && !endsWith(zoiDir, "\\")) zoiDir = zoiDir + "/";
	zoiRootDir = File.getParent(zoiDir) + "/";

	imgTitle = getTitle();
	selectImage(imgTitle);

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Settings of the border zones (asked for the first image, then kept in the table "BZTable")
	if (!isOpen("BZTable")) {
		print("BZTable not found: ask for the settings");
		getPixelSize(unitStr, pixelWidthNum, pixelHeightNum);
		Dialog.create("Settings To Define The Border Zones");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("First, if you haven't already done so, you will define the 'Wound' and 'Remote' regions.");
		Dialog.addMessage("Then, the border zones will be defined automatically according to the settings below.");
		Dialog.addNumber("Number of border zones:", 1);
		Dialog.addChoice("Direction of the creation of the border zones:", newArray("Toward The Wound", "Toward The Remote"), "Toward The Remote");
		Dialog.addNumber("Size of each border zone (" + unitStr + "):", 100);
		Dialog.show();

		bzCountInt = Dialog.getNumber();
		bzDirectionStr = toLowerCase(Dialog.getChoice());
		bzSizeNum = Dialog.getNumber();

		Table.create("BZTable");
		Table.set("bzNbr", 0, bzCountInt);
		Table.set("bzDir", 0, bzDirectionStr);
		Table.set("bzSize", 0, bzSizeNum);
		Table.update;
		print("BZTable created");
	} else {
		print("BZTable found: load the settings");
		bzCountInt = Table.get("bzNbr", 0, "BZTable");
		bzDirectionStr = toLowerCase(Table.getString("bzDir", 0, "BZTable"));
		bzSizeNum = Table.get("bzSize", 0, "BZTable");
	}
	print("Number of border zones: " + bzCountInt + ", direction: " + bzDirectionStr + ", size: " + bzSizeNum);

	//------------------------------------------------------------
	// 2.2 ZOI of Remote-Injury
	remoteInjuryDir = zoiRootDir + "Remote-Injury/";
	if (!File.exists(remoteInjuryDir + imgTitle + ".zip")) {
		print("Remote-Injury ZOI NOT found: run the Remote-Injury segmenter first");
		remoteInjuryDir = runMacro(utilsDir + "ensureDirectory.ijm", "Remote-Injury||" + zoiRootDir);
		selectImage(imgTitle);
		actionStr = runMacro(segmenterDir + "Remote-Injury.ijm", remoteInjuryDir);
		if (actionStr == "stop macro" || actionStr == "[aborted]" || actionStr == "delete") return actionStr;
		if (!File.exists(remoteInjuryDir + imgTitle + ".zip")) {
			showMessage("Zone Analyzer", "The Remote-Injury ZOI was not saved for " + imgTitle + ".");
			return "stop macro";
		}
	}
	roiManager("reset");
	roiManager("open", remoteInjuryDir + imgTitle + ".zip");
	print("Remote-Injury ZOI loaded");

	//------------------------------------------------------------
	// 2.3 Creation of the border zones
	isBorderZoneDrawn = 0;
	if (RoiManager.getIndex("Uninjured") >= 0) {
		print("The section does not contain any injury: border zones will not be defined.");
	} else if (RoiManager.getIndex("Wound") < 0 || RoiManager.getIndex("Remote") < 0) {
		showMessage("Zone Analyzer", "The zones 'Wound' and 'Remote' were not found for " + imgTitle + ".\n" +
					"Please correct them with the Remote-Injury segmenter.");
		return "stop macro";
	} else {
		print("Define the border zones");
		setBatchMode("hide");
		createBorderZones(bzCountInt, bzDirectionStr, bzSizeNum);
		setBatchMode("exit and display");
		isBorderZoneDrawn = 1;
	}

	//------------------------------------------------------------
	// 2.4 The user checks and corrects the zones (only if border zones were drawn)
	actionStr = "next";
	if (isBorderZoneDrawn) {
		actionStr = runMacro(coreDir + "correctZoi.ijm", "next,redraw,combine,remove,delete,stop||" + imgTitle + "||" + zoiDir);
	} else {
		runMacro(utilsDir + "setZoneColors.ijm");
		roiManager("deselect");
		roiManager("save", zoiDir + imgTitle + ".zip");
		print("Zones saved in: " + zoiDir + imgTitle + ".zip");
	}
	return actionStr;

	//===========================================================//
	// 3. Functions

	function createBorderZones(bzCountInt, bzDirectionStr, bzSizeNum) {
		// Create the border zones BZ1...BZn. Each border zone is obtained by enlarging the previous zone
		// (starting from the source zone) and keeping the part inside the target zone, which is reduced accordingly.
		//   toward the remote: source = Wound, target = Remote
		//   toward the wound : source = Remote, target = Wound
		if (bzDirectionStr == "toward the wound") {
			sourceNameStr = "Remote";
			targetNameStr = "Wound";
		} else {
			sourceNameStr = "Wound";
			targetNameStr = "Remote";
		}
		selectImage(imgTitle);
		lastNameStr = sourceNameStr;
		for (bz = 1; bz <= bzCountInt; bz++) {
			bzNameStr = "BZ" + bz;

			// Enlarge the last zone
			roiManager("select", RoiManager.getIndex(lastNameStr));
			run("Enlarge...", "enlarge=" + bzSizeNum);
			addSelectionAsRoi("za_enlarged");

			// Border zone = enlarged zone AND target zone
			roiManager("select", newArray(RoiManager.getIndex(targetNameStr), RoiManager.getIndex("za_enlarged")));
			roiManager("AND");
			if (selectionType() == -1) {
				print("No more border zone possible: the limit of the section has been reached.");
				deleteRoiByName("za_enlarged");
				break;
			}
			addSelectionAsRoi(bzNameStr);
			deleteRoiByName("za_enlarged");

			// If the border zone covers the whole target zone, stop: the limit of the section has been reached
			roiManager("select", RoiManager.getIndex(targetNameStr));
			targetAreaNum = getValue("Area");
			roiManager("select", RoiManager.getIndex(bzNameStr));
			bzAreaNum = getValue("Area");
			if (bzAreaNum >= targetAreaNum) {
				print(bzNameStr + " is the last possible border zone. The limit of the section has been reached.");
				deleteRoiByName(targetNameStr);
				break;
			}

			// Otherwise, remove the border zone from the target zone and continue
			roiManager("select", newArray(RoiManager.getIndex(targetNameStr), RoiManager.getIndex(bzNameStr)));
			roiManager("XOR");
			addSelectionAsRoi("za_new");
			deleteRoiByName(targetNameStr);
			renameRoi("za_new", targetNameStr);
			lastNameStr = bzNameStr;
			print(bzNameStr + " created");
		}
		roiManager("deselect");
		run("Select None");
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
}
