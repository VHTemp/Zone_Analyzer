// Initialization
var library, lastCheckedImgIndex, imgArray;
var imgDir, parentDir, simpleImgDir, simpleSpeImgDir, speImgTitle, imgArray;

/// Install library
library = getDirectory("macros") + "czaLibrary/function/";
runMacro(library+"closeAllWindows.ijm");

// Start the plugin 
print("#################################################");
print("#### Start Segmenter from Custome Zone Analyzer ####");
print("#################################################");
setLocation_Log();
setLocation_ROIManager();

// Ask the input directory
Dialog.create("Input directory");
Dialog.addMessage("#### Start CZA Segmenter ####");
Dialog.addMessage("This macro allow you to define Zone of Interest (ZOI).");
Dialog.addMessage("");
Dialog.addDirectory("Select folder containing images", "");
Dialog.addMessage("OR");
Dialog.addFile("Select a specific image", "");
Dialog.addChoice("What do you want to do? ", newArray("Define new Zone of Interest", "Check and correct Zone of Interest previously defined"));
Dialog.show();

// Get inuput path, parent path as well as CZA_setting path + Creation of pathTable (allow to communicate with other macro)
imgDir = Dialog.getString();
speImgDir = Dialog.getString();
action = Dialog.getChoice();
if (speImgDir == "") {
	parentDir = File.getParent(imgDir);
	imgArray = getFileList(imgDir); // Array of images
} else {
	processWithspeImfDir(speImgDir);
}
fileArray = getFileList(parentDir);

// List of files in the parent directory
settingDir = parentDir+"/CZA_setting/";

runMacro(library + "czaSettingCreator.ijm", imgDir); // Check whether the parent directory contains already all folder required for CZA plugin.

// Load general setting
open(settingDir+"/genSetting.csv");
print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
if (Table.columnExists("nameChannel")) {
	nameChannel = Table.getColumn("nameChannel");
	nameChannel = Array.deleteValue(nameChannel, "");
	print("Channel: ");
	Array.print(nameChannel);
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}
if (Table.columnExists("colorChannel")) {
	colorChannel = Table.getColumn("colorChannel");
	colorChannel = Array.deleteValue(colorChannel, "");
	print("Color: ");
	Array.print(colorChannel);
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}
if (Table.columnExists("positionChannel")) {
	positionChannel = Table.getColumn("positionChannel");
	positionChannel = Array.deleteValue(positionChannel, "");
	print("Position: ");
	Array.print(positionChannel);
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}
if (Table.columnExists("sigmaChannel")) {
	sigmaChannel = Table.getColumn("sigmaChannel");
	sigmaChannel = Array.deleteValue(sigmaChannel, "");
	print("Substract background - sigma: ");
	Array.print(sigmaChannel);
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}
if (Table.columnExists("ftSbBgChannel")) {
	ftSbBgChannel = Table.getColumn("ftSbBgChannel");
	ftSbBgChannel = Array.deleteValue(ftSbBgChannel, "");
	print("Substract background - Features: ");
	Array.print(ftSbBgChannel);
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}

