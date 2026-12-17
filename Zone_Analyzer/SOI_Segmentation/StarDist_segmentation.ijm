/**
 * @name        StarDist_Segmentation
 * @location    Fiji/plugins/Zone_Analyzer/SOI_Segmentation/
 * @description Script of the Zone Analyzer menu used to define the Signals Of Interest (SOI) with StarDist 2D, a deep
 *              learning method that detects objects with a star-convex shape (nuclei, cells). The type of the images
 *              of the project (general_setting.csv) chooses the script that is run:
 *                - grayscale images: za_library/SOI_Segmentation/StarDist_Segmentation_(Grayscale).ijm
 *                  (one model per channel; models trained on fluorescence images, za_models/StarDist/grayscale/)
 *                - RGB images: za_library/SOI_Segmentation/StarDist_Segmentation_(RGB).ijm
 *                  (one model per marker; color correction, brightness, subtract background and blur, then StarDist;
 *                  models trained on histology images, za_models/StarDist/rgb/)
 *              Requires the update sites CSBDeep, StarDist and TensorFlow.
 *
 * @usage       Plugins > Zone Analyzer > SOI segmentation > StarDist segmentation
 *                1. Choose the folder containing the images, whether a specific image is used to set up the
 *                   settings, and whether you start with the setup mode.
 *                2. The project is initialized (new project: names and colors of the channels), then the script of
 *                   the type of images is run.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      see StarDist_Segmentation_(Grayscale) and StarDist_Segmentation_(RGB)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Input folder and options
//    2.2 Type of the images and script to run
// 3. Functions

var macroNameStr = "StarDist_Segmentation"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;

macro "StarDist_Segmentation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";
	segmentationDir = getDirectory("macros") + "za_library/SOI_Segmentation/";

	retStr = runMacro(coreDir + "setupEnvironment.ijm", "StarDist segmentation||StarDist 2D,Command From Macro");
	print("call: StarDist_Segmentation");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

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

	retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||StarDist_Segmentation||imagej,stardist");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

	//------------------------------------------------------------
	// 2.2 Type of the images (general_setting.csv) and script to run
	settingDir = File.getParent(imgDir) + "/za_setting/";
	isRgb = isRgbProject(settingDir);
	if (isRgb) scriptNameStr = "StarDist_Segmentation_(RGB)";
	else scriptNameStr = "StarDist_Segmentation_(Grayscale)";
	print("Type of the images of the project: " + scriptNameStr);
	runMacro(segmentationDir + scriptNameStr + ".ijm", imgDir + "||" + isRefImgUsed + "||" + isSetupMode);

	//===========================================================//
	// 3. Functions

	function isRgbProject(settingDir) {
		// 1 if the images of the project are RGB images (general_setting.csv: the only channel is named "RGB")
		if (!File.exists(settingDir + "general_setting.csv")) stopMacro("general_setting.csv was not found:\n" + settingDir);
		close("general_setting.csv");
		Table.open(settingDir + "general_setting.csv");
		if (!Table.columnExists("nameChannel", "general_setting.csv")) stopMacro("general_setting.csv is corrupted:\n" + settingDir);
		firstChannelStr = Table.getString("nameChannel", 0, "general_setting.csv");
		close("general_setting.csv");
		if (firstChannelStr == "RGB") return 1;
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
			print("StarDist_Segmentation stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		print("StarDist_Segmentation stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}
}
