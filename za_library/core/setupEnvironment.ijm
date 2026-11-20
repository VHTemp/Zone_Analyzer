
macro "setupEnvironment" {
	// This code is used within the Custome Zone Analyser plugin
	// The goal is to create the general settings that will be used throughout the plugin.
	print("#########################################");
	print("Setup environment for ZA");
	print("#########################################");
	core = getDirectory("macros") + "za_library/core/";
	utils = getDirectory("macros") + "za_library/utils/";
	setLocation_Log();
	setLocation_BCThreshold();
	
	inputDir = getArgument();
	parentDir = File.getParent(inputDir);
	runMacro(utils+"ensureDirectories.ijm","za_setting,SOI,ZOI,Quantification||"+parentDir);
	settingDir = parentDir+"/za_setting/";
	runMacro(utils+"ensureDirectories.ijm","SOI,ZOI,Quantification||"+settingDir);
	
	imgArray = getFileList(inputDir);
	genSettingTable = settingDir+"general_setting.csv";
	
	print("Look for Custome Zone Analyzer Setting...");
	print("Setting should be in: " + settingDir);
	
	if (File.exists(genSettingTable)) {
		print("Setting found...");
	} else {
		print("Setting not found...");
		print("Create Custome Zone Analyzer folder...");
		open(inputDir+"/"+imgArray[0]);
		selectImage(imgArray[0]);
		setLocation_img();
		
		imgTitle = getTitle();
		
		getDimensions(width, height, channels, slices, frames);
		nameChannel = newArray(channels);
		colorChannel = newArray(channels);
		positionChannel = newArray(channels);
		
		// Define general setting according type of image (RGB, single channel, multiple channel)
		if (bitDepth() != 24) {
			LUTs = getList("LUTs");
			
			if (channels > 1) {
				print("Define setting for non-RGB multichannel images");
				run("Split Channels");
				setLocation_multipleImg();
			}
			
			if (channels > 1) print("Define setting for non-RGB single-channel images");
			
			for (channel = 0; channel < channels; channel++) {
				selectImage("C" +channel+1+ "-"+imgTitle);
				setLocation_img();
				positionChannel[channel] = channel;
				
				setLocation_BCThreshold();
				
				Dialog.createNonBlocking("Info channel " + channel+1 + ":");
				setLocation_Dialog();
				Dialog.addMessage("In this window, specify the name and color in the stack for channel " + channel+1);
				Dialog.addMessage("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
				Dialog.addString("Name of the channel: ", "");
				Dialog.addChoice("Color of the channel: ", LUTs);
				Dialog.addMessage("");
				Dialog.addMessage("____________________");
				Dialog.addMessage("");
				Dialog.show();
			
				nameChannel[channel] = Dialog.getString();
				colorChannel[channel] = Dialog.getChoice();
			}
			
			File.makeDirectory(settingDir);
			Table.create("za_setting");
			Table.setColumn("nameChannel", nameChannel);
			Table.setColumn("colorChannel", colorChannel);
			Table.setColumn("positionChannel", positionChannel);
			Table.update;
			Table.save(settingDir+"general_setting.csv");
		}
		
		if (bitDepth() == 24) {
			print("Define setting for RGB images");
			Table.create("za_setting");
			Table.set("nameChannel", 0, "RGB");
			Table.update;
			File.makeDirectory(settingDir);
			Table.save(settingDir+"general_setting.csv");
		}
		
		close(imgTitle);
		close("general_setting.csv");
	}
	
	
	
	// Function
	//// FUNCTION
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
		setLocation(0.55*screenWidth(), 0.30*screenHeight());		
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