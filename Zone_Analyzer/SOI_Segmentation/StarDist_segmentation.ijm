/**
 * @name        StarDist_segmentation
 * @location    Fiji/plugins/Zone_Analyzer/SOI_segmentation/
 * @description Script of the Zone Analyzer menu used to define the Signals Of Interest (SOI) with StarDist 2D, a deep
 *              learning method that detects objects with a star-convex shape (nuclei, cells). Each chosen channel
 *              is segmented with runInteractiveSegmentation in 3 steps: brightness, subtract background and blur
 *              (optional preprocessing: without change, the image is not modified), then StarDist
 *              (runInteractiveStarDist), with its own model. An RGB image goes directly to StarDist (H&E model):
 *                - setup mode: the model and the settings of each channel are defined/checked on images opened one
 *                  after the other (random image or chosen image); the result of new settings is shown above the
 *                  result of the previous settings; the SOI are not saved
 *                - segmentation: the saved settings are applied to the images and the SOI are saved
 *              All the channels of an image are segmented, then the next image is opened.
 *              The models are the 3 models of the StarDist plugin and the models added by the user to the folder of
 *              the StarDist models, shared by all the projects (by default Fiji.app/za_models/StarDist/, outside
 *              za_library/: kept when Zone Analyzer is updated). Requires the update sites CSBDeep, StarDist and
 *              TensorFlow.
 *
 * @usage       Plugins > Zone Analyzer > SOI segmentation > StarDist segmentation
 *                1. Choose the folder containing the images, whether a specific image is used to set up StarDist,
 *                   and whether you start with the setup mode.
 *                2. Check the StarDist models: add a model (.zip exported for Fiji) or change the folder of the models.
 *                3. Choose the channels to segment and the name of their SOI (default: <channel>_StarDist).
 *                4. Setup mode: for each channel, set up the brightness, the subtraction of the background and the
 *                   blur, then the model and the settings of StarDist; move on, or go back to a step.
 *                5. Segmentation of the images (only the images not segmented yet, or all images again).
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      SOI/<imgTitle>/<SOI name>.zip : SOI of each channel (or <SOI name>_abs.txt if no object)
 *              za_setting/SOI/StarDist/starDistSetting.csv : StarDist settings of each channel
 *              za_setting/SOI/StarDist/thresholdSetting.csv : brightness, background and blur settings of each channel
 *              za_setting/SOI/StarDist/usedChannels.csv : channels chosen for the segmentation
 *              <folder of the StarDist models>/<model>.zip (+ <model>_thresholds.json) : models added by the user
 *              HOW_TO_CITE.txt
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Input folder and options
//    2.2 StarDist models
//    2.3 Channels to segment and names of the SOI
//    2.4 Setup mode
//    2.5 Segmentation of the images
// 3. Functions
//    3.1 StarDist models
//    3.2 Channels and SOI
//    3.3 Segmentation
//    3.4 Tools

var macroNameStr = "StarDist_segmentation"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;
var imgDir, parentDir, settingDir, soiSettingDir, soiDir, starDistSettingDir, modelDir;
var imgArray, nameChannelArray, colorChannelArray, usedChannelArray, soiNameArray;
var initChannelsInt, initSlicesInt, initFramesInt, refImgTitleStr, isOverwritten;
var starDistTableStr = "starDistSetting.csv";

macro "StarDist_segmentation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	retStr = runMacro(coreDir + "setupEnvironment.ijm", "StarDist segmentation||StarDist 2D,Command From Macro");
	print("call: StarDist_segmentation");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
	run("Set Measurements...", "area redirect=None decimal=3");

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Input folder and options
	Dialog.create("StarDist Segmentation");
	Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
	Dialog.addDirectory("Folder containing the images:", "");
	Dialog.addCheckbox("Open a specific image to set up StarDist", false);
	Dialog.addMessage("If not checked, a random image of the folder is used to set up StarDist.");
	Dialog.addMessage("");
	Dialog.addCheckbox("Start with the setup mode", true);
	Dialog.addMessage("The setup mode is used to choose the model and fine-tune the settings on different images, without saving the SOI.");
	Dialog.addMessage("After the first image, other images of the same folder are opened to check/modify the settings.");
	Dialog.show();

	imgDir = Dialog.getString();
	isRefImgUsed = Dialog.getCheckbox();
	isSetupMode = Dialog.getCheckbox();
	if (imgDir == "") stopMacro("Please select the folder containing the images.");
	if (!endsWith(imgDir, "/") && !endsWith(imgDir, "\\")) imgDir = imgDir + "/";
	print("Directory containing the images: " + imgDir);

	retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||StarDist_segmentation||imagej,stardist");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

	parentDir = File.getParent(imgDir) + "/";
	settingDir = parentDir + "za_setting/";
	soiSettingDir = settingDir + "SOI/";
	soiDir = parentDir + "SOI/";
	starDistSettingDir = runMacro(utilsDir + "ensureDirectory.ijm", "StarDist||" + soiSettingDir);
	imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
	print("Number of images detected: " + imgArray.length);
	if (imgArray.length == 0) stopMacro("No image found in " + imgDir);
	loadGeneralSetting();

	//------------------------------------------------------------
	// 2.2 StarDist models
	modelDir = getModelDir();
	manageModels();

	//------------------------------------------------------------
	// 2.3 Channels to segment and names of the SOI
	// For each channel, number of images already segmented with the name of SOI used last time (or the default name)
	countMessageStr = "Number of images already segmented for each channel (StarDist):";
	for (c = 0; c < nameChannelArray.length; c++) {
		defaultSoiNameStr = getDefaultSoiName(nameChannelArray[c]);
		countInt = 0;
		for (i = 0; i < imgArray.length; i++) {
			if (isSoiSaved(imgArray[i], defaultSoiNameStr)) countInt++;
		}
		countMessageStr = countMessageStr + "\n" + nameChannelArray[c] + " (" + defaultSoiNameStr + "): " + countInt + " out of " + imgArray.length;
	}
	print(countMessageStr);
	usedChannelsStr = runMacro(coreDir + "selectChannels.ijm", starDistSettingDir + "||" + String.join(nameChannelArray, ",") + "||no||" + countMessageStr);
	if (isStopRequested(usedChannelsStr)) stopFromCalledMacro(usedChannelsStr);
	usedChannelArray = split(usedChannelsStr, ",");
	chooseSoiNames();

	// Without saved settings, the setup mode is needed
	missingStr = getChannelsWithoutSetting();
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
				refImgPath = File.openDialog("Select an image:");
				imgTitle = runMacro(utilsDir + "openImage.ijm", refImgPath);
			} else {
				randomIndexInt = floor(random() * imgArray.length);
				imgTitle = runMacro(utilsDir + "openImage.ijm", imgDir + imgArray[randomIndexInt]);
				print("Open a random image: " + imgTitle);
			}
			if (isStopRequested(imgTitle)) stopFromCalledMacro(imgTitle);

			retStr = performSegmentation(imgCountInt, imgTitle, "setup");
			if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
			imgCountInt++;

			Dialog.create("Image n" + imgCountInt + " Done");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("You have defined the StarDist settings of " + usedChannelArray.length + " channel(s).");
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
	print("~~~~~~~~~~~~~~~~~~~~~");
	print("Start segmentation: " + toBeAnalyzedArray.length + " image(s)");
	for (i = 0; i < toBeAnalyzedArray.length; i++) {
		run("Close All");
		print("~~~~~~~~~~~~~~~~~~~~~");
		print("Open image n" + (i + 1) + "/" + toBeAnalyzedArray.length + ": " + toBeAnalyzedArray[i]);
		imgTitle = runMacro(utilsDir + "openImage.ijm", imgDir + toBeAnalyzedArray[i]);
		if (isStopRequested(imgTitle)) stopFromCalledMacro(imgTitle);
		runMacro(utilsDir + "ensureDirectory.ijm", imgTitle + "||" + soiDir);
		retStr = performSegmentation(i, imgTitle, "batch");
		if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
		print((i + 1) + " out of " + toBeAnalyzedArray.length + " segmented");
	}
	print("All images were processed");
	runMacro(utilsDir + "closeAllWindows.ijm");
	showMessage("Zone Analyzer", "Congratulations! All images were segmented.");

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 StarDist models

	function getModelDir() {
		// Folder of the StarDist models added by the user, shared by all the projects. It is saved in the preferences
		// of ImageJ (key za.stardist.modelDir); by default Fiji.app/za_models/StarDist/ (created if needed).
		defaultDir = getDefaultModelDir();
		dir = call("ij.Prefs.get", "za.stardist.modelDir", defaultDir);
		if (!endsWith(dir, "/") && !endsWith(dir, "\\")) dir = dir + "/";
		if (!File.isDirectory(dir)) {
			print("WARNING: the folder of the StarDist models was not found: " + dir);
			print("         The default folder is used: " + defaultDir);
			dir = defaultDir;
		}
		print("Folder of the StarDist models: " + dir);
		return dir;
	}

	function getDefaultModelDir() {
		// Default folder of the StarDist models: Fiji.app/za_models/StarDist/ (created if it does not exist)
		fijiDir = getDirectory("imagej");
		runMacro(utilsDir + "ensureDirectory.ijm", "za_models||" + fijiDir);
		defaultDir = runMacro(utilsDir + "ensureDirectory.ijm", "StarDist||" + fijiDir + "za_models/");
		return defaultDir;
	}

	function manageModels() {
		// Show the StarDist models. The user can add a model to the folder of the models, or change this folder.
		while (true) {
			modelArray = split(runMacro(coreDir + "listStarDistModels.ijm", modelDir), "(\\|\\|)");
			modelListStr = "";
			for (m = 0; m < modelArray.length; m++) {
				// The first 3 models are the models of the StarDist plugin (see listStarDistModels)
				if (m < 3) modelListStr = modelListStr + "\n   - " + modelArray[m] + "   (StarDist plugin)";
				else modelListStr = modelListStr + "\n   - " + modelArray[m];
			}
			Dialog.create("StarDist Models");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("Folder of the StarDist models (shared by all your projects):\n" + modelDir);
			Dialog.addMessage("Models available:" + modelListStr);
			Dialog.addMessage("");
			Dialog.addMessage("A model trained in Python must be exported for Fiji (model.export_TF()), then added as a .zip file.");
			Dialog.addRadioButtonGroup("What do you want to do?", newArray("Continue", "Add A Model", "Change The Folder Of The Models"), 3, 1, "Continue");
			Dialog.show();
			choiceStr = toLowerCase(Dialog.getRadioButton());

			if (choiceStr == "continue") return;
			if (choiceStr == "add a model") addModel();
			if (choiceStr == "change the folder of the models") changeModelDir();
		}
	}

	function addModel() {
		// Copy a model (.zip exported for Fiji) to the folder of the models, with the name chosen by the user.
		// The file thresholds.json of the same folder (thresholds optimized during the training) is copied too,
		// as <name>_thresholds.json.
		Dialog.create("Add A StarDist Model");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addFile("Model (.zip file exported for Fiji):", "");
		Dialog.addString("Name of the model (optional):", "", 25);
		Dialog.addMessage("Without name, the name of the file is used (the name of its folder for TF_SavedModel.zip).\n" +
						  "Only letters, digits, '-' and '_' are kept in the name.");
		Dialog.show();
		srcPath = Dialog.getString();
		nameStr = String.trim(Dialog.getString());

		if (srcPath == "" || !File.exists(srcPath) || !endsWith(toLowerCase(srcPath), ".zip")) {
			showMessage("Zone Analyzer", "Please choose the .zip file of a StarDist model.");
			return;
		}
		if (nameStr == "") {
			nameStr = File.getName(srcPath);
			nameStr = substring(nameStr, 0, lengthOf(nameStr) - 4); // without ".zip"
			if (toLowerCase(nameStr) == "tf_savedmodel") nameStr = File.getName(File.getParent(srcPath));
		}
		nameStr = replace(nameStr, "[^A-Za-z0-9_-]", "_");
		targetPath = modelDir + nameStr + ".zip";

		if (File.exists(targetPath)) {
			Dialog.create("Model Already Present");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("A model named " + nameStr + " already exists in\n" + modelDir);
			Dialog.addChoice("What do you want to do?", newArray("Cancel", "Replace The Model"), "Cancel");
			Dialog.show();
			if (toLowerCase(Dialog.getChoice()) == "cancel") return;
			File.delete(modelDir + nameStr + "_thresholds.json");
		}

		File.copy(srcPath, targetPath);
		print("StarDist model added: " + targetPath);
		thresholdsPath = File.getParent(srcPath) + File.separator + "thresholds.json";
		if (File.exists(thresholdsPath)) {
			File.copy(thresholdsPath, modelDir + nameStr + "_thresholds.json");
			print("Optimized thresholds of the model added: " + modelDir + nameStr + "_thresholds.json");
		} else {
			print("No thresholds.json next to the model: the default thresholds of StarDist will be proposed");
		}
	}

	function changeModelDir() {
		// Choose another folder for the StarDist models (e.g. a folder of the lab server). It is saved in the
		// preferences of ImageJ, for all the projects.
		Dialog.create("Folder Of The StarDist Models");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Current folder:\n" + modelDir);
		Dialog.addDirectory("New folder:", modelDir);
		Dialog.addCheckbox("Use the default folder (Fiji.app/za_models/StarDist/)", false);
		Dialog.show();
		newDir = Dialog.getString();
		isDefaultUsed = Dialog.getCheckbox();

		if (isDefaultUsed) newDir = getDefaultModelDir();
		if (newDir == "" || !File.isDirectory(newDir)) {
			showMessage("Zone Analyzer", "Folder not found:\n" + newDir);
			return;
		}
		if (!endsWith(newDir, "/") && !endsWith(newDir, "\\")) newDir = newDir + "/";
		modelDir = newDir;
		call("ij.Prefs.set", "za.stardist.modelDir", modelDir);
		call("ij.Prefs.savePreferences");
		print("New folder of the StarDist models: " + modelDir);
	}

	//------------------------------------------------------------
	// 3.2 Channels and SOI

	function getDefaultSoiName(nameChannel) {
		// Name of the SOI of the channel used last time (starDistSetting.csv), otherwise <channel>_StarDist
		// ("Nuclei_StarDist" for RGB images)
		savedNameStr = getSavedSetting(starDistTableStr, nameChannel, "soiName");
		if (savedNameStr != "") return savedNameStr;
		if (nameChannel == "RGB") return "Nuclei_StarDist";
		return nameChannel + "_StarDist";
	}

	function chooseSoiNames() {
		// Name of the SOI of each chosen channel (SOI/<image>/<name>.zip)
		defaultArray = newArray(usedChannelArray.length);
		for (c = 0; c < usedChannelArray.length; c++) {
			defaultArray[c] = getDefaultSoiName(usedChannelArray[c]);
		}
		soiNameArray = newArray(usedChannelArray.length);
		while (true) {
			Dialog.create("Names Of The SOI");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("Name of the SOI of each channel (saved as SOI/<image>/<name>.zip).");
			Dialog.addMessage("A name <channel>_StarDist is linked to its channel (color in Segmentation Viewer,\n" +
							  "image shown in Colocalization analysis).");
			for (c = 0; c < usedChannelArray.length; c++) {
				Dialog.addString(usedChannelArray[c] + ":", defaultArray[c], 25);
			}
			Dialog.show();
			for (c = 0; c < usedChannelArray.length; c++) {
				soiNameArray[c] = cleanSoiName(Dialog.getString());
			}
			errorStr = checkSoiNames();
			if (errorStr == "") break;
			showMessage("Zone Analyzer", errorStr);
			for (c = 0; c < usedChannelArray.length; c++) {
				defaultArray[c] = soiNameArray[c];
			}
		}
		for (c = 0; c < usedChannelArray.length; c++) {
			print(usedChannelArray[c] + ": SOI named " + soiNameArray[c]);
		}
		saveSoiNames();
	}

	function cleanSoiName(nameStr) {
		// Name of SOI usable as a file name: spaces and the characters \ / : * ? " < > | replaced by "_"
		nameStr = String.trim(nameStr);
		nameStr = replace(nameStr, " ", "_");
		nameStr = replace(nameStr, "[\\\\/:*?\"<>|]", "_");
		return nameStr;
	}

	function checkSoiNames() {
		// "" if the names of the SOI can be used, otherwise the problem found
		for (c = 0; c < soiNameArray.length; c++) {
			if (soiNameArray[c] == "") return "Please give a name to the SOI of " + usedChannelArray[c] + ".";
			if (soiNameArray[c] == "ProbaMaps") return "'ProbaMaps' cannot be used: it is a folder of the SOI folder.";
			if (isInArray(soiNameArray[c], nameChannelArray)) {
				return "'" + soiNameArray[c] + "' is the name of a channel: it is used by Interactive segmentation (grayscale).\n" +
					   "Please choose another name (e.g. " + soiNameArray[c] + "_StarDist).";
			}
			for (k = 0; k < c; k++) {
				if (soiNameArray[k] == soiNameArray[c]) return "Two channels cannot have the same name of SOI: " + soiNameArray[c];
			}
		}
		return "";
	}

	function saveSoiNames() {
		// Record the names of the SOI in starDistSetting.csv, for the channels already set up
		// (the rows of the new channels are created in the setup mode)
		tablePath = starDistSettingDir + starDistTableStr;
		if (!File.exists(tablePath)) return;
		close(starDistTableStr);
		Table.open(tablePath);
		if (Table.size(starDistTableStr) > 0 && Table.columnExists("channel", starDistTableStr)) {
			for (c = 0; c < usedChannelArray.length; c++) {
				rowInt = getRowOfChannel(starDistTableStr, usedChannelArray[c]);
				if (rowInt >= 0) Table.set("soiName", rowInt, soiNameArray[c], starDistTableStr);
			}
			Table.update(starDistTableStr);
			Table.save(tablePath, starDistTableStr);
		}
		close(starDistTableStr);
	}

	function getSavedSetting(tableStr, nameChannel, columnNameStr) {
		// Value of a column of a setting table (starDistSetting.csv or thresholdSetting.csv) for the channel,
		// or "" if not found
		tablePath = starDistSettingDir + tableStr;
		if (!File.exists(tablePath)) return "";
		close(tableStr);
		Table.open(tablePath);
		valueStr = "";
		if (Table.size(tableStr) > 0 && Table.columnExists("channel", tableStr) && Table.columnExists(columnNameStr, tableStr)) {
			rowInt = getRowOfChannel(tableStr, nameChannel);
			if (rowInt >= 0) valueStr = String.trim(Table.getString(columnNameStr, rowInt, tableStr));
		}
		close(tableStr);
		if (valueStr == "NaN") valueStr = "";
		return valueStr;
	}

	function getRowOfChannel(tableStr, nameChannel) {
		// Row of the channel in the open table tableStr, or -1
		for (r = 0; r < Table.size(tableStr); r++) {
			if (Table.getString("channel", r, tableStr) == nameChannel) return r;
		}
		return -1;
	}

	function getChannelsWithoutSetting() {
		// Chosen channels without saved settings (StarDist, and brightness/background/blur), separated by ", "
		// ("" if all are set up)
		missingStr = "";
		for (c = 0; c < usedChannelArray.length; c++) {
			// The values are stored in variables first: ImageJ cannot compare the text returned by a function directly
			modelNameStr = getSavedSetting(starDistTableStr, usedChannelArray[c], "model");
			channelStr = getSavedSetting("thresholdSetting.csv", usedChannelArray[c], "channel");
			if (modelNameStr == "" || channelStr == "") {
				if (missingStr != "") missingStr = missingStr + ", ";
				missingStr = missingStr + usedChannelArray[c];
			}
		}
		return missingStr;
	}

	function isSoiSaved(imgTitle, soiNameStr) {
		// 1 if the SOI was saved for the image
		imgSoiDir = soiDir + imgTitle + "/";
		if (File.exists(imgSoiDir + soiNameStr + ".zip")) return 1;
		if (File.exists(imgSoiDir + soiNameStr + "_abs.txt")) return 1;
		return 0;
	}

	function isImageSegmented(imgTitle) {
		// 1 if the SOI of all the chosen channels were saved for the image
		for (c = 0; c < soiNameArray.length; c++) {
			if (!isSoiSaved(imgTitle, soiNameArray[c])) return 0;
		}
		return 1;
	}

	//------------------------------------------------------------
	// 3.3 Segmentation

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
		Dialog.addMessage(doneCountInt + " image(s) out of " + imgArray.length + " already have the SOI of all the chosen channels.");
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
			showMessage("Zone Analyzer", "All images were already segmented for the chosen channel(s).");
			stopMacro("");
		}
		return toBeAnalyzedArray;
	}

	function performSegmentation(imgIndexInt, imgTitle, modeStr) {
		// Split the channels, rename each used channel with the name of the marker and segment it with StarDist.
		// Batch mode: the SOI are saved. Return "ok", "stop macro" or "[aborted]".
		selectImage(imgTitle);
		if (!checkDimensionImg(imgIndexInt, imgTitle)) return "stop macro";
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		if (slicesInt > 1 || framesInt > 1) {
			showMessage("Zone Analyzer", "StarDist segmentation works on 2D images (one slice, one frame).\n" +
						imgTitle + ": " + slicesInt + " slices, " + framesInt + " frames.");
			return "stop macro";
		}
		if (channelsInt > 1) run("Split Channels");

		for (c = 0; c < nameChannelArray.length; c++) {
			if (channelsInt > 1) channelTitleStr = "C" + (c + 1) + "-" + imgTitle;
			else channelTitleStr = imgTitle;

			soiIndexInt = getIndexInArray(nameChannelArray[c], usedChannelArray);
			if (soiIndexInt < 0) {
				print(nameChannelArray[c] + " was NOT selected for segmentation");
				close(channelTitleStr);
				continue;
			}
			soiNameStr = soiNameArray[soiIndexInt];
			if (modeStr == "batch" && !isOverwritten && isSoiSaved(imgTitle, soiNameStr)) {
				print(soiNameStr + " already saved for " + imgTitle + ": not segmented again");
				close(channelTitleStr);
				continue;
			}

			print("//-------------------//");
			print(nameChannelArray[c] + " was selected for segmentation (SOI: " + soiNameStr + ")");
			selectImage(channelTitleStr);
			rename(nameChannelArray[c]);
			if (bitDepth() != 24) setChannelColor(colorChannelArray[c]);
			// Steps: brightness, subtract background and blur, StarDist (RGB image: StarDist only, the H&E model needs RGB)
			stepsStr = "brightness,sbb,stardist";
			if (bitDepth() == 24) stepsStr = "stardist";
			retStr = runMacro(coreDir + "runInteractiveSegmentation.ijm", nameChannelArray[c] + "||" + starDistSettingDir + "||" + modeStr + "||" +
							  stepsStr + "||Open Next Image/Channel||" + soiNameStr + "||" + modelDir);
			if (isStopRequested(retStr)) return retStr;

			if (modeStr == "batch") saveSoi(imgTitle, soiNameStr);
			else roiManager("reset");
			print(nameChannelArray[c] + " processed");
			close(nameChannelArray[c] + "_*");
			close(nameChannelArray[c]);
		}
		return "ok";
	}

	function saveSoi(imgTitle, soiNameStr) {
		// Save the ROIs of the ROI Manager as SOI. The ROI Manager cannot save an empty list:
		// the absence of object is saved as an empty text file <SOI name>_abs.txt
		imgSoiDir = soiDir + imgTitle + "/";
		if (roiManager("count") == 0) {
			File.saveString("", imgSoiDir + soiNameStr + "_abs.txt");
			if (File.exists(imgSoiDir + soiNameStr + ".zip")) File.delete(imgSoiDir + soiNameStr + ".zip");
			print("No SOI for " + soiNameStr + ": " + soiNameStr + "_abs.txt saved");
		} else {
			roiManager("deselect");
			roiManager("save", imgSoiDir + soiNameStr + ".zip");
			if (File.exists(imgSoiDir + soiNameStr + "_abs.txt")) File.delete(imgSoiDir + soiNameStr + "_abs.txt");
			print(roiManager("count") + " SOI saved in " + imgSoiDir + soiNameStr + ".zip");
		}
		roiManager("reset");
	}

	function checkDimensionImg(imgIndexInt, imgTitle) {
		// Check whether the image has the same dimensions as the first image. Return 1 if ok, 0 otherwise.
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		if (imgIndexInt == 0) {
			refImgTitleStr = imgTitle;
			initChannelsInt = channelsInt;
			initSlicesInt = slicesInt;
			initFramesInt = framesInt;
			if (nameChannelArray.length != channelsInt) {
				showMessage("Zone Analyzer", "The current image does not have the same number of channels as specified at the start of the project.\n" +
							"-------------------------------------\n" +
							"Number of channels specified at the beginning: " + nameChannelArray.length + "\n" +
							"Current image: " + imgTitle + "\n" +
							"Number of channels: " + channelsInt + "\n" +
							"-------------------------------------\n" +
							"All images of the folder must have the same dimensions and,\nideally, should have been taken during the same experiment.");
				return 0;
			}
		} else if (channelsInt != initChannelsInt || slicesInt != initSlicesInt || framesInt != initFramesInt) {
			showMessage("Zone Analyzer", "The current image does not have the same dimensions as the reference image.\n" +
						"-------------------------------------\n" +
						"Reference image: " + refImgTitleStr + "\n" +
						"Number of channels / slices / frames: " + initChannelsInt + " / " + initSlicesInt + " / " + initFramesInt + "\n" +
						"-------------------------------------\n" +
						"Current image: " + imgTitle + "\n" +
						"Number of channels / slices / frames: " + channelsInt + " / " + slicesInt + " / " + framesInt + "\n" +
						"-------------------------------------\n" +
						"All images of the folder must have the same dimensions and,\nideally, should have been taken during the same experiment.");
			return 0;
		}
		return 1;
	}

	function loadGeneralSetting() {
		// Load the names and the colors of the channels from general_setting.csv
		close("general_setting.csv");
		Table.open(settingDir + "general_setting.csv");
		if (!Table.columnExists("nameChannel", "general_setting.csv")) stopMacro("general_setting.csv is corrupted:\n" + settingDir);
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
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Channels: ");
		Array.print(nameChannelArray);
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
	}

	function setChannelColor(colorChannelStr) {
		// Display the current image with the color (LUT) chosen for the channel at the start of the project
		// (only the display changes, not the pixel values)
		lutArray = getList("LUTs");
		for (l = 0; l < lutArray.length; l++) {
			if (lutArray[l] == colorChannelStr) run(colorChannelStr);
		}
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
			print("StarDist segmentation stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		print("StarDist_segmentation stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}
}
