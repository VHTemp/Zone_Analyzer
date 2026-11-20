// Segmentation of Grays scale image

// Initialization
// General variable
/// Directory
var imgDir, settingDir, segImgDir, soiSettingDir; 
/// General variable from general_setting
var nameChannelUseArray, colorChannelArray, positionChannelArray;
///Variable of checkDimensionImg
var initChannels, initSlices, initFrames;


/// Install library
core = getDirectory("macros") + "za_library/core/";
utils = getDirectory("macros") + "za_library/utils/";
runMacro(utils+"closeAllWindows.ijm");
run("Set Measurements...", "  redirect=None decimal=0");

var nameChannelUseArray, indexChannelUseArray, nameChannelNotUseArray, indexChannelNotUseArray;

// Start the plugin 
print("############################################################################");
print("#### Start define Signal Of Interest (SOI) from Gray Scale Image images ####");
print("############################################################################");
setLocation_Log();
setLocation_ROIManager();

Dialog.create("Choose Directory");
Dialog.addDirectory("Indicate the folder containing the images","");
Dialog.addCheckbox("Check the box if you want to open a specific image to set up threshold: ", false);
Dialog.addMessage("If not checked, the first image present on the folder will be used to set up threshold");
Dialog.addMessage("");
Dialog.addCheckbox("Start with the setting mode: ", true);
Dialog.addMessage("The testing mode is to fine-tune segmentation setting on different images without saving SOI");
Dialog.addMessage("After the first image, other image from the same folder will open to check out/modify the setting");
Dialog.show();

print("Get input file names");
imgDir = Dialog.getString();
print("Directory containing the images: " + imgDir);

useRefImg = Dialog.getCheckbox();
doSetupSession = Dialog.getCheckbox();

imgArray = getFileList(imgDir);
print("Number of images detected: " + imgArray.length);

parentDir = File.getParent(imgDir);
fileArray = getFileList(parentDir);
 // List of files in the parent directory
settingDir = parentDir+"/za_setting/";
soiSettingDir = settingDir+"SOI/";
segImgDir = parentDir + "/SOI/";

runMacro(core+"setupEnvironment.ijm", imgDir);

// Load general setting
open(settingDir+"/general_setting.csv");
print("");
print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
if (Table.columnExists("nameChannel")) {
	nameChannelArray = Table.getColumn("nameChannel");
	nameChannelArray = Array.deleteValue(nameChannelArray, "");
	print("Channel: ");
	Array.print(nameChannelArray);
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}
if (Table.columnExists("colorChannel")) {
	colorChannelArray = Table.getColumn("colorChannel");
	colorChannelArray = Array.deleteValue(colorChannelArray, "");
	print("Color: ");
	Array.print(colorChannelArray);
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}
if (Table.columnExists("positionChannel")) {
	positionChannelArray = Table.getColumn("positionChannel");
	positionChannelArray = Array.deleteValue(positionChannelArray, "");
	print("Position: ");
	Array.print(positionChannelArray);
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}

// Check whether SOI folder in empty or not, check for which image which segmentation was done
/// Creation of segmentation_track table. One column per nameChannel. One line per image
Table.create("segmentation_track");
Table.set("image", 0, 0);
for (channel = 0; channel < nameChannelArray.length; channel++) {
	Table.set(nameChannelArray[channel], 0, 0);
}
Table.update();

segImgArray = getFileList(segImgDir);
trueArray = newArray(nameChannelArray.length);
for (t = 0; t < nameChannelArray.length; t++) trueArray[t] = true;

