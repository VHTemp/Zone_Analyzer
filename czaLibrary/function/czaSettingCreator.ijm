// This code is used within the Custome Zone Analyser plugin
// The goal is to create the general settings that will be used throughout the plugin.
print("#########################################");
print("Create setting for CZA");
print("#########################################");
library = getDirectory("macros") + "czaLibrary/function/";
setLocation_Log();
setLocation_BCThreshold();

inputDir = getArgument();
parentDir = File.getParent(inputDir);
runMacro(library+"makeMutlipleDirectoryIf.ijm","CZA_setting,SOI,ZOI,Quantification||"+parentDir);
settingDir = = parentDir+"/CZA_setting/";
runMacro(library+"makeMutlipleDirectoryIf.ijm","SOI,ZOI,Quantification||"+settingDir);

imgArray = getFileList(inputDir);
genSettingTable = settingDir+"genSetting.csv";

print("Look for Custome Zone Analyzer Setting...");
print("Setting should be in: " + settingDir);

if (File.exists(genSettingTable)) {
	print("Setting found...");
} else {
	print("Setting not found...");
	print("Create Custome Zone Analyzer folder...");
	open(inputDir+"/"+imgArray[0]);
	selectImage(imgArray[0]);
	setLocation_img();
	
	imgTitle = getTitle();
	
	getDimensions(width, height, channels, slices, frames);
	nameChannel = newArray(channels);
	colorChannel = newArray(channels);
	positionChannel = newArray(channels);
	sigmaChannel = newArray(channels);
	ftSbBgChannel = newArray(channels);
	minBrightnessArray = newArray(channels);
	maxBrightnessArray = newArray(channels);
	ftRmBg = newArray("Light background", "Create background", "Sliding paraboloid", "Disable smoothing");	
	
	// Define general setting according type of image (RGB, single channel, multiple channel)
	if (bitDepth() != 24) {
		LUTs = getList("LUTs");
		
		if (channels > 1) {
			print("Define setting for non-RGB multichannel images");
			run("Split Channels");
			setLocation_multipleImg();
		}
		
		if (channels > 1) print("Define setting for non-RGB single-channel images");
		
		for (channel = 0; channel < channels; channel++) {
			selectImage("C" +channel+1+ "-"+imgTitle);
			setLocation_img();
			positionChannel[channel] = channel;
			
			setLocation_BCThreshold();
			
			Dialog.createNonBlocking("Info channel " + channel+1 + ":");
			setLocation_Dialog();
			Dialog.addMessage("In this window, specify the name and color in the stack for channel " + channel+1);
			Dialog.addMessage("Next, adjust the image's brightness and contrast.");
			Dialog.addMessage("The brightness adjustment made here is intended to make the heart more visible\nso that the different zone of interest (ZOI) can be better defined.");
			Dialog.addMessage("It will not be taken into account for the analysis of the signal of interest (SOI).");
			Dialog.addMessage("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
			Dialog.addString("Name of the channel: ", "");
			Dialog.addChoice("Color of the channel: ", LUTs);
			Dialog.addMessage("");
			Dialog.addMessage("Then... Choose the min and max of brightness in the 'Brightness/Contrast' windows");
			Dialog.addMessage("Don't click on 'Apply'");
			Dialog.addMessage("");
			Dialog.addMessage("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
			Dialog.addMessage("You can use Subtract Background if you want to make your image cleaner");
			Dialog.addMessage("Subtract Background is present in Image->Subtract Background...");
			Dialog.addMessage("Thus enter the number you choose if you use it (Otherwise leave it at it is.");
			Dialog.addMessage("____________________");
			Dialog.addNumber("Rolling ball radius: ", 0);
			Dialog.setInsets(0, 15, 0);
			Dialog.addCheckboxGroup(4, 1, ftRmBg, ftRmBg);
			Dialog.addMessage("____________________");
			Dialog.addMessage("");
			Dialog.show();
		
			nameChannel[channel] = Dialog.getString();
			colorChannel[channel] = Dialog.getChoice();
			sigmaChannel[channel] = Dialog.getNumber();
			
			i=0;
			chosenFeature = newArray();
			if (Dialog.getCheckbox()) {
				chosenFeature[i] = "light ";
				i++;
			}	

			if (Dialog.getCheckbox()) {
				chosenFeature[i] = "create ";
				i++;
			}

			if (Dialog.getCheckbox()) {
				chosenFeature[i] = "sliding ";
				i++;
			}

			if (Dialog.getCheckbox()) {
				chosenFeature[i] = "disable ";
				i++;
			}

			if (i == 0) {
				chosenFeature[i] = "None ";
			}
		
			chosenFeature = String.join(chosenFeature, " ");
			ftSbBgChannel[channel] = chosenFeature;
		
			getMinAndMax(minBrightness, maxBrightness);
			minBrightnessArray[channel] = minBrightness;
			maxBrightnessArray[channel] = maxBrightness;
		}
		
		File.makeDirectory(settingDir);
		Table.create("CZA_setting");
		Table.setColumn("nameChannel", nameChannel);
		Table.setColumn("colorChannel", colorChannel);
		Table.setColumn("positionChannel", positionChannel);
		Table.setColumn("sigmaChannel", sigmaChannel);
		Table.setColumn("ftSbBgChannel", ftSbBgChannel);
		Table.update;
		Table.save(settingDir+"genSetting.csv");
	}
	
	if (bitDepth() == 24) {
		print("Define setting for RGB images");
		Table.create("CZA_setting");
		Table.set("nameChannel", 0, "RGB");
		Table.update;
		File.makeDirectory(settingDir);
		Table.save(settingDir+"genSetting.csv");
	}
	
	close(imgTitle);
	close("genSetting.csv");
}



// Function
//// FUNCTION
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
	setLocation(0.55*screenWidth(), 0.30*screenHeight());		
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