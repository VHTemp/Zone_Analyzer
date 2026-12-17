/**
 * @name        runInteractiveSubtractBackgroundAndBlur
 * @location    Fiji/macros/za_library/core/
 * @description "Subtract Background and Blur" step of runInteractiveSegmentation.
 *                - setup mode: the user chooses the rolling ball radius and the options of Subtract Background,
 *                  and the sigma of the Gaussian blur; they are applied on a duplicate of the image
 *                - batch mode: the saved values are applied on the image
 *              Subtract Background is performed before blurring. A value of 0 disables the step.
 *
 * @usage       retStr = runMacro(coreDir + "runInteractiveSubtractBackgroundAndBlur.ijm", modeStr + "||" + imgTitleBeforeStr + "||" +
 *                                imgTitleAfterStr + "||" + subtBackgroundSigmaNum + "||" + subtBackgroundOptStr + "||" +
 *                                blurSigmaNum + "||" + possibleActionStr +
 *                                "||" + channelLabelStr + "||" + textColorStr);
 *
 * @param modeStr                 "setup" or "batch"
 * @param imgTitleBeforeStr       title of the input image
 * @param imgTitleAfterStr        title of the image created (setup mode)
 * @param subtBackgroundSigmaNum  rolling ball radius of Subtract Background (pixels, 0 = no subtraction)
 * @param subtBackgroundOptStr    options of Subtract Background: "none" or words among light, create, sliding, disable
 * @param blurSigmaNum            sigma of the Gaussian blur (0 = no blur)
 * @param possibleActionStr       actions proposed to the user, separated by "," ("Next Step: ...,Previous Step: ...")
 * @param channelLabelStr    (optional) first line of the dialogs: name of the channel/marker (e.g. "Channel: DAPI";
 *                           "-": none)
 * @param textColorStr       (optional) color of this line (e.g. "#0000FF", see utils/getChannelTextColor; default: black)
 *
 * @return      setup mode: choice (lower case) || subtBackgroundSigmaNum || subtBackgroundOptStr || blurSigmaNum, or "stop macro"
 *              batch mode: nothing
 *
 * @output      nothing (images are modified)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Setup mode
//    2.2 Batch mode
// 3. Functions

var macroNameStr = "runInteractiveSubtractBackgroundAndBlur"; // name of the macro: shows in the Debug window where the code stopped
var channelLabelStr, textColorStr; // first line of the dialogs: name of the channel/marker, and its color
var subtBackgroundSigmaNum, subtBackgroundOptStr, blurSigmaNum;

macro "runInteractiveSubtractBackgroundAndBlur" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: runInteractiveSubtractBackgroundAndBlur");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 7) exit("runInteractiveSubtractBackgroundAndBlur: 7 arguments expected");
	modeStr = toLowerCase(argArray[0]);
	imgTitleBeforeStr = argArray[1];
	imgTitleAfterStr = argArray[2];
	subtBackgroundSigmaNum = parseFloat(argArray[3]);
	if (isNaN(subtBackgroundSigmaNum)) subtBackgroundSigmaNum = 0;
	subtBackgroundOptStr = toLowerCase(String.trim(argArray[4]));
	if (subtBackgroundOptStr == "") subtBackgroundOptStr = "none";
	blurSigmaNum = parseFloat(argArray[5]);
	if (isNaN(blurSigmaNum)) blurSigmaNum = 0;
	possibleActionArray = split(argArray[6], ",");
	channelLabelStr = "-";
	textColorStr = "black";
	if (argArray.length > 8) {
		channelLabelStr = argArray[7];
		textColorStr = argArray[8];
	}
	possibleActionArray[possibleActionArray.length] = "Stop Macro";

	// Note: a comparison cannot be assigned directly to an array element (arr[0] = a >= 0 -> error)
	subtBackgroundOptArray = newArray(0, 0, 0, 0);
	if (indexOf(subtBackgroundOptStr, "light") >= 0) subtBackgroundOptArray[0] = 1;
	if (indexOf(subtBackgroundOptStr, "create") >= 0) subtBackgroundOptArray[1] = 1;
	if (indexOf(subtBackgroundOptStr, "sliding") >= 0) subtBackgroundOptArray[2] = 1;
	if (indexOf(subtBackgroundOptStr, "disable") >= 0) subtBackgroundOptArray[3] = 1;

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Setup mode
	if (modeStr == "setup") {
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Subtract background / Add blur");
		close(imgTitleAfterStr);
		selectImage(imgTitleBeforeStr);
		run("Select None");
		run("Duplicate...", "title=[" + imgTitleAfterStr + "]");
		runMacro(utilsDir + "setMultipleImagesLocation.ijm");
		selectImage(imgTitleAfterStr);

		Dialog.createNonBlocking("Step: Subtract Background / Add Blur");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		if (channelLabelStr != "-") Dialog.addMessage(channelLabelStr, 14, textColorStr);
		Dialog.addMessage("Subtract the background and/or blur the image.");
		Dialog.addMessage("You can try the settings on the image with the ImageJ menus, then report them below.");
		Dialog.addMessage("----------------------------------------------------------------");
		Dialog.addMessage("Subtract Background: Process > Subtract Background...");
		Dialog.addNumber("Rolling ball radius (pixels, 0 = none):", subtBackgroundSigmaNum);
		Dialog.addCheckboxGroup(2, 2, newArray("Light Background", "Create Background", "Sliding Paraboloid", "Disable Smoothing"), subtBackgroundOptArray);
		Dialog.addMessage("----------------------------------------------------------------");
		Dialog.addMessage("Gaussian Blur: Process > Filters > Gaussian Blur...");
		Dialog.addNumber("Sigma (radius) (0 = none):", blurSigmaNum);
		Dialog.addMessage("----------------------------------------------------------------");
		Dialog.addMessage("Note: Subtract Background is performed before blurring.");
		Dialog.addMessage("");
		Dialog.addRadioButtonGroup("What do you want to do?", possibleActionArray, possibleActionArray.length, 1, possibleActionArray[0]);
		Dialog.show();

		print("Subtract background:");
		subtBackgroundSigmaNum = Dialog.getNumber();
		print("Rolling ball radius: " + subtBackgroundSigmaNum);
		subtBackgroundOptStr = "";
		if (Dialog.getCheckbox()) subtBackgroundOptStr = subtBackgroundOptStr + " light";
		if (Dialog.getCheckbox()) subtBackgroundOptStr = subtBackgroundOptStr + " create";
		if (Dialog.getCheckbox()) subtBackgroundOptStr = subtBackgroundOptStr + " sliding";
		if (Dialog.getCheckbox()) subtBackgroundOptStr = subtBackgroundOptStr + " disable";
		if (subtBackgroundOptStr == "") subtBackgroundOptStr = "none";
		print("Option: " + subtBackgroundOptStr);
		blurSigmaNum = Dialog.getNumber();
		print("Gaussian blur - sigma: " + blurSigmaNum);

		choiceStr = toLowerCase(Dialog.getRadioButton());
		print("Choice is: " + choiceStr);

		if (choiceStr == "stop macro") return "stop macro";

		if (indexOf(choiceStr, "next step") >= 0) {
			// Process the image
			close(imgTitleAfterStr);
			selectImage(imgTitleBeforeStr);
			run("Select None");
			run("Duplicate...", "title=[" + imgTitleAfterStr + "]");
			selectImage(imgTitleAfterStr);
			doSubtractBackgroundAndBlur();
		} else if (indexOf(choiceStr, "previous step") >= 0) {
			print("Go to the previous step");
		} else {
			exit("runInteractiveSubtractBackgroundAndBlur: this choice does not exist: " + choiceStr);
		}
		retStr = choiceStr + "||" + subtBackgroundSigmaNum + "||" + subtBackgroundOptStr + "||" + blurSigmaNum;
		return retStr;
	}

	//------------------------------------------------------------
	// 2.2 Batch mode
	if (modeStr == "batch") {
		print("Step: Subtract background / Add blur...");
		selectImage(imgTitleAfterStr);
		doSubtractBackgroundAndBlur();
	}

	//===========================================================//
	// 3. Functions

	function doSubtractBackgroundAndBlur() {
		// Subtract the background, then blur the current image
		if (subtBackgroundSigmaNum > 0) {
			if (subtBackgroundOptStr == "none") run("Subtract Background...", "rolling=" + subtBackgroundSigmaNum);
			else run("Subtract Background...", "rolling=" + subtBackgroundSigmaNum + " " + String.trim(subtBackgroundOptStr));
		}
		if (blurSigmaNum > 0) run("Gaussian Blur...", "sigma=" + blurSigmaNum);
	}
}
