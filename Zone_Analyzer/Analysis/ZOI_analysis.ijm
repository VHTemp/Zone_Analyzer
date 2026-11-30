/**
 * @name        ZOI_analysis
 * @location    Fiji/plugins/Zone_Analyzer/Analysis/
 * @description Script of the Zone Analyzer menu used to measure the area of the Zones Of Interest (ZOI) of each image
 *              (calibrated unit), and the percentage of each zone relative to the total area of the zones of the image.
 *
 * @usage       Plugins > Zone Analyzer > Analysis > ZOI analysis
 *                1. Choose the folder containing the images.
 *                2. If several types of ZOI exist (several segmenters), choose one.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      Quantification/zoi_area/<segmenter>_zoi_area.csv : one row per zone and per image
 *              (image, zone, area, unit, total_area, perc_area)
 *              HOW_TO_CITE.txt
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Input folder
//    2.2 Choice of the ZOI
//    2.3 Measure of the zones of each image
//    2.4 Final table
// 3. Functions

var macroNameStr = "ZOI_analysis"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;

macro "ZOI_analysis" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	retStr = runMacro(coreDir + "setupEnvironment.ijm", "ZOI analysis");
	print("call: ZOI_analysis");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Input folder
	Dialog.create("Input Directory");
	Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
	Dialog.addMessage("#### Measure the Zones Of Interest ####");
	Dialog.addMessage("This macro measures the area of the Zones Of Interest (ZOI).");
	Dialog.addMessage("");
	Dialog.addDirectory("Select the folder containing the images:", "");
	Dialog.show();
	imgDir = Dialog.getString();
	if (imgDir == "") stopMacro("Please select the folder containing the images.");
	if (!endsWith(imgDir, "/") && !endsWith(imgDir, "\\")) imgDir = imgDir + "/";

	retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||ZOI_analysis||imagej");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
	parentDir = File.getParent(imgDir) + "/";
	imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
	quantifDir = runMacro(utilsDir + "ensureDirectory.ijm", "zoi_area||" + parentDir + "Quantification/");

	//------------------------------------------------------------
	// 2.2 Choice of the ZOI (one sub-folder per segmenter in the ZOI folder)
	print("Get ZOI...");
	zoiRootDir = parentDir + "ZOI/";
	zoiArray = getSubFolderList(zoiRootDir);
	if (zoiArray.length == 0) stopMacro("No ZOI found in " + zoiRootDir + "\nPlease define the ZOI first (ZOI segmentation).");
	if (zoiArray.length > 1) {
		print("Several ZOI found: the user chooses the ZOI to analyze");
		Dialog.create("Choose A ZOI");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Several types of ZOI were found.");
		Dialog.addChoice("Which one do you want to analyze?", zoiArray);
		Dialog.show();
		zoiNameStr = Dialog.getChoice();
	} else {
		zoiNameStr = zoiArray[0];
		print("Only one ZOI found");
	}
	print(zoiNameStr + " will be analyzed");
	zoiDir = zoiRootDir + zoiNameStr + "/";

	// Number of images with a ZOI
	zoiCountInt = 0;
	for (i = 0; i < imgArray.length; i++) {
		if (File.exists(zoiDir + imgArray[i] + ".zip")) zoiCountInt++;
	}
	if (zoiCountInt == 0) stopMacro("No ZOI found for these images in " + zoiDir);
	if (zoiCountInt != imgArray.length) {
		Dialog.create("Different Number Of Images And ZOI");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("The number of images and the number of images with a ZOI are different.");
		Dialog.addMessage("");
		Dialog.addMessage("Number of images: " + imgArray.length + " (in " + imgDir + ")");
		Dialog.addMessage("Number of images with a ZOI: " + zoiCountInt + " (in " + zoiDir + ")");
		Dialog.addMessage("");
		Dialog.addMessage("Only the images with a ZOI will be analyzed.");
		Dialog.addChoice("What do you want to do?", newArray("Continue", "Stop Macro"), "Continue");
		Dialog.show();
		if (toLowerCase(Dialog.getChoice()) != "continue") stopMacro("");
	}

	//------------------------------------------------------------
	// 2.3 Measure of the zones of each image
	setBatchMode(true);
	finalImgArray = newArray();
	finalZoneArray = newArray();
	finalAreaArray = newArray();
	finalUnitArray = newArray();
	finalTotAreaArray = newArray();
	finalPercTotAreaArray = newArray();
	rowCountInt = 0;

	for (i = 0; i < imgArray.length; i++) {
		print("-----------------------------------------------------------------");
		print("Progression... " + i + " out of " + imgArray.length + " done...");
		imgTitle = imgArray[i];
		if (!File.exists(zoiDir + imgTitle + ".zip")) {
			print("ZOI NOT found for image " + imgTitle);
			continue;
		}
		print("ZOI found for image " + imgTitle);

		// Note: in batch mode, an image opened by another macro (runMacro) cannot be selected: open() is used here
		open(imgDir + imgTitle);
		selectImage(imgTitle);
		getPixelSize(unitStr, pixelWidthNum, pixelHeightNum);
		roiManager("reset");
		roiManager("open", zoiDir + imgTitle + ".zip");

		// Area of each zone, and total area of the zones of the image
		firstRowInt = rowCountInt;
		totAreaNum = 0;
		for (r = 0; r < roiManager("count"); r++) {
			roiManager("select", r);
			areaNum = getValue("Area");
			finalImgArray[rowCountInt] = imgTitle;
			finalZoneArray[rowCountInt] = RoiManager.getName(r);
			finalAreaArray[rowCountInt] = areaNum;
			finalUnitArray[rowCountInt] = unitStr + "^2";
			totAreaNum = totAreaNum + areaNum;
			print("Zone: " + RoiManager.getName(r) + " - area: " + areaNum + " " + unitStr + "^2");
			rowCountInt++;
		}

		// Percentage of each zone relative to the total area
		for (row = firstRowInt; row < rowCountInt; row++) {
			finalTotAreaArray[row] = totAreaNum;
			finalPercTotAreaArray[row] = (finalAreaArray[row] / totAreaNum) * 100;
		}
		print("Total area: " + totAreaNum + " " + unitStr + "^2");

		run("Close All");
		roiManager("reset");
	}
	setBatchMode(false);
	print("-----------------------------------------------------------------");

	//------------------------------------------------------------
	// 2.4 Final table
	print("All ZOI of all images measured");
	print("Create the final table");
	tableNameStr = zoiNameStr + "_zoi_area.csv";
	Table.create(tableNameStr);
	Table.setColumn("image", finalImgArray, tableNameStr);
	Table.setColumn("zone", finalZoneArray, tableNameStr);
	Table.setColumn("area", finalAreaArray, tableNameStr);
	Table.setColumn("unit", finalUnitArray, tableNameStr);
	Table.setColumn("total_area", finalTotAreaArray, tableNameStr);
	Table.setColumn("perc_area", finalPercTotAreaArray, tableNameStr);
	Table.update(tableNameStr);
	Table.save(quantifDir + tableNameStr, tableNameStr);
	print("Table saved: " + quantifDir + tableNameStr);

	showMessage("Zone Analyzer", "Congratulations! All ZOI of all images were measured.\nThe final table is in:\n" + quantifDir + tableNameStr);

	//===========================================================//
	// 3. Functions

	function getSubFolderList(dir) {
		// Names of the sub-folders of dir (without the final separator)
		folderArray = newArray();
		if (!File.isDirectory(dir)) return folderArray;
		fileArray = getFileList(dir);
		countInt = 0;
		for (f = 0; f < fileArray.length; f++) {
			nameStr = replace(fileArray[f], "/", "");
			nameStr = replace(nameStr, "\\", "");
			if (!File.isDirectory(dir + nameStr)) continue;
			folderArray[countInt] = nameStr;
			countInt++;
		}
		return folderArray;
	}

	function isStopRequested(retStr) {
		// 1 if a called macro was stopped by the user or aborted
		if (retStr == "stop macro" || retStr == "[aborted]") return 1;
		return 0;
	}

	function stopFromCalledMacro(retStr) {
		// "stop macro": stopped by the user -> close everything. "[aborted]": error or cancelled dialog -> windows left open.
		if (retStr == "[aborted]") {
			setBatchMode("exit and display");
			print("ZOI analysis stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		print("ZOI_analysis stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}
}
