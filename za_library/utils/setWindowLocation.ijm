/**
 * @name        setWindowLocation
 * @location    Fiji/macros/za_library/utils/
 * @description Move a (non-image) window to a location given in percentage of the screen width and height.
 *
 * @usage       runMacro(utilsDir + "setWindowLocation.ijm", "Log||0||0");
 *
 * @param windowTitleStr     title of the window (e.g. "Log")
 * @param percCoordWidthNum  x position, in % of the screen width
 * @param percCoordHeightNum y position, in % of the screen height
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "setWindowLocation"; // name of the macro: shows in the Debug window where the code stopped

macro "setWindowLocation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: setWindowLocation");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 3) exit("setWindowLocation: 3 arguments expected (windowTitleStr||percCoordWidthNum||percCoordHeightNum)");
	windowTitleStr = argArray[0];
	percCoordWidthNum = parseFloat(argArray[1]);
	percCoordHeightNum = parseFloat(argArray[2]);

	//===========================================================//
	// 2. Main code
	xInt = round((percCoordWidthNum / 100) * screenWidth);
	yInt = round((percCoordHeightNum / 100) * screenHeight);

	scriptStr = "lw = WindowManager.getFrame('" + windowTitleStr + "');\n" +
				"if (lw!=null) {\n" +
				"   lw.setLocation(" + xInt + ", " + yInt + ");\n" +
				"}\n";
	eval("script", scriptStr);
}
