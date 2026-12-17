/**
 * @name        Interactive_segmentation_(grayscale)
 * @location    Fiji/macros/za_library/SOI_Segmentation/
 * @description Script used to define the Signals Of Interest (SOI) of grayscale images
 *              (one or several channels). Each chosen channel is segmented with runInteractiveSegmentation
 *              (brightness, subtract background and blur, threshold, analyze particles):
 *                - setup mode: the settings of each channel are defined/checked on images opened one after the
 *                  other (random image or chosen image); the SOI are not saved. The channels are displayed in gray
 *                  (easier to segment); the first line of each dialog names the channel, in its color.
 *                - segmentation: the saved settings are applied to all images and the SOI are saved. The batch mode
 *                  of ImageJ is used (images not displayed: faster). The macros called during the batch mode must be
 *                  batch-safe (no "return" inside a block, see docs/known-bugs.qmd, section 3).
 *
 * @usage       Called by Plugins > Zone Analyzer > SOI segmentation > Interactive segmentation when the images of the project are
 *              grayscale images (general_setting.csv). The script of the menu does step 1 and initializes the project:
 *              runMacro(getDirectory("macros") + "za_library/SOI_Segmentation/Interactive_Segmentation_(Grayscale).ijm", imgDir + "||" + isRefImgUsed + "||" + isSetupMode);
 *                1. Choose the folder containing the images, whether a specific image is used to set up the
 *                   settings, and whether you start with the setup mode.
 *                2. Choose the channels to segment.
 *                3. Setup mode: define the settings of each channel, image after image.
 *                4. Segmentation of all images.
 *
 * @param imgDir        folder containing the images
 * @param isRefImgUsed  1: a specific image is chosen by the user to set up the settings; 0: random image
 * @param isSetupMode   1: start with the setup mode; 0: segmentation with the saved settings
 *
 * @return      nothing
 *
 * @output      SOI/<imgTitle>/<nameChannel>.zip : SOI of each channel (or <nameChannel>_abs.txt if no signal)
 *              za_setting/SOI/thresholdSetting.csv : segmentation settings of each channel
 *              za_setting/SOI/usedChannels.csv : channels chosen for the segmentation
 *              HOW_TO_CITE.txt
 *              ANALYSIS_LOG.md : entry of the segmentation (versions, parameters, settings, result)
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
var imgArray, nameChannelArray, colorChannelArray, textColorArray, usedChannelArray;
var initChannelsInt, initSlicesInt, initFramesInt, refImgTitleStr;
var logParentDir = "";   // analysis log: project folder ("" when no entry is open)
var logDoneInt, logTotalInt, logStartTimeNum; // analysis log: images processed, images to process, start (ms)
var logCountLabelStr = "Images segmented"; // analysis log: label of the number of images processed
var logResultStr = "";   // analysis log: other results ("||name||value||...")
var logPixelSizeArray, logPixelCountArray, logPixelImagesArray; // analysis log: pixel sizes, number and names of their images
var logPixelSizeStr = "";  // analysis log: pixel size of the current image (readLogPixelSize)

macro "Interactive_segmentation_(grayscale)" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	print("call: Interactive_segmentation_(grayscale)");
	run("Set Measurements...", "area redirect=None decimal=3");

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Input folder and options: chosen in the script of the menu, which also initialized the project
	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length != 3) exit("Interactive_segmentation_(grayscale) is run by Plugins > Zone Analyzer > SOI segmentation > Interactive segmentation");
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
	imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
	print("Number of images detected: " + imgArray.length);
	loadGeneralSetting();
	if (nameChannelArray[0] == "RGB") stopMacro("The images of this project are RGB images (general_setting.csv): this script is for grayscale images.");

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
	// 2.4 Segmentation of all images (batch mode of ImageJ: the images are not displayed)
	// Analysis log: parameters and settings applied to all images
	logChannelsStr = String.join(usedChannelArray, ", ");
	paramStr = "Channels segmented||" + logChannelsStr + "||Steps||brightness, subtract background and blur, threshold, analyze particles" +
			   "||SOI saved in||`SOI/<image>/<channel>.zip`";
	startAnalysisLog(imgDir, "SOI segmentation - Interactive segmentation", "imagej", imgArray.length, paramStr);
	logChannelsStr = String.join(usedChannelArray, ",");
	addLogSetting("Segmentation settings", soiSettingDir + "thresholdSetting.csv", "channel", logChannelsStr);

	print("~~~~~~~~~~~~~~~~~~~~~");
	print("Start segmentation");
	// Batch mode: the ROI Manager window must be open first (otherwise each macro uses its own hidden ROI Manager),
	// and the images are opened here with open() (an image opened by another macro cannot be selected)
	run("Close All");
	runMacro(utilsDir + "setROIManagerLocation.ijm");
	File.makeDirectory(soiDir);
	setBatchMode(true);
	for (i = 0; i < imgArray.length; i++) {
		run("Close All");
		print("~~~~~~~~~~~~~~~~~~~~~");
		print("Open image n" + (i + 1) + ": " + imgArray[i]);
		if (!File.exists(imgDir + imgArray[i])) stopMacro("Image not found:\n" + imgDir + imgArray[i]);
		open(imgDir + imgArray[i]);
		imgTitle = getTitle();
		File.makeDirectory(soiDir + imgTitle + "/");
		selectImage(imgTitle);
		readLogPixelSize(); // analysis log
		retStr = performSegmentation(i, imgTitle, "batch");
		if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
		logDoneInt = i + 1;
		addLogPixelSize(imgTitle);
		print((i + 1) + " out of " + imgArray.length + " segmented");
		showProgress(i + 1, imgArray.length);
	}
	setBatchMode(false);
	print("All images were processed");
	endAnalysisLog("completed");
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
			run("Grays"); // display only: the channels are segmented in gray (the first line of the dialogs has its color)
			retStr = runMacro(coreDir + "runInteractiveSegmentation.ijm", nameChannelArray[c] + "||" + soiSettingDir + "||" + modeStr + "||" +
							  "brightness,sbb,threshold,analyzeParticle||Open Next Image/Channel||Channel: " + nameChannelArray[c] + "||" +
							  textColorArray[c]);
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
		// Color of the name of each channel in the dialogs (first line)
		textColorArray = newArray(nameChannelArray.length);
		for (c = 0; c < nameChannelArray.length; c++) {
			textColorArray[c] = runMacro(utilsDir + "getChannelTextColor.ijm", colorChannelArray[c]);
		}
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Channels: ");
		Array.print(nameChannelArray);
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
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
			endAnalysisLog("aborted");
			print("Segmentation stopped: a called macro ended with an error, or a dialog was cancelled.");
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
		print("Interactive_segmentation_(grayscale) stopped. " + messageStr);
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

	function addLogSetting(titleStr, tablePath, keyColumnStr, keepValuesStr) {
		// Write a settings file (.csv) in the entry of this run (keyColumnStr / keepValuesStr: "-" for none / all rows)
		if (logParentDir == "") return;
		runMacro(utilsDir + "writeAnalysisLog.ijm", "setting||" + logParentDir + "||" + titleStr + "||" + tablePath + "||" + keyColumnStr + "||" +
				 keepValuesStr);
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
