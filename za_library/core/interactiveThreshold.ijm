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



macro "interactiveThreshold" {
	var imgTitleAfter, imgTitleBefore, utils, thresholdArgument;
	var thresholdMethod, minThreshold, maxThreshold, darkBackground; 
		
	utils = getDirectory("macros") + "za_library/utils/";
	
	arg = getArgument();
	arg = split(arg, "||");

	mode = arg[0];
	imgTitleBefore = arg[1];
	imgTitleAfter = arg[2];
	darkBackground = arg[3];
	thresholdMethod = arg[4];
	minThreshold = arg[5];
	maxThreshold = arg[6];
	watershedFillHole = arg[7];
	imgToCompare = arg[8];
	actionArray = arg[9];
	actionArray = split(actionArray, ",");
		
	//========================================================================//
	
	// Set up mode: user can interactively define threshold method to make mask
	if (mode == "setup") {
	
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Adjust Threshold");
		
		thresholdMethodArray = getList("threshold.methods");
		thresholdMethodArray[thresholdMethodArray.length] = "Manual";
		
		firstActionArray = newArray("Try segmentation", actionArray[1], "Stop macro");
		secondActionArray = Array.copy(actionArray);
		secondActionArray[secondActionArray.length] = "Reset";
		secondActionArray[secondActionArray.length] = "Stop macro";

		
		if (darkBackground == "none") {
			//To detect automatically whether the background is dark or light
			// if == none, means that it was not yet detected/set
			darkBackground = runMacro(utils+"isDarkBackground.ijm"); 
		}
		
		runMacro(utils+"setROIManagerLocation.ijm");
		runMacro(utils+"setThresholdLocation.ijm");
		
		while (true) {
			initThreshold(); // Set up threshold see function bottom 
	
			// Ask to define/try threshold method
			Dialog.createNonBlocking("Threshold step");
			Dialog.setLocation(screenWidth()*0.67,screenHeight()*0.12); 
			Dialog.addMessage("Threshold: open it in Image>Adjust>Threshold...");
			Dialog.addChoice("Choose a threshold method: ", thresholdMethodArray, thresholdMethod);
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
			print("Choice is: " + choice);
			choice = toLowerCase(choice);
		
			//-------------------------------//
			if (choice=="Try segmentation") {
					
					// Try segmentation and ask user to check if properly segmented
					print("Try segmentation");
					
					initThreshold(); // Set up threshold see function bottom 
					run("Convert to Mask");
					runMacro(utils+"doWatershedFillHole.ijm", watershedFillHole);
		
					// Perform an analyse particle to get them all to show to user what are selected.
					run("Analyze Particles...", "  show=Overlay add");
					nROIa = roiManager("count");
					print("Number of ROI detected (Analyzed particle select all): " + nROIa);
					runMacro(utils+"setMultipleImagesLocation.ijm");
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
					print("Choice is: " + choice);
					choice = toLowerCase(choice);
					
					if (choice.contains("next step")) {
						//Temporarily save ROI to reopened them and compared to ROI once the particle analysis will be set up
						roiManager("save", getDirectory("temp")+"manualThresholdSegmentationROI.zip");
						close(imgTitleAfter);
						selectImage("Mask");
						rename(imgTitleAfter);
						return choice+"||"+thresholdMethod+"||"+minThreshold+"||"+maxThreshold+"||"+darkBackground; 
					
					} else if (choice.contains("previous step")) {
						close("Mask");
						return choice+"||"+thresholdMethod+"||"+minThreshold+"||"+maxThreshold+"||"+darkBackground; 
					
					} else if(choice == "stop macro") {
						stopMacro();
		
					} else if(choice == "reset") {
						print("Reset image");
						roiManager("reset");
						continue;
					} else {
						exit("interactiveThreshold: This choice does not exist!")

					}
			//-------------------------------//
			} else if (choice.contains("previous step")) {
				print("Go to the previous step");
				close("Mask");
				return choice+"||"+thresholdMethod+"||"+minThreshold+"||"+maxThreshold+"||"+darkBackground; 
				
			} else if(choice=="stop macro") {
				stopMacro();
			}
		}
	}
	
	//========================================================================//
	
	if (mode == "batch") {
	
			print("Step: Thresholding...");	
			selectImage(imgTitleBefore);
			thresholdArgument = thresholdMethod+"||"+minThreshold+"||"+maxThreshold+"||"+darkBackground;
			runMacro(utils+"setThreshold.ijm", thresholdArgument);
			run("Convert to Mask");
			runMacro(utils+"doWatershedFillHole.ijm", watershedFillHole);
	}
	
	//========================================================================//
	
	function initThreshold() {
			close(imgTitleAfter);
			close("Mask");
			selectImage(imgTitleBefore);
			run("Duplicate...", "title="+imgTitleAfter);
			selectImage(imgTitleAfter);
			run("Duplicate...", "title=Mask");
			runMacro(utils+"setMultipleImagesLocation.ijm");
			thresholdArgument = thresholdMethod+"||"+minThreshold+"||"+maxThreshold+"||"+darkBackground;
			runMacro(utils+"setThreshold.ijm", thresholdArgument);
	}
		
	function stopMacro() { 
		print("stop macro");
		exit;
	}
}

