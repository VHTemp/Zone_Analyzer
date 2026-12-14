/**
 * @name        ZOI_segmentation
 * @location    Fiji/plugins/Zone_Analyzer/
 * @description Script of the Zone Analyzer menu used to define the Zones Of Interest (ZOI) of the images, with one of
 *              the segmenters of za_library/ZOI_Segmenter_helper/ (Whole-tissue, Remote-Injury, Border-Zone-From-Wound...),
 *              or to check and correct the ZOI previously defined.
 *
 * @usage       Plugins > Zone Analyzer > ZOI segmentation
 *                1. Choose the folder containing the images (or a specific image) and what you want to do:
 *                     - Define New Zones Of Interest: choose a segmenter and the channels used to see the zones;
 *                       all the images without ZOI for this segmenter are segmented one after the other.
 *                     - Check And Correct Zones Of Interest: the images are opened one after the other with their
 *                       ZOI, which can be corrected. The session can be continued later.
 *                2. Follow the instructions of the dialogs.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      ZOI/<segmenter>/<imgTitle>.zip : ZOI of each image
 *              za_setting/ZOI/<segmenter>/usedChannels.csv : channels used to define the ZOI
 *              za_setting/ZOI/<segmenter>/lastCheckedImgIndex.txt : last image checked (Check And Correct)
 *              za_setting/ZOI/<segmenter>/thresholdSetting.csv : segmentation settings (some segmenters)
 *              HOW_TO_CITE.txt
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Input folder / image and action
//    2.2 Define new Zones Of Interest
//    2.3 Check and correct Zones Of Interest
// 3. Functions
//    3.1 Project
//    3.2 Define new Zones Of Interest
//    3.3 Check and correct Zones Of Interest
//    3.4 Tools

var macroNameStr = "ZOI_segmentation"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, segmenterDir;
var imgDir, parentDir, settingDir, zoiRootDir, specificImgPath;
var imgArray, nameChannelArray, isSingleImg;
var lastCheckedImgInt;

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
	// 2.1 Input folder / image and action
	Dialog.create("ZOI Segmentation");
	Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
	Dialog.addMessage("#### ZOI Segmentation ####");
	Dialog.addMessage("This macro allows you to define Zones Of Interest (ZOI).");
	Dialog.addMessage("");
	Dialog.addDirectory("Select the folder containing the images:", "");
	Dialog.addMessage("OR");
	Dialog.addFile("Select a specific image:", "");
	Dialog.addChoice("What do you want to do?", newArray("Define New Zones Of Interest", "Check And Correct Zones Of Interest"));
	Dialog.show();

	folderDir = Dialog.getString();
	specificImgPath = Dialog.getString();
	actionStr = toLowerCase(Dialog.getChoice());
	if (folderDir == "" && specificImgPath == "") stopMacro("Please select a folder containing the images or a specific image.");
	loadProject(folderDir, specificImgPath);

	//------------------------------------------------------------
	// 2.2 Define new Zones Of Interest
	if (actionStr == "define new zones of interest") actionStr = defineZoi();

	//------------------------------------------------------------
	// 2.3 Check and correct Zones Of Interest
	if (actionStr == "check and correct zones of interest") checkAndCorrectZoi();

	runMacro(utilsDir + "closeAllWindows.ijm");
	print("ZOI segmentation done");

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Project

	function loadProject(folderDir, specificImgPath) {
		// Define the directories and the images from the folder (or the specific image), initialize the project
		// and load the general setting (names of the channels)
		isSingleImg = 0;
		if (specificImgPath != "") isSingleImg = 1;
		if (isSingleImg) {
			imgDir = File.getDirectory(specificImgPath);
			specificImgTitle = File.getName(specificImgPath);
		} else {
			imgDir = folderDir;
		}
		if (!endsWith(imgDir, "/") && !endsWith(imgDir, "\\")) imgDir = imgDir + "/";

		retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||ZOI_segmentation||imagej");
		if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

		parentDir = File.getParent(imgDir) + "/";
		settingDir = parentDir + "za_setting/";
		zoiRootDir = parentDir + "ZOI/";

		if (isSingleImg) {
			// The image may have been renamed by initializeProject (spaces replaced by "_")
			if (!File.exists(imgDir + specificImgTitle)) specificImgTitle = replace(specificImgTitle, " ", "_");
			if (!File.exists(imgDir + specificImgTitle)) stopMacro("Image not found:\n" + imgDir + specificImgTitle);
			specificImgPath = imgDir + specificImgTitle;
			imgArray = newArray(specificImgTitle);
		} else {
			imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
		}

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

			// Images that have to be segmented
			toBeAnalyzedArray = newArray();
			if (!isSingleImg) {
				toBeAnalyzedStr = runMacro(coreDir + "findUnprocessedImages.ijm", imgDir + "||" + zoiDir);
				if (isStopRequested(toBeAnalyzedStr)) stopFromCalledMacro(toBeAnalyzedStr);
				if (toBeAnalyzedStr != "") toBeAnalyzedArray = split(toBeAnalyzedStr, "(\\|\\|)");
			} else {
				toBeAnalyzedArray = Array.copy(imgArray);
				if (File.exists(zoiDir + toBeAnalyzedArray[0] + ".zip")) {
					Dialog.create("Warning");
					Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
					Dialog.addMessage("The image you want to segment has already been segmented with " + segmenterStr + ".");
					Dialog.addMessage("If you continue, the previous segmentation will be replaced by the new one.");
					Dialog.addChoice("What do you want to do?", newArray("Continue", "Stop Macro"));
					Dialog.show();
					if (toLowerCase(Dialog.getChoice()) != "continue") stopMacro("Macro stopped by the user");
				}
			}
			imgCountDownInt = toBeAnalyzedArray.length;
			print("Number of images to segment: " + imgCountDownInt);
			print("-------------------------------------------");

			if (imgCountDownInt == 0) {
				showMessage("Zone Analyzer", "All images were segmented with " + segmenterStr + ".\n" +
							"To define the ZOI again, delete them in " + zoiDir + "\nor use 'Check And Correct Zones Of Interest'.");
			} else if (!isSingleImg && imgCountDownInt < imgArray.length) {
				Dialog.create("Segmentation");
				Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
				Dialog.addMessage(imgCountDownInt + " images left to segment (out of " + imgArray.length + ") with " + segmenterStr + ".");
				Dialog.addChoice("What do you want to do?", newArray("Continue", "Stop Macro"));
				Dialog.show();
				if (toLowerCase(Dialog.getChoice()) != "continue") stopMacro("Macro stopped by the user");
			}

			// Segmentation of each image
			for (i = 0; i < toBeAnalyzedArray.length; i++) {
				print("");
				print("-----------------------------------------------------------------------");
				print(imgCountDownInt + " images left to segment (out of " + imgArray.length + ")");
				actionStr = segmentImage(toBeAnalyzedArray[i], segmenterStr, zoiDir, usedChannelArray);
				if (isStopRequested(actionStr)) stopFromCalledMacro(actionStr);
				imgCountDownInt--;
			}

			// What to do next?
			if (!isSingleImg) {
				Dialog.create("All Images Were Segmented!");
				Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
				Dialog.addMessage("Congratulations! All images were segmented with " + segmenterStr + "!");
				Dialog.addChoice("What do you want to do?", newArray("Continue With Another Segmenter", "Continue With The Same Segmenter",
								 "Check And Correct Zones Of Interest", "Stop Macro"));
				Dialog.show();
				nextActionStr = toLowerCase(Dialog.getChoice());
			} else {
				Dialog.create("Image Segmented!");
				Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
				Dialog.addMessage("Congratulations! The image was segmented!");
				Dialog.addChoice("What do you want to do?", newArray("Continue With Another Segmenter", "Continue With The Same Segmenter",
								 "Check And Correct Zones Of Interest", "Stop Macro"));
				Dialog.addMessage("");
				Dialog.addFile("Select a specific image:", specificImgPath);
				Dialog.addMessage("Note: the last image is selected by default.");
				Dialog.show();
				nextActionStr = toLowerCase(Dialog.getChoice());
				newImgPath = Dialog.getString();
				if (newImgPath != "" && newImgPath != specificImgPath) loadProject("", newImgPath);
			}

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

		// Check whether the correction was already started (index of the last image checked in lastCheckedImgIndex.txt)
		lastCheckedImgInt = 0;
		if (!isSingleImg && File.exists(indexPath)) {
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
				actionStr = runMacro(coreDir + "correctZoi.ijm", "next,redraw,combine,remove,delete,previous,stop||" + imgTitle + "||" + zoiDir);
				if (actionStr == "[aborted]") stopFromCalledMacro(actionStr); // error: windows left open
				if (!isSingleImg) File.saveString("" + lastCheckedImgInt, indexPath);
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
			print("ZOI_segmentation stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		print("ZOI_segmentation stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}
}
