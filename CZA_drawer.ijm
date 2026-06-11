
// Start the plugin 
print("#################################################");
print("#### Start Drawer from Custome Zone Analyzer ####");
print("#################################################");

// Initialization
close("*");
close("Log");
close("Roi manager");
sizeScreenHeight = screenHeight;
sizeScreenWidth = screenWidth;
roiManager("reset");
selectWindow("ROI Manager");
setLocation(sizeScreenWidth*0.55, 0);

/// Get localization and name of the different ressource code.
czaLibraryDir = getDirectory("macros") + "czaLibrary/";
czaLibraryList = getFileList(czaLibraryDir);

// Ask the input directory
Dialog.create("Input directory");
Dialog.addMessage("#### Start CZA Drawer ####");
Dialog.addMessage("This macro allow you to define Zone in which particule analysis should be achieved.");
Dialog.addMessage("");
Dialog.addDirectory("Select folder containing this image", "");
Dialog.addChoice("What do you want to do? ", newArray("Define new Zone of Interest", "Check and correct Zone of Interest previously defined"));
Dialog.setLocation(sizeScreenWidth*0.6,sizeScreenHeight*0.2);
Dialog.show();
print("Get input path....");
inputDir = Dialog.getString();
action = Dialog.getChoice();
runMacro(czaLibraryDir + "czaSettingCreator.ijm", inputDir); // Check whether the parent directory contains already all folder required for CZA plugin.


