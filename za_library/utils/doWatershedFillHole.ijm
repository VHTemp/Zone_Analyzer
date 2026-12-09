/**
 * @name        doWatershedFillHole
 * @location    Fiji/macros/za_library/utils/
 * @description Apply "Watershed" and/or "Fill Holes" on the current binary image, in the order chosen by the user.
 *              Old spelling "watersheld" (settings saved with previous versions) is still accepted.
 *
 * @usage       runMacro(utilsDir + "doWatershedFillHole.ijm", watershedFillHoleStr);
 *
 * @param watershedFillHoleStr  one of: "none", "watershed", "fill hole", "watershed and then fill hole",
 *                              "fill hole and then watershed" (case does not matter)
 *
 * @return      nothing
 *
 * @output      nothing (the current image is modified)
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "doWatershedFillHole"; // name of the macro: shows in the Debug window where the code stopped

macro "doWatershedFillHole" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: doWatershedFillHole");

	watershedFillHoleStr = toLowerCase(getArgument());
	watershedFillHoleStr = replace(watershedFillHoleStr, "watersheld", "watershed"); // compatibility with old settings

	//===========================================================//
	// 2. Main code
	if (watershedFillHoleStr == "watershed") {
		run("Watershed");
	} else if (watershedFillHoleStr == "fill hole") {
		run("Fill Holes");
	} else if (watershedFillHoleStr == "watershed and then fill hole") {
		run("Watershed");
		run("Fill Holes");
	} else if (watershedFillHoleStr == "fill hole and then watershed") {
		run("Fill Holes");
		run("Watershed");
	}
}
