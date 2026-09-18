// Initialization
/// Install library
library = getDirectory("macros") + "czaLibrary/function/";
runMacro(library+"closeAllWindows.ijm");

// Start the plugin 
print("#################################################");
print("#### Start Drawer from Custome Zone Analyzer ####");
print("#################################################");
setLocation_Log();
setLocation_ROIManager();

// Ask the input directory
Dialog.create("Input directory");
Dialog.addMessage("#### Start CZA Drawer ####");
Dialog.addMessage("This macro allow you to define Zone of Interest (ZOI).");
Dialog.addMessage("");
Dialog.addDirectory("Select folder containing images", "");
Dialog.addChoice("What do you want to do? ", newArray("Define new Zone of Interest", "Check and correct Zone of Interest previously defined"));
setLocation_Dialog();
Dialog.show();

// Get inuput path, parent path as well as CZA_setting path + Creation of pathTable (allow to communicate with other macro)
inputDir = Dialog.getString();
action = Dialog.getChoice();
imgArray = getFileList(inputDir); // List of images
parentDir = File.getParent(inputDir);
fileArray = getFileList(parentDir);
 // List of files in the parent directory
settingDir = parentDir+"/CZA_setting/";
ZoiDir = parentDir+"/ZOI/";

runMacro(library + "czaSettingCreator.ijm", inputDir); // Check whether the parent directory contains already all folder required for CZA plugin.

// Load general setting
open(settingDir+"/genSetting.csv");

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

if (action == "Define new Zone of Interest") {
	drawerDir = getDirectory("macros") + "czaLibrary/CZA_drawer/";
	drawerArray = getFileList(drawerDir);
	properDrawerArray = drawerArrayToDrawerList(drawerArray);

	// Select a drawer and if already exist, ask the user what he/she wants to do
	Dialog.create("Choose a drawer & channels");
	setLocation_Dialog();
	Dialog.addMessage("Choose one of the drawer available");
	Dialog.addChoice("Drawer: ", properDrawerArray);
	Dialog.addMessage("");
	Dialog.show();
	
	properDrawer = Dialog.getChoice();
	drawer = replace(List.get(properDrawer), ".ijm", "");
	

	// Check whether this drawer was already used to segment these images
	runMacro(library+"makeDirectoryIf.ijm", drawer+"||"+ZoiDir);
	ZoiDir = ZoiDir+drawer+"/";
	
	runMacro(library+"makeDirectoryIf.ijm", drawer+"||"+ settingDir+"ZOI/");
	ZoiSettingDir = settingDir+"ZOI/"+drawer+"/";
	
	//Select/Define channel for ROI segmentation
	runMacro(library+"makeTableIf.ijm", "usedChannels.csv||"+ZoiSettingDir);
	runMacro(library+"openTableIf.ijm", "usedChannels.csv||"+ZoiSettingDir);
	selectWindow("usedChannels.csv");
	sizeTable = Table.size();
	
	if (sizeTable == 0) {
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
	toBeAnalyzed = runMacro(library+"find_unprocessed_images.ijm", inputDir+"||"+ZoiDir);
	toBeAnalyzed = split(toBeAnalyzed, "||");
	imgCountDown = toBeAnalyzed.length;
	print("Number of image to segment: " + imgCountDown);
	print("-------------------------------------------");
	
	// Start segmentation
	if (imgCountDown > 0 && sizeTable != 0) {
		Dialog.create("Segmentation");
		setLocation_Dialog();
		Dialog.addMessage(imgCountDown + " images left to segment (out of " + imgArray.length + ") with " + properDrawer);
		Dialog.addCheckbox("Do you want to continue?", true);
		Dialog.show();
		if (Dialog.getCheckbox() != 1) {
			runMacro(library+"closeAllWindows.ijm");
			exit();
		}
	}

	if (imgCountDown == 0) {
		runMacro(library+"closeAllWindows.ijm");
		exit("All images were segmented with this drawer.\nTo redefine ZOI, delete ZOI in ZOI folder.");
	}
	
		for (img = 0; img < toBeAnalyzed.length; img++) {
	
			imgTitle = toBeAnalyzed[img];
			print(imgCountDown + " images left to segment (out of " + imgArray.length + ")");
			open(inputDir+"/"+imgTitle);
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
				selectImage("Composite-1");
				close("\\Others");
				rename(imgTitle);
			}
			action = runMacro(drawerDir + drawer +".ijm", ZoiDir);
			run("Close All");
			if (action == "Stop Segmentation") exit("Macro stopped");
			imgCountDown--;
		}
	waitForUser("Congrat ! All images were segmented !");
}

