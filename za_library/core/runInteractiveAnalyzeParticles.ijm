/**
 * @name        runInteractiveAnalyzeParticles
 * @location    Fiji/macros/za_library/core/
 * @description "Analyze Particles" step of runInteractiveSegmentation and runInteractiveRGBSegmentation.
 *              Two sources of particles:
 *                - "mask" (after a threshold): Analyze Particles is run on the mask (size, circularity, exclude on
 *                  edges, include holes). If the holes are not included, the ROIs do not contain them (composite ROIs)
 *                - "rois" (after StarDist): the objects of the previous step are filtered with the same criteria
 *                  (size, circularity, exclude on edges; "include holes" does not apply). They are not drawn in a mask:
 *                  touching objects stay separated. Setup mode: the objects are read in
 *                  getDirectory("temp")/manualThresholdSegmentationROI.zip (saved by runInteractiveStarDist); batch
 *                  mode: the objects are in the ROI Manager.
 *                - setup mode: the user chooses the settings and compares the ROIs obtained with the ROIs of the
 *                  previous step (first try) or of the previous try: the image to compare and the result take the
 *                  whole image zone, synchronized; new ROIs in orange (both images), previous ROIs in cyan (result),
 *                  see utils/showSegmentationTry
 *                - batch mode: the saved settings are applied (ROIs in the ROI Manager)
 *
 * @usage       retStr = runMacro(coreDir + "runInteractiveAnalyzeParticles.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
 *                                minSizeStr + "||" + maxSizeStr + "||" + minCircularityNum + "||" + maxCircularityNum + "||" +
 *                                isEdgesExcluded + "||" + isHolesIncluded + "||" + imgToMeasureStr + "||" + imgToCompareStr + "||" + possibleActionStr +
 *                                "||" + channelLabelStr + "||" + textColorStr + "||" + sourceStr);
 *
 * @param modeStr            "setup" or "batch"
 * @param imgTitleBeforeStr  title of the input image (mask, or image of the result of StarDist)
 * @param imgTitleAfterStr   title of the image created (setup mode)
 * @param minSizeStr         minimal size of the particles (calibrated unit^2)
 * @param maxSizeStr         maximal size of the particles (calibrated unit^2, or "Infinity")
 * @param minCircularityNum  minimal circularity (0-1)
 * @param maxCircularityNum  maximal circularity (0-1)
 * @param isEdgesExcluded    1 to exclude the particles on the edges
 * @param isHolesIncluded    1 to include the holes in the particles (source "mask" only)
 * @param imgToMeasureStr    title of the image the user can use to measure the particles
 * @param imgToCompareStr    title of the image on which the particles are displayed
 * @param possibleActionStr  actions proposed to the user, separated by "," ("Next Step: ...,Previous Step: ...")
 * @param channelLabelStr    (optional) first line of the dialogs: name of the channel/marker (e.g. "Channel: DAPI";
 *                           "-": none)
 * @param textColorStr       (optional) color of this line (e.g. "#0000FF", see utils/getChannelTextColor; default: black)
 * @param sourceStr          (optional) "mask" (default) or "rois" (objects of the previous step, e.g. StarDist)
 *
 * @return      setup mode: choice || minSizeStr || maxSizeStr || minCircularityNum || maxCircularityNum || isEdgesExcluded || isHolesIncluded,
 *              or "stop macro"
 *              batch mode: nothing (the ROIs are in the ROI Manager)
 *
 * @output      getDirectory("temp")/za_previousTry.zip (ROIs of the previous try, temporary)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Setup mode
//    2.2 Batch mode
// 3. Functions

var macroNameStr = "runInteractiveAnalyzeParticles"; // name of the macro: shows in the Debug window where the code stopped
var channelLabelStr, textColorStr; // first line of the dialogs: name of the channel/marker, and its color
var minSizeStr, maxSizeStr, minCircularityNum, maxCircularityNum, isEdgesExcluded, isHolesIncluded;
var sourceStr; // "mask" (Analyze Particles on the mask) or "rois" (filter of the objects of the previous step)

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
	channelLabelStr = "-";
	textColorStr = "black";
	if (argArray.length > 13) {
		channelLabelStr = argArray[12];
		textColorStr = argArray[13];
	}
	sourceStr = "mask";
	if (argArray.length > 14) sourceStr = toLowerCase(argArray[14]);
	possibleActionArray[possibleActionArray.length] = "Reset";
	possibleActionArray[possibleActionArray.length] = "Stop Macro";
	tempRoiPath = getDirectory("temp") + "manualThresholdSegmentationROI.zip"; // ROIs of the previous step
	previousTryPath = getDirectory("temp") + "za_previousTry.zip";
	sourceNameStr = "threshold step";
	if (sourceStr == "rois") sourceNameStr = "StarDist";

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Setup mode
	if (modeStr == "setup") {
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Set up Analyze Particles (" + sourceStr + ")");
		selectImage(imgTitleBeforeStr);
		getPixelSize(unitStr, pixelWidthNum, pixelHeightNum);

		// First try: the ROIs of the previous step are shown in cyan; then the ROIs of the previous try
		previousTryStr = "none";
		if (File.exists(tempRoiPath)) previousTryStr = tempRoiPath;
		previousLabelStr = "Previous step (" + sourceNameStr + "), outlined in cyan on the result: ";
		while (true) {
			close(imgTitleAfterStr);
			selectImage(imgTitleBeforeStr);
			run("Select None");
			run("Duplicate...", "title=[" + imgTitleAfterStr + "]");
			run("Remove Overlay"); // result of StarDist (yellow outlines)
			runMacro(utilsDir + "setMultipleImagesLocation.ijm");
			selectImage(imgToMeasureStr);

			// Reload the ROIs of the previous step to display them
			roiManager("reset");
			sourceRoiCountInt = 0;
			if (File.exists(tempRoiPath)) {
				roiManager("open", tempRoiPath);
				sourceRoiCountInt = roiManager("count");
				roiManager("Show All without labels");
			}
			previousCountInt = sourceRoiCountInt;
			if (previousTryStr == previousTryPath) previousCountInt = lastTryCountInt;
			if (previousTryStr == "empty") previousCountInt = 0;

			Dialog.createNonBlocking("Analyze Particles Step");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			if (channelLabelStr != "-") Dialog.addMessage(channelLabelStr, 14, textColorStr);
			Dialog.addMessage("The front-most window is the image " + imgToMeasureStr + ".");
			Dialog.addMessage("You can use it to measure the size of the particles you are interested in.");
			if (sourceStr == "rois") Dialog.addMessage("The objects detected by StarDist (" + sourceRoiCountInt + ") are filtered with these criteria.");
			Dialog.addMessage("");
			Dialog.addString("Minimal size (" + unitStr + "^2):", minSizeStr);
			Dialog.addString("Maximal size (" + unitStr + "^2):", maxSizeStr);
			Dialog.addNumber("Minimal circularity:", minCircularityNum);
			Dialog.addNumber("Maximal circularity:", maxCircularityNum);
			Dialog.addCheckbox("Exclude on edges", isEdgesExcluded);
			if (sourceStr == "mask") Dialog.addCheckbox("Include holes", isHolesIncluded);
			Dialog.show();

			minSizeStr = String.trim(Dialog.getString());
			maxSizeStr = String.trim(Dialog.getString());
			minCircularityNum = Dialog.getNumber();
			maxCircularityNum = Dialog.getNumber();
			isEdgesExcluded = Dialog.getCheckbox();
			if (sourceStr == "mask") isHolesIncluded = Dialog.getCheckbox();
			if (minSizeStr == "") minSizeStr = "0";
			if (maxSizeStr == "") maxSizeStr = "Infinity";

			print("Minimal size: " + minSizeStr);
			print("Maximal size: " + maxSizeStr);
			print("Minimal circularity: " + minCircularityNum);
			print("Maximal circularity: " + maxCircularityNum);
			print("Exclude ROIs on edges: " + isEdgesExcluded);
			print("Include holes in ROIs: " + isHolesIncluded);

			// ROIs of this try (ROI Manager)
			if (sourceStr == "rois") {
				// The ROI Manager contains the objects of the previous step (reloaded above)
				doFilterRois(imgTitleBeforeStr);
			} else {
				selectImage(imgTitleAfterStr);
				doAnalyzeParticles();
			}
			particleRoiCountInt = roiManager("count");
			print("Number of ROIs detected: " + particleRoiCountInt);

			// Image to compare and result side by side, synchronized: new try in orange, previous ROIs in cyan
			runMacro(utilsDir + "showSegmentationTry.ijm", imgToCompareStr + "||" + imgTitleAfterStr + "||" + previousTryStr);

			Dialog.createNonBlocking("Check Analyze Particles Step");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			if (channelLabelStr != "-") Dialog.addMessage(channelLabelStr, 14, textColorStr);
			Dialog.addMessage("Check whether the particles of interest are correctly segmented, on the image " + imgToCompareStr + "\n" +
							  "and on the result (the windows are synchronized).");
			Dialog.addMessage("");
			if (previousTryStr != "none") Dialog.addMessage(previousLabelStr + previousCountInt + " ROI(s)");
			Dialog.addMessage("Analyze Particles, outlined in orange: " + particleRoiCountInt + " ROI(s)");
			Dialog.addMessage("");
			Dialog.addRadioButtonGroup("What do you want to do?", possibleActionArray, possibleActionArray.length, 1, possibleActionArray[0]);
			Dialog.show();

			choiceStr = toLowerCase(Dialog.getRadioButton());
			print("Choice is: " + choiceStr);
			// The windows can be moved again; the outlines are removed
			runMacro(utilsDir + "synchronizeImages.ijm", "stop");
			removeOverlay(imgToCompareStr);
			removeOverlay(imgTitleAfterStr);

			if (indexOf(choiceStr, "next step") >= 0 || indexOf(choiceStr, "previous step") >= 0) {
				retStr = choiceStr + "||" + minSizeStr + "||" + maxSizeStr + "||" + minCircularityNum + "||" + maxCircularityNum + "||" + isEdgesExcluded + "||" + isHolesIncluded;
				return retStr;
			} else if (choiceStr == "stop macro") {
				return "stop macro";
			} else if (choiceStr == "reset") {
				// The ROIs of this try are kept to be shown (in cyan) with the next try
				print("Reset image");
				lastTryCountInt = particleRoiCountInt;
				previousTryStr = "empty";
				if (File.exists(previousTryPath)) File.delete(previousTryPath);
				if (particleRoiCountInt > 0) {
					roiManager("deselect");
					roiManager("save", previousTryPath);
					previousTryStr = previousTryPath;
				}
				previousLabelStr = "Previous try, outlined in cyan on the result: ";
				continue;
			} else {
				exit("runInteractiveAnalyzeParticles: this choice does not exist: " + choiceStr);
			}
		}
	}

	//------------------------------------------------------------
	// 2.2 Batch mode
	if (modeStr == "batch") {
		print("Step: Analyze Particles (" + sourceStr + ")...");
		if (sourceStr == "rois") {
			// The ROI Manager contains the objects of the previous step
			doFilterRois(imgTitleBeforeStr);
		} else {
			selectImage(imgTitleBeforeStr);
			doAnalyzeParticles();
		}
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

		// Holes included: each ROI is the outer outline of a particle
		if (isHolesIncluded) {
			run("Analyze Particles...", optionStr + " include add");
			return;
		}

		// Holes not included: the ROIs must not contain the holes ("composite" ROIs), otherwise the holes are filled when
		// the ROIs are used (e.g. SOI analysis). Two passes, because "composite" adds the outline of the holes to the
		// perimeter, which changes the circularity:
		//   1. the particles are selected with the user settings and drawn, with their holes, in a new mask
		//   2. all the particles of this mask are added to the ROI Manager as composite ROIs
		particleTitleStr = getTitle();
		selectedTitleStr = particleTitleStr + "_selectedParticles";
		run("Analyze Particles...", optionStr + " show=Masks");
		rename(selectedTitleStr);
		run("Analyze Particles...", "size=0-Infinity circularity=0.00-1.00 clear add composite");
		close(selectedTitleStr);
		selectImage(particleTitleStr);
	}

	function doFilterRois(imgTitleStr) {
		// Filter the ROIs of the ROI Manager (objects of StarDist) with the criteria of Analyze Particles: area
		// (calibrated unit^2, as Analyze Particles), circularity, and ROIs touching the edges of the image (optional).
		// The ROIs are measured on imgTitleStr (its calibration is used). Only the ROIs that meet the criteria are kept.
		roiCountInt = roiManager("count");
		if (roiCountInt == 0) return;
		minNum = parseSize(minSizeStr, 0);
		maxNum = parseSize(maxSizeStr, -1); // -1: no maximal size
		selectImage(imgTitleStr);
		widthInt = getWidth();
		heightInt = getHeight();
		run("Set Measurements...", "area shape redirect=None decimal=3");
		run("Clear Results");
		roiManager("deselect");
		roiManager("Measure");
		deleteArray = newArray();
		deleteCountInt = 0;
		for (r = 0; r < roiCountInt; r++) {
			areaNum = getResult("Area", r);
			circNum = getResult("Circ.", r);
			isDeleted = 0;
			if (areaNum < minNum || (maxNum >= 0 && areaNum > maxNum)) isDeleted = 1;
			if (circNum < minCircularityNum || circNum > maxCircularityNum) isDeleted = 1;
			if (isEdgesExcluded && !isDeleted) {
				// on the edges: the bounding rectangle of the ROI (pixels) touches the edges of the image
				roiManager("select", r);
				getSelectionBounds(xInt, yInt, wInt, hInt);
				if (xInt <= 0 || yInt <= 0 || xInt + wInt >= widthInt || yInt + hInt >= heightInt) isDeleted = 1;
			}
			if (isDeleted) {
				deleteArray[deleteCountInt] = r;
				deleteCountInt++;
			}
		}
		run("Clear Results");
		close("Results");
		if (deleteCountInt > 0) {
			roiManager("select", deleteArray);
			roiManager("delete");
		}
		roiManager("deselect");
		run("Select None");
		print("Filter of the objects: " + deleteCountInt + " object(s) deleted out of " + roiCountInt);
	}

	function parseSize(sizeStr, defaultNum) {
		// Size given by the user: number, or defaultNum for "Infinity" and empty texts
		sizeStr = String.trim(sizeStr);
		if (sizeStr == "" || toLowerCase(sizeStr) == "infinity") return defaultNum;
		valueNum = parseFloat(sizeStr);
		if (isNaN(valueNum)) return defaultNum;
		return valueNum;
	}

	function removeOverlay(imgTitleStr) {
		// Remove the overlay of the image (outlines of the tries), if the image is open
		if (!isOpen(imgTitleStr)) return;
		selectImage(imgTitleStr);
		run("Remove Overlay");
	}
}
