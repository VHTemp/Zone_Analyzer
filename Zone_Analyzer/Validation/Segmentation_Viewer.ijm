/**
 * @name        Segmentation_Viewer
 * @location    Fiji/plugins/Zone_Analyzer/
 * @description Script of the Zone Analyzer menu used to check ZOI and SOI defined previously using
 * 				SOI_Segmenter or ZOI_Segmenter
 *
 * @usage       Plugins > Zone Analyzer > Validation > Segmentation Viewer
 *                1. Choose the folder containing the images (or a specific image).
 *                	- Images that have SOI and ZOI will be open one by one.
 *                	- The image will be process in such way: 
 *                		- First slice will be composite image using channel for those SOI were defined
 *                			- On this image, the ZOI will be drawn
*                		- The next slices will be each channel with their respective SOI drawn
 *                2. Follow the instructions of the dialogs.
 *                	- Users is able to write some comments. 
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      nothing. A table is generated with comments of the user.
 */
 
 
// Plan
// 1. Initialization
// 2. Main code
//    2.1 Ask image folder/image and option checking
//	  2.2 Check whether ZOI, SOI and colocalization exist according user
//    2.2 Ask user what to check
//			- ZOI
//			- Choose SOI according list
//    2.3 Check ZOI/SOI
//			- Open Image + ZOI + SOI according user input
//			- Give possibility to write comments
//			- Update comment Table + countdown
// 3. Functions
//    3.1 Project
//    3.2 Define new Zones Of Interest
//    3.3 Check and correct Zones Of Interest
//    3.4 Tools

var parentDir, settingDir, soiDir, zoiDir, quantifDir;
var imgPath, imgArray;

macro "Segmentation_Viewer" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";
	retStr = runMacro(coreDir + "setupEnvironment.ijm", "ZOI segmentation" + "||" + "Convexify");
	if (retStr == "stop macro" || retStr == "[aborted]") exit;
	
	// 2. Main
	
		// 2.1 Ask image folder/image and option checking
		actionArray = newArray("Check ZOI", "Check SOI", "Check Colocalization");
		
		Dialog.createNonBlocking("Get Image");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addDirectory("Select the folder containing the images:", "");
		Dialog.addMessage("OR");
		Dialog.addFile("Select a specific image:", "");
		Dialog.addMessage("");
		Dialog.addMessage("What do you want to do?");
		for (i = 0; i < actionArray.length; i++) {
			Dialog.addCheckbox(actionArray[i], false);
		}
		Dialog.show();
		
		imgDir = Dialog.getString();
		imgPath = Dialog.getString();	
		isZoiCheck = Dialog.getCheckbox();
		isSoiCheck = Dialog.getCheckbox();
		isColocCheck = Dialog.getCheckbox();
		
		
		while (true) {
			if (imgDir != "" && imgPath == "") {
				imgListStr = runMacro(utilsDir + "getImageList.ijm", imgDir);
				imgArray = split(imgListStr, "(\\|\\|)");
				print("User choose a directory");
				print(imgArray.length + " found in the directory");
				break;
			
			} else if (imgDir == "" && imgPath != "") {
				open(imgPath);
				getTitle();
				print("User choose to open a single image: ");	
				print(getTitle);
			
			} else {
				waitForUser("You have to select at least one directory or one image...");
				continue;
			
			}
		}

	
		retStr = runMacro(utilsDir + "checkPriorAnalysis.ijm", imgDir);
		if (retStr == "stop macro" || retStr == "[aborted]") exit;
		dirArray = split(retStr, "(||)");
		
		parentDir = dirArray[0];
		settingDir = dirArray[1];
		soiDir = dirArray[2];
		zoiDir = dirArray[3];
		quantifDir = dirArray[4];
		
		// 2.2 Check whether ZOI, SOI and colocalization exist according user
		isZoiPresent = "1";
		isSoiCheck = "1";
		isColocCheck = "1";
		if (isZoiCheck) isZoiPresent = checkZOIDir();
		if (isSoiCheck) isSoiPresent = checkZOIDir();
		if (isColocCheck) isColocPresent = checkZOIDir();
		
		if (isZoiCheck == "0" || isSoiPresent == "0" || isColocPresent == "0" || ) eixt;
		
	// Function 
	
	function checkDirAndGetFileList(dir) { 
		// function to check whether a directory is present and whether is contains files
		// return as string list of files
		
		isExist = File.exists(dir);
		if (isExist) {
			array = getFileList(dir);
			
		}
		
		
	}

		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
 
