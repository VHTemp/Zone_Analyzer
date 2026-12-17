/**
 * @name        Weka_training
 * @location    Fiji/plugins/Zone_Analyzer/SOI_segmentation/
 * @description Script of the Zone Analyzer menu used to train a Trainable Weka Segmentation (TWS) model on the
 *              images of a project. The images are opened one after the other (random order, each image once);
 *              the user annotates them in the TWS window; the training data are saved after each image and the
 *              classifier is saved at the end. A previous model can be loaded to continue its training.
 *              Images used by the model:
 *                - RGB images: RGB image
 *                - grayscale images: one channel (grayscale image), or 2 or 3 channels merged into one RGB image, each
 *                  channel with a color chosen by the user (colors different enough to be separated; saved in
 *                  za_setting/SOI/weka/speColor_<channels>.csv). To segment channels independently, train one model
 *                  per channel.
 *              Before Weka, the images are prepared (runInteractiveWekaPreprocessing): color correction, brightness,
 *              subtract background and blur (display range of each channel for merged channels). The preparation is
 *              defined on the first image of a new model, then applied to all the images (training and segmentation).
 *
 * @usage       Plugins > Zone Analyzer > SOI segmentation > Weka training
 *                1. Choose the folder containing the images.
 *                2. Choose an existing model or give the name of a new model.
 *                3. New model: choose the channels used for the training (multichannel images: 1 to 3 channels, and
 *                   their colors if several channels are merged) and the classes (class of interest, background...).
 *                4. New model: define the preparation of the images on the first image.
 *                5. Train the model in the TWS window, image after image.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      za_setting/SOI/<name>_WekaModel/trainingSetting.csv : channels, colors, classes
 *              za_setting/SOI/<name>_WekaModel/preprocessingSetting.csv : preparation of the images
 *              za_setting/SOI/weka/speColor_<channels>.csv : colors of the merged channels
 *              za_setting/SOI/<name>_WekaModel/<name>_WekaModel.arff : training data
 *              za_setting/SOI/<name>_WekaModel/<name>_WekaModel.model : classifier
 *              how_to_cite.txt
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Input folder
//    2.2 Weka model
//    2.3 Training settings
//    2.4 Training, image after image
// 3. Functions
//    3.1 Model and settings
//    3.2 Colors of the merged channels
//    3.3 Trainable Weka Segmentation
//    3.4 Tools

var macroNameStr = "Weka_training"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;
var imgDir, parentDir, settingDir, soiSettingDir, modelDir, modelNameStr;
var nameChannelArray, colorChannelArray, useForTrainingArray, convertToRgbStr, classArray;
var isExistingModel, twsTitleStr, imageTypeStr;
var lutNameArray, lutRedArray, lutGreenArray, lutBlueArray;
var maxMergedChannelInt = 3; // channels merged into one RGB image: 3 at most (red, green and blue components)

macro "Weka_training" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	retStr = runMacro(coreDir + "setupEnvironment.ijm", "Weka training||Trainable Weka Segmentation");
	print("call: Weka_training");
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

	retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||Weka_training||imagej,weka");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
	parentDir = File.getParent(imgDir) + "/";
	settingDir = parentDir + "za_setting/";
	soiSettingDir = settingDir + "SOI/";
	imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
	loadGeneralSetting();

	//------------------------------------------------------------
	// 2.2 Weka model
	chooseModel();
	print("Input folder: " + imgDir);
	print("Model folder: " + modelDir);
	print("Weka model: " + modelNameStr);
	print("Did the model already exist? " + isExistingModel);

	//------------------------------------------------------------
	// 2.3 Training settings
	firstImgTitle = runMacro(utilsDir + "openImage.ijm", imgDir + imgArray[0]);
	if (isStopRequested(firstImgTitle)) stopFromCalledMacro(firstImgTitle);
	getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
	isRgb = 0;
	if (bitDepth() == 24) isRgb = 1;
	print(imgArray.length + " images are present in the input folder.");
	print("Images are " + bitDepth() + "-bit images and are composed of " + channelsInt + " channel(s)");
	close(firstImgTitle);

	if (isExistingModel && File.exists(modelDir + "trainingSetting.csv")) {
		print("Load settings...");
		loadTrainingSetting();
		if (!isRgb && channelsInt != nameChannelArray.length) stopMacro("The loaded settings have a different number of channels than the images.");
	} else {
		defineTrainingSetting(isRgb, channelsInt);
	}
	imageTypeStr = getImageType();
	usedNameStr = getUsedChannelNames();
	print("Type of the images used by Weka: " + imageTypeStr);

	// Preparation of the images: defined on the first image of a new model, then applied to all the images.
	// Model of a previous version (no preprocessingSetting.csv): the images are not prepared.
	isPreprocessingUsed = 1;
	isPreprocessingSetup = 0;
	if (isExistingModel) {
		if (!File.exists(modelDir + "preprocessingSetting.csv")) {
			isPreprocessingUsed = 0;
			print("Model of a previous version: the images are not prepared (color correction, brightness...)");
		}
	} else {
		isPreprocessingSetup = 1;
		File.delete(modelDir + "preprocessingSetting.csv");
	}

	//------------------------------------------------------------
	// 2.4 Training, image after image (random order, each image used once)
	arffPath = modelDir + modelNameStr + ".arff";
	modelPath = modelDir + modelNameStr + ".model";
	usedImageArray = newArray();
	trainingCountInt = 0;
	isTrainingContinued = 1;
	while (isTrainingContinued) {
		run("Close All");

		// Random image not used yet
		availableArray = newArray();
		availableCountInt = 0;
		for (i = 0; i < imgArray.length; i++) {
			if (!isInArray(imgArray[i], usedImageArray)) {
				availableArray[availableCountInt] = imgArray[i];
				availableCountInt++;
			}
		}
		if (availableCountInt == 0) {
			showMessage("Zone Analyzer", "All the images of the folder were used for the training.\nThe classifier will be saved.");
			if (trainingCountInt > 0) saveClassifier(modelPath);
			break;
		}
		imgTitle = availableArray[floor(random() * availableCountInt)];
		usedImageArray[usedImageArray.length] = imgTitle;
		print("");
		print("Training number " + (trainingCountInt + 1) + ": " + imgTitle);

		// Image prepared as the training images (channels merged...)
		preparedTitleStr = runMacro(coreDir + "prepareWekaImage.ijm", imgDir + imgTitle + "||" + String.join(nameChannelArray, ",") + "||" +
									String.join(useForTrainingArray, ",") + "||" + String.join(colorChannelArray, ",") + "||" + convertToRgbStr);
		if (isStopRequested(preparedTitleStr)) stopFromCalledMacro(preparedTitleStr);
		if (isPreprocessingUsed) {
			preprocessModeStr = "batch";
			if (isPreprocessingSetup) preprocessModeStr = "setup";
			labelStr = getPreparationLabel();
			textColorStr = getPreparationTextColor();
			preparedTitleStr = runMacro(coreDir + "runInteractiveWekaPreprocessing.ijm", preparedTitleStr + "||" + modelDir + "||" +
										preprocessModeStr + "||" + imageTypeStr + "||" + usedNameStr + "||" + labelStr + "||" + textColorStr);
			if (isStopRequested(preparedTitleStr)) stopFromCalledMacro(preparedTitleStr);
			isPreprocessingSetup = 0;
		}

		// Trainable Weka Segmentation
		selectImage(preparedTitleStr);
		if (!startWeka()) stopMacro("The Trainable Weka Segmentation window could not be found.");
		setTool("freeline");

		if (File.exists(arffPath) && (trainingCountInt > 0 || isExistingModel)) {
			print("Load the previous training...");
			setClassesInWeka();
			selectImage(twsTitleStr);
			call("trainableSegmentation.Weka_Segmentation.loadData", arffPath);
			selectImage(twsTitleStr);
			call("trainableSegmentation.Weka_Segmentation.trainClassifier");
		} else {
			print("No previous training found");
			if (classArray.length < 2) defineClasses();
			setClassesInWeka();
		}

		// Save the settings
		if (trainingCountInt == 0) saveTrainingSetting();

		// The user trains the model
		Dialog.createNonBlocking("Train Weka");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		if (trainingCountInt == 0 && !File.exists(arffPath)) {
			Dialog.addMessage("This is the first image used for the training.");
			Dialog.addMessage("First, go to the 'Settings' of the Weka window to choose the training features.");
			Dialog.addMessage("Choose them carefully: you won't be able to change them after the first image.");
			Dialog.addMessage("(Same for the preparation of the images: it is applied to all the images of the model.)");
			Dialog.addMessage("Then train the model, and click on OK.");
		} else {
			Dialog.addMessage("Image n" + (trainingCountInt + 1) + ": " + imgTitle);
			Dialog.addMessage("You can no longer modify the training features.");
			Dialog.addMessage("Train the model, then click on OK.");
		}
		Dialog.addCheckbox("Continue the training with the next image", true);
		Dialog.show();
		isTrainingContinued = Dialog.getCheckbox();

		selectImage(twsTitleStr);
		call("trainableSegmentation.Weka_Segmentation.saveData", arffPath);
		checkSave(arffPath);
		if (!isTrainingContinued) saveClassifier(modelPath);
		trainingCountInt++;
	}

	runMacro(utilsDir + "closeAllWindows.ijm");
	print("Weka training done. Model saved in " + modelDir);
	showMessage("Zone Analyzer", "Weka training done.\nThe model is saved in:\n" + modelDir);

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Model and settings

	function chooseModel() {
		// Choose an existing Weka model or create a new one (za_setting/SOI/<name>_WekaModel/)
		modelListStr = runMacro(coreDir + "listWekaModels.ijm", parentDir);
		modelPathArray = newArray();
		if (modelListStr != "") modelPathArray = split(modelListStr, "(\\|\\|)");
		modelChoiceArray = newArray("None");
		for (k = 0; k < modelPathArray.length; k++) {
			modelChoiceArray[k + 1] = File.getName(modelPathArray[k]);
			if (indexOf(modelPathArray[k], "CZA_setting") >= 0) modelChoiceArray[k + 1] = modelChoiceArray[k + 1] + " (CZA_setting)";
		}

		Dialog.create("Choose A Weka Model");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		if (modelPathArray.length > 0) {
			Dialog.addMessage(modelPathArray.length + " Weka model(s) detected.");
			Dialog.addChoice("Continue the training of a model:", modelChoiceArray, "None");
			Dialog.addMessage("OR");
		}
		Dialog.addString("Create a new Weka model - name:", "", 20);
		Dialog.addMessage("Note: if a name is given, the choice above is not taken into account.");
		Dialog.show();
		choiceStr = "None";
		if (modelPathArray.length > 0) choiceStr = Dialog.getChoice();
		newNameStr = cleanName(String.trim(Dialog.getString()));

		if (newNameStr != "") {
			modelNameStr = newNameStr + "_WekaModel";
			modelDir = soiSettingDir + modelNameStr + "/";
			isExistingModel = 0;
			if (File.exists(modelDir)) isExistingModel = 1;
			File.makeDirectory(modelDir);
		} else if (choiceStr != "None") {
			for (k = 0; k < modelPathArray.length; k++) {
				if (modelChoiceArray[k + 1] == choiceStr) modelDir = modelPathArray[k];
			}
			modelNameStr = File.getName(modelDir);
			isExistingModel = 1;
			// Models of previous versions (CZA_setting) are copied to za_setting/SOI/ before being modified
			if (indexOf(modelDir, "CZA_setting") >= 0) copyModelToSoiSetting();
		} else {
			stopMacro("Please choose a Weka model or give the name of a new model.");
		}

		if (isExistingModel && File.exists(modelDir + "trainingSetting.csv")) {
			Dialog.create("Existing Weka Model");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("You have chosen to continue the training of the model " + modelNameStr + ".");
			Dialog.addMessage("If you continue, the new training will replace the previous one (the previous training data are loaded first).");
			Dialog.addChoice("What do you want to do?", newArray("Continue", "Stop Macro"));
			Dialog.show();
			if (toLowerCase(Dialog.getChoice()) != "continue") stopMacro("");
		} else if (isExistingModel) {
			print("The model " + modelNameStr + " does not contain trainingSetting.csv: a completely new training is created.");
			isExistingModel = 0;
		}
	}

	function copyModelToSoiSetting() {
		// Copy a model of a previous version (CZA_setting/<name>_WekaModel/) to za_setting/SOI/<name>_WekaModel/
		newModelDir = soiSettingDir + modelNameStr + "/";
		File.makeDirectory(newModelDir);
		fileArray = getFileList(modelDir);
		for (f = 0; f < fileArray.length; f++) {
			if (!File.isDirectory(modelDir + fileArray[f]) && !File.exists(newModelDir + fileArray[f])) {
				File.copy(modelDir + fileArray[f], newModelDir + fileArray[f]);
			}
		}
		print("Model copied from " + modelDir + " to " + newModelDir);
		modelDir = newModelDir;
	}

	function defineTrainingSetting(isRgb, channelsInt) {
		// Channels used for the training (from general_setting.csv): RGB image, one channel, or 2 or 3 channels
		// merged into one RGB image with the colors chosen by the user
		classArray = newArray();
		if (isRgb) {
			print("Define Weka setting for RGB images");
			nameChannelArray = newArray("RGB");
			useForTrainingArray = newArray(1);
			useForTrainingArray[0] = 1;
			colorChannelArray = newArray("Grays");
			convertToRgbStr = "rgb image";
			return;
		}
		if (channelsInt == 1) {
			print("Define Weka setting for single-channel images");
			useForTrainingArray = newArray(1);
			useForTrainingArray[0] = 1;
			convertToRgbStr = "single channel";
			return;
		}

		print("Define Weka setting for multichannel images");
		useForTrainingArray = newArray(channelsInt);
		useCountInt = 0;
		while (useCountInt == 0) {
			defaultArray = newArray(channelsInt);
			Dialog.create("Channels For The Training");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("Choose the channel(s) used to train Weka (" + maxMergedChannelInt + " at most):");
			Dialog.addCheckboxGroup(channelsInt, 1, nameChannelArray, defaultArray);
			Dialog.addMessage("Several channels are merged into one RGB image, each channel with its own color.\n" +
							  "To segment several channels independently, train one model per channel.");
			Dialog.show();
			useCountInt = 0;
			for (c = 0; c < channelsInt; c++) {
				useForTrainingArray[c] = Dialog.getCheckbox();
				if (useForTrainingArray[c]) useCountInt++;
			}
			if (useCountInt == 0) showMessage("Zone Analyzer", "Please choose at least one channel to train Weka.");
			if (useCountInt > maxMergedChannelInt) {
				showMessage("Zone Analyzer", "Please choose " + maxMergedChannelInt + " channels at most: an RGB image has only 3 color components.");
				useCountInt = 0;
			}
		}

		convertToRgbStr = "single channel";
		if (useCountInt > 1) {
			chooseChannelColors();
			convertToRgbStr = "composite";
		}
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

	function getPreparationLabel() {
		// First line of the dialogs of the preparation of the images: name of the channel(s) used by the model
		if (nameChannelArray[0] == "RGB") return "Image: RGB";
		labelStr = "";
		countInt = 0;
		for (c = 0; c < useForTrainingArray.length; c++) {
			if (parseInt(useForTrainingArray[c]) != 1) continue;
			if (countInt > 0) labelStr = labelStr + ", ";
			labelStr = labelStr + nameChannelArray[c];
			countInt++;
		}
		if (countInt == 1) return "Channel: " + labelStr;
		return "Channels: " + labelStr;
	}

	function getPreparationTextColor() {
		// Color of the first line of the dialogs: color of the channel when only one channel is used, black otherwise
		if (nameChannelArray[0] == "RGB") return "black";
		colorStr = "black";
		countInt = 0;
		for (c = 0; c < useForTrainingArray.length; c++) {
			if (parseInt(useForTrainingArray[c]) != 1) continue;
			countInt++;
			if (c < colorChannelArray.length) colorStr = runMacro(utilsDir + "getChannelTextColor.ijm", colorChannelArray[c]);
		}
		if (countInt != 1) colorStr = "black";
		return colorStr;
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

	//------------------------------------------------------------
	// 3.2 Colors of the merged channels

	function chooseChannelColors() {
		// Colors (LUT) of the channels merged into one RGB image. The colors must be different enough to be separated
		// in the RGB image (e.g. not Blue and Cyan). Colors other than red, green and blue can be used (e.g. Magenta and
		// Green for color-blind users). The choice is saved in za_setting/SOI/weka/speColor_<channels>.csv and proposed
		// the next time the same channels are merged.
		usedIndexArray = newArray();
		usedNameArray = newArray();
		for (c = 0; c < useForTrainingArray.length; c++) {
			if (useForTrainingArray[c]) {
				usedIndexArray[usedIndexArray.length] = c;
				usedNameArray[usedNameArray.length] = nameChannelArray[c];
			}
		}
		wekaSettingDir = runMacro(utilsDir + "ensureDirectory.ijm", "weka||" + soiSettingDir);
		colorPath = wekaSettingDir + "speColor_" + String.join(usedNameArray, "-") + ".csv";
		readSavedColors(colorPath);
		listSingleColorLuts();

		while (true) {
			defaultColorArray = newArray(usedIndexArray.length);
			for (k = 0; k < usedIndexArray.length; k++) {
				defaultColorArray[k] = lutNameArray[0];
				if (isInArray(colorChannelArray[usedIndexArray[k]], lutNameArray)) defaultColorArray[k] = colorChannelArray[usedIndexArray[k]];
			}
			Dialog.create("Colors Of The Channels");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("The channels are merged into one RGB image: choose a color for each channel.");
			Dialog.addMessage("The colors must be different enough to be separated (e.g. not Blue and Cyan, nor Red and Magenta).\n" +
							  "Best choice: colors without common component: Red + Green + Blue, or with 2 channels Magenta + Green,\n" +
							  "Cyan + Red, Yellow + Blue. Cyan + Magenta + Yellow is accepted, but where channels overlap, the colors saturate.\n" +
							  "The colors only change the image given to Weka: they do not need to be easy to see.");
			for (k = 0; k < usedIndexArray.length; k++) {
				Dialog.addChoice(usedNameArray[k] + ":", lutNameArray, defaultColorArray[k]);
			}
			Dialog.show();
			for (k = 0; k < usedIndexArray.length; k++) {
				colorChannelArray[usedIndexArray[k]] = Dialog.getChoice();
			}
			errorStr = checkChannelColors(usedIndexArray, usedNameArray);
			if (errorStr == "") break;
			showMessage("Zone Analyzer", errorStr + "\nPlease choose other colors.");
		}

		// Save the colors of this combination of channels
		usedColorArray = newArray(usedIndexArray.length);
		for (k = 0; k < usedIndexArray.length; k++) {
			usedColorArray[k] = colorChannelArray[usedIndexArray[k]];
			print(usedNameArray[k] + ": " + usedColorArray[k]);
		}
		close("za_speColor");
		Table.create("za_speColor");
		Table.setColumn("channel", usedNameArray);
		Table.setColumn("color", usedColorArray);
		Table.update;
		Table.save(colorPath);
		close(File.getName(colorPath));
		close("za_speColor");
		print("Colors of the channels saved in " + colorPath);
	}

	function readSavedColors(colorPath) {
		// Colors saved for this combination of channels (speColor_<channels>.csv), if the file exists
		if (!File.exists(colorPath)) return;
		tableTitleStr = File.getName(colorPath);
		close(tableTitleStr);
		Table.open(colorPath);
		if (Table.columnExists("channel", tableTitleStr) && Table.columnExists("color", tableTitleStr)) {
			for (r = 0; r < Table.size(tableTitleStr); r++) {
				channelStr = Table.getString("channel", r, tableTitleStr);
				for (c = 0; c < nameChannelArray.length; c++) {
					if (nameChannelArray[c] == channelStr) colorChannelArray[c] = Table.getString("color", r, tableTitleStr);
				}
			}
			print("Colors of the channels read in " + colorPath);
		}
		close(tableTitleStr);
	}

	function listSingleColorLuts() {
		// Lookup tables (LUT) with one color (black to one color, e.g. Red, Cyan, Magenta, Grays), and the RGB values of
		// their brightest color: lutNameArray, lutRedArray, lutGreenArray, lutBlueArray
		lutNameArray = newArray();
		lutRedArray = newArray();
		lutGreenArray = newArray();
		lutBlueArray = newArray();
		allLutArray = getList("LUTs");
		setBatchMode(true);
		newImage("za_lut_test", "8-bit black", 1, 1, 1);
		for (l = 0; l < allLutArray.length; l++) {
			selectImage("za_lut_test");
			run(allLutArray[l]);
			getLut(redArray, greenArray, blueArray);
			if (redArray[255] + greenArray[255] + blueArray[255] == 0) continue;
			// One color: each component increases linearly from 0 to the brightest color
			isSingleColor = 1;
			for (i = 0; i < 256; i++) {
				if (abs(redArray[i] - redArray[255] * i / 255) > 3) isSingleColor = 0;
				if (abs(greenArray[i] - greenArray[255] * i / 255) > 3) isSingleColor = 0;
				if (abs(blueArray[i] - blueArray[255] * i / 255) > 3) isSingleColor = 0;
			}
			if (!isSingleColor) continue;
			countInt = lutNameArray.length;
			lutNameArray[countInt] = allLutArray[l];
			lutRedArray[countInt] = redArray[255];
			lutGreenArray[countInt] = greenArray[255];
			lutBlueArray[countInt] = blueArray[255];
		}
		close("za_lut_test");
		setBatchMode(false);
		print(lutNameArray.length + " colors (LUT with one color) can be used for the merged channels");
	}

	function checkChannelColors(usedIndexArray, usedNameArray) {
		// "" if the colors of the merged channels can be separated in the RGB image, otherwise the problem found.
		// Two colors are too close if the angle between them (RGB vectors) is lower than 55 degrees (e.g. Blue and Cyan:
		// 45 degrees; Cyan and Magenta: 60 degrees). With 3 channels, the 3 colors must also be independent.
		vectorArray = newArray();
		for (k = 0; k < usedIndexArray.length; k++) {
			l = getIndexInArray(colorChannelArray[usedIndexArray[k]], lutNameArray);
			normNum = sqrt(pow(lutRedArray[l], 2) + pow(lutGreenArray[l], 2) + pow(lutBlueArray[l], 2));
			vectorArray[3 * k] = lutRedArray[l] / normNum;
			vectorArray[3 * k + 1] = lutGreenArray[l] / normNum;
			vectorArray[3 * k + 2] = lutBlueArray[l] / normNum;
		}
		for (k = 0; k < usedIndexArray.length; k++) {
			for (m = k + 1; m < usedIndexArray.length; m++) {
				cosNum = vectorArray[3 * k] * vectorArray[3 * m] + vectorArray[3 * k + 1] * vectorArray[3 * m + 1] + vectorArray[3 * k + 2] * vectorArray[3 * m + 2];
				if (cosNum > cos(55 * PI / 180)) {
					return "The colors of " + usedNameArray[k] + " (" + colorChannelArray[usedIndexArray[k]] + ") and " + usedNameArray[m] + " (" +
						   colorChannelArray[usedIndexArray[m]] + ") are too close:\nthey would be mixed in the RGB image.";
				}
			}
		}
		if (usedIndexArray.length == 3) {
			detNum = vectorArray[0] * (vectorArray[4] * vectorArray[8] - vectorArray[5] * vectorArray[7]) -
					 vectorArray[1] * (vectorArray[3] * vectorArray[8] - vectorArray[5] * vectorArray[6]) +
					 vectorArray[2] * (vectorArray[3] * vectorArray[7] - vectorArray[4] * vectorArray[6]);
			if (abs(detNum) < 0.25) return "The 3 colors cannot be separated in the RGB image (one color is a mix of the two others).";
		}
		return "";
	}

	function loadTrainingSetting() {
		// Load the settings of an existing model (see core/readWekaSetting.ijm)
		settingStr = runMacro(coreDir + "readWekaSetting.ijm", modelDir);
		if (isStopRequested(settingStr)) stopFromCalledMacro(settingStr);
		nameChannelArray = split(getSettingField(settingStr, "nameChannels"), ",");
		useForTrainingArray = split(getSettingField(settingStr, "useForTraining"), ",");
		colorChannelArray = split(getSettingField(settingStr, "colorChannel"), ",");
		convertToRgbStr = getSettingField(settingStr, "convertToRGB");
		classArray = split(getSettingField(settingStr, "classList"), ",");
	}

	function saveTrainingSetting() {
		// Save the settings of the training (trainingSetting.csv, same columns as previous versions)
		close("trainingSetting.csv");
		Table.create("trainingSetting.csv");
		Table.setColumn("nameChannels", nameChannelArray);
		Table.setColumn("useForTraining", useForTrainingArray);
		Table.setColumn("colorChannel", colorChannelArray);
		Table.set("convertToRGB", 0, convertToRgbStr);
		Table.setColumn("classList", classArray);
		Table.update;
		Table.save(modelDir + "trainingSetting.csv");
		close("trainingSetting.csv");
		print("Training settings saved in " + modelDir + "trainingSetting.csv");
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
	// 3.3 Trainable Weka Segmentation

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

	function defineClasses() {
		// Ask the names of the classes (class of interest, background, other classes)
		Dialog.create("Choose The Classes");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addString("Name of the class of interest:", "", 20);
		Dialog.addString("Name of the background class:", "Background", 20);
		Dialog.addCheckbox("Define another class", false);
		Dialog.show();
		classArray = newArray();
		classArray[0] = cleanName(String.trim(Dialog.getString()));
		classArray[1] = cleanName(String.trim(Dialog.getString()));
		if (classArray[0] == "") classArray[0] = "Signal";
		if (classArray[1] == "") classArray[1] = "Background";
		isNewClass = Dialog.getCheckbox();

		while (isNewClass) {
			Dialog.create("Choose The Classes");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addString("Name of class " + (classArray.length + 1) + ":", "", 20);
			Dialog.addMessage("Note: at least two classes are needed (class of interest + background).");
			Dialog.addMessage("More classes can improve the detection of a specific signal.");
			Dialog.addCheckbox("Define another class", false);
			Dialog.show();
			newClassStr = cleanName(String.trim(Dialog.getString()));
			isNewClass = Dialog.getCheckbox();
			if (newClassStr != "") classArray[classArray.length] = newClassStr;
		}
		print("Classes:");
		Array.print(classArray);
	}

	function setClassesInWeka() {
		// Give the names of the classes to the Weka window (2 classes exist by default, the others are created)
		for (k = 0; k < classArray.length; k++) {
			if (classArray[k] == "") continue; // an empty name causes the error "Invalid name for class"
			selectImage(twsTitleStr);
			print("Class " + k + ": " + classArray[k]);
			if (k < 2) call("trainableSegmentation.Weka_Segmentation.changeClassName", "" + k, classArray[k]);
			else call("trainableSegmentation.Weka_Segmentation.createNewClass", classArray[k]);
		}
	}

	function saveClassifier(modelPath) {
		// Save the classifier of the Weka window
		selectImage(twsTitleStr);
		call("trainableSegmentation.Weka_Segmentation.saveClassifier", modelPath);
		checkSave(modelPath);
	}

	function checkSave(filePath) {
		// Warn the user if a file was not saved
		if (!File.exists(filePath)) {
			waitForUser("Problem while saving: " + File.getName(filePath) + " cannot be found.\n" +
						"Please save it manually from the Weka window in:\n" + File.getParent(filePath) + "\nbefore clicking on OK.");
		} else {
			print("Saved: " + filePath);
		}
	}

	//------------------------------------------------------------
	// 3.4 Tools

	function loadGeneralSetting() {
		// Names and colors of the channels (general_setting.csv)
		close("general_setting.csv");
		Table.open(settingDir + "general_setting.csv");
		nameChannelArray = Table.getColumn("nameChannel", "general_setting.csv");
		nameChannelArray = Array.deleteValue(nameChannelArray, "");
		colorChannelArray = newArray(nameChannelArray.length);
		for (c = 0; c < nameChannelArray.length; c++) {
			colorChannelArray[c] = "Grays";
		}
		if (Table.columnExists("colorChannel", "general_setting.csv")) {
			for (c = 0; c < nameChannelArray.length; c++) {
				colorChannelArray[c] = Table.getString("colorChannel", c, "general_setting.csv");
			}
		}
		close("general_setting.csv");
	}

	function cleanName(nameStr) {
		// Names are used in lists separated by "," and in file names: spaces, "," and "|" are replaced by "_"
		cleanNameStr = replace(nameStr, " ", "_");
		cleanNameStr = replace(cleanNameStr, ",", "_");
		cleanNameStr = replace(cleanNameStr, "|", "_");
		return cleanNameStr;
	}

	function isInArray(valueStr, inputArray) {
		// Return 1 if valueStr is an element of inputArray
		for (i = 0; i < inputArray.length; i++) {
			if ("" + inputArray[i] == valueStr) return 1;
		}
		return 0;
	}

	function getIndexInArray(valueStr, inputArray) {
		// Index of valueStr in inputArray, or -1
		for (i = 0; i < inputArray.length; i++) {
			if ("" + inputArray[i] == valueStr) return i;
		}
		return -1;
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
			print("Weka training stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		print("Weka_training stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}
}
