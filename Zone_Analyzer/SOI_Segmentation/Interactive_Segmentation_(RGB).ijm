/**
 * @name        Interactive_segmentation_(RGB)
 * @location    Fiji/plugins/Zone_Analyzer/SOI_segmentation/
 * @description Script of the Zone Analyzer menu used to define the Signals Of Interest (SOI) of RGB images
 *              (e.g. histological stainings), with the Color Threshold of ImageJ.
 *              For each marker, the user defines on the first image the color threshold (color space, min/max and
 *              pass/stop filter of the 3 panels, optional Gaussian blur) and the settings of Analyze Particles.
 *              The result is checked on the next images until the user decides to keep the same settings for all images.
 *
 * @usage       Plugins > Zone Analyzer > SOI segmentation > Interactive segmentation (RGB)
 *                1. Choose the folder containing the images (and optionally a specific image to set up the threshold).
 *                2. Give the names of the markers to segment.
 *                3. For each marker, define the color threshold in the 'Threshold Color' window, then report the
 *                   values in the dialog; check the result.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      SOI/<imgTitle>/<marker>.zip : SOI of each marker (or <marker>_abs.txt if no signal)
 *              za_setting/SOI/colorThresholdSetting.csv : settings used for each marker (record)
 *              HOW_TO_CITE.txt
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Input folder and options
//    2.2 Markers
//    2.3 Segmentation of each image
// 3. Functions
//    3.1 Color threshold
//    3.2 Markers, settings and SOI
//    3.3 Tools

var macroNameStr = "Interactive_segmentation_(RGB)"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;
var imgDir, parentDir, settingDir, soiSettingDir, soiDir;
var markerArray, colorSpaceArray, blurSigmaArray, topArray, middleArray, bottomArray;
var minSizeArray, maxSizeArray, minCircularityArray, maxCircularityArray;
var isWatershedArray, isEdgesExcludedArray, isHolesIncludedArray, isCheckArray;
var filterArray, minArray, maxArray;

macro "Interactive_segmentation_(RGB)" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	retStr = runMacro(coreDir + "setupEnvironment.ijm", "Interactive segmentation (RGB)");
	print("call: Interactive_segmentation_(RGB)");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
	run("Set Measurements...", "area redirect=None decimal=0");

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Input folder and options
	Dialog.create("Choose Directory");
	Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
	Dialog.addDirectory("Folder containing the images:", "");
	Dialog.addCheckbox("Open a specific image to set up the threshold", false);
	Dialog.addMessage("If not checked, the first image of the folder is used to set up the threshold.");
	Dialog.show();

	imgDir = Dialog.getString();
	isRefImgUsed = Dialog.getCheckbox();
	if (imgDir == "") stopMacro("Please select the folder containing the images.");
	if (!endsWith(imgDir, "/") && !endsWith(imgDir, "\\")) imgDir = imgDir + "/";
	print("Directory containing the images: " + imgDir);

	retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||Interactive_segmentation_(RGB)||imagej");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

	parentDir = File.getParent(imgDir) + "/";
	settingDir = parentDir + "za_setting/";
	soiSettingDir = settingDir + "SOI/";
	soiDir = parentDir + "SOI/";
	print("Directory where the Signals Of Interest will be saved: " + soiDir);

	// List of the images to process (the reference image first, if any)
	imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
	print("Number of images detected: " + imgArray.length);
	imgPathArray = newArray();
	imgCountInt = 0;
	refImgTitleStr = "";
	if (isRefImgUsed) {
		refImgPath = File.openDialog("Select the reference image:");
		refImgTitleStr = File.getName(refImgPath);
		imgPathArray[imgCountInt] = refImgPath;
		imgCountInt++;
	}
	for (i = 0; i < imgArray.length; i++) {
		if (imgArray[i] == refImgTitleStr) continue; // the reference image is processed only once
		imgPathArray[imgCountInt] = imgDir + imgArray[i];
		imgCountInt++;
	}

	//------------------------------------------------------------
	// 2.2 Markers
	askMarkers();
	initializeSettings();

	//------------------------------------------------------------
	// 2.3 Segmentation of each image
	roiManager("reset");
	for (i = 0; i < imgPathArray.length; i++) {
		imgPath = imgPathArray[i];
		imgTitle = File.getName(imgPath);
		isFirstImg = 0;
		if (i == 0) isFirstImg = 1;
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Analyze image " + (i + 1) + "/" + imgPathArray.length + ": " + imgTitle);
		outputDir = runMacro(utilsDir + "ensureDirectory.ijm", imgTitle + "||" + soiDir);

		for (m = 0; m < markerArray.length; m++) {
			print("Marker n" + (m + 1) + ": " + markerArray[m]);
			isFirstRound = 1; // to ask the user again to define the threshold if the current threshold is not good
			isTryAgain = 1;
			while (isTryAgain) {
				roiManager("reset");
				if (isCheckArray[m] && (isFirstImg || !isFirstRound)) {
					// The user defines the settings
					retStr = defineColorThreshold(m, imgPath);
					if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
				}

				// Thresholding, mask and Analyze Particles
				retStr = doColorThreshold(m, imgPath);
				if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

				if (isCheckArray[m]) {
					isRedefined = askUserCheck(m, imgPath, imgTitle, i);
					if (isRedefined) isFirstRound = 0;
					else isTryAgain = 0;
				} else {
					isTryAgain = 0;
				}
			}
			saveSoi(outputDir, markerArray[m]);
			run("Close All");
		}
		saveColorThresholdSetting();
		print("Image " + (i + 1) + " done!");
	}
	runMacro(utilsDir + "closeAllWindows.ijm");
	print("Work done");
	showMessage("Zone Analyzer", "Congratulations! All images were segmented.");

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Color threshold

	function defineColorThreshold(m, imgPath) {
		// The user defines the color threshold of the marker m in the 'Threshold Color' window, then reports the
		// values in a dialog. If the blur is changed, the image is displayed again with the new blur.
		// Then the user defines the settings of Analyze Particles. Return "ok" or "stop macro".
		setBatchMode("exit and display");
		markerNameStr = markerArray[m];
		print("~~~~~~~~~~~~~~~~~~~~~~~");
		print("User defines the settings of " + markerNameStr);
		possibleColorSpaceArray = newArray("HSB", "RGB", "Lab", "YUV");
		yesNoArray = newArray("Yes", "No");

		while (true) {
			run("Close All");
			open(imgPath);
			imgTitle = getTitle();
			if (bitDepth() != 24) {
				showMessage("Zone Analyzer", imgTitle + " is not an RGB image.\nPlease use 'Interactive segmentation (grayscale)'.");
				return "stop macro";
			}
			getPixelSize(unitStr, pixelWidthNum, pixelHeightNum);
			run("Duplicate...", "title=[" + markerNameStr + "]");
			initBlurNum = blurSigmaArray[m];
			if (blurSigmaArray[m] > 0) run("Gaussian Blur...", "sigma=" + blurSigmaArray[m]);
			runMacro(utilsDir + "setMultipleImagesLocation.ijm");
			selectImage(markerNameStr);
			run("Color Threshold...");
			getPanelSettings(m);

			Dialog.createNonBlocking("Color Threshold");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("Define the color threshold of: " + markerNameStr);
			Dialog.addMessage("-----------------------------------------");
			Dialog.addMessage("In the 'Threshold Color' window, define for each panel the color space and the min and max.");
			Dialog.addMessage("With 'Pass', the pixels between min and max are kept; otherwise they are removed (Stop).");
			Dialog.addMessage("Blurring the image a little can make the selection of the signal of interest easier.");
			Dialog.addNumber("Gaussian blur - sigma (0 = none):", blurSigmaArray[m]);
			Dialog.addMessage("When the signal of interest (SOI) is selected, report the settings below:");
			Dialog.addChoice("Color space:", possibleColorSpaceArray, colorSpaceArray[m]);
			Dialog.addMessage("~~~ Top panel ~~~");
			Dialog.addNumber("Min:", minArray[0]);
			Dialog.addNumber("Max:", maxArray[0]);
			Dialog.addCheckbox("Pass", filterArray[0]);
			Dialog.addMessage("~~~ Middle panel ~~~");
			Dialog.addNumber("Min:", minArray[1]);
			Dialog.addNumber("Max:", maxArray[1]);
			Dialog.addCheckbox("Pass", filterArray[1]);
			Dialog.addMessage("~~~ Bottom panel ~~~");
			Dialog.addNumber("Min:", minArray[2]);
			Dialog.addNumber("Max:", maxArray[2]);
			Dialog.addCheckbox("Pass", filterArray[2]);
			Dialog.show();

			// Dialog.getNumber returns the numbers in the order in which they were added (same for choices and checkboxes)
			blurSigmaArray[m] = Dialog.getNumber();
			topMinNum = Dialog.getNumber();
			topMaxNum = Dialog.getNumber();
			middleMinNum = Dialog.getNumber();
			middleMaxNum = Dialog.getNumber();
			bottomMinNum = Dialog.getNumber();
			bottomMaxNum = Dialog.getNumber();
			colorSpaceArray[m] = Dialog.getChoice();
			topFilterStr = getFilterFromBoolean(Dialog.getCheckbox());
			middleFilterStr = getFilterFromBoolean(Dialog.getCheckbox());
			bottomFilterStr = getFilterFromBoolean(Dialog.getCheckbox());

			topArray[m] = topFilterStr + "|" + topMinNum + "|" + topMaxNum;
			middleArray[m] = middleFilterStr + "|" + middleMinNum + "|" + middleMaxNum;
			bottomArray[m] = bottomFilterStr + "|" + bottomMinNum + "|" + bottomMaxNum;
			print("Color space: " + colorSpaceArray[m] + ", blur: " + blurSigmaArray[m]);
			print("Top: " + topArray[m] + ", middle: " + middleArray[m] + ", bottom: " + bottomArray[m]);

			if (initBlurNum == blurSigmaArray[m]) break;
			print("The blur was changed: the image is displayed again");
		}

		// Settings of Analyze Particles
		watershedStr = getYesNo(isWatershedArray[m]);
		edgesStr = getYesNo(isEdgesExcludedArray[m]);
		holesStr = getYesNo(isHolesIncludedArray[m]);
		Dialog.createNonBlocking("Analyze Particles Settings");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addString("Minimal size (" + unitStr + "^2):", minSizeArray[m]);
		Dialog.addString("Maximal size (" + unitStr + "^2):", maxSizeArray[m]);
		Dialog.addNumber("Minimal circularity:", minCircularityArray[m]);
		Dialog.addNumber("Maximal circularity:", maxCircularityArray[m]);
		Dialog.addChoice("Perform a watershed before Analyze Particles", yesNoArray, watershedStr);
		Dialog.addChoice("Exclude on edges", yesNoArray, edgesStr);
		Dialog.addChoice("Include holes", yesNoArray, holesStr);
		Dialog.show();

		minSizeArray[m] = String.trim(Dialog.getString());
		maxSizeArray[m] = String.trim(Dialog.getString());
		if (minSizeArray[m] == "") minSizeArray[m] = "0";
		if (maxSizeArray[m] == "") maxSizeArray[m] = "Infinity";
		minCircularityArray[m] = Dialog.getNumber();
		maxCircularityArray[m] = Dialog.getNumber();
		isWatershedArray[m] = 0;
		isEdgesExcludedArray[m] = 0;
		isHolesIncludedArray[m] = 0;
		if (toLowerCase(Dialog.getChoice()) == "yes") isWatershedArray[m] = 1;
		if (toLowerCase(Dialog.getChoice()) == "yes") isEdgesExcludedArray[m] = 1;
		if (toLowerCase(Dialog.getChoice()) == "yes") isHolesIncludedArray[m] = 1;

		run("Close All");
		close("Threshold Color");
		return "ok";
	}

	function doColorThreshold(m, imgPath) {
		// Apply the color threshold of the marker m to the image, make the mask and run Analyze Particles
		// (the SOI are added to the ROI Manager). Adapted from the macro generated by the Color Thresholder.
		// Return "ok" or "stop macro".
		markerNameStr = markerArray[m];
		print("~~~~~~~~~~~~~~~~~~~~~~~");
		print("Perform thresholding, generate the mask and Analyze Particles...");
		setBatchMode(true);
		open(imgPath);
		imgTitle = getTitle();
		if (bitDepth() != 24) {
			setBatchMode("exit and display");
			showMessage("Zone Analyzer", imgTitle + " is not an RGB image.\nPlease use 'Interactive segmentation (grayscale)'.");
			return "stop macro";
		}
		if (blurSigmaArray[m] > 0) run("Gaussian Blur...", "sigma=" + blurSigmaArray[m]);

		print("Color space: " + colorSpaceArray[m]);
		if (colorSpaceArray[m] == "HSB") {
			run("HSB Stack");
			run("Convert Stack to Images");
			selectImage("Hue");
			rename("0");
			selectImage("Saturation");
			rename("1");
			selectImage("Brightness");
			rename("2");
		} else {
			if (colorSpaceArray[m] == "Lab") call("ij.plugin.frame.ColorThresholder.RGBtoLab");
			if (colorSpaceArray[m] == "YUV") call("ij.plugin.frame.ColorThresholder.RGBtoYUV");
			run("RGB Stack");
			run("Convert Stack to Images");
			selectImage("Red");
			rename("0");
			selectImage("Green");
			rename("1");
			selectImage("Blue");
			rename("2");
		}

		getPanelSettings(m);
		for (p = 0; p < 3; p++) {
			selectImage("" + p);
			setThreshold(minArray[p], maxArray[p]);
			run("Convert to Mask");
			if (!filterArray[p]) run("Invert"); // "Stop" filter: the pixels between min and max are removed
		}
		imageCalculator("AND create", "0", "1");
		imageCalculator("AND create", "Result of 0", "2");
		for (p = 0; p < 3; p++) {
			close("" + p);
		}
		close("Result of 0");
		selectImage("Result of Result of 0");
		rename(markerNameStr); // mask of the signal of interest

		if (isWatershedArray[m]) run("Watershed");
		roiManager("reset");
		optionStr = "size=" + minSizeArray[m] + "-" + maxSizeArray[m] + " circularity=" + minCircularityArray[m] + "-" + maxCircularityArray[m];
		if (isEdgesExcludedArray[m]) optionStr = optionStr + " exclude";
		optionStr = optionStr + " clear";
		if (isHolesIncludedArray[m]) optionStr = optionStr + " include";
		optionStr = optionStr + " add";
		run("Analyze Particles...", optionStr);
		print(roiManager("count") + " SOI found for " + markerNameStr);
		close(markerNameStr);
		close(imgTitle);
		setBatchMode("exit and display");
		return "ok";
	}

	function askUserCheck(m, imgPath, imgTitle, imgIndexInt) {
		// Show the SOI on the image and ask the user whether the threshold must be redefined.
		// Return 1 if the user wants to redefine it.
		run("Close All");
		open(imgPath);
		runMacro(utilsDir + "setImgLocation.ijm");
		roiManager("deselect");
		roiManager("Show All without labels");

		Dialog.createNonBlocking("Checking");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Image n" + (imgIndexInt + 1) + ": " + imgTitle);
		Dialog.addMessage("");
		Dialog.addMessage("Segmentation of " + markerArray[m] + ": " + roiManager("count") + " SOI");
		Dialog.addMessage("");
		Dialog.addChoice("Do you want to redefine the thresholding?", newArray("No", "Yes"), "No");
		Dialog.addChoice("Do you want to keep the same settings for all the next images (no more checking)?", newArray("No", "Yes"), "No");
		Dialog.show();

		isRedefined = 0;
		if (toLowerCase(Dialog.getChoice()) == "yes") isRedefined = 1;
		if (toLowerCase(Dialog.getChoice()) == "yes") isCheckArray[m] = 0;
		roiManager("Show None");
		return isRedefined;
	}

	function getPanelSettings(m) {
		// Extract the filter (1 = Pass, 0 = Stop), min and max of the 3 panels of the marker m into
		// filterArray, minArray and maxArray (index 0 = top, 1 = middle, 2 = bottom).
		// Each panel is saved as a text: "Pass|min|max" or "Stop|min|max".
		panelArray = newArray(topArray[m], middleArray[m], bottomArray[m]);
		for (p = 0; p < 3; p++) {
			valueArray = split(panelArray[p], "|");
			filterArray[p] = 0;
			if (toLowerCase(valueArray[0]) == "pass") filterArray[p] = 1;
			minArray[p] = parseFloat(valueArray[1]);
			maxArray[p] = parseFloat(valueArray[2]);
		}
	}

	//------------------------------------------------------------
	// 3.2 Markers, settings and SOI

	function askMarkers() {
		// Ask the names of the markers to analyze (4 per dialog, as many dialogs as needed)
		markerArray = newArray();
		markerCountInt = 0;
		isMoreMarker = 1;
		while (isMoreMarker) {
			firstNumberInt = markerCountInt + 1;
			Dialog.create("Markers");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("Indicate the names of the markers you want to analyze (empty fields are ignored).");
			for (f = 0; f < 4; f++) {
				Dialog.addString("Marker " + (firstNumberInt + f) + ":", "", 20);
			}
			Dialog.addChoice("Do you want to analyze more markers?", newArray("No", "Yes"), "No");
			Dialog.show();
			for (f = 0; f < 4; f++) {
				markerNameStr = cleanName(String.trim(Dialog.getString()));
				if (markerNameStr != "") {
					markerArray[markerCountInt] = markerNameStr;
					markerCountInt++;
				}
			}
			isMoreMarker = 0;
			if (toLowerCase(Dialog.getChoice()) == "yes") isMoreMarker = 1;
		}
		if (markerCountInt == 0) stopMacro("No marker was given.");
		print("User defines " + markerCountInt + " marker(s):");
		Array.print(markerArray);
	}

	function initializeSettings() {
		// Default settings of each marker
		colorSpaceArray = newArray(markerArray.length);
		blurSigmaArray = newArray(markerArray.length);
		topArray = newArray(markerArray.length);
		middleArray = newArray(markerArray.length);
		bottomArray = newArray(markerArray.length);
		minSizeArray = newArray(markerArray.length);
		maxSizeArray = newArray(markerArray.length);
		minCircularityArray = newArray(markerArray.length);
		maxCircularityArray = newArray(markerArray.length);
		isWatershedArray = newArray(markerArray.length);
		isEdgesExcludedArray = newArray(markerArray.length);
		isHolesIncludedArray = newArray(markerArray.length);
		isCheckArray = newArray(markerArray.length);
		for (m = 0; m < markerArray.length; m++) {
			colorSpaceArray[m] = "Lab";
			blurSigmaArray[m] = 0;
			topArray[m] = "Pass|0|255";
			middleArray[m] = "Pass|0|255";
			bottomArray[m] = "Pass|0|255";
			minSizeArray[m] = "0";
			maxSizeArray[m] = "Infinity";
			minCircularityArray[m] = 0;
			maxCircularityArray[m] = 1;
			isWatershedArray[m] = 0;
			isEdgesExcludedArray[m] = 1;
			isHolesIncludedArray[m] = 1;
			isCheckArray[m] = 1; // the user checks the segmentation until he/she keeps the same settings for all images
		}
		filterArray = newArray(1, 1, 1);
		minArray = newArray(0, 0, 0);
		maxArray = newArray(255, 255, 255);
	}

	function saveSoi(outputDir, markerNameStr) {
		// Save the ROIs of the ROI Manager as SOI of the marker. The ROI Manager cannot save an empty list:
		// the absence of signal is saved as an empty text file <marker>_abs.txt
		print("Save SOI...");
		if (roiManager("count") == 0) {
			File.saveString("", outputDir + markerNameStr + "_abs.txt");
			if (File.exists(outputDir + markerNameStr + ".zip")) File.delete(outputDir + markerNameStr + ".zip");
		} else {
			roiManager("deselect");
			roiManager("save", outputDir + markerNameStr + ".zip");
			if (File.exists(outputDir + markerNameStr + "_abs.txt")) File.delete(outputDir + markerNameStr + "_abs.txt");
		}
		print(markerNameStr + " segmented!");
		roiManager("reset");
	}

	function saveColorThresholdSetting() {
		// Record of the settings used for each marker (za_setting/SOI/colorThresholdSetting.csv)
		close("colorThresholdSetting.csv");
		Table.create("colorThresholdSetting.csv");
		Table.setColumn("marker", markerArray);
		Table.setColumn("colorSpace", colorSpaceArray);
		Table.setColumn("blurSigma", blurSigmaArray);
		Table.setColumn("top", topArray);
		Table.setColumn("middle", middleArray);
		Table.setColumn("bottom", bottomArray);
		Table.setColumn("minSize", minSizeArray);
		Table.setColumn("maxSize", maxSizeArray);
		Table.setColumn("minCircularity", minCircularityArray);
		Table.setColumn("maxCircularity", maxCircularityArray);
		Table.setColumn("watershed", isWatershedArray);
		Table.setColumn("edgesExclusion", isEdgesExcludedArray);
		Table.setColumn("holesInclusion", isHolesIncludedArray);
		Table.update;
		Table.save(soiSettingDir + "colorThresholdSetting.csv");
		close("colorThresholdSetting.csv");
		print("Settings saved in " + soiSettingDir + "colorThresholdSetting.csv");
	}

	//------------------------------------------------------------
	// 3.3 Tools

	function getFilterFromBoolean(isPass) {
		// "Pass" if the checkbox is checked, "Stop" otherwise
		if (isPass) return "Pass";
		return "Stop";
	}

	function getYesNo(isYes) {
		// "Yes" or "No" for a choice of a dialog
		if (isYes) return "Yes";
		return "No";
	}

	function cleanName(nameStr) {
		// Marker names are used in file names: spaces, "," and "|" are replaced by "_"
		cleanNameStr = replace(nameStr, " ", "_");
		cleanNameStr = replace(cleanNameStr, ",", "_");
		cleanNameStr = replace(cleanNameStr, "|", "_");
		return cleanNameStr;
	}

	function isStopRequested(retStr) {
		// 1 if a called macro was stopped by the user or aborted
		if (retStr == "stop macro" || retStr == "[aborted]") return 1;
		return 0;
	}

	function stopFromCalledMacro(retStr) {
		// "stop macro": stopped by the user -> close everything. "[aborted]": error or cancelled dialog -> windows left open.
		if (retStr == "[aborted]") {
			setBatchMode("exit and display");
			print("Segmentation stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		print("Interactive_segmentation_(RGB) stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}
}
