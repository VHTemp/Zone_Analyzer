/**
 * @name        runInteractiveBrightness
 * @location    Fiji/macros/za_library/core/
 * @description Brightness step of runInteractiveSegmentation.
 *                - setup mode: the user sets the min and max of the display in the B&C window,
 *                  then the LUT is applied on a duplicate of the image
 *                - batch mode: the saved min and max are applied on the image
 *
 * @usage       retStr = runMacro(coreDir + "runInteractiveBrightness.ijm", modeStr + "||" + imgTitleBeforeStr + "||" + imgTitleAfterStr + "||" +
 *                                minBrightnessNum + "||" + maxBrightnessNum + "||" + possibleActionStr +
 *                                "||" + channelLabelStr + "||" + textColorStr);
 *
 * @param modeStr            "setup" or "batch"
 * @param imgTitleBeforeStr  title of the input image
 * @param imgTitleAfterStr   title of the image created (setup mode)
 * @param minBrightnessNum   initial minimum of the display
 * @param maxBrightnessNum   initial maximum of the display
 * @param possibleActionStr  actions proposed to the user, separated by "," ("Next Step: ...,Previous Step: ...")
 * @param channelLabelStr    (optional) first line of the dialogs: name of the channel/marker (e.g. "Channel: DAPI";
 *                           "-": none)
 * @param textColorStr       (optional) color of this line (e.g. "#0000FF", see utils/getChannelTextColor; default: black)
 *
 * @return      setup mode: choice (lower case) || minBrightnessNum || maxBrightnessNum, or "stop macro"
 *              batch mode: nothing
 *
 * @output      nothing (images are modified)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Setup mode
//    2.2 Batch mode

var macroNameStr = "runInteractiveBrightness"; // name of the macro: shows in the Debug window where the code stopped
var channelLabelStr, textColorStr; // first line of the dialogs: name of the channel/marker, and its color

macro "runInteractiveBrightness" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: runInteractiveBrightness");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 6) exit("runInteractiveBrightness: 6 arguments expected");
	modeStr = toLowerCase(argArray[0]);
	imgTitleBeforeStr = argArray[1];
	imgTitleAfterStr = argArray[2];
	minBrightnessNum = parseFloat(argArray[3]);
	maxBrightnessNum = parseFloat(argArray[4]);
	possibleActionArray = split(argArray[5], ",");
	channelLabelStr = "-";
	textColorStr = "black";
	if (argArray.length > 7) {
		channelLabelStr = argArray[6];
		textColorStr = argArray[7];
	}
	possibleActionArray[possibleActionArray.length] = "Stop Macro";

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Setup mode
	if (modeStr == "setup") {
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Set brightness");

		close(imgTitleAfterStr);
		selectImage(imgTitleBeforeStr);
		run("Select None");
		run("Duplicate...", "title=[" + imgTitleAfterStr + "]");
		runMacro(utilsDir + "setMultipleImagesLocation.ijm");
		runMacro(utilsDir + "setBCLocation.ijm");
		selectImage(imgTitleAfterStr);
		if (!isNaN(minBrightnessNum) && !isNaN(maxBrightnessNum)) setMinAndMax(minBrightnessNum, maxBrightnessNum);

		Dialog.createNonBlocking("Brightness Step");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		if (channelLabelStr != "-") Dialog.addMessage(channelLabelStr, 14, textColorStr);
		Dialog.addMessage("Brightness: Image > Adjust > Brightness/Contrast...");
		Dialog.addMessage("In the B&C window, choose the min and the max.");
		Dialog.addMessage("Note: do not click on 'Apply'.");
		Dialog.addRadioButtonGroup("What do you want to do?", possibleActionArray, possibleActionArray.length, 1, possibleActionArray[0]);
		Dialog.show();

		choiceStr = toLowerCase(Dialog.getRadioButton());
		print("Choice is: " + choiceStr);

		if (choiceStr == "stop macro") return "stop macro";

		selectImage(imgTitleAfterStr);
		getMinAndMax(minBrightnessNum, maxBrightnessNum);
		print("Minimal brightness: " + minBrightnessNum);
		print("Maximal brightness: " + maxBrightnessNum);

		if (indexOf(choiceStr, "next step") >= 0) {
			run("Apply LUT");
		} else if (indexOf(choiceStr, "previous step") >= 0) {
			print("Go to the previous step");
		} else {
			exit("runInteractiveBrightness: this choice does not exist: " + choiceStr);
		}
		retStr = choiceStr + "||" + minBrightnessNum + "||" + maxBrightnessNum;
		return retStr;
	}

	//------------------------------------------------------------
	// 2.2 Batch mode
	if (modeStr == "batch") {
		print("Step: Adjust brightness...");
		selectImage(imgTitleBeforeStr);
		if (bitDepth() == 24) {
			// RGB image: setMinAndMax changes the pixel values, but first restores the last snapshot of the image
			// (ColorProcessor.reset): the changes made in place by the previous steps (e.g. color correction) would be
			// lost. It is applied on a copy (without snapshot), which is then copied into the image.
			run("Select None");
			run("Duplicate...", "title=brightness_tmp");
			setMinAndMax(minBrightnessNum, maxBrightnessNum);
			imageCalculator("Copy", imgTitleBeforeStr, "brightness_tmp");
			close("brightness_tmp");
		} else {
			setMinAndMax(minBrightnessNum, maxBrightnessNum);
			run("Apply LUT");
		}
	}
}
