// Macro to setup threshold-base segmentation from gray scale image

///Macro needs the following variable
/// name of the image. This image should one chonnel, one slice. The title should be the name of the marker/channel
/// output is the directory to za_setting/SOI or ZOI, 
/// mode is either setup or segmentation
var core, utils;
var mode, testMode, imgTitle, alreadySet, needConversion, minBrightness, maxBrightness, subtBackgroundSigma, subtBackgroundOptStr, subtBackgroundOptArray;
var blurSigma, thresholdMethodArray, thresholdMethod, minThreshold, maxThreshold, darkBackground, watershedFillHole, minSize, maxSize;
var minCircularity, maxCircularity, edgesExclusion, holesInclusion;
	
macro "setupManualThresholdSegmentation" {
	print("############ Start Manual segmentation #############");
	core = getDirectory("macros") + "za_library/core/";
	utils = getDirectory("macros") + "za_library/utils/";

	
	// Initialisation
	runMacro(utils+"/setROIManagerLocation.ijm");
	
	close("thresholdSetting.csv");
	thresholdMethodArray = getList("threshold.methods");
	thresholdMethodArray[thresholdMethodArray.length] = "Manual";
	testMode = false;
	usedTestImage = false;

	/// Test script
	if (usedTestImage) {
		mode = "testMode";
		print("## Test mode activated ##");
		close("*");
		open("/home/vincent/code/CustomZoneAnalyzer/imgTest/img/VH31-CB-14dpt-bottom.tif_HeartB2.tiff");
		imgTitle = getTitle();
		channelArray = newArray("marker1","marker2","marker3");
		output = getDirectory("temp");
		Table.create("thresholdSetting.csv");
		Table.update();
		
		run("Split Channels");
		runMacro(utils+"/setMultipleImagesLocation.ijm");
		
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
		if (mode != "setup" && mode != "batch") exit("Error in manual segmentation macro: invalid mode option (accept only setup or batch");
		
		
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
					watershedFillHole = checkAndGetColumn("watershedFillHole", "str", channel);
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
			if (mode == "batch") exit("Error in manual segmentation macro: setting for" + imgTitle + "NOT found.\nYou need to first set up the threshold setting before performing segmentation");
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
			Dialog.setLocation(screenWidth()*0.67,screenHeight()*0.12);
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
		darkBackground = "none";
		blurSigma = 0;
		subtBackgroundSigma = 0;
		subtBackgroundOptArray = newArray(false,false,false,false);
		subtBackgroundOptStr = "none";
		watershedFillHole = "none";
		minSize = 0;
		maxSize = "Infinity";
		minCircularity = 0.00;
		maxCircularity = 1.00;
		edgesExclusion = false;
		holesInclusion = false;
		
		print("Initial setting loaded...");
	}	

	function setUp_manualThresholdSegmentation(imgTitle, mode) {
		// Main macro 
		
		// Initialisation
		if (mode == "batch" && testMode == false) setBatchMode(true); 
		close("Mask");
		close("*_BrightnessStep");
		close("*_SBBStep");
		close("*_ThresholdStep");
		close("*_AnalyseParticleStep");
		roiManager("reset");
		resetMinAndMax;
		resetThreshold;
		
		selectImage(imgTitle);
		if (mode == "setup") {
			runMacro(utils+"/getOrCreateImgDuplicate.ijm",imgTitle+"||"+imgTitle+"_Initial");
			runMacro(utils+"/setMultipleImagesLocation.ijm");
			selectImage(imgTitle+"_Initial");
		}
		
		setUpThresholdingSetting = true;
		step = "brightness";		
		
		while (setUpThresholdingSetting) {
			
			//STEP1: Enhance contrast / Brightness
			/////////////////////
			if (step == "brightness") {
				action = "Go to next step: Subtract Background and Blur";	
				
				if (mode == "setup") {
					imgTitleBefore = imgTitle+"_Initial";
					imgTitleAfter = imgTitle+"_BrightnessStep";
				} else {
					imgTitleBefore = imgTitle;
					imgTitleAfter = imgTitle;
				}
				
				arg = runMacro(core+"/interactiveBrightness.ijm", 	mode+"||"+imgTitleBefore+"||"+imgTitleAfter+"||"+
																	minBrightness+"||"+maxBrightness+"||"+action);
				if (mode == "setup") {
					arg = split(arg, "||");				
					step = arg[0];
					minBrightness = arg[1];
					maxBrightness = arg[2];
					
					if (step == "[aborted]") 	exit;
					else 						step = "sbb";
					
				} else {
					step = "sbb";
				}
			}
		
			/////////////////////
			
			//STEP2: Blur or Remove background from the image
			/////////////////////
			if (step == "sbb") {
			
				// setSubtractBackgroundAndBlue required an action string with First: "Go to next step: ..." and Second: "Go to previous step: ...";				
								
				if (mode == "setup") {
					action = "Go to next step: set up Threshold,Go to previous step: set up brightness";
					imgTitleBefore = imgTitle+"_BrightnessStep";
					imgTitleAfter = imgTitle+"_SBBStep";
					
				} else {
					action = "Go to next step: set up Threshold";
					imgTitleBefore = imgTitle;
					imgTitleAfter = imgTitle;
				}
				
				// setSubtractBackgroundAndBlue required an action string with First: "Go to next step: ..." and Second: "Go to previous step: ...";
				arg = runMacro(core+"/interactiveSubtractBackgroundAndBlur.ijm", 	mode+"||"+imgTitleBefore+"||"+imgTitleAfter+"||"+
																					subtBackgroundSigma+"||"+subtBackgroundOptStr+"||"+
																					blurSigma+"||"+action);
				
				if (mode == "setup") {
					arg = split(arg, "||");				
					step = arg[0];
					subtBackgroundSigma = arg[1];
					subtBackgroundOptStr = arg[2];
					blurSigma = arg[3];
					
					if (step == "[aborted]") 									exit;
					else if (step == "Go to next step: set up Threshold") 	step = "threshold";
					else if (step == "Go to previous step: set up brightness") 	step = "brightness";
				
				} else {
					step = "threshold";
				}
				
			}
			
			/////////////////////
				
			//STEP3: Define Thresholding
			/////////////////////
			if(step == "threshold") {
					
				if (mode == "setup") {
					action = "Go to next step: set up Analyse Particle,Go to previous step: set up Subtract Background and Blur";
					imgTitleBefore = imgTitle+"_SBBStep";
					imgTitleAfter = imgTitle+"_ThresholdStep";
					imgToCompare = imgTitle+"_BrightnessStep";
				} else {
					action = "Go to next step: set up Threshold";
					imgTitleBefore = imgTitle;
					imgTitleAfter = imgTitle;
					imgToCompare = "";
				}
				
				// setSubtractBackgroundAndBlue required an action string with First: "Go to next step: ..." and Second: "Go to previous step: ...";	
				arg = runMacro(core+"/interactiveThreshold.ijm", 	mode+"||"+imgTitleBefore+"||"+imgTitleAfter+"||"+darkBackground+"||"+
																	thresholdMethod+"||"+minThreshold+"||"+maxThreshold+"||"+
																	watershedFillHole+"||"+imgToCompare+"||"+action);
				
				if (mode == "setup") {
					arg = split(arg, "||");				
					step = arg[0];
					thresholdMethod = arg[1];
					minThreshold = arg[2];
					maxThreshold = arg[3];
					darkBackground = arg[4];
					
					if (step == "[aborted]") 														exit;
					else if (step == "Go to next step: set up Analyse Particle") 					step = "analyseParticle";
					else if (step == "Go to previous step: set up Subtract Background and Blur") 	step = "sbb";
				
				} else {
					step = "analyseParticle";
				}
				
			}
			
			/////////////////////
			
			// STEP4: Define parameter for analyse particle
			/////////////////////
			if (step == "analyseParticle") {
			
				if (mode == "setup") {
						action = "Go to next step: open next Image/channel, Go to previous step: set up Threshold";
						imgTitleBefore = imgTitle+"_ThresholdStep";
						imgTitleAfter = imgTitle+"_AnalyseParticleStep";
						imgToMeasure = imgTitle+"_SBBStep";
						imgToCompare = imgTitle+"_BrightnessStep";
	
				} else {
					action =  "Go to next step: open next Image/channel";
					imgTitleBefore = imgTitle;
					imgTitleAfter = imgTitle;
					imgToCompare = "";
				}
				
				arg = runMacro(core+"/interactiveAnalyzeParticle.ijm", 	mode+"||"+imgTitleBefore+"||"+imgTitleAfter+"||"+
																		minSize+"||"+maxSize+"||"+
																		minCircularity+"||"+maxCircularity+"||"+
																		edgesExclusion+"||"+holesInclusion+"||"+
																		imgToMeasure+"||"+imgToCompare+"||"+
																		action);
					
				
				if (mode == "setup") {
							arg = split(arg, "||");				
							step = arg[0];
							minSize = arg[1];
							maxSize = arg[2];
							minCircularity = arg[3];
							maxCircularity = arg[4];
							edgesExclusion = arg[5];
							holesInclusion = arg[6];
							
							if (step == "[aborted]") 										exit;
							else if (step == "Go to next step: open next Image/channel") 	setUpThresholdingSetting = false;
							else if (step == "Go to previous step: set up Threshold") 		step = "threshold";
						
				} else {
					setUpThresholdingSetting = false;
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
			Table.set("watershedFillHole", n, watershedFillHole);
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
		
		if (mode == "batch") setBatchMode(false);
	}
}


