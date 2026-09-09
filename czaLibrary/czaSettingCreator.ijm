// This code is used within the Custome Zone Analyser plugin
// The goal is to create the general settings that will be used throughout the plugin.
print("#########################################");
print("Create setting for CZA");
print("#########################################");
selectWindow("Log");
setLocation(0, 0);

inputDir = getArgument();
parentDir = File.getParent(inputDir);
settingDir = parentDir+"/CZA_setting";

imgList = getFileList(inputDir);
fileList = getFileList(parentDir);
isSettingDir = false;

print("Look for Custome Zone Analyzer Setting...");
print("Setting should be in: " + settingDir);

if (File.exists(settingDir)) {
	print("Setting found...");
} else {
	print("Setting not found...");
	print("Create Custome Zone Analyzer folder...");
	open(inputDir+"/"+imgList[0]);
	selectImage(imgList[0]);
	setLocation(0.25*screenWidth(), 0.25*screenHeight());
	
	title = getTitle();
	bits = bitDepth();
	if (bits == 8) {
		imageType = "8-bits";
	} else if (bits == 16) {
		imageType = "16-bits";
	} else if (bits == 32) {
		imageType = "32-bits";
	} else if (bits == 24) {
		imageType = "RGB";
	}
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
	if (bits != 24) {
		LUTs = getList("LUTs");
		
		if (channels > 1) {
			print("Define setting for non-RGB multichannel images");
			run("Split Channels");
		}
		
		if (channels > 1) print("Define setting for non-RGB single-channel images");
		
		for (channel = 0; channel < channels; channel++) {
			selectImage("C" +channel+1+ "-"+title);
			setLocation(0.25*screenWidth(), 0.25*screenHeight());
			positionChannel[channel] = channel;
			
			run("Brightness/Contrast...");
			selectWindow("B&C");
			setLocation(0.55*screenWidth(), 0.30*screenHeight());
			
			Dialog.createNonBlocking("Info channel " + channel+1 + ":");
			Dialog.setLocation(0.65*screenWidth(), 0.15*screenHeight());
			Dialog.addMessage("In this window, specify the name, color, and position in the stack for channel X.");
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
		Table.save(settingDir+"/genSetting.csv");
	}
	
	if (bits == 24) {
		print("Define setting for RGB images");
		Table.create("CZA_setting");
		Table.set("nameChannel", 0, "RGB");
		Table.update;
		File.makeDirectory(settingDir);
		Table.save(settingDir+"/genSetting.csv");
	}
	
	close(title);
	close("genSetting.csv");
	
	File.makeDirectory(parentDir+"/ZOI/");
	File.makeDirectory(parentDir+"/POI/");
	File.makeDirectory(parentDir+"/Quantification/");
}

