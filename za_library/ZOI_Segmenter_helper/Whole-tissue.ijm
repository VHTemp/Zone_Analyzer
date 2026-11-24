// Main script from Zone Analyzer Plugin 
// Author : Dr. Vincent Hisler

// This script is to help user to define ROI of the whole object of interest (tissue, embryo...)

// Plan
	// - Initialization
		// - Global Variable
		// - General option
		// - Library
		// - Get Argument
		// - Define Directory
		
	// - Main code
	// - Main function

macro "Whole-tissue" {
	print("Start segmenter to define Whole-tissue");
	
	//===========================================================//

	// Initialization
	/// Global variable
	var core, utils, zoiDir, zoiSettingDir;
	var imgTitle, lastImgTitle;
	var channel, isThresholdSettingPresent, mode;
	
	/// Option
	requires("1.54j");
	setOption("ExpandableArrays", boolean);
	
	/// Library
	core = getDirectory("macros") + "za_library/core/";
	utils = getDirectory("macros") + "za_library/utils/";
	
	/// Get Argument
	zoiDir = getArgument();
	
	/// Get Directory
	parentDir = File.getParent(dir);
	zoiSettingDir = parentDir+File.separator+"za_setting"+File.separator+"ZOI"+File.separator;
	runMacro(utils+"ensureDirectory.ijm", "Whole-tissue||"+zoiSettingDir);
	zoiSettingDir = zoiSettingDir+"Whole-tissue"+File.separator;
	
	//===========================================================//
	
	// Main code
	imgTitle = getTitle();
	channel = "composite";
	mode = askUserMode();	
	lastImgTitle = runMacro(core+"setupManualThresholdSegmentation.ijm"); // Required 3 arguments (
															// - nameChanne
															// - settingDir: Where setting for thresholding are saved: 
																			// in za_setting/ZOI/Whole-tissue/
															// - mode: setup or batch)
	
	finalSegmentation();
	correctZoiOpt = "Continue/Open next image||Redraw manually||"+
					"Combine||Remove||Delete||Stop Segmentation";
					
	action = runMacro(core+"correctZoi.ijm", correctZoiOpt+"||"+imgTitle+"||"+zoiDir);		// correctZoi save zoi in zoiDir.
	
	if (action=="Stop Segmentation") {
		close("*");
		exit;
	}
	
	askUserContinueMode();
	
	//===========================================================//
	
	//Main function
	
	//----------------------//
	
	function askUserMode() { 
		isThresholdSettingPresent = TablerunMacro(utils+"ensureTable", "thresholdSetting.csv||"zoiSettingDir);
	
		if(isThresholdSettingPresent == 0) {
			mode = "setup";
		
		} else {	
			if (!isOpen("mode")) {
			
				Dialog.create("Threshold Setting Found");
				Dialog.addMessage("Threshold Setting found in " + zoiSettingDir);
				Dialog.addMessage("Do you want to: "
				Dialog.addMessage("		- use them directly on all images");
				Dialog.addMessage("		- or verify them step by step");
				Dialog.addChoice("Do you want to use them directly on all images", newArray("Batch processing", "Check"));
				Dialog.show();
				
				if (Dialog.getChoice() == "Batch processing") 	mode = "batch";
				else 											mode = "setup";
				
				Table.create("mode");
				Table.set("mode", 0, mode);
				Table.update;
			}
			
			if (isOpen("mode")) {
				selectWindow("mode");
				mode = Table.get("mode", 0);
			}
			return mode;
		}
	}
	
	//----------------------------//
	
	function askUserContinueMode() {
		if (mode == "setup") {
			Dialog.create("Stay in setup");
			Dialog.addMessage("You are in setup mode.");
			Dialog.addChoice("Do you want to stay with it?", newArray("yes","no"), "yes");
			Dialog.show();
			
			if (Dialog.getChoice() == "no") {
				print("Whole-tissue macro; switch to batch mode");
				selectWindow("mode");
				Table.set("mode", 0, mode);
				Table.update;
			} else {
				print("Whole-tissue macro; stay in setup mode");
			}
		}
	}
	
	//------------------------------//
	
	function finalSegmentation() { 
		// Final step to try to get as much as possible the whole tissue without cavity
		
		selectImage(lastImgTitle);
		rename("Mask");
		
		if(roiManager("count")<10) {
			if(roiManager("count")>1) {
				n = roiManager("count");
				columns = 4;
				rows = Math.floor((n/columns)+1);
				
				roiNameList = newArray(n);
				checkArray = newArray(n);
				
				if (roiManager("count")<5) 	checkArray = Array.fill(checkArray, false);
				else 						checkArray = Array.fill(checkArray, true);
				roiNameList = Array.getSequence(n);
				
				selectImage("Mask");
				setLocation(0.20*screenWidth(), 0*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
		
				selectImage(lastImgTitle);
				setLocation(0.20*screenWidth(), 0.50*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
				
				Dialog.create("ROI to keep");
				Dialog.setLocation(screenWidth()*0.67,screenHeight()*0.12);
				Dialog.addMessage("Choose the ROI(s) do correspond to the ventricle according the number");
				Dialog.addMessage("If no number appears on the Mask image, clisk on 'Labels' within ROI Manager windows");
				Dialog.addCheckboxGroup(rows, columns, roiNameList, checkArray);
				Dialog.show();
				
				ROIToDeleteList = newArray();
				nameROIToDelete = newArray();
				count = 0;
				for (ROIToKeep = 0; ROIToKeep < n; ROIToKeep++) {
					if(Dialog.getCheckbox()==0){
						// If checkbox is not checked, then must delete the ROI.
						ROIToDeleteList[count] = ROIToKeep;
						nameROIToDelete[count] = ROIToKeep+1;
						count++;
					}
				}
				
				print("Chosen ROI to delete: ");
				if (count ==0) {
					print("No ROI to delete");
				} else {
					Array.print(nameROIToDelete);
					roiManager("select", ROIToDeleteList);
					roiManager("delete");
					roiManager("deselect");
				}
				makeNewMask();
			}
			
			/// Third, in case the section contains mutliple big hole, try to fill these hoes using convexify from MorphoLibJ
			roiManager("reset");
			selectImage("Mask");
			run("Analyze Particles...", "size="+avrSize+"-Infinity show=Overlay include summarize add");
			
			if(roiManager("count")>1) {
				percROI=Table.get("%Area", 0);
				erodeSize = Math.sqrt(width * height * percROI)*0.01;
				run("Convexify");
				roiManager("deselect");
				roiManager("delete");
				selectImage("Mask-convex");
				run("Analyze Particles...", "size="+avrSize+"-Infinity add");
				roiManager("select", 0);
				run("Enlarge...", "enlarge=-"+erodeSize+" pixel");
				roiManager("update");
				close("Mask-convex");
				selectImage("Mask");
				roiManager("select", 0);
				
				if (max > 130) {
						setForegroundColor(0, 0, 0);
						setBackgroundColor(255, 255, 255);
					}
				if (max < 124) {
						setForegroundColor(255, 255, 255);
						setBackgroundColor(0, 0, 0);
					}
				
				roiManager("fill");
			}
			
			// Fourth, in the case when section still contains part of several ROI (instead of a single one), enlarge the ROI to make them overlaping.
			// This will allow analyze particle to define a single ROI
			roiManager("reset");
			selectImage("Mask");
			run("Analyze Particles...", "size="+avrSize+"-Infinity show=Overlay include add");
		
			if(roiManager("count")>1) {
				enlargeCount = 0;
				for (count = 0; count < 5; count++) {
					n = roiManager("count");
					print(n + " ROI detected");
					roiManager("deselect");
				
		
					print("Enlarge the " +n+ " ROI of 15 pixels");
					for (roi = 0; roi < n; roi++) {
						roiManager("select", roi);
						run("Enlarge...", "enlarge=15 pixel");
						roiManager("add");
						roiManager("Update");
					}
					enlargeCount++;
					
					combine = Array.getSequence(roiManager("count"));
					roiManager("Select", combine);
					roiManager("Combine");
					roiManager("add");
					roiManager("Select", combine);
					roiManager("delete");
					makeNewMask();
					roiManager("reset");
					run("Analyze Particles...", "size="+avrSize+"-Infinity show=Overlay display include add");
					if (roiManager("count") == 1) break;
				}
				
				if (roiManager("count") > 1) { /// After 5 round or enlargement, stop the loop and get the biggest ROI
					run("Analyze Particles...", "size=0-Infinity show=Overlay display include add");
					selectWindow("Results");
					areaArray = Table.getColumn("Area");
					index = ArrayFindMaxIndex(areaArray);
			
					n = roiManager("count");
					roiToDelete = newArray();
					count = 0;
					for (i = 0; i < n; i++) {
						if (i !=index) {
						roiToDelete[count] = i;
						count++;
						}
					}
			
					Array.print(roiToDelete);
					roiManager("select", roiToDelete);
					roiManager("delete");
				}
				
				roiManager("select", 0);
				for (enlarge = 0; enlarge < enlargeCount; enlarge++) {
					run("Enlarge...", "enlarge=-15 pixel");
				}
			}
		} else {
			setTool("freehand");
			selectImage(imgTitle);
			roiManager("deselect");
			roiManager("delete");
			waitForUser("There are too many ROIs to define the section semi-automatically.\nPlease circle it manually.");
			roiManager("add");
		}
		
		selectImage(imgTitle);
		setForegroundColor(0, 255, 255);
		setLocation_img();
		
		if (roiManager("count") == 0) {
			setTool("freehand");
			selectImage(imgTitle);
			waitForUser("Error during semi-automatic segmentation of the section.\nPlease circle it manually.");
			roiManager("add");
		}
		roiManager("select", 0);
		roiManager("rename", "tissue");
		
	}
	
	//---------------------------------//
	
	function makeNewMask() {
			close("Mask");
			newImage("Mask", "8-bit black", width, height, 1);
			selectArray = Array.getSequence(roiManager("count"));
			roiManager("select", selectArray);
			setForegroundColor(255, 255, 255);
			setBackgroundColor(0, 0, 0);
			roiManager("Fill");
			run("Convert to Mask");
			run("Fill Holes");
	}
	
	//---------------------------------//


	

}