// Get inuput path, parent path as well as CZA_setting path + Creation of pathTable (allow to communicate with other macro)
imgList = getFileList(inputDir); // List of images
parentDir = File.getParent(inputDir);
fileList = getFileList(parentDir); // List of files in the parent directory
settingDir = parentDir+"/CZA_setting/";
ZoiDir = parentDir+"/ZOI/";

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
	drawerList = getFileList(drawerDir);
	for (drawer = 0; drawer < drawerList.length; drawer++) {
		drawerList[drawer] = drawerList[drawer].replace(".ijm","");
	}

	// Select a drawer and if already exist, ask the user what he/she wants to do
	Dialog.create("Choose a drawer");
	Dialog.addMessage("Choose one of the drawer available");
	Dialog.addChoice("Drawer: ", drawerList); /// Need to create this drawerDir that will contains the different drawer
	Dialog.setLocation(sizeScreenWidth*0.6,sizeScreenHeight*0.2);
	Dialog.show();
	drawer = Dialog.getChoice();
	if (endsWith(drawer, "/")) drawer = replace(drawer, "/", "");
	if (endsWith(drawer, "\\")) drawer = replace(drawer, "\\", "");

	// Check whether this drawer was already used to segment these images
	ZoiDir = ZoiDir+drawer+"/";

	if (File.exists(ZoiDir)) {
		print("This drawer was already used to segment images");
	
		imgDoneCount = getFileList(ZoiDir);
		imgDoneCount = imgDoneCount.length;
	
		if (imgDoneCount < imgList.length) { /// Possible bug since only yhe number of file in both folders are compared (and not the name)
			Dialog.create("Segmentation");
			Dialog.addMessage("This drawer was already used to segment images");
			Dialog.addMessage(imgDoneCount+"/"+imgList.length+" were already segmented");
			Dialog.addCheckbox("Do you want to continue?", true);
			Dialog.setLocation(sizeScreenWidth*0.6,sizeScreenHeight*0.2);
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

	for (img = 0; img < imgList.length; img++) {
		imgName = imgList[img];
		
		if (!File.exists(ZoiDir+imgName+".zip")) {
			imgDoneCount++;
			print("Image segmentation number " + imgDoneCount + " (of " + imgList.length + ")");
			open(inputDir+"/"+imgName);
			setLocation(0, 0); 
			
			runMacro(drawerDir + drawer +".ijm");
		
			roiManager("deselect");
			roiManager("save", ZoiDir+imgName+".zip");
			print("Save ROI in: " + ZoiDir);
			run("Close All");
		}
	}
	run("Close All");
	close("genSetting.csv");
	close("BZTable");
	close("ROI Manager");
}

if (action == "Check and correct Zone of Interest previously defined") {
	print("Start macro : checking and correct ZOI");
	
	ZoiList = getFileList(ZoiDir);
	
	if (ZoiList.length == 0) {
		exit("No ZOI found in " + ZoiDir);
	} else if (ZoiList.length == 1) {
		drawer = ZoiList[0];
	} else if (ZoiList.length > 1) {
		Dialog.create("Choose a Drawer");
		Dialog.addMessage("Choose the ZOI you want to check and or correct");
		Dialog.addChoice("Which ZOI: ", ZoiList);
		Dialog.setLocation(sizeScreenWidth*0.6,sizeScreenHeight*0.2);
		Dialog.show();
		
		drawer = Dialog.getChoice();
	}
	if (endsWith(drawer, "/")) drawer = replace(drawer, "/", "");
	if (endsWith(drawer, "\\")) drawer = replace(drawer, "\\", "");
	print("ZOI from " +drawer+ " will be checked");
	ZoiDir = ZoiDir+drawer+"/";
	
	if (File.exists(settingDir+drawer+"_checkImg.txt")) {
		imgCount = File.openAsRawString(settingDir+drawer+"_checkImg.txt");
		Dialog.create("Restart or continue");
		Dialog.addMessage("You already start to check those zones");
		Dialog.addMessage("Imaged checked: " + imgCount + "/" + imgList.length);
		Dialog.addChoice("What do you want to do?", newArray("Continue", "Restart"));
		Dialog.setLocation(sizeScreenWidth*0.6,sizeScreenHeight*0.2);
		Dialog.show();
		
		if(Dialog.getChoice() == "Restart") imgCount = 0;
	} else {
		imgCount = 0;
	}
	
	for (img = imgCount; img < imgList.length; img) {
		if (File.exists(ZoiDir+imgList[img]+".zip")) {
			
			imgName = imgList[img];
			print("Open image " + imgName);
			open(inputDir+"/"+imgName);
			title = getTitle();
			setLocation(0, 0); 
			print("Open Zone... ");
		
			roiManager("open", ZoiDir+imgList[img]+".zip");
			roiManager("show all with labels");
			roiCount = roiManager("count");
		
			roiArray = newArray();
			for (roi = 0; roi < roiManager("count"); roi++) {
				roiManager("select", roi);
				roiArray[roi] = Roi.getName();
			}
			keepGoing = true;
			while (keepGoing) {
				roiManager("deselect");
				roiManager("show all with labels");
				setTool("free hand");
				Dialog.createNonBlocking("Check and Correct");
				Dialog.addMessage("Image "+ img + "/"+ imgList.length);
				Dialog.addChoice("What do you want to do? ", newArray("Open next image", "Combine", "Substract", "Delete", "Open previous image"));
				Dialog.addChoice("To which Zone (only for 'add' or 'substract')", roiArray);
				Dialog.addMessage("");
				Dialog.addMessage("Open next image: close the images and go to the next one");
				Dialog.addMessage("Combine: draw a new area of the image, overlapping a Zone already drawn, it will be added to the zone");
				Dialog.addMessage("Remove: draw new area of the image, overlapping a Zone already drawn, it will be removed from the zone");
				Dialog.addMessage("Delete: Delete the Zone drawn, if it is too complicated to fix. You can restart later the macro to redraw properly the zone(s)");
				Dialog.addMessage("Open previous image: close the images and go to the previous one");
				Dialog.addMessage("");
				Dialog.setLocation(sizeScreenWidth*0.6,sizeScreenHeight*0.2);
				Dialog.show();
			
				action = Dialog.getChoice();
				nameZone = Dialog.getChoice();
			
				if(selectionType() != -1 && action == "Combine" || action == "Substract") {
					roiManager("add");
					indexRoi = ROIgetIndex(nameZone);
					roiManager("select", indexRoi);
					roiManager("rename", "temp");
					roiManager("Select", newArray(indexRoi,roiCount));   // roiCount will be the number of roi before adding the new one
					roiManager("AND");									// however roi is the index so if there are 5 roi, the last one will be index 4
					if(selectionType() != -1) {
						if (action == "Combine") {
							roiManager("Combine");
							roiManager("add");
							roiManager("select", roiCount+1);
						} else if (action == "Substract") {
							roiManager("Add");
							roiManager("select", newArray(indexRoi,roiCount+1));
							roiManager("XOR");
							roiManager("Add");
							roiManager("select", roiCount+2);
						}
						roiManager("rename", nameZone);
						ROIkeep(roiArray);
						roiManager("deselect");
						roiManager("save", ZoiDir+imgName+".zip");
						print("Save ROI in: " + ZoiDir);
					} else {
						waitForUser("error: the zone you want to add or substract to a zone should overlapp this zone");
						roiManager("select", indexRoi);
						roiManager("rename", nameZone);
						ROIkeep(roiArray);
						roiManager("deselect");
						
					}
					
				} else if(action == "Delete") {
					File.delete(ZoiDir+imgList[img]+".zip");
					print("ROI deleted");
					keepGoing = false;
					
				} else if (action == "Open next image") {
					keepGoing = false;
					img++;
					
				} else if (action == "Open previous image") {
					keepGoing = false;
					img--;
				}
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
























