// This code is used within the Custome Zone Analyser plugin
// The goal is to help users define the whole tissue section (such as the heart section...)

// Initialization
macro "Whole-section" {
	
	print("Start segmenter to define Whole-section");
	macroName = "Whole-section"; // Just to find out, in the debug window, which macro has a bug
	
	zoiDir = getArgument();
	requires("1.54j");
	core = getDirectory("macros") + "za_library/core/";
	utils = getDirectory("macros") + "za_library/utils/";
	run("Set Measurements...", "area display redirect=None decimal=3");
	setForegroundColor(255, 255, 255);
	setBackgroundColor(0, 0, 0);
	roiManager("reset");
	close("Mask");
	
	/// Flat the image and put it as 8-bits
	imgTitle = getTitle();
	selectImage(imgTitle);
	run("Flatten");
	rename("Mask");
	run("8-bit");
	Image.removeScale; // Remove scale
	
	/// Get dimension of the image and color of the background
	getDimensions(width, height, channels, slices, frames);
	run("Histogram");
	Table.showHistogramTable;
	selectWindow("Histogram of Mask");
	Table.sort("count");
	max = Table.get("value", 255);
	
	if (max > 130) {
		setOption("BlackBackground", false);
		setForegroundColor(0, 0, 0);
		setBackgroundColor(255, 255, 255);
	}
	if (max < 124) {
		setOption("BlackBackground", true);
		setForegroundColor(255, 255, 255);
		setBackgroundColor(0, 0, 0);
	}
	close("Histogram of Mask");
	
	// Start segmentation of the section
	print("Segmentation whole section...");
	
	/// First, get approximativelt the section of interet within mutliple ROI
	selectImage("Mask");
	if (max > 130) setAutoThreshold("IsoData");
	if (max < 124) setAutoThreshold("IsoData dark");
	run("Convert to Mask");
	
	run("Fill Holes");
	if (max > 130) run("Watershed");
	run("Analyze Particles...", "size=0-Infinity summarize");
	selectWindow("Summary");
	avrSize = Table.get("Average Size", 0);
	close("Summary");
	
	roiManager("reset");
	selectImage("Mask");
	run("Analyze Particles...", "size="+avrSize+"-Infinity show=Overlay include add");
	close("Summary");
	
		/// Second, remove ROI that does not corresponds to the section of interet
	if(roiManager("count")<10) {
		if(roiManager("count")>1) {
			n = roiManager("count");
			columns = 4;
			rows = Math.floor((n/columns)+1);
			roiNameList = newArray(n);
			checkArray = newArray(n);
			
			if (roiManager("count")<5) {
				for (i = 0; i < roiNameList.length; i++) {
					checkArray[i] = false;
					roiNameList[i] = i+1;
				}
			} else {
				for (i = 0; i < roiNameList.length; i++) {
					checkArray[i] = true;
					roiNameList[i] = i+1;
				}
			}
			
			selectImage(imgTitle);
			setLocation(0.20*screenWidth(), 0*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
	
			selectImage("Mask");
			setLocation(0.20*screenWidth(), 0.50*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
			
			Dialog.create("ROI to keep");
			setLocation_Dialog();
			Dialog.addMessage("Choose the ROI(s) do correspond to the ventricle according the number");
			Dialog.addMessage("If no number appears on the Mask image, clisk on 'Labels' within ROI Manager windows");
			Dialog.addCheckboxGroup(rows, columns, roiNameList, checkArray);
			Dialog.show();
			
			ROIToDeleteList = newArray();
			nameROIToDelete = newArray();
			count = 0;
			for (ROIToKeep = 0; ROIToKeep < n; ROIToKeep++) {
				if(Dialog.getCheckbox()==0){ // If checkbox is not checked, then must delete the ROI.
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
	roiManager("rename", "section");
	
	actionStr = "Continue/Open next image||Redraw manually||Combine||Remove||Delete||Open previous image||Stop Segmentation";
	action = runMacro(core+"correctZoi.ijm", actionStr+"||"+imgTitle+"||"+zoiDir);
	
	if (action=="Stop Segmentation") {
		runMacro(utils+"closeAllWindows.ijm");
		exit("Macro stopped");
	}
	
	return action;
	
	close("Mask");
	close("Summary");
	close("Results");
	
	
	//Function
	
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
	
	function ArrayFindMaxIndex(array) {
		indexMax=0;
		max=0;
		for (i = 0; i < array.length; i++) {
			if (array[i] > max) {
				max = areaArray[i];
				indexMax = i;
			}
		}
		return indexMax;
	}
	
	//// FUNCTION
	function getScreenSize() {
		//get width and height of the screen
		sizeScreenHeight = screenHeight;
		sizeScreenWidth = screenWidth;
	}
	
	function setLocation_ROIManager() {
		roiManager("reset");
		selectWindow("ROI Manager");
		setLocation(0.77*screenWidth(), 0.60*screenHeight());
	}
	
	function setLocation_Log() {
		print("");
		setLocationAndSizeWindows("Log", 0, 0, 20, 90);
	}
	
	function setLocation_img() {
		setLocation(0.20*screenWidth(), 0*screenHeight(), 0.35*screenWidth(), 0.90*screenHeight());
	}
	
	function setLocation_multipleImg() { 
		imgArray = getList("image.titles");
		for (img = 0; img < imgArray.length; img++) {
			selectImage(imgArray[img]);
			setLocation_img();
		}
	}
	
	function setLocation_BCThreshold() {
		run("Brightness/Contrast...");
		selectWindow("B&C");
		setLocation(0.67*screenWidth(), 0.60*screenHeight());		
	}
	
	function setLocation_Dialog() {
		Dialog.setLocation(screenWidth()*0.67,screenHeight()*0.12);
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


