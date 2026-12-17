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
 *              how_to_cite.txt
 *              analysis_report.md : entry of the analysis (versions, parameters, result)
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
var reportParentDir = "";   // analysis report: project folder ("" when no entry is open)
var reportDoneInt, reportTotalInt, reportStartTimeNum; // analysis report: images processed, images to process, start (ms)
var reportCountLabelStr = "Images analyzed"; // analysis report: label of the number of images processed
var reportResultStr = "";   // analysis report: other results ("||name||value||...")
var reportPixelUnitArray, reportPixelRefWArray, reportPixelRefHArray; // analysis report: groups of pixel sizes (unit, reference size)
var reportPixelMinWArray, reportPixelMaxWArray, reportPixelMinHArray, reportPixelMaxHArray; // analysis report: range of each group
var reportPixelSquareArray, reportPixelCountArray, reportPixelImagesArray; // analysis report: square pixels, number and names of images
var reportPixelUnitStr = "";  // analysis report: unit of the current image ("" = not read, see readReportPixelSize)
var reportPixelWidthNum, reportPixelHeightNum; // analysis report: pixel size of the current image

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

	// Analysis report: parameters of the analysis
	tableNameStr = zoiNameStr + "_zoi_area.csv";
	paramStr = "ZOI analyzed||" + zoiNameStr + " (`ZOI/" + zoiNameStr + "/`)||Images analyzed||images with a ZOI" +
			   "||Table||`Quantification/zoi_area/" + tableNameStr + "`";
	startAnalysisReport(imgDir, "Analysis - ZOI analysis", "imagej", zoiCountInt, paramStr);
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
		readReportPixelSize(); // analysis report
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
		reportDoneInt++;
		addReportPixelSize(imgTitle);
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
	if (noZoiStr != "") reportResultStr = "||Images without ZOI (not analyzed)||" + noZoiStr;
	endAnalysisReport("completed");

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
			endAnalysisReport("aborted");
			print("ZOI analysis stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		if (messageStr == "") endAnalysisReport("stopped");
		else endAnalysisReport("error:" + messageStr);
		print("ZOI_analysis stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}

	//------------------------------------------------------------
	// Analysis report (analysis_report.md in the project folder, see utils/writeAnalysisReport)

	function startAnalysisReport(reportImgDir, titleStr, toolKeysStr, totalInt, paramStr) {
		// Write the start of the entry of this run in the analysis report: versions, images, parameters ("name||value||...")
		reportParentDir = File.getParent(reportImgDir) + "/";
		reportTotalInt = totalInt;
		reportDoneInt = 0;
		// Start of the run: when the script was launched from the menu (setupEnvironment), or the end of the previous entry
		reportStartTimeNum = getTime();
		startTimeStr = call("java.lang.System.getProperty", "za.runStartTime", "");
		startTimeNum = parseFloat(startTimeStr);
		if (!isNaN(startTimeNum) && startTimeNum <= reportStartTimeNum) reportStartTimeNum = startTimeNum;
		reportPixelUnitArray = newArray();
		reportPixelRefWArray = newArray();
		reportPixelRefHArray = newArray();
		reportPixelMinWArray = newArray();
		reportPixelMaxWArray = newArray();
		reportPixelMinHArray = newArray();
		reportPixelMaxHArray = newArray();
		reportPixelSquareArray = newArray();
		reportPixelCountArray = newArray();
		reportPixelImagesArray = newArray();
		reportPixelUnitStr = "";
		runMacro(utilsDir + "writeAnalysisReport.ijm", "start||" + reportParentDir + "||" + titleStr + "||" + toolKeysStr + "||" + reportImgDir + "||" +
				 totalInt + "||" + paramStr);
		print("Analysis report: " + reportParentDir + "analysis_report.md (use 'Stop Macro' in the dialogs to stop: the log is then completed)");
	}

	function readReportPixelSize() {
		// Analysis report: read the pixel size of the current image (recorded by addReportPixelSize once the image is processed)
		getPixelSize(unitStr, pixelWidthNum, pixelHeightNum);
		micronStr = fromCharCode(181) + "m";
		if (unitStr == micronStr || unitStr == "microns") unitStr = "micron";
		if (unitStr == "inches") unitStr = "inch";
		if (unitStr == "" || unitStr == "pixel" || unitStr == "pixels") unitStr = "not calibrated";
		reportPixelUnitStr = unitStr;
		reportPixelWidthNum = pixelWidthNum;
		reportPixelHeightNum = pixelHeightNum;
	}

	function addReportPixelSize(imgTitle) {
		// Analysis report: count the image in the group of its pixel size (read by readReportPixelSize). Pixel sizes that
		// differ by 1 % at most from the first image of a group are the same pixel size (e.g. 0.5047 and 0.5048 microns).
		if (reportParentDir == "" || reportPixelUnitStr == "") return;
		indexInt = -1;
		for (k = 0; k < reportPixelUnitArray.length; k++) {
			if (indexInt >= 0) continue;
			if (reportPixelUnitArray[k] != reportPixelUnitStr) continue;
			if (reportPixelUnitStr == "not calibrated") indexInt = k;
			else if (isSamePixelSize(reportPixelWidthNum, reportPixelRefWArray[k]) && isSamePixelSize(reportPixelHeightNum, reportPixelRefHArray[k])) indexInt = k;
		}
		if (indexInt < 0) {
			indexInt = reportPixelUnitArray.length;
			reportPixelUnitArray[indexInt] = reportPixelUnitStr;
			reportPixelRefWArray[indexInt] = reportPixelWidthNum;
			reportPixelRefHArray[indexInt] = reportPixelHeightNum;
			reportPixelMinWArray[indexInt] = reportPixelWidthNum;
			reportPixelMaxWArray[indexInt] = reportPixelWidthNum;
			reportPixelMinHArray[indexInt] = reportPixelHeightNum;
			reportPixelMaxHArray[indexInt] = reportPixelHeightNum;
			reportPixelSquareArray[indexInt] = 1;
			reportPixelCountArray[indexInt] = 0;
			reportPixelImagesArray[indexInt] = "";
		}
		reportPixelMinWArray[indexInt] = minOf(reportPixelMinWArray[indexInt], reportPixelWidthNum);
		reportPixelMaxWArray[indexInt] = maxOf(reportPixelMaxWArray[indexInt], reportPixelWidthNum);
		reportPixelMinHArray[indexInt] = minOf(reportPixelMinHArray[indexInt], reportPixelHeightNum);
		reportPixelMaxHArray[indexInt] = maxOf(reportPixelMaxHArray[indexInt], reportPixelHeightNum);
		if (!isSamePixelSize(reportPixelHeightNum, reportPixelWidthNum)) reportPixelSquareArray[indexInt] = 0;
		reportPixelCountArray[indexInt] = reportPixelCountArray[indexInt] + 1;
		if (reportPixelImagesArray[indexInt] != "") reportPixelImagesArray[indexInt] = reportPixelImagesArray[indexInt] + ", ";
		reportPixelImagesArray[indexInt] = reportPixelImagesArray[indexInt] + imgTitle;
		reportPixelUnitStr = "";
	}

	function isSamePixelSize(valueNum, refNum) {
		// 1 if valueNum differs by 1 % at most from refNum
		if (abs(valueNum - refNum) <= 0.01 * abs(refNum)) return 1;
		return 0;
	}

	function getReportPixelSizeText() {
		// Analysis report: pixel size of the images processed (range of each group of sizes). Several groups: the images
		// of the other groups than the most frequent one are listed.
		if (reportPixelUnitArray.length == 0) return "";
		mainInt = 0;
		for (k = 0; k < reportPixelUnitArray.length; k++) {
			if (reportPixelCountArray[k] > reportPixelCountArray[mainInt]) mainInt = k;
		}
		groupStr = getPixelGroupText(mainInt);
		textStr = groupStr + " (" + reportPixelCountArray[mainInt] + " image(s))";
		if (reportPixelUnitArray.length == 1) return textStr;
		textStr = "several values! " + textStr;
		for (k = 0; k < reportPixelUnitArray.length; k++) {
			if (k == mainInt) continue;
			groupStr = getPixelGroupText(k);
			textStr = textStr + "; " + groupStr + " (" + reportPixelCountArray[k] + " image(s): " + reportPixelImagesArray[k] + ")";
		}
		return textStr;
	}

	function getPixelGroupText(k) {
		// Pixel size of a group: one value, or the range of the values (min-max); "width x height" if the pixels are not square
		if (reportPixelUnitArray[k] == "not calibrated") return "not calibrated (sizes in pixels)";
		unitStr = reportPixelUnitArray[k];
		if (unitStr == "micron") unitStr = "microns";
		if (unitStr == "inch") unitStr = "inches";
		if (reportPixelSquareArray[k] == 1) {
			minNum = minOf(reportPixelMinWArray[k], reportPixelMinHArray[k]);
			maxNum = maxOf(reportPixelMaxWArray[k], reportPixelMaxHArray[k]);
			rangeStr = getRangeText(minNum, maxNum);
			textStr = rangeStr + " " + unitStr;
			return textStr;
		}
		widthStr = getRangeText(reportPixelMinWArray[k], reportPixelMaxWArray[k]);
		heightStr = getRangeText(reportPixelMinHArray[k], reportPixelMaxHArray[k]);
		textStr = widthStr + " x " + heightStr + " " + unitStr;
		return textStr;
	}

	function getRangeText(minNum, maxNum) {
		// "min-max", or one value if both are written the same way
		minStr = getReportNumberText(minNum);
		maxStr = getReportNumberText(maxNum);
		if (minStr == maxStr) return minStr;
		textStr = minStr + "-" + maxStr;
		return textStr;
	}

	function getReportNumberText(valueNum) {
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

	function endAnalysisReport(statusStr) {
		// Write the result of this run in the analysis report (only once): completed, stopped, aborted, ended or error:<message>
		if (reportParentDir == "") return;
		durationSecInt = round((getTime() - reportStartTimeNum) / 1000);
		pixelSizeStr = getReportPixelSizeText();
		pixelResultStr = "";
		if (pixelSizeStr != "") pixelResultStr = "||Pixel size||" + pixelSizeStr;
		runMacro(utilsDir + "writeAnalysisReport.ijm", "end||" + reportParentDir + "||" + statusStr + "||" + reportCountLabelStr + "||" + reportDoneInt + "||" +
				 reportTotalInt + "||" + durationSecInt + pixelResultStr + reportResultStr);
		reportParentDir = "";
	}
}
