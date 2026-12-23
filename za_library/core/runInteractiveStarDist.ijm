/**
 * @name        runInteractiveStarDist
 * @location    Fiji/macros/za_library/core/
 * @description Step "stardist" of runInteractiveSegmentation (grayscale images) and of runInteractiveRGBSegmentation
 *              (RGB images): interactive (setup mode) or automatic (batch mode) segmentation of an image with StarDist
 *              2D (objects with a star-convex shape: nuclei, cells). The objects detected are put in the ROI Manager
 *              (they are filtered by the next step, Analyze Particles: size, circularity, edges).
 *                - setup mode: the user chooses the model and the settings (percentiles of the normalization,
 *                  thresholds optimized for the model or custom thresholds...). The dialog of the settings is always
 *                  shown first (filled with the saved settings of the channel, if any): StarDist is not run before.
 *                  The result is shown next to the image (first try) or to the result of the previous settings
 *                  ("Reset"): the two windows take the whole image zone and are synchronized (zoom, position, cursor),
 *                  as in Segmentation Viewer (see utils/tileImages and utils/synchronizeImages). When the user leaves
 *                  the step ("Next Step: ..." or "Previous Step: ..."), the settings are saved (one row per channel)
 *                  in starDistSetting.csv, and the objects in getDirectory("temp")/manualThresholdSegmentationROI.zip
 *                  (read by the step Analyze Particles). The image is always normalized (needed by the models).
 *                - batch mode: the saved settings are applied.
 *              The models depend on the type of the image (see listStarDistModels):
 *                - grayscale image: Versatile (fluorescent nuclei), DSB 2018 (from StarDist 2D paper) and the models of
 *                  modelDir (za_models/StarDist/grayscale/)
 *                - RGB image: Versatile (H&E nuclei) and the models of modelDir (za_models/StarDist/rgb/)
 *              StarDist is not run in batch mode (hidden images): the image given to StarDist is a copy shown for a
 *              short time.
 *
 * @usage       retStr = runMacro(coreDir + "runInteractiveStarDist.ijm", imgTitleBeforeStr + "||" + settingDir + "||" + modeStr + "||" +
 *                                nameChannel + "||" + soiName + "||" + modelDir + "||" + imgTitleAfterStr + "||" + possibleActionStr +
 *                                "||" + channelLabelStr + "||" + textColorStr);
 *              if (retStr == "stop macro" || retStr == "[aborted]") ...
 *
 * @param imgTitle     title of the image to segment (one channel or RGB, one slice, one frame), e.g. the image after
 *                     the step "sbb"
 * @param settingDir   folder where starDistSetting.csv is saved (e.g. za_setting/SOI/StarDist/)
 * @param modeStr      "setup" or "batch"
 * @param nameChannel  name of the channel: name of the row in starDistSetting.csv
 * @param soiName      name of the SOI (recorded in starDistSetting.csv)
 * @param modelDir     folder of the StarDist models added by the user for this type of image (see manageStarDistModels)
 * @param imgTitleAfterStr   title of the image showing the result (setup mode)
 * @param possibleActionStr  actions proposed after the step (setup mode), separated by ",", e.g.
 *                           "Next Step: <name>,Previous Step: <name>". "Reset" and "Stop Macro" are added.
 * @param channelLabelStr    (optional) first line of the dialogs: name of the channel/marker (e.g. "Channel: DAPI";
 *                           "-": none)
 * @param textColorStr       (optional) color of this line (e.g. "#0000FF", see utils/getChannelTextColor; default: black)
 *
 * @return      setup mode: the action chosen ("Next Step: ..." or "Previous Step: ...", objects in the ROI Manager);
 *              batch mode: "ok" (objects in the ROI Manager); "stop macro" (stopped by the user) or "[aborted]" (error)
 *
 * @output      settingDir/starDistSetting.csv (setup mode)
 *              getDirectory("temp")/manualThresholdSegmentationROI.zip (setup mode: objects of the current settings)
 */

// Plan
// 1. Initialization
//    1.1 Global variables
//    1.2 Arguments
//    1.3 Load or initialize the settings
// 2. Main code
//    2.1 Batch mode
//    2.2 Setup mode
// 3. Functions
//    3.1 Settings
//    3.2 Models
//    3.3 StarDist
//    3.4 Tools

