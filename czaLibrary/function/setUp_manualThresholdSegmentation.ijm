// Macro to setup threshold-base segmentation from gray scale image

///Macro needs the following variable
/// name of the image. This image should one chonnel, one slice. The title should be the name of the marker/channel
/// output is the directory to czaSetting/SOI or ZOI, 
/// mode is either setup or segmentation

var mode, testMode, channelName, needConversion, minBrightness, maxBrightness, subtBackgroundSigma, subtBackgroundOptStr, subtBackgroundOptArray;
var blurSigma, thresholdMethodArray, thresholdMethod, minThreshold, maxThreshold, darkBackground, watersheldFillHole, minSize, maxSize;
var minCircularity, maxCircularity, edgesExclusion, holesInclusion;
	
macro "setUp_manualThresholdSegmentation" {

	setLocation_Log();
	print("####################################################");
	print("############ Start Manual segmentation #############");
	print("####################################################");
	
	// Initialisation
	library = getDirectory("macros") + "czaLibrary/function/";
	roiManager("reset");
	close("thresholdSetting.csv");
	thresholdMethodArray = getList("threshold.methods");
	thresholdMethodArray[thresholdMethodArray.length] = "Manual";
	testMode = true;

	/// Test script
	if (testMode) {
		print("## Test mode activated ##");
		close("*");
		open("C:/Users/HislerV/Desktop/code/CustomZoneAnalyzer/imgTest/img/VH31-CB-14dpt-bottom.tif_HeartB2.tiff");
		imgTitle = getTitle();
		channelArray = newArray("marker1","marker2","marker3");
		output = getDirectory("temp");
		mode = "setup";
		Table.create("thresholdSetting.csv");
		Table.update();
		setUpVariable();
		
		run("Split Channels");
		setLocation_multipleImg();
		
		for (channel = 0; channel < channelArray.length; channel++) {
			selectImage("C"+ channel+1 + "-" + imgTitle);
			rename(channelArray[channel]);
			setUp_manualThresholdSegmentation(channelArray[channel]);
		}
		
	////////////////////////////////
	/// Script used outside testMode 
	} else {	
		arg = getArgument();
		arg=split(string, "||");
		imgTitle = arg[1];
		output = arg[3];
		mode = arg[4];
	
		// Check whether a thresholdSetting.csv is present in output 
		// Load variable is present, otherwise create it
		runMacro(library+"makeTableIf.ijm", "thresholdSetting.csv||"+output);
		runMacro(library+"openTableIf.ijm", "thresholdSetting.csv||"+output);
		
		// Start segmentation by the number of row found in thresholdSetting
		/// Find appropriate setting if exists
		isFound = false;
		if (Table.size>0) {
			nameChannelArray = Table.getColumn(nameChannel);
			for (channel = 0; channel < nameChannelArray.length; channel++) {
				if (imgTitle == nameChannelArray[channel]) {
					selectWindow("thresholdSetting.csv");
					channelName = Table.get("channelName", channel);
					needConversion = Table.get("needConversion", channel);
					minBrightness = Table.get("minBrightness", channel);
					maxBrightness = Table.get("maxBrightness", channel);
					subtBackgroundSigma = Table.get("subtBackgroundSigma", channel);
					subtBackgroundOptStr = Table.get("subtBackgroundOptStr", channel);
					
					subtBackgroundOptArray = newArray(false,false,false,false);
					if (subtBackgroundOptStr.contains("light")) subtBackgroundOptArray[0] = true;
					if (subtBackgroundOptStr.contains("create")) subtBackgroundOptArray[1] = true;
					if (subtBackgroundOptStr.contains("sliding")) subtBackgroundOptArray[2] = true;
					if (subtBackgroundOptStr.contains("disable")) subtBackgroundOptArray[3] = true;
	
					blurSigma = Table.get("blurSigma", channel);
					minThreshold = Table.get("minThreshold", channel);
					maxThreshold = Table.get("maxThreshold", channel);
					thresholdMethod = Table.get("thresholdMethod", channel);
					darkBackground = Table.get("darkBackground", channel);
					watersheldFillHole = Table.get("watersheldFillHole", channel);
					minSize = Table.get("minSize", channel);
					maxSize = Table.get("maxSize", channel);
					minCircularity = Table.get("minCircularity", channel);
					maxCircularity = Table.get("maxCircularity", channel);
					edgesExclusion = Table.get("edgesExclusion", channel);
					holesInclusion = Table.get("holesInclusion", channel);
					isFound = true;
					break;
				}
			}
		}
		
		/// If not exit, setup required variable
		if(!isFound) setUpVariable();
	}
		
	///////FUNCTION	
	function setUpVariable() {
		// Setup variable
		if(testMode) print("Initiale variables");
		
		channelName = imgTitle;
		if (bitDepth() == 24 ) {
			Dialog.create("RGB image");
			setLocation_Dialog();
			Dialog.addMessage("The image is in RGB format");
			Dialog.addMessage("The image will be converted to 8 bits");
			Dialog.show();
			run("8-bit");
			needConversion = true;
		} else {
			needConversion = false;
		}

		if(bitDepth() == 8 ) {
			maxBrightness = 255;
			maxThreshold = 255;
			msg = "(between 0 and 255)";
		} else if(bitDepth() == 16 ) {
			maxBrightness = 68535;
			maxThreshold = 68535;
			msg = "(between 0 and 68'535)";
		} else if(bitDepth() == 32 ) {
			maxBrightness = 2147483647;
			maxThreshold = 2147483647;
			msg = "(between 0 and 2'147'483'647)";
		}
		
		minBrightness = 0;
		minThreshold = 0;
		darkBackground = false;
		blurSigma = 0;
		subtBackgroundSigma = 0;
		subtBackgroundOptArray = newArray(false,false,false,false);
		subtBackgroundOptStr = "";
		watersheldFillHole = "None";
		minSize = 0;
		maxSize = "Infinity";
		minCircularity = 0.00;
		maxCircularity = 1.00;
		edgesExclusion = false;
		holesInclusion = false;
	}	

	function setUp_manualThresholdSegmentation(channelName) {
		// Main macro 
		
		// Initialisation
		close("Mask");
		close("*_BrightnessStep");
		close("*_BRBStep");
		close("*_ThresholdStep");
		close("*_AnalyseParticleStep");
		roiManager("reset");
		resetMinAndMax;
		resetThreshold;
		
		selectImage(channelName);
		duplicateIf(channelName, channelName+"_Initial");		
		setUpThresholdingSetting = true;
		step = "brightness";		
		
		while (setUpThresholdingSetting) {
			
			//STEP1: Enhance contrast / Brightness
			/////////////////////
			if (step == "brightness") {
				print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
				print("Step: Adjust brightness");
				
				close(channelName+"_BrightnessStep");
				selectImage(channelName+"_Initial");
				run("Duplicate...", "title="+channelName+"_BrightnessStep");
				setLocation_multipleImg();
				selectImage(channelName+"_BrightnessStep");
			
				setLocation_BC();
			
				Dialog.createNonBlocking("Brightness step");
				setLocation_Dialog();
				Dialog.addMessage("Brightness: open it in Image>Adjust>Brightness/Contrast...");
				Dialog.addMessage("In B&C windows: choose the min and max.");
				Dialog.addMessage("Note: do not click on Apply");
				Dialog.show();
				
				getMinAndMax(minBrightness, maxBrightness);
				print("Minimal Brightness: " + minBrightness);
				print("Maximal Brightness: " + maxBrightness);
				resetMinAndMax;
				
				selectImage(channelName+"_BrightnessStep");
				setMinAndMax(minBrightness, maxBrightness);
				run("Apply LUT");
				step = "brb";
				
				if (testMode) {
					waitForUser("Is " + channelName+"_BrightnessStep open ? Is brightness modified?");
					print("step: "+ step);
				}
			}
		
			/////////////////////
			
			//STEP2: Blur or Remove background from the image
			/////////////////////
			if (step == "brb") {
				print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
				print("Step: Add Blur / Remove Background");
				close(channelName+"_BRBStep");
				selectImage(channelName+"_BrightnessStep");
				run("Duplicate...", "title="+channelName+"_BRBStep");
				setLocation_multipleImg();
				selectImage(channelName+"_BRBStep");
			
				Dialog.createNonBlocking("BRB step");
				setLocation_Dialog();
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
				Dialog.addRadioButtonGroup("What do you want to do?", newArray("Go to next step: set up thresholding", "Go to previous step: set up brightness", "Reset"), 3, 1, "Go to next step: set up thresholding");
				Dialog.show();
			
				subtBackgroundSigma = Dialog.getNumber();				
				subtBackgroundOptStr = "";
				for (cb = 0; cb < 4; cb++) {
					if (Dialog.getCheckbox()) {
						subtBackgroundOptArray[cb] = true;
						if (cb == 0) subtBackgroundOptStr = subtBackgroundOptStr + " light";
						if (cb == 1) subtBackgroundOptStr = subtBackgroundOptStr + " create";
						if (cb == 2) subtBackgroundOptStr = subtBackgroundOptStr + " sliding";
						if (cb == 3) subtBackgroundOptStr = subtBackgroundOptStr + " disable";
					}
				}
				blurSigma = Dialog.getNumber();
				print("Substract background: ");
				print("Sigma: " + subtBackgroundSigma);
				print("Option: " + subtBackgroundOptStr);
				print("Add blur: ");
				print("Gaussian blur - sigma: " + blurSigma);
				
				choice = Dialog.getRadioButton();
				if (choice == "Go to next step: set up thresholding") {
					print("Go to the next step");
					step = "threshold";
					
					//Process images
					close(channelName+"_BRBStep");
					selectImage(channelName+"_BrightnessStep");
					run("Duplicate...", "title="+channelName+"_BRBStep");
					selectImage(channelName+"_BRBStep");
					if (subtBackgroundSigma>0) run("Subtract Background...", "rolling="+subtBackgroundSigma+subtBackgroundOptStr);
					if (blurSigma>0) run("Gaussian Blur...", "sigma="+blurSigma);
				
				} else if (choice ==  "Go to previous step: set up brightness") {
					print("Go to the previous step");
					step = "brightness";
					
				} else {
					print("Reset image");
				}
				
				if (testMode) {
					waitForUser("Is " + channelName+"_BRBStep open ? Is modified?");
					print("step: "+ step);
				}
			}
			
			/////////////////////
				
			//STEP3: Define Thresholding
			/////////////////////
			if(step == "threshold") {
				print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
				print("Step: Adjust Threshold");
				
				close(channelName+"_ThresholdStep");
				close("Mask");
				selectImage(channelName+"_BRBStep");
				run("Duplicate...", "title="+channelName+"_ThresholdStep");
				setLocation_multipleImg();
				selectImage(channelName+"_ThresholdStep");
				
				//To detect automatically whether the background is dark or light
				darkBackground = runMacro(library+"isDarkBackground.ijm");
				if(testMode) print("Is dark Background? " + darkBackground);
				
				setLocation_ROIManager();
				setLocation_Threshold();
		
				Dialog.createNonBlocking("Threshold step");
				setLocation_Dialog();
				Dialog.addMessage("Threshold: open it in Image>Adjust>Threshold...");
				Dialog.addChoice("Choose a threshold method: ", thresholdMethodArray, "Manual");
				Dialog.addMessage("If you are using “Manual” mode, fine-tune the threshold setting in the “Threshold” window.");
				Dialog.addMessage("");
				Dialog.addCheckbox("Dark background", darkBackground);
				Dialog.addMessage("Note: do not click on Apply");
				Dialog.addMessage("");
				Dialog.addChoice("For mask creation, do you want to fill hole and perform watersheld", newArray("None", "Watersheld", "Fill hole", "Watersheld and then fill hole", "Fill hole and then watersheld"));
				Dialog.addMessage("");
				Dialog.addRadioButtonGroup("What do you want to do?", newArray("Try segmentation", "Go to previous step: set up Blur and Remove Background"), 2, 1, "Try segmentation");
				Dialog.show();
				
				getThreshold(minThreshold, maxThreshold);
				thresholdMethod = Dialog.getChoice();
				darkBackground = Dialog.getCheckbox();
				watersheldFillHole = Dialog.getChoice();
				print("Minimal Threshold: " + minThreshold);
				print("Maximal Threshold: " + maxThreshold);
				print("Dark background: " + darkBackground);
				
				choice = Dialog.getRadioButton();
				resetThreshold;
				
				if (choice=="Try segmentation") {
					print("Try segmentation");
					selectImage(channelName+"_ThresholdStep");
					run("Duplicate...", "title=Mask");
					
					if (darkBackground) {
						setAutoThreshold("Default dark");
					} else {
						setAutoThreshold("Default");
					}
					setThreshold(minThreshold, maxThreshold);
					run("Convert to Mask");
					
					if (watersheldFillHole=="Watersheld"){
						run("Watershed");	
					} else if(watersheldFillHole=="Fill hole") {
						run("Fill Holes");
					} else if (watersheldFillHole=="Watersheld and then fill hole") {
						run("Watershed");
						run("Fill Holes");		
					} else if (watersheldFillHole=="Fill hole and then watersheld") {
						run("Fill Holes");
						run("Watershed");		
					}
					
					run("Analyze Particles...", "  show=Overlay add");
					print("Number of ROI detected (Analyzed particle select all): " + roiManager("count"));
					setLocation_multipleImg();
					selectImage(channelName+"_BrightnessStep");
					roiManager("Show All without labels");
					setLocation(0.20*screenWidth(), 0*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
					selectImage("Mask");
					setLocation(0.20*screenWidth(), 0.50*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
					
					Dialog.createNonBlocking("Check Thresholding");
					setLocation_Dialog();
					Dialog.addMessage("Check the thresholding on the image " + channelName+"_ThresholdStep");
					Dialog.addMessage("Please note that particle may be more precisely defined with the next step");
					Dialog.addMessage("");
					Dialog.addRadioButtonGroup("What do you want to do?", newArray("Go to next step: set up Analyse Particle", "Go to previous step: set up Blur and Remove Background", "Reset"), 3, 1, "Go to next step: set up Analyse Particle");
					Dialog.show();
					
					choice = Dialog.getRadioButton();
					
					if (choice == "Go to next step: set up Analyse Particle") {
						print("Go to the next step");
						roiManager("save", getDirectory("temp")+"manualThresholdSegmentationROI.zip");
						step = "analyseParticle";
					} else if (choice ==  "Go to previous step: set up Blur and Remove Background") {
						print("Go to the previous step");
						close("Mask");
						step = "brb";
					} else {
						print("Reset image");
					}
				
				} else if (choice ==  "Go to previous step: set up Blur and Remove Background") {
					print("Go to the previous step");
					close("Mask");
					step = "brb";
				}
				
				if (testMode) {
					waitForUser("Is " + channelName+"_ThresholdStep and mask open ?");
					print("step: "+ step);
				}
			}
			
			/////////////////////
			
			// STEP4: Define parameter for analyse particle
			/////////////////////
			if (step == "analyseParticle") {
				print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
				print("Step: Set up Analyse Particles");
				
				close(channelName+"_AnalyseParticleStep");
				selectImage("Mask");
				run("Duplicate...", "title="+channelName+"_AnalyseParticleStep");
				setLocation_multipleImg();
				selectImage(channelName+"_BrightnessStep");
				
				//Reset roiManager and reload ROI from previous step to visualized them
				roiManager("reset");
				roiManager("open", getDirectory("temp")+"manualThresholdSegmentationROI.zip");
				roiManager("Show All without labels");
				
				Dialog.createNonBlocking("Analyse particle step");
				setLocation_Dialog();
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
				selectImage(channelName+"_AnalyseParticleStep");
				if (edgesExclusion && holesInclusion) {
					run("Analyze Particles...", "size="+minSize+"-"+maxSize+" circularity="+minCircularity+"-"+maxCircularity+" exclude clear include add");
				} else if (edgesExclusion && !holesInclusion) {
					run("Analyze Particles...", "size="+minSize+"-"+maxSize+" circularity="+minCircularity+"-"+maxCircularity+" exclude clear add");
				} else if (!edgesExclusion && holesInclusion) {
					run("Analyze Particles...", "size="+minSize+"-"+maxSize+" circularity="+minCircularity+"-"+maxCircularity+" clear include add");
				} else if (!edgesExclusion && !holesInclusion) {
					run("Analyze Particles...", "size="+minSize+"-"+maxSize+" circularity="+minCircularity+"-"+maxCircularity+" clear add");
				}
				print("Number of ROI detected (with personal setting): " + roiManager("count"));
				
				selectImage(channelName+"_BrightnessStep");
				roiManager("show none");
				roiManager("Show All without labels");
				setLocation(0.20*screenWidth(), 0*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
				selectImage(channelName+"_AnalyseParticleStep");
				setLocation(0.20*screenWidth(), 0.50*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
				
				Dialog.createNonBlocking("Check Analyse particle step");
				setLocation_Dialog();
				Dialog.addMessage("The front-most windows is the image from the step 'Adjust brightness'");
				Dialog.addMessage("Check whether the particles of interest are correctly segmented");
				Dialog.addMessage("");
				Dialog.addRadioButtonGroup("What do you want to do?", newArray("Open next Image/channel", "Go to previous step: set up Thresholding", "Reset"), 3, 1, "Open next Image/channel");
				Dialog.show();
				
				choice = Dialog.getRadioButton();
				
				if (choice == "Open next Image/channel") {
					print("Open next Image/channel");
					setUpThresholdingSetting = false;
				} else if (choice ==  "Go to previous step: set up Thresholding") {
					print("Go to the previous step");
					step = "threshold";
				} else {
					print("Reset image");
				}
				
				if (testMode) {
					waitForUser("Is " + channelName+"_AnalyseParticleStep ? Is ROI added ?");
					print("step: "+ step);
				}
			}
		}
		
		/////////////////////
		
		// Save data in table
		/////////////////////
		
		n = Table.size;		
		selectWindow("thresholdSetting.csv");
		Table.set("channelName", n, imgTitle);
		Table.set("needConversion", n, needConversion);
		Table.set("minBrightness", n, minBrightness);
		Table.set("maxBrightness", n, maxBrightness);
		Table.set("subtBackgroundSigma", n, subtBackgroundSigma);
		Table.set("subtBackgroundOptStr", n, subtBackgroundOptStr);
		Table.set("blurSigma", n, blurSigma);
		Table.set("thresholdMethod", n, thresholdMethod);
		Table.set("minThreshold", n, minThreshold);
		Table.set("maxThreshold", n, maxThreshold);
		Table.set("darkBackground", n, darkBackground);
		Table.set("watersheldFillHole", n, watersheldFillHole);
		Table.set("minSize", n, minSize);
		Table.set("maxSize", n, maxSize);
		Table.set("minCircularity", n, minCircularity);
		Table.set("maxCircularity", n, maxCircularity);
		Table.set("edgesExclusion", n, edgesExclusion);
		Table.set("holesInclusion", n, holesInclusion);
		Table.update();
		Table.save(output+"thresholdSetting.csv");
	}
	
	//Related function
	function setLocation_BC() {
		run("Brightness/Contrast...");
		selectWindow("B&C");
		setLocation(0.60*screenWidth(), 0.60*screenHeight());		
	}
			
	function setLocation_Dialog() {
		Dialog.setLocation(screenWidth()*0.67,screenHeight()*0.12);
	}

	function setLocation_img() {
		run("View 100%");
		setLocation(0.20*screenWidth(), 0*screenHeight(), 0.40*screenWidth(), 0.90*screenHeight());
	}
	
	function setLocation_Log() {
		print("");
		setLocationAndSizeWindows("Log", 0, 0, 20, 100);
	}
	
	function setLocation_multipleImg() { 
		imgArray = getList("image.titles");
		for (img = 0; img < imgArray.length; img++) {
			selectImage(imgArray[img]);
			setLocation_img();
		}
	}
	
	function setLocation_ROIManager() {
		roiManager("reset");
		selectWindow("ROI Manager");
		setLocation(0.85*screenWidth(), 0.60*screenHeight());		
	}
	
	function setLocation_Threshold() {
		run("Threshold...");
		selectWindow("Threshold");
		setLocation(0.70*screenWidth(), 0.60*screenHeight());		
	}
	
	function duplicateIf(imageName, duplicatedName) { 
		// Duplicate the image only is not yet duplicated (with name duplicated name)
		wdArray = getList("image.titles");
		isDuplicated = false;
		for (wd = 0; wd < wdArray.length; wd++) {
			if (wdArray[wd] == duplicatedName) {
				isDuplicated = true;
				break;
			}	
		}
		
		if(!isDuplicated) {
			selectImage(imageName);
			run("Duplicate...","title="+duplicatedName);
		}
		setLocation_multipleImg();
	}
	
	function setLocationWindows(windows, percentageWidth, percentageHeight) {
		// Function to relocate windows according a certain percentage of width and height of the screen.
		
		x = (percCoordWidth/100)*screenWidth;
		y = (percCoordHeight/100)*screenWidth;
		script = "lw = WindowManager.getFrame('"+windows+"');\n"+  //replace "log" with your window name
			 "if (lw!=null) {\n"+
			 "   lw.setLocation("+x+", "+y+");\n"+        //position                                        
			 "}\n";
		eval("script", script);
	}

	function setLocationAndSizeWindows(windows, percCoordWidth, percCoordHeight, percSizedWidth, percSizedHeight) {
		// Function to relocate windows according a certain percentage of width and height of the screen, plus resize the window
		
		x = (percCoordWidth/100)*screenWidth;
		y = (percCoordHeight/100)*screenWidth;
		width = (percSizedWidth/100)*screenWidth;
		height = (percSizedHeight/100)*screenWidth;
		script = "lw = WindowManager.getFrame('"+windows+"');\n"+  //replace "log" with your window name
			 "if (lw!=null) {\n"+
			 "   lw.setLocation("+x+", "+y+");\n"+        //position
			 "   lw.setSize("+width+", "+height+")\n"+
			 "}\n";
		eval("script", script);
	}

}