if (segImgArray.length == 0) {
	// If no subfolder found in SOI folder, segmentation was not initiated
	print("");
	print("Segmentation have not been initiated");
	Dialog.create("Segmentation");
	Dialog.addMessage("Initiation of SOI segmentation");
	Dialog.addMessage("Indicate which channel you want to segment");
	Dialog.addMessage("Choose the channel you want to segment: ");
	Dialog.addCheckboxGroup(nameChannelArray.length, 1, nameChannelArray, trueArray);
	Dialog.show();
	defineUseChannel("usedChannelTbl"); // Create manualThresholdingSoi in which is indicated which channel/marker is used for segmentation
	
} else {
	print("");
	print("Segmentation have been initiated");
	
	// Check which images were segmented for which markers
	// Note: SOI Folder > one subfolder per image > one .zip per signal
	for (img = 0; img < segImgArray.length; img++) {
		nameImg = segImgArray[img];
		if (endsWith(nameImg, "/")) nameImg = replace(nameImg, "/", ""); // Required because file path finish with / or \\
		if (endsWith(nameImg, "\\")) nameImg = replace(nameImg, "\\", "");
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("For image: " + nameImg);
		selectWindow("segmentation_track");
		Table.set("image", img, nameImg);
		subSoiDir = segImgDir + nameImg;
		soiArray = getFileList(subSoiDir);
		print(soiArray.length + " SOI found");
		for (soi = 0; soi < soiArray.length; soi++) {
			nameSOI = soiArray[soi];
			print("Name POI file: " + nameSOI);
			nameSOI = replace(nameSOI, ".zip", ""); // presence of ROI
			nameSOI = replace(nameSOI, "_abs.txt", ""); // absence of ROI
			print("For channel: "+nameSOI);
			selectWindow("segmentation_track");
			Table.set(nameSOI, img, true);
		}
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
	}
	selectWindow("segmentation_track");
	Table.update();
	
	// Create an array (countArray) to know one many images were segmented for each channel
	countArray = newArray(nameChannelArray.length);
	for(channel = 0; channel < nameChannelArray.length; channel++) {
		array = Table.getColumn(nameChannelArray[channel]);
		count=0;
		for (i = 0; i < array.length; i++) {
			if (array[i]) {
				count++;
				print(count);
			}
		}
		countArray[channel] = count;
	}
	Array.print(countArray);
	
	// Indicate to user how many images were segmented for each channel + what he/she wants to do.
	Dialog.create("Segmentation");
	Dialog.addMessage("Segmentation of SOI already initiated: ");
	for (channel = 0; channel < nameChannelArray.length; channel++) {
		Dialog.addMessage(nameChannelArray[channel] + ": " + countArray[channel] + " out of " + imgArray.length);
	}
	Dialog.addMessage("");
	Dialog.addMessage("Choose the channel you want to segment: ");
	Dialog.addCheckboxGroup(nameChannelArray.length, 1, nameChannelArray, trueArray);
	Dialog.show();
	defineUseChannel("usedChannelTbl"); // Create manualThresholdingSoi in which is indicated which channel/marker is used for segmentation
}

//// Script for setup mode
if (doSetupSession) {
	print("~~~~~~~~~~~~~~~~~~~~~");
	print("Start the configuration session");
	img = 0;
	imgUseForTraining = newArray();
	
	while (doSetupSession) {
		close("*");
		print("~~~~~~~~~~~~~~~~~~~~~");
		print("");
		print("Open image n°" + img+1);
		if (useRefImg) {
			print("Open a specific reference image");
			open(File.openDialog("Select image: "));
			refImgTitle = getTitle();
			imgTitle = getTitle();
		} else {
			randomImg = floor(random() * imgArray.length);
			open(imgDir+File.separator+imgArray[randomImg]);
			imgTitle = getTitle();
			if (img == 0) {
				print("Open a random image as reference image");
				refImgTitle = getTitle();
			}
		}
		
		performSegmentation(img, imgTitle, "setup");
		
		img++;
		Dialog.create("Image n°" + img + "done");
		Dialog.addMessage("You have defined the settings for segmenting the " + nameChannelArray.length + "channel(s)");
		Dialog.addRadioButtonGroup("What do you want to do?", newArray("Open next image", "Open a specific image", "Stop setup session", "Stop setup session and perform segmentation"), 2, 1, "Open next Image");
		Dialog.show();
		
		choice = Dialog.getRadioButton();
		useRefImgDir = Dialog.getString();
		
		if (choice == "Stop setup session") {
			runMacro(utils+"closeAllWindows.ijm");
			break;
			exit("Setup session stopped");
		} else if (choice == "Stop setup session and perform segmentation") {
			doSetupSession = false;
			print("Setup session stopped");
			break;
		} else if (choice == "Open a specific image") {
			useRefImg = true;
		} else if (choice == "Open next image") {
			useRefImg = false;
		}
	}
}

//// Script for segmentation
if(!doSetupSession) {
	print("~~~~~~~~~~~~~~~~~~~~~");
	print("Start segmentation");
	
	for (img = 0; img < imgArray.length; img++) {
		close("*");
		print("~~~~~~~~~~~~~~~~~~~~~");
		print("");
		print("Open image n°" + img+1);
		open(imgDir+File.separator+imgArray[img]);
		imgTitle = getTitle();
		runMacro(utils+"ensureDirectory.ijm", imgTitle+"||"+segImgDir);
		performSegmentation(img, imgTitle, "segmentation");
		print(img+1 +" out of " + imgArray.length + " segmented");
	}
	print("Al images were processed");
	close("*");
	exit("Congrat! all images were segmented");
}

