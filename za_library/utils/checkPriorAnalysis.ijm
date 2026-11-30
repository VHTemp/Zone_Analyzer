/**
 * @name        checkPriorAnalysis
 * @location    Fiji/macros/za_library/utils/
 * @description Used by the analysis scripts before quantification:
 *                - define the folders of the project (parent, za_setting, SOI, ZOI, Quantification)
 *                - check that the SOI and ZOI folders exist and are not empty
 *                - ask which ZOI (segmenter) must be used if several were defined
 *                - warn the user if some images were not segmented
 *
 * @usage       retStr = runMacro(utilsDir + "checkPriorAnalysis.ijm", imgDir);
 *              if (retStr == "stop macro" || retStr == "[aborted]") exit;
 *              dirArray = split(retStr, "(\\|\\|)");
 *
 * @param imgDir  folder containing the images
 *
 * @return      parentDir||settingDir||soiDir||zoiDir||quantifDir (zoiDir includes the chosen segmenter),
 *              or "stop macro" if a folder is missing or if the user stops
 *
 * @output      the Quantification folder is created if it does not exist
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions

var macroNameStr = "checkPriorAnalysis"; // name of the macro: shows in the Debug window where the code stopped

macro "checkPriorAnalysis" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: checkPriorAnalysis");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	imgDir = getArgument();
	imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
	parentDir = File.getParent(imgDir) + "/";
	settingDir = parentDir + "za_setting/";

	//===========================================================//
	// 2. Main code

	// Check whether the SOI folder exists, is empty or not, and whether all images have a SOI folder
	soiDir = parentDir + "SOI/";
	if (!File.exists(soiDir)) { showStopMessage("The parent folder " + parentDir + " does not contain a SOI folder"); return "stop macro"; }
	soiArray = getSubFolderList(soiDir);
	if (soiArray.length == 0) { showStopMessage("SOI folder in " + parentDir + " is empty"); return "stop macro"; }
	if (imgArray.length != soiArray.length) {
		if (!askUserContinue("Some images were not segmented for any channel (no folder in SOI).",
							 "Only images for which a SOI folder is found will be analyzed.")) return "stop macro";
	}
	print("Directory of SOI folder: " + soiDir);
	print("Number of folders: " + soiArray.length);

	// Check whether the ZOI folder exists, is empty or not
	zoiDir = parentDir + "ZOI/";
	if (!File.exists(zoiDir)) { showStopMessage("The parent folder " + parentDir + " does not contain a ZOI folder"); return "stop macro"; }
	zoiArray = getSubFolderList(zoiDir);
	if (zoiArray.length == 0) { showStopMessage("ZOI folder in " + parentDir + " is empty"); return "stop macro"; }

	// If several ZOI folders are found, ask which one to use
	if (zoiArray.length > 1) {
		Dialog.create("Choose A Zone Of Interest");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("The images were segmented with several segmenters,\nso several types of zones of interest were defined.");
		Dialog.addChoice("Which one do you want to use?", zoiArray);
		Dialog.show();
		segmenterStr = Dialog.getChoice();
	} else {
		segmenterStr = zoiArray[0];
	}
	zoiDir = zoiDir + segmenterStr + "/";

	// Check whether the chosen ZOI folder contains the ZOIs of the images
	zoiFileArray = getFileList(zoiDir);
	if (zoiFileArray.length == 0) { showStopMessage(segmenterStr + " folder is empty"); return "stop macro"; }
	if (zoiFileArray.length != imgArray.length) {
		if (!askUserContinue("Some images were not segmented for the zone " + segmenterStr + ".",
							 "Only images for which a ZOI file is found will be analyzed.")) return "stop macro";
	}
	print("Zone of Interest chosen: " + segmenterStr);
	print("Directory of ZOI folder: " + zoiDir);
	print("Number of files: " + zoiFileArray.length);

	// Check whether the SOI folder and the ZOI folder have the same number of images
	if (soiArray.length != zoiFileArray.length) {
		if (soiArray.length > zoiFileArray.length) messageStr = "There are more images segmented for the Signal than for the Zone.";
		else messageStr = "There are more images segmented for the Zone than for the Signal.";
		if (!askUserContinue("The numbers of images in the SOI folder and in the ZOI folder are different.\n" + messageStr,
							 "Only images for which a SOI and a ZOI file are found will be analyzed.")) return "stop macro";
	}

	// Check whether the Quantification folder exists
	quantifDir = parentDir + "Quantification/";
	if (!File.exists(quantifDir)) File.makeDirectory(quantifDir);

	retStr = parentDir + "||" + settingDir + "||" + soiDir + "||" + zoiDir + "||" + quantifDir;
	return retStr;

	//===========================================================//
	// 3. Functions

	function getSubFolderList(dir) {
		// Return the name of the sub-folders (without the final separator), except the ProbaMaps folder
		fileArray = getFileList(dir);
		folderArray = newArray();
		countInt = 0;
		for (f = 0; f < fileArray.length; f++) {
			if (!File.isDirectory(dir + fileArray[f])) continue;
			nameStr = replace(fileArray[f], "/", "");
			nameStr = replace(nameStr, "\\", "");
			if (nameStr == "ProbaMaps") continue;
			folderArray[countInt] = nameStr;
			countInt++;
		}
		return folderArray;
	}

	function askUserContinue(warningStr, noteStr) {
		// Return 1 if the user wants to continue, 0 otherwise
		Dialog.create("Warning");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage(warningStr);
		Dialog.addChoice("What do you want to do?", newArray("Continue", "Stop Macro"));
		Dialog.addMessage("");
		Dialog.addMessage(noteStr);
		Dialog.show();
		if (toLowerCase(Dialog.getChoice()) == "continue") return 1;
		print("The user stopped the macro");
		return 0;
	}

	function showStopMessage(messageStr) {
		// Explain to the user why the macro stops
		print("checkPriorAnalysis: " + messageStr);
		showMessage("Zone Analyzer", messageStr);
	}
}
