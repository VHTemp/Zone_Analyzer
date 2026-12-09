/**
 * @name        setImgLocation
 * @location    Fiji/macros/za_library/utils/
 * @description Move and resize the current image (or the image given as argument) to the standard image location.
 *
 * @usage       runMacro(utilsDir + "setImgLocation.ijm");
 *              runMacro(utilsDir + "setImgLocation.ijm", imgTitle);
 *
 * @param imgTitle  (optional) title of the image to move. If empty, the current image is moved.
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "setImgLocation"; // name of the macro: shows in the Debug window where the code stopped

macro "setImgLocation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: setImgLocation");

	imgTitle = getArgument();

	//===========================================================//
	// 2. Main code
	if (nImages == 0) exit;
	if (imgTitle != "") selectImage(imgTitle);
	setLocation(0.20 * screenWidth, 0 * screenHeight, 0.40 * screenWidth, 0.90 * screenHeight);
}
