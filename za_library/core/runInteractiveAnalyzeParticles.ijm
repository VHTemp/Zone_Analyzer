/**
 * @name        runInteractiveAnalyzeParticles
 * @location    Fiji/macros/za_library/core/
 * @description "Analyze Particles" step of runInteractiveSegmentation.
 *                - setup mode: the user chooses the size, the circularity and the options of Analyze Particles,
 *                  and compares the ROIs obtained with the ROIs of the threshold step
 *                - batch mode: Analyze Particles is run with the saved settings (ROIs added to the ROI Manager)
 *
 * @usage       retStr = runMacro(coreDir + "runInteractiveAnalyzeParticles.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
 *                                minSizeStr + "||" + maxSizeStr + "||" + minCircularityNum + "||" + maxCircularityNum + "||" +
 *                                isEdgesExcluded + "||" + isHolesIncluded + "||" + imgToMeasureStr + "||" + imgToCompareStr + "||" + possibleActionStr);
 *
 * @param modeStr            "setup" or "batch"
 * @param imgTitleBeforeStr  title of the input mask
 * @param imgTitleAfterStr   title of the image created (setup mode)
 * @param minSizeStr         minimal size of the particles (calibrated unit^2)
 * @param maxSizeStr         maximal size of the particles (calibrated unit^2, or "Infinity")
 * @param minCircularityNum  minimal circularity (0-1)
 * @param maxCircularityNum  maximal circularity (0-1)
 * @param isEdgesExcluded    1 to exclude the particles on the edges
 * @param isHolesIncluded    1 to include the holes in the particles
 * @param imgToMeasureStr    title of the image the user can use to measure the particles
 * @param imgToCompareStr    title of the image on which the particles are displayed
 * @param possibleActionStr  actions proposed to the user, separated by "," ("Next Step: ...,Previous Step: ...")
 *
 * @return      setup mode: choice || minSizeStr || maxSizeStr || minCircularityNum || maxCircularityNum || isEdgesExcluded || isHolesIncluded,
 *              or "stop macro"
 *              batch mode: nothing (the ROIs are in the ROI Manager)
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Setup mode
//    2.2 Batch mode
// 3. Functions

var macroNameStr = "runInteractiveAnalyzeParticles"; // name of the macro: shows in the Debug window where the code stopped
var minSizeStr, maxSizeStr, minCircularityNum, maxCircularityNum, isEdgesExcluded, isHolesIncluded;

macro "runInteractiveAnalyzeParticles" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: runInteractiveAnalyzeParticles");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 12) exit("runInteractiveAnalyzeParticles: 12 arguments expected");
	modeStr = toLowerCase(argArray[0]);
	imgTitleBeforeStr = argArray[1];
	imgTitleAfterStr = argArray[2];
	minSizeStr = argArray[3];
	maxSizeStr = argArray[4];
	minCircularityNum = parseFloat(argArray[5]);
	maxCircularityNum = parseFloat(argArray[6]);
	isEdgesExcluded = parseInt(argArray[7]) == 1;
	isHolesIncluded = parseInt(argArray[8]) == 1;
	imgToMeasureStr = argArray[9];
	imgToCompareStr = argArray[10];
	possibleActionArray = split(argArray[11], ",");
	possibleActionArray[possibleActionArray.length] = "Reset";
	possibleActionArray[possibleActionArray.length] = "Stop Macro";
	tempRoiPath = getDirectory("temp") + "manualThresholdSegmentationROI.zip";

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Setup mode
	if (modeStr == "setup") {
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Set up Analyze Particles");
		selectImage(imgTitleBeforeStr);
		getPixelSize(unitStr, pixelWidthNum, pixelHeightNum);

		while (true) {
			close(imgTitleAfterStr);
			selectImage(imgTitleBeforeStr);
			run("Select None");
			run("Duplicate...", "title=[" + imgTitleAfterStr + "]");
			runMacro(utilsDir + "setMultipleImagesLocation.ijm");
			selectImage(imgToMeasureStr);

			// Reload the ROIs of the threshold step to display them
			roiManager("reset");
			thresholdRoiCountInt = 0;
			if (File.exists(tempRoiPath)) {
				roiManager("open", tempRoiPath);
				thresholdRoiCountInt = roiManager("count");
				roiManager("Show All without labels");
			}

			Dialog.createNonBlocking("Analyze Particles Step");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("The front-most window is the image " + imgToMeasureStr + ".");
			Dialog.addMessage("You can use it to measure the size of the particles you are interested in.");
			Dialog.addMessage("");
			Dialog.addString("Minimal size (" + unitStr + "^2):", minSizeStr);
			Dialog.addString("Maximal size (" + unitStr + "^2):", maxSizeStr);
			Dialog.addNumber("Minimal circularity:", minCircularityNum);
			Dialog.addNumber("Maximal circularity:", maxCircularityNum);
			Dialog.addCheckbox("Exclude on edges", isEdgesExcluded);
			Dialog.addCheckbox("Include holes", isHolesIncluded);
			Dialog.show();

			minSizeStr = String.trim(Dialog.getString());
			maxSizeStr = String.trim(Dialog.getString());
			minCircularityNum = Dialog.getNumber();
			maxCircularityNum = Dialog.getNumber();
			isEdgesExcluded = Dialog.getCheckbox();
			isHolesIncluded = Dialog.getCheckbox();
			if (minSizeStr == "") minSizeStr = "0";
			if (maxSizeStr == "") maxSizeStr = "Infinity";

			print("Minimal size: " + minSizeStr);
			print("Maximal size: " + maxSizeStr);
			print("Minimal circularity: " + minCircularityNum);
			print("Maximal circularity: " + maxCircularityNum);
			print("Exclude ROIs on edges: " + isEdgesExcluded);
			print("Include holes in ROIs: " + isHolesIncluded);

			selectImage(imgTitleAfterStr);
			doAnalyzeParticles();
			particleRoiCountInt = roiManager("count");
			print("Number of ROIs detected: " + particleRoiCountInt);

			runMacro(utilsDir + "setTwoImagesLocation.ijm", imgToCompareStr + "||" + imgTitleAfterStr);
			selectImage(imgToCompareStr);
			roiManager("Show None");
			roiManager("Show All without labels");

			Dialog.createNonBlocking("Check Analyze Particles Step");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("The front-most window is the image " + imgToCompareStr + ".");
			Dialog.addMessage("Check whether the particles of interest are correctly segmented.");
			Dialog.addMessage("");
			Dialog.addMessage("The threshold step segmented " + thresholdRoiCountInt + " ROI(s).");
			Dialog.addMessage("Analyze Particles segmented " + particleRoiCountInt + " ROI(s).");
			Dialog.addMessage("");
			Dialog.addRadioButtonGroup("What do you want to do?", possibleActionArray, possibleActionArray.length, 1, possibleActionArray[0]);
			Dialog.show();

			choiceStr = toLowerCase(Dialog.getRadioButton());
			print("Choice is: " + choiceStr);

			if (indexOf(choiceStr, "next step") >= 0 || indexOf(choiceStr, "previous step") >= 0) {
				retStr = choiceStr + "||" + minSizeStr + "||" + maxSizeStr + "||" + minCircularityNum + "||" + maxCircularityNum + "||" + isEdgesExcluded + "||" + isHolesIncluded;
				return retStr;
			} else if (choiceStr == "stop macro") {
				return "stop macro";
			} else if (choiceStr == "reset") {
				print("Reset image");
				continue;
			} else {
				exit("runInteractiveAnalyzeParticles: this choice does not exist: " + choiceStr);
			}
		}
	}

	//------------------------------------------------------------
	// 2.2 Batch mode
	if (modeStr == "batch") {
		print("Step: Analyze Particles...");
		selectImage(imgTitleBeforeStr);
		doAnalyzeParticles();
	}

	//===========================================================//
	// 3. Functions

	function doAnalyzeParticles() {
		// Run Analyze Particles on the current image with the user settings (ROIs added to the ROI Manager)
		roiManager("reset");
		run("Select None");
		optionStr = "size=" + minSizeStr + "-" + maxSizeStr + " circularity=" + minCircularityNum + "-" + maxCircularityNum;
		if (isEdgesExcluded) optionStr = optionStr + " exclude";
		optionStr = optionStr + " clear";
		if (isHolesIncluded) optionStr = optionStr + " include";
		optionStr = optionStr + " add";
		run("Analyze Particles...", optionStr);
	}
}
