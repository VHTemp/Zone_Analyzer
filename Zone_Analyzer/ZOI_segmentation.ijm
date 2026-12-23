/**
 * @name        ZOI_segmentation
 * @location    Fiji/plugins/Zone_Analyzer/
 * @description Script of the Zone Analyzer menu used to define the Zones Of Interest (ZOI) of the images, with one of
 *              the segmenters of za_library/ZOI_Segmenter_helper/ (Whole-tissue, Remote-Injury, Border-Zone-From-Wound...),
 *              or to check and correct the ZOI previously defined.
 *
 * @usage       Plugins > Zone Analyzer > ZOI segmentation
 *                1. Choose the folder containing the images, whether a specific image is opened first, and whether
 *                   you start with the setup mode (settings of the segmenter checked step by step, e.g. Whole-tissue).
 *                2. The ZOI already defined (ZOI/) are listed. Choose what you want to do:
 *                     - Define New Zones Of Interest: choose a segmenter and the channels used to see the zones;
 *                       all the images without ZOI for this segmenter are segmented one after the other
 *                       (the specific image first, if one is chosen).
 *                     - Check And Correct Zones Of Interest: the images are opened one after the other with their
 *                       ZOI, which can be corrected (from the specific image, if one is chosen). The session can be
 *                       continued later.
 *                3. Follow the instructions of the dialogs.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      ZOI/<segmenter>/<imgTitle>.zip : ZOI of each image
 *              za_setting/ZOI/<segmenter>/usedChannels.csv : channels used to define the ZOI
 *              za_setting/ZOI/<segmenter>/lastCheckedImgIndex.txt : last image checked (Check And Correct)
 *              za_setting/ZOI/<segmenter>/thresholdSetting.csv : segmentation settings (some segmenters)
 *              how_to_cite.txt
 *              analysis_report.md : one entry per segmenter used, and per session of correction (images corrected)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Input folder and options
//    2.2 Zones Of Interest already defined and action
//    2.3 Define new Zones Of Interest
//    2.4 Check and correct Zones Of Interest
// 3. Functions
//    3.1 Project
//    3.2 Define new Zones Of Interest
//    3.3 Check and correct Zones Of Interest
//    3.4 Tools
//    3.5 Analysis report

var macroNameStr = "ZOI_segmentation"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, segmenterDir;
var imgDir, parentDir, settingDir, zoiRootDir;
var imgArray, nameChannelArray;
var isRefImgUsed, isSetupMode; // a specific image is opened first; the segmenter starts in setup mode
var lastCheckedImgInt;
var reportParentDir = "";   // analysis report: project folder ("" when no entry is open)
var reportDoneInt, reportTotalInt, reportStartTimeNum; // analysis report: images processed, images to process, start (ms)
var reportCountLabelStr = "Images segmented"; // analysis report: label of the number of images processed
var reportResultStr = "";   // analysis report: other results ("||name||value||...")
var reportPixelUnitArray, reportPixelRefWArray, reportPixelRefHArray; // analysis report: groups of pixel sizes (unit, reference size)
var reportPixelMinWArray, reportPixelMaxWArray, reportPixelMinHArray, reportPixelMaxHArray; // analysis report: range of each group
var reportPixelSquareArray, reportPixelCountArray, reportPixelImagesArray; // analysis report: square pixels, number and names of images
var reportPixelUnitStr = "";  // analysis report: unit of the current image ("" = not read, see readReportPixelSize)
var reportPixelWidthNum, reportPixelHeightNum; // analysis report: pixel size of the current image
var reportSegmenterStr = "";     // analysis report: segmenter of the entry
var isReportCorrection = 0;      // analysis report: 1 for a session of correction (Check And Correct), 0 to define new ZOI
var reportCheckedStr = "|";      // analysis report: images checked during the correction ("|<image>|<image>|")
var reportCorrectedStr = "";     // analysis report: images whose ZOI were corrected, separated by ", "
var reportDeletedStr = "";       // analysis report: images whose ZOI were deleted (to be defined again), separated by ", "

macro "ZOI_segmentation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";
	segmenterDir = getDirectory("macros") + "za_library/ZOI_Segmenter_helper/";

	retStr = runMacro(coreDir + "setupEnvironment.ijm", "ZOI segmentation||Convexify");
	print("call: ZOI_segmentation");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Input folder and options
	Dialog.create("ZOI Segmentation");
	Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
	Dialog.addDirectory("Folder containing the images:", "");
	Dialog.addCheckbox("Open a specific image to set up", false);
	Dialog.addMessage("If not checked, the images are opened in the order of the folder.\n" +
					  "Check and correct the ZOI: the check starts with the specific image.");
	Dialog.addMessage("");
	Dialog.addCheckbox("Start with the setup mode", true);
	Dialog.addMessage("The setup mode is used to check/modify the settings of the segmenter step by step (e.g. threshold of Whole-tissue).\n" +
					  "If not checked, the saved settings are applied directly (the setup mode is used if there is no saved setting).");
	Dialog.show();

	folderDir = Dialog.getString();
	isRefImgUsed = Dialog.getCheckbox();
	isSetupMode = Dialog.getCheckbox();
	if (folderDir == "") stopMacro("Please select the folder containing the images.");
	loadProject(folderDir);

	//------------------------------------------------------------
	// 2.2 Zones Of Interest already defined and action
	actionStr = askAction();

	//------------------------------------------------------------
	// 2.3 Define new Zones Of Interest
	if (actionStr == "define new zones of interest") actionStr = defineZoi();

	//------------------------------------------------------------
	// 2.4 Check and correct Zones Of Interest
	if (actionStr == "check and correct zones of interest") checkAndCorrectZoi();

	runMacro(utilsDir + "closeAllWindows.ijm");
	print("ZOI segmentation done");

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Project

	function loadProject(folderDir) {
		// Define the directories and the images of the folder, initialize the project and load the general setting
		// (names of the channels)
		imgDir = folderDir;
		if (!endsWith(imgDir, "/") && !endsWith(imgDir, "\\")) imgDir = imgDir + "/";

		retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||ZOI_segmentation||imagej");
		if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

		parentDir = File.getParent(imgDir) + "/";
		settingDir = parentDir + "za_setting/";
		zoiRootDir = parentDir + "ZOI/";
		imgListStr = runMacro(utilsDir + "getImageList.ijm", imgDir);
		if (imgListStr == "") stopMacro("No image (.tif) found in " + imgDir);
		imgArray = split(imgListStr, "(\\|\\|)");

		// Load the general setting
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

	function askAction() {
		// Dialog: Zones Of Interest already defined (one sub-folder of ZOI/ per segmenter, with the number of images that
		// have a ZOI), and what the user wants to do. Return the choice (lower case).
		zoiFolderArray = getSubFolderList(zoiRootDir);
		zoiMessageStr = "No Zones Of Interest found yet in " + zoiRootDir;
		if (zoiFolderArray.length > 0) zoiMessageStr = "Zones Of Interest found in " + zoiRootDir + ":";
		for (z = 0; z < zoiFolderArray.length; z++) {
			zoiCountInt = countZoiFiles(zoiRootDir + zoiFolderArray[z] + "/");
			zoiMessageStr = zoiMessageStr + "\n     " + zoiFolderArray[z] + ": " + zoiCountInt + " / " + imgArray.length + " images";
		}
		print(zoiMessageStr);
		actionArray = newArray("Define New Zones Of Interest");
		if (zoiFolderArray.length > 0) actionArray[actionArray.length] = "Check And Correct Zones Of Interest";
		actionArray[actionArray.length] = "Stop Macro";

		Dialog.create("ZOI Segmentation");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage(imgArray.length + " image(s) in " + imgDir);
		Dialog.addMessage("");
		Dialog.addMessage(zoiMessageStr);
		Dialog.addMessage("");
		Dialog.addRadioButtonGroup("What do you want to do?", actionArray, actionArray.length, 1, actionArray[0]);
		Dialog.show();

		actionStr = toLowerCase(Dialog.getRadioButton());
		print("User choice: " + actionStr);
		if (actionStr == "stop macro") stopMacro("");
		return actionStr;
	}

	function countZoiFiles(zoiDir) {
		// Number of images of the folder that have a ZOI file in zoiDir
		countInt = 0;
		for (i = 0; i < imgArray.length; i++) {
			if (File.exists(zoiDir + imgArray[i] + ".zip")) countInt++;
		}
		return countInt;
	}

	function askRefImage(purposeStr) {
		// Specific image chosen by the user (it must be an image of the folder). Return its title.
		File.setDefaultDir(imgDir); // the file browser opens in the image folder
		refImgPath = File.openDialog("Select an image of the folder (" + purposeStr + "):");
		refImgTitle = File.getName(refImgPath);
		// The image may have been renamed by initializeProject (spaces replaced by "_")
		if (getIndexInArray(refImgTitle, imgArray) < 0) refImgTitle = replace(refImgTitle, " ", "_");
		if (getIndexInArray(refImgTitle, imgArray) < 0) stopMacro("The image must be an image of the folder:\n" + imgDir + "\nImage chosen: " + refImgPath);
		print("Specific image: " + refImgTitle);
		return refImgTitle;
	}

	//------------------------------------------------------------
	// 3.2 Define new Zones Of Interest

	function defineZoi() {
		// Segment the images with a segmenter. Return "check and correct zones of interest" if the user wants to
		// check the ZOI afterwards (the macro is stopped otherwise).
		isKeepSameSegmenter = 0;
		segmenterStr = "";
		useSameSettingStr = "yes";

		while (true) {
			// Choose a segmenter
			if (!isKeepSameSegmenter) {
				segmenterFileArray = getSegmenterFiles();
				segmenterNameArray = newArray(segmenterFileArray.length);
				for (s = 0; s < segmenterFileArray.length; s++) {
					segmenterNameArray[s] = getSegmenterDisplayName(segmenterFileArray[s]);
				}
				Dialog.create("Choose A Segmenter");
				Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
				Dialog.addMessage("Choose one of the available segmenters.");
				Dialog.addChoice("Segmenter:", segmenterNameArray);
				Dialog.addMessage("");
				Dialog.addMessage("If the segmentation has already begun with this segmenter,");
				Dialog.addChoice("do you want to use the same channels?", newArray("Yes", "No"), "Yes");
				Dialog.show();
				segmenterNameStr = Dialog.getChoice();
				useSameSettingStr = toLowerCase(Dialog.getChoice());
				for (s = 0; s < segmenterNameArray.length; s++) {
					if (segmenterNameArray[s] == segmenterNameStr) segmenterStr = replace(segmenterFileArray[s], "\\.ijm$", "");
				}
			}
			print("Segmenter: " + segmenterStr);

			// Directories of the segmenter
			zoiDir = runMacro(utilsDir + "ensureDirectory.ijm", segmenterStr + "||" + zoiRootDir);
			zoiSettingDir = runMacro(utilsDir + "ensureDirectory.ijm", segmenterStr + "||" + settingDir + "ZOI/");

			// Channels used to define the ZOI
			usedChannelsStr = runMacro(coreDir + "selectChannels.ijm", zoiSettingDir + "||" + String.join(nameChannelArray, ",") + "||" + useSameSettingStr);
			if (isStopRequested(usedChannelsStr)) stopFromCalledMacro(usedChannelsStr);
			usedChannelArray = split(usedChannelsStr, ",");

			// Images that have to be segmented: images without ZOI of this segmenter, and the specific image first
			toBeAnalyzedArray = newArray();
			toBeAnalyzedStr = runMacro(coreDir + "findUnprocessedImages.ijm", imgDir + "||" + zoiDir);
			if (isStopRequested(toBeAnalyzedStr)) stopFromCalledMacro(toBeAnalyzedStr);
			if (toBeAnalyzedStr != "") toBeAnalyzedArray = split(toBeAnalyzedStr, "(\\|\\|)");
			refImgTitle = "";
			if (isRefImgUsed) {
				refImgTitle = askRefImage("first image segmented with " + segmenterStr);
				toBeAnalyzedArray = putImageFirst(refImgTitle, toBeAnalyzedArray, segmenterStr, zoiDir);
			}
			imgCountDownInt = toBeAnalyzedArray.length;
			print("Number of images to segment: " + imgCountDownInt);
			print("-------------------------------------------");

			if (imgCountDownInt == 0) {
				showMessage("Zone Analyzer", "All images were segmented with " + segmenterStr + ".\n" +
							"To define the ZOI again, delete them in " + zoiDir + "\nor use 'Check And Correct Zones Of Interest'.");
			} else if (imgCountDownInt < imgArray.length && refImgTitle == "") {
				Dialog.create("Segmentation");
				Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
				Dialog.addMessage(imgCountDownInt + " images left to segment (out of " + imgArray.length + ") with " + segmenterStr + ".");
				Dialog.addRadioButtonGroup("What do you want to do?", newArray("Continue", "Stop Macro"), 2, 1, "Continue");
				Dialog.show();
				if (toLowerCase(Dialog.getRadioButton()) != "continue") stopMacro("Macro stopped by the user");
			}

			// Mode of the segmenters with settings (Whole-tissue, also run by Remote-Injury and Border-Zone-From-Wound):
			// setup (settings checked step by step) or batch (saved settings applied). Kept in the table "mode", which
			// Whole-tissue updates when the user leaves the setup mode.
			setSegmenterMode(isSetupMode);

			// Analysis report: one entry per segmenter
			if (toBeAnalyzedArray.length > 0) {
				isReportCorrection = 0;
				reportCountLabelStr = "Images segmented";
				reportSegmenterStr = segmenterStr;
				reportDeletedStr = "";
				imagesStr = "images without ZOI of this segmenter";
				if (refImgTitle != "") imagesStr = imagesStr + ", " + refImgTitle + " first (specific image)";
				usedChannelsLogStr = String.join(usedChannelArray, ", ");
				paramStr = "Segmenter||" + segmenterStr + "||Channels used to see the zones||" + usedChannelsLogStr + "||Images selected||" + imagesStr +
						   "||ZOI saved in||`ZOI/" + segmenterStr + "/<image>.zip`";
				startAnalysisReport(imgDir, "ZOI segmentation - " + segmenterStr, "imagej,morpholibj", toBeAnalyzedArray.length, paramStr);
			}

			// Segmentation of each image
			for (i = 0; i < toBeAnalyzedArray.length; i++) {
				print("");
				print("-----------------------------------------------------------------------");
				print(imgCountDownInt + " images left to segment (out of " + imgArray.length + ")");
				actionStr = segmentImage(toBeAnalyzedArray[i], segmenterStr, zoiDir, usedChannelArray);
				if (isStopRequested(actionStr)) stopFromCalledMacro(actionStr);
				if (actionStr == "delete") reportDeletedStr = addToList(reportDeletedStr, toBeAnalyzedArray[i]);
				reportDoneInt = i + 1;
				addReportPixelSize(toBeAnalyzedArray[i]);
				imgCountDownInt--;
			}
			endAnalysisReport("completed");

			// What to do next?
			nextActionArray = newArray("Continue With Another Segmenter", "Continue With The Same Segmenter",
									   "Check And Correct Zones Of Interest", "Stop Macro");
			Dialog.create("All Images Were Segmented!");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("Congratulations! All images were segmented with " + segmenterStr + "!");
			Dialog.addRadioButtonGroup("What do you want to do?", nextActionArray, nextActionArray.length, 1, nextActionArray[0]);
			Dialog.addMessage("");
			Dialog.addCheckbox("Open a specific image first", isRefImgUsed);
			Dialog.addCheckbox("Setup mode", isSetupMode);
			Dialog.show();
			nextActionStr = toLowerCase(Dialog.getRadioButton());
			isRefImgUsed = Dialog.getCheckbox();
			isSetupMode = Dialog.getCheckbox();

			if (nextActionStr == "check and correct zones of interest") {
				return "check and correct zones of interest";
			} else if (nextActionStr == "stop macro") {
				stopMacro("Macro stopped by the user");
			} else if (nextActionStr == "continue with another segmenter") {
				print("Continue with another segmenter");
				isKeepSameSegmenter = 0;
			} else if (nextActionStr == "continue with the same segmenter") {
				print("Continue with the same segmenter");
				isKeepSameSegmenter = 1;
			}
		}
	}

	function segmentImage(imgTitle, segmenterStr, zoiDir, usedChannelArray) {
		// Open the image, keep only the channels used, and run the segmenter. Return the action of the segmenter.
		print("Open image: " + imgTitle);
		print("From " + imgDir);
		openedTitleStr = runMacro(utilsDir + "openImage.ijm", imgDir + imgTitle);
		if (openedTitleStr == "[aborted]") {
			print("Image not found: " + imgDir + imgTitle);
			return "next";
		}
		selectImage(imgTitle);
		if (!isReportCorrection) readReportPixelSize(); // analysis report
		displayAsComposite();
		runMacro(utilsDir + "setImgLocation.ijm", imgTitle);

		// Select only the channels required for the segmentation
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		if (nameChannelArray[0] != "RGB" && channelsInt > 1 && usedChannelArray.length < nameChannelArray.length) {
			print("Select the channels for the segmentation");
			run("Split Channels");
			runMacro(utilsDir + "setMultipleImagesLocation.ijm");
			if (usedChannelArray.length == 1) {
				// "Merge Channels" does nothing with a single channel: the chosen channel is selected directly
				channelIndexInt = getIndexInArray(usedChannelArray[0], nameChannelArray);
				print("Select channel C" + (channelIndexInt + 1) + " (" + usedChannelArray[0] + ")");
				selectImage("C" + (channelIndexInt + 1) + "-" + imgTitle);
			} else {
				mergeOptionStr = "";
				for (u = 0; u < usedChannelArray.length; u++) {
					channelIndexInt = getIndexInArray(usedChannelArray[u], nameChannelArray);
					mergeOptionStr = mergeOptionStr + "c" + (u + 1) + "=[C" + (channelIndexInt + 1) + "-" + imgTitle + "] ";
					print("Select channel C" + (channelIndexInt + 1) + " (" + usedChannelArray[u] + ")");
				}
				run("Merge Channels...", mergeOptionStr + "create");
			}
			run("Flatten");
			close("\\Others");
			rename(imgTitle);
			runMacro(utilsDir + "setImgLocation.ijm", imgTitle);
		}

		selectImage(imgTitle);
		actionStr = runMacro(segmenterDir + segmenterStr + ".ijm", zoiDir); // CALL SEGMENTER_HELPER
		if (actionStr == "[aborted]") return actionStr; // error: windows left open to debug
		roiManager("reset");
		run("Close All");
		return actionStr;
	}

	function putImageFirst(refImgTitle, toBeAnalyzedArray, segmenterStr, zoiDir) {
		// List of the images to segment, with the specific image first (it may already have a ZOI: the user is warned
		// that it will be replaced)
		if (File.exists(zoiDir + refImgTitle + ".zip")) {
			Dialog.create("Warning");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage(refImgTitle + " has already been segmented with " + segmenterStr + ".");
			Dialog.addMessage("If you continue, the previous segmentation will be replaced by the new one.");
			Dialog.addRadioButtonGroup("What do you want to do?", newArray("Continue", "Stop Macro"), 2, 1, "Continue");
			Dialog.show();
			if (toLowerCase(Dialog.getRadioButton()) != "continue") stopMacro("Macro stopped by the user");
		}
		sortedArray = newArray(refImgTitle);
		for (i = 0; i < toBeAnalyzedArray.length; i++) {
			if (toBeAnalyzedArray[i] != refImgTitle) sortedArray[sortedArray.length] = toBeAnalyzedArray[i];
		}
		return sortedArray;
	}

	function setSegmenterMode(isSetup) {
		// Table "mode" read by the segmenters that have settings (see Whole-tissue): "setup" or "batch"
		modeStr = "batch";
		if (isSetup) modeStr = "setup";
		close("mode");
		Table.create("mode");
		Table.set("mode", 0, modeStr, "mode");
		Table.update("mode");
		print("Mode of the segmenter: " + modeStr);
	}

	function getSegmenterFiles() {
		// List of the segmenters (.ijm files) of ZOI_Segmenter_helper
		fileArray = getFileList(segmenterDir);
		segmenterFileArray = newArray();
		countInt = 0;
		for (f = 0; f < fileArray.length; f++) {
			if (endsWith(toLowerCase(fileArray[f]), ".ijm")) {
				segmenterFileArray[countInt] = fileArray[f];
				countInt++;
			}
		}
		if (countInt == 0) stopMacro("No segmenter found in " + segmenterDir);
		return segmenterFileArray;
	}

	function getSegmenterDisplayName(fileNameStr) {
		// Name of a segmenter displayed to the user
		nameStr = replace(fileNameStr, "\\.ijm$", "");
		nameStr = replace(nameStr, "/", "");
		nameStr = replace(nameStr, "\\", "");
		nameStr = replace(nameStr, "_", " ");
		return nameStr;
	}

	//------------------------------------------------------------
	// 3.3 Check and correct Zones Of Interest

	function checkAndCorrectZoi() {
		// Open the images one after the other with their ZOI, so that the user can check and correct them
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Start: check and correct ZOI");
		roiManager("reset");

		// Which segmenter?
		zoiFolderArray = getSubFolderList(zoiRootDir);
		if (zoiFolderArray.length == 0) stopMacro("No ZOI found in " + zoiRootDir);
		if (zoiFolderArray.length == 1) {
			segmenterStr = zoiFolderArray[0];
			print("Only a single type of ZOI found: " + segmenterStr);
		} else {
			Dialog.create("Choose A Segmenter");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("Choose the ZOI you want to check and/or correct.");
			Dialog.addChoice("Which ZOI:", zoiFolderArray);
			Dialog.show();
			segmenterStr = Dialog.getChoice();
			print("User chose: " + segmenterStr);
		}
		zoiDir = zoiRootDir + segmenterStr + "/";
		zoiSettingDir = runMacro(utilsDir + "ensureDirectory.ijm", segmenterStr + "||" + settingDir + "ZOI/");
		indexPath = zoiSettingDir + "lastCheckedImgIndex.txt";
		print("ZOI will be opened from and saved in " + zoiDir);

		// Is there at least one ZOI for these images?
		isZoiFound = 0;
		for (i = 0; i < imgArray.length; i++) {
			if (File.exists(zoiDir + imgArray[i] + ".zip")) isZoiFound = 1;
		}
		if (!isZoiFound) stopMacro("No ZOI found for these images in " + zoiDir);

		// Specific image: the check starts with it. Otherwise, check whether the correction was already started
		// (index of the last image checked in lastCheckedImgIndex.txt)
		lastCheckedImgInt = 0;
		if (isRefImgUsed) {
			refImgTitle = askRefImage("first image checked");
			lastCheckedImgInt = getIndexInArray(refImgTitle, imgArray);
			if (!File.exists(zoiDir + refImgTitle + ".zip")) print("No ZOI for " + refImgTitle + ": the check starts with the next image that has ZOI");
		} else if (File.exists(indexPath)) {
			savedIndexInt = parseInt(String.trim(File.openAsString(indexPath)));
			if (!isNaN(savedIndexInt) && savedIndexInt >= 0 && savedIndexInt < imgArray.length) {
				Dialog.create("Restart Or Continue");
				Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
				Dialog.addMessage("A previous session of checking/correcting the ZOI has been detected.");
				Dialog.addMessage("Images checked: " + (savedIndexInt + 1) + " out of " + imgArray.length);
				Dialog.addChoice("What do you want to do?", newArray("Continue", "Restart"));
				Dialog.show();
				if (toLowerCase(Dialog.getChoice()) == "restart") {
					print("Verification restarts from the beginning");
				} else {
					print("Last image checked was index " + savedIndexInt);
					lastCheckedImgInt = savedIndexInt;
					lastCheckedImgInt = getNextImgIndex();
					print("Continue from image index " + lastCheckedImgInt);
				}
			}
		}

		// Analysis report: one entry per session of correction
		zoiCountInt = 0;
		for (i = 0; i < imgArray.length; i++) {
			if (File.exists(zoiDir + imgArray[i] + ".zip")) zoiCountInt++;
		}
		isReportCorrection = 1;
		reportCountLabelStr = "Images checked";
		reportSegmenterStr = segmenterStr;
		reportCheckedStr = "|";
		reportCorrectedStr = "";
		reportDeletedStr = "";
		startStr = "first image";
		if (lastCheckedImgInt > 0) startStr = "image " + (lastCheckedImgInt + 1) + " (" + imgArray[lastCheckedImgInt] + "), previous session continued";
		if (isRefImgUsed) startStr = "image " + (lastCheckedImgInt + 1) + " (" + imgArray[lastCheckedImgInt] + "), specific image";
		paramStr = "ZOI checked||`ZOI/" + segmenterStr + "/`||Start||" + startStr;
		startAnalysisReport(imgDir, "ZOI correction - " + segmenterStr, "imagej", zoiCountInt, paramStr);

		print("");
		print("Start verification / correction");
		actionStr = "next";
		while (actionStr == "next" || actionStr == "previous") {
			imgTitle = imgArray[lastCheckedImgInt];
			if (File.exists(zoiDir + imgTitle + ".zip")) {
				print("");
				print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
				print("Image " + (lastCheckedImgInt + 1) + "/" + imgArray.length);
				print("Open image " + imgTitle);
				runMacro(utilsDir + "openImage.ijm", imgDir + imgTitle);
				selectImage(imgTitle);
				displayAsComposite();
				runMacro(utilsDir + "setImgLocation.ijm", imgTitle);

				print("Open zones...");
				roiManager("reset");
				roiManager("open", zoiDir + imgTitle + ".zip");
				roiManager("Show None");

				previousActionStr = actionStr;
				zoiBeforeStr = getZoiSignature();
				roiManager("Show None");
				actionStr = runMacro(coreDir + "correctZoi.ijm", "next,redraw,combine,remove,delete,previous,stop||" + imgTitle + "||" + zoiDir);
				if (actionStr == "[aborted]") stopFromCalledMacro(actionStr); // error: windows left open
				recordCorrection(imgTitle, zoiDir, actionStr, zoiBeforeStr);
				File.saveString("" + lastCheckedImgInt, indexPath);
				run("Close All");
				roiManager("reset");
				if (isStopRequested(actionStr)) stopFromCalledMacro(actionStr);
				if (actionStr == "delete") actionStr = previousActionStr; // continue in the same direction
			} else {
				print("ZOI not found for the image " + imgTitle);
			}

			// Index of the next image to open
			if (actionStr == "previous") lastCheckedImgInt = getPreviousImgIndex();
			else if (actionStr == "next") lastCheckedImgInt = getNextImgIndex();
		}
	}

	function getNextImgIndex() {
		// Index of the next image; ask the user what to do when the last image has been displayed
		nextIndexInt = lastCheckedImgInt + 1;
		if (nextIndexInt < imgArray.length) return nextIndexInt;

		Dialog.create("Last Image");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("You have checked the last image.");
		Dialog.addChoice("What would you like to do?", newArray("Restart With The First Image", "Open The Last Image Again", "Stop Macro"));
		Dialog.show();
		choiceStr = toLowerCase(Dialog.getChoice());
		if (choiceStr == "restart with the first image") return 0;
		if (choiceStr == "open the last image again") return imgArray.length - 1;
		stopMacro("Macro stopped by the user");
	}

	function getPreviousImgIndex() {
		// Index of the previous image; ask the user what to do when the first image has been displayed
		previousIndexInt = lastCheckedImgInt - 1;
		if (previousIndexInt >= 0) return previousIndexInt;

		Dialog.create("First Image");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("You have reached the very first image.");
		Dialog.addChoice("What would you like to do?", newArray("Continue With The Very Last Image", "Open The First Image Again", "Stop Macro"));
		Dialog.show();
		choiceStr = toLowerCase(Dialog.getChoice());
		if (choiceStr == "continue with the very last image") return imgArray.length - 1;
		if (choiceStr == "open the first image again") return 0;
		stopMacro("Macro stopped by the user");
	}

	//------------------------------------------------------------
	// 3.4 Tools

	function displayAsComposite() {
		// Multichannel (non-RGB) images are displayed as composite, to see the channels together
		if (bitDepth() == 24) return;
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		if (channelsInt < 2) return;
		if (is("composite")) Stack.setDisplayMode("composite");
		else run("Make Composite");
	}

	function getSubFolderList(dir) {
		// Names of the sub-folders of dir (without the final separator)
		folderArray = newArray();
		if (!File.isDirectory(dir)) return folderArray;
		fileArray = getFileList(dir);
		countInt = 0;
		for (f = 0; f < fileArray.length; f++) {
			if (!File.isDirectory(dir + fileArray[f])) continue;
			nameStr = replace(fileArray[f], "/", "");
			nameStr = replace(nameStr, "\\", "");
			folderArray[countInt] = nameStr;
			countInt++;
		}
		return folderArray;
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
		// A called macro was stopped by the user ("stop macro"), or ended with an error or a cancelled dialog ("[aborted]").
		// After an error, the windows are left open so that the Debug window and the images can be inspected.
		if (retStr == "[aborted]") {
			setBatchMode("exit and display");
			endAnalysisReport("aborted");
			print("ZOI_segmentation stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		stopStatusStr = "stopped";
		if (isReportCorrection) stopStatusStr = "ended";
		if (messageStr == "" || messageStr == "Macro stopped by the user") endAnalysisReport(stopStatusStr);
		else endAnalysisReport("error:" + messageStr);
		print("ZOI_segmentation stopped. " + messageStr);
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

	function recordCorrection(imgTitle, zoiDir, actionStr, zoiBeforeStr) {
		// Analysis report: image checked, and corrected (its zones changed) or deleted
		if (indexOf(reportCheckedStr, "|" + imgTitle + "|") < 0) {
			reportCheckedStr = reportCheckedStr + imgTitle + "|";
			reportDoneInt++;
		}
		if (actionStr == "delete") {
			reportDeletedStr = addToList(reportDeletedStr, imgTitle);
			return;
		}
		if (!File.exists(zoiDir + imgTitle + ".zip")) return;
		roiManager("reset");
		roiManager("open", zoiDir + imgTitle + ".zip");
		zoiAfterStr = getZoiSignature();
		if (zoiAfterStr != zoiBeforeStr) reportCorrectedStr = addToList(reportCorrectedStr, imgTitle);
	}

	function getZoiSignature() {
		// Text describing the zones of the ROI Manager (names and outlines): it changes when a zone is corrected
		signatureStr = "" + roiManager("count");
		for (r = 0; r < roiManager("count"); r++) {
			roiManager("select", r);
			getSelectionCoordinates(xArray, yArray);
			sumNum = 0;
			for (k = 0; k < xArray.length; k++) {
				sumNum = sumNum + xArray[k] * (k + 1) + yArray[k] * (k + 2);
			}
			signatureStr = signatureStr + "|" + RoiManager.getName(r) + ":" + xArray.length + ":" + d2s(sumNum, 2);
		}
		roiManager("deselect");
		run("Select None");
		return signatureStr;
	}

	function addToList(listStr, valueStr) {
		// Add a value to a list of values separated by ", " (once)
		if (listStr == "") return valueStr;
		if (indexOf(", " + listStr + ", ", ", " + valueStr + ", ") >= 0) return listStr;
		return listStr + ", " + valueStr;
	}

	function writeZoiSettingsToReport() {
		// Settings of the segmenter at the end of the run (they are defined on the first image, in setup mode)
		zoiSettingDir = settingDir + "ZOI/" + reportSegmenterStr + "/";
		fileArray = getFileList(zoiSettingDir);
		for (f = 0; f < fileArray.length; f++) {
			if (!endsWith(toLowerCase(fileArray[f]), ".csv")) continue;
			if (fileArray[f] == "usedChannels.csv") continue;
			keyColumnStr = "-";
			if (fileArray[f] == "thresholdSetting.csv") keyColumnStr = "channel";
			addReportSetting("Settings of " + reportSegmenterStr + " (" + fileArray[f] + ")", zoiSettingDir + fileArray[f], keyColumnStr, "-");
		}
		// Remote-Injury (and Border-Zone-From-Wound) run Whole-tissue for the images without Whole-tissue ZOI
		if (reportSegmenterStr == "Remote-Injury" || reportSegmenterStr == "Border-Zone-From-Wound") {
			addReportSetting("Settings of Whole-tissue (used for the images whose Whole-tissue ZOI had to be defined)",
						  settingDir + "ZOI/Whole-tissue/thresholdSetting.csv", "channel", "-");
		}
		// Border zones: settings kept in the table BZTable during the session of Fiji
		if (reportSegmenterStr == "Border-Zone-From-Wound" && isOpen("BZTable")) {
			bzCountStr = "" + Table.get("bzNbr", 0, "BZTable");
			bzDirectionStr = Table.getString("bzDir", 0, "BZTable");
			bzSizeStr = "" + Table.get("bzSize", 0, "BZTable");
			reportResultStr = reportResultStr + "||Border zones||" + bzCountStr + " zone(s) of " + bzSizeStr + " (unit of the images), direction: " + bzDirectionStr;
		}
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
		reportResultStr = "";
		if (isReportCorrection) {
			correctedStr = reportCorrectedStr;
			if (correctedStr == "") correctedStr = "none";
			reportResultStr = "||Images corrected||" + correctedStr;
		} else {
			writeZoiSettingsToReport();
		}
		if (reportDeletedStr != "") reportResultStr = reportResultStr + "||ZOI deleted (to be defined again)||" + reportDeletedStr;
		durationSecInt = round((getTime() - reportStartTimeNum) / 1000);
		pixelSizeStr = getReportPixelSizeText();
		pixelResultStr = "";
		if (pixelSizeStr != "") pixelResultStr = "||Pixel size||" + pixelSizeStr;
		runMacro(utilsDir + "writeAnalysisReport.ijm", "end||" + reportParentDir + "||" + statusStr + "||" + reportCountLabelStr + "||" + reportDoneInt + "||" +
				 reportTotalInt + "||" + durationSecInt + pixelResultStr + reportResultStr);
		reportParentDir = "";
	}
}
