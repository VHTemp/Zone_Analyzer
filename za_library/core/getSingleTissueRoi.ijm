/**
 * @name        getSingleTissueRoi
 * @location    Fiji/macros/za_library/core/
 * @description Final segmentation step shared by the Whole-tissue and Whole-section segmenters
 *              (former function finalSegmentation). From a mask of the tissue, try to get a single ROI
 *              of the whole tissue without cavities:
 *                1. Analyze Particles (particles bigger than the average size)
 *                2. If several ROIs: the user chooses the ROI(s) that belong to the tissue
 *                3. If several ROIs: fill the big holes with Convexify (MorphoLibJ)
 *                4. If several ROIs: enlarge the ROIs (15 pixels, up to 5 times) to merge them,
 *                   keep the biggest one and shrink it back
 *              If there are too many ROIs (>= 10) or if no ROI is found, the user draws the tissue manually.
 *              At the end, the ROI Manager contains exactly one ROI.
 *
 *              The objects of the mask are the pixels equal to 255 (output of "Convert to Mask"); the
 *              "Black Background" option is set according to the LUT of the mask so that Analyze Particles
 *              always analyzes these pixels.
 *
 * @usage       retStr = runMacro(coreDir + "getSingleTissueRoi.ijm", maskTitleStr + "||" + refImgTitleStr);
 *
 * @param maskTitleStr      title of the binary image (mask) of the tissue
 * @param refImgTitleStr    title of the image displayed to the user (to choose or draw the tissue)
 *
 * @return      "ok", or "stop macro" if the user cancels
 *
 * @output      nothing (the ROI Manager contains the ROI of the tissue)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 First Analyze Particles
//    2.2 User chooses the ROIs of the tissue
//    2.3 Fill the big holes (Convexify)
//    2.4 Enlarge the ROIs to merge them
//    2.5 Manual drawing if needed
// 3. Functions

var macroNameStr = "getSingleTissueRoi"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, maskTitleStr, refImgTitleStr, widthInt, heightInt;

macro "getSingleTissueRoi" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: getSingleTissueRoi");
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("getSingleTissueRoi: 2 arguments expected (maskTitleStr||refImgTitleStr)");
	maskTitleStr = argArray[0];
	refImgTitleStr = argArray[1];

	selectImage(maskTitleStr);
	getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
	Image.removeScale; // sizes below are in pixels
	if (is("Inverting LUT")) setOption("BlackBackground", false);
	else setOption("BlackBackground", true);
	setObjectColors();
	close("Summary");
	close("Results");

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 First Analyze Particles: get approximately the tissue within multiple ROIs
	roiManager("reset");
	selectImage(maskTitleStr);
	run("Select None");
	run("Analyze Particles...", "size=0-Infinity summarize");
	avrSizeNum = getSummaryValue("Average Size");
	if (isNaN(avrSizeNum)) avrSizeNum = 0;

	roiManager("reset");
	selectImage(maskTitleStr);
	run("Analyze Particles...", "size=" + avrSizeNum + "-Infinity show=Overlay include add");
	close("Summary");
	print(roiManager("count") + " ROI(s) bigger than the average size (" + avrSizeNum + " pixels)");

	if (roiManager("count") >= 10) {
		roiManager("reset");
		drawTissueManually("There are too many ROIs to define the tissue semi-automatically.\nPlease draw it manually.");
		return "ok";
	}

	//------------------------------------------------------------
	// 2.2 Several ROIs: the user chooses the ROI(s) that belong to the tissue
	if (roiManager("count") > 1) {
		roiCountInt = roiManager("count");
		columnsInt = 4;
		rowsInt = Math.floor((roiCountInt / columnsInt) + 1);
		roiNumberArray = newArray(roiCountInt);
		checkArray = newArray(roiCountInt);
		for (r = 0; r < roiCountInt; r++) {
			roiNumberArray[r] = "" + (r + 1);
			checkArray[r] = 0;
			if (roiCountInt >= 5) checkArray[r] = 1; // if many ROIs, all are checked by default
		}

		runMacro(utilsDir + "setTwoImagesLocation.ijm", refImgTitleStr + "||" + maskTitleStr);
		selectImage(maskTitleStr);
		roiManager("Show All with labels");

		Dialog.create("ROI(s) To Keep");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Choose the ROI(s) that belong to the tissue, according to their number.");
		Dialog.addMessage("If no number appears on the Mask image, click on 'Labels' in the ROI Manager window.");
		Dialog.addCheckboxGroup(rowsInt, columnsInt, roiNumberArray, checkArray);
		Dialog.show();

		roiToDeleteArray = newArray();
		deleteCountInt = 0;
		for (r = 0; r < roiCountInt; r++) {
			if (!Dialog.getCheckbox()) { // if the checkbox is not checked, the ROI must be deleted
				roiToDeleteArray[deleteCountInt] = r;
				deleteCountInt++;
			}
		}
		roiManager("Show None");

		if (deleteCountInt == roiCountInt) {
			roiManager("reset");
			drawTissueManually("No ROI was chosen.\nPlease draw the tissue manually.");
			return "ok";
		}
		if (deleteCountInt == 0) {
			print("No ROI to delete");
		} else {
			print(deleteCountInt + " ROI(s) deleted");
			roiManager("select", roiToDeleteArray);
			roiManager("delete");
			roiManager("deselect");
		}
		makeNewMask();
	}

	//------------------------------------------------------------
	// 2.3 If the tissue contains several big holes, try to fill them using Convexify from MorphoLibJ
	roiManager("reset");
	selectImage(maskTitleStr);
	run("Analyze Particles...", "size=" + avrSizeNum + "-Infinity show=Overlay include summarize add");
	if (roiManager("count") > 1) {
		print("Fill the holes with Convexify");
		percRoiNum = getSummaryValue("%Area");
		erodeSizeNum = Math.sqrt(widthInt * heightInt * percRoiNum) * 0.01;
		selectImage(maskTitleStr);
		run("Convexify");
		convexTitleStr = getTitle();
		roiManager("reset");
		selectImage(convexTitleStr);
		run("Analyze Particles...", "size=" + avrSizeNum + "-Infinity add");
		if (roiManager("count") > 0) {
			roiManager("select", 0);
			run("Enlarge...", "enlarge=-" + erodeSizeNum + " pixel");
			roiManager("update");
			close(convexTitleStr);
			selectImage(maskTitleStr);
			roiManager("select", 0);
			setObjectColors();
			roiManager("fill");
		} else {
			close(convexTitleStr);
		}
	}
	close("Summary");

	//------------------------------------------------------------
	// 2.4 If the tissue still contains several ROIs, enlarge them to make them overlap.
	// This allows Analyze Particles to define a single ROI.
	roiManager("reset");
	selectImage(maskTitleStr);
	run("Analyze Particles...", "size=" + avrSizeNum + "-Infinity show=Overlay include add");

	if (roiManager("count") > 1) {
		enlargeCountInt = 0;
		for (k = 0; k < 5; k++) {
			roiCountInt = roiManager("count");
			print(roiCountInt + " ROIs detected: enlarge them of 15 pixels");
			for (r = 0; r < roiCountInt; r++) {
				roiManager("select", r);
				run("Enlarge...", "enlarge=15 pixel");
				roiManager("update");
			}
			enlargeCountInt++;

			roiManager("select", Array.getSequence(roiManager("count")));
			roiManager("Combine");
			roiManager("add");
			roiManager("select", Array.getSequence(roiManager("count") - 1));
			roiManager("delete");
			makeNewMask();
			roiManager("reset");
			selectImage(maskTitleStr);
			run("Analyze Particles...", "size=" + avrSizeNum + "-Infinity show=Overlay include add");
			if (roiManager("count") <= 1) break;
		}

		// After 5 rounds of enlargement, keep the biggest ROI
		if (roiManager("count") > 1) keepBiggestRoi();

		// Shrink the ROI back to its initial size
		if (roiManager("count") == 1) {
			roiManager("select", 0);
			run("Enlarge...", "enlarge=-" + (15 * enlargeCountInt) + " pixel");
			roiManager("update");
		}
	}

	//------------------------------------------------------------
	// 2.5 Manual drawing if needed
	if (roiManager("count") == 0) {
		drawTissueManually("Error during the semi-automatic segmentation of the tissue.\nPlease draw it manually.");
	}
	if (roiManager("count") > 1) keepBiggestRoi();

	roiManager("deselect");
	run("Select None");
	close("Summary");
	close("Results");
	return "ok";

	//===========================================================//
	// 3. Functions

	function makeNewMask() {
		// Replace the mask by a new mask made from the ROIs of the ROI Manager
		close(maskTitleStr);
		newImage(maskTitleStr, "8-bit black", widthInt, heightInt, 1);
		roiManager("select", Array.getSequence(roiManager("count")));
		setForegroundColor(255, 255, 255);
		roiManager("Fill");
		run("Select None");
		// Explicit threshold: the objects are the filled pixels (255). Without it, "Convert to Mask" uses
		// an automatic threshold that takes the most frequent value as background: if the objects cover
		// more than half of the image, the mask is inverted and the ROI becomes the whole image.
		setThreshold(255, 255);
		run("Convert to Mask");
		run("Fill Holes");
		setObjectColors();
	}

	function setObjectColors() {
		// Foreground color = color of the objects (pixels = 255) of the mask, according to its LUT
		selectImage(maskTitleStr);
		if (is("Inverting LUT")) {
			setForegroundColor(0, 0, 0);
			setBackgroundColor(255, 255, 255);
		} else {
			setForegroundColor(255, 255, 255);
			setBackgroundColor(0, 0, 0);
		}
	}

	function getSummaryValue(columnNameStr) {
		// Value of the first row of the "Summary" table created by Analyze Particles
		if (!isOpen("Summary")) return NaN;
		if (Table.size("Summary") == 0) return NaN;
		if (!Table.columnExists(columnNameStr, "Summary")) return NaN;
		return Table.get(columnNameStr, Table.size("Summary") - 1, "Summary");
	}

	function keepBiggestRoi() {
		// Keep only the biggest ROI of the ROI Manager
		biggestIndexInt = 0;
		biggestAreaNum = 0;
		for (r = 0; r < roiManager("count"); r++) {
			roiManager("select", r);
			if (getValue("Area") > biggestAreaNum) {
				biggestAreaNum = getValue("Area");
				biggestIndexInt = r;
			}
		}
		roiToDeleteArray = newArray();
		countInt = 0;
		for (r = 0; r < roiManager("count"); r++) {
			if (r != biggestIndexInt) {
				roiToDeleteArray[countInt] = r;
				countInt++;
			}
		}
		if (countInt > 0) {
			roiManager("select", roiToDeleteArray);
			roiManager("delete");
		}
		print("The biggest ROI is kept");
	}

	function drawTissueManually(messageStr) {
		// Ask the user to draw the tissue on the reference image
		selectImage(refImgTitleStr);
		runMacro(utilsDir + "resetImgView.ijm", refImgTitleStr); // whole image, centered, without zoom
		setTool("freehand");
		run("Select None");
		while (selectionType() == -1) {
			waitForUser(messageStr);
			selectImage(refImgTitleStr);
			if (selectionType() == -1) messageStr = "No selection found on " + refImgTitleStr + ".\nPlease draw the tissue, then click OK.";
		}
		roiManager("reset");
		roiManager("add");
	}
}
