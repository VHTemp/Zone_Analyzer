/**
 * @name        SOI_analysis
 * @location    Fiji/plugins/Zone_Analyzer/Analysis/
 * @description Script of the Zone Analyzer menu used to measure, in each Zone Of Interest (ZOI), the area covered by
 *              each Signal Of Interest (SOI). For each image and each SOI:
 *                1. a black image of the same size (and calibration) as the image is created (mask image)
 *                2. the SOI are filled in white on the mask image
 *                3. the ZOI are measured on the mask image (Area and Area fraction).
 *                   "Area fraction" = percentage of non-zero (white) pixels = percentage of the zone covered by the SOI.
 *              Then, for each zone, the area of each SOI is compared to the total area of all SOI of the zone.
 *
 * @usage       Plugins > Zone Analyzer > Analysis > SOI analysis
 *                1. Choose the folder containing the images.
 *                2. Choose the ZOI (if several) and the SOI to quantify.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      Quantification/soi_area/<segmenter>_<SOI names>.csv : one row per image, SOI and zone
 *              (Image, Marker, Zone, Area_ZOI, perc_SOI_relativeto_ZOI, Area_SOI, totArea_SOI,
 *              perc_SOI_relativeto_totSOI, Unit)
 *              HOW_TO_CITE.txt
 *              ANALYSIS_LOG.md : entry of the analysis (versions, parameters, result)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Input folder and check of the project
//    2.2 Choice of the SOI to quantify
//    2.3 Measure of each image
//    2.4 Final table
// 3. Functions

var macroNameStr = "SOI_analysis"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;
var logParentDir = "";   // analysis log: project folder ("" when no entry is open)
var logDoneInt, logTotalInt, logStartTimeNum; // analysis log: images processed, images to process, start (ms)
var logCountLabelStr = "Images analyzed"; // analysis log: label of the number of images processed
var logResultStr = "";   // analysis log: other results ("||name||value||...")
var logPixelSizeArray, logPixelCountArray, logPixelImagesArray; // analysis log: pixel sizes, number and names of their images
var logPixelSizeStr = "";  // analysis log: pixel size of the current image (readLogPixelSize)

macro "SOI_analysis" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	retStr = runMacro(coreDir + "setupEnvironment.ijm", "SOI analysis");
	print("call: SOI_analysis");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Input folder and check of the project
	Dialog.create("Directory");
	Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
	Dialog.addDirectory("Choose the folder containing the images:", "");
	Dialog.addMessage("Note: the parent folder should contain the SOI folder and the ZOI folder.");
	Dialog.show();
	imgDir = Dialog.getString();
	if (imgDir == "") stopMacro("Please select the folder containing the images.");
	if (!endsWith(imgDir, "/") && !endsWith(imgDir, "\\")) imgDir = imgDir + "/";

	retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||SOI_analysis||imagej");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
	imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
	print("Directory containing the images: " + imgDir);
	print("Number of images: " + imgArray.length);

	// Folders of the project (and choice of the ZOI)
	retStr = runMacro(utilsDir + "checkPriorAnalysis.ijm", imgDir);
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
	dirArray = split(retStr, "(\\|\\|)");
	soiDir = dirArray[2];
	zoiDir = dirArray[3];
	quantifDir = dirArray[4];
	zoiNameStr = File.getName(zoiDir);
	outputDir = runMacro(utilsDir + "ensureDirectory.ijm", "soi_area||" + quantifDir);
	print("Directory of the output folder: " + outputDir);

	//------------------------------------------------------------
	// 2.2 Choice of the SOI to quantify
	soiNameListStr = runMacro(utilsDir + "getSoiNameList.ijm", soiDir);
	if (soiNameListStr == "") stopMacro("No SOI found in " + soiDir);
	soiNameArray = split(soiNameListStr, "(\\|\\|)");
	trueArray = newArray(soiNameArray.length);
	for (s = 0; s < soiNameArray.length; s++) {
		trueArray[s] = 1;
	}
	Dialog.create("Choose The SOI");
	Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
	Dialog.addMessage("Indicate the SOI (channels / markers / classes) you want to quantify:");
	Dialog.addCheckboxGroup(soiNameArray.length, 1, soiNameArray, trueArray);
	Dialog.show();
	usedSoiArray = newArray();
	countInt = 0;
	for (s = 0; s < soiNameArray.length; s++) {
		if (Dialog.getCheckbox()) {
			usedSoiArray[countInt] = soiNameArray[s];
			countInt++;
		}
	}
	if (countInt == 0) stopMacro("You need to choose at least one SOI.");
	print("The user chose " + countInt + " SOI for the quantification:");
	Array.print(usedSoiArray);
	usedSoiStr = String.join(usedSoiArray, "_");

	tableNameStr = zoiNameStr + "_" + usedSoiStr + ".csv";
	if (File.exists(outputDir + tableNameStr)) {
		Dialog.create("Warning");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("A table of the same analysis already exists:");
		Dialog.addMessage(outputDir + tableNameStr);
		Dialog.addMessage("If you continue, it will be replaced.");
		Dialog.addChoice("What do you want to do?", newArray("Continue", "Stop Macro"));
		Dialog.show();
		if (toLowerCase(Dialog.getChoice()) != "continue") stopMacro("");
	}

	// Analysis log: parameters of the analysis
	usedSoiLogStr = String.join(usedSoiArray, ", ");
	paramStr = "ZOI||" + zoiNameStr + " (`ZOI/" + zoiNameStr + "/`)||SOI quantified||" + usedSoiLogStr +
			   "||Table||`Quantification/soi_area/" + tableNameStr + "`";
	startAnalysisLog(imgDir, "Analysis - SOI analysis", "imagej", imgArray.length, paramStr);
	skippedStr = "";
	noSoiFileStr = "";

	//------------------------------------------------------------
	// 2.3 Measure of each image
	print("######################################");
	print("Start of the analysis");
	run("Set Measurements...", "area area_fraction redirect=None decimal=3");
	setBatchMode(true);

	// Arrays of the final table (one array per column, one element per row)
	finalImgArray = newArray();
	finalMarkerArray = newArray();
	finalZoneArray = newArray();
	finalAreaZoiArray = newArray();
	finalPercSoiPerZoiArray = newArray();
	finalAreaSoiArray = newArray();
	finalTotAreaSoiArray = newArray();
	finalPercSoiPerTotSoiArray = newArray();
	finalUnitArray = newArray();
	rowCountInt = 0;

	for (i = 0; i < imgArray.length; i++) {
		imgTitle = imgArray[i];
		print("");
		print("-----------------------------------------------------");
		print("Image number " + (i + 1) + " (total: " + imgArray.length + ")");
		print("Image ID: " + imgTitle);
		zoiPath = zoiDir + imgTitle + ".zip";      // ZOI of the image (one ROI per zone)
		imgSoiDir = soiDir + imgTitle + "/";       // SOI of the image (one file per SOI)
		if (!File.exists(zoiPath) || !File.isDirectory(imgSoiDir)) {
			print("No corresponding ZOI or SOI found: image skipped");
			if (skippedStr != "") skippedStr = skippedStr + ", ";
			skippedStr = skippedStr + imgTitle;
			continue;
		}

		// Dimension and calibration of the image
		print("Open image and get dimensions...");
		// Note: in batch mode, an image opened by another macro (runMacro) cannot be selected: open() is used here
		open(imgDir + imgTitle);
		selectImage(imgTitle);
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		getPixelSize(unitStr, pixelWidthNum, pixelHeightNum);
		readLogPixelSize(); // analysis log
		close(imgTitle);

		// Names of the zones
		roiManager("reset");
		roiManager("open", zoiPath);
		zoneCountInt = roiManager("count");
		zoneNameArray = newArray(zoneCountInt);
		for (z = 0; z < zoneCountInt; z++) {
			zoneNameArray[z] = RoiManager.getName(z);
		}
		print(zoneCountInt + " ZOI found: ");
		Array.print(zoneNameArray);
		roiManager("reset");

		firstRowInt = rowCountInt;
		for (s = 0; s < usedSoiArray.length; s++) {
			soiNameStr = usedSoiArray[s];
			soiZipPath = getSoiZipPath(imgSoiDir, soiNameStr);
			isSoiAbsent = File.exists(imgSoiDir + soiNameStr + "_abs.txt");
			if (soiZipPath == "" && !isSoiAbsent) {
				print(soiNameStr + ": no SOI file found for this image");
				if (noSoiFileStr != "") noSoiFileStr = noSoiFileStr + ", ";
				noSoiFileStr = noSoiFileStr + imgTitle + " (" + soiNameStr + ")";
				continue;
			}
			print("Processing " + soiNameStr);

			// Mask image: black image of the same size and calibration as the image, SOI filled in white
			maskTitleStr = imgTitle + "__" + soiNameStr + "__";
			newImage(maskTitleStr, "8-bit black", widthInt, heightInt, 1);
			setVoxelSize(pixelWidthNum, pixelHeightNum, 1, unitStr);
			if (soiZipPath != "") {
				print("Presence of " + soiNameStr);
				roiManager("open", soiZipPath);
				selectImage(maskTitleStr);
				setForegroundColor(255, 255, 255);
				roiManager("deselect");
				roiManager("Fill");
				roiManager("reset");
			} else {
				print("Absence of " + soiNameStr + " (the mask stays black)");
			}

			// Measure of the zones on the mask image
			roiManager("open", zoiPath);
			selectImage(maskTitleStr);
			run("Clear Results");
			roiManager("deselect");
			roiManager("Measure");
			for (z = 0; z < zoneCountInt; z++) {
				areaZoiNum = getResult("Area", z);
				percSoiPerZoiNum = getResult("%Area", z);
				finalImgArray[rowCountInt] = imgTitle;
				finalMarkerArray[rowCountInt] = soiNameStr;
				finalZoneArray[rowCountInt] = zoneNameArray[z];
				finalAreaZoiArray[rowCountInt] = areaZoiNum;
				finalPercSoiPerZoiArray[rowCountInt] = percSoiPerZoiNum;
				finalAreaSoiArray[rowCountInt] = areaZoiNum * percSoiPerZoiNum / 100; // %Area is a percentage
				finalUnitArray[rowCountInt] = unitStr + "^2";
				rowCountInt++;
			}
			run("Clear Results");
			roiManager("reset");
			close(maskTitleStr);
			print(soiNameStr + " measured in " + zoneCountInt + " zone(s)");
		}

		// For each zone: total area of all SOI, and percentage of each SOI relative to this total
		for (row = firstRowInt; row < rowCountInt; row++) {
			totSoiAreaNum = 0;
			for (row2 = firstRowInt; row2 < rowCountInt; row2++) {
				if (finalZoneArray[row2] == finalZoneArray[row]) totSoiAreaNum = totSoiAreaNum + finalAreaSoiArray[row2];
			}
			finalTotAreaSoiArray[row] = totSoiAreaNum;
			finalPercSoiPerTotSoiArray[row] = 0;
			if (totSoiAreaNum > 0) finalPercSoiPerTotSoiArray[row] = (finalAreaSoiArray[row] / totSoiAreaNum) * 100;
		}
		logDoneInt++;
		addLogPixelSize(imgTitle);
	}
	setBatchMode(false);
	if (skippedStr != "") logResultStr = "||Images skipped (no ZOI or no SOI folder)||" + skippedStr;
	if (noSoiFileStr != "") logResultStr = logResultStr + "||SOI file missing (SOI not measured)||" + noSoiFileStr;

	//------------------------------------------------------------
	// 2.4 Final table
	if (rowCountInt == 0) stopMacro("No image could be analyzed (no image with both ZOI and SOI).");
	Table.create("Measure");
	Table.setColumn("Image", finalImgArray, "Measure");
	Table.setColumn("Marker", finalMarkerArray, "Measure");
	Table.setColumn("Zone", finalZoneArray, "Measure");
	Table.setColumn("Area_ZOI", finalAreaZoiArray, "Measure");
	Table.setColumn("perc_SOI_relativeto_ZOI", finalPercSoiPerZoiArray, "Measure");
	Table.setColumn("Area_SOI", finalAreaSoiArray, "Measure");
	Table.setColumn("totArea_SOI", finalTotAreaSoiArray, "Measure");
	Table.setColumn("perc_SOI_relativeto_totSOI", finalPercSoiPerTotSoiArray, "Measure");
	Table.setColumn("Unit", finalUnitArray, "Measure");
	Table.update("Measure");
	Table.save(outputDir + tableNameStr, "Measure");
	print("Table saved: " + outputDir + tableNameStr);

	endAnalysisLog("completed");
	runMacro(utilsDir + "closeAllWindows.ijm");
	print("Analysis done!");
	showMessage("Zone Analyzer", "Analysis done!\nThe table is in:\n" + outputDir + tableNameStr);

	//===========================================================//
	// 3. Functions

	function getSoiZipPath(imgSoiDir, soiNameStr) {
		// Path of the SOI file of an image (<name>.zip, or __<name>.zip saved by previous versions of the RGB script),
		// or "" if there is no SOI file
		zipPath = imgSoiDir + soiNameStr + ".zip";
		if (File.exists(zipPath)) return zipPath;
		zipPath = imgSoiDir + "__" + soiNameStr + ".zip";
		if (File.exists(zipPath)) return zipPath;
		return "";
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
			print("SOI analysis stopped: a called macro ended with an error, or a dialog was cancelled.");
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
		print("SOI_analysis stopped. " + messageStr);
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