keepSameSegmenter = false;
if (action == "Define new Zone of Interest") {
	while (true) {
		//Rese tDirectory
		ZoiSettingDir = settingDir+"ZOI/";
		ZoiDir = parentDir+"/ZOI/";
		segmenterDir = getDirectory("macros") + "czaLibrary/CZA_drawer/";
		segmenterArray = getFileList(segmenterDir);
		segmenterArray = segmenterArrayToSegmenterList(segmenterArray);
	
		// Select a segmenter and if already exist, ask the user what he/she wants to do
		if (!keepSameSegmenter) {
			Dialog.create("Choose a segmenter & channels");
			setLocation_Dialog();
			Dialog.addMessage("Choose one of the segmenter available");
			Dialog.addChoice("Segmenter: ", segmenterArray);
			Dialog.addMessage("");
			Dialog.addMessage("If segmentation has already begun with this segmenter,");
			Dialog.addChoice("would you like to use the same settings? ", newArray("Yes", "No"), "Yes");
			Dialog.addMessage("");
			Dialog.show();
			
			cleanSegmenter = Dialog.getChoice();
			segmenter = replace(List.get(cleanSegmenter), ".ijm", "");
			useSameSetting = Dialog.getChoice();
		}
		
	
		// Check whether this segmenter was already used to segment these images
		runMacro(library+"makeDirectoryIf.ijm", segmenter+"||"+ZoiDir);
		ZoiDir = ZoiDir+segmenter+"/";
		
		runMacro(library+"makeDirectoryIf.ijm", segmenter+"||"+ settingDir+"ZOI/");
		ZoiSettingDir = ZoiSettingDir+segmenter+"/";
		
		//Select/Define channel for ROI segmentation
		runMacro(library+"makeTableIf.ijm", "usedChannels.csv||"+ZoiSettingDir);
		runMacro(library+"openTableIf.ijm", "usedChannels.csv||"+ZoiSettingDir);
		selectWindow("usedChannels.csv");
		sizeTable = Table.size();
		
		if (sizeTable == 0 || useSameSetting == "No") {
			nameChannelUseArray = newArray();
			indexChannelUseArray = newArray();
			nameChannelNotUseArray = newArray();
			indexChannelNotUseArray = newArray();
			
			trueArray = newArray(nameChannel.length);
			for (t = 0; t < nameChannel.length; t++) {
				trueArray[t] = true;
			}
			Dialog.create("Segmentation");
			setLocation_Dialog();
			Dialog.addMessage("Segmentation has not yet been started for this ROI segmenter ");
			Dialog.addMessage("Choose channel to use to define the Zone Of Interest");
			Dialog.addCheckboxGroup(nameChannel.length, 1, nameChannel, trueArray);
			Dialog.show();
			
			useCount=0;
			notUseCount=0;
			for (cb = 0; cb < nameChannel.length; cb++) {
				if (Dialog.getCheckbox()) {
					print(nameChannel[cb]+ " chosen for segmentation");
					nameChannelUseArray[useCount] = nameChannel[cb];
					indexChannelUseArray[useCount] = cb;
					useCount++;
				} else {
					print(nameChannel[cb]+ " won't be used for segmentation");
					nameChannelNotUseArray[notUseCount] = nameChannel[cb];
					indexChannelNotUseArray[notUseCount] = cb;
					notUseCount++;
				}
			}
			selectWindow("usedChannels.csv");
			Table.setColumn("nameChannelUse", nameChannelUseArray);
			Table.setColumn("indexChannelUse", indexChannelUseArray);
			Table.setColumn("nameChannelNotUse", nameChannelNotUseArray);
			Table.setColumn("indexChannelNotUse", indexChannelNotUseArray);
			Table.update();
			Table.save(ZoiSettingDir+"usedChannels.csv");
		} else {
			selectWindow("usedChannels.csv");
			indexChannelUseArray = Table.getColumn("indexChannelUse");
			indexChannelUseArray = Array.deleteValue(indexChannelUseArray, "");
			indexChannelNotUseArray = Table.getColumn("indexChannelNotUse");
			indexChannelNotUseArray = Array.deleteValue(indexChannelNotUseArray, "");
		}
		
		// Get array for image that have to be segmented
		toBeAnalyzed = newArray();
		if (speImgDir == "") {
		toBeAnalyzed = runMacro(library+"find_unprocessed_images.ijm", imgDir+"||"+ZoiDir);
		toBeAnalyzed = split(toBeAnalyzed, "||");
		} else {
			toBeAnalyzed[0] = imgArray[0];
			if (File.exists(ZoiDir+toBeAnalyzed[0]+".zip")) {
				jsDialogCancelCode = "var gd = new Packages.ij.gui.GenericDialog('Warning');" +
							       "gd.addMessage('The image you want to segment has already been segmented');" +
							       "gd.addMessage('If you continue, the previous segmentation will be replaced by the new one.');" +
							       "gd.showDialog();" +
							       "gd.wasCanceled() ? 'cancel' : 'ok';";
		       	choice = eval("js", jsDialogCancelCode);
       			if (choice == "" || choice == "cancel") {
					run("Close All");
					exit();
					}
			}
		}
		imgCountDown = toBeAnalyzed.length;
		print("Number of image to segment: " + imgCountDown);
		print("-------------------------------------------");
	
		// Start segmentation
		if (imgCountDown > 0 && sizeTable != 0 && speImgDir == "") {
			Dialog.create("Segmentation");
			setLocation_Dialog();
			Dialog.addMessage(imgCountDown + " images left to segment (out of " + imgArray.length + ") with " + cleanSegmenter);
			Dialog.addCheckbox("Do you want to continue?", true);
			Dialog.show();
			if (Dialog.getCheckbox() != 1) {
				runMacro(library+"closeAllWindows.ijm");
				exit();
			}
		}
	
		if (imgCountDown == 0) {
			runMacro(library+"closeAllWindows.ijm");
			exit("All images were segmented with this segmenter.\nTo redefine ZOI, delete ZOI in ZOI folder.");
		}
		
		for (img = 0; img < toBeAnalyzed.length; img++) {
			print("");
			print("-----------------------------------------------------------------------");
			print(imgCountDown + " images left to segment (out of " + imgArray.length + ")");
			imgTitle = toBeAnalyzed[img];
			tmpDir = imgDir+ File.separator() +imgTitle;
			print("Open image: " + imgTitle);
			print("From " + tmpDir);
			print("Is directory exit: " + File.exists(imgDir));
			print("Is image exit: " + File.exists(tmpDir));
			open(imgDir+"/"+imgTitle);
			run("Make Composite");
			setLocation_img();
			
			// Select only channel required for the segmentation.
			if (indexChannelNotUseArray.length > 0) {
				print("Select channel for segmentation");
				merge = newArray("*None*","*None*","*None*","*None*","*None*","*None*","*None*","*None*");
				run("Split Channels");
				setLocation_multipleImg();
				channels = getList("image.titles");
				for (splitedChannel = 0; splitedChannel < indexChannelUseArray.length; splitedChannel++) {
					channel = indexChannelUseArray[splitedChannel]+1;
					print("Select channel C"+channel+":");
					merge[splitedChannel] = "C"+ channel +"-"+ imgTitle;
					print(merge[splitedChannel]);
				}
				run("Merge Channels...", "c1=["+merge[0]+"] c2=["+merge[1]+"] c3=["+merge[2]+"] c4=["+merge[3]+"] c5=["+merge[4]+"] c6=["+merge[5]+"] c7=["+merge[6]+"] create");
				setLocation_img();
				run("Flatten");
				close("\\Others");
				rename(imgTitle);
				setLocation_img();
			}
			roiManager("Show All");
			roiManager("Deselect");
			
			action = runMacro(segmenterDir + segmenter +".ijm", ZoiDir); /// CALL SEGMENTER
			
			roiManager("reset");
			run("Close All");
			if (action == "Stop Segmentation") exit("Macro stopped");
			imgCountDown--;
		}
		
		if (speImgDir == "") {
			Dialog.create("All images were segmented !");
			Dialog.addMessage("Congrat ! All images were segmented !");
			Dialog.addChoice("What do you want to do?", newArray("Continue with another segmentation", "Continue with the same segmentation", "Check and correct Zone of Interest previously defined", "Stop segmentation"));
			Dialog.show();
				
			action = Dialog.getChoice();
			if (action == "Check and correct Zone of Interest previously defined") {
				break;
				
			} else if (action == "Stop segmentation") {
				runMacro(library+"closeAllWindows.ijm");
				exit;
				
			} else if (action == "Continue with another segmentation") {
				print("Continue with another segmentation");
				keepSameSegmenter = false;
				
			} else if (action == "Continue with another segmentation") {
				print("Continue segmentation with the same segmenter ");
				keepSameSegmenter = true;
			}
			
		} else {
			Dialog.create("Images segmented !");
			Dialog.addMessage("Congrat ! The images was segmented !");
			Dialog.addChoice("What do you want to do?", newArray("Segment with another segmenter", "Segment with the same segmenter", "Stop segmentation"));
			Dialog.addMessage("");
			Dialog.addFile("Select a specific image", speImgDir);
			Dialog.addMessage("Note: The last image is selected by default.");
			Dialog.show();
				
			action = Dialog.getChoice();
			speImgDir = Dialog.getString();
			processWithspeImfDir(speImgDir);
			
			if (action == "Segment with the same segmenter") {
				print("Continue segmentation with the same segmenter ");
				keepSameSegmenter = true;
				
			} else if (action == "Segment with another segmenter") {
				print("Continue segmentation with another segmenter ");
				keepSameSegmenter = false;
			
			} else if (action == "Stop segmentation") {
				runMacro(library+"closeAllWindows.ijm");
				exit;
			}
		}
	}
}

