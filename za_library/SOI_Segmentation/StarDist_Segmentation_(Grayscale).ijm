/**
 * @name        StarDist_Segmentation_(Grayscale)
 * @location    Fiji/macros/za_library/SOI_Segmentation/
 * @description Script used to define the Signals Of Interest (SOI) of grayscale images (one or several channels) with
 *              StarDist 2D, a deep learning method that detects objects with a star-convex shape (nuclei, cells).
 *              Each chosen channel is segmented with runInteractiveSegmentation in 4 steps: brightness, subtract
 *              background and blur (optional preprocessing: without change, the image is not modified), StarDist
 *              (runInteractiveStarDist), with its own model, then Analyze Particles (filter of the objects detected:
 *              size, circularity, edges). The channels are displayed in gray; the first line of each dialog names the
 *              channel, in its color:
 *                - setup mode: the model and the settings of each channel are defined/checked on images opened one
 *                  after the other (random image or chosen image); the result of new settings is shown next to the
 *                  result of the previous settings (synchronized windows); the SOI are not saved
 *                - segmentation: the saved settings are applied to the images and the SOI are saved
 *              All the channels of an image are segmented, then the next image is opened.
 *              The models are the 2 models of the StarDist plugin trained on fluorescence images (Versatile
 *              (fluorescent nuclei), DSB 2018) and the models added by the user to the folder of the StarDist models
 *              for grayscale images, shared by all the projects (by default Fiji.app/za_models/StarDist/grayscale/,
 *              outside za_library/: kept when Zone Analyzer is updated; see manageStarDistModels). RGB images are
 *              segmented with StarDist_Segmentation_(RGB).
 *
 * @usage       Called by Plugins > Zone Analyzer > SOI segmentation > StarDist segmentation when the images of the project are
 *              grayscale images (general_setting.csv). The script of the menu does step 1 and initializes the project:
 *              runMacro(getDirectory("macros") + "za_library/SOI_Segmentation/StarDist_Segmentation_(Grayscale).ijm", imgDir + "||" + isRefImgUsed + "||" + isSetupMode);
 *                1. Choose the folder containing the images, whether a specific image is used to set up StarDist,
 *                   and whether you start with the setup mode (script of the menu).
 *                2. Check the StarDist models: add a model (.zip exported for Fiji) or change the folder of the models.
 *                3. Choose the channels to segment and the name of their SOI (default: <channel>_StarDist; a name
 *                   already linked to another channel in za_setting/SOI/soi_channel.csv is refused).
 *                4. Setup mode: for each channel, set up the brightness, the subtraction of the background and the
 *                   blur, then the model and the settings of StarDist; move on, or go back to a step.
 *                5. Segmentation of the images (only the images not segmented yet, or all images again).
 *
 * @param imgDir        folder containing the images
 * @param isRefImgUsed  1: a specific image is chosen by the user to set up the settings; 0: random image
 * @param isSetupMode   1: start with the setup mode; 0: segmentation with the saved settings
 *
 * @return      nothing
 *
 * @output      SOI/<imgTitle>/<SOI name>.zip : SOI of each channel (or <SOI name>_abs.txt if no object)
 *              za_setting/SOI/StarDist/starDistSetting.csv : StarDist settings of each channel
 *              za_setting/SOI/StarDist/thresholdSetting.csv : brightness, background and blur settings of each channel
 *              za_setting/SOI/StarDist/usedChannels.csv : channels chosen for the segmentation
 *              za_setting/SOI/soi_channel.csv : channel of each SOI (see utils/soiChannel)
 *              <folder of the StarDist models>/grayscale/<model>.zip (+ <model>_thresholds.json) : models added by the user
 *              how_to_cite.txt
 *              analysis_report.md : entry of the segmentation (versions, parameters, settings, result)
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
//    3.1 Channels and SOI
//    3.2 Segmentation
//    3.3 Tools
//    3.4 Analysis report

var macroNameStr = "StarDist_Segmentation_(Grayscale)"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;
var imgDir, parentDir, settingDir, soiSettingDir, soiDir, starDistSettingDir, modelDir;
var imgArray, nameChannelArray, colorChannelArray, textColorArray, usedChannelArray, soiNameArray;
var initChannelsInt, initSlicesInt, initFramesInt, refImgTitleStr, isOverwritten;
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

macro "StarDist_Segmentation_(Grayscale)" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	print("call: StarDist_Segmentation_(Grayscale)");
	run("Set Measurements...", "area redirect=None decimal=3");

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Input folder and options: chosen in the script of the menu, which also initialized the project
	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length != 3) exit("StarDist_Segmentation_(Grayscale) is run by Plugins > Zone Analyzer > SOI segmentation > StarDist segmentation");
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
	imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
	print("Number of images detected: " + imgArray.length);
	if (imgArray.length == 0) stopMacro("No image found in " + imgDir);
	loadGeneralSetting();
	if (nameChannelArray[0] == "RGB") stopMacro("The images of this project are RGB images (general_setting.csv): this script is for grayscale images.");

	//------------------------------------------------------------
	// 2.2 StarDist models (folder za_models/StarDist/grayscale/, created with rgb/ the first time StarDist is used)
	modelDir = runMacro(coreDir + "manageStarDistModels.ijm", "grayscale");
	if (isStopRequested(modelDir)) stopFromCalledMacro(modelDir);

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
				File.setDefaultDir(imgDir); // the file browser opens in the image folder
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

	// Analysis report: parameters and settings applied to all images
	imagesStr = "images not segmented yet";
	if (isOverwritten) imagesStr = "all images again (SOI replaced)";
	soiPairStr = "";
	for (c = 0; c < usedChannelArray.length; c++) {
		if (c > 0) soiPairStr = soiPairStr + ", ";
		soiPairStr = soiPairStr + usedChannelArray[c] + " -> " + soiNameArray[c];
	}
	reportModelDir = replace(modelDir, "\\\\", "/");
	paramStr = "Channels segmented (SOI)||" + soiPairStr + "||Images selected||" + imagesStr +
			   "||Steps||brightness, subtract background and blur, StarDist, analyze particles (filter of the objects)" +
			   "||Folder of the StarDist models||`" + reportModelDir + "`||SOI saved in||`SOI/<image>/<SOI name>.zip`";
	startAnalysisReport(imgDir, "SOI segmentation - StarDist segmentation", "imagej,stardist", toBeAnalyzedArray.length, paramStr);
	reportChannelsStr = String.join(usedChannelArray, ",");
	addReportSetting("StarDist settings", starDistSettingDir + starDistTableStr, "channel", reportChannelsStr);
	addReportSetting("Settings of the preparation (brightness, background, blur) and of the filter of the objects (analyze particles)",
				  starDistSettingDir + "thresholdSetting.csv", "channel", reportChannelsStr);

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
		retStr = performSegmentation(i, imgTitle, "batch");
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
	// 3.1 Channels and SOI

	function getDefaultSoiName(nameChannel) {
		// Name of the SOI of the channel used last time (starDistSetting.csv), otherwise <channel>_StarDist
		savedNameStr = getSavedSetting(starDistTableStr, nameChannel, "soiName");
		if (savedNameStr != "") return savedNameStr;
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
			Dialog.addMessage("Each SOI is linked to its channel (za_setting/SOI/soi_channel.csv: image shown in Colocalization\n" +
							  "analysis). A name <channel>_StarDist also gives the color of the channel in Segmentation Viewer.\n" +
							  "A name already linked to another channel (Weka class, other SOI) cannot be used.");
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
		// Channel of each SOI, read by Colocalization analysis (za_setting/SOI/soi_channel.csv, see utils/soiChannel)
		for (c = 0; c < usedChannelArray.length; c++) {
			retStr = runMacro(utilsDir + "soiChannel.ijm", "set||" + settingDir + "||" + soiNameArray[c] + "||" + usedChannelArray[c] + "||StarDist segmentation");
		}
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
			// A name of SOI is linked to one channel only (za_setting/SOI/soi_channel.csv, see utils/soiChannel)
			linkedChannelStr = runMacro(utilsDir + "soiChannel.ijm", "get||" + settingDir + "||" + soiNameArray[c]);
			if (linkedChannelStr != "" && linkedChannelStr != usedChannelArray[c]) {
				linkTextStr = "the channel " + linkedChannelStr;
				if (linkedChannelStr == "none") linkTextStr = "several channels";
				return "'" + soiNameArray[c] + "' is already the name of a SOI that comes from " + linkTextStr + "\n" +
					   "(za_setting/SOI/soi_channel.csv). A name of SOI is linked to one channel only:\n" +
					   "please choose another name for the SOI of " + usedChannelArray[c] + ".";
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
			run("Grays"); // display only: the channels are segmented in gray (the first line of the dialogs has its color)
			// Steps: brightness, subtract background and blur, StarDist, analyze particles (filter of the objects)
			stepsStr = "brightness,sbb,stardist,analyzeParticle";
			retStr = runMacro(coreDir + "runInteractiveSegmentation.ijm", nameChannelArray[c] + "||" + starDistSettingDir + "||" + modeStr + "||" +
							  stepsStr + "||Open Next Image/Channel||Channel: " + nameChannelArray[c] + "||" + textColorArray[c] + "||" +
							  soiNameStr + "||" + modelDir);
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
			endAnalysisReport("aborted");
			print("StarDist segmentation (grayscale) stopped: a called macro ended with an error, or a dialog was cancelled.");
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
		print("StarDist_Segmentation_(Grayscale) stopped. " + messageStr);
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
