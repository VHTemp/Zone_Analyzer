// Initialization
/// Install library
czaLibraryDir = getDirectory("macros") + "czaLibrary/";
run("Install...", "install=" + czaLibraryDir + "generalFunction.ijm");
run("Install...", "install=" + czaLibraryDir + "setLocationWindows.ijm");
run("Install...", "install=" + czaLibraryDir + "ZOIFunction.ijm");
closeAllwindows();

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

runMacro(czaLibraryDir + "czaSettingCreator.ijm", inputDir); // Check whether the parent directory contains already all folder required for CZA plugin.

// Load general setting
open(settingDir+"/genSetting.csv");

File.makeDirectory(settingDir);
if (Table.columnExists("nameChannels")) {
	nameChannels = Table.getColumn("nameChannels");
	nameChannels = Array.deleteValue(nameChannels, "");
	print("Channel: ");
	Array.print(nameChannels);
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
	drawerDir = getDirectory("macros") + "/czaLibrary/CZA_drawer/";
	drawerArray = getFileList(drawerArray);
	properDrawerArray = properNameListsAndArray(drawerArray);

	// Select a drawer and if already exist, ask the user what he/she wants to do
	Dialog.create("Choose a drawer");
	setLocation_Dialog();
	Dialog.addMessage("Choose one of the drawer available");
	Dialog.addChoice("Drawer: ", properDrawerArray);
	Dialog.show();
	drawer = replace(string, List.get(Dialog.getChoice(), ".ijm", ""));
	

	// Check whether this drawer was already used to segment these images
	ZoiDir = ZoiDir+drawer+"/";

	if (File.exists(ZoiDir)) {
		trackingTable_count();
		print("This drawer was already used to segment images");
		toBeAnalyzed = trackingTable_overcheck(imageDirectory, tableName, outputDir);
		toBeAnalyzed = split(toBeAnalyzed, ",");
		imgDoneCount = toBeAnalyzed.length;
	
		if (toBeAnalyzed.length > 0) { /// Possible bug since only yhe number of file in both folders are compared (and not the name)
			Dialog.create("Segmentation");
			setLocation_Dialog();
			Dialog.addMessage("This drawer was already used to segment images");
			Dialog.addMessage(imgDoneCount+"/"+imgArray.length+" were already segmented");
			Dialog.addCheckbox("Do you want to continue?", true);
			Dialog.show();
		
			if (Dialog.getCheckbox() != 1) exit();
		} else {
			exit("All images were segmented with this drawer");
		}
	
	} else {
		print("This drawer has never been used to segment images.");
		File.makeDirectory(ZoiDir);
		imgDoneCount = 0;
	}

	for (img = 0; img < imgArray.length; img++) {
		imgTitle = imgArray[img];
		
		if (!File.exists(ZoiDir+imgTitle+".zip")) {
			imgDoneCount++;
			print("Image segmentation number " + imgDoneCount + " (out of " + imgArray.length + ")");
			open(inputDir+"/"+imgTitle);
			setLocation_img();
			
			runMacro(drawerDir + drawer +".ijm");
		
			roiManager("deselect");
			roiManager("save", ZoiDir+imgTitle+".zip");
			print("Save ROI in: " + ZoiDir);
			run("Close All");
		}
	}
	closeAllwindows();
}

if (action == "Check and correct Zone of Interest previously defined") {
	print("Start macro : checking and correct ZOI");
	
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
		Dialog.show();
		
		properDrawer = Dialog.getChoice();
		drawer = List.get(properDrawer);
		if (endsWith(drawer, "/")) drawer = replace(drawer, "/", ""); // Required because file path finish with / or \\
		if (endsWith(drawer, "\\")) drawer = replace(drawer, "\\", "");
	}
	
	print("ZOI from " +drawer+ " will be checked");
	ZoiDir = ZoiDir+drawer+"/";
	
	toBeAnalyzed = trackingTable_overcheck(imageDirectory, tableName, outputDir);
	toBeAnalyzed = split(toBeAnalyzed, ",");
	imgDoneCount = toBeAnalyzed.length;
	
	if (imgDoneCount>0) {
		Dialog.create("Restart or continue");
		setLocation_Dialog();
		Dialog.addMessage("You already start to check those zones");
		Dialog.addMessage("Imaged checked: " + imgDoneCount + "/" + imgArray.length);
		Dialog.addChoice("What do you want to do?", newArray("Continue", "Restart"));
		Dialog.show();
		
		if(Dialog.getChoice() == "Restart") imgDoneCount = 0;
	} else {
		imgDoneCount = 0;
	}
	
	for (img = imgDoneCount; img < imgArray.length; img) {
		actionArray = newArray("Continue/Open next image", "Redraw manually", "Combine", "Substract", "Delete", "Open previous image");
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
			
			action = zoiCorrection(actionArray);
			if (action == "Open previous image") {
				img--;
			} else  {
				img++;
			}
		} else {
			if (action == "Open previous image") {
				img--;
			} else  {
				img++;
			} 
		}
		close("*");
		roiManager("reset");
		File.saveString(img, settingDir+drawer+"_checkImg.txt");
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



