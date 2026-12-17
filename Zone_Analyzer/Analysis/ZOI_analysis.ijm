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
 *              ANALYSIS_LOG.md : entry of the analysis (versions, parameters, result)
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
var logParentDir = "";   // analysis log: project folder ("" when no entry is open)
var logDoneInt, logTotalInt, logStartTimeNum; // analysis log: images processed, images to process, start (ms)
var logCountLabelStr = "Images analyzed"; // analysis log: label of the number of images processed
var logResultStr = "";   // analysis log: other results ("||name||value||...")
var logPixelSizeArray, logPixelCountArray, logPixelImagesArray; // analysis log: pixel sizes, number and names of their images
var logPixelSizeStr = "";  // analysis log: pixel size of the current image (readLogPixelSize)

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

	// Analysis log: parameters of the analysis
	tableNameStr = zoiNameStr + "_zoi_area.csv";
	paramStr = "ZOI analyzed||" + zoiNameStr + " (`ZOI/" + zoiNameStr + "/`)||Images analyzed||images with a ZOI" +
			   "||Table||`Quantification/zoi_area/" + tableNameStr + "`";
	startAnalysisLog(imgDir, "Analysis - ZOI analysis", "imagej", zoiCountInt, paramStr);
	noZoiStr = "";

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
			if (noZoiStr != "") noZoiStr = noZoiStr + ", ";
			noZoiStr = noZoiStr + imgTitle;
			continue;
		}
		print("ZOI found for image " + imgTitle);

		// Note: in batch mode, an image opened by another macro (runMacro) cannot be selected: open() is used here
		open(imgDir + imgTitle);
		selectImage(imgTitle);
		getPixelSize(unitStr, pixelWidthNum, pixelHeightNum);
		readLogPixelSize(); // analysis log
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
		logDoneInt++;
		addLogPixelSize(imgTitle);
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
	if (noZoiStr != "") logResultStr = "||Images without ZOI (not analyzed)||" + noZoiStr;
	endAnalysisLog("completed");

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
			endAnalysisLog("aborted");
			print("ZOI analysis stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		if (messageStr == "") endAnalysisLog("stopped");
		else endAnalysisLog("error:" + messageStr);
		print("ZOI_analysis stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}

	//------------------------------------------------------------
	// Analysis log (ANALYSIS_LOG.md in the project folder, see utils/writeAnalysisLog)

	function startAnalysisLog(logImgDir, titleStr, toolKeysStr, totalInt, paramStr) {
		// Write the start of the entry of this run in the analysis log: versions, images, parameters ("name||value||...")
		logParentDir = File.getParent(logImgDir) + "/";
		logTotalInt = totalInt;
		logDoneInt = 0;
		logStartTimeNum = getTime();
		logPixelSizeArray = newArray();
		logPixelCountArray = newArray();
		logPixelImagesArray = newArray();
		logPixelSizeStr = "";
		runMacro(utilsDir + "writeAnalysisLog.ijm", "start||" + logParentDir + "||" + titleStr + "||" + toolKeysStr + "||" + logImgDir + "||" +
				 totalInt + "||" + paramStr);
		print("Analysis log: " + logParentDir + "ANALYSIS_LOG.md (use 'Stop Macro' in the dialogs to stop: the log is then completed)");
	}

	function readLogPixelSize() {
		// Analysis log: read the pixel size of the current image (recorded by addLogPixelSize once the image is processed)
		getPixelSize(unitStr, pixelWidthNum, pixelHeightNum);
		micronStr = fromCharCode(181) + "m";
		if (unitStr == micronStr) unitStr = "micron";
		if (unitStr == "" || unitStr == "pixel" || unitStr == "pixels") {
			logPixelSizeStr = "not calibrated (sizes in pixels)";
			return;
		}
		widthStr = getLogNumberText(pixelWidthNum);
		logPixelSizeStr = widthStr + " " + unitStr;
		if (pixelHeightNum != pixelWidthNum) {
			heightStr = getLogNumberText(pixelHeightNum);
			logPixelSizeStr = widthStr + " x " + heightStr + " " + unitStr;
		}
	}

	function addLogPixelSize(imgTitle) {
		// Analysis log: count the image with the pixel size read by readLogPixelSize
		if (logParentDir == "" || logPixelSizeStr == "") return;
		indexInt = -1;
		for (k = 0; k < logPixelSizeArray.length; k++) {
			if (logPixelSizeArray[k] == logPixelSizeStr) indexInt = k;
		}
		if (indexInt < 0) {
			indexInt = logPixelSizeArray.length;
			logPixelSizeArray[indexInt] = logPixelSizeStr;
			logPixelCountArray[indexInt] = 0;
			logPixelImagesArray[indexInt] = "";
		}
		logPixelCountArray[indexInt] = logPixelCountArray[indexInt] + 1;
		if (logPixelImagesArray[indexInt] != "") logPixelImagesArray[indexInt] = logPixelImagesArray[indexInt] + ", ";
		logPixelImagesArray[indexInt] = logPixelImagesArray[indexInt] + imgTitle;
		logPixelSizeStr = "";
	}

	function getLogPixelSizeText() {
		// Analysis log: pixel size of the images processed. Several values: the images of the other values are listed.
		if (logPixelSizeArray.length == 0) return "";
		if (logPixelSizeArray.length == 1) {
			textStr = logPixelSizeArray[0] + " (" + logPixelCountArray[0] + " image(s))";
			return textStr;
		}
		mainInt = 0;
		for (k = 0; k < logPixelSizeArray.length; k++) {
			if (logPixelCountArray[k] > logPixelCountArray[mainInt]) mainInt = k;
		}
		textStr = "several values! " + logPixelSizeArray[mainInt] + " (" + logPixelCountArray[mainInt] + " image(s))";
		for (k = 0; k < logPixelSizeArray.length; k++) {
			if (k == mainInt) continue;
			textStr = textStr + "; " + logPixelSizeArray[k] + " (" + logPixelCountArray[k] + " image(s): " + logPixelImagesArray[k] + ")";
		}
		return textStr;
	}

	function getLogNumberText(valueNum) {
		// Number with 4 significant digits, without the final zeros (0.3250 -> 0.325, 0.00032500 -> 0.000325, 1.0000 -> 1):
		// small pixel sizes (mm, inch) keep their digits
		decimalInt = 4;
		if (valueNum > 0 && valueNum < 1) decimalInt = 3 - floor(log(valueNum) / log(10));
		if (decimalInt > 9) decimalInt = 9;
		valueStr = d2s(valueNum, decimalInt);
		valueStr = replace(valueStr, "0+$", "");
		valueStr = replace(valueStr, "\\.$", "");
		return valueStr;
	}

	function endAnalysisLog(statusStr) {
		// Write the result of this run in the analysis log (only once): completed, stopped, aborted, ended or error:<message>
		if (logParentDir == "") return;
		durationSecInt = round((getTime() - logStartTimeNum) / 1000);
		pixelSizeStr = getLogPixelSizeText();
		pixelResultStr = "";
		if (pixelSizeStr != "") pixelResultStr = "||Pixel size||" + pixelSizeStr;
		runMacro(utilsDir + "writeAnalysisLog.ijm", "end||" + logParentDir + "||" + statusStr + "||" + logCountLabelStr + "||" + logDoneInt + "||" +
				 logTotalInt + "||" + durationSecInt + pixelResultStr + logResultStr);
		logParentDir = "";
	}
}
