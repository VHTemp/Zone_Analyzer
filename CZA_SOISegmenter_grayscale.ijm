// Segmentation of Grays scale image

// Initialization
/// Install library
library = getDirectory("macros") + "czaLibrary/function/";
runMacro(library+"closeAllWindows.ijm");
run("Set Measurements...", "  redirect=None decimal=0");
setOption("BlackBackground", true);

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
Dialog.addCheckbox("Start with the testing mode: ", true);
Dialog.addMessage("The testing mode is to fine-tune segmentation setting on different images without saving SOI");
Dialog.show();

print("Get input file names");
inputDir = Dialog.getString();
print("Directory containing the images: " + inputDir);

useRefImg = Dialog.getCheckbox();
doSetupSection = Dialog.getCheckbox();

imgArray = getFileList(inputDir);
print("Number of images detected: " + imgArray.length);

parentDir = File.getParent(inputDir);
fileArray = getFileList(parentDir);
 // List of files in the parent directory
settingDir = parentDir+"/CZA_setting/";
segImgDir = parentDir + "/SOI/";

runMacro(library + "czaSettingCreator.ijm", inputDir);

// Load general setting
open(settingDir+"/genSetting.csv");
print("");
print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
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
/// Creation of segmentation_track table. One column per nameChannel. Each line per image
Table.create("segmentation_track");
Table.set("image", 0, 0);
for (channel = 0; channel < nameChannel.length; channel++) {
	Table.set(nameChannel[channel], 0, 0);
}
Table.update();

segImgArray = getFileList(segImgDir);
trueArray = newArray(nameChannel.length);
for (t = 0; t < nameChannel.length; t++) trueArray[t] = true;

