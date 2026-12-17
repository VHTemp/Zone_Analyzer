/**
 * @name        runInteractiveRGBSegmentation
 * @location    Fiji/macros/za_library/core/
 * @description Interactive (setup mode) or automatic (batch mode) segmentation of a marker on an RGB image
 *              (e.g. histological staining). Same logic as runInteractiveSegmentation (grayscale images): the
 *              segmentation is made of several steps, run in this order (only the steps given in stepsStr):
 *                colorBalance    -> runInteractiveColorBalance (white balance on the background)
 *                brightness      -> runInteractiveBrightness
 *                sbb             -> runInteractiveSubtractBackgroundAndBlur
 *                rgbThreshold    -> runInteractiveRGBThreshold (Color Threshold of ImageJ)
 *                stardist        -> runInteractiveStarDist (objects detected by StarDist, see StarDist_Segmentation_(RGB))
 *                analyzeParticle -> runInteractiveAnalyzeParticles (after stardist: filter of the objects of StarDist)
 *              The image stays RGB until the RGB threshold step. In setup mode the user can go back and forth
 *              between the steps. After the last step, a final dialog proposes to move on (e.g. "Open Next
 *              Image/Marker"), to go back to one of the steps, or to stop. The settings are saved (one row per marker)
 *              in rgbThresholdSetting.csv (and starDistSetting.csv for the step stardist). In batch mode the saved
 *              settings are applied. With the step stardist, the batch mode of ImageJ is not used (StarDist needs
 *              displayed images).
 *              The first line of each dialog names the marker (channelLabelStr).
 *              This macro can be called while the caller is in the batch mode of ImageJ (batch-safe structure, see
 *              below): the batch mode of the caller is kept.
 *
 * @usage       lastImgTitleStr = runMacro(coreDir + "runInteractiveRGBSegmentation.ijm", markerNameStr + "||" + settingDir + "||" + modeStr + "||" +
 *                                         "colorBalance,brightness,sbb,rgbThreshold,analyzeParticle||Open Next Image/Marker||Marker: " + markerNameStr + "||black");
 *              lastImgTitleStr = runMacro(coreDir + "runInteractiveRGBSegmentation.ijm", markerNameStr + "||" + settingDir + "||" + modeStr + "||" +
 *                                         "colorBalance,brightness,sbb,stardist,analyzeParticle||Open Next Image/Marker||Marker: " + markerNameStr +
 *                                         "||black||" + soiName + "||" + modelDir);
 *              if (lastImgTitleStr == "stop macro" || lastImgTitleStr == "[aborted]") ...
 *
 * @param markerNameStr  title of the image to segment (RGB, one slice, one frame); it is also the name of the row
 *                       in rgbThresholdSetting.csv (name of the marker)
 * @param settingDir     folder where rgbThresholdSetting.csv is saved (za_setting/SOI/RGB/)
 * @param modeStr        "setup" or "batch"
 * @param stepsStr       steps to run, separated by ",": colorBalance, brightness, sbb, rgbThreshold, stardist, analyzeParticle
 * @param moveOnLabelStr (optional) label of the choice "move on" of the final dialog
 *                       (default: "Move On To The Next Step Of The Setup Process")
 * @param channelLabelStr (optional) first line of the dialogs, e.g. "Marker: Collagen" ("-": none)
 * @param textColorStr   (optional) color of this line (default: black)
 * @param soiName        (optional, step stardist only) name of the SOI
 * @param modelDir       (optional, step stardist only) folder of the StarDist models for RGB images (za_models/StarDist/rgb/)
 *
 * @return      title of the last processed image, "stop macro" (stopped by the user) or "[aborted]" (error in a step)
 *
 * @output      settingDir/rgbThresholdSetting.csv (setup mode)
 */

// Plan (in runMainCode)
// 1. Initialization
//    1.1 Global variables
//    1.2 Arguments
//    1.3 Load or initialize the settings
// 2. Main code
// 3. Functions
//    3.1 Settings
//    3.2 Segmentation steps

