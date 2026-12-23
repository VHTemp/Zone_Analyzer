/**
 * @name        StarDist_Segmentation_(RGB)
 * @location    Fiji/macros/za_library/SOI_Segmentation/
 * @description Script used to define the Signals Of Interest (SOI) of RGB images (e.g.
 *              histology) with StarDist 2D, a deep learning method that detects objects with a star-convex shape
 *              (nuclei, cells). Several markers can be segmented, each with its own model. Each marker is segmented
 *              with runInteractiveRGBSegmentation in 5 steps: color correction, brightness, subtract background and
 *              blur, StarDist (runInteractiveStarDist), then Analyze Particles (filter of the objects detected: size,
 *              circularity, edges), with the same logic as StarDist_Segmentation_(Grayscale):
 *                - setup mode: the settings of each marker are defined/checked on images opened one after the other
 *                  (random image or chosen image); at the StarDist step, the result of new settings is shown next to
 *                  the result of the previous settings (synchronized windows); the SOI are not saved
 *                - segmentation: the saved settings are applied to the images and the SOI are saved
 *              All the markers of an image are segmented, then the next image is opened.
 *              The models are the model of the StarDist plugin trained on histology images (Versatile (H&E nuclei))
 *              and the models added by the user to the folder of the StarDist models for RGB images, shared by all the
 *              projects (by default Fiji.app/za_models/StarDist/rgb/, outside za_library/: kept when Zone Analyzer is
 *              updated; see manageStarDistModels). Grayscale images are segmented with StarDist segmentation
 *              (grayscale). Requires the update sites CSBDeep, StarDist and TensorFlow.
 *
 * @usage       Called by Plugins > Zone Analyzer > SOI segmentation > StarDist segmentation when the images of the project are
 *              RGB images (general_setting.csv). The script of the menu does step 1 and initializes the project:
 *              runMacro(getDirectory("macros") + "za_library/SOI_Segmentation/StarDist_Segmentation_(RGB).ijm", imgDir + "||" + isRefImgUsed + "||" + isSetupMode);
 *                1. Choose the folder containing the images, whether a specific image is used to set up StarDist,
 *                   and whether you start with the setup mode.
 *                2. Check the StarDist models: add a model (.zip exported for Fiji) or change the folder of the models.
 *                3. Give the names of the markers to segment (the markers of the last segmentation are proposed;
 *                   default: Nuclei_StarDist).
 *                4. Setup mode: define the settings of each marker, image after image.
 *                5. Segmentation of the images (only the images not segmented yet, or all images again).
 *
 * @param imgDir        folder containing the images
 * @param isRefImgUsed  1: a specific image is chosen by the user to set up the settings; 0: random image
 * @param isSetupMode   1: start with the setup mode; 0: segmentation with the saved settings
 *
 * @return      nothing
 *
 * @output      SOI/<imgTitle>/<marker>.zip : SOI of each marker (or <marker>_abs.txt if no object)
 *              za_setting/SOI/StarDist/starDistSetting.csv : StarDist settings of each marker (column channel = marker)
 *              za_setting/SOI/StarDist/rgbThresholdSetting.csv : color correction, brightness, background and blur
 *              settings of each marker
 *              za_setting/SOI/StarDist/usedMarkers.csv : markers chosen for the segmentation
 *              <folder of the StarDist models>/rgb/<model>.zip (+ <model>_thresholds.json) : models added by the user
 *              how_to_cite.txt
 *              analysis_report.md : entry of the segmentation (versions, parameters, settings, result)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Input folder and options
//    2.2 StarDist models
//    2.3 Markers
//    2.4 Setup mode
//    2.5 Segmentation of the images
// 3. Functions
//    3.1 Markers
//    3.2 Segmentation
//    3.3 Tools
//    3.4 Analysis report

var macroNameStr = "StarDist_Segmentation_(RGB)"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;
var imgDir, parentDir, settingDir, soiSettingDir, soiDir, starDistSettingDir, modelDir;
var imgArray, nameChannelArray, markerArray, isOverwritten;
var starDistTableStr = "starDistSetting.csv";
var reportParentDir = "";   // analysis report: project folder ("" when no entry is open)
var reportDoneInt, reportTotalInt, reportStartTimeNum; // analysis report: images processed, images to process, start (ms)
var reportCountLabelStr = "Images segmented"; // analysis report: label of the number of images processed
var reportResultStr = "";   // analysis report: other results ("||name||value||...")
var reportPixelUnitArray, reportPixelRefWArray, reportPixelRefHArray; // analysis report: groups of pixel sizes (unit, reference size)
var reportPixelMinWArray, reportPixelMaxWArray, reportPixelMinHArray, reportPixelMaxHArray; // analysis report: range of each group
var reportPixelSquareArray, reportPixelCountArray, reportPixelImagesArray; // analysis report: square pixels, number and names of images
var reportPixelUnitStr = "";  // analysis report: unit of the current image ("" = not read, see readReportPixelSize)
var reportPixelWidthNum, reportPixelHeightNum; // analysis report: pixel size of the current image

macro "StarDist_Segmentation_(RGB)" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	print("call: StarDist_Segmentation_(RGB)");
	run("Set Measurements...", "area redirect=None decimal=3");

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Input folder and options: chosen in the script of the menu, which also initialized the project
	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length != 3) exit("StarDist_Segmentation_(RGB) is run by Plugins > Zone Analyzer > SOI segmentation > StarDist segmentation");
	imgDir = argArray[0];
	isRefImgUsed = 0;
	if (parseInt(argArray[1]) == 1) isRefImgUsed = 1;
	isSetupMode = 0;
	if (parseInt(argArray[2]) == 1) isSetupMode = 1;
	if (!endsWith(imgDir, "/") && !endsWith(imgDir, "\\")) imgDir = imgDir + "/";
	print("Directory containing the images: " + imgDir);

	parentDir = File.getParent(imgDir) + "/";
	settingDir = parentDir + "za_setting/";
	soiSettingDir = settingDir + "SOI/";
	soiDir = parentDir + "SOI/";
	starDistSettingDir = runMacro(utilsDir + "ensureDirectory.ijm", "StarDist||" + soiSettingDir);
	print("Directory where the Signals Of Interest will be saved: " + soiDir);
	imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
	print("Number of images detected: " + imgArray.length);
	if (imgArray.length == 0) stopMacro("No image found in " + imgDir);
	loadGeneralSetting();
	if (nameChannelArray[0] != "RGB") stopMacro("The images of this project are not RGB images (general_setting.csv): this script is for RGB images.");

	//------------------------------------------------------------
	// 2.2 StarDist models (folder za_models/StarDist/rgb/, created with grayscale/ the first time StarDist is used)
	modelDir = runMacro(coreDir + "manageStarDistModels.ijm", "rgb");
	if (isStopRequested(modelDir)) stopFromCalledMacro(modelDir);

	//------------------------------------------------------------
	// 2.3 Markers
	askMarkers();

	// Without saved settings, the setup mode is needed
	missingStr = getMarkersWithoutSetting();
	if (!isSetupMode && missingStr != "") {
		showMessage("Zone Analyzer", "No StarDist setting saved for: " + missingStr + "\nThe setup mode is started to define them.");
		isSetupMode = 1;
	}

	//------------------------------------------------------------
	// 2.4 Setup mode
	if (isSetupMode) {
		print("~~~~~~~~~~~~~~~~~~~~~");
		print("Start the setup session");
		imgCountInt = 0;
		while (isSetupMode) {
			run("Close All");
			print("~~~~~~~~~~~~~~~~~~~~~");
			print("Open image n" + (imgCountInt + 1));
			if (isRefImgUsed) {
				print("Open a specific image");
				File.setDefaultDir(imgDir); // the file browser opens in the image folder
				refImgPath = File.openDialog("Select an image:");
				imgTitle = runMacro(utilsDir + "openImage.ijm", refImgPath);
			} else {
				randomIndexInt = floor(random() * imgArray.length);
				imgTitle = runMacro(utilsDir + "openImage.ijm", imgDir + imgArray[randomIndexInt]);
				print("Open a random image: " + imgTitle);
			}
			if (isStopRequested(imgTitle)) stopFromCalledMacro(imgTitle);

			retStr = performSegmentation(imgTitle, "setup");
			if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
			imgCountInt++;

			Dialog.create("Image n" + imgCountInt + " Done");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("You have defined the StarDist settings of " + markerArray.length + " marker(s).");
			Dialog.addRadioButtonGroup("What do you want to do?", newArray("Open Next Image", "Open A Specific Image", "Stop Setup Session",
									   "Stop Setup Session And Perform Segmentation"), 4, 1, "Open Next Image");
			Dialog.show();
			choiceStr = toLowerCase(Dialog.getRadioButton());

			if (choiceStr == "stop setup session") {
				stopMacro("");
			} else if (choiceStr == "stop setup session and perform segmentation") {
				isSetupMode = 0;
				print("Setup session stopped");
			} else if (choiceStr == "open a specific image") {
				isRefImgUsed = 1;
			} else if (choiceStr == "open next image") {
				isRefImgUsed = 0;
			}
		}
	}

	//------------------------------------------------------------
	// 2.5 Segmentation of the images
	toBeAnalyzedArray = getImagesToSegment();

	// Analysis report: parameters and settings applied to all images
	imagesStr = "images not segmented yet";
	if (isOverwritten) imagesStr = "all images again (SOI replaced)";
	reportMarkersStr = String.join(markerArray, ", ");
	reportModelDir = replace(modelDir, "\\\\", "/");
	paramStr = "Markers segmented||" + reportMarkersStr + "||Images selected||" + imagesStr +
			   "||Steps||color correction, brightness, subtract background and blur, StarDist, analyze particles (filter of the objects)" +
			   "||Folder of the StarDist models||`" + reportModelDir + "`" +
			   "||SOI saved in||`SOI/<image>/<marker>.zip`";
	startAnalysisReport(imgDir, "SOI segmentation - StarDist segmentation", "imagej,stardist", toBeAnalyzedArray.length, paramStr);
	reportMarkersStr = String.join(markerArray, ",");
	addReportSetting("StarDist settings", starDistSettingDir + starDistTableStr, "channel", reportMarkersStr);
	addReportSetting("Settings of the preparation (color correction, brightness, background, blur) and of the filter of the objects",
					 starDistSettingDir + "rgbThresholdSetting.csv", "marker", reportMarkersStr);

	print("~~~~~~~~~~~~~~~~~~~~~");
	print("Start segmentation: " + toBeAnalyzedArray.length + " image(s)");
	for (i = 0; i < toBeAnalyzedArray.length; i++) {
		run("Close All");
		print("~~~~~~~~~~~~~~~~~~~~~");
		print("Open image n" + (i + 1) + "/" + toBeAnalyzedArray.length + ": " + toBeAnalyzedArray[i]);
		imgTitle = runMacro(utilsDir + "openImage.ijm", imgDir + toBeAnalyzedArray[i]);
		if (isStopRequested(imgTitle)) stopFromCalledMacro(imgTitle);
		runMacro(utilsDir + "ensureDirectory.ijm", imgTitle + "||" + soiDir);
		selectImage(imgTitle);
		readReportPixelSize(); // analysis report
		retStr = performSegmentation(imgTitle, "batch");
		if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
		reportDoneInt = i + 1;
		addReportPixelSize(imgTitle);
		print((i + 1) + " out of " + toBeAnalyzedArray.length + " segmented");
	}
	print("All images were processed");
	endAnalysisReport("completed");
	runMacro(utilsDir + "closeAllWindows.ijm");
	showMessage("Zone Analyzer", "Congratulations! All images were segmented.");

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Markers

	function askMarkers() {
		// Ask the names of the markers to segment. The markers of the last segmentation are proposed (Nuclei_StarDist the
		// first time), with the number of images already segmented for each of them. The choice is saved in usedMarkers.csv.
		savedMarkerArray = readMarkerFile(starDistSettingDir + "usedMarkers.csv");
		countMessageStr = "";
		if (savedMarkerArray.length > 0) {
			countMessageStr = "Number of images already segmented for each marker (StarDist):";
			for (m = 0; m < savedMarkerArray.length; m++) {
				countInt = 0;
				for (i = 0; i < imgArray.length; i++) {
					if (isSoiSaved(imgArray[i], savedMarkerArray[m])) countInt++;
				}
				countMessageStr = countMessageStr + "\n" + savedMarkerArray[m] + ": " + countInt + " out of " + imgArray.length;
			}
			print(countMessageStr);
		} else {
			savedMarkerArray = newArray("Nuclei_StarDist");
		}
		// Markers of Interactive segmentation (RGB): their SOI have the same folder, so the names must be different
		otherMarkerArray = readMarkerFile(soiSettingDir + "RGB/usedMarkers.csv");

		defaultArray = Array.copy(savedMarkerArray);
		extraFieldInt = 2; // empty fields to add new markers
		while (true) {
			// Fields of the dialog: the markers already given, then empty fields (at least 4 fields)
			fieldCountInt = defaultArray.length + extraFieldInt;
			if (fieldCountInt < 4) fieldCountInt = 4;
			fieldDefaultArray = newArray(fieldCountInt);
			for (f = 0; f < fieldCountInt; f++) {
				fieldDefaultArray[f] = "";
				if (f < defaultArray.length) fieldDefaultArray[f] = defaultArray[f];
			}

			Dialog.create("Markers (StarDist)");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			if (countMessageStr != "") Dialog.addMessage(countMessageStr);
			Dialog.addMessage("Indicate the names of the markers you want to segment with StarDist (empty fields are ignored).");
			Dialog.addMessage("Each marker has its own model and settings. The name of a marker is the name of its SOI\n" +
							  "(SOI/<image>/<marker>.zip).");
			for (f = 0; f < fieldCountInt; f++) {
				Dialog.addString("Marker " + (f + 1) + ":", fieldDefaultArray[f], 20);
			}
			Dialog.addCheckbox("Add more markers (4 more fields)", false);
			Dialog.show();

			markerArray = newArray();
			markerCountInt = 0;
			for (f = 0; f < fieldCountInt; f++) {
				valueStr = Dialog.getString();
				markerNameStr = cleanName(valueStr);
				if (markerNameStr != "") {
					markerArray[markerCountInt] = markerNameStr;
					markerCountInt++;
				}
			}
			isMoreMarker = Dialog.getCheckbox();
			defaultArray = Array.copy(markerArray);
			extraFieldInt = 2;
			if (isMoreMarker) {
				extraFieldInt = 4;
				continue;
			}
			errorStr = checkMarkerNames(otherMarkerArray);
			if (errorStr == "") break;
			showMessage("Zone Analyzer", errorStr);
		}
		print("User defines " + markerArray.length + " marker(s):");
		Array.print(markerArray);
		saveUsedMarkers();
	}

	function readMarkerFile(tablePath) {
		// Markers saved in a file usedMarkers.csv (column "marker"). Empty array if the file does not exist.
		savedArray = newArray();
		if (!File.exists(tablePath)) return savedArray;
		tableNameStr = File.getName(tablePath);
		close(tableNameStr);
		Table.open(tablePath);
		countInt = 0;
		if (Table.size(tableNameStr) > 0 && Table.columnExists("marker", tableNameStr)) {
			for (r = 0; r < Table.size(tableNameStr); r++) {
				// The text is stored in a variable first: a text function given as argument of cleanName gives an error
				valueStr = Table.getString("marker", r, tableNameStr);
				markerNameStr = cleanName(valueStr);
				if (markerNameStr != "") {
					savedArray[countInt] = markerNameStr;
					countInt++;
				}
			}
		}
		close(tableNameStr);
		return savedArray;
	}

	function saveUsedMarkers() {
		// Save the markers chosen for the segmentation (za_setting/SOI/StarDist/usedMarkers.csv)
		close("usedMarkers.csv");
		Table.create("usedMarkers.csv");
		Table.setColumn("marker", markerArray);
		Table.update;
		Table.save(starDistSettingDir + "usedMarkers.csv");
		close("usedMarkers.csv");
	}

	function cleanName(nameStr) {
		// Name of marker usable as a file name and as an image title: spaces and the characters \ / : * ? " < > | , [ ]
		// replaced by "_"
		nameStr = String.trim(nameStr);
		nameStr = replace(nameStr, " ", "_");
		nameStr = replace(nameStr, "[\\\\/:*?\"<>|,\\[\\]]", "_");
		return nameStr;
	}

	function checkMarkerNames(otherMarkerArray) {
		// "" if the names of the markers can be used, otherwise the problem found
		if (markerArray.length == 0) return "Please give the name of at least one marker.";
		reservedArray = newArray("Mask", "RGB", "ProbaMaps");
		for (m = 0; m < markerArray.length; m++) {
			if (isInArray(markerArray[m], reservedArray)) return "'" + markerArray[m] + "' cannot be used as name of marker. Please choose another name.";
			if (isInArray(markerArray[m], otherMarkerArray)) {
				return "'" + markerArray[m] + "' is a marker of Interactive segmentation (RGB): its SOI would be replaced.\n" +
					   "Please choose another name (e.g. " + markerArray[m] + "_StarDist).";
			}
			for (k = 0; k < m; k++) {
				// "==" ignores the case: "Nuclei" and "nuclei" would be the same file on Windows
				if (markerArray[k] == markerArray[m]) return "Two markers cannot have the same name: " + markerArray[m];
			}
		}
		return "";
	}

	function getMarkersWithoutSetting() {
		// Chosen markers without saved settings (StarDist, and color correction/brightness/background/blur), separated
		// by ", " ("" if all are set up)
		missingStr = "";
		for (m = 0; m < markerArray.length; m++) {
			if (!isMarkerSet(markerArray[m])) {
				if (missingStr != "") missingStr = missingStr + ", ";
				missingStr = missingStr + markerArray[m];
			}
		}
		return missingStr;
	}

	function isMarkerSet(markerNameStr) {
		// 1 if the marker has a row in starDistSetting.csv (column channel) and in rgbThresholdSetting.csv (column marker)
		isStarDistSet = isInTable(starDistTableStr, "channel", markerNameStr);
		isPreparationSet = isInTable("rgbThresholdSetting.csv", "marker", markerNameStr);
		if (isStarDistSet && isPreparationSet) return 1;
		return 0;
	}

	function isInTable(tableStr, columnStr, valueStr) {
		// 1 if the table tableStr of the folder of the StarDist settings has a row with valueStr in the column columnStr
		tablePath = starDistSettingDir + tableStr;
		if (!File.exists(tablePath)) return 0;
		close(tableStr);
		Table.open(tablePath);
		isFound = 0;
		if (Table.size(tableStr) > 0 && Table.columnExists(columnStr, tableStr)) {
			for (r = 0; r < Table.size(tableStr); r++) {
				if (Table.getString(columnStr, r, tableStr) == valueStr) isFound = 1;
			}
		}
		close(tableStr);
		return isFound;
	}

	//------------------------------------------------------------
	// 3.2 Segmentation

	function getImagesToSegment() {
		// Images to segment: if some images are already segmented, the user chooses to segment only the other
		// images, or all images again (their SOI are replaced). Sets isOverwritten.
		isOverwritten = 0;
		toBeAnalyzedArray = newArray();
		countInt = 0;
		doneCountInt = 0;
		for (i = 0; i < imgArray.length; i++) {
			if (isImageSegmented(imgArray[i])) {
				doneCountInt++;
			} else {
				toBeAnalyzedArray[countInt] = imgArray[i];
				countInt++;
			}
		}
		if (doneCountInt == 0) return imgArray;

		Dialog.create("Images Already Segmented");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage(doneCountInt + " image(s) out of " + imgArray.length + " already have the SOI of all the chosen markers.");
		Dialog.addRadioButtonGroup("What do you want to do?", newArray("Segment Only The Images Not Segmented Yet",
								   "Segment All Images Again (the SOI are replaced)", "Stop Macro"), 3, 1, "Segment Only The Images Not Segmented Yet");
		Dialog.show();
		choiceStr = toLowerCase(Dialog.getRadioButton());
		if (choiceStr == "stop macro") stopMacro("");
		if (startsWith(choiceStr, "segment all images again")) {
			isOverwritten = 1;
			return imgArray;
		}
		if (countInt == 0) {
			showMessage("Zone Analyzer", "All images were already segmented for the chosen marker(s).");
			stopMacro("");
		}
		return toBeAnalyzedArray;
	}

	function performSegmentation(imgTitle, modeStr) {
		// Segment each marker with StarDist on a copy of the image (named with the name of the marker).
		// Batch mode: the SOI are saved. Return "ok", "stop macro" or "[aborted]".
		selectImage(imgTitle);
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		if (bitDepth() != 24) {
			showMessage("Zone Analyzer", imgTitle + " is not an RGB image.\nAll the images of the project must be RGB images (general_setting.csv).");
			return "stop macro";
		}
		if (slicesInt > 1 || framesInt > 1) {
			showMessage("Zone Analyzer", "StarDist segmentation works on 2D images (one slice, one frame).\n" +
						imgTitle + ": " + slicesInt + " slices, " + framesInt + " frames.");
			return "stop macro";
		}

		for (m = 0; m < markerArray.length; m++) {
			markerNameStr = markerArray[m];
			if (modeStr == "batch" && !isOverwritten && isSoiSaved(imgTitle, markerNameStr)) {
				print(markerNameStr + " already saved for " + imgTitle + ": not segmented again");
				continue;
			}

			print("//-------------------//");
			print("Marker n" + (m + 1) + ": " + markerNameStr);
			selectImage(imgTitle);
			run("Select None");
			run("Duplicate...", "title=[" + markerNameStr + "]");
			// Steps: color correction, brightness, subtract background and blur, StarDist, analyze particles (filter of the objects)
			retStr = runMacro(coreDir + "runInteractiveRGBSegmentation.ijm", markerNameStr + "||" + starDistSettingDir + "||" + modeStr + "||" +
							  "colorBalance,brightness,sbb,stardist,analyzeParticle||Open Next Image/Marker||Marker: " + markerNameStr + "||black||" +
							  markerNameStr + "||" + modelDir);
			if (isStopRequested(retStr)) return retStr;

			if (modeStr == "batch") saveSoi(imgTitle, markerNameStr);
			else roiManager("reset");
			print(markerNameStr + " processed");
			close(markerNameStr + "_*");
			close(markerNameStr);
		}
		return "ok";
	}

	function saveSoi(imgTitle, markerNameStr) {
		// Save the ROIs of the ROI Manager as SOI of the marker. The ROI Manager cannot save an empty list:
		// the absence of object is saved as an empty text file <marker>_abs.txt
		imgSoiDir = soiDir + imgTitle + "/";
		if (roiManager("count") == 0) {
			File.saveString("", imgSoiDir + markerNameStr + "_abs.txt");
			if (File.exists(imgSoiDir + markerNameStr + ".zip")) File.delete(imgSoiDir + markerNameStr + ".zip");
			print("No SOI for " + markerNameStr + ": " + markerNameStr + "_abs.txt saved");
		} else {
			roiManager("deselect");
			roiManager("save", imgSoiDir + markerNameStr + ".zip");
			if (File.exists(imgSoiDir + markerNameStr + "_abs.txt")) File.delete(imgSoiDir + markerNameStr + "_abs.txt");
			print(roiManager("count") + " SOI saved in " + imgSoiDir + markerNameStr + ".zip");
		}
		roiManager("reset");
	}

	function isSoiSaved(imgTitle, markerNameStr) {
		// 1 if the SOI of the marker was saved for the image
		imgSoiDir = soiDir + imgTitle + "/";
		if (File.exists(imgSoiDir + markerNameStr + ".zip")) return 1;
		if (File.exists(imgSoiDir + markerNameStr + "_abs.txt")) return 1;
		return 0;
	}

	function isImageSegmented(imgTitle) {
		// 1 if the SOI of all the chosen markers were saved for the image
		for (m = 0; m < markerArray.length; m++) {
			if (!isSoiSaved(imgTitle, markerArray[m])) return 0;
		}
		return 1;
	}

	function loadGeneralSetting() {
		// Load the names of the channels from general_setting.csv ("RGB" for RGB images)
		close("general_setting.csv");
		Table.open(settingDir + "general_setting.csv");
		if (!Table.columnExists("nameChannel", "general_setting.csv")) stopMacro("general_setting.csv is corrupted:\n" + settingDir);
		nameChannelArray = Table.getColumn("nameChannel", "general_setting.csv");
		nameChannelArray = Array.deleteValue(nameChannelArray, "");
		close("general_setting.csv");
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Channels: ");
		Array.print(nameChannelArray);
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
	}

	//------------------------------------------------------------
	// 3.3 Tools

	function isInArray(valueStr, inputArray) {
		// Return 1 if valueStr is an element of inputArray (case does not matter)
		for (i = 0; i < inputArray.length; i++) {
			if ("" + inputArray[i] == valueStr) return 1;
		}
		return 0;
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
			print("StarDist segmentation (RGB) stopped: a called macro ended with an error, or a dialog was cancelled.");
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
		print("StarDist_Segmentation_(RGB) stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}

	//------------------------------------------------------------
	// 3.4 Analysis report (analysis_report.md in the project folder, see utils/writeAnalysisReport)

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

	function addReportSetting(titleStr, tablePath, keyColumnStr, keepValuesStr) {
		// Write a settings file (.csv) in the entry of this run (keyColumnStr / keepValuesStr: "-" for none / all rows)
		if (reportParentDir == "") return;
		runMacro(utilsDir + "writeAnalysisReport.ijm", "setting||" + reportParentDir + "||" + titleStr + "||" + tablePath + "||" + keyColumnStr + "||" +
				 keepValuesStr);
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
