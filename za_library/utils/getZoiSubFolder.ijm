/**
 * @name        getZoiSubFolder
 * @location    Fiji/macros/za_library/utils/
 * @description Check whether several sub-folder exist in the zoi directory. 
 *              If yes, user is invited to choose one. 
 *              If there is a single sub-folder, it is automatically chosen.
 *              If there is no folder, exit the macro.
 *              zoiDir will be updated as zoiDir+subfolder
 *              Note: macro does not check whether zoiDir is empty or not.
 *
 * @usage       zoiDir = runMacro(utilsDir + "getZoiSubFolder", zoiDir);
 *
 * @param zoiDir  full path of the directory to ZOI (e.g. parent/ZOI/)
 *
 * @return      updated directory to subfolder of ZOI or [aborted] is no subfolder.
 *
 * @output      Nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "getZoiSubFolder"; // name of the macro: shows in the Debug window where the code stopped

macro "getZoiSubFolder" {
	// 1. Initialization
	print("call: getZoiSubFolder");
	zoiDir = getArgument();
	zoiArray = getFileList(zoiDir);
	
	// 2. Main code
	
	/// Ask user to choose one segmenter folder.
	if (zoiArray.length > 1) {
		Dialog.create("Choose A Zone Of Interest");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("The images were segmented with several segmenters,\nso several types of zones of interest were defined.");
		Dialog.addChoice("Which one do you want to use?", zoiArray);
		Dialog.show();
		segmenterStr = Dialog.getChoice();
	} else if (zoiArray.length == 1) {
		segmenterStr = zoiArray[0];
	} else {
		exit;
	}
	zoiDir = zoiDir + segmenterStr + "/";
	
	/// Check whether the chosen ZOI subfolder contains the ZOIs of the images
	zoiFileArray = getFileList(zoiDir);
	if (zoiFileArray.length == 0) { showStopMessage(segmenterStr + " folder is empty"); return "stop macro"; }
	if (zoiFileArray.length != imgArray.length) {
		if (!askUserContinue("Some images were not segmented for the zone " + segmenterStr + ".",
							 "Only images for which a ZOI file is found will be analyzed.")) return "stop macro";
	}
	print("Zone of Interest chosen: " + segmenterStr);
	print("Directory of ZOI folder: " + zoiDir);
	print("Number of files: " + zoiFileArray.length);
	
	return zoiDir
}
