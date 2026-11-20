// Macro to setup threshold-base segmentation from gray scale image

///Macro needs the following variable
/// name of the image. This image should one chonnel, one slice. The title should be the name of the marker/channel
/// output is the directory to za_setting/SOI or ZOI, 
/// mode is either setup or segmentation

var mode, testMode, imgTitle, alreadySet, needConversion, minBrightness, maxBrightness, subtBackgroundSigma, subtBackgroundOptStr, subtBackgroundOptArray;
var blurSigma, thresholdMethodArray, thresholdMethod, minThreshold, maxThreshold, darkBackground, watersheldFillHole, minSize, maxSize;
var minCircularity, maxCircularity, edgesExclusion, holesInclusion;
	
macro "setupManualThresholdSegmentation" {

	setLocation_Log();
	print("############ Start Manual segmentation #############");
	
	// Initialisation
	core = getDirectory("macros") + "za_library/core/";
	utils = getDirectory("macros") + "za_library/utils/";
	roiManager("reset");
	close("thresholdSetting.csv");
	thresholdMethodArray = getList("threshold.methods");
	thresholdMethodArray[thresholdMethodArray.length] = "Manual";
	testMode = false;
	usedTestImage = false;

	/// Test script
	if (usedTestImage) {
		print("## Test mode activated ##");
		close("*");
		open("/home/vincent/code/CustomZoneAnalyzer/imgTest/img/VH31-CB-14dpt-bottom.tif_HeartB2.tiff");
		imgTitle = getTitle();
		channelArray = newArray("marker1","marker2","marker3");
		output = getDirectory("temp");
		mode = "setup";
		Table.create("thresholdSetting.csv");
		Table.update();
		
		run("Split Channels");
		setLocation_multipleImg();
		
		for (channel = 0; channel < channelArray.length; channel++) {
			selectImage("C"+ channel+1 + "-" + imgTitle);
			rename(channelArray[channel]);
			setUpVariable();
			setUp_manualThresholdSegmentation(channelArray[channel], "setup");
		}
		
	////////////////////////////////
	/// Script used outside testMode 
	} else {
		// Get and check argument
		arg = getArgument();
		if(testMode) print("String of Argument: " + arg);								
		arg=split(arg, "||");
		if(testMode) {
			print("Array of Argument: ");
			Array.print(arg);
		}
		
		if (arg.length != 3) exit("Error in manual segmentation macro: Need three argument :\n"+
								"name of the channel: This image should one chonnel, one slice, one frame. The title should be the name of the marker/channel\n"+
								"output: the directory to czaSetting/SOI or ZOI\n"+
								"mode: is either setup or segmentation\n"+
								"Each variable are in a single string, without space, separated by ||");
		imgTitle = arg[0];
		output = arg[1];
		mode = arg[2];
		if(testMode) {
			print("imgTitle: " + imgTitle);
			print("output: " + output);
			print("mode: " + mode);
		}
		
		selectImage(imgTitle);
		getDimensions(width, height, channels, slices, frames);
		if (channels > 1 || slices > 1 || frames >1) exit("Error in manual segmentation macro: Image should have one channel, one slice and one frame");
		if (!File.exists(output)) exit("Error in manual segmentation macro: output path does not exit");
		if (mode != "setup" && mode != "segmentation") exit("Error in manual segmentation macro: invalid mode option (accept only setup or segmentation");
		
		
		// Check whether a thresholdSetting.csv is present in output 
		// Load variable is present, otherwise create it
		runMacro(utils+"ensureTable.ijm", "thresholdSetting.csv||"+output);
		runMacro(utils+"openTableIfExists.ijm", "thresholdSetting.csv||"+output);
		
		// Start segmentation by the number of row found in thresholdSetting
		/// Find appropriate setting if exists
		alreadySet = false;
		if (Table.size>0) {
			selectWindow("thresholdSetting.csv");
			nameChannelArray = Table.getColumn("channel");

			for (channel = 0; channel < nameChannelArray.length; channel++) {
				if (imgTitle == nameChannelArray[channel]) {
					print("Threshold for " + nameChannelArray[channel] + " found");
					selectWindow("thresholdSetting.csv");
					print("");
					print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
					needConversion = checkAndGetColumn("needConversion", "int", channel);
					minBrightness = checkAndGetColumn("minBrightness", "int", channel);
					maxBrightness = checkAndGetColumn("maxBrightness", "int", channel);
					subtBackgroundSigma = checkAndGetColumn("subtBackgroundSigma", "int", channel);
					
					if (Table.columnExists("subtBackgroundOptStr")) {
						subtBackgroundOptStr = Table.getString("subtBackgroundOptStr", channel);
						print("Column **subtBackgroundOptStr** found and contains: " + subtBackgroundOptStr);
						subtBackgroundOptArray = newArray(false,false,false,false);
						if (subtBackgroundOptStr.contains("light")) subtBackgroundOptArray[0] = true;
						if (subtBackgroundOptStr.contains("create")) subtBackgroundOptArray[1] = true;
						if (subtBackgroundOptStr.contains("sliding")) subtBackgroundOptArray[2] = true;
						if (subtBackgroundOptStr.contains("disable")) subtBackgroundOptArray[3] = true;
						print("After conversion to array");
						Array.print(subtBackgroundOptArray);
						print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
					} else {
						exit("Error in manual segmentation macro: subtBackgroundOptStr column not found.\n thresholdSetting.csv in SOI/ROI folder corrupted. \n Need to delete it");
					}
					
					blurSigma = checkAndGetColumn("blurSigma", "int", channel);
					minThreshold = checkAndGetColumn("minThreshold", "int", channel);
					maxThreshold = checkAndGetColumn("maxThreshold", "int", channel);
					thresholdMethod = checkAndGetColumn("thresholdMethod", "str", channel);
					darkBackground = checkAndGetColumn("darkBackground", "int", channel);
					watersheldFillHole = checkAndGetColumn("watersheldFillHole", "str", channel);
					minSize = checkAndGetColumn("minSize", "int", channel);
					maxSize = checkAndGetColumn("maxSize", "int", channel);
					minCircularity = checkAndGetColumn("minCircularity", "int", channel);
					maxCircularity = checkAndGetColumn("maxCircularity", "int", channel);
					edgesExclusion = checkAndGetColumn("edgesExclusion", "int", channel);
					holesInclusion = checkAndGetColumn("holesInclusion", "int", channel);
					alreadySet = true;
					break;
				}
			}
		}
		
		/// If not exit, setup required variable
		if(!alreadySet) {
			if (mode == "segmentation") exit("Error in manual segmentation macro: setting for" + imgTitle + "NOT found.\nYou need to first set up the threshold setting before performing segmentation");
			print("Threshold setting for " + imgTitle + " NOT found");
			print("Initiate Threshold Setting for " + imgTitle);
			selectImage(imgTitle);
			setUpVariable();
		}
	
		/// Perform thresholding
		setUp_manualThresholdSegmentation(imgTitle, mode);
	}
		
	///////FUNCTION	
	function checkAndGetColumn(nameColumn, type, channel) {
		//Function to check whether column are present or not
		if (Table.columnExists(nameColumn)) {
			if (type == "int") col = Table.get(nameColumn, channel);
			if (type == "str") col = Table.getString(nameColumn, channel);
			print("Column **" + nameColumn + "** found and contains: " + col);
			print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
			return col;
		} else {
			exit("Error in manual segmentation macro:"+ nameColumn +" column not found.\n thresholdSetting.csv in SOI/ROI folder corrupted. \n Need to delete it");
		}
	}
					
	function setUpVariable() {
		// Setup variable
		if(testMode) print("Initiale variables");
		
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
			minThreshold = 255;
			maxThreshold = 255;
		} else if(bitDepth() == 16 ) {
			maxBrightness = 68535;
			minThreshold = 68535;
			maxThreshold = 68535;
		} else if(bitDepth() == 32 ) {
			maxBrightness = 2147483647;
			minThreshold = 2147483647;
			maxThreshold = 2147483647;
		}
		
		minBrightness = 0;
		thresholdMethod = "Manual";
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

	function setUp_manualThresholdSegmentation(imgTitle, mode) {
		// Main macro 
		
		// Initialisation
		if (mode == "segmentation" && testMode == false) setBatchMode(true); 
		close("Mask");
		close("*_BrightnessStep");
		close("*_BRBStep");
		close("*_ThresholdStep");
		close("*_AnalyseParticleStep");
		roiManager("reset");
		resetMinAndMax;
		resetThreshold;
		
		selectImage(imgTitle);
		if (mode == "setup") duplicateIf(imgTitle, imgTitle+"_Initial");		
		setUpThresholdingSetting = true;
		step = "brightness";		
		
		while (setUpThresholdingSetting) {
			
			//STEP1: Enhance contrast / Brightness
			/////////////////////
			if (step == "brightness") {
				if (mode == "setup") {
					print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
					print("Step: Adjust brightness");
					
					close(imgTitle+"_BrightnessStep");
					selectImage(imgTitle+"_Initial");
					run("Duplicate...", "title="+imgTitle+"_BrightnessStep");
					setLocation_multipleImg();
					selectImage(imgTitle+"_BrightnessStep");
					setMinAndMax(minBrightness, maxBrightness);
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
					
					selectImage(imgTitle+"_BrightnessStep");
				
				} else if (mode == "segmentation") {
					print("Adjust brightness...");
					selectImage(imgTitle);
				}
				
				setMinAndMax(minBrightness, maxBrightness);
				run("Apply LUT");
				step = "brb";
				
				if (testMode) {
					waitForUser("Is " + imgTitle+"_BrightnessStep open ? Is brightness modified?");
					print("step: "+ step);
				}
			}
		
			/////////////////////
			
			//STEP2: Blur or Remove background from the image
			/////////////////////
			if (step == "brb") {
				if (mode == "setup") {
					print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
					print("Step: Add Blur / Remove Background");
					close(imgTitle+"_BRBStep");
					selectImage(imgTitle+"_BrightnessStep");
					run("Duplicate...", "title="+imgTitle+"_BRBStep");
					setLocation_multipleImg();
					selectImage(imgTitle+"_BRBStep");
				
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
					
					print("Substract background: ");
					subtBackgroundSigma = Dialog.getNumber();
					print("Sigma: " + subtBackgroundSigma);
					subtBackgroundOptStr = "";
					if (Dialog.getCheckbox()) subtBackgroundOptStr = subtBackgroundOptStr + " light";
					if (Dialog.getCheckbox()) subtBackgroundOptStr = subtBackgroundOptStr + " create";
					if (Dialog.getCheckbox()) subtBackgroundOptStr = subtBackgroundOptStr + " sliding";
					if (Dialog.getCheckbox()) subtBackgroundOptStr = subtBackgroundOptStr + " disable";
					print("Option: " + subtBackgroundOptStr);
					
					print("Add blur: ");
					blurSigma = Dialog.getNumber();
					print("Gaussian blur - sigma: " + blurSigma);
					
					choice = Dialog.getRadioButton();
				
					if (choice == "Go to next step: set up thresholding") {
						print("Go to the next step");
						step = "threshold";
						
						//Process images
						close(imgTitle+"_BRBStep");
						selectImage(imgTitle+"_BrightnessStep");
						run("Duplicate...", "title="+imgTitle+"_BRBStep");
						selectImage(imgTitle+"_BRBStep");
						if (subtBackgroundSigma>0) run("Subtract Background...", "rolling="+subtBackgroundSigma+subtBackgroundOptStr);
						if (blurSigma>0) run("Gaussian Blur...", "sigma="+blurSigma);
					
					} else if (choice ==  "Go to previous step: set up brightness") {
						print("Go to the previous step");
						step = "brightness";
						
					} else {
						print("Reset image");
					}
				} else if (mode == "segmentation") {
					print("Perform subtract background/blurring...");
					selectImage(imgTitle);
					step = "threshold";
					if (subtBackgroundSigma>0) run("Subtract Background...", "rolling="+subtBackgroundSigma+subtBackgroundOptStr);
					if (blurSigma>0) run("Gaussian Blur...", "sigma="+blurSigma);

				}
				
				if (testMode) {
					waitForUser("Is " + imgTitle+"_BRBStep open ? Is modified?");
					print("step: "+ step);
				}
			}
			
			/////////////////////
				
			//STEP3: Define Thresholding
			/////////////////////
			if(step == "threshold") {
				if (mode == "setup") {
					print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
					print("Step: Adjust Threshold");
					
					close(imgTitle+"_ThresholdStep");
					close("Mask");
					selectImage(imgTitle+"_BRBStep");
					run("Duplicate...", "title="+imgTitle+"_ThresholdStep");
					setLocation_multipleImg();
					selectImage(imgTitle+"_ThresholdStep");
					setThreshold(minThreshold, maxThreshold);
					
					//To detect automatically whether the background is dark or light
					darkBackground = runMacro(utils+"isDarkBackground.ijm");
					setUpThreshold(); // This function is just bellow in the step 3 block
					
					setLocation_ROIManager();
					setLocation_Threshold();
			
					Dialog.createNonBlocking("Threshold step");
					setLocation_Dialog();
					Dialog.addMessage("Threshold: open it in Image>Adjust>Threshold...");
					Dialog.addChoice("Choose a threshold method: ", thresholdMethodArray, thresholdMethod);
					Dialog.addMessage("If you are using 'Manual' mode, fine-tune the threshold setting in the 'Threshold' window.");
					Dialog.addMessage("");
					Dialog.addCheckbox("Dark background", darkBackground);
					Dialog.addMessage("Note: do not click on Apply");
					Dialog.addMessage("");
					Dialog.addChoice("For mask creation, do you want to fill hole and perform watersheld", newArray("None", "Watersheld", "Fill hole", "Watersheld and then fill hole", "Fill hole and then watersheld"), watersheldFillHole);
					Dialog.addMessage("");
					Dialog.addRadioButtonGroup("What do you want to do?", newArray("Try segmentation", "Go to previous step: set up Blur and Remove Background"), 2, 1, "Try segmentation");
					Dialog.show();
					
					getThreshold(minThreshold, maxThreshold);
					thresholdMethod = Dialog.getChoice();
					darkBackground = Dialog.getCheckbox();
					watersheldFillHole = Dialog.getChoice();
					
					print("Threshold Method: " + thresholdMethod);
					print("Minimal Threshold: " + minThreshold);
					print("Maximal Threshold: " + maxThreshold);
					print("Dark background: " + darkBackground);				
					choice = Dialog.getRadioButton();
					resetThreshold;
				
					if (choice=="Try segmentation") {
						print("Try segmentation");
						
						close(imgTitle+"_ThresholdStep");
						close("Mask");
						selectImage(imgTitle+"_BRBStep");
						run("Duplicate...", "title="+imgTitle+"_ThresholdStep");
						setLocation_multipleImg();
						selectImage(imgTitle+"_ThresholdStep");
						run("Duplicate...", "title=Mask");
						
						// set autoThresholding option
						setUpThreshold();
						run("Convert to Mask");
						doWatersheldFillHole();
	
						// Perform an analyse particle to get them all to show to user what are selected.
						run("Analyze Particles...", "  show=Overlay add");
						nROIa = roiManager("count");
						print("Number of ROI detected (Analyzed particle select all): " + nROIa);
						setLocation_multipleImg();
						selectImage(imgTitle+"_BrightnessStep");
						roiManager("Show All without labels");
						setLocation(0.20*screenWidth(), 0*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
						selectImage("Mask");
						setLocation(0.20*screenWidth(), 0.50*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
						
						Dialog.createNonBlocking("Check Thresholding");
						setLocation_Dialog();
						Dialog.addMessage("Check the thresholding on the image " + imgTitle+"_ThresholdStep");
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
				
				} else if (mode == "segmentation") {
					print("Thresholding...");
					selectImage(imgTitle);
					setUpThreshold();
					run("Convert to Mask");
					doWatersheldFillHole();
					step = "analyseParticle";
				}
				
				if (testMode) {
					waitForUser("Is " + imgTitle+"_ThresholdStep and mask open ?");
					print("step: "+ step);
				}
			
				//// Function setUpThreshold and watersheld ////
				function setUpThreshold() { 
					// function description
					if (thresholdMethod != "Manual") {
						if (darkBackground) {
							setAutoThreshold(thresholdMethod + " dark");
						} else {
							setAutoThreshold(thresholdMethod);
						}
					} else {
						if (darkBackground) {
							setAutoThreshold("dark");
						} else {
							setAutoThreshold();
						}
						setThreshold(minThreshold, maxThreshold);
					}
				}
				
				function doWatersheldFillHole() { 
					// Performing watersheld Fill hole according user input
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
				}
				///////////////////////////////////////////////
			}
			
			/////////////////////
			
			// STEP4: Define parameter for analyse particle
			/////////////////////
			if (step == "analyseParticle") {
				if (mode == "setup") {
					print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
					print("Step: Set up Analyse Particles");
					
					close(imgTitle+"_AnalyseParticleStep");
					selectImage("Mask");
					run("Duplicate...", "title="+imgTitle+"_AnalyseParticleStep");
					setLocation_multipleImg();
					selectImage(imgTitle+"_BrightnessStep");
					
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
					selectImage(imgTitle+"_AnalyseParticleStep");
					doAnalyzeParticle();
					nROIb = roiManager("count");
					print("Number of ROI detected (Analyzed particle select all): " + nROIb);
					
					selectImage(imgTitle+"_BrightnessStep");
					roiManager("show none");
					roiManager("Show All without labels");
					setLocation(0.20*screenWidth(), 0*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
					selectImage(imgTitle+"_AnalyseParticleStep");
					setLocation(0.20*screenWidth(), 0.50*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
					
					Dialog.createNonBlocking("Check Analyse particle step");
					setLocation_Dialog();
					Dialog.addMessage("The front-most windows is the image from the step 'Adjust brightness'");
					Dialog.addMessage("Check whether the particles of interest are correctly segmented");
					Dialog.addMessage("");
					Dialog.addMessage("The previous Analyze Particle segmented " + nROIa + " ROI");
					Dialog.addMessage("This new one segmented " + nROIb + " ROI");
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
				} else if (mode == "segmentation") {
					print("Analyze particle...");
					selectImage(imgTitle);
					doAnalyzeParticle();
					setUpThresholdingSetting = false;
				}
				
				if (testMode) {
					waitForUser("Is " + imgTitle+"_AnalyseParticleStep ? Is ROI added ?");
					print("step: "+ step);
				}
				
			///// Function doAnalyzeParticle/////
			function doAnalyzeParticle() { 
				// Perform analyze particle according user input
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
	}
		
		/////////////////////
		
		// Save data in table
		/////////////////////
		if (mode == "setup") {
			print("Saving threshold setting...");
			selectWindow("thresholdSetting.csv");
			size = Table.size();
			for (n = 0; n < size; n++) {
				channelName = Table.getString("channel", n);
				if (imgTitle == channelName) {
					print("Reset setting for " + imgTitle);
					break;
				}
			}
			Table.set("channel", n, imgTitle);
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
			
			print("Threshold Setting saved in " + output);
			print("Configuration done for " + imgTitle);
		}
		
		if (mode == "segmentation" && testMode == false) setBatchMode(false);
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