//------------------------------------------------------------
// 1.1 Global variables
var macroNameStr = "runInteractiveStarDist"; // name of the macro: shows in the Debug window where the code stopped
var channelLabelStr, textColorStr; // first line of the dialogs: name of the channel/marker, and its color
var coreDir, utilsDir, imgTitle, settingDir, modeStr, nameChannel, soiName, modelDir, imgTitleAfterStr, possibleActionArray;
var tableNameStr = "starDistSetting.csv";
var modelArray, isRgbImg, unitStr;
var modelStr, percentileLowNum, percentileHighNum;
var thresholdModeStr, probThreshNum, nmsThreshNum, optProbThreshNum, optNmsThreshNum, customProbThreshNum, customNmsThreshNum;
var nTilesInt, excludeBoundaryInt;

macro "runInteractiveStarDist" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: runInteractiveStarDist");
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";
	runMacro(utilsDir + "setROIManagerLocation.ijm");

	//------------------------------------------------------------
	// 1.2 Arguments
	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 8) {
		exit("Error in runInteractiveStarDist: 8 arguments are needed (and 2 optional), separated by ||:\n" +
			 "- title of the image to segment (one channel or RGB, one slice, one frame)\n" +
			 "- settingDir: folder of starDistSetting.csv (e.g. za_setting/SOI/StarDist/)\n" +
			 "- mode: either setup or batch\n" +
			 "- name of the channel (row of starDistSetting.csv)\n" +
			 "- name of the SOI\n" +
			 "- modelDir: folder of the StarDist models added by the user\n" +
			 "- title of the image showing the result (setup mode)\n" +
			 "- actions proposed after the step, separated by ','");
	}
	imgTitle = argArray[0];
	settingDir = argArray[1];
	if (!endsWith(settingDir, "/") && !endsWith(settingDir, "\\")) settingDir = settingDir + "/";
	modeStr = toLowerCase(argArray[2]);
	nameChannel = argArray[3];
	soiName = argArray[4];
	modelDir = argArray[5];
	if (!endsWith(modelDir, "/") && !endsWith(modelDir, "\\")) modelDir = modelDir + "/";
	imgTitleAfterStr = argArray[6];
	possibleActionArray = split(argArray[7], ",");
	channelLabelStr = "-";
	textColorStr = "black";
	if (argArray.length > 9) {
		channelLabelStr = argArray[8];
		textColorStr = argArray[9];
	}
	possibleActionArray[possibleActionArray.length] = "Reset";
	possibleActionArray[possibleActionArray.length] = "Stop Macro";

	if (!isOpen(imgTitle)) exit("Error in runInteractiveStarDist: image not found: " + imgTitle);
	selectImage(imgTitle);
	getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
	if (channelsInt > 1 || slicesInt > 1 || framesInt > 1) exit("Error in runInteractiveStarDist: the image should have one channel, one slice and one frame");
	if (!File.exists(settingDir)) exit("Error in runInteractiveStarDist: setting folder does not exist\n" + settingDir);
	if (modeStr != "setup" && modeStr != "batch") exit("Error in runInteractiveStarDist: invalid mode (only setup or batch)");
	isRgbImg = bitDepth() == 24;
	getPixelSize(unitStr, pixelWidthNum, pixelHeightNum);

	// Models for this type of image
	imageTypeStr = "grayscale";
	if (isRgbImg) imageTypeStr = "rgb";
	modelArray = split(runMacro(coreDir + "listStarDistModels.ijm", modelDir + "||" + imageTypeStr), "(\\|\\|)");

	//------------------------------------------------------------
	// 1.3 Load the settings of this channel if they exist, otherwise initialize them
	close(tableNameStr);
	runMacro(utilsDir + "ensureTable.ijm", tableNameStr + "||" + settingDir);
	runMacro(utilsDir + "openTableIfExists.ijm", tableNameStr + "||" + settingDir);
	isAlreadySet = 0;
	settingRowInt = getSettingRow(nameChannel);
	if (settingRowInt >= 0) {
		print("StarDist setting for " + nameChannel + " found");
		isAlreadySet = loadSetting(settingRowInt);
		if (!isAlreadySet) {
			close(tableNameStr);
			showMessage("Zone Analyzer", tableNameStr + " is corrupted (see the Log):\n" + settingDir + tableNameStr + "\nYou need to delete it.");
			return "stop macro";
		}
	}
	close(tableNameStr);
	if (!isAlreadySet) {
		if (modeStr == "batch") {
			showMessage("Zone Analyzer", "StarDist setting for " + nameChannel + " NOT found.\nYou need to set up the StarDist setting first (setup mode).");
			return "stop macro";
		}
		print("StarDist setting for " + nameChannel + " NOT found: initialize the setting");
		initializeSetting();
	}

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Batch mode
	if (modeStr == "batch") {
		if (!isModelAvailable(modelStr)) {
			showMessage("Zone Analyzer", "The StarDist model of " + nameChannel + " was not found:\n" + modelDir + modelStr + ".zip\n" +
						"Add the model to the folder of the StarDist models, or choose another model (setup mode).");
			return "stop macro";
		}
		checkModelFile();
		countInt = runStarDist();
		print(nameChannel + ": " + countInt + " object(s) detected by StarDist");
		return "ok";
	}

	//------------------------------------------------------------
	// 2.2 Setup mode
	retStr = doSetup(isAlreadySet);
	return retStr;

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Settings

	function getSettingRow(nameStr) {
		// Row of starDistSetting.csv corresponding to the channel, or -1
		if (!isOpen(tableNameStr)) return -1;
		if (Table.size(tableNameStr) == 0) return -1;
		if (!Table.columnExists("channel", tableNameStr)) return -1;
		for (r = 0; r < Table.size(tableNameStr); r++) {
			if (Table.getString("channel", r, tableNameStr) == nameStr) return r;
		}
		return -1;
	}

	function loadSetting(rowInt) {
		// Load the settings of a row of starDistSetting.csv. Return 1 if ok, 0 if the model is missing.
		// The other columns take their default value if they are missing (files of previous versions).
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		modelStr = getStrSetting("model", rowInt, "");
		if (modelStr == "") {
			print("Column **model** NOT found in " + tableNameStr);
			return 0;
		}
		percentileLowNum = getNumSetting("percentileLow", rowInt, 1);
		percentileHighNum = getNumSetting("percentileHigh", rowInt, 99.8);
		// Thresholds: "optimized" (values of the model) or "custom" (values of the user).
		// Files of previous versions have no thresholdMode: their thresholds were chosen by the user (custom).
		thresholdModeStr = toLowerCase(getStrSetting("thresholdMode", rowInt, "custom"));
		customProbThreshNum = getNumSetting("customProbThresh", rowInt, getNumSetting("probThresh", rowInt, 0.5));
		customNmsThreshNum = getNumSetting("customNmsThresh", rowInt, getNumSetting("nmsThresh", rowInt, 0.4));
		setModelThresholds(modelStr);
		applyThresholdMode();
		nTilesInt = round(getNumSetting("nTiles", rowInt, 0));
		excludeBoundaryInt = round(getNumSetting("excludeBoundary", rowInt, 2));
		summaryStr = getSettingSummary();
		print(summaryStr);
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		return 1;
	}

	function getStrSetting(columnNameStr, rowInt, defaultStr) {
		// Text of a cell of starDistSetting.csv, or defaultStr if the column is missing or the cell is empty
		if (!Table.columnExists(columnNameStr, tableNameStr)) return defaultStr;
		valueStr = String.trim(Table.getString(columnNameStr, rowInt, tableNameStr));
		if (valueStr == "" || valueStr == "NaN") return defaultStr;
		return valueStr;
	}

	function getNumSetting(columnNameStr, rowInt, defaultNum) {
		// Number of a cell of starDistSetting.csv, or defaultNum if the column is missing or the cell is not a number
		if (!Table.columnExists(columnNameStr, tableNameStr)) return defaultNum;
		// Table.get first: Table.getString writes a number read from a .csv file with 3 decimals only
		valueNum = Table.get(columnNameStr, rowInt, tableNameStr);
		if (isNaN(valueNum)) valueNum = parseFloat(Table.getString(columnNameStr, rowInt, tableNameStr));
		if (isNaN(valueNum)) return defaultNum;
		return valueNum;
	}

	function initializeSetting() {
		// Default settings, used the first time a channel is set up
		print("Initialize variables");
		if (isRgbImg) modelStr = "Versatile (H&E nuclei)";
		else modelStr = "Versatile (fluorescent nuclei)";
		percentileLowNum = 1;
		percentileHighNum = 99.8;
		thresholdModeStr = "optimized";
		setModelThresholds(modelStr);
		customProbThreshNum = optProbThreshNum;
		customNmsThreshNum = optNmsThreshNum;
		applyThresholdMode();
		nTilesInt = 0;
		excludeBoundaryInt = 2;
		print("Initial setting loaded...");
	}

	function saveSetting() {
		// Save the settings of the channel in starDistSetting.csv (the row of the channel is replaced)
		print("Saving StarDist setting...");
		close(tableNameStr);
		runMacro(utilsDir + "openTableIfExists.ijm", tableNameStr + "||" + settingDir);
		rowInt = getSettingRow(nameChannel);
		if (rowInt < 0) rowInt = Table.size(tableNameStr);
		else print("Reset setting for " + nameChannel);

		// Model file (record: the model of the folder may be replaced later)
		modelFileStr = "StarDist plugin";
		modelSizeNum = 0;
		modelDateStr = "-";
		if (!isBuiltInModel(modelStr)) {
			modelFileStr = modelDir + modelStr + ".zip";
			modelSizeNum = File.length(modelFileStr);
			modelDateStr = File.dateLastModified(modelFileStr);
		}
		getDateAndTime(yearInt, monthInt, dayOfWeekInt, dayOfMonthInt, hourInt, minuteInt, secondInt, msecInt);
		dateStr = "" + yearInt + "-" + IJ.pad(monthInt + 1, 2) + "-" + IJ.pad(dayOfMonthInt, 2);

		Table.set("channel", rowInt, nameChannel, tableNameStr);
		Table.set("soiName", rowInt, soiName, tableNameStr);
		Table.set("model", rowInt, modelStr, tableNameStr);
		Table.set("modelFile", rowInt, modelFileStr, tableNameStr);
		Table.set("modelFileSize", rowInt, modelSizeNum, tableNameStr);
		Table.set("modelFileDate", rowInt, modelDateStr, tableNameStr);
		Table.set("normalizeInput", rowInt, 1, tableNameStr); // always normalized (record)
		// Thresholds saved as text: a number of the table is saved with 3 decimals only
		Table.set("percentileLow", rowInt, d2s(percentileLowNum, 3), tableNameStr);
		Table.set("percentileHigh", rowInt, d2s(percentileHighNum, 3), tableNameStr);
		Table.set("thresholdMode", rowInt, thresholdModeStr, tableNameStr);
		Table.set("probThresh", rowInt, d2s(probThreshNum, 6), tableNameStr); // thresholds used
		Table.set("nmsThresh", rowInt, d2s(nmsThreshNum, 6), tableNameStr);
		Table.set("customProbThresh", rowInt, d2s(customProbThreshNum, 6), tableNameStr);
		Table.set("customNmsThresh", rowInt, d2s(customNmsThreshNum, 6), tableNameStr);
		Table.set("nTiles", rowInt, nTilesInt, tableNameStr);
		Table.set("excludeBoundary", rowInt, excludeBoundaryInt, tableNameStr);
		Table.set("date", rowInt, dateStr, tableNameStr);
		// Size filter of the previous versions: now in the step Analyze Particles (thresholdSetting.csv)
		if (Table.columnExists("minSize", tableNameStr)) Table.deleteColumn("minSize", tableNameStr);
		if (Table.columnExists("maxSize", tableNameStr)) Table.deleteColumn("maxSize", tableNameStr);
		// Table.open reads the thresholds of the other rows as numbers, and Table.save writes numbers with 3 decimals
		// only: they are written again as text
		for (r = 0; r < Table.size(tableNameStr); r++) {
			if (r == rowInt) continue;
			Table.set("percentileLow", r, d2s(Table.get("percentileLow", r, tableNameStr), 3), tableNameStr);
			Table.set("percentileHigh", r, d2s(Table.get("percentileHigh", r, tableNameStr), 3), tableNameStr);
			Table.set("probThresh", r, d2s(Table.get("probThresh", r, tableNameStr), 6), tableNameStr);
			Table.set("nmsThresh", r, d2s(Table.get("nmsThresh", r, tableNameStr), 6), tableNameStr);
			if (Table.columnExists("customProbThresh", tableNameStr)) {
				Table.set("customProbThresh", r, d2s(Table.get("customProbThresh", r, tableNameStr), 6), tableNameStr);
				Table.set("customNmsThresh", r, d2s(Table.get("customNmsThresh", r, tableNameStr), 6), tableNameStr);
			}
		}
		Table.update(tableNameStr);
		Table.save(settingDir + tableNameStr, tableNameStr);
		close(tableNameStr);
		print("StarDist setting saved in " + settingDir);
		print("Configuration done for " + nameChannel);
	}

	function getSettingSummary() {
		// Settings in one text (displayed in the dialogs and in the Log)
		summaryStr = "Model: " + modelStr + "\n";
		summaryStr = summaryStr + "Percentiles: " + percentileLowNum + " - " + percentileHighNum +
					 "   |   Thresholds (" + thresholdModeStr + "): probability " + d2s(probThreshNum, 4) + ", overlap " + d2s(nmsThreshNum, 4) + "\n" +
					 "Tiles: " + getTilesText() + "   |   Boundary exclusion: " + excludeBoundaryInt + " px";
		return summaryStr;
	}

	function askSetting() {
		// Dialog of the StarDist settings. Return 1 if the settings are valid, 0 otherwise (a message is shown).
		// The image is always normalized (needed by the models). The thresholds are either the thresholds optimized
		// for the model (fixed values, shown as text) or the thresholds entered by the user.
		defaultModelStr = modelStr;
		if (!isInArray(modelStr, modelArray)) {
			print("WARNING: the model " + modelStr + " was not found in " + modelDir);
			defaultModelStr = modelArray[0];
		}
		// Choice of the thresholds: the optimized values are written in the text of the first choice
		modeArray = newArray("Optimized: Probability: " + d2s(optProbThreshNum, 4) + " - Overlap: " + d2s(optNmsThreshNum, 4), "Custom");
		defaultModeStr = modeArray[0];
		if (thresholdModeStr == "custom") defaultModeStr = modeArray[1];
		lineStr = "-----------------------------------------------";

		Dialog.createNonBlocking("StarDist Settings: " + nameChannel);
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		if (channelLabelStr != "-") Dialog.addMessage(channelLabelStr, 14, textColorStr);
		if (channelLabelStr == "-") Dialog.addMessage("Channel: " + nameChannel + "   -   SOI: " + soiName);
		else Dialog.addMessage("SOI: " + soiName);
		Dialog.addChoice("Model:", modelArray, defaultModelStr);
		Dialog.addMessage("Normalization of the image (percentiles of the pixel values):");
		Dialog.addNumber("Percentile low:", percentileLowNum, 1, 6, "");
		Dialog.addNumber("Percentile high:", percentileHighNum, 1, 6, "");
		Dialog.addMessage(lineStr);
		Dialog.addRadioButtonGroup("Detection of the objects: Choose threshold", modeArray, 2, 1, defaultModeStr);
		Dialog.addNumber("Probability:", customProbThreshNum, 4, 6, "(0-1)");
		Dialog.addNumber("Overlap:", customNmsThreshNum, 4, 6, "(0-1)");
		Dialog.addMessage("Higher probability: fewer objects (only the most certain ones).\n" +
						  "Higher overlap: more overlapping objects are kept.");
		Dialog.addMessage(lineStr);
		Dialog.addMessage("Advanced:");
		Dialog.addNumber("Number of tiles (0 = automatic):", nTilesInt, 0, 6, "");
		Dialog.addNumber("Boundary exclusion:", excludeBoundaryInt, 0, 6, "pixels");
		Dialog.addMessage(lineStr);
		Dialog.addMessage("The objects detected are filtered (size, circularity, edges) at the next step, Analyze Particles.");
		Dialog.show();

		modelStr = Dialog.getChoice();
		percentileLowNum = Dialog.getNumber();
		percentileHighNum = Dialog.getNumber();
		thresholdModeStr = "custom";
		if (startsWith(toLowerCase(Dialog.getRadioButton()), "optimized")) thresholdModeStr = "optimized";
		customProbThreshNum = Dialog.getNumber();
		customNmsThreshNum = Dialog.getNumber();
		nTilesInt = round(Dialog.getNumber());
		excludeBoundaryInt = round(Dialog.getNumber());
		setModelThresholds(modelStr);
		applyThresholdMode();

		// Check the settings
		if (isNaN(percentileLowNum) || isNaN(percentileHighNum) || percentileLowNum < 0 || percentileHighNum > 100 || percentileLowNum >= percentileHighNum) {
			showMessage("Zone Analyzer", "The percentiles must be between 0 and 100, and the low percentile lower than the high percentile.");
			return 0;
		}
		if (isNaN(probThreshNum) || isNaN(nmsThreshNum) || probThreshNum < 0 || probThreshNum > 1 || nmsThreshNum < 0 || nmsThreshNum > 1) {
			showMessage("Zone Analyzer", "The custom probability and overlap must be between 0 and 1.");
			return 0;
		}
		if (isNaN(nTilesInt) || isNaN(excludeBoundaryInt) || nTilesInt < 0 || excludeBoundaryInt < 0) {
			showMessage("Zone Analyzer", "The number of tiles and the boundary exclusion must be positive (or 0).");
			return 0;
		}
		if (!isModelAvailable(modelStr)) {
			showMessage("Zone Analyzer", "The model file was not found:\n" + modelDir + modelStr + ".zip");
			return 0;
		}

		print("Settings chosen for " + nameChannel + ":");
		summaryStr = getSettingSummary();
		print(summaryStr);
		return 1;
	}

	//------------------------------------------------------------
	// 3.2 Models

	function isBuiltInModel(modelName) {
		// 1 if the model is one of the 3 models of the StarDist plugin
		if (modelName == "Versatile (fluorescent nuclei)") return 1;
		if (modelName == "Versatile (H&E nuclei)") return 1;
		if (modelName == "DSB 2018 (from StarDist 2D paper)") return 1;
		return 0;
	}

	function isModelAvailable(modelName) {
		// 1 if the model can be used: model of the plugin, or file <name>.zip in the folder of the models
		if (isBuiltInModel(modelName)) return 1;
		// File.exists returns a text ("1" or "0"): a number is returned, to be used in a condition
		if (File.exists(modelDir + modelName + ".zip")) return 1;
		return 0;
	}

	function checkModelFile() {
		// Warn (Log) if the file of the model was replaced since the settings were saved
		if (isBuiltInModel(modelStr)) return;
		close(tableNameStr);
		runMacro(utilsDir + "openTableIfExists.ijm", tableNameStr + "||" + settingDir);
		rowInt = getSettingRow(nameChannel);
		savedSizeNum = -1;
		if (rowInt >= 0) savedSizeNum = getNumSetting("modelFileSize", rowInt, -1);
		close(tableNameStr);
		if (savedSizeNum >= 0 && savedSizeNum != File.length(modelDir + modelStr + ".zip")) {
			print("WARNING: the file of the model " + modelStr + " was replaced since the settings of " + nameChannel + " were saved.");
			print("         Check the settings again (setup mode).");
		}
	}

	function setModelThresholds(modelName) {
		// Thresholds optimized for the model (optProbThreshNum, optNmsThreshNum): values of the StarDist plugin for its
		// 3 models, file <name>_thresholds.json for a model of the folder (if it exists), otherwise default values of StarDist
		if (modelName == "Versatile (fluorescent nuclei)") {
			optProbThreshNum = 0.479071;
			optNmsThreshNum = 0.3;
		} else if (modelName == "Versatile (H&E nuclei)") {
			optProbThreshNum = 0.692478;
			optNmsThreshNum = 0.3;
		} else if (modelName == "DSB 2018 (from StarDist 2D paper)") {
			optProbThreshNum = 0.417819;
			optNmsThreshNum = 0.5;
		} else {
			optProbThreshNum = 0.5;
			optNmsThreshNum = 0.4;
			jsonPath = modelDir + modelName + "_thresholds.json";
			if (File.exists(jsonPath)) {
				jsonStr = File.openAsString(jsonPath);
				probNum = getJsonNumber(jsonStr, "prob");
				nmsNum = getJsonNumber(jsonStr, "nms");
				if (!isNaN(probNum) && !isNaN(nmsNum)) {
					optProbThreshNum = probNum;
					optNmsThreshNum = nmsNum;
				}
			} else {
				print("No optimized thresholds for " + modelName + " (" + modelName + "_thresholds.json): default values of StarDist used");
			}
		}
	}

	function applyThresholdMode() {
		// Thresholds used by StarDist: optimized for the model, or entered by the user
		if (thresholdModeStr == "custom") {
			probThreshNum = customProbThreshNum;
			nmsThreshNum = customNmsThreshNum;
		} else {
			thresholdModeStr = "optimized";
			probThreshNum = optProbThreshNum;
			nmsThreshNum = optNmsThreshNum;
		}
	}

	function getJsonNumber(jsonStr, keyStr) {
		// Number following "keyStr": in a simple JSON text (e.g. {"prob": 0.48, "nms": 0.3}), or NaN
		startInt = indexOf(jsonStr, "\"" + keyStr + "\"");
		if (startInt < 0) return NaN;
		startInt = indexOf(jsonStr, ":", startInt);
		if (startInt < 0) return NaN;
		endInt = startInt + 1;
		while (endInt < lengthOf(jsonStr)) {
			charStr = substring(jsonStr, endInt, endInt + 1);
			if (charStr == "," || charStr == "}") break;
			endInt++;
		}
		return parseFloat(String.trim(substring(jsonStr, startInt + 1, endInt)));
	}

	//------------------------------------------------------------
	// 3.3 StarDist

	function doSetup(isAlreadySet) {
		// Setup mode: StarDist is run with the settings of the user and the result is shown next to the result of the
		// previous settings ("Reset"), until the user leaves the step. Return the action chosen (objects in the
		// ROI Manager) or "stop macro".
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Set up StarDist");
		curTitleStr = imgTitleAfterStr;
		prevTitleStr = imgTitleAfterStr + "_previous";
		close(curTitleStr);
		close(prevTitleStr);
		selectImage(imgTitle);
		run("Select None");
		if (!isRgbImg) {
			resetMinAndMax();
			run("Enhance Contrast", "saturated=0.35"); // display only: the pixel values do not change
		}
		lineWidthInt = maxOf(1, round(maxOf(getWidth(), getHeight()) / 2000));
		runMacro(utilsDir + "setImgLocation.ijm", imgTitle);

		// The settings are always asked first (filled with the saved settings of the channel, if any): StarDist is not
		// run before the user validates them (also when the user comes back to this step)
		if (!isModelAvailable(modelStr)) print("WARNING: the model " + modelStr + " was not found in " + modelDir + ": choose another model");
		iterInt = 0;
		prevSummaryStr = "";
		prevCountInt = 0;
		while (true) {
			// 1. Settings
			// (after "Reset", the windows of the last check stay synchronized until the settings are validated)
			if (!askSetting()) continue;
			runMacro(utilsDir + "synchronizeImages.ijm", "stop");

			// 2. StarDist
			showStatus("StarDist is running on " + nameChannel + "...");
			countInt = runStarDist();
			summaryStr = getSettingSummary();
			print(nameChannel + ": " + countInt + " object(s) detected by StarDist");

			// 3. Result of the new settings, next to the result of the previous settings (or to the image for the first try)
			if (iterInt > 0) {
				close(prevTitleStr);
				selectImage(curTitleStr);
				rename(prevTitleStr);
			} else {
				close(curTitleStr);
			}
			selectImage(imgTitle);
			run("Select None");
			run("Duplicate...", "title=[" + curTitleStr + "]");
			showRoisAsOverlay(curTitleStr, lineWidthInt);
			otherTitleStr = imgTitle;
			if (iterInt > 0) otherTitleStr = prevTitleStr;
			showSynchronizedImages(curTitleStr, otherTitleStr);

			// 4. Check
			Dialog.createNonBlocking("Check StarDist: " + nameChannel);
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			if (channelLabelStr != "-") Dialog.addMessage(channelLabelStr, 14, textColorStr);
			Dialog.addMessage("The window " + curTitleStr + " shows the objects detected by StarDist (yellow).\n" +
							  "It is synchronized with the window " + otherTitleStr + " (zoom, position, cursor).");
			if (iterInt > 0) {
				Dialog.addMessage("PREVIOUS settings (window " + prevTitleStr + "): " + prevCountInt + " object(s)\n" + prevSummaryStr);
			}
			Dialog.addMessage("CURRENT settings: " + countInt + " object(s)\n" + summaryStr);
			if (countInt == 0) {
				Dialog.addMessage("No object detected. If an error is written in the Console window, check that the update sites\n" +
								  "CSBDeep, StarDist and TensorFlow are activated (Help > Update... > Manage Update Sites).");
			}
			Dialog.addMessage("");
			Dialog.addRadioButtonGroup("What do you want to do?", possibleActionArray, possibleActionArray.length, 1, possibleActionArray[0]);
			Dialog.show();
			actionStr = Dialog.getRadioButton();
			choiceStr = toLowerCase(actionStr);
			print("Choice is: " + choiceStr);

			// The windows can be moved again ("Reset": they stay synchronized while the settings are changed)
			if (choiceStr != "reset") runMacro(utilsDir + "synchronizeImages.ijm", "stop");
			if (choiceStr == "stop macro") return "stop macro";
			if (choiceStr != "reset") break; // next or previous step: the current settings are kept
			prevSummaryStr = summaryStr;
			prevCountInt = countInt;
			iterInt++;
		}

		// The objects of the current settings are in the ROI Manager; the image of the result stays open. They are also
		// saved for the step Analyze Particles (an empty ROI Manager cannot be saved: the file is deleted)
		saveSetting();
		close(prevTitleStr);
		tempRoiPath = getDirectory("temp") + "manualThresholdSegmentationROI.zip";
		if (File.exists(tempRoiPath)) File.delete(tempRoiPath);
		if (roiManager("count") > 0) {
			roiManager("deselect");
			roiManager("save", tempRoiPath);
		}
		return actionStr;
	}

	function runStarDist() {
		// Run StarDist on a copy of the image with the current settings. The objects are put in the ROI Manager
		// (StarDist empties it first). Return the number of objects.
		inputTitleStr = "za_stardist_input"; // simple title: it is written in the arguments of StarDist
		close(inputTitleStr);
		selectImage(imgTitle);
		run("Select None");
		run("Duplicate...", "title=" + inputTitleStr);
		roiManager("reset");

		argsStr = getStarDistArgs(inputTitleStr);
		print("StarDist arguments: " + argsStr);
		run("Command From Macro", "command=[de.csbdresden.stardist.StarDist2D], args=[" + argsStr + "], process=[false]");
		close(inputTitleStr);
		return roiManager("count");
	}

	function getStarDistArgs(inputTitleStr) {
		// Arguments of StarDist 2D (command "Command From Macro" of the StarDist plugin)
		if (isBuiltInModel(modelStr)) {
			modelArgStr = "'modelChoice':'" + modelStr + "', ";
		} else {
			// "/" in the path: the arguments are read as JSON, where "\" is a special character
			modelPath = replace(modelDir + modelStr + ".zip", "\\\\", "/");
			modelArgStr = "'modelChoice':'Model (.zip) from File', 'modelFile':'" + modelPath + "', ";
		}
		tilesInt = nTilesInt;
		if (tilesInt <= 0) tilesInt = getAutoTiles();

		argsStr = "'input':'" + inputTitleStr + "', " + modelArgStr +
				  "'normalizeInput':'true', " +
				  "'percentileBottom':'" + d2s(percentileLowNum, 3) + "', " +
				  "'percentileTop':'" + d2s(percentileHighNum, 3) + "', " +
				  "'probThresh':'" + d2s(probThreshNum, 6) + "', " +
				  "'nmsThresh':'" + d2s(nmsThreshNum, 6) + "', " +
				  "'outputType':'ROI Manager', " +
				  "'nTiles':'" + tilesInt + "', " +
				  "'excludeBoundary':'" + excludeBoundaryInt + "', " +
				  "'roiPosition':'Automatic', 'verbose':'false', 'showCsbdeepProgress':'false', 'showProbAndDist':'false'";
		return argsStr;
	}

	function getAutoTiles() {
		// Automatic number of tiles: one tile per 2048 x 2048 pixels (limits the memory used by TensorFlow)
		selectImage(imgTitle);
		return maxOf(1, Math.ceil(getWidth() * getHeight() / (2048 * 2048)));
	}

	function getTilesText() {
		// Number of tiles, as displayed in the dialogs
		if (nTilesInt > 0) return "" + nTilesInt;
		return "automatic (" + getAutoTiles() + ")";
	}

	function showRoisAsOverlay(titleStr, lineWidthInt) {
		// Show the objects of the ROI Manager in the overlay of the image (the ROI Manager is not changed).
		// run("From ROI Manager") is not used: it fails if the user closed the ROI Manager window.
		// Batch mode: the image is not redrawn for each object (faster with many objects).
		setBatchMode(true);
		selectImage(titleStr);
		run("Remove Overlay");
		for (r = 0; r < roiManager("count"); r++) {
			roiManager("select", r);
			Overlay.addSelection("yellow", lineWidthInt);
		}
		roiManager("deselect");
		run("Select None");
		setBatchMode(false);
		roiManager("Show None");
	}

	function showSynchronizedImages(titleAStr, titleBStr) {
		// Show the two images in the whole image zone, synchronized (zoom, position, cursor), as in Segmentation Viewer.
		// The other images (previous steps) are put behind the first window. titleAStr is the active image at the end.
		runMacro(utilsDir + "tileImages.ijm", "0||0||65||90||" + titleAStr + "||" + titleBStr);
		selectImage(titleAStr);
		getLocationAndSize(xInt, yInt, winWidthInt, winHeightInt);
		imgArray = getList("image.titles");
		// Twice: a window can still be moved by ImageJ just after the first pass (see tileImages)
		for (passInt = 0; passInt < 2; passInt++) {
			if (passInt == 1) wait(150);
			for (i = 0; i < imgArray.length; i++) {
				if (imgArray[i] == titleAStr || imgArray[i] == titleBStr) continue;
				selectImage(imgArray[i]);
				setLocation(xInt, yInt, winWidthInt, winHeightInt);
			}
		}
		// The objects are shown by the overlay of the results only, not by the ROI Manager
		selectImage(titleBStr);
		roiManager("Show None");
		selectImage(titleAStr);
		roiManager("Show None");
		runMacro(utilsDir + "synchronizeImages.ijm", "start||" + titleAStr + "||" + titleBStr);
		selectImage(titleAStr);
	}

	//------------------------------------------------------------
	// 3.4 Tools

	function isInArray(valueStr, inputArray) {
		// Return 1 if valueStr is an element of inputArray
		for (i = 0; i < inputArray.length; i++) {
			if ("" + inputArray[i] == valueStr) return 1;
		}
		return 0;
	}
}
