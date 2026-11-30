/**
 * @name        Whole-section
 * @location    Fiji/macros/za_library/ZOI_Segmenter_helper/
 * @description OLD version of the Whole-tissue segmenter, kept to be able to reproduce previous analyses
 *              (it will be removed in the future: use Whole-tissue for new analyses).
 *              Segmenter helping the user to define the ZOI of the whole tissue section (such as a heart section).
 *              The section is segmented automatically (IsoData threshold), then a single ROI of the section
 *              without cavities is extracted (getSingleTissueRoi) and checked/corrected by the user (correctZoi).
 *              The zone is named "section".
 *
 * @usage       actionStr = runMacro(segmenterDir + "Whole-section.ijm", zoiDir);
 *              The image to segment must be the active image.
 *
 * @param zoiDir  folder where the ZOI are saved (normally parentDir/ZOI/Whole-section/)
 *
 * @return      "next", "delete", "stop macro" (stopped by the user) or "[aborted]" (error: windows left open)
 *
 * @output      zoiDir/imgTitle.zip (saved by correctZoi)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 First segmentation of the section (automatic threshold)
//    2.2 Single ROI of the section
//    2.3 The user checks and corrects the zone
// 3. Functions

var macroNameStr = "Whole-section"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, zoiDir, imgTitle;

macro "Whole-section" {
	//===========================================================//
	// 1. Initialization
	print("call: Whole-section");
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	zoiDir = getArgument();
	if (!endsWith(zoiDir, "/") && !endsWith(zoiDir, "\\")) zoiDir = zoiDir + "/";
	parentDir = File.getParent(File.getParent(zoiDir)) + "/";

	if (runMacro(utilsDir + "checkPlugins.ijm", "Convexify") != "ok") return "stop macro";
	runMacro(utilsDir + "writeCitation.ijm", parentDir + "||morpholibj||Whole-section");

	run("Set Measurements...", "area display redirect=None decimal=3");
	roiManager("reset");
	close("Mask");

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 First segmentation of the section (automatic threshold)

	// Flatten the image and convert it to 8-bit
	imgTitle = getTitle();
	selectImage(imgTitle);
	run("Flatten");
	rename("Mask");
	run("8-bit");
	Image.removeScale; // Remove scale

	// Color of the background: most frequent gray value of the image
	getStatistics(areaNum, meanNum, minNum, maxNum, stdNum, histogramArray);
	modeValueInt = 0;
	for (v = 1; v < histogramArray.length; v++) {
		if (histogramArray[v] > histogramArray[modeValueInt]) modeValueInt = v;
	}
	if (modeValueInt < 127) isDarkBackground = 1;
	else isDarkBackground = 0;
	print("Most frequent gray value: " + modeValueInt + " -> dark background: " + isDarkBackground);

	if (isDarkBackground == 1) {
		setOption("BlackBackground", true);
		setForegroundColor(255, 255, 255);
		setBackgroundColor(0, 0, 0);
	} else {
		setOption("BlackBackground", false);
		setForegroundColor(0, 0, 0);
		setBackgroundColor(255, 255, 255);
	}

	// Get approximately the section within multiple ROIs
	print("Segmentation of the whole section...");
	selectImage("Mask");
	if (isDarkBackground == 1) setAutoThreshold("IsoData dark");
	else setAutoThreshold("IsoData");
	run("Convert to Mask");
	run("Fill Holes");
	if (isDarkBackground == 0) run("Watershed");

	//------------------------------------------------------------
	// 2.2 Single ROI of the section
	retStr = runMacro(coreDir + "getSingleTissueRoi.ijm", "Mask||" + imgTitle);
	if (retStr == "[aborted]") return "[aborted]"; // error: windows left open to debug
	if (retStr == "stop macro") {
		closeIntermediateImages();
		return "stop macro";
	}

	selectImage(imgTitle);
	runMacro(utilsDir + "setImgLocation.ijm", imgTitle);
	roiManager("select", 0);
	roiManager("rename", "section");
	roiManager("deselect");

	//------------------------------------------------------------
	// 2.3 The user checks and corrects the zone
	actionStr = runMacro(coreDir + "correctZoi.ijm", "next,redraw,combine,remove,delete,stop||" + imgTitle + "||" + zoiDir);
	if (actionStr == "[aborted]") return "[aborted]"; // error: windows left open to debug
	closeIntermediateImages();
	return actionStr;

	//===========================================================//
	// 3. Functions

	function closeIntermediateImages() {
		// Close all the images created by this segmenter (the image to segment stays open)
		imgArray = getList("image.titles");
		for (i = 0; i < imgArray.length; i++) {
			if (imgArray[i] != imgTitle) close(imgArray[i]);
		}
		close("Summary");
		close("Results");
		selectImage(imgTitle);
	}
}
