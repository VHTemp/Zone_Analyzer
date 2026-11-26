// Utils macro from Zone_Analyzer plugin
// Argument required : 
	// mode : either setup or batch or testMode (only during development)
	// imgTitleBefore = Name of the initial image
	// imgTitleAfter = Name of the image created
	// minBrightness & maxBrightness

//Return: 
	// minBrightness & maxBrightness
	
macro "interactiveBrightness" {
	utils = getDirectory("macros") + "za_library/utils/";
	
	arg = getArgument();
	arg = split(arg, "||");
	
	mode = arg[0];
	imgTitleBefore = arg[1];
	imgTitleAfter = arg[2];
	minBrightness = arg[3];
	maxBrightness = arg[4];
	actionArray = arg[5];
	actionArray = split(actionArray, ",");
	actionArray[actionArray.length] = "Stop Macro";

	//========================================================================//

	if (mode == "setup") {
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Set brightness");
		
		close(imgTitleAfter);
		selectImage(imgTitleBefore);
		run("Duplicate...", "title="+imgTitleAfter);
		runMacro(utils+"setMultipleImagesLocation.ijm");
		selectImage(imgTitleAfter);
		runMacro(utils+"setBCLocation.ijm");
		setMinAndMax(minBrightness, maxBrightness);
		
		Dialog.createNonBlocking("Brightness step");
		Dialog.setLocation(screenWidth()*0.67,screenHeight()*0.12);  
		Dialog.addMessage("Brightness: open it in Image>Adjust>Brightness/Contrast...");
		Dialog.addMessage("In B&C windows: choose the min and max.");
		Dialog.addMessage("Note: do not click on Apply");
		Dialog.addRadioButtonGroup("What do you want to do?", actionArray, actionArray.length, 1, actionArray[0]);
		Dialog.show();
		
		choice = Dialog.getRadioButton();
		print("Choice is: " + choice);
		choice = toLowerCase(choice);
		
		if (choice == "stop macro") {
			exit;
			
		} else if (choice.contains("next step")) {		
			getMinAndMax(minBrightness, maxBrightness);
			print("Minimal Brightness: " + minBrightness);
			print("Maximal Brightness: " + maxBrightness);
			resetMinAndMax;
			selectImage(imgTitleAfter);
			setMinAndMax(minBrightness, maxBrightness);
			run("Apply LUT");
		
			return choice+"||"+minBrightness+"||"+maxBrightness;
		
		} else {
			exit("interactiveBrightness : this choice does not exist!")
		}

	}
		
	//========================================================================//
	
	if (mode == "batch") {
		print("Step: Adjust brightness...");
		selectImage(imgTitleBefore);
		setMinAndMax(minBrightness, maxBrightness);
		run("Apply LUT");
	}
}
