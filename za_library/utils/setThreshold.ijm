/**
 * @name        setThreshold
 * @location    Fiji/macros/za_library/utils/
 * @description Set the threshold of the current image, either with an automatic method or with manual min/max values.
 *
 * @usage       runMacro(utilsDir + "setThreshold.ijm", thresholdMethodStr + "||" + minThresholdNum + "||" + maxThresholdNum + "||" + isDarkBackground);
 *
 * @param thresholdMethodStr  automatic method (e.g. "Otsu", "IsoData") or "Manual"
 * @param minThresholdNum     minimal threshold (used only with "Manual")
 * @param maxThresholdNum     maximal threshold (used only with "Manual")
 * @param isDarkBackground    1 if the background is dark, 0 otherwise
 *
 * @return      nothing
 *
 * @output      nothing (the threshold of the current image is set)
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "setThreshold"; // name of the macro: shows in the Debug window where the code stopped

macro "setThreshold" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: setThreshold");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 4) exit("setThreshold: 4 arguments expected (method||min||max||isDarkBackground)");
	thresholdMethodStr = argArray[0];
	minThresholdNum = parseFloat(argArray[1]);
	maxThresholdNum = parseFloat(argArray[2]);
	isDarkBackground = parseInt(argArray[3]);
	if (isNaN(isDarkBackground)) isDarkBackground = 0;

	//===========================================================//
	// 2. Main code
	resetThreshold;
	if (toLowerCase(thresholdMethodStr) != "manual") {
		if (isDarkBackground == 1) {
			setAutoThreshold(thresholdMethodStr + " dark");
		} else {
			setAutoThreshold(thresholdMethodStr);
		}
	} else {
		if (isDarkBackground == 1) {
			setAutoThreshold("Default dark");
		} else {
			setAutoThreshold("Default");
		}
		setThreshold(minThresholdNum, maxThresholdNum);
	}
}
