/**
 * @name        Interactive_segmentation_(grayscale)
 * @location    Fiji/plugins/Zone_Analyzer/SOI_segmentation/
 * @description Script of the Zone Analyzer menu used to define the Signals Of Interest (SOI) of grayscale images
 *              (one or several channels). Each chosen channel is segmented with runInteractiveSegmentation
 *              (brightness, subtract background and blur, threshold, analyze particles):
 *                - setup mode: the settings of each channel are defined/checked on images opened one after the
 *                  other (random image or chosen image); the SOI are not saved
 *                - segmentation: the saved settings are applied to all images and the SOI are saved
 *
 * @usage       Plugins > Zone Analyzer > SOI segmentation > Interactive segmentation (grayscale)
 *                1. Choose the folder containing the images, whether a specific image is used to set up the
 *                   settings, and whether you start with the setup mode.
 *                2. Choose the channels to segment.
 *                3. Setup mode: define the settings of each channel, image after image.
 *                4. Segmentation of all images.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      SOI/<imgTitle>/<nameChannel>.zip : SOI of each channel (or <nameChannel>_abs.txt if no signal)
 *              za_setting/SOI/thresholdSetting.csv : segmentation settings of each channel
 *              za_setting/SOI/usedChannels.csv : channels chosen for the segmentation
 *              HOW_TO_CITE.txt
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Input folder and options
//    2.2 Channels to segment
//    2.3 Setup mode
//    2.4 Segmentation of all images
// 3. Functions

var macroNameStr = "Interactive_segmentation_(grayscale)"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;
var imgDir, parentDir, settingDir, soiSettingDir, soiDir;
var imgArray, nameChannelArray, colorChannelArray, usedChannelArray;
var initChannelsInt, initSlicesInt, initFramesInt, refImgTitleStr;

macro "Interactive_segmentation_(grayscale)" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	retStr = runMacro(coreDir + "setupEnvironment.ijm", "Interactive segmentation (grayscale)");
	print("call: Interactive_segmentation_(grayscale)");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
	run("Set Measurements...", "area redirect=None decimal=3");

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Input folder and options
	Dialog.create("Choose Directory");
	Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
	Dialog.addDirectory("Folder containing the images:", "");
	Dialog.addCheckbox("Open a specific image to set up the threshold", false);
	Dialog.addMessage("If not checked, a random image of the folder is used to set up the threshold.");
	Dialog.addMessage("");
	Dialog.addCheckbox("Start with the setup mode", true);
	Dialog.addMessage("The setup mode is used to fine-tune the segmentation settings on different images, without saving the SOI.");
	Dialog.addMessage("After the first image, other images of the same folder are opened to check/modify the settings.");
	Dialog.show();

	imgDir = Dialog.getString();
	isRefImgUsed = Dialog.getCheckbox();
	isSetupMode = Dialog.getCheckbox();
	if (imgDir == "") stopMacro("Please select the folder containing the images.");
	if (!endsWith(imgDir, "/") && !endsWith(imgDir, "\\")) imgDir = imgDir + "/";
	print("Directory containing the images: " + imgDir);

	retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||Interactive_segmentation_(grayscale)||imagej");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

	parentDir = File.getParent(imgDir) + "/";
	settingDir = parentDir + "za_setting/";
	soiSettingDir = settingDir + "SOI/";
	soiDir = parentDir + "SOI/";
	imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
	print("Number of images detected: " + imgArray.length);
	loadGeneralSetting();
	if (nameChannelArray[0] == "RGB") stopMacro("The images of this project are RGB images.\nPlease use 'Interactive segmentation (RGB)'.");

	//------------------------------------------------------------
	// 2.2 Channels to segment
	// For each channel, number of images already segmented (SOI folder > one sub-folder per image > one file per channel)
	countMessageStr = "Number of images already segmented for each channel:";
	for (c = 0; c < nameChannelArray.length; c++) {
		countInt = 0;
		for (i = 0; i < imgArray.length; i++) {
			if (isSoiSaved(imgArray[i], nameChannelArray[c])) countInt++;
		}
		countMessageStr = countMessageStr + "\n" + nameChannelArray[c] + ": " + countInt + " out of " + imgArray.length;
	}
	print(countMessageStr);
	usedChannelsStr = runMacro(coreDir + "selectChannels.ijm", soiSettingDir + "||" + String.join(nameChannelArray, ",") + "||no||" + countMessageStr);
	if (isStopRequested(usedChannelsStr)) stopFromCalledMacro(usedChannelsStr);
	usedChannelArray = split(usedChannelsStr, ",");

	//------------------------------------------------------------
	// 2.3 Setup mode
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
			Dialog.addMessage("You have defined the settings to segment " + usedChannelArray.length + " channel(s).");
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
	// 2.4 Segmentation of all images
	print("~~~~~~~~~~~~~~~~~~~~~");
	print("Start segmentation");
	for (i = 0; i < imgArray.length; i++) {
		run("Close All");
		print("~~~~~~~~~~~~~~~~~~~~~");
		print("Open image n" + (i + 1) + ": " + imgArray[i]);
		imgTitle = runMacro(utilsDir + "openImage.ijm", imgDir + imgArray[i]);
		if (isStopRequested(imgTitle)) stopFromCalledMacro(imgTitle);
		runMacro(utilsDir + "ensureDirectory.ijm", imgTitle + "||" + soiDir);
		retStr = performSegmentation(i, imgTitle, "batch");
		if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
		print((i + 1) + " out of " + imgArray.length + " segmented");
	}
	print("All images were processed");
	runMacro(utilsDir + "closeAllWindows.ijm");
	showMessage("Zone Analyzer", "Congratulations! All images were segmented.");

	//===========================================================//
	// 3. Functions

	function performSegmentation(imgIndexInt, imgTitle, modeStr) {
		// Split the channels, rename each used channel with the name of the marker and segment it.
		// Batch mode: the SOI are saved. Return "ok", "stop macro" or "[aborted]".
		selectImage(imgTitle);
		if (!checkDimensionImg(imgIndexInt, imgTitle)) return "stop macro";
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		if (channelsInt > 1) run("Split Channels");

		for (c = 0; c < nameChannelArray.length; c++) {
			if (channelsInt > 1) channelTitleStr = "C" + (c + 1) + "-" + imgTitle;
			else channelTitleStr = imgTitle;

			if (!isInArray(nameChannelArray[c], usedChannelArray)) {
				print(nameChannelArray[c] + " was NOT selected for segmentation");
				close(channelTitleStr);
				continue;
			}

			print("//-------------------//");
			print(nameChannelArray[c] + " was selected for segmentation");
			selectImage(channelTitleStr);
			rename(nameChannelArray[c]);
			setChannelColor(colorChannelArray[c]);
			retStr = runMacro(coreDir + "runInteractiveSegmentation.ijm", nameChannelArray[c] + "||" + soiSettingDir + "||" + modeStr + "||" +
							  "brightness,sbb,threshold,analyzeParticle||Open Next Image/Channel");
			if (isStopRequested(retStr)) return retStr;

			if (modeStr == "batch") saveSoi(imgTitle, nameChannelArray[c]);
			print(nameChannelArray[c] + " processed");
			close(nameChannelArray[c] + "_*");
			close(nameChannelArray[c]);
			close("Mask");
		}
		return "ok";
	}

	function saveSoi(imgTitle, nameChannel) {
		// Save the ROIs of the ROI Manager as SOI of the channel. The ROI Manager cannot save an empty list:
		// the absence of signal is saved as an empty text file <nameChannel>_abs.txt
		imgSoiDir = soiDir + imgTitle + "/";
		if (roiManager("count") == 0) {
			File.saveString("", imgSoiDir + nameChannel + "_abs.txt");
			if (File.exists(imgSoiDir + nameChannel + ".zip")) File.delete(imgSoiDir + nameChannel + ".zip");
			print("No SOI for " + nameChannel + ": " + nameChannel + "_abs.txt saved");
		} else {
			roiManager("deselect");
			roiManager("save", imgSoiDir + nameChannel + ".zip");
			if (File.exists(imgSoiDir + nameChannel + "_abs.txt")) File.delete(imgSoiDir + nameChannel + "_abs.txt");
			print(roiManager("count") + " SOI saved in " + imgSoiDir);
		}
		roiManager("reset");
	}

	function isSoiSaved(imgTitle, nameChannel) {
		// 1 if the SOI of the channel was saved for the image
		imgSoiDir = soiDir + imgTitle + "/";
		if (File.exists(imgSoiDir + nameChannel + ".zip")) return 1;
		if (File.exists(imgSoiDir + nameChannel + "_abs.txt")) return 1;
		return 0;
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

	function isInArray(valueStr, inputArray) {
		// Return 1 if valueStr is an element of inputArray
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
			print("Segmentation stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		print("Interactive_segmentation_(grayscale) stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}
}