if (action == "Check and correct Zone of Interest previously defined") {
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
	print("Start macro : checking and correct ZOI");
	
	//Reset
	ZoiSettingDir = settingDir+"ZOI/";
	ZoiDir = parentDir+"/ZOI/";
	roiManager("reset");
	
	// See which segmentation were performed and ask to select one
	zoiArray = getFileList(ZoiDir);	
	if (zoiArray.length == 0) {
		exit("No ZOI found in " + ZoiDir);
		
	} else if (zoiArray.length == 1) {
		segmenter = zoiArray[0];
		segmenter = removeFileSeparator(segmenter);
		print("Only single ZOI found: " + segmenter);
		
	} else if (zoiArray.length > 1) {
		segmenterArray = segmenterArrayToSegmenterList(zoiArray);
		
		Dialog.create("Choose a Segmenter");
		setLocation_Dialog();
		Dialog.addMessage("Choose the ZOI you want to check and or correct");
		Dialog.addChoice("Which ZOI: ", segmenterArray);
		Dialog.addChoice("Do you want to use the same channels you defined previously? ", newArray("yes", "no"), "yes");
		Dialog.show();
		cleanSegmenter = Dialog.getChoice();
		useSameChannel = Dialog.getChoice();
		
		segmenter = List.get(cleanSegmenter);
		segmenter = removeFileSeparator(segmenter); // Required because file path finish with / or \\
		print("User chose: " + segmenter);
	}
	
	// Add segmenter name to directory
	ZoiDir = ZoiDir + segmenter + "/";
	print("ZOI will be opened from and saved in ");
	print(ZoiDir);
	
	ZoiSettingDir = ZoiSettingDir+segmenter+"/";
	print("ZOI setting are in  ");
	print(ZoiSettingDir);
	
	// Check whether correction where already started
	/// This information is found in lastCheckedImgIndex.txt where the index of the last image checked is saved.
	print("");
	print("Check whether the user has started verifying/correcting the ZOI");
	
	isGoodLastIndex = false;
	if(File.exists(ZoiSettingDir+"lastCheckedImgIndex.txt")) {
		lastCheckedImgIndex = parseInt(File.openAsRawString(ZoiSettingDir+"lastCheckedImgIndex.txt"));
		if (lastCheckedImgIndex < imgArray.length) {
			isGoodLastIndex = true;
			Dialog.create("Restart or continue");
			setLocation_Dialog();
			Dialog.addMessage("A previous session intended for verifying and correcting the ZOIs has been detected.");
			Dialog.addMessage("Imaged checked: " + lastCheckedImgIndex+1 + " out of " + imgArray.length);
			Dialog.addChoice("What do you want to do?", newArray("Continue", "Restart"));
			Dialog.show();
			
			if(Dialog.getChoice() == "Restart") {
				lastCheckedImgIndex = 0;
				print("Verification restart from beginning");
			} else {
				print("Last imaged checked was index " + lastCheckedImgIndex);
				lastCheckedImgIndex = openNextImg();
				print("Continue from Image index" + lastCheckedImgIndex);
			}	
		}
	} 
	
	if (!isGoodLastIndex) {
		lastCheckedImgIndex = 0;
		File.saveString(lastCheckedImgIndex, ZoiSettingDir+"lastCheckedImgIndex.txt");
	}
	
	print("");
	print("Start verification / correction");
	
	action = "Continue/Open next image";
	while (action == "Continue/Open next image" || action == "Open previous image") {		
					
		imgTitle = imgArray[lastCheckedImgIndex];
		
		if (File.exists(ZoiDir+imgTitle+".zip")) {
			print("");
			print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
			print("Image "+ lastCheckedImgIndex + "/"+ imgArray.length);
			
			print("Open image " + imgTitle);
			open(imgDir+"/"+imgTitle);
			run("Make Composite");
			setLocation_img();
			
			print("Open Zone... ");
			roiManager("open", ZoiDir+imgTitle+".zip");
			roiManager("Show None");
			
			previousAction = action; 
			action = runMacro(library+"zoiCorrection.ijm", "Continue/Open next image||Redraw manually||Combine||Remove||Delete||Open previous image||Stop Segmentation||"+imgTitle+"||"+ZoiDir);
			File.saveString(lastCheckedImgIndex, ZoiSettingDir+"lastCheckedImgIndex.txt");
			close("*");
			roiManager("reset");
			
			// update index for the next image to open
			if (action == "Delete") action = previousAction;
			
			if (action == "Open previous image") {
				lastCheckedImgIndex = openPreviousImg();
			} else if (action == "Continue/Open next image") {
				lastCheckedImgIndex = openNextImg();	
			} else if (action == "Stop Segmentation") {
				exit;
			}
			
		} else {
			print("ZOI not found for this images");
			if (action == "Open previous image") {
				lastCheckedImgIndex = openPreviousImg();
			} else  {
				lastCheckedImgIndex = openNextImg();
			}
		}
	}
}

