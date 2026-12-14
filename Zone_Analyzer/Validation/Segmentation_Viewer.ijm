/**
 * @name        Segmentation_Viewer
 * @location    Fiji/plugins/Zone_Analyzer/
 * @description Script of the Zone Analyzer menu used to check ZOI and SOI defined previously using
 * 				SOI_Segmenter or ZOI_Segmenter
 *
 * @usage       Plugins > Zone Analyzer > Validation > Segmentation Viewer
 *                1. Choose the folder containing the images.
 *                2. Choose Image and what you want to check (between ZOI, SOI and Colocalization)
 *                3. Start checking:
 *                	- Images that have ZOI, SOI and/or Colocalization will be open one by one.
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
//    2.1 Ask image folder and check if ZOI/SOI/Colocalization folder is empty or not.
//	  2.2 Ask which image to check and what to check
//			- ZOI according list
//			- SOI according list
//			- Colocalization according list
//    2.3 Check ZOI/SOI/Colocalization
//			- Open Image + ZOI + SOI + Colocalization according user input
//			- Give possibility to write comments
//			- Update comment Table + countdown
// 3. Functions
//    3.1. getDir();
//	  3.2. loadChannel();
//    3.3  checkZoiSoiColoc();
//	  3.4  getCombiArray(settingDir);
//	  3.5  askUserWhatToCheck(isFilledArray);
//	  3.6  arrangeImg(imgTitle);
//	  3.7  drawZOI(imgTitle);
//	  3.8  drawSOI(imgTitle);
//	  3.9  drawColoc(imgTitle);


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
	
	
	//===========================================================//
	// 2. Main
		
		//------------------------------------------------------------
		// 2.1 Ask image folder
		getDir();
		loadChannel();
		isFilledArray = checkZoiSoiColoc(); // 0 : ZOI, 1: SOI, 2: Coloc
		
		isSegFound = false;
		for (i = 0; i < isFilledArray.length; i++) {
			if (isFilledArray[i] == "1") {
				isSegFound = true;
				break;
			}
		}
		if (!isSegFound) exit("There is any segmentation found for ZOI, SOI, Colocalization.\nMacro is stopped");
		
		//------------------------------------------------------------
		// 2.2 Ask if checking specific image or all from image 1
		checkArray = askWhatToCheck(isFilledArray);
		
		if (checkArray == "stop macro") {
			exit;
		} else {
			imgPath = checkArray[0];
			doCheckZOI = checkArray[1];
			doCheckSOI = checkArray[2];
			doCheckColoc = checkArray[3];
		}
		
		//------------------------------------------------------------
		// 2.3 Check ZOI/SOI/Colocalization
		
		imgIndex = -1;
		radButArray = newArray("Open a specific image", "Open next image", "Open previous image", "Stop macro");
		lastRadBut = "Open next image";
		
		while (true) {
			Dialog.createNonBlocking("Checking");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addRadioButtonGroup("What do you want to do: ", radButArray, radButArray.length, 1, lastRadBut);
			Dialog.show();
			
			lastRadBut = Dialog.getRadioButton();
			
			//--------------------------------------------------
			if (lastRadBut == "Open a specific image") {
				imgPath = File.openDialog("Choose an image");
				imgTitle = File.getName(imgPath);
				
				for (i = 0; i < imgArray.length; i++) {
					if (imgTitle == imgArray[i]) {
						imgIndex == i;
						break;
					}
					
					imgPath = imgDir+imgArray[imgIndex];
				}
			
			//--------------------------------------------------
			} else if (lastRadBut == "Open next image")	{
				imgIndex++;
				
				if (imgIndex > imgArray.length) {
					waitForUser("Last Image reached", "Since the last images was reached, you restart from image n°0");
					imgIndex == 0;
				}
				
				imgPath = imgDir+imgArray[imgIndex];
			}
			
			//--------------------------------------------------
			else if (lastRadBut == "Open previous image") {
				imgIndex--;
				
				if (imgIndex < 0) {
					waitForUser("Last Image reached", "Since the first images was reached, you restart from image the last image n°" + imgArray.length+1);
					imgIndex == imgArray.length;
				}
				
				imgPath = imgDir+imgArray[imgIndex];
			}
			
			//--------------------------------------------------
			else if (lastRadBut == "Stop macro") exit;
			
			//--------------------------------------------------
			
			open(imgPath);
			imgTitle = getTitle();
				
			arrangeImg(imgTitle);
			if (doCheckZOI)			drawZOI(imgTitle);
			if (doCheckSOI)			drawSOI(imgTitle);
			if (doCheckColoc)		drawColoc(imgTitle);
			
			
	}

	//===========================================================//
	// 3. Functions

	
	function getDir() {
		// Ask user image folder / image. Then get and check directory
		
			Dialog.createNonBlocking("Get Image folder");
			Dialog.addDirectory("Select the folder containing the images:", "");
			Dialog.show();
			
			imgDir = Dialog.getString();			
			
			retStr = runMacro(utilsDir + "checkSoiZoiDir.ijm", imgDir,"||0");
			if (retStr == "stop macro" || retStr == "[aborted]") exit;
			dirArray = split(retStr, "(||)");
			
			parentDir = dirArray[0];
			settingDir = dirArray[1];
			soiDir = dirArray[2];
			zoiDir = dirArray[3];
			quantifDir = dirArray[4];
			
			imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
	}

	function loadChannel() { 
	// Load the general setting
		close("general_setting.csv");
		Table.open(settingDir + "general_setting.csv");
		if (!Table.columnExists("nameChannel", "general_setting.csv")) stopMacro("general_setting.csv is corrupted:\n" + settingDir);
		nameChannelArray = Table.getColumn("nameChannel", "general_setting.csv");
		nameChannelArray = Array.deleteValue(nameChannelArray, "");
		close("general_setting.csv");
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Channels: ");
		Array.print(nameChannelArray);
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
	}


	function checkZoiSoiColoc() {
		// Go throught ZOI, SOI, Coloc folder/subfolder and count how many images/channels were imaged
		
		print("===================================");
		print("Check segmentation for ZOI, SOI and Colocalization");
		print(imgArray.length + " images found in image folder");
		print("-----------------------------------");
	
		//-----------------------------------------------------------------------------------------------------------------------------
		/// First, check ZOI folder/subfolder
		
		segFoldArray = getFileList(zoiDir);
		
		if (segFoldArray.length > 0) {
			segMessStr = "Number of images segemented for each Zone:";
		
			for (i = 0; i < segFoldArray.length; i++) {
				segsubFold = getFileList(zoiDir+segFoldArray[i]);
				segMessStr = segMessStr + "\n	- For " + segFoldArray[i] + ": " + segsubFold.length;
			}
			print(segMessStr);
			print("-----------------------------------");
			
			isZOIfilled = "1";
		
		} else {
			
			print("ZOI folder is empty.\nZOI segmentation was not done");
			print("-----------------------------------");
			
			isZOIfilled = "0";
		}
		
		
		//-----------------------------------------------------------------------------------------------------------------------------
		/// Second, for each channel, number of images already segmented (SOI folder > one sub-folder per image > one file per channel)
		
		soiArray = getFileList(soiDir);
		
		if (soiArray.length > 0) {
			print(soiArray.length + " images were segmented for channels");
	
			soiMessStr = "Number of images already segmented for each channel:";
			
			soiCountArray = newArray(nameChannelArray.length);
			soiCountArray = Array.fill(nameChannelArray, 0);
			
			for (s = 0; s < soiArray.length; s++) {
				for (c = 0; c < nameChannelArray.length; c++) {
					isSaved = runMacro(utilsDir + "isSoiSaved.ijm", soiDir + "||"+ soiArray[s] + "||" + nameChannelArray[c]);
					if (isSaved == "1") soiCountArray[c]++;
				}
			}
			
			for (c = 0; c < nameChannelArray.length; c++) {
					soiMessStr = soiMessStr + "\n	- For " + nameChannelArray[c] + ": " + soiCountArray[c];
			}
			
			print(soiMessStr);
			print("-----------------------------------");
			
			isSOIfilled = "1";
		
		} else {
			
			print("SOI folder is empty.\nSOI/Weka segmentation was not done");
			print("-----------------------------------");
			
			isSOIfilled = "0";
		}
	
		
		//-----------------------------------------------------------------------------------------------------------------------------
		/// Third, for each colocalization done
		
		colocArray = getFileList(colocDir);
		
		if (colocArray.length > 0) {
			print(colocArray.length + " images were used for colocalization analysis");
		
			colocMessStr = "Number of images used for colocalization analysis:";
			combiArray = getCombiArray(settingDir);
			
			if (combiArray != "-1") {
				
				colocCountArray = newArray(combiArray.length);
				colocCountArray = Array.fill(colocCountArray, 0);
				
				for (i = 0; i < imgArray.length; i++) {
					for (o = 0; o < combiArray.length; o++) {
						isSaved = runMacro(utilsDir + "isSoiSaved.ijm", colocDir + "||"+ imgArray[i] + "||" + combiArray[o]);
						if (isSaved == "1") colocCountArray[o]++;		
					}
				}
				
				for (o = 0; o < colocArray.length; o++) {
					colocMessStr = colocMessStr + "\n	- For " + colocArray[o] + ": " + colocCountArray[o];
				}
				print(colocMessStr);
				
				isColocfilled = "1";
			}
			print("-----------------------------------");	
		
		} else {
			print("Colocalization folder is empty.\nColocalization analysis was not achieved");
			print("-----------------------------------");
			
			isColocfilled = "0";
		}
		
		return newArray(isZOIfilled, isSOIfilled, isColocfilled);
	}

	function getCombiArray(settingDir) { 
		// Get all colocalization performed as array
		close("colocalization_summary.csv");
		if (File.exists(settingDir + "Colocalization/summary.csv")) {
			Table.open(settingDir + "Colocalization/summary.csv");
			if (!Table.columnExists("combinaison", "summary.csv")) stopMacro("summary.csv is corrupted:\n" + settingDir + "Colocalization/");
		
		} else {
			print("No colocalization analysis done...");
			return "-1";
		}
		
		combinaisonArray = Table.getColumn("combinaison", "summary.csv");
		combinaisonArray = Array.deleteValue(combinaisonArray, "");
		close("summary.csv");
		
		return combinaisonArray;
	}

	function askUserWhatToCheck(isFilledArray) {
	
		checkBoxArray = newArray();
		if (isFilledArray[0] == 1)		checkBoxArray[checkBoxArray.length] = "Check ZOI";
		if (isFilledArray[1] == 1)		checkBoxArray[checkBoxArray.length] = "Check SOI";
		if (isFilledArray[2] == 1)		checkBoxArray[checkBoxArray.length] = "Check Colocalization";
		checkBoxArray[checkBoxArray.length] = "Stop macro";
	
		actionArray = newArray("Check ZOI", "Check SOI", "Check Colocalization", "Stop macro");
		
		Dialog.createNonBlocking("Choose image and what to check");
		Dialog.addMessage("If you want to check a specific image, choose one bellow");
		Dialog.addFile("Choose specific image: ", imgDir);
		Dialog.addMessage("Otherwise, the first image will open");
		Dialog.addMessage("");
		Dialog.addMessage("Choose what you want to check");
		for (i = 0; i < checkBoxArray.length; i++) {
			Dialog.addCheckbox(checkBoxArray[i], false);
		}
		Dialog.show();
		
		pathStr = Dialog.getString();
		lowerPathStr = toLowerCase(pathStr);
		if(endsWith(lowerPathStr, ".tif") || endsWith(lowerPathStr, ".tiff"))	imgPath = pathStr;
		else 																	imgPath = "";
		
		doCheckZOI = false;
		doCheckSOI = false;
		doCheckColoc = false;
		
		for (i = 0; i < checkBoxArray.length; i++) {
			if (Dialog.getCheckbox() == "Check ZOI")	doCheckZOI = true;
			if (Dialog.getCheckbox() == "Check SOI")	doCheckZOI = true;
			if (Dialog.getCheckbox() == "Check Colocalization")	doCheckZOI = true;
			if (Dialog.getCheckbox() == "Stop macro") return "stop macro";
		}
		
		return imgPath, doCheckZOI, doCheckSOI, doCheckColoc;
	}

	function arrangeImg(imgTitle) {
		setBatchMode("hide");
		selectImage(imgTitle);
		run("Duplicate...", "title=merge duplicate");
		run("RGB Color");
		close("merge");
		selectImage("merge (RGB)");
		rename("Merge");
		
		selectImage(imgTitle);
		
		run("Split Channels");
		for (n = 0; n < nameChannelArray.length; n++) {
			selectImage("C"+ (n+1) +"-"+imgTitle);
			rename(nameChannelArray[n]);
			run("Grays");
		}
		run("Images to Stack", "use");
		rename(imgTitle);
		setBatchMode("show");
	}

		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
 
