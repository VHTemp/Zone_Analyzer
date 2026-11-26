/**
 * @name        interactiveSegmentation
 * @location    macro/za_library/core
 * @description Interactive (setup) or automatic (batch) segmentation of a channel.
 *
 * @usage       title = runMacro(core + "interactiveSegmentation.ijm", thresholdOption);
 *
 * @param nameChannel  Name used to rename the image title (channel name)
 * @param settingDir   Folder where threshold settings are saved (za_setting/ZOI/Whole-tissue)
 * @param mode         "setup" or "batch"
 * @param opt          Steps to run, separated by ",": brightness, sbb, threshold, analyzeParticle
 *
 * @return  Title of the last processed image$
 * 
 * @output	save threshold setting as thresholdSetting.csv file in settingDir.
 */

var core, utils;
var mode, testMode, imgTitle, alreadySet, needConversion, minBrightness, maxBrightness, subtBackgroundSigma, subtBackgroundOptStr, subtBackgroundOptArray;
var blurSigma, thresholdMethodArray, thresholdMethod, minThreshold, maxThreshold, darkBackground, watershedFillHole, minSize, maxSize;
var minCircularity, maxCircularity, edgesExclusion, holesInclusion;
var imgTitleBeforeArray, imgTitleAfterArray, imgToMeasure, imgToCompare, stepArray, nameStepArray;
	