//// FUNCTION

function processWithspeImfDir(speImgDir) { 
		// get imgDir, parentDir, imgArray, speImgTitle from speImgDir
		imgDir = File.getParent(speImgDir);
		parentDir = File.getParent(imgDir);
		
		simpleImgDir = replace(imgDir, " ", "_");
		simpleImgDir = replace(simpleImgDir, "/", "");
		simpleImgDir = replace(simpleImgDir, "\\", "");
		simpleSpeImgDir = replace(speImgDir, " ", "_");
		simpleSpeImgDir = replace(simpleSpeImgDir, "/", "");
		simpleSpeImgDir = replace(simpleSpeImgDir, "\\", "");
		print(simpleImgDir);
		print(simpleSpeImgDir);
		speImgTitle = replace(simpleSpeImgDir, simpleImgDir, "");
		imgArray = newArray(speImgTitle);
	}

function removeFileSeparator(str) {
	// Function to remove "/" or "\\"
	if (endsWith(str, "/")) str = replace(str, "/", ""); // Required because file path finish with / or \\
	if (endsWith(str, "\\")) str = replace(str, "\\", "");
	return str;
}

function segmenterArrayToSegmenterList(inputArray) {
	List.clear();
	outputArray = newArray(inputArray.length);
	for (i = 0; i < inputArray.length; i++) {
		name = replace(inputArray[i], "_", " ");
		name = replace(name, "/", "");
		name = replace(name, "\\", "");
		name = replace(name, ".ijm", "");
		outputArray[i] = name;
	}
	List.fromArrays(outputArray, inputArray);
	return outputArray;
}

