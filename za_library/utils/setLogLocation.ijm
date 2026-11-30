/**
 * @name        setLogLocation
 * @location    Fiji/macros/za_library/utils/
 * @description Move and resize the Log window to its standard location (left column of the screen).
 *              The content of the Log is kept.
 *
 * @usage       runMacro(utilsDir + "setLogLocation.ijm");
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "setLogLocation"; // name of the macro: shows in the Debug window where the code stopped

macro "setLogLocation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: setLogLocation"); // also makes sure that the Log window is open
	utilsDir = getDirectory("macros") + "za_library/utils/";

	//===========================================================//
	// 2. Main code
	runMacro(utilsDir + "setWindowLocationAndSize.ijm", "Log||0||0||20||90");
}
