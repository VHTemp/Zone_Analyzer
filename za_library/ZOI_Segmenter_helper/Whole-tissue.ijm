/**
 * @name        Whole-tissue
 * @location    Fiji/macros/za_library/ZOI_Segmenter_helper/
 * @description Segmenter helping the user to define the ZOI of the whole object of interest (tissue section,
 *              embryo...). The image is segmented with runInteractiveSegmentation (brightness, subtract background
 *              and blur, threshold), then a single ROI of the tissue without cavities is extracted
 *              (getSingleTissueRoi) and checked/corrected by the user (correctZoi). The zone is named "tissue".
 *              Setup mode: the segmentation settings are defined interactively (thresholdSetting.csv);
 *              batch mode: the saved settings are applied directly.
 *
 * @usage       actionStr = runMacro(segmenterDir + "Whole-tissue.ijm", zoiDir);
 *              The image to segment must be the active image.
 *
 * @param zoiDir  folder where the ZOI are saved (normally parentDir/ZOI/Whole-tissue/)
 *
 * @return      "next", "delete", "stop macro" (stopped by the user) or "[aborted]" (error: windows left open)
 *
 * @output      zoiDir/imgTitle.zip (saved by correctZoi)
 *              za_setting/ZOI/Whole-tissue/thresholdSetting.csv
 */

// Plan
// 1. Initialization
//    1.1 Global variables
//    1.2 General options
//    1.3 Library
//    1.4 Get argument
//    1.5 Define directories
// 2. Main code
// 3. Main functions

//------------------------------------------------------------
// 1.1 Global variables
var macroNameStr = "Whole-tissue"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, zoiDir, zoiSettingDir;
var imgTitle, lastImgTitleStr, modeStr;

