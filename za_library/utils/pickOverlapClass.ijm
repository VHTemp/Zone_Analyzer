/**
 * @name        pickOverlapClass
 * @location    Fiji/macros/za_library/utils/
 * @description Colocalization analysis: pick the overlap factor on the merge (see utils/pickOverlapClass.js: the macro
 *              language cannot do it while a dialog is open).
 *                - Cursor on a SOI of the reference channel: its overlap and the color of its class in the status bar.
 *                - Double-click on a SOI: the overlap factor of the dialog is set to the minimum of its class.
 *              Only the first slice of the image is used (the SOI are drawn on it).
 *              Call it out of batch mode, before the dialog is shown. It ends when the image is closed.
 *              If JavaScript is not available, nothing is done.
 *
 * @usage       runMacro(utilsDir + "pickOverlapClass.ijm", dialogTitleStr + "||" + channel + "||" + valuesStr + "||" +
 *                       classesStr + "||" + namesStr + "||" + minimumsStr + "||" + imgTitleStr);
 *
 * @param dialogTitleStr  title of the dialog (its first slider is the overlap factor)
 * @param channel         name of the channel of interest
 * @param valuesStr       overlap (%) of each SOI, separated by "," (same order as the overlay of the image)
 * @param classesStr      class of each SOI, separated by "," (index in namesStr and minimumsStr)
 * @param namesStr        name of each class, separated by ","
 * @param minimumsStr     minimum of each class (%), separated by ","
 * @param imgTitleStr     title of the image (merge); its overlay contains only these SOI
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "pickOverlapClass"; // name of the macro: shows in the Debug window where the code stopped

macro "pickOverlapClass" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: pickOverlapClass");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 7) exit("pickOverlapClass: 7 arguments expected (dialogTitle||channel||values||classes||names||minimums||imgTitle)");
	nameArray = newArray("dialogTitleStr", "channelStr", "valuesStr", "classesStr", "namesStr", "minimumsStr", "imgTitleStr");
	jsStr = "";
	for (a = 0; a < nameArray.length; a++) {
		jsStr = jsStr + "var " + nameArray[a] + " = '" + replace(argArray[a], "'", "\\'") + "';\n"; // ' would end the text
	}

	//===========================================================//
	// 2. Main code
	// JavaScript available? (Fiji: yes)
	eval("script", "Java.type('ij.IJ').setProperty('ZoneAnalyzer.javaScript', 'ok');");
	if (call("ij.IJ.getProperty", "ZoneAnalyzer.javaScript") != "ok") {
		print("pickOverlapClass: JavaScript not available, the overlap factor cannot be picked on the images");
	} else {
		jsStr = jsStr + File.openAsString(utilsDir + "pickOverlapClass.js");
		errorStr = eval("script", jsStr);
		if (startsWith(errorStr, "ok") == 0) print("pickOverlapClass: " + errorStr);
	}
}
