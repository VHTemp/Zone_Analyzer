/**
 * @name        pickOverlapClass
 * @location    Fiji/macros/za_library/utils/
 * @description Colocalization analysis: pick the overlap factor on the images (see utils/pickOverlapClass.js: the macro
 *              language cannot do it while a dialog is open).
 *                - Cursor on a SOI of the reference channel: its overlap and the color of its class in the status bar.
 *                - Double-click on a SOI: the overlap factor of the dialog is set to the minimum of its class.
 *              Only the slice where these SOI are drawn is used (first slice of a stack).
 *              Call it out of batch mode, before the dialog is shown. It ends when the images are closed.
 *              If JavaScript is not available, nothing is done.
 *
 * @usage       runMacro(utilsDir + "pickOverlapClass.ijm", dialogTitleStr + "||" + channel + "||" + valuesStr + "||" +
 *                       classesStr + "||" + namesStr + "||" + minimumsStr + "||" + imgTitleA + "||" + imgTitleB);
 *
 * @param dialogTitleStr  title of the dialog (its first slider is the overlap factor)
 * @param channel         name of the channel of interest
 * @param valuesStr       overlap (%) of each SOI, separated by "," (same order as the overlay of the first image)
 * @param classesStr      class of each SOI, separated by "," (0: no overlap factor)
 * @param namesStr        name of each class, separated by ","
 * @param minimumsStr     minimum of each class (%), separated by ","
 * @param imgTitles       titles of the images (one argument per image). The overlay of the first image contains only the
 *                        SOI of the reference channel.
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
	if (argArray.length < 7) exit("pickOverlapClass: at least 7 arguments expected (dialogTitle||channel||values||classes||names||minimums||imgTitle...)");
	nameArray = newArray("dialogTitleStr", "channelStr", "valuesStr", "classesStr", "namesStr", "minimumsStr");
	jsStr = "";
	for (a = 0; a < nameArray.length; a++) {
		jsStr = jsStr + "var " + nameArray[a] + " = '" + replace(argArray[a], "'", "\\'") + "';\n"; // ' would end the text
	}
	titlesStr = "";
	for (a = 6; a < argArray.length; a++) {
		if (titlesStr != "") titlesStr = titlesStr + "||";
		titlesStr = titlesStr + replace(argArray[a], "'", "\\'");
	}
	jsStr = jsStr + "var titlesStr = '" + titlesStr + "';\n";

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
