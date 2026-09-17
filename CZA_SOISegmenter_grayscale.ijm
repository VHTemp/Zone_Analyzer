// Segmentation of Grays scale image

// Initialization
/// Install library
library = getDirectory("macros") + "czaLibrary/function/";
runMacro(library+"closeAllWindows.ijm");
run("Set Measurements...", "  redirect=None decimal=0");
var nameChannelUseArray, indexChannelUseArray, nameChannelNotUseArray, indexChannelNotUseArray;

// Start the plugin 
print("#################################################");
print("#### Start define Signal Of Interest (SOI) from Gray Scale Image images ####");
print("#################################################");
setLocation_Log();
setLocation_ROIManager();

Dialog.create("Choose Directory");
Dialog.addDirectory("Indicate the folder containing the images","");
Dialog.addCheckbox("Check the box if you want to open a specific image to set up threshold: ", false);
Dialog.addMessage("If not checked, the first image present on the folder will be used to set up threshold");
Dialog.show();

print("Get input file names");
inputDir = Dialog.getString();
print("Directory containing the images: " + inputDir);

useRefImg = Dialog.getCheckbox();

imgArray = getFileList(inputDir);
print("Number of images detected: " + imgArray.length);

//Check whether required folder are present, creat them if not.
runMacro(library + "czaSettingCreator.ijm", inputDir);

//
parentDir = File.getParent(inputDir);
settingDir = parentDir+"/CZA_setting/";

// Set up soiDir subfolder
soiDir = parentDir + "/SOI/";
print("Directory where Particule of Interest will be saved: " + soiDir);
soiArray = getFileList(soiDir);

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

// Check whether SOI folder in empty or not, check for which image which segmentation was done
/// Create segmentation_track table to know which channels and images were segmented
Table.create("segmentation_track");
for (channel = 0; channel < nameChannel.length; channel++) {
	Table.set(nameChannel[channel], 0, 0);
}
imgCountDownArray = newArray(nameChannel.length);

if (soiArray.length > 0) {
	for (soi = 0; soi < soiArray.length; soi++) {
		nameSoiDir = soiArray[soi];
		nameSoi = replace(nameSoiDir, ".zip", "");
		print("Check segmentation for: " + nameSoi);
		toBeAnalyzed = runMacro(library+"tracking_overcheck.ijm", inputDir+"||"+soiDir+nameSoiDir);
		toBeAnalyzed = split(toBeAnalyzed, "||");
		imgCountDownArray[soi] = toBeAnalyzed.length;
		print("Number of image to segment: " + imgCountDownArray[soi]);
		
		selectWindow("segmentation_track");
		Table.setColumn(nameSoi, toBeAnalyzed);
	}
} 

/// If no segmentation found, direct ask which channel want to segment
trueArray = newArray(nameChannel.length);
for (t = 0; t < nameChannel.length; t++) trueArray[t] = true;

if (soiArray.length == 0) {
	print("");
	print("Segmentation have not been initiated");
	Dialog.create("Segmentation");
	Dialog.addMessage("Initiation of SOI segmentation");
	Dialog.addMessage("Indicate which channel you want to segment");
	Dialog.addMessage("Choose the channel you want to segment: ");
	Dialog.addCheckboxGroup(nameChannel.length, 1, nameChannel, trueArray);
	Dialog.show();
	defineUseChannel();
} else {
	/// If segmentation found, check in each subfolder (named by image name) in SOI, which channels was segmented
	print("");
	print("Segmentation have been initiated");
	Dialog.create("Segmentation");
	Dialog.addMessage("Segmentation of SOI already initiated: ");
	for (channel = 0; channel < nameChannel.length; channel++) {
		Dialog.addMessage(nameChannel[channel] + ": " + imgCountDownArray[channel] + " out of " + imgArray.length);
	}
	Dialog.addMessage("");
	Dialog.addMessage("Choose the channel you want to segment: ");
	Dialog.addCheckboxGroup(nameChannel.length, 1, nameChannel, trueArray);
	Dialog.show();
	defineUseChannel();
}
	
	
	
	
	for (img = 0; img < segImgArray.length; img++) { /// Dans SOIDir, sous dossier par SOI, dans lesquelles il y'a image.zip.
		nameImg = segImgArray[img];
		if (endsWith(nameImg, "/")) nameImg = replace(nameImg, "/", ""); // Required because file path finish with / or \\
		if (endsWith(nameImg, "\\")) nameImg = replace(nameImg, "\\", "");
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("For image: " + nameImg);
		selectWindow("segmentation_track");
		Table.set("image", img, nameImg);
		subSoiDir = segImgDir + segImgArray[img];
		soiArray = getFileList(subSoiDir);
		print(soiArray.length + " SOI found");
		for (soi = 0; soi < soiArray.length; soi++) {
			nameSOI = soiArray[soi];
			print("nameSOI before replace: " + nameSOI);
			nameSOI = replace(nameSOI, ".zip", "");
			print("nameSOI after replace: " + nameSOI);
			print("Channel: "+nameSOI);
			selectWindow("segmentation_track");
			Table.set(nameSOI, img, true);
		}
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
	}

// Creation of SOI segmentation table in CZA_setting 
runMacro(library+"makeTableIf.ijm", "useChannelforSOI.csv||"+settingDir);
runMacro(library+"openTableIf.ijm", "useChannelforSOI.csv||"+settingDir);
selectWindow("useChannelforSOI.csv");	



// Select/Define channel for SOI segmentation
	runMacro(library+"makeTableIf.ijm", "useChannel||"+soiDir);
	runMacro(library+"openTableIf.ijm", "useChannel||"+soiDir);
	selectWindow("useChannel.csv");
	sizeTable = Table.size();

// Check whether SOI folder in empty or not














//// FUNCTION

function defineUseChannel() {
	// allow to define whether a channel is used for segmentation and create useChannel.csv
		useCount=0;
		notUseCount=0;
		nameChannelUseArray = newArray();
		indexChannelUseArray = newArray();
		nameChannelNotUseArray = newArray();
		indexChannelNotUseArray = newArray();
		Table.create("useChannel.csv");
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