/**
 * @name        drawRoisOnOverlay
 * @location    Fiji/macros/za_library/utils/
 * @description Add the outlines of all the ROIs of the ROI Manager to the overlay of an image, in one color, without
 *              labels (the ROI Manager is not changed). The overlay can first be removed.
 *              run("From ROI Manager") is not used: it fails if the user closed the ROI Manager window.
 *              The batch mode is used while the outlines are added (the image is not redrawn for each ROI: faster with
 *              many ROIs), unless the caller is already in batch mode.
 *
 * @usage       runMacro(utilsDir + "drawRoisOnOverlay.ijm", imgTitle + "||orange||" + lineWidthInt + "||1");
 *
 * @param imgTitle       title of the image
 * @param colorStr       color of the outlines (e.g. "orange", "cyan", "#FF8000")
 * @param lineWidthInt   width of the outlines (pixels)
 * @param isOverlayReset 1: the overlay of the image is removed first; 0: the outlines are added to it
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "drawRoisOnOverlay"; // name of the macro: shows in the Debug window where the code stopped

macro "drawRoisOnOverlay" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: drawRoisOnOverlay");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 4) exit("drawRoisOnOverlay: 4 arguments expected (imgTitle||colorStr||lineWidthInt||isOverlayReset)");
	imgTitle = argArray[0];
	colorStr = argArray[1];
	lineWidthInt = parseInt(argArray[2]);
	if (isNaN(lineWidthInt) || lineWidthInt < 1) lineWidthInt = 1;
	isOverlayReset = 0;
	if (parseInt(argArray[3]) == 1) isOverlayReset = 1;

	//===========================================================//
	// 2. Main code
	if (!isOpen(imgTitle)) exit("drawRoisOnOverlay: image not found: " + imgTitle);
	isBatchModeOn = is("Batch Mode");
	if (!isBatchModeOn) setBatchMode(true);
	selectImage(imgTitle);
	if (isOverlayReset) run("Remove Overlay");
	for (r = 0; r < roiManager("count"); r++) {
		roiManager("select", r);
		Overlay.addSelection(colorStr, lineWidthInt);
	}
	roiManager("deselect");
	run("Select None");
	if (!isBatchModeOn) setBatchMode(false);
	roiManager("Show None");
}