//------------------------------------------------------------
// 1.1 Global variables
var macroNameStr = "runInteractiveRGBSegmentation"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, modeStr, imgTitle, settingDir;
var rgbTableStr = "rgbThresholdSetting.csv";
var isColorBalanced, colorBalanceSigmaNum, colorBalanceMethodStr, colorBalanceShrinkNum;
var minBrightnessNum, maxBrightnessNum, subtBackgroundSigmaNum, subtBackgroundOptStr, blurSigmaNum;
var colorSpaceStr, topPanelStr, middlePanelStr, bottomPanelStr, watershedFillHoleStr;
var minSizeStr, maxSizeStr, minCircularityNum, maxCircularityNum, isEdgesExcluded, isHolesIncluded;
var imgTitleBeforeArray, imgTitleAfterArray, stepArray, nameStepArray, imgToMeasureStr, imgToCompareStr;
var isStepSkippedArray, stepDirectionInt;
var moveOnLabelStr, soiName, starDistModelDir, isStarDistUsed;
var channelLabelStr, textColorStr; // first line of the dialogs (name of the marker) and its color

// Batch-safe macro: no "macro" block, the result is returned at the top level. It can be called during the batch
// mode of ImageJ: a "return" inside a block (macro block included) ends the batch mode of the caller and its hidden
// images are lost (see docs/known-bugs.qmd, section 3). The code is in the function runMainCode().
resultStr = runMainCode();
return resultStr;

