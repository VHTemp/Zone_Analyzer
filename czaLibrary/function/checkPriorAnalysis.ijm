// Macro use by analysis macros to 
/// - define directory
/// - check whether appropriate folder and files are present
/// - define which ZOI should be used in the analysis
/// - define which channels should be take into account in the analysis
// Need as input img directory
// create several output
/// - parentDir
macro "checkPriorAnalysis" {
	print("");
	print("Call checkPriorAnalysis macro");
	imgDir = getArgument();
	imgArray = getFileList(imgDir);
	parentDir = File.getParent(imgDir);
	
	// Check if general setting folder are present
	settingDir = parentDir+"/CZA_setting/"; // Will need to change for setting
	
	// Check whether SOI folder exist, is empty or not, number of folder diff than number of images
	soiDir = parentDir + File.separator + "SOI";
	if (!File.exists(soiDir)) exit("The parent folder " +parentDir+ " does not contain SOI folder");
	soiArray = getFileList(soiDir);
	if (soiArray.length == 0) exit("SOI folder in " +parentDir+ " is empty");
	if (imgArray.length != soiArray.length) {
		Dialog.create("WARNING");
		Dialog.addMessage("Please note that some images were not segmented for any channels.");
		Dialog.addChoice("What do you want to do?", newArray("Continue", "Cancel"));
		Dialog.addMessage("");
		Dialog.addMessage("Only images for which a SOI folder is found will be analyzed.");
		Dialog.show();
		
		if (Dialog.getChoice() == "Cancel") exit;
	}
	print("");
	print("Directory of SOI folder: " + soiDir);
	print("Number of folder: " + soiArray.length);
	print("");
	
	// Check whether ZOI folder exist, is empty or not, number of folder diff than number of images
	zoiDir = parentDir + File.separator + "ZOI";
	if (!File.exists(zoiDir)) exit("The parent folder " +parentDir+ " does not contain ZOI folder");
	zoiArray = getFileList(zoiDir);
	if (zoiArray.length == 0) exit("ZOI folder in " +parentDir+ " is empty");
	
	/// If several zoi folder found, ask which one to use
	if (zoiArray.length > 1) {
		Dialog.create("Choose a specific ZOI");
		Dialog.addMessage("The images were preprocessed using several segmenters,\nand several types of zone of interest were defined.");
		Dialog.addChoice("Which one do you want to use", zoiArray);
		Dialog.show();
		
		zoi = Dialog.getChoice();
	} else {
		zoi = zoiArray[0];
	}
	if (endsWith(zoi, "/")) zoi = replace(zoi, "/", "");
	if (endsWith(zoi, "\\")) zoi = replace(zoi, "\\", "");
	zoiDir = zoiDir + File.separator + zoi + "/";
	
	///Then check whether in the ZOI directory there is appropriate files
	imgSegArray = getFileList(zoiDir);
	if (imgSegArray.length == 0) exit(zoi + " folder is empty");
	if (imgSegArray.length != imgArray.length) {
		Dialog.create("WARNING");
		Dialog.addMessage("Please note that some images were not segmented for the zone " + zoi);
		Dialog.addChoice("What do you want to do?", newArray("Continue", "Cancel"));
		Dialog.addMessage("");
		Dialog.addMessage("Only images for which a ZOI folder is found will be analyzed.");
		Dialog.show();
		
		if (Dialog.getChoice() == "Cancel") exit;
	}
	
	print("");
	print("Zone of Interest chosen: " + zoi);
	print("Directory of ZOI folder: " + zoiDir);
	print("Number of folder: " + imgSegArray.length);
	print("");
	
	// Check whether SOI folder and ZOI folder has the same number of folders
	if (soiArray.length != imgSegArray.length) {
		Dialog.create("WARNING");
		Dialog.addMessage("Please note : the number of folders in SOI folder)\nand folders of in ZOI folder are different.");
		if (soiArray.length > imgSegArray.length) {
			Dialog.addMessage("There are more images segmented for the Signal than for Zone");
		} else {
			Dialog.addMessage("There are more images segmented for the Zone than for Signal");
		}
		Dialog.addMessage("");
		Dialog.addChoice("What do you want to do?", newArray("Continue", "Cancel"));
		Dialog.addMessage("");
		Dialog.addMessage("Only images for which a SOI and ZOI file is found will be analyzed.");
		Dialog.show();
		
		if (Dialog.getChoice() == "Cancel") exit;
	}
	
	/// Check whether the Quantification folder exist and has already some data.
	quantifDir = parentDir + File.separator + "Quantification";
	if (!File.exists(quantifDir)) File.makeDirectory(quantifDir);

	output = parentDir+"||"+settingDir+"||"+soiDir+"||"+zoiDir+"||"+quantifDir;
	return output;
}
