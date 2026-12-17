/**
 * @name        runInteractiveWekaPreprocessing
 * @location    Fiji/macros/za_library/core/
 * @description Preparation of an image before Trainable Weka Segmentation (training and segmentation), after
 *              prepareWekaImage. The same steps as the interactive segmentations are run, according to the type of image:
 *                grayscale (one channel): brightness -> sbb
 *                rgb (RGB image):         colorBalance -> brightness -> sbb
 *                composite (2 or 3 channels merged by prepareWekaImage):
 *                                         channelBrightness -> colorBalance -> sbb
 *              Steps:
 *                channelBrightness -> display range of each channel (this macro), then conversion of the composite
 *                                     image to RGB (Flatten): the same ranges are used for all the images
 *                colorBalance      -> runInteractiveColorBalance (skipped without dialog if the background is dark)
 *                brightness        -> runInteractiveBrightness
 *                sbb               -> runInteractiveSubtractBackgroundAndBlur
 *              The model is trained and applied on images prepared in the same way:
 *                - setup mode (first image of the training of a new model): the user defines the settings, step after
 *                  step (Next/Previous step); they are saved in preprocessingSetting.csv of the model folder
 *                - batch mode (next images of the training, Weka segmentation): the saved settings are applied
 *              Batch mode of ImageJ is not used: the composite image is converted to RGB in a new image (Flatten).
 *              Display: a grayscale image is displayed in gray; the channels of a composite image are displayed in gray
 *              while their display range is set (channel slider), then the conversion to RGB gives them their colors.
 *              The first line of each dialog names the channel(s) (channelLabelStr).
 *
 * @usage       imgTitle = runMacro(coreDir + "runInteractiveWekaPreprocessing.ijm", imgTitle + "||" + modelDir + "||" + modeStr + "||" +
 *                                  imageTypeStr + "||" + channelNamesStr + "||" + channelLabelStr + "||" + textColorStr);
 *              if (imgTitle == "stop macro" || imgTitle == "[aborted]") ...
 *
 * @param imgTitle         title of the image prepared by prepareWekaImage
 * @param modelDir         folder of the Weka model (preprocessingSetting.csv)
 * @param modeStr          "setup" or "batch"
 * @param imageTypeStr     "grayscale", "rgb" or "composite"
 * @param channelNamesStr  names of the channels of the composite image, separated by "," ("-" otherwise)
 * @param channelLabelStr  (optional) first line of the dialogs, e.g. "Channel: DAPI" ("-": none)
 * @param textColorStr     (optional) color of this line (see utils/getChannelTextColor; default: black)
 *
 * @return      title of the prepared image (same title as the input image; the other images of the steps are closed),
 *              "stop macro" (stopped by the user) or "[aborted]" (error in a step)
 *
 * @output      modelDir/preprocessingSetting.csv (setup mode)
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
//    3.3 Display range of the channels

//------------------------------------------------------------
// 1.1 Global variables
var macroNameStr = "runInteractiveWekaPreprocessing"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, imgTitle, modelDir, modeStr, imageTypeStr, channelNameArray;
var tableNameStr = "preprocessingSetting.csv";
var channelMinArray, channelMaxArray;
var isColorBalanced, colorBalanceSigmaNum, colorBalanceMethodStr, colorBalanceShrinkNum;
var minBrightnessNum, maxBrightnessNum, subtBackgroundSigmaNum, subtBackgroundOptStr, blurSigmaNum;
var stepArray, nameStepArray, imgTitleBeforeArray, imgTitleAfterArray, isStepSkippedArray, stepDirectionInt;
var channelLabelStr, textColorStr; // first line of the dialogs (name of the channel(s)) and its color

macro "runInteractiveWekaPreprocessing" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: runInteractiveWekaPreprocessing");
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	//------------------------------------------------------------
	// 1.2 Arguments
	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 5) {
		exit("Error in runInteractiveWekaPreprocessing: 5 arguments are needed (and 2 optional), separated by ||:\n" +
			 "- title of the image prepared by prepareWekaImage\n" +
			 "- modelDir: folder of the Weka model\n" +
			 "- mode: either setup or batch\n" +
			 "- type of image: grayscale, rgb or composite\n" +
			 "- names of the channels of the composite image, separated by ',' ('-' otherwise)");
	}
	imgTitle = argArray[0];
	modelDir = argArray[1];
	if (!endsWith(modelDir, "/") && !endsWith(modelDir, "\\")) modelDir = modelDir + "/";
	modeStr = toLowerCase(argArray[2]);
	imageTypeStr = toLowerCase(argArray[3]);
	channelNameArray = split(argArray[4], ",");
	channelLabelStr = "-";
	textColorStr = "black";
	if (argArray.length > 6) {
		channelLabelStr = argArray[5];
		textColorStr = argArray[6];
	}

	if (!isOpen(imgTitle)) exit("Error in runInteractiveWekaPreprocessing: image not found: " + imgTitle);
	if (modeStr != "setup" && modeStr != "batch") exit("Error in runInteractiveWekaPreprocessing: invalid mode (only setup or batch)");
	if (imageTypeStr != "grayscale" && imageTypeStr != "rgb" && imageTypeStr != "composite") {
		exit("Error in runInteractiveWekaPreprocessing: invalid type of image (only grayscale, rgb or composite)");
	}
	selectImage(imgTitle);
	getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
	if (imageTypeStr == "rgb" && bitDepth() != 24) exit("Error in runInteractiveWekaPreprocessing: the image should be an RGB image");
	if (imageTypeStr == "grayscale" && (bitDepth() == 24 || channelsInt > 1)) exit("Error in runInteractiveWekaPreprocessing: the image should have one channel");
	if (imageTypeStr == "composite" && channelsInt != channelNameArray.length) {
		exit("Error in runInteractiveWekaPreprocessing: the composite image should have " + channelNameArray.length + " channels");
	}

	//------------------------------------------------------------
	// 1.3 Load the settings of the model if they exist, otherwise initialize them
	isAlreadySet = loadSetting();
	if (!isAlreadySet) {
		if (modeStr == "batch") {
			showMessage("Zone Analyzer", "The preparation settings of the images were not found:\n" + modelDir + tableNameStr);
			return "stop macro";
		}
		print("Preparation settings NOT found: initialize the settings");
		initializeSetting();
	}

	//===========================================================//
	// 2. Main code
	// A grayscale image is displayed in gray (display only: the pixel values do not change)
	if (imageTypeStr == "grayscale") {
		selectImage(imgTitle);
		run("Grays");
	}
	setSegmentationStep();
	retStr = doPreprocessing();
	return retStr;

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Settings

	function loadSetting() {
		// Load preprocessingSetting.csv (one row). Return 1 if the settings exist, 0 otherwise.
		// The missing columns take their default value.
		if (!File.exists(modelDir + tableNameStr)) return 0;
		close(tableNameStr);
		Table.open(modelDir + tableNameStr);
		if (Table.size(tableNameStr) == 0) {
			close(tableNameStr);
			return 0;
		}
		initializeSetting();
		valueStr = getStrSetting("channelMin", "");
		if (valueStr != "") channelMinArray = split(valueStr, "|");
		valueStr = getStrSetting("channelMax", "");
		if (valueStr != "") channelMaxArray = split(valueStr, "|");
		isColorBalanced = 0;
		if (getNumSetting("colorBalance", 1) == 1) isColorBalanced = 1;
		colorBalanceSigmaNum = getNumSetting("colorBalanceSigma", 10);
		colorBalanceMethodStr = getStrSetting("colorBalanceMethod", "Huang");
		colorBalanceShrinkNum = getNumSetting("colorBalanceShrink", 5);
		minBrightnessNum = getNumSetting("minBrightness", minBrightnessNum);
		maxBrightnessNum = getNumSetting("maxBrightness", maxBrightnessNum);
		subtBackgroundSigmaNum = getNumSetting("subtBackgroundSigma", 0);
		subtBackgroundOptStr = getStrSetting("subtBackgroundOptStr", "none");
		blurSigmaNum = getNumSetting("blurSigma", 0);
		close(tableNameStr);
		print("Preparation settings loaded from " + modelDir + tableNameStr);
		return 1;
	}

	function getStrSetting(columnNameStr, defaultStr) {
		// Text of the first row of preprocessingSetting.csv, or defaultStr if the column is missing or the cell is empty
		if (!Table.columnExists(columnNameStr, tableNameStr)) return defaultStr;
		valueStr = String.trim(Table.getString(columnNameStr, 0, tableNameStr));
		if (valueStr == "" || valueStr == "NaN") return defaultStr;
		return valueStr;
	}

	function getNumSetting(columnNameStr, defaultNum) {
		// Number of the first row of preprocessingSetting.csv, or defaultNum if the column is missing or not a number
		if (!Table.columnExists(columnNameStr, tableNameStr)) return defaultNum;
		// Table.get first: Table.getString writes a number read from a .csv file with 3 decimals only
		valueNum = Table.get(columnNameStr, 0, tableNameStr);
		if (isNaN(valueNum)) valueNum = parseFloat(Table.getString(columnNameStr, 0, tableNameStr));
		if (isNaN(valueNum)) return defaultNum;
		return valueNum;
	}

	function initializeSetting() {
		// Default settings. Display range of the channels: automatic range of the image (Enhance Contrast, 0.35%
		// saturated pixels; only the display changes, not the pixel values).
		channelMinArray = newArray(channelNameArray.length);
		channelMaxArray = newArray(channelNameArray.length);
		if (imageTypeStr == "composite") {
			selectImage(imgTitle);
			for (c = 0; c < channelNameArray.length; c++) {
				Stack.setChannel(c + 1);
				resetMinAndMax();
				run("Enhance Contrast", "saturated=0.35");
				getMinAndMax(minNum, maxNum);
				channelMinArray[c] = minNum;
				channelMaxArray[c] = maxNum;
			}
		}
		isColorBalanced = 1;
		colorBalanceSigmaNum = 10;
		colorBalanceMethodStr = "Huang";
		colorBalanceShrinkNum = 5;
		minBrightnessNum = 0;
		maxBrightnessNum = 255;
		if (imageTypeStr == "grayscale") {
			selectImage(imgTitle);
			if (bitDepth() == 16) maxBrightnessNum = 65535;
			if (bitDepth() == 32) {
				getMinAndMax(minNum, maxNum);
				minBrightnessNum = minNum;
				maxBrightnessNum = maxNum;
			}
		}
		subtBackgroundSigmaNum = 0;
		subtBackgroundOptStr = "none";
		blurSigmaNum = 0;
	}

	function saveSetting() {
		// Save the settings in preprocessingSetting.csv (one row)
		close(tableNameStr);
		Table.create(tableNameStr);
		Table.set("imageType", 0, imageTypeStr, tableNameStr);
		Table.set("channels", 0, String.join(channelNameArray, "|"), tableNameStr);
		Table.set("channelMin", 0, String.join(channelMinArray, "|"), tableNameStr);
		Table.set("channelMax", 0, String.join(channelMaxArray, "|"), tableNameStr);
		Table.set("colorBalance", 0, isColorBalanced, tableNameStr);
		Table.set("colorBalanceSigma", 0, colorBalanceSigmaNum, tableNameStr);
		Table.set("colorBalanceMethod", 0, colorBalanceMethodStr, tableNameStr);
		Table.set("colorBalanceShrink", 0, colorBalanceShrinkNum, tableNameStr);
		Table.set("minBrightness", 0, minBrightnessNum, tableNameStr);
		Table.set("maxBrightness", 0, maxBrightnessNum, tableNameStr);
		Table.set("subtBackgroundSigma", 0, subtBackgroundSigmaNum, tableNameStr);
		Table.set("subtBackgroundOptStr", 0, subtBackgroundOptStr, tableNameStr);
		Table.set("blurSigma", 0, blurSigmaNum, tableNameStr);
		Table.update(tableNameStr);
		Table.save(modelDir + tableNameStr, tableNameStr);
		close(tableNameStr);
		print("Preparation settings saved in " + modelDir + tableNameStr);
	}

	//------------------------------------------------------------
	// 3.2 Segmentation steps

	function setSegmentationStep() {
		// Steps according to the type of image, and titles of the images before/after each step
		if (imageTypeStr == "grayscale") {
			stepArray = newArray("brightness", "sbb", "moveOn");
			nameStepArray = newArray("Set Up Brightness", "Set Up Subtract Background And Blur", "Start Weka");
		} else if (imageTypeStr == "rgb") {
			stepArray = newArray("colorBalance", "brightness", "sbb", "moveOn");
			nameStepArray = newArray("Set Up Color Correction", "Set Up Brightness", "Set Up Subtract Background And Blur", "Start Weka");
		} else {
			stepArray = newArray("channelBrightness", "colorBalance", "sbb", "moveOn");
			nameStepArray = newArray("Set Up The Channels", "Set Up Color Correction", "Set Up Subtract Background And Blur", "Start Weka");
		}
		imgTitleBeforeArray = newArray(stepArray.length);
		imgTitleAfterArray = newArray(stepArray.length);
		isStepSkippedArray = newArray(stepArray.length);
		stepDirectionInt = 1;
		for (i = 0; i < stepArray.length - 1; i++) {
			if (modeStr == "setup") {
				if (i == 0) imgTitleBeforeArray[i] = imgTitle + "_initial";
				else imgTitleBeforeArray[i] = imgTitle + "_" + stepArray[i - 1];
				imgTitleAfterArray[i] = imgTitle + "_" + stepArray[i];
			} else {
				imgTitleBeforeArray[i] = imgTitle;
				imgTitleAfterArray[i] = imgTitle;
			}
		}
		imgTitleAfterArray[stepArray.length - 1] = imgTitleAfterArray[stepArray.length - 2];
		print("Preparation of the image (" + imageTypeStr + "): ");
		Array.print(stepArray);
	}

	function doPreprocessing() {
		// Run the steps. Return the title of the prepared image, "stop macro" or "[aborted]".
		if (modeStr == "setup") {
			closeStepImages();
			selectImage(imgTitle);
			run("Select None");
			// "duplicate": all the channels of a composite image
			run("Duplicate...", "title=[" + imgTitle + "_initial] duplicate");
			runMacro(utilsDir + "setMultipleImagesLocation.ijm");
		}

		iStepInt = 0;
		while (true) {
			stepStr = stepArray[iStepInt];
			if (stepStr == "moveOn") break;
			possibleActionStr = getPossibleAction(iStepInt);
			imgTitleBeforeStr = imgTitleBeforeArray[iStepInt];
			imgTitleAfterStr = imgTitleAfterArray[iStepInt];
			choiceStr = "next step";

			// Display range of each channel, then conversion to RGB
			if (stepStr == "channelBrightness") {
				if (modeStr == "setup") {
					choiceStr = doChannelBrightnessSetup(imgTitleBeforeStr, imgTitleAfterStr, possibleActionStr);
					if (choiceStr == "stop macro") return "stop macro";
				} else {
					doChannelBrightness(imgTitle);
				}
			}

			// Color correction (white balance on the background; skipped if the background is dark)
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

			// Brightness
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

			// Subtract the background and/or blur the image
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

			iStepInt = updateIStep(iStepInt, choiceStr);
		}

		// Setup mode: the settings are saved, the last image replaces the input image (same title)
		if (modeStr == "setup") {
			saveSetting();
			lastTitleStr = imgTitleAfterArray[stepArray.length - 1];
			close(imgTitle);
			selectImage(lastTitleStr);
			rename(imgTitle);
			closeStepImages();
		}
		selectImage(imgTitle);
		return imgTitle;
	}

	function closeStepImages() {
		// Close the images of the steps (by their title: a pattern like "*_sbb" could close other images)
		close(imgTitle + "_initial");
		close(imgTitle + "_channels");
		for (i = 0; i < stepArray.length - 1; i++) {
			close(imgTitle + "_" + stepArray[i]);
		}
	}

	function isStopRequested(retStr) {
		// 1 if a step was stopped by the user or aborted
		if (retStr == "stop macro" || retStr == "[aborted]") {
			print("runInteractiveWekaPreprocessing: stopped (" + retStr + ")");
			return 1;
		}
		return 0;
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

	//------------------------------------------------------------
	// 3.3 Display range of the channels

	function doChannelBrightnessSetup(beforeTitleStr, afterTitleStr, possibleActionStr) {
		// The user sets the display range of each channel of the composite image in the B&C window. The image is then
		// converted to RGB (afterTitleStr). Return the choice (lower case) or "stop macro".
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Display range of the channels");
		channelsTitleStr = imgTitle + "_channels";
		close(afterTitleStr);
		close(channelsTitleStr);
		selectImage(beforeTitleStr);
		run("Select None");
		run("Duplicate...", "title=[" + channelsTitleStr + "] duplicate");
		setChannelRanges(channelsTitleStr);
		// The channels are displayed in gray, one at a time (channel slider), with their name; the conversion to RGB
		// (doChannelBrightness) gives them their colors
		selectImage(channelsTitleStr);
		for (c = 0; c < channelNameArray.length; c++) {
			Stack.setChannel(c + 1);
			setMetadata("Label", channelNameArray[c]);
		}
		Stack.setChannel(1);
		Stack.setDisplayMode("grayscale");
		runMacro(utilsDir + "setMultipleImagesLocation.ijm");
		runMacro(utilsDir + "setBCLocation.ijm");
		selectImage(channelsTitleStr);

		actionArray = split(possibleActionStr, ",");
		actionArray[actionArray.length] = "Stop Macro";
		Dialog.createNonBlocking("Channels Step");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		if (channelLabelStr != "-") Dialog.addMessage(channelLabelStr, 14, textColorStr);
		Dialog.addMessage("The channels " + String.join(channelNameArray, ", ") + " are merged into one RGB image (image " + channelsTitleStr + ").");
		Dialog.addMessage("In the B&C window, set the min and the max of each channel\n" +
						  "(move the channel slider of the image to change the channel; the channels are shown in gray,\n" +
						  "they get their colors when they are merged).");
		Dialog.addMessage("The same display ranges are used to convert all the images to RGB (training and segmentation).");
		Dialog.addMessage("Note: do not click on 'Apply'.");
		Dialog.addRadioButtonGroup("What do you want to do?", actionArray, actionArray.length, 1, actionArray[0]);
		Dialog.show();
		choiceStr = toLowerCase(Dialog.getRadioButton());
		print("Choice is: " + choiceStr);
		if (choiceStr == "stop macro") return "stop macro";

		// Display range chosen for each channel
		selectImage(channelsTitleStr);
		for (c = 0; c < channelNameArray.length; c++) {
			Stack.setChannel(c + 1);
			getMinAndMax(minNum, maxNum);
			channelMinArray[c] = minNum;
			channelMaxArray[c] = maxNum;
			print(channelNameArray[c] + ": display range " + minNum + " - " + maxNum);
		}
		doChannelBrightness(channelsTitleStr);
		selectImage(channelsTitleStr);
		rename(afterTitleStr);
		return choiceStr;
	}

	function setChannelRanges(titleStr) {
		// Set the saved display range of each channel of the composite image titleStr
		selectImage(titleStr);
		for (c = 0; c < channelNameArray.length; c++) {
			Stack.setChannel(c + 1);
			minNum = parseFloat(channelMinArray[c]);
			maxNum = parseFloat(channelMaxArray[c]);
			if (!isNaN(minNum) && !isNaN(maxNum) && maxNum > minNum) setMinAndMax(minNum, maxNum);
		}
		Stack.setChannel(1);
	}

	function doChannelBrightness(titleStr) {
		// Convert the composite image titleStr to RGB with the display range of each channel. The RGB image replaces
		// the composite image (same title).
		setChannelRanges(titleStr);
		selectImage(titleStr);
		Stack.setDisplayMode("composite");
		run("Flatten");
		flatTitleStr = getTitle();
		close(titleStr);
		selectImage(flatTitleStr);
		rename(titleStr);
	}
}
