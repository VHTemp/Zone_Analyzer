/**
 * @name        Weka_segmentation
 * @location    Fiji/plugins/Zone_Analyzer/SOI_segmentation/
 * @description Script of the Zone Analyzer menu used to define the Signals Of Interest (SOI) with a Trainable Weka
 *              Segmentation (TWS) model trained with Weka_training. The model is loaded only once; then, for each image:
 *                1. the image is prepared as the training images: channels kept or merged (prepareWekaImage), then the
 *                   preparation saved with the model (runInteractiveWekaPreprocessing in batch mode: color correction,
 *                   brightness, subtract background and blur). Models of previous versions: no preparation.
 *                2. the probability maps are computed (applyClassifier) and temporarily saved in SOI/ProbaMaps/
 *                3. the probability map of each chosen class is segmented with runInteractiveSegmentation
 *                   (threshold, analyze particles): setup mode (settings checked/defined) or batch mode
 *                4. the SOI are saved and the probability maps are deleted
 *              Images whose SOI already exist for all the chosen classes are skipped.
 *              (Former scripts Weka_Segmentation and Weka_DefinePOI.)
 *
 * @usage       Plugins > Zone Analyzer > SOI segmentation > Weka segmentation
 *                1. Choose the folder containing the images.
 *                2. Choose the Weka model and the classes to segment (model trained on several channels: choose the
 *                   channel each new class comes from).
 *                3. Setup mode: define the threshold and the settings of Analyze Particles of each class.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      SOI/<imgTitle>/<class>.zip : SOI of each class (or <class>_abs.txt if no signal)
 *              za_setting/SOI/<name>_WekaModel/thresholdSetting.csv : segmentation settings of each class
 *              za_setting/SOI/soi_channel.csv : channel each class comes from (see utils/soiChannel), read by
 *              Colocalization analysis. A class whose name is already linked to another channel is refused.
 *              how_to_cite.txt
 *              analysis_report.md : entry of the segmentation (versions, model, parameters, settings, result)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Input folder
//    2.2 Weka model and classes
//    2.3 Images to segment and mode
//    2.4 Load the model once
//    2.5 Segmentation of each image
// 3. Functions
//    3.1 Model and settings
//    3.2 Trainable Weka Segmentation
//    3.3 SOI
//    3.4 Tools
//    3.5 Analysis report

var macroNameStr = "Weka_segmentation"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;
var imgDir, parentDir, settingDir, soiSettingDir, soiDir, probaMapsDir, tempInputDir;
var modelDir, modelNameStr, modelPath;
var nameChannelArray, useForTrainingArray, colorChannelArray, convertToRgbStr, classArray, segClassArray;
var twsTitleStr, modeStr, imageTypeStr, usedNameStr, isPreprocessingUsed;
var reportParentDir = "";   // analysis report: project folder ("" when no entry is open)
var reportDoneInt, reportTotalInt, reportStartTimeNum; // analysis report: images processed, images to process, start (ms)
var reportCountLabelStr = "Images segmented"; // analysis report: label of the number of images processed
var reportResultStr = "";   // analysis report: other results ("||name||value||...")
var reportPixelUnitArray, reportPixelRefWArray, reportPixelRefHArray; // analysis report: groups of pixel sizes (unit, reference size)
var reportPixelMinWArray, reportPixelMaxWArray, reportPixelMinHArray, reportPixelMaxHArray; // analysis report: range of each group
var reportPixelSquareArray, reportPixelCountArray, reportPixelImagesArray; // analysis report: square pixels, number and names of images
var reportPixelUnitStr = "";  // analysis report: unit of the current image ("" = not read, see readReportPixelSize)
var reportPixelWidthNum, reportPixelHeightNum; // analysis report: pixel size of the current image
var isReportSetupUsed = 0;  // analysis report: setup mode used (the settings of the classes are written at the end of the run)
var reportClassesStr = "";  // analysis report: classes segmented, separated by ","

macro "Weka_segmentation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	retStr = runMacro(coreDir + "setupEnvironment.ijm", "Weka segmentation||Trainable Weka Segmentation");
	print("call: Weka_segmentation");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Input folder
	Dialog.create("Choose Directory");
	Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
	Dialog.addDirectory("Folder containing the images:", "");
	Dialog.show();
	imgDir = Dialog.getString();
	if (imgDir == "") stopMacro("Please select the folder containing the images.");
	if (!endsWith(imgDir, "/") && !endsWith(imgDir, "\\")) imgDir = imgDir + "/";

	retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||Weka_segmentation||imagej,weka");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
	parentDir = File.getParent(imgDir) + "/";
	settingDir = parentDir + "za_setting/";
	soiSettingDir = settingDir + "SOI/";
	soiDir = parentDir + "SOI/";
	probaMapsDir = runMacro(utilsDir + "ensureDirectory.ijm", "ProbaMaps||" + soiDir);
	tempInputDir = getDirectory("temp") + "za_weka_input/";
	File.makeDirectory(tempInputDir);
	imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");

	//------------------------------------------------------------
	// 2.2 Weka model and classes
	chooseModel();
	loadTrainingSetting();
	chooseClasses();
	linkClassesToChannels();

	//------------------------------------------------------------
	// 2.3 Images to segment and mode
	toBeAnalyzedArray = newArray();
	countInt = 0;
	for (i = 0; i < imgArray.length; i++) {
		if (!isImageSegmented(imgArray[i])) {
			toBeAnalyzedArray[countInt] = imgArray[i];
			countInt++;
		}
	}
	print(countInt + " image(s) out of " + imgArray.length + " need to be segmented");
	if (countInt == 0) {
		showMessage("Zone Analyzer", "All images were already segmented for the chosen class(es).\n" +
					"To segment them again, delete their SOI files in " + soiDir);
		stopMacro("");
	}
	modeStr = askUserMode();

	// Analysis report: model, parameters and settings
	writeStartOfReport(toBeAnalyzedArray.length);

	//------------------------------------------------------------
	// 2.4 Load the model once (on the first image)
	firstTitleStr = prepareImage(toBeAnalyzedArray[0]);
	rename("za_weka_first_image");
	if (!startWeka()) stopMacro("The Trainable Weka Segmentation window could not be found.");
	selectImage(twsTitleStr);
	print("Load the classifier: " + modelPath);
	call("trainableSegmentation.Weka_Segmentation.loadClassifier", modelPath);

	//------------------------------------------------------------
	// 2.5 Segmentation of each image
	for (i = 0; i < toBeAnalyzedArray.length; i++) {
		imgTitle = toBeAnalyzedArray[i];
		print("");
		print("-----------------------------------------------------");
		print("Progression: image " + (i + 1) + "/" + toBeAnalyzedArray.length + ": " + imgTitle);

		// Probability maps
		probaPath = computeProbabilityMaps(imgTitle);
		if (probaPath == "") stopMacro("The probability maps of " + imgTitle + " could not be computed (see the Log).");
		open(probaPath);
		probaTitleStr = getTitle();
		run("Stack to Images");
		close(probaTitleStr);

		// Segmentation of each chosen class
		imgSoiDir = runMacro(utilsDir + "ensureDirectory.ijm", imgTitle + "||" + soiDir);
		for (k = 0; k < segClassArray.length; k++) {
			className = segClassArray[k];
			if (!isOpen(className)) {
				print("WARNING: probability map of " + className + " not found");
				continue;
			}
			print("Segmentation of " + className);
			selectImage(className);
			runMacro(utilsDir + "setImgLocation.ijm", className);
			retStr = runMacro(coreDir + "runInteractiveSegmentation.ijm", className + "||" + modelDir + "||" + modeStr + "||threshold,analyzeParticle||" +
							  "Move On To The Next Step Of The Setup Process||Class: " + className + " (probability map)||black");
			if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
			saveSoi(imgSoiDir, className);
			close(className + "_*");
			close(className);
			close("Mask");
		}

		// Close the probability maps and delete them
		for (k = 0; k < classArray.length; k++) {
			close(classArray[k]);
		}
		deleteProbabilityMaps(imgTitle);
		reportDoneInt = i + 1;
		addReportPixelSize(imgTitle);
		if (modeStr == "setup") askUserContinueMode();
	}

	endAnalysisReport("completed");
	File.delete(tempInputDir);
	runMacro(utilsDir + "closeAllWindows.ijm");
	print("Weka segmentation done");
	showMessage("Zone Analyzer", "Congratulations! All images were segmented.");

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Model and settings

	function chooseModel() {
		// Choose the Weka model (folders <name>_WekaModel of za_setting/SOI/ or CZA_setting/)
		modelListStr = runMacro(coreDir + "listWekaModels.ijm", parentDir);
		if (modelListStr == "") stopMacro("No Weka model found in " + soiSettingDir + "\nPlease train a model first (Weka training).");
		modelPathArray = split(modelListStr, "(\\|\\|)");
		modelChoiceArray = newArray(modelPathArray.length);
		for (k = 0; k < modelPathArray.length; k++) {
			modelChoiceArray[k] = File.getName(modelPathArray[k]);
			if (indexOf(modelPathArray[k], "CZA_setting") >= 0) modelChoiceArray[k] = modelChoiceArray[k] + " (CZA_setting)";
		}
		Dialog.create("Choose A Weka Model");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage(modelPathArray.length + " Weka model(s) detected.");
		Dialog.addChoice("Choose a trained Weka model:", modelChoiceArray);
		Dialog.show();
		choiceStr = Dialog.getChoice();
		for (k = 0; k < modelPathArray.length; k++) {
			if (modelChoiceArray[k] == choiceStr) modelDir = modelPathArray[k];
		}
		modelNameStr = File.getName(modelDir);
		modelPath = modelDir + modelNameStr + ".model";
		print("Weka model folder: " + modelDir);
		print("Weka model file: " + modelPath);
		if (!File.exists(modelPath)) stopMacro("The classifier file does not exist:\n" + modelPath);
	}

	function loadTrainingSetting() {
		// Load the settings of the model (see core/readWekaSetting.ijm)
		settingStr = runMacro(coreDir + "readWekaSetting.ijm", modelDir);
		if (isStopRequested(settingStr)) stopFromCalledMacro(settingStr);
		nameChannelArray = split(getSettingField(settingStr, "nameChannels"), ",");
		useForTrainingArray = split(getSettingField(settingStr, "useForTraining"), ",");
		colorChannelArray = split(getSettingField(settingStr, "colorChannel"), ",");
		convertToRgbStr = getSettingField(settingStr, "convertToRGB");
		classArray = split(getSettingField(settingStr, "classList"), ",");
		if (classArray.length == 0) stopMacro("No class found in the settings of the model.");

		// Preparation of the images saved with the model (models of previous versions: no preparation)
		isPreprocessingUsed = 0;
		if (File.exists(modelDir + "preprocessingSetting.csv")) isPreprocessingUsed = 1;
		else print("Model of a previous version: the images are not prepared (color correction, brightness...)");
		imageTypeStr = getImageType();
		usedNameStr = getUsedChannelNames();
		print("Type of the images used by Weka: " + imageTypeStr);
	}

	function getImageType() {
		// Type of the images used by Weka: "rgb" (RGB images), "grayscale" (one channel) or "composite" (channels merged)
		if (nameChannelArray[0] == "RGB") return "rgb";
		useCountInt = 0;
		for (c = 0; c < useForTrainingArray.length; c++) {
			if (parseInt(useForTrainingArray[c]) == 1) useCountInt++;
		}
		if (useCountInt == 1) return "grayscale";
		return "composite";
	}

	function getUsedChannelNames() {
		// Names of the channels used, separated by "," ("-" if there is no channel to merge)
		if (nameChannelArray[0] == "RGB") return "-";
		usedArray = newArray();
		for (c = 0; c < useForTrainingArray.length; c++) {
			if (parseInt(useForTrainingArray[c]) == 1) usedArray[usedArray.length] = nameChannelArray[c];
		}
		if (usedArray.length < 2) return "-";
		usedStr = String.join(usedArray, ",");
		return usedStr;
	}

	function chooseClasses() {
		// Classes of the model to segment (each class gives one type of SOI, named as the class)
		falseArray = newArray(classArray.length);
		Dialog.create("Classes To Segment");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Choose the class(es) to segment:");
		Dialog.addCheckboxGroup(classArray.length, 1, classArray, falseArray);
		Dialog.show();
		segClassArray = newArray();
		countInt = 0;
		for (k = 0; k < classArray.length; k++) {
			if (Dialog.getCheckbox()) {
				segClassArray[countInt] = classArray[k];
				countInt++;
			}
		}
		if (countInt == 0) stopMacro("Please choose at least one class.");
		print("Classes to segment: " + String.join(segClassArray, ", "));
	}

	function linkClassesToChannels() {
		// Channel each class to segment comes from, saved in za_setting/SOI/soi_channel.csv (see utils/soiChannel) and
		// read by Colocalization analysis: the channel of the model (model trained on one channel), or the channel
		// chosen by the user (model trained on several channels; "none": the class does not come from one channel).
		// A name of SOI is linked to one channel only: a class already linked to a channel that is not a channel of
		// this model (other Weka model, StarDist), or named as another channel, is refused and the classes are chosen
		// again. RGB images: nothing to link.
		if (imageTypeStr == "rgb") return;
		usedChannelArray = getUsedChannelArray();
		usedNamesStr = String.join(usedChannelArray, ", ");
		noneStr = "None (several channels)";
		while (true) {
			// Channel already linked to each class ("": not linked yet)
			linkedArray = newArray(segClassArray.length);
			conflictStr = "";
			for (k = 0; k < segClassArray.length; k++) {
				linkedChannelStr = runMacro(utilsDir + "soiChannel.ijm", "get||" + settingDir + "||" + segClassArray[k]);
				if (isInArray(segClassArray[k], nameChannelArray)) linkedChannelStr = segClassArray[k];
				linkedArray[k] = linkedChannelStr;
				isAllowed = 0;
				if (linkedChannelStr == "") isAllowed = 1;
				if (linkedChannelStr == "none" && usedChannelArray.length > 1) isAllowed = 1;
				if (isInArray(linkedChannelStr, usedChannelArray)) isAllowed = 1;
				if (!isAllowed) conflictStr = conflictStr + "\n     " + segClassArray[k] + ": already linked to " + linkedChannelStr;
			}
			if (conflictStr == "") break;
			showMessage("Zone Analyzer", "These classes are already names of SOI linked to another channel\n" +
						"(za_setting/SOI/soi_channel.csv, or name of a channel):" + conflictStr + "\n \n" +
						"Channels of this model: " + usedNamesStr + "\n" +
						"A name of SOI is linked to one channel only. Choose other classes,\n" +
						"or give another name to the class (Weka training).");
			chooseClasses();
		}

		// Model trained on one channel: all the classes come from this channel
		if (usedChannelArray.length == 1) {
			for (k = 0; k < segClassArray.length; k++) {
				linkedArray[k] = usedChannelArray[0];
			}
		}

		// Model trained on several channels: the user chooses the channel of the classes not linked yet
		askCountInt = 0;
		for (k = 0; k < segClassArray.length; k++) {
			if (linkedArray[k] == "") askCountInt++;
		}
		if (askCountInt > 0) {
			choiceArray = Array.concat(usedChannelArray, noneStr);
			Dialog.create("Channel Of The Classes");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("The model was trained on several channels (" + usedNamesStr + ").\n" +
							  "Choose the channel each class comes from: its image in gray is shown by Colocalization analysis.");
			for (k = 0; k < segClassArray.length; k++) {
				if (linkedArray[k] == "") Dialog.addChoice(segClassArray[k] + ":", choiceArray, noneStr);
			}
			Dialog.addMessage("None: the class does not come from one channel (the image is shown in color, only inside the SOI).\n" +
							  "The choice is saved in za_setting/SOI/soi_channel.csv.");
			Dialog.show();
			for (k = 0; k < segClassArray.length; k++) {
				if (linkedArray[k] == "") {
					linkedArray[k] = Dialog.getChoice();
					if (linkedArray[k] == noneStr) linkedArray[k] = "none";
				}
			}
		}

		// Saved (except the classes named as a channel)
		for (k = 0; k < segClassArray.length; k++) {
			if (isInArray(segClassArray[k], nameChannelArray)) continue;
			retStr = runMacro(utilsDir + "soiChannel.ijm", "set||" + settingDir + "||" + segClassArray[k] + "||" + linkedArray[k] + "||Weka segmentation (" + modelNameStr + ")");
			print("Class " + segClassArray[k] + ": channel " + linkedArray[k]);
		}
	}

	function getUsedChannelArray() {
		// Names of the channels used by the model (useForTraining = 1)
		usedArray = newArray();
		for (c = 0; c < useForTrainingArray.length; c++) {
			if (parseInt(useForTrainingArray[c]) == 1) usedArray[usedArray.length] = nameChannelArray[c];
		}
		return usedArray;
	}

	function isInArray(valueStr, inputArray) {
		// Return 1 if valueStr is an element of inputArray
		for (i = 0; i < inputArray.length; i++) {
			if ("" + inputArray[i] == valueStr) return 1;
		}
		return 0;
	}

	function askUserMode() {
		// "setup": the settings of each class are checked/defined on each image; "batch": the saved settings are used
		tablePath = modelDir + "thresholdSetting.csv";
		if (!File.exists(tablePath)) return "setup";
		close("za_tempSetting");
		close("thresholdSetting.csv");
		Table.open(tablePath);
		tableTitleStr = Table.title;
		Table.rename(tableTitleStr, "za_tempSetting");
		foundCountInt = 0;
		if (Table.columnExists("channel", "za_tempSetting")) {
			for (k = 0; k < segClassArray.length; k++) {
				for (r = 0; r < Table.size("za_tempSetting"); r++) {
					if (Table.getString("channel", r, "za_tempSetting") == segClassArray[k]) {
						foundCountInt++;
						break;
					}
				}
			}
		}
		close("za_tempSetting");
		if (foundCountInt < segClassArray.length) return "setup";

		Dialog.create("Threshold Setting Found");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Threshold settings found for the chosen classes in " + modelDir);
		Dialog.addChoice("What do you want to do?", newArray("Batch Processing", "Check"), "Check");
		Dialog.show();
		if (toLowerCase(Dialog.getChoice()) == "batch processing") return "batch";
		return "setup";
	}

	function askUserContinueMode() {
		// In setup mode, ask the user whether to stay in setup mode for the next image
		Dialog.create("Stay In Setup Mode");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("You are in setup mode.");
		Dialog.addChoice("Do you want to stay in setup mode for the next image?", newArray("Yes", "No"), "Yes");
		Dialog.show();
		if (toLowerCase(Dialog.getChoice()) == "no") {
			modeStr = "batch";
			print("Switch to batch mode");
		}
	}

	function getSettingField(settingStr, keyStr) {
		// Value of a field "key=value" of the text returned by readWekaSetting
		fieldArray = split(settingStr, "(\\|\\|)");
		for (f = 0; f < fieldArray.length; f++) {
			if (startsWith(fieldArray[f], keyStr + "=")) return substring(fieldArray[f], lengthOf(keyStr) + 1);
		}
		return "";
	}

	//------------------------------------------------------------
	// 3.2 Trainable Weka Segmentation

	function prepareImage(imgTitle) {
		// Open the image and prepare it as the training images. Return the title of the prepared image.
		preparedTitleStr = runMacro(coreDir + "prepareWekaImage.ijm", imgDir + imgTitle + "||" + String.join(nameChannelArray, ",") + "||" +
									String.join(useForTrainingArray, ",") + "||" + String.join(colorChannelArray, ",") + "||" + convertToRgbStr);
		if (isStopRequested(preparedTitleStr)) stopFromCalledMacro(preparedTitleStr);
		if (isPreprocessingUsed) {
			preparedTitleStr = runMacro(coreDir + "runInteractiveWekaPreprocessing.ijm", preparedTitleStr + "||" + modelDir + "||batch||" +
										imageTypeStr + "||" + usedNameStr);
			if (isStopRequested(preparedTitleStr)) stopFromCalledMacro(preparedTitleStr);
		}
		return preparedTitleStr;
	}

	function computeProbabilityMaps(imgTitle) {
		// Prepare the image, save it in a temporary folder and apply the classifier loaded in the Weka window.
		// The probability maps are saved in SOI/ProbaMaps/<imgTitle>/. Return the path of the file, or "".
		preparedTitleStr = prepareImage(imgTitle);
		selectImage(preparedTitleStr);
		readReportPixelSize(); // analysis report
		saveAs("Tiff", tempInputDir + imgTitle);
		inputNameStr = getTitle();
		close(inputNameStr);

		imgProbaDir = runMacro(utilsDir + "ensureDirectory.ijm", imgTitle + "||" + probaMapsDir);
		print("Compute the probability maps...");
		selectImage(twsTitleStr);
		call("trainableSegmentation.Weka_Segmentation.applyClassifier", tempInputDir, inputNameStr,
			 "showResults=false", "storeResults=true", "probabilityMaps=true", imgProbaDir);
		File.delete(tempInputDir + inputNameStr);

		probaPath = imgProbaDir + inputNameStr;
		if (!File.exists(probaPath)) {
			print("ERROR: probability maps not found: " + probaPath);
			return "";
		}
		return probaPath;
	}

	function deleteProbabilityMaps(imgTitle) {
		// Delete the probability maps of the image (they are not needed once the SOI are saved)
		imgProbaDir = probaMapsDir + imgTitle + "/";
		fileArray = getFileList(imgProbaDir);
		for (f = 0; f < fileArray.length; f++) {
			File.delete(imgProbaDir + fileArray[f]);
		}
		File.delete(imgProbaDir);
		print("Probability maps deleted");
	}

	function startWeka() {
		// Open Trainable Weka Segmentation on the current image and wait for its window. Return 1 if found.
		run("Trainable Weka Segmentation");
		twsTitleStr = "";
		waitCountInt = 0;
		while (twsTitleStr == "" && waitCountInt < 120) {
			wait(500);
			twsTitleStr = findWekaWindow();
			waitCountInt++;
		}
		if (twsTitleStr == "") return 0;
		selectImage(twsTitleStr);
		print("Weka window: " + twsTitleStr);
		return 1;
	}

	function findWekaWindow() {
		// Title of the Trainable Weka Segmentation window, or ""
		titleArray = getList("image.titles");
		for (i = 0; i < titleArray.length; i++) {
			if (startsWith(titleArray[i], "Trainable Weka Segmentation")) return titleArray[i];
		}
		return "";
	}

	//------------------------------------------------------------
	// 3.3 SOI

	function isImageSegmented(imgTitle) {
		// 1 if the SOI of all the chosen classes exist for the image
		for (k = 0; k < segClassArray.length; k++) {
			imgSoiDir = soiDir + imgTitle + "/";
			if (!File.exists(imgSoiDir + segClassArray[k] + ".zip") && !File.exists(imgSoiDir + segClassArray[k] + "_abs.txt")) return 0;
		}
		return 1;
	}

	function saveSoi(imgSoiDir, className) {
		// Save the ROIs of the ROI Manager as SOI of the class. The ROI Manager cannot save an empty list:
		// the absence of signal is saved as an empty text file <class>_abs.txt
		if (roiManager("count") == 0) {
			File.saveString("", imgSoiDir + className + "_abs.txt");
			if (File.exists(imgSoiDir + className + ".zip")) File.delete(imgSoiDir + className + ".zip");
			print("No SOI for " + className);
		} else {
			roiManager("deselect");
			roiManager("save", imgSoiDir + className + ".zip");
			if (File.exists(imgSoiDir + className + "_abs.txt")) File.delete(imgSoiDir + className + "_abs.txt");
			print(roiManager("count") + " SOI saved for " + className);
		}
		roiManager("reset");
	}

	//------------------------------------------------------------
	// 3.4 Tools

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
			print("Weka segmentation stopped: a called macro ended with an error, or a dialog was cancelled.");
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
		print("Weka_segmentation stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}

	//------------------------------------------------------------
	// 3.5 Analysis report (analysis_report.md in the project folder, see utils/writeAnalysisReport)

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

	function writeStartOfReport(totalInt) {
		// Start of the entry of this run in the analysis report: model, classes, preparation of the images and settings
		modeLogStr = "batch (saved settings)";
		if (modeStr == "setup") {
			isReportSetupUsed = 1;
			modeLogStr = "setup (settings of the classes checked on each image; written at the end of the run)";
		}
		preparationStr = "no (model of a previous version)";
		if (isPreprocessingUsed) preparationStr = "yes (preprocessingSetting.csv of the model)";
		reportClassesStr = String.join(segClassArray, ",");
		classesStr = String.join(segClassArray, ", ");
		paramStr = "Weka model||" + modelNameStr + "||Classes segmented||" + classesStr + "||Images given to Weka||" + imageTypeStr +
				   " (" + convertToRgbStr + ")||Channels of the model||" + String.join(nameChannelArray, ", ") +
				   "||Channels used (1) or not (0)||" + String.join(useForTrainingArray, ", ") +
				   "||Preparation of the images||" + preparationStr + "||Mode||" + modeLogStr +
				   "||Steps of each class||probability map (Weka), threshold, analyze particles||SOI saved in||`SOI/<image>/<class>.zip`";
		startAnalysisReport(imgDir, "SOI segmentation - Weka segmentation", "imagej,weka", totalInt, paramStr);
		runMacro(utilsDir + "writeAnalysisReport.ijm", "file||" + reportParentDir + "||Classifier||" + modelPath);
		addReportSetting("Training settings of the model", modelDir + "trainingSetting.csv", "-", "-");
		if (isPreprocessingUsed) addReportSetting("Preparation of the images (saved with the model)", modelDir + "preprocessingSetting.csv", "-", "-");
		if (!isReportSetupUsed) addReportSetting("Segmentation settings of the classes", modelDir + "thresholdSetting.csv", "channel", reportClassesStr);
		if (imageTypeStr != "rgb") addReportSetting("Channel of the classes", settingDir + "SOI/soi_channel.csv", "soiName", reportClassesStr);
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
		if (isReportSetupUsed) {
			addReportSetting("Segmentation settings of the classes at the end of the run (setup mode)", modelDir + "thresholdSetting.csv", "channel",
						  reportClassesStr);
		}
		durationSecInt = round((getTime() - reportStartTimeNum) / 1000);
		pixelSizeStr = getReportPixelSizeText();
		pixelResultStr = "";
		if (pixelSizeStr != "") pixelResultStr = "||Pixel size||" + pixelSizeStr;
		runMacro(utilsDir + "writeAnalysisReport.ijm", "end||" + reportParentDir + "||" + statusStr + "||" + reportCountLabelStr + "||" + reportDoneInt + "||" +
				 reportTotalInt + "||" + durationSecInt + pixelResultStr + reportResultStr);
		reportParentDir = "";
	}
}
