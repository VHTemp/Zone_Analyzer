/**
 * @name        runInteractiveSegmentation
 * @location    Fiji/macros/za_library/core/
 * @description Interactive (setup mode) or automatic (batch mode) segmentation of a single-channel image.
 *              The segmentation is made of several steps, run in this order (only the steps given in stepsStr):
 *                brightness      -> runInteractiveBrightness
 *                sbb             -> runInteractiveSubtractBackgroundAndBlur
 *                threshold       -> runInteractiveThreshold
 *                analyzeParticle -> runInteractiveAnalyzeParticles
 *              In setup mode the user can go back and forth between the steps; the settings are saved
 *              (one row per channel) in thresholdSetting.csv. In batch mode the saved settings are applied.
 *
 * @usage       lastImgTitleStr = runMacro(coreDir + "runInteractiveSegmentation.ijm", nameChannel + "||" + settingDir + "||" + modeStr + "||" + "brightness,sbb,threshold");
 *              if (lastImgTitleStr == "stop macro" || lastImgTitleStr == "[aborted]") ...
 *
 * @param nameChannel  title of the image to segment (one channel, one slice, one frame); it is also the name
 *                     of the row in thresholdSetting.csv (name of the channel/marker)
 * @param settingDir   folder where thresholdSetting.csv is saved (e.g. za_setting/ZOI/Whole-tissue/)
 * @param modeStr      "setup" or "batch"
 * @param stepsStr     steps to run, separated by ",": brightness, sbb, threshold, analyzeParticle
 *
 * @return      title of the last processed image, "stop macro" (stopped by the user) or "[aborted]" (error in a step)
 *
 * @output      settingDir/thresholdSetting.csv (setup mode)
 */

// Plan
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
var macroNameStr = "runInteractiveSegmentation"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, modeStr, imgTitle, settingDir;
var isConversionNeeded, minBrightnessNum, maxBrightnessNum, subtBackgroundSigmaNum, subtBackgroundOptStr, blurSigmaNum;
var thresholdMethodStr, minThresholdNum, maxThresholdNum, isDarkBackground, watershedFillHoleStr;
var minSizeStr, maxSizeStr, minCircularityNum, maxCircularityNum, isEdgesExcluded, isHolesIncluded;
var imgTitleBeforeArray, imgTitleAfterArray, stepArray, nameStepArray, imgToMeasureStr, imgToCompareStr;