macro "Whole-tissue" {
	//===========================================================//
	// 1. Initialization
	print("call: Whole-tissue");

	//------------------------------------------------------------
	// 1.2 General options
	requires("1.54p");
	setOption("ExpandableArrays", true);

	//------------------------------------------------------------
	// 1.3 Library
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	//------------------------------------------------------------
	// 1.4 Get argument
	zoiDir = getArgument();
	if (!endsWith(zoiDir, "/") && !endsWith(zoiDir, "\\")) zoiDir = zoiDir + "/";

	//------------------------------------------------------------
	// 1.5 Define directories
	parentDir = File.getParent(File.getParent(zoiDir)) + "/";
	zoiSettingDir = runMacro(utilsDir + "ensureDirectory.ijm", "Whole-tissue||" + parentDir + "za_setting/ZOI/");
	print("zoiDir: " + zoiDir);
	print("parentDir: " + parentDir);
	print("zoiSettingDir: " + zoiSettingDir);

	if (runMacro(utilsDir + "checkPlugins.ijm", "Convexify") != "ok") return "stop macro";
	runMacro(utilsDir + "writeCitation.ijm", parentDir + "||morpholibj||Whole-tissue");

	//===========================================================//
	// 2. Main code

	// Prepare an 8-bit image of the tissue, named "composite"
	imgTitle = getTitle();
	close("composite");
	selectImage(imgTitle);
	getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
	if (channelsInt > 1) {
		run("RGB Color");
		if (isOpen(imgTitle + " (RGB)")) selectImage(imgTitle + " (RGB)");
		rename("composite");
	} else {
		run("Select None");
		run("Duplicate...", "title=composite");
	}
	selectImage("composite");
	if (bitDepth() == 24) run("8-bit");

	// Segmentation of the tissue
	modeStr = askUserMode();
	segmentationOptionStr = "composite" + "||" + zoiSettingDir + "||" + modeStr + "||" + "brightness,sbb,threshold" +
							"||Move On To The Next Step Of The Setup Process||Whole-tissue: " + imgTitle + "||black";
	lastImgTitleStr = runMacro(coreDir + "runInteractiveSegmentation.ijm", segmentationOptionStr);
	if (lastImgTitleStr == "[aborted]") return "[aborted]"; // error: windows left open to debug
	if (lastImgTitleStr == "stop macro") {
		closeIntermediateImages();
		return "stop macro";
	}

	retStr = doFinalSegmentation();
	if (retStr == "[aborted]") return "[aborted]";
	if (retStr == "stop macro") {
		closeIntermediateImages();
		return "stop macro";
	}
	if (roiManager("count") > 0) {
		roiManager("select", 0);
		roiManager("rename", "tissue");
	}

	// The user checks and corrects the zone. Only a single ROI must be defined.
	actionStr = "";
	while (true) {
		selectImage(imgTitle);
		actionStr = runMacro(coreDir + "correctZoi.ijm", "next,redraw,combine,remove,delete,stop||" + imgTitle + "||" + zoiDir); // correctZoi saves the ZOI in zoiDir/imgTitle.zip
		if (actionStr == "delete") break;
		if (actionStr == "[aborted]") return "[aborted]";
		if (actionStr == "stop macro") {
			closeIntermediateImages();
			return "stop macro";
		}
		if (roiManager("count") == 1) break;
		waitForUser("Only a single ROI (the tissue) should be defined here!");
	}

	askUserContinueMode();
	closeIntermediateImages();
	return actionStr;

	//===========================================================//
	// 3. Main functions

	//------------------------------------------------------------
	function askUserMode() {
		// "setup": the segmentation settings are checked/defined step by step; "batch": the saved settings are used.
		// The choice is kept for the next images in the table "mode".
		isThresholdSettingPresent = isSettingSaved(zoiSettingDir + "thresholdSetting.csv", "composite");
		if (!isThresholdSettingPresent) return "setup";

		if (isOpen("mode")) {
			modeStr = Table.getString("mode", 0, "mode");
			return modeStr;
		}

		Dialog.create("Threshold Setting Found");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Threshold setting found in " + zoiSettingDir);
		Dialog.addMessage("Do you want to:");
		Dialog.addMessage("    - use them directly on all images (batch processing)");
		Dialog.addMessage("    - or check them step by step");
		Dialog.addChoice("What do you want to do?", newArray("Batch Processing", "Check"), "Check");
		Dialog.show();

		if (toLowerCase(Dialog.getChoice()) == "batch processing") modeStr = "batch";
		else modeStr = "setup";

		Table.create("mode");
		Table.set("mode", 0, modeStr);
		Table.update;
		return modeStr;
	}

	//------------------------------------------------------------
	function isSettingSaved(tablePath, nameChannel) {
		// 1 if the table exists and contains a row for nameChannel
		if (!File.exists(tablePath)) return 0;
		close("za_tempSetting");
		close("thresholdSetting.csv");
		Table.open(tablePath);
		tableTitleStr = Table.title;
		Table.rename(tableTitleStr, "za_tempSetting");
		isFound = 0;
		if (Table.columnExists("channel", "za_tempSetting")) {
			for (r = 0; r < Table.size("za_tempSetting"); r++) {
				if (Table.getString("channel", r, "za_tempSetting") == nameChannel) isFound = 1;
			}
		}
		close("za_tempSetting");
		return isFound;
	}

	//------------------------------------------------------------
	function askUserContinueMode() {
		// In setup mode, ask the user whether to stay in setup mode for the next image
		if (modeStr != "setup") return;
		Dialog.create("Stay In Setup Mode");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("You are in setup mode.");
		Dialog.addChoice("Do you want to stay in setup mode for the next image?", newArray("Yes", "No"), "Yes");
		Dialog.show();

		if (toLowerCase(Dialog.getChoice()) == "no") {
			print("Whole-tissue: switch to batch mode");
			if (!isOpen("mode")) Table.create("mode");
			Table.set("mode", 0, "batch", "mode");
			Table.update("mode");
		} else {
			print("Whole-tissue: stay in setup mode");
			if (!isOpen("mode")) Table.create("mode");
			Table.set("mode", 0, "setup", "mode");
			Table.update("mode");
		}
	}

	//------------------------------------------------------------
	function doFinalSegmentation() {
		// Final step to get, as much as possible, the whole tissue without cavity in a single ROI
		// (former function finalSegmentation). Return "ok" or "stop macro".
		selectImage(lastImgTitleStr);
		rename("Mask");
		getPixelSize(unitStr, pixelWidthNum, pixelHeightNum);

		// "Black Background" option consistent with the LUT of the mask, so that Analyze Particles
		// always analyzes the objects of the mask (pixels = 255)
		if (is("Inverting LUT")) setOption("BlackBackground", false);
		else setOption("BlackBackground", true);

		// First, try to get a single ROI by removing the small ROIs
		deletedCountStr = runMacro(utilsDir + "filterRoisByArea.ijm", "Mask||5000");
		if (deletedCountStr == "-1") {
			print("Tissue not found: the user draws it manually");
		} else if (roiManager("count") == 1) {
			print("Single ROI left with an area bigger than 5000 " + unitStr + "^2");
			print("Move on directly to the user checking");
			return "ok";
		} else {
			print(roiManager("count") + " ROI(s) with an area bigger than 5000 " + unitStr + "^2");
		}

		// If a single ROI was not obtained: more complicated steps (getSingleTissueRoi)
		retStr = runMacro(coreDir + "getSingleTissueRoi.ijm", "Mask||" + imgTitle);
		runMacro(utilsDir + "setImgLocation.ijm", imgTitle);
		return retStr;
	}

	//------------------------------------------------------------
	function closeIntermediateImages() {
		// Close all the images created by this segmenter (the image to segment stays open)
		imgArray = getList("image.titles");
		for (i = 0; i < imgArray.length; i++) {
			if (imgArray[i] != imgTitle) close(imgArray[i]);
		}
		close("thresholdSetting.csv");
		close("Summary");
		close("Results");
		selectImage(imgTitle);
	}
}
