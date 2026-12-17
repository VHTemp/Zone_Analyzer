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
 *                2. Choose the Weka model and the classes to segment.
 *                3. Setup mode: define the threshold and the settings of Analyze Particles of each class.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      SOI/<imgTitle>/<class>.zip : SOI of each class (or <class>_abs.txt if no signal)
 *              za_setting/SOI/<name>_WekaModel/thresholdSetting.csv : segmentation settings of each class
 *              HOW_TO_CITE.txt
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

var macroNameStr = "Weka_segmentation"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;
var imgDir, parentDir, settingDir, soiSettingDir, soiDir, probaMapsDir, tempInputDir;
var modelDir, modelNameStr, modelPath;
var nameChannelArray, useForTrainingArray, colorChannelArray, convertToRgbStr, classArray, segClassArray;
var twsTitleStr, modeStr, imageTypeStr, usedNameStr, isPreprocessingUsed;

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
			retStr = runMacro(coreDir + "runInteractiveSegmentation.ijm", className + "||" + modelDir + "||" + modeStr + "||threshold,analyzeParticle");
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
		if (modeStr == "setup") askUserContinueMode();
	}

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
			print("Weka segmentation stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		print("Weka_segmentation stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}
}
