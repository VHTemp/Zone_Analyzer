/**
 * @name        filterRoisByArea
 * @location    Fiji/macros/za_library/utils/
 * @description Run "Analyze Particles" on a mask image, add all particles to the ROI Manager,
 *              then delete the ROIs that have an area smaller than minAreaNum (in calibrated units).
 *
 * @usage       deletedCountStr = runMacro(utilsDir + "filterRoisByArea.ijm", maskTitleStr + "||" + minAreaNum);
 *
 * @param maskTitleStr  title of the binary (mask) image
 * @param minAreaNum    minimal area of the ROIs to keep (calibrated unit^2)
 *
 * @return      number of deleted ROIs (as a string), or "-1" if Analyze Particles did not find any particle
 *
 * @output      nothing (the ROI Manager is modified)
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "filterRoisByArea"; // name of the macro: shows in the Debug window where the code stopped

macro "filterRoisByArea" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: filterRoisByArea");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("filterRoisByArea: 2 arguments expected (maskTitleStr||minAreaNum)");
	maskTitleStr = argArray[0];
	minAreaNum = parseFloat(argArray[1]);

	//===========================================================//
	// 2. Main code
	roiManager("reset");
	selectImage(maskTitleStr);
	run("Select None");
	run("Analyze Particles...", "  show=Overlay add");

	roiCountInt = roiManager("count");
	if (roiCountInt == 0) {
		print("filterRoisByArea: Analyze Particles did not return any region of interest");
		return "-1";
	}

	// Find all ROIs with an area smaller than minAreaNum
	smallRoiIndexArray = newArray();
	smallRoiCountInt = 0;
	for (r = 0; r < roiCountInt; r++) {
		roiManager("select", r);
		if (getValue("Area") < minAreaNum) {
			smallRoiIndexArray[smallRoiCountInt] = r;
			smallRoiCountInt++;
		}
	}
	roiManager("deselect");
	run("Select None");

	if (smallRoiCountInt == 0) {
		print("filterRoisByArea: no ROI with an area smaller than " + minAreaNum);
		return "0";
	}
	print("filterRoisByArea: " + smallRoiCountInt + " ROIs deleted with an area smaller than " + minAreaNum);
	roiManager("select", smallRoiIndexArray);
	roiManager("delete");
	smallRoiCountStr = "" + smallRoiCountInt;
	return smallRoiCountStr;
}
