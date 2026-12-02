/**
 * @name        getOrCreateImgDuplicate
 * @location    Fiji/macros/za_library/utils/
 * @description Duplicate an image under a new title, only if an image with this title is not already open.
 *
 * @usage       runMacro(utilsDir + "getOrCreateImgDuplicate.ijm", imgTitle + "||" + duplicateTitleStr);
 *
 * @param imgTitle           title of the image to duplicate
 * @param duplicateTitleStr  title of the duplicated image
 *
 * @return      nothing
 *
 * @output      nothing (a new image may be opened)
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "getOrCreateImgDuplicate"; // name of the macro: shows in the Debug window where the code stopped

macro "getOrCreateImgDuplicate" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: getOrCreateImgDuplicate");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("getOrCreateImgDuplicate: 2 arguments expected (imgTitle||duplicateTitleStr)");
	imgTitle = argArray[0];
	duplicateTitleStr = argArray[1];

	//===========================================================//
	// 2. Main code
	if (!isOpen(duplicateTitleStr)) {
		selectImage(imgTitle);
		run("Select None");
		run("Duplicate...", "title=[" + duplicateTitleStr + "]");
	}
}