macro "runInteractiveSegmentation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: runInteractiveSegmentation");
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";
	runMacro(utilsDir + "setROIManagerLocation.ijm");

	//------------------------------------------------------------
	// 1.2 Arguments
	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length != 4) {
		exit("Error in runInteractiveSegmentation: 4 arguments are needed, separated by ||:\n" +
			 "- name of the channel: title of the image (one channel, one slice, one frame) = name of the marker/channel\n" +
			 "- settingDir: the folder za_setting/SOI/... or za_setting/ZOI/...\n" +
			 "- mode: either setup or batch\n" +
			 "- steps: names of the steps separated by ',' among brightness, sbb, threshold, analyzeParticle");
	}
	imgTitle = argArray[0];
	settingDir = argArray[1];
	if (!endsWith(settingDir, "/") && !endsWith(settingDir, "\\")) settingDir = settingDir + "/";
	modeStr = toLowerCase(argArray[2]);
	stepsStr = argArray[3];

	selectImage(imgTitle);
	getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
	if (channelsInt > 1 || slicesInt > 1 || framesInt > 1) exit("Error in runInteractiveSegmentation: the image should have one channel, one slice and one frame");
	if (!File.exists(settingDir)) exit("Error in runInteractiveSegmentation: setting folder does not exist\n" + settingDir);
	if (modeStr != "setup" && modeStr != "batch") exit("Error in runInteractiveSegmentation: invalid mode (only setup or batch)");

	//------------------------------------------------------------
	// 1.3 Load the settings of this channel if they exist, otherwise initialize them
	close("thresholdSetting.csv");
	runMacro(utilsDir + "ensureTable.ijm", "thresholdSetting.csv||" + settingDir);
	runMacro(utilsDir + "openTableIfExists.ijm", "thresholdSetting.csv||" + settingDir);

	isAlreadySet = 0;
	settingRowInt = getSettingRow(imgTitle);
	if (settingRowInt >= 0) {
		print("Threshold setting for " + imgTitle + " found");
		isAlreadySet = loadSetting(settingRowInt);
		if (!isAlreadySet) {
			showMessage("Zone Analyzer", "thresholdSetting.csv is corrupted (see the Log):\n" + settingDir + "thresholdSetting.csv\nYou need to delete it.");
			return "stop macro";
		}
	}
	if (!isAlreadySet) {
		if (modeStr == "batch") {
			showMessage("Zone Analyzer", "Threshold setting for " + imgTitle + " NOT found.\nYou need to set up the threshold setting first (setup mode).");
			return "stop macro";
		}
		print("Threshold setting for " + imgTitle + " NOT found: initialize the setting");
		selectImage(imgTitle);
		initializeSetting();
	}

	// RGB images are converted to 8-bit
	selectImage(imgTitle);
	if (bitDepth() == 24) {
		run("8-bit");
		isConversionNeeded = 1;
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

	function getSettingRow(nameChannel) {
		// Row of thresholdSetting.csv corresponding to the channel, or -1
		if (!isOpen("thresholdSetting.csv")) return -1;
		if (Table.size("thresholdSetting.csv") == 0) return -1;
		if (!Table.columnExists("channel", "thresholdSetting.csv")) return -1;
		for (r = 0; r < Table.size("thresholdSetting.csv"); r++) {
			if (Table.getString("channel", r, "thresholdSetting.csv") == nameChannel) return r;
		}
		return -1;
	}

	function loadSetting(rowInt) {
		// Load the settings of a row of thresholdSetting.csv. Return 1 if ok, 0 if a column is missing.
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		valueStr = getSettingValue("needConversion", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		isConversionNeeded = parseFloat(valueStr) == 1;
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
		thresholdMethodStr = getSettingValue("thresholdMethod", rowInt, "str");
		if (thresholdMethodStr == "[missing]") return 0;
		valueStr = getSettingValue("minThreshold", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		minThresholdNum = parseFloat(valueStr);
		valueStr = getSettingValue("maxThreshold", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		maxThresholdNum = parseFloat(valueStr);
		valueStr = getSettingValue("darkBackground", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		isDarkBackground = parseInt(valueStr);
		if (isNaN(isDarkBackground)) isDarkBackground = -1; // "none" in old settings = not detected yet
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
		isEdgesExcluded = parseFloat(valueStr) == 1;
		valueStr = getSettingValue("holesInclusion", rowInt, "num");
		if (valueStr == "[missing]") return 0;
		isHolesIncluded = parseFloat(valueStr) == 1;
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		return 1;
	}

	function getSettingValue(columnNameStr, rowInt, typeStr) {
		// Value of a cell of thresholdSetting.csv (see utils/getTableValue.ijm)
		return runMacro(utilsDir + "getTableValue.ijm", "thresholdSetting.csv||" + columnNameStr + "||" + rowInt + "||" + typeStr);
	}

	function initializeSetting() {
		// Default settings, used the first time a channel is set up
		print("Initialize variables");
		if (bitDepth() == 24) {
			Dialog.create("RGB Image");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("The image is in RGB format.");
			Dialog.addMessage("The image will be converted to 8-bit.");
			Dialog.show();
			run("8-bit");
			isConversionNeeded = 1;
		} else {
			isConversionNeeded = 0;
		}

		if (bitDepth() == 8) {
			maxBrightnessNum = 255;
		} else if (bitDepth() == 16) {
			maxBrightnessNum = 65535;
		} else {
			getMinAndMax(minValueNum, maxValueNum);
			maxBrightnessNum = maxValueNum;
		}
		minThresholdNum = maxBrightnessNum;
		maxThresholdNum = maxBrightnessNum;
		minBrightnessNum = 0;
		thresholdMethodStr = "Manual";
		isDarkBackground = -1; // detected at the threshold step
		blurSigmaNum = 0;
		subtBackgroundSigmaNum = 0;
		subtBackgroundOptStr = "none";
		watershedFillHoleStr = "None";
		minSizeStr = "0";
		maxSizeStr = "Infinity";
		minCircularityNum = 0.00;
		maxCircularityNum = 1.00;
		isEdgesExcluded = 0;
		isHolesIncluded = 0;
		print("Initial setting loaded...");
	}

	function saveSetting() {
		// Save the settings of the channel in thresholdSetting.csv (the row of the channel is replaced)
		print("Saving threshold setting...");
		if (!isOpen("thresholdSetting.csv")) runMacro(utilsDir + "openTableIfExists.ijm", "thresholdSetting.csv||" + settingDir);
		rowInt = getSettingRow(imgTitle);
		if (rowInt < 0) {
			rowInt = Table.size("thresholdSetting.csv");
		} else {
			print("Reset setting for " + imgTitle);
		}
		selectWindow("thresholdSetting.csv");
		Table.set("channel", rowInt, imgTitle);
		Table.set("needConversion", rowInt, isConversionNeeded);
		Table.set("minBrightness", rowInt, minBrightnessNum);
		Table.set("maxBrightness", rowInt, maxBrightnessNum);
		Table.set("subtBackgroundSigma", rowInt, subtBackgroundSigmaNum);
		Table.set("subtBackgroundOptStr", rowInt, subtBackgroundOptStr);
		Table.set("blurSigma", rowInt, blurSigmaNum);
		Table.set("thresholdMethod", rowInt, thresholdMethodStr);
		Table.set("minThreshold", rowInt, minThresholdNum);
		Table.set("maxThreshold", rowInt, maxThresholdNum);
		Table.set("darkBackground", rowInt, isDarkBackground);
		Table.set("watershedFillHole", rowInt, watershedFillHoleStr);
		Table.set("minSize", rowInt, minSizeStr);
		Table.set("maxSize", rowInt, maxSizeStr);
		Table.set("minCircularity", rowInt, minCircularityNum);
		Table.set("maxCircularity", rowInt, maxCircularityNum);
		Table.set("edgesExclusion", rowInt, isEdgesExcluded);
		Table.set("holesInclusion", rowInt, isHolesIncluded);
		Table.update;
		Table.save(settingDir + "thresholdSetting.csv");
		print("Threshold setting saved in " + settingDir);
		print("Configuration done for " + imgTitle);
	}

	//------------------------------------------------------------
	// 3.2 Segmentation steps

	function doSegmentation() {
		// Run the steps of the segmentation. Return the title of the last image, "stop macro" or "[aborted]".
		close("Mask");
		close("*_initial");
		close("*_brightness");
		close("*_sbb");
		close("*_threshold");
		close("*_analyzeParticle");
		roiManager("reset");
		selectImage(imgTitle);
		resetMinAndMax;
		resetThreshold;

		if (modeStr == "setup") {
			runMacro(utilsDir + "getOrCreateImgDuplicate.ijm", imgTitle + "||" + imgTitle + "_initial");
			runMacro(utilsDir + "setMultipleImagesLocation.ijm");
			selectImage(imgTitle + "_initial");
		}

		if (modeStr == "batch") setBatchMode(true);
		iStepInt = 0;
		while (true) {
			stepStr = stepArray[iStepInt];
			if (stepStr == "moveOn") {
				print("Leave the segmentation loop");
				break;
			}
			possibleActionStr = getPossibleAction(iStepInt);
			imgTitleBeforeStr = imgTitleBeforeArray[iStepInt];
			imgTitleAfterStr = imgTitleAfterArray[iStepInt];
			choiceStr = "next step";

			// STEP 1: Enhance contrast / Brightness
			if (stepStr == "brightness") {
				retStr = runMacro(coreDir + "runInteractiveBrightness.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
								  minBrightnessNum + "||" + maxBrightnessNum + "||" + possibleActionStr);
				if (isStopRequested(retStr)) return retStr;
				if (modeStr == "setup") {
					retArray = split(retStr, "(\\|\\|)");
					choiceStr = retArray[0];
					minBrightnessNum = parseFloat(retArray[1]);
					maxBrightnessNum = parseFloat(retArray[2]);
				}
			}

			// STEP 2: Subtract the background and/or blur the image
			if (stepStr == "sbb") {
				retStr = runMacro(coreDir + "runInteractiveSubtractBackgroundAndBlur.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
								  subtBackgroundSigmaNum + "||" + subtBackgroundOptStr + "||" + blurSigmaNum + "||" + possibleActionStr);
				if (isStopRequested(retStr)) return retStr;
				if (modeStr == "setup") {
					retArray = split(retStr, "(\\|\\|)");
					choiceStr = retArray[0];
					subtBackgroundSigmaNum = parseFloat(retArray[1]);
					subtBackgroundOptStr = retArray[2];
					blurSigmaNum = parseFloat(retArray[3]);
				}
			}

			// STEP 3: Threshold
			if (stepStr == "threshold") {
				retStr = runMacro(coreDir + "runInteractiveThreshold.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
								  isDarkBackground + "||" + thresholdMethodStr + "||" + minThresholdNum + "||" + maxThresholdNum + "||" +
								  watershedFillHoleStr + "||" + imgToCompareStr + "||" + possibleActionStr);
				if (isStopRequested(retStr)) return retStr;
				if (modeStr == "setup") {
					retArray = split(retStr, "(\\|\\|)");
					choiceStr = retArray[0];
					thresholdMethodStr = retArray[1];
					minThresholdNum = parseFloat(retArray[2]);
					maxThresholdNum = parseFloat(retArray[3]);
					isDarkBackground = parseInt(retArray[4]);
					watershedFillHoleStr = retArray[5];
				}
			}

			// STEP 4: Analyze Particles
			if (stepStr == "analyzeParticle") {
				retStr = runMacro(coreDir + "runInteractiveAnalyzeParticles.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
								  minSizeStr + "||" + maxSizeStr + "||" + minCircularityNum + "||" + maxCircularityNum + "||" +
								  isEdgesExcluded + "||" + isHolesIncluded + "||" + imgToMeasureStr + "||" + imgToCompareStr + "||" +
								  possibleActionStr);
				if (isStopRequested(retStr)) return retStr;
				if (modeStr == "setup") {
					retArray = split(retStr, "(\\|\\|)");
					choiceStr = retArray[0];
					minSizeStr = retArray[1];
					maxSizeStr = retArray[2];
					minCircularityNum = parseFloat(retArray[3]);
					maxCircularityNum = parseFloat(retArray[4]);
					isEdgesExcluded = parseFloat(retArray[5]) == 1;
					isHolesIncluded = parseFloat(retArray[6]) == 1;
				}
			}

			iStepInt = updateIStep(iStepInt, choiceStr);
		}

		// Save the settings
		if (modeStr == "setup") saveSetting();
		if (modeStr == "batch") setBatchMode(false);

		lastImgTitleStr = imgTitleAfterArray[iStepInt];
		return lastImgTitleStr;
	}

	function isStopRequested(retStr) {
		// 1 if a step was stopped by the user or aborted
		if (retStr == "stop macro" || retStr == "[aborted]") {
			print("runInteractiveSegmentation: stopped (" + retStr + ")");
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

		inputStepArray = split(replace(stepsStr, "analyseParticle", "analyzeParticle"), ",");
		allStepArray = newArray("brightness", "sbb", "threshold", "analyzeParticle");
		allStepNameArray = newArray("Set Up Brightness", "Set Up Subtract Background And Blur", "Set Up Threshold", "Set Up Analyze Particles");

		stepArray = newArray();
		nameStepArray = newArray();
		imgTitleBeforeArray = newArray();
		imgTitleAfterArray = newArray();
		nStepInt = 0;
		isSbbPresent = 0;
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
					if (allStepArray[a] == "sbb") isSbbPresent = 1;
					if (allStepArray[a] == "brightness") isBrightnessPresent = 1;
					nStepInt++;
					break;
				}
			}
		}
		if (nStepInt == 0) exit("Error in runInteractiveSegmentation: no valid step in " + stepsStr);

		// Last action: leave the loop. The last image is the image after the last step.
		stepArray[nStepInt] = "moveOn";
		nameStepArray[nStepInt] = "Move On To The Next Step Of The Setup Process";
		imgTitleBeforeArray[nStepInt] = "";
		imgTitleAfterArray[nStepInt] = imgTitleAfterArray[nStepInt - 1];

		if (isSbbPresent) imgToMeasureStr = imgTitle + "_sbb";
		else if (isBrightnessPresent) imgToMeasureStr = imgTitle + "_brightness";
		else imgToMeasureStr = imgTitle + "_initial";

		if (isBrightnessPresent) imgToCompareStr = imgTitle + "_brightness";
		else imgToCompareStr = imgTitle + "_initial";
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
		// Actions proposed to the user at a step: "Next Step: <name of the next step>" (+ "Previous Step: <name>")
		if (modeStr != "setup") return "next step";
		actionStr = "Next Step: " + nameStepArray[iStepInt + 1];
		if (iStepInt > 0) actionStr = actionStr + "," + "Previous Step: " + nameStepArray[iStepInt - 1];
		return actionStr;
	}

	function updateIStep(iStepInt, choiceStr) {
		// Update the index of the step according to the choice of the user
		if (modeStr == "batch") return iStepInt + 1;
		choiceStr = toLowerCase(choiceStr);
		if (indexOf(choiceStr, "next step") >= 0) {
			print("Move to the next step...");
			return iStepInt + 1;
		}
		if (indexOf(choiceStr, "previous step") >= 0) {
			print("Move to the previous step...");
			if (iStepInt > 0) return iStepInt - 1;
		}
		return iStepInt;
	}
}
