/**
 * @name        setTwoImagesLocation
 * @location    Fiji/macros/za_library/utils/
 * @description Display two images one above the other in the image area (top half / bottom half),
 *              so that the user can compare them (e.g. original image and mask).
 *
 * @usage       runMacro(utilsDir + "setTwoImagesLocation.ijm", topImgTitleStr + "||" + bottomImgTitleStr);
 *
 * @param topImgTitleStr     title of the image displayed in the top half
 * @param bottomImgTitleStr  title of the image displayed in the bottom half
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "setTwoImagesLocation"; // name of the macro: shows in the Debug window where the code stopped

macro "setTwoImagesLocation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: setTwoImagesLocation");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("setTwoImagesLocation: 2 arguments expected (topImgTitleStr||bottomImgTitleStr)");
	topImgTitleStr = argArray[0];
	bottomImgTitleStr = argArray[1];

	//===========================================================//
	// 2. Main code
	if (isOpen(topImgTitleStr)) {
		selectImage(topImgTitleStr);
		setLocation(0.20 * screenWidth, 0 * screenHeight, 0.35 * screenWidth, 0.45 * screenHeight);
	}
	if (isOpen(bottomImgTitleStr)) {
		selectImage(bottomImgTitleStr);
		setLocation(0.20 * screenWidth, 0.50 * screenHeight, 0.35 * screenWidth, 0.45 * screenHeight);
	}
}
