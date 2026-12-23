/**
 * @name        runInteractiveRGBThreshold
 * @location    Fiji/macros/za_library/core/
 * @description RGB threshold step of runInteractiveRGBSegmentation, with the Color Threshold of ImageJ.
 *              The image is split into 3 components (color space HSB, RGB, Lab or YUV); each component is
 *              thresholded between a min and a max ("Pass": the pixels between min and max are kept, "Stop": they are
 *              removed), and the mask keeps the pixels selected in the 3 components.
 *                - setup mode: the user defines the color threshold in the 'Threshold Color' window, reports the
 *                  values in the dialog and tries the segmentation, as many times as needed. The 'Threshold Color'
 *                  window is open only while the threshold is defined
 *                - batch mode: the saved threshold is applied and the image is converted to a mask
 *
 * @usage       retStr = runMacro(coreDir + "runInteractiveRGBThreshold.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
 *                                colorSpaceStr + "||" + topPanelStr + "||" + middlePanelStr + "||" + bottomPanelStr + "||" +
 *                                watershedFillHoleStr + "||" + imgToCompareStr + "||" + possibleActionStr +
 *                                "||" + channelLabelStr + "||" + textColorStr);
 *
 * @param modeStr               "setup" or "batch"
 * @param imgTitleBeforeStr     title of the input image (RGB)
 * @param imgTitleAfterStr      title of the mask created
 * @param colorSpaceStr         HSB, RGB, Lab or YUV
 * @param topPanelStr           filter, min and max of the top panel of the Color Threshold: "Pass|min|max" or "Stop|min|max"
 * @param middlePanelStr        same for the middle panel
 * @param bottomPanelStr        same for the bottom panel
 * @param watershedFillHoleStr  "None", "Watershed", "Fill Hole", "Watershed And Then Fill Hole", "Fill Hole And Then Watershed"
 * @param imgToCompareStr       title of the image on which the particles are displayed to the user
 * @param possibleActionStr     actions proposed to the user, separated by "," ("Next Step: ...,Previous Step: ...")
 * @param channelLabelStr    (optional) first line of the dialogs: name of the channel/marker (e.g. "Channel: DAPI";
 *                           "-": none)
 * @param textColorStr       (optional) color of this line (e.g. "#0000FF", see utils/getChannelTextColor; default: black)
 *
 * @return      setup mode: choice || colorSpaceStr || topPanelStr || middlePanelStr || bottomPanelStr || watershedFillHoleStr,
 *              or "stop macro"
 *              batch mode: nothing
 *
 * @output      getDirectory("temp")/manualThresholdSegmentationROI.zip (ROIs found with this threshold, used by the next step)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Setup mode
//    2.2 Batch mode
// 3. Functions

var macroNameStr = "runInteractiveRGBThreshold"; // name of the macro: shows in the Debug window where the code stopped
var channelLabelStr, textColorStr; // first line of the dialogs: name of the channel/marker, and its color
var utilsDir;
var colorSpaceStr, topPanelStr, middlePanelStr, bottomPanelStr;
var filterArray, minArray, maxArray;

macro "runInteractiveRGBThreshold" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: runInteractiveRGBThreshold");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 10) exit("runInteractiveRGBThreshold: 10 arguments expected");
	modeStr = toLowerCase(argArray[0]);
	imgTitleBeforeStr = argArray[1];
	imgTitleAfterStr = argArray[2];
	colorSpaceStr = argArray[3];
	topPanelStr = argArray[4];
	middlePanelStr = argArray[5];
	bottomPanelStr = argArray[6];
	watershedFillHoleStr = argArray[7];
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

	colorSpaceArray = newArray("HSB", "RGB", "Lab", "YUV");
	colorSpaceStr = getArrayItem(colorSpaceStr, colorSpaceArray);
	filterArray = newArray(1, 1, 1);
	minArray = newArray(0, 0, 0);
	maxArray = newArray(255, 255, 255);

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Setup mode: the user interactively defines the color threshold used to make the mask
	if (modeStr == "setup") {
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Adjust RGB threshold");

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

		runMacro(utilsDir + "setROIManagerLocation.ijm");

		// Previous try (shown in cyan): "none" for the first try, then the ROIs of the last try ("empty" if no ROI)
		previousTryStr = "none";
		previousCountInt = 0;
		while (true) {
			// Image on which the user defines the color threshold
			getPanelSettings();
			close(imgTitleAfterStr);
			close("Mask");
			selectImage(imgTitleBeforeStr);
			run("Select None");
			run("Duplicate...", "title=Mask");
			runMacro(utilsDir + "setMultipleImagesLocation.ijm");
			selectImage("Mask");
			run("Color Threshold...");

			Dialog.createNonBlocking("RGB Threshold Step");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			if (channelLabelStr != "-") Dialog.addMessage(channelLabelStr, 14, textColorStr);
			Dialog.addMessage("Color threshold: Image > Adjust > Color Threshold...");
			Dialog.addMessage("In the 'Threshold Color' window, choose the color space, then for each panel the min and the max.");
			Dialog.addMessage("With 'Pass', the pixels between min and max are kept; otherwise they are removed (Stop).");
			Dialog.addMessage("When the signal of interest (SOI) is selected, report the settings below.");
			Dialog.addMessage("Note: the 'Threshold Color' window does not show the values below: you can also change them here\n" +
							  "and try the segmentation directly.");
			Dialog.addChoice("Color space:", colorSpaceArray, colorSpaceStr);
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
			Dialog.addMessage("");
			Dialog.addChoice("For the mask, do you want to fill holes and/or perform a watershed?", watershedFillHoleArray, watershedFillHoleStr);
			Dialog.addMessage("");
			Dialog.addRadioButtonGroup("What do you want to do?", firstActionArray, firstActionArray.length, 1, firstActionArray[0]);
			Dialog.show();

			// Dialog.getNumber returns the numbers in the order in which they were added (same for choices and checkboxes)
			colorSpaceStr = Dialog.getChoice();
			watershedFillHoleStr = Dialog.getChoice();
			for (p = 0; p < 3; p++) {
				minArray[p] = Dialog.getNumber();
				maxArray[p] = Dialog.getNumber();
			}
			for (p = 0; p < 3; p++) {
				filterArray[p] = Dialog.getCheckbox();
			}
			choiceStr = toLowerCase(Dialog.getRadioButton());
			topPanelStr = getPanelText(0);
			middlePanelStr = getPanelText(1);
			bottomPanelStr = getPanelText(2);

			// The 'Threshold Color' window is closed as soon as the values are read
			closeColorThresholdWindow();
			close("Mask");

			print("Color space: " + colorSpaceStr);
			print("Top: " + topPanelStr + ", middle: " + middlePanelStr + ", bottom: " + bottomPanelStr);
			print("Watershed / fill holes: " + watershedFillHoleStr);
			print("Choice is: " + choiceStr);

			//-------------------------------//
			if (choiceStr == "try segmentation") {
				// Try the segmentation and ask the user to check it
				print("Try segmentation");
				makeColorMask(imgTitleBeforeStr, "Mask");
				selectImage("Mask");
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

				Dialog.createNonBlocking("Check RGB Thresholding");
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
					retStr = choiceStr + "||" + colorSpaceStr + "||" + topPanelStr + "||" + middlePanelStr + "||" + bottomPanelStr + "||" + watershedFillHoleStr;
					return retStr;

				} else if (indexOf(choiceStr, "previous step") >= 0) {
					close("Mask");
					roiManager("reset");
					retStr = choiceStr + "||" + colorSpaceStr + "||" + topPanelStr + "||" + middlePanelStr + "||" + bottomPanelStr + "||" + watershedFillHoleStr;
					return retStr;

				} else if (choiceStr == "stop macro") {
					return "stop macro";

				} else if (choiceStr == "reset") {
					// The ROIs of this try are kept to be shown (in cyan) with the next try
					print("Reset image");
					close("Mask");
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
					exit("runInteractiveRGBThreshold: this choice does not exist: " + choiceStr);
				}

			//-------------------------------//
			} else if (indexOf(choiceStr, "previous step") >= 0) {
				print("Go to the previous step");
				retStr = choiceStr + "||" + colorSpaceStr + "||" + topPanelStr + "||" + middlePanelStr + "||" + bottomPanelStr + "||" + watershedFillHoleStr;
				return retStr;

			} else if (choiceStr == "stop macro") {
				return "stop macro";
			}
		}
	}

	//------------------------------------------------------------
	// 2.2 Batch mode: the image is replaced by its mask (in place, as in runInteractiveThreshold)
	if (modeStr == "batch") {
		print("Step: RGB thresholding...");
		makeColorMask(imgTitleBeforeStr, "rgbThreshold_mask_tmp");
		selectImage(imgTitleBeforeStr);
		run("8-bit");
		imageCalculator("Copy", imgTitleBeforeStr, "rgbThreshold_mask_tmp");
		close("rgbThreshold_mask_tmp");
		selectImage(imgTitleBeforeStr);
		setThreshold(255, 255);
		run("Convert to Mask");
		runMacro(utilsDir + "doWatershedFillHole.ijm", watershedFillHoleStr);
	}

	//===========================================================//
	// 3. Functions

	function removeOverlay(imgTitleStr) {
		// Remove the overlay of the image (outlines of the tries), if the image is open
		if (!isOpen(imgTitleStr)) return;
		selectImage(imgTitleStr);
		run("Remove Overlay");
	}

	function closeColorThresholdWindow() {
		// close("Threshold Color") does not close the window of the Color Threshold: it is selected and closed
		if (isOpen("Threshold Color")) {
			selectWindow("Threshold Color");
			run("Close");
		}
	}

	function makeColorMask(srcTitle, maskTitle) {
		// Create the mask maskTitle (8-bit, signal = 255) from the RGB image srcTitle (not modified), with the color
		// threshold of the 3 panels. Adapted from the macro generated by the Color Thresholder.
		getPanelSettings();
		selectImage(srcTitle);
		run("Select None");
		run("Duplicate...", "title=rgbThreshold_tmp");
		if (colorSpaceStr == "HSB") {
			run("HSB Stack");
		} else {
			if (colorSpaceStr == "Lab") call("ij.plugin.frame.ColorThresholder.RGBtoLab");
			if (colorSpaceStr == "YUV") call("ij.plugin.frame.ColorThresholder.RGBtoYUV");
			run("RGB Stack");
		}
		// One image per component (the slices are duplicated one by one: no title like "Red" or "Hue" that could
		// already be the title of another image)
		for (p = 0; p < 3; p++) {
			selectImage("rgbThreshold_tmp");
			setSlice(p + 1);
			run("Duplicate...", "title=rgbThreshold_" + p);
			setThreshold(minArray[p], maxArray[p]);
			run("Convert to Mask");
			if (!filterArray[p]) run("Invert"); // "Stop" filter: the pixels between min and max are removed
		}
		close("rgbThreshold_tmp");
		imageCalculator("AND create", "rgbThreshold_0", "rgbThreshold_1");
		rename("rgbThreshold_01");
		imageCalculator("AND create", "rgbThreshold_01", "rgbThreshold_2");
		rename(maskTitle);
		close("rgbThreshold_0");
		close("rgbThreshold_1");
		close("rgbThreshold_2");
		close("rgbThreshold_01");
		// Standard mask (same kind of mask as the threshold step of the grayscale images)
		selectImage(maskTitle);
		setThreshold(255, 255);
		run("Convert to Mask");
	}

	function getPanelSettings() {
		// Extract the filter (1 = Pass, 0 = Stop), min and max of the 3 panels into filterArray, minArray and maxArray
		// (index 0 = top, 1 = middle, 2 = bottom). Each panel is saved as a text: "Pass|min|max" or "Stop|min|max".
		panelArray = newArray(topPanelStr, middlePanelStr, bottomPanelStr);
		for (p = 0; p < 3; p++) {
			valueArray = split(panelArray[p], "|");
			filterArray[p] = 1;
			minArray[p] = 0;
			maxArray[p] = 255;
			if (valueArray.length == 3) {
				if (toLowerCase(valueArray[0]) == "stop") filterArray[p] = 0;
				minArray[p] = parseFloat(valueArray[1]);
				maxArray[p] = parseFloat(valueArray[2]);
			}
		}
	}

	function getPanelText(p) {
		// Text of the panel p: "Pass|min|max" or "Stop|min|max"
		filterStr = "Stop";
		if (filterArray[p]) filterStr = "Pass";
		panelStr = filterStr + "|" + minArray[p] + "|" + maxArray[p];
		return panelStr;
	}

	function getArrayItem(valueStr, inputArray) {
		// Return the element of inputArray equal to valueStr (case does not matter), or the first element
		for (i = 0; i < inputArray.length; i++) {
			if (inputArray[i] == valueStr) return inputArray[i];
		}
		return inputArray[0];
	}
}