function runMainCode() {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: runInteractiveRGBSegmentation");
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";
	runMacro(utilsDir + "setROIManagerLocation.ijm");

	//------------------------------------------------------------
	// 1.2 Arguments
	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 4) {
		exit("Error in runInteractiveRGBSegmentation: at least 4 arguments are needed, separated by ||:\n" +
			 "- name of the marker: title of the RGB image (one slice, one frame) = name of the marker\n" +
			 "- settingDir: the folder za_setting/SOI/RGB/\n" +
			 "- mode: either setup or batch\n" +
			 "- steps: names of the steps separated by ',' among colorBalance, brightness, sbb, rgbThreshold, stardist, analyzeParticle\n" +
			 "- (optional) label of the choice 'move on' of the final dialog\n" +
			 "- (optional) first line of the dialogs (name of the marker) and its color\n" +
			 "- (optional, step stardist) name of the SOI and folder of the StarDist models");
	}
	imgTitle = argArray[0];
	settingDir = argArray[1];
	if (!endsWith(settingDir, "/") && !endsWith(settingDir, "\\")) settingDir = settingDir + "/";
	modeStr = toLowerCase(argArray[2]);
	stepsStr = argArray[3];
	moveOnLabelStr = "Move On To The Next Step Of The Setup Process";
	if (argArray.length > 4) moveOnLabelStr = argArray[4];
	channelLabelStr = "-";
	textColorStr = "black";
	if (argArray.length > 6) {
		channelLabelStr = argArray[5];
		textColorStr = argArray[6];
	}
	soiName = "";
	starDistModelDir = "";
	if (argArray.length > 8) {
		soiName = argArray[7];
		starDistModelDir = argArray[8];
	}
	isStarDistUsed = 0;
	if (indexOf(stepsStr, "stardist") >= 0) isStarDistUsed = 1;
	if (isStarDistUsed && starDistModelDir == "") exit("Error in runInteractiveRGBSegmentation: the step stardist needs the name of the SOI and the folder of the StarDist models");

	selectImage(imgTitle);
	getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
	if (bitDepth() != 24) exit("Error in runInteractiveRGBSegmentation: the image should be an RGB image");
	if (slicesInt > 1 || framesInt > 1) exit("Error in runInteractiveRGBSegmentation: the image should have one slice and one frame");
	if (!File.exists(settingDir)) exit("Error in runInteractiveRGBSegmentation: setting folder does not exist\n" + settingDir);
	if (modeStr != "setup" && modeStr != "batch") exit("Error in runInteractiveRGBSegmentation: invalid mode (only setup or batch)");

	//------------------------------------------------------------
	// 1.3 Load the settings of this marker if they exist, otherwise initialize them
	close(rgbTableStr);
	runMacro(utilsDir + "ensureTable.ijm", rgbTableStr + "||" + settingDir);
	runMacro(utilsDir + "openTableIfExists.ijm", rgbTableStr + "||" + settingDir);

	isAlreadySet = 0;
	settingRowInt = getSettingRow(imgTitle);
	if (settingRowInt >= 0) {
		print("RGB threshold setting for " + imgTitle + " found");
		isAlreadySet = loadSetting(settingRowInt);
		if (!isAlreadySet) {
			showMessage("Zone Analyzer", rgbTableStr + " is corrupted (see the Log):\n" + settingDir + rgbTableStr + "\nYou need to delete it.");
			return "stop macro";
		}
	}
	if (!isAlreadySet) {
		if (modeStr == "batch") {
			showMessage("Zone Analyzer", "RGB threshold setting for " + imgTitle + " NOT found.\nYou need to set up the settings first (setup mode).");
			return "stop macro";
		}
		print("RGB threshold setting for " + imgTitle + " NOT found: initialize the setting");
		initializeSetting();
	}

	//===========================================================//
	// 2. Main code

	// Define the steps of the segmentation
	setSegmentationStep(stepsStr);

	// Perform the segmentation
	lastImgTitleStr = doSegmentation();
	return lastImgTitleStr;

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Settings

	function getSettingRow(markerNameStr) {
		// Row of rgbThresholdSetting.csv corresponding to the marker, or -1
		if (!isOpen(rgbTableStr)) return -1;
		if (Table.size(rgbTableStr) == 0) return -1;
		if (!Table.columnExists("marker", rgbTableStr)) return -1;
		for (r = 0; r < Table.size(rgbTableStr); r++) {
			if (Table.getString("marker", r, rgbTableStr) == markerNameStr) return r;
		}
		return -1;
	}

	function loadSetting(rowInt) {
		// Load the settings of a row of rgbThresholdSetting.csv. Return 1 if ok, 0 if a column is missing.
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		valueStr = getSettingValue("colorBalance", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		isColorBalanced = 0;
		if (parseFloat(valueStr) == 1) isColorBalanced = 1;
		valueStr = getSettingValue("colorBalanceSigma", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		colorBalanceSigmaNum = parseFloat(valueStr);
		colorBalanceMethodStr = getSettingValue("colorBalanceMethod", rowInt, "str");
		if (colorBalanceMethodStr == "[missing]") return 0;
		valueStr = getSettingValue("colorBalanceShrink", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		colorBalanceShrinkNum = parseFloat(valueStr);
		valueStr = getSettingValue("minBrightness", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		minBrightnessNum = parseFloat(valueStr);
		valueStr = getSettingValue("maxBrightness", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		maxBrightnessNum = parseFloat(valueStr);
		valueStr = getSettingValue("subtBackgroundSigma", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		subtBackgroundSigmaNum = parseFloat(valueStr);
		subtBackgroundOptStr = getSettingValue("subtBackgroundOptStr", rowInt, "str");
		if (subtBackgroundOptStr == "[missing]") return 0;
		valueStr = getSettingValue("blurSigma", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		blurSigmaNum = parseFloat(valueStr);
		colorSpaceStr = getSettingValue("colorSpace", rowInt, "str");
		if (colorSpaceStr == "[missing]") return 0;
		topPanelStr = getSettingValue("topPanel", rowInt, "str");
		if (topPanelStr == "[missing]") return 0;
		middlePanelStr = getSettingValue("middlePanel", rowInt, "str");
		if (middlePanelStr == "[missing]") return 0;
		bottomPanelStr = getSettingValue("bottomPanel", rowInt, "str");
		if (bottomPanelStr == "[missing]") return 0;
		watershedFillHoleStr = getSettingValue("watershedFillHole", rowInt, "str");
		if (watershedFillHoleStr == "[missing]") return 0;
		minSizeStr = getSettingValue("minSize", rowInt, "str");
		if (minSizeStr == "[missing]") return 0;
		maxSizeStr = getSettingValue("maxSize", rowInt, "str");
		if (maxSizeStr == "[missing]") return 0;
		valueStr = getSettingValue("minCircularity", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		minCircularityNum = parseFloat(valueStr);
		valueStr = getSettingValue("maxCircularity", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		maxCircularityNum = parseFloat(valueStr);
		valueStr = getSettingValue("edgesExclusion", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		isEdgesExcluded = 0;
		if (parseFloat(valueStr) == 1) isEdgesExcluded = 1;
		valueStr = getSettingValue("holesInclusion", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		isHolesIncluded = 0;
		if (parseFloat(valueStr) == 1) isHolesIncluded = 1;
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		return 1;
	}

	function getSettingValue(columnNameStr, rowInt, typeStr) {
		// Value of a cell of rgbThresholdSetting.csv (see utils/getTableValue.ijm)
		valueStr = runMacro(utilsDir + "getTableValue.ijm", rgbTableStr + "||" + columnNameStr + "||" + rowInt + "||" + typeStr);
		return valueStr;
	}

	function initializeSetting() {
		// Default settings, used the first time a marker is set up
		print("Initialize variables");
		isColorBalanced = 1;
		colorBalanceSigmaNum = 10;
		colorBalanceMethodStr = "Huang";
		colorBalanceShrinkNum = 5;
		minBrightnessNum = 0;
		maxBrightnessNum = 255;
		subtBackgroundSigmaNum = 0;
		subtBackgroundOptStr = "none";
		blurSigmaNum = 0;
		colorSpaceStr = "Lab";
		topPanelStr = "Pass|0|255";
		middlePanelStr = "Pass|0|255";
		bottomPanelStr = "Pass|0|255";
		watershedFillHoleStr = "None";
		minSizeStr = "0";
		maxSizeStr = "Infinity";
		minCircularityNum = 0.00;
		maxCircularityNum = 1.00;
		isEdgesExcluded = 1;
		isHolesIncluded = 1;
		print("Initial setting loaded...");
	}

	function saveSetting() {
		// Save the settings of the marker in rgbThresholdSetting.csv (the row of the marker is replaced)
		print("Saving RGB threshold setting...");
		if (!isOpen(rgbTableStr)) runMacro(utilsDir + "openTableIfExists.ijm", rgbTableStr + "||" + settingDir);
		rowInt = getSettingRow(imgTitle);
		if (rowInt < 0) {
			rowInt = Table.size(rgbTableStr);
		} else {
			print("Reset setting for " + imgTitle);
		}
		selectWindow(rgbTableStr);
		Table.set("marker", rowInt, imgTitle);
		Table.set("colorBalance", rowInt, isColorBalanced);
		Table.set("colorBalanceSigma", rowInt, colorBalanceSigmaNum);
		Table.set("colorBalanceMethod", rowInt, colorBalanceMethodStr);
		Table.set("colorBalanceShrink", rowInt, colorBalanceShrinkNum);
		Table.set("minBrightness", rowInt, minBrightnessNum);
		Table.set("maxBrightness", rowInt, maxBrightnessNum);
		Table.set("subtBackgroundSigma", rowInt, subtBackgroundSigmaNum);
		Table.set("subtBackgroundOptStr", rowInt, subtBackgroundOptStr);
		Table.set("blurSigma", rowInt, blurSigmaNum);
		Table.set("colorSpace", rowInt, colorSpaceStr);
		Table.set("topPanel", rowInt, topPanelStr);
		Table.set("middlePanel", rowInt, middlePanelStr);
		Table.set("bottomPanel", rowInt, bottomPanelStr);
		Table.set("watershedFillHole", rowInt, watershedFillHoleStr);
		Table.set("minSize", rowInt, minSizeStr);
		Table.set("maxSize", rowInt, maxSizeStr);
		Table.set("minCircularity", rowInt, minCircularityNum);
		Table.set("maxCircularity", rowInt, maxCircularityNum);
		Table.set("edgesExclusion", rowInt, isEdgesExcluded);
		Table.set("holesInclusion", rowInt, isHolesIncluded);
		Table.update;
		Table.save(settingDir + rgbTableStr);
		print("RGB threshold setting saved in " + settingDir);
		print("Configuration done for " + imgTitle);
	}

	//------------------------------------------------------------
	// 3.2 Segmentation steps

	function doSegmentation() {
		// Run the steps of the segmentation. Return the title of the last image, "stop macro" or "[aborted]".
		close("Mask");
		// The images of the steps are closed by their title (a pattern like "*_sbb" could close the image of a marker)
		close(imgTitle + "_initial");
		close(imgTitle + "_colorBalance");
		close(imgTitle + "_brightness");
		close(imgTitle + "_sbb");
		close(imgTitle + "_rgbThreshold");
		close(imgTitle + "_analyzeParticle");
		close(imgTitle + "_stardist");
		close(imgTitle + "_stardist_previous");
		roiManager("reset");
		selectImage(imgTitle);
		resetThreshold;

		if (modeStr == "setup") {
			runMacro(utilsDir + "getOrCreateImgDuplicate.ijm", imgTitle + "||" + imgTitle + "_initial");
			runMacro(utilsDir + "setMultipleImagesLocation.ijm");
			selectImage(imgTitle + "_initial");
		}

		// Batch mode of ImageJ (not with StarDist: it needs displayed images). If the caller is already in batch mode,
		// its batch mode is kept at the end (isBatchModeEntered = 0)
		isBatchModeEntered = 0;
		if (modeStr == "batch" && !isStarDistUsed && !is("Batch Mode")) {
			setBatchMode(true);
			isBatchModeEntered = 1;
		}
		iStepInt = 0;
		while (true) {
			stepStr = stepArray[iStepInt];
			if (stepStr == "moveOn") {
				if (modeStr == "batch") {
					print("Leave the segmentation loop");
					break;
				}
				// Final dialog: move on, go back to a step, or stop
				finalChoiceStr = askFinalChoice(iStepInt);
				if (finalChoiceStr == "stop macro") return "stop macro";
				backIndexInt = getBackStepIndex(finalChoiceStr, iStepInt);
				if (backIndexInt < 0) {
					print("Leave the segmentation loop");
					break;
				}
				print("Go back to: " + nameStepArray[backIndexInt]);
				iStepInt = backIndexInt;
				continue;
			}
			possibleActionStr = getPossibleAction(iStepInt);
			imgTitleBeforeStr = imgTitleBeforeArray[iStepInt];
			imgTitleAfterStr = imgTitleAfterArray[iStepInt];
			choiceStr = "next step";

			// STEP 1: Color correction (white balance on the background)
			if (stepStr == "colorBalance") {
				retStr = runMacro(coreDir + "runInteractiveColorBalance.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
								  isColorBalanced + "||" + colorBalanceSigmaNum + "||" + colorBalanceMethodStr + "||" + colorBalanceShrinkNum + "||" +
								  possibleActionStr + "||" + channelLabelStr + "||" + textColorStr);
				if (isStopRequested(retStr)) return retStr;
				if (modeStr == "setup") {
					retArray = split(retStr, "(\\|\\|)");
					choiceStr = retArray[0];
					isColorBalanced = parseInt(retArray[1]);
					colorBalanceSigmaNum = parseFloat(retArray[2]);
					colorBalanceMethodStr = retArray[3];
					colorBalanceShrinkNum = parseFloat(retArray[4]);
				}
			}

			// STEP 2: Brightness (on RGB images, the display range changes the pixel values of the 3 channels)
			if (stepStr == "brightness") {
				retStr = runMacro(coreDir + "runInteractiveBrightness.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
								  minBrightnessNum + "||" + maxBrightnessNum + "||" + possibleActionStr + "||" + channelLabelStr + "||" + textColorStr);
				if (isStopRequested(retStr)) return retStr;
				if (modeStr == "setup") {
					retArray = split(retStr, "(\\|\\|)");
					choiceStr = retArray[0];
					minBrightnessNum = parseFloat(retArray[1]);
					maxBrightnessNum = parseFloat(retArray[2]);
				}
			}

			// STEP 3: Subtract the background and/or blur the image
			if (stepStr == "sbb") {
				retStr = runMacro(coreDir + "runInteractiveSubtractBackgroundAndBlur.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
								  subtBackgroundSigmaNum + "||" + subtBackgroundOptStr + "||" + blurSigmaNum + "||" + possibleActionStr + "||" + channelLabelStr + "||" + textColorStr);
				if (isStopRequested(retStr)) return retStr;
				if (modeStr == "setup") {
					retArray = split(retStr, "(\\|\\|)");
					choiceStr = retArray[0];
					subtBackgroundSigmaNum = parseFloat(retArray[1]);
					subtBackgroundOptStr = retArray[2];
					blurSigmaNum = parseFloat(retArray[3]);
				}
			}

			// STEP 4: RGB threshold (Color Threshold)
			if (stepStr == "rgbThreshold") {
				retStr = runMacro(coreDir + "runInteractiveRGBThreshold.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
								  colorSpaceStr + "||" + topPanelStr + "||" + middlePanelStr + "||" + bottomPanelStr + "||" +
								  watershedFillHoleStr + "||" + imgToCompareStr + "||" + possibleActionStr + "||" + channelLabelStr + "||" + textColorStr);
				if (isStopRequested(retStr)) return retStr;
				if (modeStr == "setup") {
					retArray = split(retStr, "(\\|\\|)");
					choiceStr = retArray[0];
					colorSpaceStr = retArray[1];
					topPanelStr = retArray[2];
					middlePanelStr = retArray[3];
					bottomPanelStr = retArray[4];
					watershedFillHoleStr = retArray[5];
				}
			}

			// STEP 5: Analyze Particles. After StarDist: filter of the objects of StarDist ("rois": they are not merged in
			// a mask, touching objects stay separated)
			if (stepStr == "analyzeParticle") {
				sourceStr = "mask";
				if (isStarDistUsed) sourceStr = "rois";
				retStr = runMacro(coreDir + "runInteractiveAnalyzeParticles.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
								  minSizeStr + "||" + maxSizeStr + "||" + minCircularityNum + "||" + maxCircularityNum + "||" +
								  isEdgesExcluded + "||" + isHolesIncluded + "||" + imgToMeasureStr + "||" + imgToCompareStr + "||" +
								  possibleActionStr + "||" + channelLabelStr + "||" + textColorStr + "||" + sourceStr);
				if (isStopRequested(retStr)) return retStr;
				if (modeStr == "setup") {
					retArray = split(retStr, "(\\|\\|)");
					choiceStr = retArray[0];
					minSizeStr = retArray[1];
					maxSizeStr = retArray[2];
					minCircularityNum = parseFloat(retArray[3]);
					maxCircularityNum = parseFloat(retArray[4]);
					isEdgesExcluded = 0;
					if (parseFloat(retArray[5]) == 1) isEdgesExcluded = 1;
					isHolesIncluded = 0;
					if (parseFloat(retArray[6]) == 1) isHolesIncluded = 1;
				}
			}

			// STEP 6: StarDist (the objects are put in the ROI Manager; settings saved in starDistSetting.csv)
			if (stepStr == "stardist") {
				retStr = runMacro(coreDir + "runInteractiveStarDist.ijm", imgTitleBeforeStr + "||" + settingDir + "||" + modeStr + "||" +
								  imgTitle + "||" + soiName + "||" + starDistModelDir + "||" + imgTitleAfterStr + "||" + possibleActionStr + "||" + channelLabelStr + "||" + textColorStr);
				if (isStopRequested(retStr)) return retStr;
				if (modeStr == "setup") choiceStr = retStr;
			}

			iStepInt = updateIStep(iStepInt, choiceStr);
		}

		// Save the settings
		if (modeStr == "setup") saveSetting();
		if (isBatchModeEntered) setBatchMode(false);

		lastImgTitleStr = imgTitleAfterArray[iStepInt];
		return lastImgTitleStr;
	}

	function isStopRequested(retStr) {
		// 1 if a step was stopped by the user or aborted
		if (retStr == "stop macro" || retStr == "[aborted]") {
			print("runInteractiveRGBSegmentation: stopped (" + retStr + ")");
			setBatchMode("exit and display");
			return 1;
		}
		return 0;
	}

	function setSegmentationStep(stepsStr) {
		// Define the order of the steps and the titles of the images before/after each step
		print("");
		print("=======================");
		print("Define the steps of the segmentation");

		inputStepArray = split(stepsStr, ",");
		allStepArray = newArray("colorBalance", "brightness", "sbb", "rgbThreshold", "stardist", "analyzeParticle");
		allStepNameArray = newArray("Set Up Color Correction", "Set Up Brightness", "Set Up Subtract Background And Blur",
									"Set Up RGB Threshold", "Set Up StarDist", "Set Up Analyze Particles");

		stepArray = newArray();
		nameStepArray = newArray();
		imgTitleBeforeArray = newArray();
		imgTitleAfterArray = newArray();
		nStepInt = 0;
		isColorBalancePresent = 0;
		isBrightnessPresent = 0;

		for (a = 0; a < allStepArray.length; a++) {
			for (o = 0; o < inputStepArray.length; o++) {
				if (String.trim(inputStepArray[o]) == allStepArray[a]) {
					stepArray[nStepInt] = allStepArray[a];
					nameStepArray[nStepInt] = allStepNameArray[a];
					if (modeStr == "setup") {
						if (nStepInt == 0) imgTitleBeforeArray[nStepInt] = imgTitle + "_initial";
						else imgTitleBeforeArray[nStepInt] = imgTitle + "_" + stepArray[nStepInt - 1];
						imgTitleAfterArray[nStepInt] = imgTitle + "_" + allStepArray[a];
					} else {
						imgTitleBeforeArray[nStepInt] = imgTitle;
						imgTitleAfterArray[nStepInt] = imgTitle;
					}
					if (allStepArray[a] == "colorBalance") isColorBalancePresent = 1;
					if (allStepArray[a] == "brightness") isBrightnessPresent = 1;
					nStepInt++;
					break;
				}
			}
		}
		if (nStepInt == 0) exit("Error in runInteractiveRGBSegmentation: no valid step in " + stepsStr);

		// Last action: leave the loop. The last image is the image after the last step.
		stepArray[nStepInt] = "moveOn";
		nameStepArray[nStepInt] = "Move On To The Next Step Of The Setup Process";
		imgTitleBeforeArray[nStepInt] = "";
		imgTitleAfterArray[nStepInt] = imgTitleAfterArray[nStepInt - 1];
		isStepSkippedArray = newArray(stepArray.length);
		stepDirectionInt = 1;

		// Image used to measure the particles and to show the result: the RGB image after the color correction and
		// the brightness (before the blur)
		if (isBrightnessPresent) imgToCompareStr = imgTitle + "_brightness";
		else if (isColorBalancePresent) imgToCompareStr = imgTitle + "_colorBalance";
		else imgToCompareStr = imgTitle + "_initial";
		imgToMeasureStr = imgToCompareStr;
		if (modeStr == "batch") {
			imgToMeasureStr = imgTitle;
			imgToCompareStr = imgTitle;
		}

		print("Order of the steps: ");
		Array.print(stepArray);
		if (modeStr == "setup") {
			for (i = 0; i < stepArray.length; i++) {
				print("-----------------------");
				print("step " + (i + 1) + ": " + stepArray[i]);
				print("imgTitleBefore: " + imgTitleBeforeArray[i]);
				print("imgTitleAfter: " + imgTitleAfterArray[i]);
			}
			print("-----------------------");
			print("imgToMeasure: " + imgToMeasureStr);
			print("imgToCompare: " + imgToCompareStr);
			print("-----------------------");
		}
	}

	function getPossibleAction(iStepInt) {
		// Actions proposed to the user at a step: "Next Step: <name of the next step>" (+ "Previous Step: <name>").
		// A previous step skipped without dialog (color correction of a dark image) is not proposed.
		if (modeStr != "setup") return "next step";
		actionStr = "Next Step: " + nameStepArray[iStepInt + 1];
		previousInt = iStepInt - 1;
		isSearching = 1;
		while (isSearching) {
			if (previousInt < 0) isSearching = 0;
			else if (isStepSkippedArray[previousInt]) previousInt--;
			else isSearching = 0;
		}
		if (previousInt >= 0) actionStr = actionStr + "," + "Previous Step: " + nameStepArray[previousInt];
		return actionStr;
	}

	function askFinalChoice(moveOnIndexInt) {
		// Final dialog of the setup mode: move on, go back to one of the steps (not a step skipped without dialog),
		// or stop. Return the choice (lower case).
		choiceArray = newArray(moveOnLabelStr);
		for (i = 0; i < moveOnIndexInt; i++) {
			if (!isStepSkippedArray[i]) choiceArray[choiceArray.length] = "Back To: " + nameStepArray[i];
		}
		choiceArray[choiceArray.length] = "Stop Macro";
		Dialog.create("Segmentation Of " + imgTitle + " Done");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		if (channelLabelStr != "-") Dialog.addMessage(channelLabelStr, 14, textColorStr);
		Dialog.addMessage("All the steps of the segmentation of " + imgTitle + " are set up.");
		Dialog.addRadioButtonGroup("What do you want to do?", choiceArray, choiceArray.length, 1, choiceArray[0]);
		Dialog.show();
		finalChoiceStr = toLowerCase(Dialog.getRadioButton());
		print("Choice is: " + finalChoiceStr);
		return finalChoiceStr;
	}

	function getBackStepIndex(finalChoiceStr, moveOnIndexInt) {
		// Index of the step chosen in the final dialog ("back to: <name of the step>"), or -1 to move on
		for (i = 0; i < moveOnIndexInt; i++) {
			if (finalChoiceStr == "back to: " + toLowerCase(nameStepArray[i])) return i;
		}
		return -1;
	}

	function updateIStep(iStepInt, choiceStr) {
		// Update the index of the step according to the choice of the user. "skip": step skipped without dialog
		// (color correction of a dark image): the steps go on in the same direction as before.
		if (modeStr == "batch") return iStepInt + 1;
		choiceStr = toLowerCase(choiceStr);
		if (choiceStr == "skip") {
			isStepSkippedArray[iStepInt] = 1;
			if (iStepInt + stepDirectionInt < 0) return iStepInt + 1;
			return iStepInt + stepDirectionInt;
		}
		if (indexOf(choiceStr, "next step") >= 0) {
			print("Move to the next step...");
			stepDirectionInt = 1;
			return iStepInt + 1;
		}
		if (indexOf(choiceStr, "previous step") >= 0) {
			print("Move to the previous step...");
			stepDirectionInt = -1;
			if (iStepInt > 0) return iStepInt - 1;
		}
		return iStepInt;
	}

}
