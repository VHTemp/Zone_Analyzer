
// Start the plugin 
print("#################################################");
print("#### Start Drawer from Custome Zone Analyzer ####");
print("#################################################");

// Initialization
/// Get localization and name of the different ressource code.
czaLibraryDir = getDirectory("macros") + "czaLibrary/";
czaLibraryList = getFileList(czaLibraryDir);

// Ask the input directory
Dialog.create("Input directory");
Dialog.addMessage("#### Start CZA Drawer ####");
Dialog.addMessage("This macro allow you to define Zone in which particule analysis should be achieved.");
Dialog.addMessage("");
Dialog.addDirectory("Select folder containing this image", "");
Dialog.show();
print("Get input path....");
inputDir = Dialog.getString();
runMacro(czaLibraryDir + "czaSettingCreator.ijm", inputDir); // Check whether the parent directory contains already all folder required for CZA plugin.


// Get inuput path, parent path as well as CZA_setting path + Creation of pathTable (allow to communicate with other macro)
imgList = getFileList(inputDir); // List of images
parentDir = File.getParent(inputDir);
fileList = getFileList(parentDir); // List of files in the parent directory

settingDir = parentDir+"/CZA_setting/";
ZoiDir = parentDir+"/ZOI/";

drawerDir = getDirectory("macros") + "/czaLibrary/CZA_drawer/";
drawerList = getFileList(drawerDir);
for (drawer = 0; drawer < drawerList.length; drawer++) {
	drawerList[drawer] = drawerList[drawer].replace(".ijm","");
}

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

// Select a drawer and if already exist, ask the user what he/she wants to do
Dialog.create("Choose a drawer");
Dialog.addMessage("Choose one of the drawer available");
Dialog.addChoice("Drawer: ", drawerList); /// Need to create this drawerDir that will contains the different drawer
Dialog.show();
drawer = Dialog.getChoice();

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
























