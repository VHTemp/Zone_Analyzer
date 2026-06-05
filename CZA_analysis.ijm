// This macro is part of CustomeZoneAnalyzer and come dowmstream CZA_drawer macro and CZA_segmentation

print("######################################");
print("##### Start CZA_analysis #####");
print("######################################");

// Get directory and image list
Dialog.create("Directory");
Dialog.addDirectory("Choose the directory that contains the images","");
Dialog.addMessage("Note: the parent folder should contains POI folder and ZOI folder");
Dialog.show();

imgDir = Dialog.getString();
imgList = getFileList(imgDir);
print("");
print("Directory containing the images: " + imgDir);
print("Number of folder: " + imgList.length);
print("");


// Check whether appropriate folder required for the analysis are present.
parentDir = File.getParent(imgDir);

/// Check whether POI folder exist, is empty or not, number of folder diff than number of images
poiDir = parentDir + "/POI";
if (!File.exists(poiDir)) exit("The parent folder " +parentDir+ " does not contain POI folder");
poiList = getFileList(poiDir);
if (poiList.length == 0) exit("POI folder in " +parentDir+ " is empty");
if (imgList.length != poiList.length) {
	Dialog.create("WARNING");
	Dialog.addMessage("The number of images and folders of Particule of Interest (within POI folder) are different.");
	Dialog.addChoice("What do you want to do?", newArray("Continue", "Cancel"));
	Dialog.addMessage("");
	Dialog.addMessage("Only images for which a POI folder is found will be analyzed.");
	Dialog.show();
	
	if (Dialog.getChoice() == "Cancel") exit("The user ask to stop CZA_analysis macro");
}
print("");
print("Directory of POI folder: " + poiDir);
print("Number of folder: " + poiList.length);
print("");

/// Check whether POI folder exist, is empty or not, number of folder diff than number of images
drawerDir = parentDir + "/ZOI";
if (!File.exists(drawerDir)) exit("The parent folder " +parentDir+ " does not contain ZOI folder");
drawerList = getFileList(drawerDir);
if (drawerList.length == 0) exit("ZOI folder in " +parentDir+ " is empty");

// If several drawer found, ask which one to use
if (drawerList.length > 1) {
	Dialog.create("Choose drawer");
	Dialog.addMessage("The images were preprocessed using several drawer algorithms,\nand several types of regions of interest were defined.");
	Dialog.addChoice("Which one do you want to use", drawerList);
	Dialog.show();
	
	drawer = Dialog.getChoice();
} else {
	drawer = drawerList[0];
}

zoiDir = drawerDir + "/" + drawer;
zoiList = getFileList(zoiDir);
if (zoiList.length == 0) exit(drawer + " folder in " +parentDir+ " is empty");
if (imgList.length != zoiList.length) {
	Dialog.create("WARNING");
	Dialog.addMessage("The number of images and folders of Zone of Interest (within ZOI folder) are different.");
	Dialog.addChoice("What do you want to do?", newArray("Continue", "Cancel"));
	Dialog.addMessage("");
	Dialog.addMessage("Only images for which a ZOI folder is found will be analyzed.");
	Dialog.show();
	
	if (Dialog.getChoice() == "Cancel") exit("The user ask to stop CZA_analysis macro");
}
print("");
print("Zone of Interest chosen: " + drawer);
print("Directory of ZOI folder: " + zoiDir);
print("Number of folder: " + zoiList.length);
print("");

/// Check whether POI folder and ZOI folder has the same number of folders
if (poiList.length != zoiList.length) {
	Dialog.create("WARNING");
	Dialog.addMessage("The number of folders of Particule of Interest (within POI folder)\nand folders of Zone of Interest (within ZOI folder) are different.");
	Dialog.addChoice("What do you want to do?", newArray("Continue", "Cancel"));
	Dialog.addMessage("");
	Dialog.addMessage("Only images for which a POI and ZOI file is found will be analyzed.");
	Dialog.show();
	
	if (Dialog.getChoice() == "Cancel") exit("The user ask to stop CZA_analysis macro");
}

/// Check whether the Quantification folder exist and has already some data.
quantifDir = parentDir + "/Quantification";
if (!File.exists(quantifDir)) File.makeDirectory(quantifDir);
quantifList = getFileList(quantifDir);

outputDir = quantifDir + "/" + drawer;
if (!File.exists(outputDir)) File.makeDirectory(outputDir);
outputList = getFileList(outputDir);

if(outputList.length > 0) {
	Dialog.create("Note");
	Dialog.addMessage("Please note that the quantification already contains data");
	Dialog.addMessage("Only images for which no quantification is found will be analyzed.");
	Dialog.show();
}
print("");
print("Directory of output folder: " + outputDir);
print("Number of folder: " + outputList.length);
print("");