macro "interactiveSegmentation" {

	print("############ Start Interactive Segmentation #############");
	core = getDirectory("macros") + "za_library/core/";
	utils = getDirectory("macros") + "za_library/utils/";

	
	// Initialisation
	runMacro(utils+"setROIManagerLocation.ijm");
	
	close("thresholdSetting.csv");
	testMode = false;
	usedTestImage = false;

	// Get and check argument
	arg = getArgument();
	if(testMode) print("String of Argument: " + arg);								
	
	arg=split(arg, "||");
	if(testMode) {
		print("Array of Argument: ");
		Array.print(arg);
	}
	
	if (arg.length != 4) exit("Error in interactiveSegmentation macro: Need three argument :\n"+
							"name of the channel: This image should one chonnel, one slice, one frame. The title should be the name of the marker/channel\n"+
							"output: the directory to czaSetting/SOI or ZOI\n"+
							"mode: is either setup or segmentation\n"+
							"opt: either all, or name of the step separated by ',' between brightness, sbb, threshold, analyzeParticle"
							"Each variable are in a single string, without space, separated by ||");
	imgTitle = arg[0];
	output = arg[1];
	mode = arg[2];
	opt = arg[3];
	
	if(testMode) {
		print("imgTitle: " + imgTitle);
		print("output: " + output);
		print("mode: " + mode);
		print("opt: " + opt);
	}
	
	selectImage(imgTitle);
	getDimensions(width, height, channels, slices, frames);
	if (channels > 1 || slices > 1 || frames >1) exit("Error in interactiveSegmentation macro: Image should have one channel, one slice and one frame");
	if (!File.exists(output)) exit("Error in interactiveSegmentation macro: output path does not exit");
	if (mode != "setup" && mode != "batch") exit("Error in interactiveSegmentation macro: invalid mode option (accept only setup or batch)");
	
	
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
					exit("Error in interactiveSegmentation macro: subtBackgroundOptStr column not found.\n thresholdSetting.csv in SOI/ROI folder corrupted. \n Need to delete it");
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
		if (mode == "batch") exit("Error in interactiveSegmentation macro: setting for" + imgTitle + " NOT found.\nYou need to first set up the threshold setting before performing segmentation");
		print("Threshold setting for " + imgTitle + " NOT found");
		print("Initiate Threshold Setting for " + imgTitle);
		selectImage(imgTitle);
		setUpVariable();
	}
	
	/// Define segmentation step
	setSegmentationStep(opt, mode);

	/// Perform segmentation
	lastImg = segmentation(imgTitle, mode);
	
	return lastImg;
		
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
			exit("Error in interactiveSegmentation macro:"+ nameColumn +" column not found.\n thresholdSetting.csv in SOI/ROI folder corrupted. \n Need to delete it");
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

	function segmentation(imgTitle, mode) {
		// Main macro 
		
		// Initialisation
		close("Mask");
		close("*_initial");
		close("*_brightness");
		close("*_sbb");
		close("*_threshold");
		close("*_analyzeParticle");
		roiManager("reset");
		resetMinAndMax;
		resetThreshold;
		
		selectImage(imgTitle);
		if (mode == "setup") {
			runMacro(utils+"getOrCreateImgDuplicate.ijm",imgTitle+"||"+imgTitle+"_initial");
			runMacro(utils+"setMultipleImagesLocation.ijm");
			selectImage(imgTitle+"_initial");
		}
		
		iStep = 0;
		step = stepArray[iStep];
		
		if (mode == "batch" && testMode == false) setBatchMode(true); 		
		while (true) {
				
				step = stepArray[iStep];
				action = getPossibleAction(iStep, nameStepArray, mode);
				imgTitleBefore = imgTitleBeforeArray[iStep];
				imgTitleAfter = imgTitleAfterArray[iStep];
				
				
			//STEP1: Enhance contrast / Brightness
			/////////////////////
			if (step == "brightness") {
				
				arg = runMacro(core+"interactiveBrightness.ijm", 	mode+"||"+imgTitleBefore+"||"+imgTitleAfter+"||"+
																	minBrightness+"||"+maxBrightness+"||"+action);
				if (mode == "setup") {
					arg = split(arg, "||");				
					step = arg[0];
					minBrightness = arg[1];
					maxBrightness = arg[2];
				} else {
					step = "next step";
				}
				
				iStep = updateIStep(iStep, step, mode);
				continue;				
			}
			
			//STEP2: Blur or Remove background from the image
			/////////////////////
			if (step == "sbb") {
			
				arg = runMacro(core+"/interactiveSubtractBackgroundAndBlur.ijm", 	mode+"||"+imgTitleBefore+"||"+imgTitleAfter+"||"+
																					subtBackgroundSigma+"||"+subtBackgroundOptStr+"||"+
																					blurSigma+"||"+action);
				
				if (mode == "setup") {
					arg = split(arg, "||");				
					step = arg[0];
					subtBackgroundSigma = arg[1];
					subtBackgroundOptStr = arg[2];
					blurSigma = arg[3];
				
				} else {
					step = "next step";
				}
					
					iStep = updateIStep(iStep, step, mode);
					continue;
				
			}
			
			//STEP3: Define Thresholding
			/////////////////////
			if(step == "threshold") {
					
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
				
				} else {
					step = "next step";
				}
					
					iStep = updateIStep(iStep, step, mode);
					continue;
				
			}
			
			// STEP4: Define parameter for analyse particle
			/////////////////////
			if (step == "analyseParticle") {
				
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
				
				} else {
					step = "next step";
				}
					
				iStep = updateIStep(iStep, step, mode);
				continue;
			}
			
			// STEP5: Leave the setting loop
			/////////////////////

			if (step == "moveOn") {
				print("Leave loop");
				break;
			}

		}
		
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
	
	return imgTitleAfter;
	
	}
	
	function setSegmentationStep(opt, mode) { 
		// set imgTitle and step for next interactive segmentation
		print("");
		print("=======================");
		print("Define step for segmentation");
		
		optArray = split(opt, ",");
		allOptArray = newArray("brightness","sbb","threshold","analyzeParticle");
		
		//----------------------------------------------------------//
		if (mode == "setup") {
			
			allOptNameArray = newArray("set up Brightness","set up Subtract Background and Blur","set up Threshold","set up Analyse Particle");
			
			imgTitleBeforeArray = newArray();
			imgTitleBeforeArray[0] = imgTitle+"_initial";
			nimgTitleBefore = 1;
			
			imgTitleAfterArray = newArray();
			nimgTitleAfter = 0;
			
			nameStepArray = newArray();
			stepArray = newArray();
			nStep = 0;
			
			isSbbPresent = false;
			isBrightnessPresent = false;
		
			for (a = 0; a < allOptArray.length; a++) {
				for (o = 0; o < optArray.length; o++) {
					
					if (optArray[o] == allOptArray[a]) {
						
						if (imgTitleBeforeArray.length < optArray.length) {
							imgTitleBeforeArray[nimgTitleBefore] = imgTitle+"_"+allOptArray[a];
							nimgTitleBefore++;
						}
						
						if (imgTitleAfterArray.length < optArray.length) {
							imgTitleAfterArray[nimgTitleAfter] = imgTitle+"_"+allOptArray[a];
							nimgTitleAfter++;
						}
						
						if (optArray[o] == "sbb") isSbbPresent = true;
						if (optArray[o] == "brightness") isBrightnessPresent = true;
						
						nameStepArray[nStep] = allOptNameArray[a];
						stepArray[nStep] = allOptArray[a];
						nStep++;
						
						break;
					}
				}
			}
			
			//Add last action 
			nameStepArray[nameStepArray.length] = "Move on to the next step in the setup process";
			stepArray[stepArray.length] = "moveOn";
			imgTitleAfterArray[imgTitleAfterArray.length] = imgTitleAfterArray[imgTitleAfterArray.length-2]; // new space in array created before getting the value, thus index-1 from right correspond to index from left.
			imgTitleBeforeArray[imgTitleBeforeArray.length] = "";
			
			if (isSbbPresent) 				imgToMeasure = imgTitle+"_sbb";
			else if (isBrightnessPresent)	imgToMeasure = imgTitle+"_brightness";
			else							imgToMeasure = imgTitle+"_initial";
			
			if (isBrightnessPresent)		imgToCompare = imgTitle+"_brightness";
			else							imgToCompare = imgTitle+"_initial";
			
		}
		
		//----------------------------------------------------------//
		if (mode == "batch") {
			
			imgTitleBeforeArray = newArray();
			imgTitleAfterArray = newArray();
			stepArray = newArray();
			nStep = 0;
			
			for (a = 0; a < allOptArray.length; a++) {
				for (o = 0; o < optArray.length; o++) {
					
					imgTitleBeforeArray[o] = imgTitle;
					imgTitleAfterArray[o] = imgTitle;
					if (optArray[o] == allOptArray[a]) {
						stepArray[nStep] = allOptArray[a];
						nStep++;
						break;
					}
				}
			}
		}
		
		//Add last action 
		if (mode == "setup") 	nameStepArray[nameStepArray.length] = "Move on to the next step in the setup process";
		stepArray[stepArray.length] = "moveOn";
		imgTitleAfterArray[imgTitleAfterArray.length] = imgTitleAfterArray[imgTitleAfterArray.length-2]; // new space in array created before getting the value, thus index-1 from right correspond to index from left.
		imgTitleBeforeArray[imgTitleBeforeArray.length] = "";
		
		if (mode == "setup") {
			print("Order of the step: ");
			Array.print(stepArray);
			for (i = 0; i < stepArray.length; i++) {
				n=i+1;
				print("-----------------------");
				print("step" + n + ": " + stepArray[i] );
				print("imgTitleBefore: " + imgTitleBeforeArray[i]);
				print("imgTitleAfter: " + imgTitleAfterArray[i]);
				print(getPossibleAction(i, nameStepArray, mode));
			}
			print("-----------------------");
			print("imgToMeasure: " + imgToMeasure);
			print("imgToCompare: " + imgToCompare);
			print("-----------------------");
			print("nameStepArray: ");
			Array.print(nameStepArray);
			print("imgTitleBeforeArray: ");
			Array.print(imgTitleBeforeArray);
			print("imgTitleAfterArray: ");
			Array.print(imgTitleAfterArray);
		}
	}
	
	function getPossibleAction(i, nameStepArray, mode) { 
		
		// Get name previous step if possible
		if (mode == "setup") {
			
			if(i>0) {
				previousStep = "Previous step: " + nameStepArray[i-1];
			} else {
				previousStep =  "";
			}
			
			// Get name next step
			if(i<stepArray.length) {
				nextStep = "Next step: " + nameStepArray[i];
			} else {
				print("error in getPossibleAction: i > stepArray.length");			
			}
		
			// Make and return action
			if (i == 0) {
				action = nextStep;
			}
			else {
				action = nextStep+","+previousStep;
			}
		} else {
			action = "next step";
		}
		
		return action;
	}
	
	function updateIStep(iStep, step, mode) { 
		// to update step according iStep and setpArray
		
		print("Start updateIStep with iStep = " + iStep);
		if (mode == "setup") {
			if (step == "[aborted]") {
				exit;
			
			} else if (step.contains("next step")) {
				print("Move to next step...");
				iStep++;
			} else if (step.contains("previous step")) 	{
				print("Move to previous step...");
				iStep--; // for iStep == 0, no action possible with previous step (see getPossibleAction(iStep)).
			}
		
		} else if (mode == "batch") {
			iStep++;
		
		} else {
			exit("mode not found in updateIStep function...");
		}
		return iStep;
	}
	
	
}


