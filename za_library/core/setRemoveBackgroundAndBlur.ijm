// Utils macro from Zone_Analyzer plugin
// Argument required : 
	// mode : either setup or batch or testMode (only during development)
	// imgTitleBefore = Name of the initial image
	// imgTitleAfter = Name of the image created
	// subtBackgroundSigma =  initial sigma for subtract background
	// initSubtBackgroundOptStr =  initial option for subtract background
	// blurSigma =  initial sigma for blur
	// actionArray : first index should contains: "next step: ..." and second index should contains: "previous step: ...";

//Return: 
	// choice : user choice from dialog
	// subtBackgroundSigma : Sigma for subtract background
	// subtBackgroundOptStr : Option for subtract background
	// blurSigma : Sigma for blur
	
macro "setRemoveBackgroundAndBlur" {
	utils = getDirectory("macros") + "/utils/";
	
	arg = getArgument();
	arg = split(arg, "||");
	
	mode = arg[0];
	imgTitleBefore = arg[1];
	imgTitleAfter = arg[2];
	subtBackgroundSigma = arg[3];
	
	initSubtBackgroundOptStr = arg[4];
	subtBackgroundOptArray = newArray(4);
	if (initSubtBackgroundOptStr.contains("light") 	subtBackgroundOptArray[0] = 1;
	else 												subtBackgroundOptArray[0] = 0;
	if (initSubtBackgroundOptStr.contains("create") 	subtBackgroundOptArray[1] = 1;
	else 												subtBackgroundOptArray[1] = 0;
	if (initSubtBackgroundOptStr.contains("sliding") 	subtBackgroundOptArray[2] = 1;
	else 												subtBackgroundOptArray[2] = 0;
	if (initSubtBackgroundOptStr.contains("disable") 	subtBackgroundOptArray[3] = 1;
	else 												subtBackgroundOptArray[3] = 0;	
	
	blurSigma = arg[5];
	actionArray = arg[6];
	actionArray = split(actionArray, ",");
	actionArray[actionArray.length] = "Stop Macro";
	
	
	if (mode == "setup") {
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Add Blur / Remove Background");
		close(imgTitleAfter);
		selectImage(imgTitleBefore);
		run("Duplicate...", "title="+imgTitleAfter);
		runMacro(utils+"/setMultipleImagesLocation.ijm");
		selectImage(imgTitleAfter);
	
		Dialog.createNonBlocking("Step: Add Blur / Remove Background");
		Dialog.setLocation(screenWidth()*0.67,screenHeight()*0.12);
		Dialog.addMessage("Blur and/or remove blackground");
		Dialog.addMessage("Try to blur or substract the background and note option you used");
		Dialog.addMessage("----------------------------------------------------------------");
		Dialog.addMessage("Subtract background: open it in Process>Subtract background");
		Dialog.addNumber("Subtract background: ", subtBackgroundSigma);
		Dialog.addCheckboxGroup(2, 2, newArray("Light background", "Create background", "Sliding paraboloid", "Disable smoothing"), subtBackgroundOptArray);
		Dialog.addMessage("----------------------------------------------------------------");
		Dialog.addMessage("Gaussian blur: open it in Process>Filters>Gaussian");
		Dialog.addNumber("Rolling ball radius (pixel): ", blurSigma);
		Dialog.addMessage("----------------------------------------------------------------");
		Dialog.addMessage("Note: substract background performed before blurring");
		Dialog.addMessage("");
		Dialog.addRadioButtonGroup("What do you want to do?", newArray(actionArray), actionArray.length, 1, actionArray[0]);
		Dialog.show();
		
		print("");
		print("Substract background: ");
		subtBackgroundSigma = Dialog.getNumber();
		print("Sigma: " + subtBackgroundSigma);
		subtBackgroundOptStr = "";
		
		if (Dialog.getCheckbox()) subtBackgroundOptStr = subtBackgroundOptStr + " light";
		if (Dialog.getCheckbox()) subtBackgroundOptStr = subtBackgroundOptStr + " create";
		if (Dialog.getCheckbox()) subtBackgroundOptStr = subtBackgroundOptStr + " sliding";
		if (Dialog.getCheckbox()) subtBackgroundOptStr = subtBackgroundOptStr + " disable";
		print("Option: " + subtBackgroundOptStr);
		
		print("");
		print("Add blur: ");
		blurSigma = Dialog.getNumber();
		print("Gaussian blur - sigma: " + blurSigma);
		
		choice = Dialog.getRadioButton();
		if (choice == "Stop Macro") exit;
	
		if (choice.contains("next step") {
			print("Go to the next step");
			
			//Process images
			close(imgTitleAfter);
			selectImage(imgTitleBefore);
			run("Duplicate...", "title="+imgTitleAfter);
			selectImage(imgTitleAfter);
			if (subtBackgroundSigma>0) run("Subtract Background...", "rolling="+subtBackgroundSigma+subtBackgroundOptStr);
			if (blurSigma>0) run("Gaussian Blur...", "sigma="+blurSigma);
		
		} else if (choice.contains("previous step") {
			print("Go to the previous step");
			
		}
		
	} else if (mode == "batch") {
		print("Perform subtract background/blurring...");
		selectImage(imgTitleBefore);
		if (subtBackgroundSigma>0) run("Subtract Background...", "rolling="+subtBackgroundSigma+subtBackgroundOptStr);
		if (blurSigma>0) run("Gaussian Blur...", "sigma="+blurSigma);
		choice = actionArray[0];
	}
	
	if (testMode) {
		waitForUser("Is " + imgTitle+"_BRBStep open ? Is modified?");
		print("step: "+ step);
	}
	
	return choice+"||"+subtBackgroundSigma+"||"+subtBackgroundOptStr+"||"+blurSigma;
}







