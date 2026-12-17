/**
 * @name        Remote-Injury
 * @location    Fiji/macros/za_library/ZOI_Segmenter_helper/
 * @description Segmenter helping the user to define the injured ("Wound") and uninjured ("Remote") regions of a
 *              tissue section (such as a heart section). It starts from the ZOI of the whole tissue:
 *                - ZOI/Whole-tissue/imgTitle.zip if it exists,
 *                - otherwise ZOI/Whole-section/imgTitle.zip (projects made with the old segmenter),
 *                - otherwise the Whole-tissue segmenter is run first (its ZOI is saved in ZOI/Whole-tissue/).
 *              The user draws the boundary of the wound; if there is no wound, the zone is named "Uninjured".
 *
 * @usage       actionStr = runMacro(segmenterDir + "Remote-Injury.ijm", zoiDir);
 *              The image to segment must be the active image.
 *
 * @param zoiDir  folder where the ZOI are saved (normally parentDir/ZOI/Remote-Injury/)
 *
 * @return      "next", "delete", "stop macro" (stopped by the user) or "[aborted]" (error: windows left open)
 *
 * @output      zoiDir/imgTitle.zip (saved by correctZoi), and ZOI/Whole-tissue/imgTitle.zip if Whole-tissue was run
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 ZOI of the whole tissue
//    2.2 The user draws the wound
//    2.3 The user checks and corrects the zones
// 3. Functions

var macroNameStr = "Remote-Injury"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, segmenterDir, zoiDir, imgTitle;

macro "Remote-Injury" {
	//===========================================================//
	// 1. Initialization
	print("");
	print("call: Remote-Injury");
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
	// 2.1 ZOI of the whole tissue
	tissueZoiPath = findTissueZoi(zoiRootDir);
	if (tissueZoiPath == "") {
		print("ZOI of the whole tissue NOT found: run the Whole-tissue segmenter first");
		wholeTissueDir = runMacro(utilsDir + "ensureDirectory.ijm", "Whole-tissue||" + zoiRootDir);
		selectImage(imgTitle);
		actionStr = runMacro(segmenterDir + "Whole-tissue.ijm", wholeTissueDir);
		if (actionStr == "stop macro" || actionStr == "[aborted]" || actionStr == "delete") return actionStr;
		tissueZoiPath = findTissueZoi(zoiRootDir);
		if (tissueZoiPath == "") {
			showMessage("Zone Analyzer", "The ZOI of the whole tissue was not saved for " + imgTitle + ".");
			return "stop macro";
		}
	}
	roiManager("reset");
	roiManager("open", tissueZoiPath);
	print("Whole tissue ZOI loaded: " + tissueZoiPath);
	if (roiManager("count") != 1) print("WARNING: " + roiManager("count") + " ROIs found in " + tissueZoiPath + ": the first one is used as the tissue");
	roiManager("select", 0);
	roiManager("rename", "za_tissue");
	while (roiManager("count") > 1) {
		roiManager("select", roiManager("count") - 1);
		roiManager("delete");
	}

	//------------------------------------------------------------
	// 2.2 The user draws the wound
	selectImage(imgTitle);
	roiManager("deselect");
	run("Select None");
	roiManager("Show All without labels");
	setTool("freehand");

	// The other images (channels used to see the zones...) are hidden behind the image to draw on
	runMacro(utilsDir + "setMultipleImagesLocation.ijm");
	isDone = 0;
	while (!isDone) {
		selectImage(imgTitle);
		runMacro(utilsDir + "resetImgView.ijm", imgTitle); // at each try: whole image, centered, without zoom
		Dialog.createNonBlocking("Draw The Wound");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Image: " + imgTitle);
		Dialog.addMessage("If there is an injury, circle it on the image as follows:\n" +
						  " - Inside the tissue: draw the boundary between the remote and the injured areas as precisely as possible.\n" +
						  " - Outside the tissue: draw a line outside the outline of the tissue and connect it back to the starting point.\n" +
						  "   No need to be precise.\n" +
						  "Then click on 'OK'.\n \n" +
						  "If there is no wound, click directly on 'OK' (without selection).");
		Dialog.addMessage("");
		Dialog.addRadioButtonGroup("What do you want to do?", newArray("Continue", "Stop Macro"), 2, 1, "Continue");
		Dialog.show();
		if (toLowerCase(Dialog.getRadioButton()) == "stop macro") return "stop macro";
		selectImage(imgTitle);
		if (selectionType() == -1) {
			// No wound
			roiManager("select", RoiManager.getIndex("za_tissue"));
			roiManager("rename", "Uninjured");
			print("No wound drawn: the zone is named Uninjured");
			isDone = 1;
		} else {
			isDone = defineWoundAndRemote();
		}
	}
	roiManager("deselect");
	run("Select None");

	//------------------------------------------------------------
	// 2.3 The user checks and corrects the zones
	actionStr = runMacro(coreDir + "correctZoi.ijm", "next,redraw,combine,remove,delete,stop||" + imgTitle + "||" + zoiDir);
	return actionStr;

	//===========================================================//
	// 3. Functions

	function findTissueZoi(zoiRootDir) {
		// Path of the ZOI of the whole tissue for imgTitle (Whole-tissue first, then Whole-section), or ""
		segmenterArray = newArray("Whole-tissue", "Whole-section");
		for (s = 0; s < segmenterArray.length; s++) {
			zoiPath = zoiRootDir + segmenterArray[s] + "/" + imgTitle + ".zip";
			if (File.exists(zoiPath)) return zoiPath;
		}
		return "";
	}

	function defineWoundAndRemote() {
		// Split the tissue into "Wound" (inside the drawn selection) and "Remote" (rest of the tissue).
		// Return 1 if done, 0 if the user has to draw again.
		roiManager("add");
		roiManager("select", roiManager("count") - 1);
		roiManager("rename", "za_drawn");

		roiManager("select", newArray(RoiManager.getIndex("za_tissue"), RoiManager.getIndex("za_drawn")));
		roiManager("AND");
		if (selectionType() == -1) {
			deleteRoiByName("za_drawn");
			showMessage("Zone Analyzer", "The area you draw does not overlap the tissue.\nPlease draw it again.");
			return 0;
		}
		roiManager("add");
		roiManager("select", roiManager("count") - 1);
		roiManager("rename", "Wound");

		roiManager("select", newArray(RoiManager.getIndex("za_tissue"), RoiManager.getIndex("Wound")));
		roiManager("XOR");
		if (selectionType() == -1) {
			print("WARNING: the wound covers the whole tissue: no Remote zone");
		} else {
			roiManager("add");
			roiManager("select", roiManager("count") - 1);
			roiManager("rename", "Remote");
		}
		deleteRoiByName("za_drawn");
		deleteRoiByName("za_tissue");
		print("Wound and Remote zones defined");
		return 1;
	}

	function deleteRoiByName(nameStr) {
		// Delete the first ROI named nameStr (if any)
		indexInt = RoiManager.getIndex(nameStr);
		if (indexInt < 0) return;
		roiManager("select", indexInt);
		roiManager("delete");
	}
}
