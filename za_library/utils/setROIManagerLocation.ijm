/**
 * @name        setROIManagerLocation
 * @location    Fiji/macros/za_library/utils/
 * @description Open the ROI Manager if needed and move it to its standard location.
 *              The ROIs already present in the ROI Manager are kept.
 *
 * @usage       runMacro(utilsDir + "setROIManagerLocation.ijm");
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "setROIManagerLocation"; // name of the macro: shows in the Debug window where the code stopped

macro "setROIManagerLocation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: setROIManagerLocation");

	//===========================================================//
	// 2. Main code
	if (!isOpen("ROI Manager")) run("ROI Manager...");
	selectWindow("ROI Manager");
	setLocation(0.85 * screenWidth, 0.60 * screenHeight);
}
