/**
 * @name        setThresholdLocation
 * @location    Fiji/macros/za_library/utils/
 * @description Open (or re-open) the Threshold window and move it to its standard location.
 *
 * @usage       runMacro(utilsDir + "setThresholdLocation.ijm");
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "setThresholdLocation"; // name of the macro: shows in the Debug window where the code stopped

macro "setThresholdLocation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: setThresholdLocation");

	//===========================================================//
	// 2. Main code
	close("Threshold");
	run("Threshold...");
	selectWindow("Threshold");
	setLocation(0.67 * screenWidth, 0.60 * screenHeight);
}
