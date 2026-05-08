macro "czaSettingCreator" {
	selectWindow("pathTable");
	inputDir = Table.getString("inputDir", 0);
	parentDir = Table.getString("parentDir", 0);
	settingDir = Table.getString("settingDir", 0);
	
	imgList = getFileList(inputDir);
	fileList = getFileList(parentDir);
	isSettingDir = false;
	
	print("Look for Custome Zone Analyzer Setting...");
	for (file = 0; file < fileList.length; file++) {
		if (File.exists(settingDir)) {
			print("Setting found...");
			isSettingDir = true;
			break;		
		}
	}
	
	if (!isSettingDir) {
		print("Setting not found...");
		print("Create Custome Zone Analyzer folder...");
		File.makeDirectory(settingDir);
		open(inputDir+imgList[0]);
		
		title = getTitle();
		getDimensions(width, height, channels, slices, frames);
		run("Split Channels");
		
		nameChannel = newArray(channels);
		colorChannel = newArray(channels);
		positionChannel = newArray(channels);
		sigmaChannel = newArray(channels);
		ftSbBgChannel = newArray(channels);
		minBrightnessArray = newArray(channels);
		maxBrightnessArray = newArray(channels);
		ftRmBg = newArray("Light background", "Create background", "Sliding paraboloid", "Disable smoothing");	
		LUTs = getList("LUTs");
		
		for (channel = 0; channel < channels; channel++) {
			selectImage("C" +channel+1+ "-"+title);
			run("Brightness/Contrast...");
			Dialog.createNonBlocking("Info channel " + channel+1 + ":");
			Dialog.addString("Name of the channel: ", "");
			Dialog.addChoice("Color of the channel: ", LUTs);
			Dialog.addSlider("Position in the stack: ", 1, channels, "", 1);
			Dialog.addMessage("");
			Dialog.addMessage("Then... Choose the min and max of brightness in the 'Brightness/Contrast' windows");
			Dialog.addMessage("Don't click on 'Apply'");
			Dialog.addMessage("");
			Dialog.addMessage("You can use Subtract Background if you want to make your image cleaner");
			Dialog.addMessage("Subtract Background is present in Image->Subtract Background...");
			Dialog.addMessage("Thus enter the number you choose if you use it (Otherwise leave it at it is.");
			Dialog.addNumber("Rolling ball radius: ", 0);
			Dialog.addCheckboxGroup(5, 1, ftRmBg, ftRmBg);
			Dialog.addMessage("");
			Dialog.show();
			
			nameChannel[channel] = Dialog.getString();
			colorChannel[channel] = Dialog.getChoice();
			positionChannel[channel] = Dialog.getNumber();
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
	
			Table.create("CZA_setting");
			Table.setColumn("nameChannel", nameChannel);
			Table.setColumn("colorChannel", colorChannel);
			Table.setColumn("positionChannel", positionChannel);
			Table.setColumn("sigmaChannel", sigmaChannel);
			Table.setColumn("ftSbBgChannel", ftSbBgChannel);
			Table.update;
			Table.save(settingDir+"/genSetting.csv");
	}
	close(title);
	close("genSetting.csv");
}
