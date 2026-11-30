/**
 * @name        setMultipleImagesLocation
 * @location    Fiji/macros/za_library/utils/
 * @description Move and resize all open images to the standard image location (images are stacked on each other).
 *              The image that was active before the call stays active.
 *
 * @usage       runMacro(utilsDir + "setMultipleImagesLocation.ijm");
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "setMultipleImagesLocation"; // name of the macro: shows in the Debug window where the code stopped

macro "setMultipleImagesLocation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: setMultipleImagesLocation");

	//===========================================================//
	// 2. Main code
	if (nImages == 0) exit;
	activeImgIdInt = getImageID();
	imgArray = getList("image.titles");
	for (i = 0; i < imgArray.length; i++) {
		selectImage(imgArray[i]);
		setLocation(0.20 * screenWidth, 0 * screenHeight, 0.40 * screenWidth, 0.90 * screenHeight);
	}
	selectImage(activeImgIdInt);
}
