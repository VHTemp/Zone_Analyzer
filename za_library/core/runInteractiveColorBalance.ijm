/**
 * @name        runInteractiveColorBalance
 * @location    Fiji/macros/za_library/core/
 * @description Color correction step of runInteractiveRGBSegmentation (white balance of an RGB image).
 *              The background (bright area without tissue) is detected automatically and used as a gray reference:
 *              each channel is multiplied by a gain so that the median of the background becomes the same in the
 *              3 channels (neutral gray). Detection of the background, on an 8-bit copy of the image:
 *              Gaussian blur, automatic threshold (bright pixels), selection shrunk away from the tissue.
 *                - setup mode: the user chooses whether the colors are corrected and the settings of the detection;
 *                  the corrected image is shown with the background outlined in yellow
 *                - batch mode: the saved settings are applied on the image
 *              The colors are not corrected if no background is found (or less than 2% of the image), or if the
 *              background found is too colored (gain > 1.5: probably tissue, when the image has no background).
 *              Dark background (e.g. fluorescence, median of the image < 80 in 8-bit): the correction (made for a
 *              light background) is not used. In setup mode, the step is then skipped without dialog: "skip" is
 *              returned and the caller moves on in the same direction (next or previous step).
 *
 * @usage       retStr = runMacro(coreDir + "runInteractiveColorBalance.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
 *                                isColorBalanced + "||" + colorBalanceSigmaNum + "||" + colorBalanceMethodStr + "||" +
 *                                colorBalanceShrinkNum + "||" + possibleActionStr +
 *                                "||" + channelLabelStr + "||" + textColorStr);
 *
 * @param modeStr                "setup" or "batch"
 * @param imgTitleBeforeStr      title of the input image (RGB)
 * @param imgTitleAfterStr       title of the image created (setup mode)
 * @param isColorBalanced        1 = the colors are corrected, 0 = no correction
 * @param colorBalanceSigmaNum   sigma of the Gaussian blur used to detect the background (pixels, 0 = no blur)
 * @param colorBalanceMethodStr  automatic threshold method used to detect the background (e.g. Huang)
 * @param colorBalanceShrinkNum  the background is shrunk by this distance (pixels) to stay away from the tissue
 * @param possibleActionStr      actions proposed to the user, separated by "," ("Next Step: ...,Previous Step: ...")
 * @param channelLabelStr    (optional) first line of the dialogs: name of the channel/marker (e.g. "Channel: DAPI";
 *                           "-": none)
 * @param textColorStr       (optional) color of this line (e.g. "#0000FF", see utils/getChannelTextColor; default: black)
 *
 * @return      setup mode: choice || isColorBalanced || colorBalanceSigmaNum || colorBalanceMethodStr || colorBalanceShrinkNum,
 *              or "stop macro". The choice is "skip" (and isColorBalanced 0) if the image has a dark background.
 *              batch mode: nothing
 *
 * @output      nothing (images are modified)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Setup mode
//    2.2 Batch mode
// 3. Functions

var macroNameStr = "runInteractiveColorBalance"; // name of the macro: shows in the Debug window where the code stopped
var channelLabelStr, textColorStr; // first line of the dialogs: name of the channel/marker, and its color
var isColorBalanced, colorBalanceSigmaNum, colorBalanceMethodStr, colorBalanceShrinkNum;
var minBackgroundPercentNum = 2; // below this percentage of the image, the background is not used
var maxGainNum = 1.5; // above this gain, the "background" found is too colored: it is probably tissue (no correction)
var maxDarkMedianNum = 80; // median of the 8-bit image below this value: dark background (no correction)

macro "runInteractiveColorBalance" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: runInteractiveColorBalance");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 8) exit("runInteractiveColorBalance: 8 arguments expected");
	modeStr = toLowerCase(argArray[0]);
	imgTitleBeforeStr = argArray[1];
	imgTitleAfterStr = argArray[2];
	isColorBalanced = 0;
	if (parseInt(argArray[3]) == 1) isColorBalanced = 1;
	colorBalanceSigmaNum = parseFloat(argArray[4]);
	if (isNaN(colorBalanceSigmaNum)) colorBalanceSigmaNum = 10;
	colorBalanceMethodStr = String.trim(argArray[5]);
	colorBalanceShrinkNum = parseFloat(argArray[6]);
	if (isNaN(colorBalanceShrinkNum)) colorBalanceShrinkNum = 5;
	possibleActionArray = split(argArray[7], ",");
	channelLabelStr = "-";
	textColorStr = "black";
	if (argArray.length > 9) {
		channelLabelStr = argArray[8];
		textColorStr = argArray[9];
	}

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Setup mode
	if (modeStr == "setup") {
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Color correction");

		// Dark background: the correction is made for a light background (brightfield): the step is skipped
		if (isDarkImage(imgTitleBeforeStr)) {
			print("Dark background detected: the color correction is skipped");
			close(imgTitleAfterStr);
			selectImage(imgTitleBeforeStr);
			run("Select None");
			run("Duplicate...", "title=[" + imgTitleAfterStr + "]");
			retStr = "skip||0||" + colorBalanceSigmaNum + "||" + colorBalanceMethodStr + "||" + colorBalanceShrinkNum;
			return retStr;
		}

		thresholdMethodArray = getList("threshold.methods");
		if (!isInArray(colorBalanceMethodStr, thresholdMethodArray)) colorBalanceMethodStr = "Huang";

		// "Update The Preview" shows the result of the settings; the other actions leave the step
		actionArray = newArray("Update The Preview");
		for (a = 0; a < possibleActionArray.length; a++) {
			actionArray[actionArray.length] = possibleActionArray[a];
		}
		actionArray[actionArray.length] = "Stop Macro";

		while (true) {
			// Preview: the corrected image, with the background outlined in yellow
			close(imgTitleAfterStr);
			selectImage(imgTitleBeforeStr);
			run("Select None");
			run("Duplicate...", "title=[" + imgTitleAfterStr + "]");
			resultStr = "The colors are not corrected.";
			if (isColorBalanced) resultStr = doColorBalance(imgTitleAfterStr, 1);
			runMacro(utilsDir + "setMultipleImagesLocation.ijm");
			runMacro(utilsDir + "setTwoImagesLocation.ijm", imgTitleBeforeStr + "||" + imgTitleAfterStr);
			selectImage(imgTitleAfterStr);

			Dialog.createNonBlocking("Color Correction Step");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			if (channelLabelStr != "-") Dialog.addMessage(channelLabelStr, 14, textColorStr);
			Dialog.addMessage("Color correction (white balance) of the RGB image.");
			Dialog.addMessage("The background (bright area without tissue) is detected automatically and used as a gray reference:\n" +
							  "each channel is multiplied by a gain so that the background becomes neutral gray.");
			Dialog.addMessage("Detection of the background: 8-bit copy, Gaussian blur, automatic threshold (bright pixels),\n" +
							  "then the background is shrunk to stay away from the edges of the tissue.");
			Dialog.addMessage("----------------------------------------------------------------");
			Dialog.addMessage("Preview (" + imgTitleAfterStr + ", background outlined in yellow):\n" + resultStr);
			Dialog.addMessage("----------------------------------------------------------------");
			Dialog.addCheckbox("Correct the colors", isColorBalanced);
			Dialog.addNumber("Gaussian blur - sigma (pixels, 0 = none):", colorBalanceSigmaNum);
			Dialog.addChoice("Threshold method:", thresholdMethodArray, colorBalanceMethodStr);
			Dialog.addNumber("Shrink the background (pixels):", colorBalanceShrinkNum);
			Dialog.addMessage("");
			Dialog.addRadioButtonGroup("What do you want to do?", actionArray, actionArray.length, 1, actionArray[0]);
			Dialog.show();

			isColorBalanced = Dialog.getCheckbox();
			colorBalanceSigmaNum = Dialog.getNumber();
			colorBalanceShrinkNum = Dialog.getNumber();
			colorBalanceMethodStr = Dialog.getChoice();
			choiceStr = toLowerCase(Dialog.getRadioButton());
			print("Correct the colors: " + isColorBalanced);
			print("Gaussian blur - sigma: " + colorBalanceSigmaNum);
			print("Threshold method: " + colorBalanceMethodStr);
			print("Shrink the background: " + colorBalanceShrinkNum);
			print("Choice is: " + choiceStr);

			if (choiceStr == "update the preview") continue;
			if (choiceStr == "stop macro") return "stop macro";

			if (indexOf(choiceStr, "next step") >= 0) {
				// Process the image with the last settings (without the outline of the background)
				close(imgTitleAfterStr);
				selectImage(imgTitleBeforeStr);
				run("Select None");
				run("Duplicate...", "title=[" + imgTitleAfterStr + "]");
				if (isColorBalanced) {
					resultStr = doColorBalance(imgTitleAfterStr, 0);
					print(resultStr);
				}
			} else if (indexOf(choiceStr, "previous step") >= 0) {
				print("Go to the previous step");
			} else {
				exit("runInteractiveColorBalance: this choice does not exist: " + choiceStr);
			}
			retStr = choiceStr + "||" + isColorBalanced + "||" + colorBalanceSigmaNum + "||" + colorBalanceMethodStr + "||" + colorBalanceShrinkNum;
			return retStr;
		}
	}

	//------------------------------------------------------------
	// 2.2 Batch mode
	if (modeStr == "batch") {
		print("Step: Color correction...");
		if (isColorBalanced) {
			resultStr = doColorBalance(imgTitleAfterStr, 0);
			print(resultStr);
		} else {
			print("The colors are not corrected");
		}
	}

	//===========================================================//
	// 3. Functions

	function doColorBalance(targetTitle, isOverlayShown) {
		// White balance of the RGB image targetTitle (modified in place). The background is detected on an 8-bit copy
		// and used as a gray reference: each channel is multiplied by (highest median / median of the channel).
		// isOverlayShown = 1: the background is outlined in yellow (overlay). Return a summary of the correction.
		selectImage(targetTitle);
		run("Select None");
		imageAreaNum = getWidth() * getHeight();

		// 1. Background: bright pixels of a blurred 8-bit copy. The calibration of the copy is removed, so that the
		//    area of the background is in pixels, like imageAreaNum
		run("Duplicate...", "title=colorBalance_mask_tmp");
		run("Set Scale...", "distance=0 known=0 unit=pixel");
		run("8-bit");
		if (colorBalanceSigmaNum > 0) run("Gaussian Blur...", "sigma=" + colorBalanceSigmaNum);
		setAutoThreshold(colorBalanceMethodStr + " dark"); // "dark": the bright pixels (background) are selected
		run("Create Selection");
		if (selectionType() != -1 && colorBalanceShrinkNum > 0) run("Enlarge...", "enlarge=-" + colorBalanceShrinkNum + " pixel");
		if (selectionType() == -1) {
			close("colorBalance_mask_tmp");
			return "No background found: the colors are not corrected.";
		}
		getStatistics(backgroundAreaNum);
		backgroundPercentNum = 100 * backgroundAreaNum / imageAreaNum;
		if (backgroundPercentNum < minBackgroundPercentNum) {
			close("colorBalance_mask_tmp");
			return "Background too small (" + d2s(backgroundPercentNum, 1) + "% of the image): the colors are not corrected.";
		}
		Roi.copy; // the selection of the background is pasted on the channels below
		close("colorBalance_mask_tmp");

		// 2. Median of each channel in the background; the highest median is the target value
		selectImage(targetTitle);
		run("Duplicate...", "title=colorBalance_tmp");
		run("Split Channels");
		channelTitleArray = newArray("colorBalance_tmp (red)", "colorBalance_tmp (green)", "colorBalance_tmp (blue)");
		medianArray = newArray(3);
		targetNum = 0;
		for (c = 0; c < 3; c++) {
			selectImage(channelTitleArray[c]);
			Roi.paste;
			medianArray[c] = getValue("Median");
			if (medianArray[c] > targetNum) targetNum = medianArray[c];
		}
		// No correction if a median is 0, or if a gain is too high: when the image has no background (tissue
		// everywhere), the bright part of the tissue is found instead of the background
		errorStr = "";
		for (c = 0; c < 3; c++) {
			if (medianArray[c] == 0) errorStr = "The median of a channel is 0 in the background: the colors are not corrected.";
			else if (targetNum / medianArray[c] > maxGainNum) errorStr = "The background found is too colored (gain > " + maxGainNum + "):\n" +
																		  "it is probably tissue, not background. The colors are not corrected.";
		}
		if (errorStr != "") {
			for (c = 0; c < 3; c++) {
				close(channelTitleArray[c]);
			}
			return errorStr;
		}

		// 3. Each channel is multiplied by its gain, then the channels are merged and copied into the target image
		gainStr = "";
		channelNameArray = newArray("red", "green", "blue");
		for (c = 0; c < 3; c++) {
			gainNum = targetNum / medianArray[c];
			selectImage(channelTitleArray[c]);
			run("Select None");
			run("Multiply...", "value=" + d2s(gainNum, 4));
			gainStr = gainStr + " " + channelNameArray[c] + " " + d2s(gainNum, 4) + " (median " + medianArray[c] + ")";
		}
		run("Merge Channels...", "c1=[" + channelTitleArray[0] + "] c2=[" + channelTitleArray[1] + "] c3=[" + channelTitleArray[2] + "]");
		rename("colorBalance_result_tmp");
		imageCalculator("Copy", targetTitle, "colorBalance_result_tmp");
		close("colorBalance_result_tmp");

		selectImage(targetTitle);
		if (isOverlayShown) {
			Roi.paste;
			Overlay.addSelection("yellow", 2);
			run("Select None");
		}
		summaryStr = "Background: " + d2s(backgroundPercentNum, 1) + "% of the image. Gains:" + gainStr;
		return summaryStr;
	}

	function isDarkImage(titleStr) {
		// 1 if the image has a dark background: median of the 8-bit image lower than maxDarkMedianNum
		selectImage(titleStr);
		run("Select None");
		run("Duplicate...", "title=colorBalance_dark_tmp");
		run("8-bit");
		medianNum = getValue("Median");
		close("colorBalance_dark_tmp");
		print("Median of the image (8-bit): " + medianNum);
		if (medianNum < maxDarkMedianNum) return 1;
		return 0;
	}

	function isInArray(valueStr, inputArray) {
		// Return 1 if valueStr is an element of inputArray (case does not matter)
		for (i = 0; i < inputArray.length; i++) {
			if (inputArray[i] == valueStr) return 1;
		}
		return 0;
	}
}
