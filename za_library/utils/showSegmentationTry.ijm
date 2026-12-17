/**
 * @name        showSegmentationTry
 * @location    Fiji/macros/za_library/utils/
 * @description Show the result of a try of segmentation (threshold, Analyze Particles), so that the user can check it:
 *                - image to compare (e.g. <channel>_brightness): outlines of the new try (ROI Manager), in orange
 *                - result image (mask): outlines of the previous try in cyan (if any), and of the new try in orange
 *              The two images take the whole image zone of the screen (side by side, see tileImages) and are
 *              synchronized (zoom, position, cursor: see synchronizeImages). The other images (previous steps) are
 *              put behind the first window. The outlines are drawn in the overlay
 *              of the images, without labels. The ROI Manager keeps the ROIs of the new try.
 *              After the dialog of the check: runMacro(utilsDir + "synchronizeImages.ijm", "stop").
 *
 * @usage       runMacro(utilsDir + "showSegmentationTry.ijm", imgToCompareStr + "||" + maskTitleStr + "||" + previousZipPath);
 *
 * @param imgToCompareStr  title of the image on which the new outlines are shown (signal)
 * @param maskTitleStr     title of the result image (mask) on which the new and the previous outlines are shown
 * @param previousZipPath  ROIs of the previous try (.zip), "none" for the first try, "empty" if the previous try
 *                         found no ROI
 *
 * @return      nothing
 *
 * @output      getDirectory("temp")/za_newTry.zip (ROIs of the new try, temporary)
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "showSegmentationTry"; // name of the macro: shows in the Debug window where the code stopped

macro "showSegmentationTry" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: showSegmentationTry");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 3) exit("showSegmentationTry: 3 arguments expected (imgToCompareStr||maskTitleStr||previousZipPath)");
	imgToCompareStr = argArray[0];
	maskTitleStr = argArray[1];
	previousZipPath = argArray[2];
	newZipPath = getDirectory("temp") + "za_newTry.zip";

	//===========================================================//
	// 2. Main code
	runMacro(utilsDir + "synchronizeImages.ijm", "stop"); // the windows can be moved
	selectImage(maskTitleStr);
	lineWidthInt = maxOf(1, round(maxOf(getWidth(), getHeight()) / 2000));
	newCountInt = roiManager("count");
	if (File.exists(newZipPath)) File.delete(newZipPath);
	if (newCountInt > 0) {
		roiManager("deselect");
		roiManager("save", newZipPath);
	}

	// Previous try (cyan) on the mask
	selectImage(maskTitleStr);
	run("Remove Overlay");
	if (previousZipPath != "none" && previousZipPath != "empty" && File.exists(previousZipPath)) {
		roiManager("reset");
		roiManager("open", previousZipPath);
		runMacro(utilsDir + "drawRoisOnOverlay.ijm", maskTitleStr + "||cyan||" + lineWidthInt + "||0");
	}

	// New try (orange) on the mask and on the image to compare; the ROI Manager keeps the new ROIs
	roiManager("reset");
	if (newCountInt > 0) roiManager("open", newZipPath);
	runMacro(utilsDir + "drawRoisOnOverlay.ijm", maskTitleStr + "||orange||" + lineWidthInt + "||0");
	runMacro(utilsDir + "drawRoisOnOverlay.ijm", imgToCompareStr + "||orange||" + lineWidthInt + "||1");

	// The two images in the whole image zone, synchronized; the other images (previous steps) are put behind the first
	// window; the image to compare is the active image
	runMacro(utilsDir + "tileImages.ijm", "0||0||65||90||" + imgToCompareStr + "||" + maskTitleStr);
	selectImage(imgToCompareStr);
	getLocationAndSize(xInt, yInt, widthInt, heightInt);
	imgArray = getList("image.titles");
	for (i = 0; i < imgArray.length; i++) {
		if (imgArray[i] == imgToCompareStr || imgArray[i] == maskTitleStr) continue;
		selectImage(imgArray[i]);
		setLocation(xInt, yInt, widthInt, heightInt);
	}
	selectImage(maskTitleStr);
	selectImage(imgToCompareStr);
	runMacro(utilsDir + "synchronizeImages.ijm", "start||" + imgToCompareStr + "||" + maskTitleStr);
	selectImage(imgToCompareStr);
	roiManager("Show None");
}
