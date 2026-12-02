/**
 * @name        setWindowLocationAndSize
 * @location    Fiji/macros/za_library/utils/
 * @description Move and resize a (non-image) window. Position and size are given in percentage of the screen.
 *
 * @usage       runMacro(utilsDir + "setWindowLocationAndSize.ijm", "Log||0||0||20||90");
 *
 * @param windowTitleStr     title of the window (e.g. "Log")
 * @param percCoordWidthNum  x position, in % of the screen width
 * @param percCoordHeightNum y position, in % of the screen height
 * @param percSizeWidthNum   width of the window, in % of the screen width
 * @param percSizeHeightNum  height of the window, in % of the screen height
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "setWindowLocationAndSize"; // name of the macro: shows in the Debug window where the code stopped

macro "setWindowLocationAndSize" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: setWindowLocationAndSize");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 5) exit("setWindowLocationAndSize: 5 arguments expected (windowTitleStr||x||y||width||height)");
	windowTitleStr = argArray[0];
	percCoordWidthNum = parseFloat(argArray[1]);
	percCoordHeightNum = parseFloat(argArray[2]);
	percSizeWidthNum = parseFloat(argArray[3]);
	percSizeHeightNum = parseFloat(argArray[4]);

	//===========================================================//
	// 2. Main code
	xInt = round((percCoordWidthNum / 100) * screenWidth);
	yInt = round((percCoordHeightNum / 100) * screenHeight);
	widthInt = round((percSizeWidthNum / 100) * screenWidth);
	heightInt = round((percSizeHeightNum / 100) * screenHeight);

	scriptStr = "lw = WindowManager.getFrame('" + windowTitleStr + "');\n" +
				"if (lw!=null) {\n" +
				"   lw.setLocation(" + xInt + ", " + yInt + ");\n" +
				"   lw.setSize(" + widthInt + ", " + heightInt + ");\n" +
				"}\n";
	eval("script", scriptStr);
}
