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
	
macro "interactiveSubtractBackgroundAndBlur" {
	var subtBackgroundSigma, subtBackgroundOptStr;
	utils = getDirectory("macros") + "za_library/utils/";
	
	arg = getArgument();
	arg = split(arg, "||");	
	
	mode = arg[0];
	imgTitleBefore = arg[1];
	imgTitleAfter = arg[2];
	subtBackgroundSigma = arg[3];
	initSubtBackgroundOptStr = arg[4];
	
	subtBackgroundOptArray = newArray(initSubtBackgroundOptStr.length);
	if (initSubtBackgroundOptStr.contains("light")) 	subtBackgroundOptArray[0] = 1;
	else 												subtBackgroundOptArray[0] = 0;
	if (initSubtBackgroundOptStr.contains("create")) 	subtBackgroundOptArray[1] = 1;
	else 												subtBackgroundOptArray[1] = 0;
	if (initSubtBackgroundOptStr.contains("sliding")) 	subtBackgroundOptArray[2] = 1;
	else 												subtBackgroundOptArray[2] = 0;
	if (initSubtBackgroundOptStr.contains("disable")) 	subtBackgroundOptArray[3] = 1;
	else 												subtBackgroundOptArray[3] = 0;	
	
	blurSigma = arg[5];
	actionArray = arg[6];
	actionArray = split(actionArray, ",");
	actionArray[actionArray.length] = "Stop Macro";
	
	//========================================================================//
	
	if (mode == "setup") {
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Add Blur / Remove Background");
		close(imgTitleAfter);
		selectImage(imgTitleBefore);
		run("Duplicate...", "title="+imgTitleAfter);
		runMacro(utils+"setMultipleImagesLocation.ijm");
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
		Dialog.addRadioButtonGroup("What do you want to do?", actionArray, actionArray.length, 1, actionArray[0]);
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
		if (subtBackgroundOptStr == "") subtBackgroundOptStr = "none";
		print("Option: " + subtBackgroundOptStr);
		
		print("");
		print("Add blur: ");
		blurSigma = Dialog.getNumber();
		print("Gaussian blur - sigma: " + blurSigma);
		
		choice = Dialog.getRadioButton();
		print("Choice is: " + choice);
		choice = toLowerCase(choice);
		
		if (choice == "stop Macro") exit;
	
		if (choice.contains("next step")) {
			//Process images
			close(imgTitleAfter);
			selectImage(imgTitleBefore);
			run("Duplicate...", "title="+imgTitleAfter);
			selectImage(imgTitleAfter);
			doSubtBackground();
			if (blurSigma>0) run("Gaussian Blur...", "sigma="+blurSigma);
			
			return choice+"||"+subtBackgroundSigma+"||"+subtBackgroundOptStr+"||"+blurSigma;
		
		} else if (choice.contains("previous step")) {
			print("Go to the previous step");
			
			return choice+"||"+subtBackgroundSigma+"||"+subtBackgroundOptStr+"||"+blurSigma;
			
		} else {
			exit("interactiveSubtractBackgroundAndBlur : this choice does not exist!")
		}
	}
	
	//========================================================================//
	
	if (mode == "batch") {
		print("Perform subtract background/blurring...");
		selectImage(imgTitleBefore);
		doSubtBackground();
		if (blurSigma>0) run("Gaussian Blur...", "sigma="+blurSigma);
	}
	
	//========================================================================//
	
	function doSubtBackground() { 
		if (subtBackgroundSigma>0) {
			if (subtBackgroundOptStr == "none") {
				run("Subtract Background...", "rolling="+subtBackgroundSigma);
			} else {
				run("Subtract Background...", "rolling="+subtBackgroundSigma+subtBackgroundOptStr);
			}
		}
	}	
}







