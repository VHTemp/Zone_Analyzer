/**
 * @name        setBCLocation
 * @location    Fiji/macros/za_library/utils/
 * @description Open (or re-open) the Brightness/Contrast window and move it to its standard location.
 *
 * @usage       runMacro(utilsDir + "setBCLocation.ijm");
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "setBCLocation"; // name of the macro: shows in the Debug window where the code stopped

macro "setBCLocation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: setBCLocation");

	//===========================================================//
	// 2. Main code
	close("B&C");
	run("Brightness/Contrast...");
	selectWindow("B&C");
	setLocation(0.60 * screenWidth, 0.60 * screenHeight);
}