function openNextImg() {
	// Update lastCheckedImgIndex to open next image and ask the user what to do when the last image has been displayed
	lastCheckedImgIndex++;
	if (lastCheckedImgIndex==imgArray.length) {
		Dialog.create("Last image");
		Dialog.addMessage("You have checked the last image?");
		Dialog.addChoice("What would you like to do?", newArray("Restart with the first image", "Open previous image", "Stop"));
		Dialog.show();
		
		choice = Dialog.getChoice();
		if (choice == "Restart with the first image") {
			lastCheckedImgIndex = 0;
		} else if (choice == "Open previous image") {
			lastCheckedImgIndex--;
		} else {
			runMacro(library+"closeAllWindows.ijm");
			exit("Exit Macro");
		}
	}
	return lastCheckedImgIndex;
}

function openPreviousImg() {
	lastCheckedImgIndex--;
	// Update lastCheckedImgIndex to open previous image and ask the user what to do when the first image has been displayed
	if(lastCheckedImgIndex < 0) {
		Dialog.create("First image");
		Dialog.addMessage("You have checked the very first image?");
		Dialog.addChoice("What would you like to do?", newArray("Continue with the very last image", "Open the next image", "Stop"));
		Dialog.show();
		
		choice = Dialog.getChoice();
		if (choice == "Continue with the very last image") {
			lastCheckedImgIndex=imgArray.length;
		} else if (choice == "Open previous image") {
			lastCheckedImgIndex++;
		} else {
			runMacro(library+"closeAllWindows.ijm");
			exit("Exit Macro");
		}
	}
	return lastCheckedImgIndex;
}

function ROIgetIndex(name) {
	for (i = 0; i < roiManager("count"); i++) {
		roiManager("select", i);
		if (Roi.getName() == name) {
			return i;
		}
		if (i == roiManager("count")-1) {
			exit("ROISelect: name not found");
		}
	}
}

function ROIkeep(array) {
	deleteArray = newArray();
	n=0;
	for (i = 0; i < roiManager("count"); i++) {
		roiManager("select", i);
		delete=true;
		for (nameI = 0; nameI < array.length; nameI++) {
			if (Roi.getName() == array[nameI]) {
				delete = false;
			}	
		}
		if (delete) {
			deleteArray[n] = i;
			n++;
		}
	}
	roiManager("select", deleteArray);
	roiManager("delete");
}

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
	setLocationAndSizeWindows("Log", 0, 0, 25, 50);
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

