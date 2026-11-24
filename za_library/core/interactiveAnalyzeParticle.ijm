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



macro "interactiveAnalyzeParticle" {
	var minSize, maxSize, minCircularity, maxCircularity, edgesExclusion, holesInclusion;
	
	utils = getDirectory("macros") + "za_library/utils/";
	
	arg = getArgument();
	arg = split(arg, "||");
	
	mode = arg[0];
	imgTitleBefore = arg[1];
	imgTitleAfter = arg[2];
	minSize = arg[3];
	maxSize = arg[4];
	minCircularity = arg[5];
	maxCircularity = arg[6];
	edgesExclusion = arg[7];
	holesInclusion = arg[8];
	imgToMeasure = arg[9];
	imgToCompare = arg[10];
	actionArray = arg[11];
	actionArray = split(actionArray, ",");
	actionArray[actionArray.length] = "Reset";
	actionArray[actionArray.length] = "Stop macro"; 
	
	//========================================================================//
	
	if (mode == "setup") {
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Step: Set up Analyse Particles");
		
		while (true) {
		
			close(imgTitleAfter);
			selectImage(imgTitleBefore);
			run("Duplicate...", "title="+imgTitleAfter);
			selectImage(imgToMeasure);
			runMacro(utils+"/setMultipleImagesLocation.ijm");
			
			//Reset roiManager and reload ROI from previous step to visualized them
			roiManager("reset");
			roiManager("open", getDirectory("temp")+"manualThresholdSegmentationROI.zip");
			nROIa = roiManager("count");
			roiManager("Show All without labels");
			
			Dialog.createNonBlocking("Analyse particle step");
			Dialog.setLocation(screenWidth()*0.67,screenHeight()*0.12);    
			Dialog.addMessage("The front-most windows is the image from the step 'Blur and/or remove blackground'");
			Dialog.addMessage("You can use it to measure the size of the particles you are interested in");
			Dialog.addMessage("");
			Dialog.addString("Minimal Size (µm^2): ", minSize);
			Dialog.addString("Maximal Size (µm^2): ", maxSize);
			Dialog.addString("Minimal Circulariy: ", minCircularity);
			Dialog.addString("Maximal Circulariy: ", maxCircularity);
			Dialog.addCheckbox("Exclude on edges during Analyze Particles", edgesExclusion);
			Dialog.addCheckbox("Include holes during Analyze Particles", holesInclusion);
			Dialog.show();
		
			minSize = Dialog.getString();
			maxSize = Dialog.getString();
			minCircularity = Dialog.getString();
			maxCircularity = Dialog.getString();
			edgesExclusion = Dialog.getCheckbox();
			holesInclusion = Dialog.getCheckbox();
			
			print("Minimal size: " + minSize);
			print("Maximal size: " + maxSize);
			print("Minimal circularity: " + minCircularity);
			print("Maximal circularity: " + maxCircularity);
			print("Exclude ROI on edge: " + edgesExclusion);
			print("Include holes in ROI: " + holesInclusion);
			
			roiManager("reset");
			selectImage(imgTitleAfter);
			doAnalyzeParticle();
			
			nROIb = roiManager("count");
			print("Number of ROI detected (Analyzed particle select all): " + nROIb);
			
			selectImage(imgToCompare);
			roiManager("show none");
			roiManager("Show All without labels");
			setLocation(0.20*screenWidth(), 0*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
			selectImage(imgTitleAfter);
			setLocation(0.20*screenWidth(), 0.50*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
			
			Dialog.createNonBlocking("Check Analyse particle step");
			Dialog.setLocation(screenWidth()*0.67,screenHeight()*0.12);    
			Dialog.addMessage("The front-most windows is the image from the step 'Adjust brightness'");
			Dialog.addMessage("Check whether the particles of interest are correctly segmented");
			Dialog.addMessage("");
			Dialog.addMessage("The previous Analyze Particle segmented " + nROIa + " ROI");
			Dialog.addMessage("This new one segmented " + nROIb + " ROI");
			Dialog.addMessage("");
			Dialog.addRadioButtonGroup("What do you want to do?", actionArray, actionArray.length, 1, actionArray[0]);
			Dialog.show();
			
			choice = Dialog.getRadioButton();
			
			if (choice.contains("next step")) {
				print("Go to next step");
				return choice+"||"+minSize+"||"+maxSize+"||"+minCircularity+"||"+maxCircularity+"||"+edgesExclusion+"||"+holesInclusion;
			} else if (choice.contains("previous step")) {
				print("Go to previous step");
				return choice+"||"+minSize+"||"+maxSize+"||"+minCircularity+"||"+maxCircularity+"||"+edgesExclusion+"||"+holesInclusion;
			} else if (choice == "Stop macro") {
				exit;
			} else {
				print("Reset image");
				continue;
			}
		}
	}
		
	//========================================================================//
	
	if (mode == "batch") {
		print("Analyze particle...");
		selectImage(imgTitleBefore);
		doAnalyzeParticle();
	}
	
	///// Function doAnalyzeParticle/////
	function doAnalyzeParticle() { 
		// Perform analyze particle according user input
		roiManager("reset");
		if (edgesExclusion && holesInclusion) {
			run("Analyze Particles...", "size="+minSize+"-"+maxSize+" circularity="+minCircularity+"-"+maxCircularity+" exclude clear include add");
		} else if (edgesExclusion && !holesInclusion) {
			run("Analyze Particles...", "size="+minSize+"-"+maxSize+" circularity="+minCircularity+"-"+maxCircularity+" exclude clear add");
		} else if (!edgesExclusion && holesInclusion) {
			run("Analyze Particles...", "size="+minSize+"-"+maxSize+" circularity="+minCircularity+"-"+maxCircularity+" clear include add");
		} else if (!edgesExclusion && !holesInclusion) {
			run("Analyze Particles...", "size="+minSize+"-"+maxSize+" circularity="+minCircularity+"-"+maxCircularity+" clear add");
		}
	}
}