if (segImgArray.length == 0) {
	print("");
	print("Segmentation have not been initiated");
	Dialog.create("Segmentation");
	Dialog.addMessage("Initiation of SOI segmentation");
	Dialog.addMessage("Indicate which channel you want to segment");
	Dialog.addMessage("Choose the channel you want to segment: ");
	Dialog.addCheckboxGroup(nameChannel.length, 1, nameChannel, trueArray);
	Dialog.show();
	defineUseChannel("manualThresholdingSoi");
	
} else {
	print("");
	print("Segmentation have been initiated");
	for (img = 0; img < segImgArray.length; img++) { /// Dans SOIDir, sous dossier par image, dans lesquelles il y'a soi.zip. PB additional for loop doit etre ajouté pour rentrer dans sous dossier + besoin d'enlever de .zip pour avoir le nom du canal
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
	selectWindow("segmentation_track");
	Table.update();
	
	countArray = newArray(nameChannel.length);
	for(channel = 0; channel < nameChannel.length; channel++) {
		array = Table.getColumn(nameChannel[channel]);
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
	
	Dialog.create("Segmentation");
	Dialog.addMessage("Segmentation of SOI already initiated: ");
	for (channel = 0; channel < nameChannel.length; channel++) {
		Dialog.addMessage(nameChannel[channel] + ": " + countArray[channel] + " out of " + imgArray.length);
	}
	Dialog.addMessage("");
	Dialog.addMessage("Choose the channel you want to segment: ");
	Dialog.addCheckboxGroup(nameChannel.length, 1, nameChannel, trueArray);
	Dialog.show();
	defineUseChannel(manualThresholdingSoi);
}

// Select/Define channel for SOI segmentation
runMacro(library+"makeTableIf.ijm", "manualThresholdingSoi.csv||"+ settingDir);
runMacro(library+"openTableIf.ijm", "manualThresholdingSoi.csv||"+ settingDir);
selectWindow("manualThresholdingSoi.csv");

// Ask user to enter setting and test one several images

countTraining = 0;
imgUseForTraining = newArray();

blurSigmaArray = createArray(nameChannelUseArray.length, 0);
subtBackgroundArray = createArray(nameChannelUseArray.length, 0);
minThresholdArray = createArray(nameChannelUseArray.length, 0);
maxThresholdArray = createArray(nameChannelUseArray.length, 0);
watersheldFillHoleArray = createArray(nameChannelUseArray.length, "None");
keepGoingArray = createArray(nameChannelUseArray.length, true);


setBatchMode(true);
while(doSetupSection) {
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
	print("Total number of attempts: " + countTraining);
	
	if (countTraining==0 && useRefImg) {
		imgName = File.openDialog("Select image to set up threshold: ");
		imgUseForTraining[countTraining] = imgName;
	} else {
		isUsed = true;
		while (isUsed) {
			isUsed = false;
			imgIndex = Math.floor(random*imgArray.length);
			imgName = imgArray[imgIndex];
			for (i = 0; i < imgUseForTraining.length; i++) {
				if (imgName == imgUseForTraining[i]) {
					isUsed = true;
					break;
				}
			}
		}
		imgUseForTraining[countTraining] = imgName;
	}
	
	print("Open the image: " + imgName);
	open(inputDir+imgName);
	
	if (nameChannel.length > 1) {
		run("Split Channels");
		for (channel = 0; channel < nameChannel.length; channel++) {
			selectImage("C"+ channel+1 +"-"+imgName);
			rename(nameChannel[channel]);
		}
	}	
	
	for (channel = 0; channel < nameChannelUseArray.length; channel++) {
		markerName = nameChannelUseArray[channel];
		print("Fine-tune setting for channel: " + markerName);
		
		if (keepGoingArray[channel]) {
			isFirstRound = true;
			while (true) {
				selectImage(markerName);
				duplicateIf(markerName, markerName+"_test");
				setLocation_multipleImg();
				selectImage(markerName+"_test");
				
				if (countTraining > 0 || !isFirstRound) {
					close("Mask");
					selectImage(markerName+"_test");
					run("Duplicate...");
					makeMask(subtBackgroundArray[channel], blurSigmaArray[channel], minThresholdArray[channel], maxThresholdArray[channel],watersheldFillHoleArray[channel]);
					selectImage(markerName+"_test");
					setLocation(0.20*screenWidth(), 0*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
					setBatchMode("show");
					selectImage("Mask");
					setLocation(0.20*screenWidth(), 0.50*screenHeight(), 0.35*screenWidth(), 0.45*screenHeight());
					setBatchMode("show");
				} else {
					selectImage(markerName+"_test");
					setLocation_img();
					setBatchMode("show");
				}
				
				setLocation_Threshold();
				setAutoThreshold("Default dark");
				Dialog.createNonBlocking("Enter setting for " + markerName);
				setLocation_Dialog();
				Dialog.addMessage("Training: ");
				Dialog.addMessage("The aim of the first step is to segment several images using different setting");
				Dialog.addMessage("This is for training : SOI is not save");
				Dialog.addMessage("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
				Dialog.addMessage("Define manual thresholding setting for : " + markerName);
				Dialog.addMessage("");
				Dialog.addMessage("Substract background: open it in Press>Filters>Gaussian");
				Dialog.addNumber("Substract background: ", subtBackgroundArray[channel]);
				Dialog.addMessage("Blur or remove blackground");
				Dialog.addMessage("Gaussian blur: open it in Press>Filters>Gaussian");
				Dialog.addNumber("Sigma (blur): ", blurSigmaArray[channel]);
				Dialog.addMessage("Note: substract background performed before blurring");
				Dialog.addMessage("");
				Dialog.addMessage("In Threshold window: define min and max but do not click on apply");
				Dialog.addMessage("");
				Dialog.addChoice("For mask creation, do you want to fill hole and perform watersheld", newArray("None", "Watersheld", "Fill hole", "Watersheld and then fill hole", "Fill hole and then watersheld"));
				Dialog.addMessage("");
				Dialog.addMessage("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
				Dialog.addMessage("");
				Dialog.addChoice("What do you want to do?", newArray("Try segmentation", "Save and open the next image/channel", "Save, stop fine-tuning and open next", "Exit and Start true segmentation"));
				Dialog.show();
				
				getThreshold(maxThresholdArray[channel], minThresholdArray[channel]);
				subtBackgroundArray[channel] = Dialog.getNumber();
				blurSigmaArray[channel] = Dialog.getNumber();
				watersheldFillHoleArray[channel] = Dialog.getChoice();
				choice = Dialog.getChoice();
				
				if(choice=="Save, stop fine-tuning and open next") {
					keepGoingArray[channel]=false;
					break;
				} else if (choice=="Save and open the next image/channel") {
					break;
				} else if (choice=="Exit and Start true segmentation"){
					print("Exit testing mode");
					doSetupSection = false;
				} else {
					print("Test segmentation");
					isFirstRound = false;
				}
			}
		}
	}
	countTraining++;
}


//// FUNCTION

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
		Table.create(nameTable);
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

function makeMask(subtBackground, blurSigma, minThreshold, maxThreshold, watersheldFillHole) { 
	// function description
	if (subtBackground>0) {
		run("Subtract Background...", "rolling="+subtBackground);
	}
	
	if(blurSigma>0) {
		run("Gaussian Blur...", "sigma="+blurSigma);
	}
	
	setThreshold(minThreshold, maxThreshold);
	setOption("BlackBackground", true);
	run("Convert to Mask");

	if (watersheldFillHole=="Watersheld"){
		run("Watershed");	
	} else if(watersheldFillHole=="Fill hole") {
		run("Fill Holes");
	} else if (watersheldFillHole=="Watersheld and then fill hole") {
		run("Watershed");
		run("Fill Holes");		
	} else if (watersheldFillHole=="Fill hole and then watersheld") {
		run("Fill Holes");
		run("Watershed");		
	}
	rename("Mask");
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