/**
 * @name        runInteractiveThreshold
 * @location    Fiji/macros/za_library/core/
 * @description Threshold step of runInteractiveSegmentation.
 *                - setup mode: the user chooses a threshold method (or a manual threshold), the background and
 *                  the "Watershed / Fill Holes" option, tries the segmentation and validates it. The 'Threshold'
 *                  window is open only while the threshold is defined (it colors in red every active image).
 *                  Check of a try: the image to compare and the mask take the whole image zone, synchronized (zoom,
 *                  position); new try in orange (both images), previous try in cyan (mask), see utils/showSegmentationTry
 *                - batch mode: the saved threshold is applied and the image is converted to a mask
 *
 * @usage       retStr = runMacro(coreDir + "runInteractiveThreshold.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
 *                                isDarkBackground + "||" + thresholdMethodStr + "||" + minThresholdNum + "||" + maxThresholdNum + "||" +
 *                                watershedFillHoleStr + "||" + imgToCompareStr + "||" + possibleActionStr +
 *                                "||" + channelLabelStr + "||" + textColorStr);
 *
 * @param modeStr               "setup" or "batch"
 * @param imgTitleBeforeStr     title of the input image
 * @param imgTitleAfterStr      title of the mask created
 * @param isDarkBackground      1 = dark background, 0 = light background, -1 = unknown (detected automatically)
 * @param thresholdMethodStr    automatic method (e.g. "Otsu") or "Manual"
 * @param minThresholdNum       minimal threshold (manual method)
 * @param maxThresholdNum       maximal threshold (manual method)
 * @param watershedFillHoleStr  "None", "Watershed", "Fill Hole", "Watershed And Then Fill Hole", "Fill Hole And Then Watershed"
 * @param imgToCompareStr       title of the image on which the particles are displayed to the user
 * @param possibleActionStr     actions proposed to the user, separated by "," ("Next Step: ...,Previous Step: ...")
 * @param channelLabelStr    (optional) first line of the dialogs: name of the channel/marker (e.g. "Channel: DAPI";
 *                           "-": none)
 * @param textColorStr       (optional) color of this line (e.g. "#0000FF", see utils/getChannelTextColor; default: black)
 *
 * @return      setup mode: choice || thresholdMethodStr || minThresholdNum || maxThresholdNum || isDarkBackground || watershedFillHoleStr,
 *              or "stop macro"
 *              batch mode: nothing
 *
 * @output      getDirectory("temp")/manualThresholdSegmentationROI.zip (ROIs found with this threshold, used by the next step)
 *              getDirectory("temp")/za_previousTry.zip (ROIs of the previous try, temporary)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Setup mode
//    2.2 Batch mode
// 3. Functions

var macroNameStr = "runInteractiveThreshold"; // name of the macro: shows in the Debug window where the code stopped
var channelLabelStr, textColorStr; // first line of the dialogs: name of the channel/marker, and its color
var utilsDir, imgTitleBeforeStr, imgTitleAfterStr;
var thresholdMethodStr, minThresholdNum, maxThresholdNum, isDarkBackground;

macro "runInteractiveThreshold" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: runInteractiveThreshold");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 10) exit("runInteractiveThreshold: 10 arguments expected");
	modeStr = toLowerCase(argArray[0]);
	imgTitleBeforeStr = argArray[1];
	imgTitleAfterStr = argArray[2];
	isDarkBackground = parseInt(argArray[3]);
	if (isNaN(isDarkBackground)) isDarkBackground = -1;
	thresholdMethodStr = argArray[4];
	minThresholdNum = parseFloat(argArray[5]);
	maxThresholdNum = parseFloat(argArray[6]);
	watershedFillHoleStr = replace(argArray[7], "atersheld", "atershed"); // compatibility with old settings
	imgToCompareStr = argArray[8];
	possibleActionArray = split(argArray[9], ",");
	channelLabelStr = "-";
	textColorStr = "black";
	if (argArray.length > 11) {
		channelLabelStr = argArray[10];
		textColorStr = argArray[11];
	}
	tempRoiPath = getDirectory("temp") + "manualThresholdSegmentationROI.zip";
	previousTryPath = getDirectory("temp") + "za_previousTry.zip";

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Setup mode: the user interactively defines the threshold used to make the mask
	if (modeStr == "setup") {
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Adjust threshold");

		thresholdMethodArray = getList("threshold.methods");
		thresholdMethodArray[thresholdMethodArray.length] = "Manual";
		if (!isInArray(thresholdMethodStr, thresholdMethodArray)) thresholdMethodStr = "Manual";

		watershedFillHoleArray = newArray("None", "Watershed", "Fill Hole", "Watershed And Then Fill Hole", "Fill Hole And Then Watershed");
		watershedFillHoleStr = getArrayItem(watershedFillHoleStr, watershedFillHoleArray);

		// First dialog: "Try Segmentation" (+ previous step if it exists); second dialog: next/previous step
		firstActionArray = newArray("Try Segmentation");
		for (a = 0; a < possibleActionArray.length; a++) {
			if (indexOf(toLowerCase(possibleActionArray[a]), "previous step") >= 0) firstActionArray[firstActionArray.length] = possibleActionArray[a];
		}
		firstActionArray[firstActionArray.length] = "Stop Macro";
		secondActionArray = Array.copy(possibleActionArray);
		secondActionArray[secondActionArray.length] = "Reset";
		secondActionArray[secondActionArray.length] = "Stop Macro";

		if (isDarkBackground == -1) {
			// Detect automatically whether the background is dark or light
			selectImage(imgTitleBeforeStr);
			isDarkBackground = parseInt(runMacro(utilsDir + "isDarkBackground.ijm"));
		}

		runMacro(utilsDir + "setROIManagerLocation.ijm");

		// Previous try (shown in cyan): "none" for the first try, then the ROIs of the last try ("empty" if no ROI)
		previousTryStr = "none";
		previousCountInt = 0;
		while (true) {
			initThreshold();
			// The 'Threshold' window is opened only now, when the Mask is the active image (see closeThresholdWindow)
			runMacro(utilsDir + "setThresholdLocation.ijm");
			selectImage("Mask");

			// Ask to define / try the threshold method
			Dialog.createNonBlocking("Threshold Step");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			if (channelLabelStr != "-") Dialog.addMessage(channelLabelStr, 14, textColorStr);
			Dialog.addMessage("Threshold: Image > Adjust > Threshold...");
			Dialog.addChoice("Choose a threshold method:", thresholdMethodArray, thresholdMethodStr);
			Dialog.addMessage("If you are using the 'Manual' method, fine-tune the threshold in the 'Threshold' window.");
			Dialog.addMessage("");
			isDarkChecked = isDarkBackground == 1;
			Dialog.addCheckbox("Dark background", isDarkChecked);
			Dialog.addMessage("Note: do not click on 'Apply'.");
			Dialog.addMessage("");
			Dialog.addChoice("For the mask, do you want to fill holes and/or perform a watershed?", watershedFillHoleArray, watershedFillHoleStr);
			Dialog.addMessage("");
			Dialog.addRadioButtonGroup("What do you want to do?", firstActionArray, firstActionArray.length, 1, firstActionArray[0]);
			Dialog.show();

			selectImage("Mask");
			getThreshold(minThresholdNum, maxThresholdNum);
			thresholdMethodStr = Dialog.getChoice();
			isDarkBackground = Dialog.getCheckbox();
			watershedFillHoleStr = Dialog.getChoice();
			choiceStr = toLowerCase(Dialog.getRadioButton());

			print("Threshold method: " + thresholdMethodStr);
			print("Minimal threshold: " + minThresholdNum);
			print("Maximal threshold: " + maxThresholdNum);
			print("Dark background: " + isDarkBackground);
			print("Choice is: " + choiceStr);

			//-------------------------------//
			if (choiceStr == "try segmentation") {
				// Try the segmentation and ask the user to check it
				print("Try segmentation");
				closeThresholdWindow();
				initThreshold();
				run("Convert to Mask");
				runMacro(utilsDir + "doWatershedFillHole.ijm", watershedFillHoleStr);

				// Analyze Particles to show to the user all the particles that are selected (ROI Manager)
				roiManager("reset");
				selectImage("Mask");
				run("Analyze Particles...", "  add composite"); // composite: outlines of the holes shown too
				newCountInt = roiManager("count");
				print("Number of ROIs detected (Analyze Particles, all sizes): " + newCountInt);

				// Image to compare and mask side by side, synchronized: new try in orange, previous try in cyan
				runMacro(utilsDir + "setMultipleImagesLocation.ijm");
				runMacro(utilsDir + "showSegmentationTry.ijm", imgToCompareStr + "||Mask||" + previousTryStr);
				resultMessageStr = "Particles (all sizes), outlined in orange: " + newCountInt;
				if (previousTryStr != "none") resultMessageStr = resultMessageStr + "\nPrevious try, outlined in cyan on the mask: " + previousCountInt;

				Dialog.createNonBlocking("Check Thresholding");
				Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
				if (channelLabelStr != "-") Dialog.addMessage(channelLabelStr, 14, textColorStr);
				Dialog.addMessage("Check the thresholding on the image " + imgToCompareStr + " and on the mask (the windows are synchronized).");
				Dialog.addMessage(resultMessageStr);
				Dialog.addMessage("Please note that the particles may be more precisely defined in the next step.");
				Dialog.addMessage("");
				Dialog.addRadioButtonGroup("What do you want to do?", secondActionArray, secondActionArray.length, 1, secondActionArray[0]);
				Dialog.show();

				choiceStr = toLowerCase(Dialog.getRadioButton());
				print("Choice is: " + choiceStr);
				// The windows can be moved again; the outlines are removed
				runMacro(utilsDir + "synchronizeImages.ijm", "stop");
				removeOverlay(imgToCompareStr);
				removeOverlay("Mask");

				if (indexOf(choiceStr, "next step") >= 0) {
					// Temporarily save the ROIs, to compare them with the ROIs of the "Analyze Particles" step
					// (an empty ROI Manager cannot be saved: the file is deleted)
					if (File.exists(tempRoiPath)) File.delete(tempRoiPath);
					if (roiManager("count") > 0) roiManager("save", tempRoiPath);
					close(imgTitleAfterStr);
					selectImage("Mask");
					rename(imgTitleAfterStr);
					roiManager("Show None");
					retStr = choiceStr + "||" + thresholdMethodStr + "||" + minThresholdNum + "||" + maxThresholdNum + "||" + isDarkBackground + "||" + watershedFillHoleStr;
					return retStr;

				} else if (indexOf(choiceStr, "previous step") >= 0) {
					close("Mask");
					roiManager("reset");
					retStr = choiceStr + "||" + thresholdMethodStr + "||" + minThresholdNum + "||" + maxThresholdNum + "||" + isDarkBackground + "||" + watershedFillHoleStr;
					return retStr;

				} else if (choiceStr == "stop macro") {
					return "stop macro";

				} else if (choiceStr == "reset") {
					// The ROIs of this try are kept to be shown (in cyan) with the next try
					print("Reset image");
					previousCountInt = roiManager("count");
					previousTryStr = "empty";
					if (File.exists(previousTryPath)) File.delete(previousTryPath);
					if (previousCountInt > 0) {
						roiManager("deselect");
						roiManager("save", previousTryPath);
						previousTryStr = previousTryPath;
					}
					roiManager("reset");
					continue;
				} else {
					exit("runInteractiveThreshold: this choice does not exist: " + choiceStr);
				}

			//-------------------------------//
			} else if (indexOf(choiceStr, "previous step") >= 0) {
				print("Go to the previous step");
				closeThresholdWindow();
				close("Mask");
				retStr = choiceStr + "||" + thresholdMethodStr + "||" + minThresholdNum + "||" + maxThresholdNum + "||" + isDarkBackground + "||" + watershedFillHoleStr;
				return retStr;

			} else if (choiceStr == "stop macro") {
				return "stop macro";
			}
		}
	}

	//------------------------------------------------------------
	// 2.2 Batch mode
	if (modeStr == "batch") {
		print("Step: Thresholding...");
		if (isDarkBackground == -1) isDarkBackground = 0;
		selectImage(imgTitleBeforeStr);
		runMacro(utilsDir + "setThreshold.ijm", thresholdMethodStr + "||" + minThresholdNum + "||" + maxThresholdNum + "||" + isDarkBackground);
		run("Convert to Mask");
		runMacro(utilsDir + "doWatershedFillHole.ijm", watershedFillHoleStr);
	}

	//===========================================================//
	// 3. Functions

	function initThreshold() {
		// Duplicate the input image as "Mask" and set its threshold
		close(imgTitleAfterStr);
		close("Mask");
		selectImage(imgTitleBeforeStr);
		run("Select None");
		run("Duplicate...", "title=[" + imgTitleAfterStr + "]");
		selectImage(imgTitleAfterStr);
		run("Duplicate...", "title=Mask");
		runMacro(utilsDir + "setMultipleImagesLocation.ijm");
		selectImage("Mask");
		// The threshold is displayed in red: it would not be visible on a channel displayed in red, so the Mask is
		// displayed in grays (not with an inverting LUT, which changes the result of the automatic thresholds)
		if (bitDepth() != 24 && !is("Inverting LUT")) run("Grays");
		runMacro(utilsDir + "setThreshold.ijm", thresholdMethodStr + "||" + minThresholdNum + "||" + maxThresholdNum + "||" + isDarkBackground);
	}

	function removeOverlay(imgTitleStr) {
		// Remove the overlay of the image (outlines of the tries), if the image is open
		if (!isOpen(imgTitleStr)) return;
		selectImage(imgTitleStr);
		run("Remove Overlay");
	}

	function closeThresholdWindow() {
		// While the 'Threshold' window is open, ImageJ applies a threshold (displayed in red) to each image that
		// becomes the active image. The window is closed as soon as it is not needed anymore, and the thresholds
		// displayed on the images are removed (only the display changes, not the pixel values).
		close("Threshold");
		for (i = 1; i <= nImages; i++) {
			selectImage(i);
			resetThreshold;
		}
	}

	function isInArray(valueStr, inputArray) {
		// Return 1 if valueStr is an element of inputArray (case does not matter)
		for (i = 0; i < inputArray.length; i++) {
			if (inputArray[i] == valueStr) return 1;
		}
		return 0;
	}

	function getArrayItem(valueStr, inputArray) {
		// Return the element of inputArray equal to valueStr (case does not matter), or the first element
		for (i = 0; i < inputArray.length; i++) {
			if (inputArray[i] == valueStr) return inputArray[i];
		}
		return inputArray[0];
	}
}
