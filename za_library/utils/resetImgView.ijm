/**
 * @name        resetImgView
 * @location    Fiji/macros/za_library/utils/
 * @description Reset the view of the current image (or the image given as argument) at the beginning of a step:
 *              remove the zoom chosen by the user (Image > Zoom > Original Scale), then move and resize the image
 *              to the standard image location (setImgLocation). The whole image is visible again, centered.
 *              Note: setImgLocation alone keeps the zoomed area of the image.
 *
 * @usage       runMacro(utilsDir + "resetImgView.ijm");
 *              runMacro(utilsDir + "resetImgView.ijm", imgTitle);
 *
 * @param imgTitle  (optional) title of the image. If empty, the current image is used.
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "resetImgView"; // name of the macro: shows in the Debug window where the code stopped

macro "resetImgView" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: resetImgView");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	imgTitle = getArgument();

	//===========================================================//
	// 2. Main code
	if (nImages == 0) exit;
	if (imgTitle != "") selectImage(imgTitle);
	imgTitle = getTitle();
	run("Original Scale"); // remove the zoom of the user: the whole image is displayed again
	runMacro(utilsDir + "setImgLocation.ijm", imgTitle);
}
