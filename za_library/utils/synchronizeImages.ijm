/**
 * @name        synchronizeImages
 * @location    Fiji/macros/za_library/utils/
 * @description Synchronize the windows of some images, as in Segmentation Viewer (see utils/synchronizeWindows.js:
 *              the macro language cannot do it): size and location of the windows kept (a zoom no longer enlarges a
 *              window), same zoom and same position in all the windows (also with the mouse wheel), cursor
 *              synchronized (Analyze > Tools > Synchronize Windows). Or stop the synchronization.
 *              Stop it before moving the windows again (setMultipleImagesLocation...), otherwise they are put back at
 *              their place. It also stops by itself when the macro is no longer running.
 *              If JavaScript is not available, nothing is done.
 *
 * @usage       runMacro(utilsDir + "synchronizeImages.ijm", "start||" + imgTitleA + "||" + imgTitleB);
 *              runMacro(utilsDir + "synchronizeImages.ijm", "stop");
 *
 * @param actionStr  "start" (synchronize the images given) or "stop"
 * @param imgTitles  ("start") titles of the images (one argument per image), shown out of batch mode
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "synchronizeImages"; // name of the macro: shows in the Debug window where the code stopped

macro "synchronizeImages" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: synchronizeImages");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 1) exit("synchronizeImages: 1 argument expected at least (start||imgTitle... or stop)");
	actionStr = toLowerCase(argArray[0]);
	titlesStr = "";
	for (a = 1; a < argArray.length; a++) {
		if (!isOpen(argArray[a])) continue;
		if (titlesStr != "") titlesStr = titlesStr + "||";
		titlesStr = titlesStr + replace(argArray[a], "'", "\\\\'"); // ' would end the text of the JavaScript
	}

	//===========================================================//
	// 2. Main code
	// JavaScript available? (Fiji: yes)
	eval("script", "Java.type('ij.IJ').setProperty('ZoneAnalyzer.javaScript', 'ok');");
	if (call("ij.IJ.getProperty", "ZoneAnalyzer.javaScript") != "ok") {
		print("synchronizeImages: JavaScript not available, the windows are not synchronized");
	} else if (actionStr == "start" && titlesStr != "") {
		isToolOpen = isOpen("Synchronize Windows");
		jsStr = "var keepInt = 1; var syncInt = 1; var titlesStr = '" + titlesStr + "';\n";
		jsStr = jsStr + File.openAsString(utilsDir + "synchronizeWindows.js");
		eval("script", jsStr);
		if (!isToolOpen && isOpen("Synchronize Windows")) runMacro(utilsDir + "setWindowLocation.ijm", "Synchronize Windows||67||45");
	} else {
		// stop: timer and tool Synchronize Windows (the windows can be moved and resized again)
		jsStr = "var keepInt = 0; var syncInt = 0; var titlesStr = '';\n";
		jsStr = jsStr + File.openAsString(utilsDir + "synchronizeWindows.js");
		eval("script", jsStr);
	}
}
