/**
 * @name        Interactive_Segmentation
 * @location    Fiji/plugins/Zone_Analyzer/SOI_Segmentation/
 * @description Script of the Zone Analyzer menu used to define the Signals Of Interest (SOI) with a threshold, set up
 *              interactively (setup mode) then applied to all the images. The type of the images of the project
 *              (general_setting.csv) chooses the script that is run:
 *                - grayscale images: za_library/SOI_Segmentation/Interactive_Segmentation_(Grayscale).ijm
 *                  (one or several channels: brightness, subtract background and blur, threshold, analyze particles)
 *                - RGB images: za_library/SOI_Segmentation/Interactive_Segmentation_(RGB).ijm
 *                  (one or several markers: color correction, brightness, subtract background and blur, RGB threshold,
 *                  analyze particles)
 *
 * @usage       Plugins > Zone Analyzer > SOI segmentation > Interactive segmentation
 *                1. Choose the folder containing the images, whether a specific image is used to set up the
 *                   settings, and whether you start with the setup mode.
 *                2. The project is initialized (new project: names and colors of the channels), then the script of
 *                   the type of images is run.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      see Interactive_Segmentation_(Grayscale) and Interactive_Segmentation_(RGB)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Input folder and options
//    2.2 Type of the images and script to run
// 3. Functions

var macroNameStr = "Interactive_Segmentation"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;

macro "Interactive_Segmentation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";
	segmentationDir = getDirectory("macros") + "za_library/SOI_Segmentation/";

	retStr = runMacro(coreDir + "setupEnvironment.ijm", "Interactive segmentation");
	print("call: Interactive_Segmentation");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Input folder and options
	Dialog.create("Interactive Segmentation");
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

	retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||Interactive_Segmentation||imagej");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

	//------------------------------------------------------------
	// 2.2 Type of the images (general_setting.csv) and script to run
	settingDir = File.getParent(imgDir) + "/za_setting/";
	isRgb = isRgbProject(settingDir);
	if (isRgb) scriptNameStr = "Interactive_Segmentation_(RGB)";
	else scriptNameStr = "Interactive_Segmentation_(Grayscale)";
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
			print("Interactive_Segmentation stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		print("Interactive_Segmentation stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}
}
