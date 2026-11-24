// core macro from Zone_Analyzer plugin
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



macro "setThreshold" {
	utils = getDirectory("macros") + "/utils/";
	
	arg = getArgument();
	arg = split(arg, "||");
	
	mode = arg[0];
	imgTitleBefore = arg[1];
	imgTitleAfter = arg[2];
	thresholdMethod = arg[3];
	minThreshold = arg[4];
	maxThreshold = arg[5];
	watershedFillHole = arg[6];
	imgToCompare = arg[7];
	
	
	secondActionArray = arg[8];
	firstActionArray = newArray("Try segmentation", secondActionArray[1], "Stop macro");
	secondActionArray[secondActionArray.length] = "Stop macro";
	actionArray = split(actionArray, ",");
	actionArray[actionArray.length] = "Stop Macro";

	if (mode == "setup") {
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Adjust Threshold");
		
		close(imgTitleAfter);
		close("Mask");
		selectImage(imgTitleBefore);
		run("Duplicate...", "title="+imgTitleAfter);
		runMacro(utils+"/setMultipleImagesLocation.ijm");
		selectImage(imgTitleAfter);
		setThreshold(minThreshold, maxThreshold);
		
		
		darkBackground = runMacro(utils+"isDarkBackground.ijm"); //To detect automatically whether the background is dark or light
		runMacro(utils+"isDarkBackground.ijm", darkBackground+"||"+thresholdMethod+"||"+minThreshold+"||"+maxThreshold);
		runMacro(utils+"setROIManagerLocation.ijm");
		runMacro(utils+"setThresholdLocation.ijm");

		Dialog.createNonBlocking("Threshold step");
		Dialog.setLocation(screenWidth()*0.67,screenHeight()*0.12); 
		Dialog.addMessage("Threshold: open it in Image>Adjust>Threshold...");
		Dialog.addChoice("Choose a threshold method: ", getList("threshold.methods"), thresholdMethod);
		Dialog.addMessage("If you are using 'Manual' mode, fine-tune the threshold setting in the 'Threshold' window.");
		Dialog.addMessage("");
		Dialog.addCheckbox("Dark background", darkBackground);
		Dialog.addMessage("Note: do not click on Apply");
		Dialog.addMessage("");
		Dialog.addChoice("For mask creation, do you want to fill hole and perform watersheld", newArray("None", "Watersheld", "Fill hole", "Watersheld and then fill hole", "Fill hole and then watersheld"), watershedFillHole);
		Dialog.addMessage("");
		Dialog.addRadioButtonGroup("What do you want to do?", firstActionArray, firstActionArray.length, 1, firstActionArray[0]);
		Dialog.show();
		
		getThreshold(minThreshold, maxThreshold);
		thresholdMethod = Dialog.getChoice();
		darkBackground = Dialog.getCheckbox();
		watershedFillHole = Dialog.getChoice();
		
		print("Threshold Method: " + thresholdMethod);
		print("Minimal Threshold: " + minThreshold);
		print("Maximal Threshold: " + maxThreshold);
		print("Dark background: " + darkBackground);
	
		choice = Dialog.getRadioButton();
		resetThreshold;
	
		if (choice=="Try segmentation") {
			print("Try segmentation");
			
			close(imgTitleAfter);
			close("Mask");
			selectImage(imgTitleBefore);
			run("Duplicate...", "title="+imgTitleAfter);
			runMacro(utils+"/setMultipleImagesLocation.ijm");
			selectImage(imgTitleAfter);
			run("Duplicate...", "title=Mask");
			
			// set autoThresholding option
			setUpThreshold();
			run("Convert to Mask");
			runMacro(utils+"/dowatershedFillHole.ijm", watershedFillHole);

			// Perform an analyse particle to get them all to show to user what are selected.
			run("Analyze Particles...", "  show=Overlay add");
			nROIa = roiManager("count");
			print("Number of ROI detected (Analyzed particle select all): " + nROIa);
			runMacro(utils+"/setMultipleImagesLocation.ijm");
			selectImage(imgToCompare);
			roiManager("Show All without labels");
			setLocation(0.20*screenWidth(), 0*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
			selectImage("Mask");
			setLocation(0.20*screenWidth(), 0.50*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
			
			Dialog.createNonBlocking("Check Thresholding");
			Dialog.setLocation(screenWidth()*0.67,screenHeight()*0.12); 
			Dialog.addMessage("Check the thresholding on the image " + imgTitleAfter);
			Dialog.addMessage("Please note that particle may be more precisely defined with the next step");
			Dialog.addMessage("");
			Dialog.addRadioButtonGroup("What do you want to do?", secondActionArray, secondActionArray.length, 1, secondActionArray[0]);
			Dialog.show();
			
			choice = Dialog.getRadioButton();
		
			if (choice.contains("next step")) {
				print("Go to the next step");
				roiManager("save", getDirectory("temp")+"manualThresholdSegmentationROI.zip");
			
			} else if (choice.contains("Go to previous step: set up Blur and Remove Background")) {
				print("Go to the previous step");
				close("Mask");
			
			} else if(choice=="Stop Macro") {
				print("Stop macro");
				exit;

			} else {
				print("Reset image");
			}

		
		} else if (choice.contains("previous step") {
			print("Go to the previous step");
			close("Mask");
		} else if(choice=="Stop Macro") {
			print("Stop macro");
			exit;
		}
	} else if (mode == "batch") {
			print("Thresholding...");			
			selectImage(imgTitleBefore);
			setUpThreshold();
			runMacro(utils+"/setThreshold.ijm");
			run("Convert to Mask");
			runMacro(utils+"/dowatershedFillHole.ijm", watershedFillHole);
		}
	
	if (testMode) {
		waitForUser("Is " + imgTitleAfter +" and mask open ?");
	}
	
	return 
}

