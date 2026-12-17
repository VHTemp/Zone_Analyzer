/**
 * @name        closeAllWindows
 * @location    Fiji/macros/za_library/utils/
 * @description Close all images and all non-image windows (tables, ROI Manager, B&C, Threshold...).
 *              The Log, Debug and Exception windows are kept so that the trace of the analysis
 *              (and of an error) is not lost.
 *
 * @usage       runMacro(utilsDir + "closeAllWindows.ijm");
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "closeAllWindows"; // name of the macro: shows in the Debug window where the code stopped

macro "closeAllWindows" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: closeAllWindows");

	//===========================================================//
	// 2. Main code
	run("Close All");
	windowArray = getList("window.titles");
	for (w = 0; w < windowArray.length; w++) {
		if (windowArray[w] == "Log" || windowArray[w] == "Debug" || windowArray[w] == "Exception") continue;
		close(windowArray[w]);
	}
	// close("Threshold Color") does not close the window of the Color Threshold: it is selected and closed
	if (isOpen("Threshold Color")) {
		selectWindow("Threshold Color");
		run("Close");
	}
	print("All windows/images were closed");
}