function performSegmentation(img, imgTitle, mode) { 
	// Main Segmentation that split channel and called Threshold

	//Function to check whether all images are similar in term of dimension
	checkDimensionImg(img);
	
	// Split channel, rename img according marker and initial macro for segmentation
	if (initChannels>1) run("Split Channels");
	
	for (c = 0; c < nameChannelArray.length; c++) {
		isUsed = false;
		for (usedC = 0; usedC < nameChannelUseArray.length; usedC++) {
			if (nameChannelArray[c] == nameChannelUseArray[usedC]) {
				isUsed = true;
				break;
			}
		}
		
		if (isUsed) {
			print(nameChannelArray[c] + " was selected for segmentation");
			selectImage("C"+ c+1 +"-"+imgTitle);
			rename(nameChannelArray[c]);
			runMacro(core+"setupManualThresholdSegmentation.ijm", nameChannelArray[c]+"||"+soiSettingDir+"||"+mode);
			if(mode == "segmentation") {
				if (roiManager("count") == 0) {
					roi = File.open(segImgDir+imgTitle+"/"+nameChannelArray[c]+"_abs.txt"); // ROI manager can not save if empty. Workaround : save txt indicate the absence of signal
					File.close(roi);
				} else {
					roiManager("save", segImgDir+imgTitle+"/"+nameChannelArray[c]+".zip");
				}
				print("ROI saved in "+ segImgDir+imgTitle);
			}
			print(nameChannelArray[c] + " processed");
			close(nameChannelArray[c]);
		} else {
			print(nameChannelArray[c] + " was NOT selected for segmentation");
			close("C"+ c+1 +"-"+imgTitle);
		}
	}
}


//// FUNCTION

function checkDimensionImg(img) {
	// Check whether the images has the same dimension than the first images
	if (img==0) {
		imgTitle = getTitle();
		getDimensions(width, height, initChannels, initSlices, initFrames);
		if (nameChannelArray.length != initChannels) {
			exit("The current image does not have the same number of channels as specified at the start of the project.\n"+
					"-------------------------------------\n"+
					"Number of channels specified at the beginning: " + nameChannelArray.length+"\n"+
					"-------------------------------------\n"+
					"Current image: " + imgTitle +"\n"+ 
					"Number of channels: " + initChannels+"\n"+
					"-------------------------------------\n"+
					"All images in the input folder must be the same dimensions and,\nideally, should have been taken during the same experiment.");
		}
	} else {
		getDimensions(width, height, channels, slices, frames);
		if (channels != initChannels || slices != initSlices || frames != initFrames) {
			exit("The current image does not have the same dimensions as the reference image\n"+
					"-------------------------------------\n"+
					"Reference image: " + refImgTitle +"\n"+ 
					"Number of channels: " + initChannels+"\n"+
					"Number of clices: " + initSlices+"\n"+
					"Number of frames: " + initFrames+"\n"+
					"-------------------------------------\n"+
					"Current image: " + imgTitle +"\n"+ 
					"Number of channels: " + channels+"\n"+
					"Number of clices: " + slices+"\n"+
					"Number of frames: " + frames+"\n"+
					"-------------------------------------\n"+
					"All images in the input folder must be the same dimensions and,\nideally, should have been taken during the same experiment.");
		}
	}
}

function duplicateIf(imageName, duplicatedName) { 
	// Duplicate the image only is not yet duplicated (with name duplicated name)
	wdArray = getList("image.titles");
	isDuplicated = false;
	for (wd = 0; wd < wdArray.length; wd++) {
		if (wdArray[wd] == duplicatedName) {
			isDuplicated = true;
			break;
		}	
	}
	
	if(!isDuplicated) {
		selectImage(imageName);
		run("Duplicate...","title="+duplicatedName);
	}
	setLocation_multipleImg();
}

function defineUseChannel(nameTable) {
	// allow to define whether a channel is used for segmentation and create useChannel.csv
		useCount=0;
		notUseCount=0;
		nameChannelUseArray = newArray();
		indexChannelUseArray = newArray();
		nameChannelNotUseArray = newArray();
		indexChannelNotUseArray = newArray();
		for (cb = 0; cb < nameChannelArray.length; cb++) {
			if (Dialog.getCheckbox()) {
				print(nameChannelArray[cb]+ " chosen for segmentation");
				nameChannelUseArray[useCount] = nameChannelArray[cb];
				indexChannelUseArray[useCount] = cb;
				useCount++;
			} else {
				print(nameChannelArray[cb]+ " won't be used for segmentation");
				nameChannelNotUseArray[notUseCount] = nameChannelArray[cb];
				indexChannelNotUseArray[notUseCount] = cb;
				notUseCount++;
			}
		}
		Table.create(nameTable);
		Table.setColumn("nameChannelUseArray", nameChannelUseArray);
		Table.setColumn("indexChannelUseArray", indexChannelUseArray);
		Table.setColumn("nameChannelNotUseArray", nameChannelNotUseArray);
		Table.setColumn("indexChannelNotUseArray", indexChannelNotUseArray);
		Table.update();
}


function createArray(lengthArray, value) { 
	// retrun an array of a specific length, each index filled with value
	array = newArray(lengthArray);
	for (i = 0; i < lengthArray; i++) {
		array[i] = value;
	} 
	return array;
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

function setLocation_Threshold() {
	run("Threshold...");
	selectWindow("Threshold");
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