if (action == "Check and correct Zone of Interest previously defined") {
	print("Start macro : checking and correct ZOI");
	
	// See which segmentation were performed and ask to select one
	zoiArray = getFileList(ZoiDir);	
	if (zoiArray.length == 0) {
		exit("No ZOI found in " + ZoiDir);
	} else if (zoiArray.length == 1) {
		drawer = zoiArray[0];
	} else if (zoiArray.length > 1) {
		properDrawerArray = drawerArrayToDrawerList(zoiArray);
		
		Dialog.create("Choose a Drawer");
		setLocation_Dialog();
		Dialog.addMessage("Choose the ZOI you want to check and or correct");
		Dialog.addChoice("Which ZOI: ", properDrawerArray);
		Dialog.addChoice("Do you want to use the same channels you defined previously? ", newArray("yes", "no"), "yes");
		Dialog.show();
		properDrawer = Dialog.getChoice();
		useSameChannel = Dialog.getChoice();
		
		drawer = List.get(properDrawer);
		if (endsWith(drawer, "/")) drawer = replace(drawer, "/", ""); // Required because file path finish with / or \\
		if (endsWith(drawer, "\\")) drawer = replace(drawer, "\\", "");
	}
	
	// Check whether correction where already started
	if(File.exists(settingDir+drawer+"_checkImg.csv")) {
		Table.open(settingDir+drawer+"_checkImg.csv");
		checkedImageArray = Table.getColumn(checkedImage);
	}
	
	if (checkedImageArray.length > 0) {
		Dialog.create("Restart or continue");
		setLocation_Dialog();
		Dialog.addMessage("You already start to check those zones");
		Dialog.addMessage("Imaged checked: " + checkedImageArray.length + " out of " + imgArray.length);
		Dialog.addChoice("What do you want to do?", newArray("Continue", "Restart"));
		Dialog.show();
		
		if(Dialog.getChoice() == "Restart") {
			toBeAnalyzed = imgArray;
		
		} else {
			// Get image name that need to be checked
			t=0;
			for (img = 0; img < imgArray.length; img++) {
				wasChecked = false; 
				for (checked = 0; checked < checkedImageArray.length; checked++) {
					if (checkedImageArray[checked] == imgArray[img]) {
						wasChecked = true;
						break;
					}
				}
				if (!wasChecked) {
					toBeAnalyzed[t] = imgArray[img];
					t++
				}
			}
		}
	}
	
	actionStr = "Continue/Open next image||Redraw manually||Combine||Substract||Delete||Open previous image||Stop Segmentation";
	for (img = 0; img < toBeAnalyzed.length; img) {
		action = "Continue/Open next image";
		
		if (File.exists(ZoiDir+imgArray[img]+".zip")) {
			
			print("");
			print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
			print("Image "+ img + "/"+ imgArray.length);
			
			imgTitle = imgArray[img];
			print("Open image " + imgTitle);
			open(inputDir+"/"+imgTitle);
			setLocation_img();
			
			print("Open Zone... ");
			roiManager("open", ZoiDir+imgArray[img]+".zip");
			roiManager("show all with labels");
			
			action = runMacro(library+"zoiCorrection.ijm", actionStr);
			
			if (action == "Open previous image") {
				img--;
			} else if (action == "Continue/Open next image") {
				img++;
			} else if (action == "Stop Segmentation") {
				exit;
			}
		} else {
			print("ZOI not found for this images");
			if (action == "Open previous image") {
				img--;
			} else  {
				img++;
			} 
		}
		
		checkedImageArray[checkedImageArray.length] = imgTitle;
		selectWindow(drawer+"_checkImg.csv");
		Table.setColumn("checkedImage", checkedImageArray);
		Table.save(settingDir+drawer+"_checkImg.csv");
		
		close("*");
		roiManager("reset");
	}
}


// Function
function drawerArrayToDrawerList(inputArray) {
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

