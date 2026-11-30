print("\\Clear");
run("Close All");
close("*");

print("#########################################");
print("Start training Weka segmentation");
print("#########################################");
print("");

Dialog.create("Choose directory...");
Dialog.addDirectory("Input directory containing the image: ", "");
Dialog.show();

inputDir = Dialog.getString();
outputDir = File.getParent(inputDir);
	
// Create or setup output directory for weka model
outputDir = outputDir+File.separator+"CZA_setting"+File.separator;
if(!File.exists(outputDir)) {
	File.makeDirectory(outputDir);
}
	
filelist = getFileList(outputDir);
WekaModelList = newArray();
WekaModelDetected = false;
usePreexisitingWeka = false;
count=0;

for (file = 0; file < lengthOf(filelist); file++) {
	fileName = replace(filelist[file], "/", "");
    if (endsWith(fileName, "_WekaModel")) {
    	WekaModelList[file] = fileName;
    	if(!WekaModelDetected) WekaModelDetected = true;
    	count++;
    }
    WekaModelList[filelist.length] = "None";
}

if (WekaModelDetected) { // In case there is already a _WekaModel pre existing
	Dialog.create("Choose Weka model");
	Dialog.addMessage(count + " Weka models were detected");
	Dialog.addChoice("Choose pre-trained Weka models", WekaModelList, "None");
	Dialog.addMessage("or");
	Dialog.addString("Create a new Weka models - choose a name:", "");
	Dialog.addMessage("Note: if you choose a name, the choice will not be take into account");
	Dialog.show();
	choice = Dialog.getChoice();
	name = Dialog.getString();
	if (name!="") {
		modelName = name + "_WekaModel";
		File.makeDirectory(outputDir + modelName+File.separator);
	} else {
		modelName = choice;
		usePreexisitingWeka = true;
	}
	
} else { // In case there is NOT a _WekaModel pre existing
	Dialog.create("Create Weka model");
	Dialog.addString("Create a new Weka models - choose a name:", "");
	Dialog.show();
	modelName = Dialog.getString() + "_WekaModel";
	File.makeDirectory(outputDir + modelName+File.separator);
}

if (usePreexisitingWeka) {
	if (File.exists(outputDir+"trainingSetting.csv")) {
		waitForUser("You have chosen to use a pre-trained Weka model.\nIf you continue, the new training will replace the previous one.\nIf you are sure you want to continue, click ‘OK’\nOtherwise, click ‘Cancel’ ");
	} else {
		waitForUser("The chosen modelName does not contains trainingSetting file.\nA completely new training will be created with the name you choose.\nIf you are sure you want to continue, click ‘OK’\nOtherwise, click ‘Cancel’ ");
		usePreexisitingWeka = false;
	}
}
	
outputDir = outputDir+modelName+File.separator;
print("Input folder: " + inputDir);
print("Output folder: " + outputDir);
print("Weka Model: " + modelName);
print("Did the model already exist?: ", usePreexisitingWeka);
print("");
	
inputImgList = getFileList(inputDir);
open(inputDir + inputImgList[0]);
nameImg = getTitle();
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
print(inputImgList.length + " images are present in the input folder.");
print("Images are "+imageType+" images and are composed of " + channels + " channels");
	
////////////////////////////////
//If it has been decided to use an existing model.
if(usePreexisitingWeka) {
	print("Upload setting...");
	Table.open(outputDir+"trainingSetting.csv");
		if(bits != 24 && channels > 1) {
			nameChannels = Table.getColumn("nameChannels");
			nameChannels = Array.deleteValue(nameChannels, "");
			useForTraining = Table.getColumn("useForTraining");
			colorChannel = Table.getColumn("colorChannel");
			convertToRGB = Table.getString("convertToRGB", 0);
			classList = Table.getColumn("classList");			
			print("Number of channels in loaded setting: " + nameChannels.length);
			if(channels != nameChannels.length) exit("Loading setting has a different number of channel than the images");
		}
		if (bits != 24 && channels == 1) {
			nameChannels = Table.get("nameChannels", 0);
			colorChannel = Table.get("colorChannel", 0);
			classList = Table.getColumn("classList");
		}
		if( bits == 24) {
			nameChannels = Table.get("nameChannels", 0);
			classList = Table.getColumn("classList");
		}
}

////////////////////////////////
// If it has been decided to use a new model
nameChannels = newArray(channels);
useForTraining = newArray(channels);
colorChannel = newArray(channels);
classList = newArray();
featureList = newArray();
merge = newArray("*None*","*None*","*None*","*None*","*None*","*None*","*None*","*None*");

if (!usePreexisitingWeka) {
	if (bits != 24 && channels > 1) {
		print("Define Weka Setting for non-RGB multichannel images");
		run("Split Channels");
		colors = getList("LUTs");
		
		isChannelTrainingChosen = false;
		while (!isChannelTrainingChosen) {
			countUseForTraining=0;
			
			for (channel = 0; channel < channels; channel++) {
				nameChannel = "C"+channel+1+"-"+nameImg;
				selectImage(nameChannel);
				
				Dialog.createNonBlocking("Choose Channel for training...");
				Dialog.addString("Name Channel: ", "");
				Dialog.addCheckbox("Use for training: ", false);
				Dialog.addChoice("Colors channel: ", colors);
				Dialog.show();
	
				nameChannels[channel] = Dialog.getString();
				useForTraining[channel] = Dialog.getCheckbox();
				colorChannel[channel] = Dialog.getChoice();
				if (useForTraining[channel] == true) countUseForTraining++;
			}
		
			if (countUseForTraining > 1) {
				isChannelTrainingChosen = true;
	 			Dialog.create("Multi-Channel Training");
				Dialog.addMessage("You have selected several channels to train Weka for segmentation.");
				Dialog.addChoice("Do you want to use RGB image for the segmentation (thus convert the merged image to RGB) or keep the stack of channel (keep independant channel)?", newArray("RGB image", "stack image"), "stack image");
				Dialog.addMessage("Segmentation will be more precise with the stack image, but it takes longer to train and segmentation will be slower.");
				Dialog.show();
				convertToRGB = Dialog.getChoice();
			}
			else {
				waitForUser("You forgot to choose a channel for training. Please choose at least one channel that be use to train Weka");
			}
		}
	}
	
	if (bits != 24 && channels == 1) {
		print("Define Weka Setting for single-channel images");
		colors = getList("LUTs");
		Dialog.createNonBlocking("Choose Channel for training...");
		Dialog.addString("Name Channel: ", "");
		Dialog.addChoice("Colors channel: ", colors);
		Dialog.show();
		
		nameChannels= Dialog.getString();
		colorChannel = Dialog.getChoice();
	}
	
	if (bits == 24) {
		print("Define Weka Setting for RGB images");
		
		
		
	}
}

continueTraining = true;
count = 0;
imageUsedTrainingList = newArray();

while (continueTraining) {

for (img = 0; img < inputImgList.length; img++) {
	
	// Open randomly one image from the input folder for the training.
	run("Close All");
	isUsed = false; 
	
	randomImage = floor(random() * inputImgList.length);
	randomImageName = inputDir + inputImgList[randomImage];
		
	for (imageUsed = 0; imageUsed < imageUsedTrainingList.length; imageUsed++) {
		if (imageUsedTrainingList[imageUsed] == randomImageName) {
			isUsed = true;
			break;
		} 
	}

	// If image not yet used, open it for training.
	if (!isUsed) {
		imageUsedTrainingList[img] = inputImgList[randomImage];
		open(inputDir + inputImgList[randomImage]);
		nameImg = getTitle();
		
		// If multichannel image, merge channel with appropriate color according user input
		if (bits != 24 && channels > 1) {
			run("Split Channels");
		
			for (channel = 0; channel < channels; channel++) {
				nameChannel = "C"+channel+1+"-"+nameImg;
				selectImage(nameChannel);
		
				if (useForTraining[channel]) {
					print(colorChannel[channel]);
					run(colorChannel[channel]);
					merge[channel] = nameChannel;
				} else {
					close();
				}
			}
	
			Array.print(merge);
			run("Merge Channels...", "c1=["+merge[0]+"] c2=["+merge[1]+"] c3=["+merge[2]+"] c4=["+merge[3]+"] c5=["+merge[4]+"] c6=["+merge[5]+"] c7=["+merge[6]+"] create");
	
			if(convertToRGB=="RGB image"){
				tempName = getTitle();
				run("Flatten");
				nameImg = getTitle();
				close(tempName);
			} else {
				nameImg = getTitle();
			}
			selectImage(nameImg);
		}
		
		// If RGB image or single-channel image, nothing additional to do.
		if (bits == 24 || channels == 1) {
			selectImage(nameImg);
		}
	
	run("Trainable Weka Segmentation");
	wait(1000);
	selectImage("Trainable Weka Segmentation v4.0.0");
	setTool("freeline");
	print("Training number: " + count);
	
	if ((count > 0 && File.exists(outputDir + modelName + ".arff")) || (count == 0 && usePreexisitingWeka)) {
		print("Loading previous setting...");
		print("Loading class...");
		
		// Problem windows appear "Invalid name for Class"
		for (class = 0; class < 2; class++) {
			print(class + ": " + classList[class]);
	 		call("trainableSegmentation.Weka_Segmentation.changeClassName", class, classList[class]);
	 	}
	 	
	 	for (class = 2; class < classList.length; class++) {
	 		print(class + ": " + classList[class]);
	 		call("trainableSegmentation.Weka_Segmentation.createNewClass", classList[class]);
	 	}
	 	// End problem windows appear "Invalid name for Class"
	 	
	 	print("Loading data...");
		call("trainableSegmentation.Weka_Segmentation.loadData", outputDir+modelName+".arff");
		call("trainableSegmentation.Weka_Segmentation.trainClassifier");
	} else {
		print("No previous setting found");
		addNewClass = true;
		
		Dialog.create("Choose class");
		Dialog.addString("Name of the class of interest: ", "");
		Dialog.addString("Background class name: ", "Background");
		Dialog.addCheckbox("Define another class: ", true);
		Dialog.show();
		
		classNumber = 2;
		classList[0] = Dialog.getString();
		classList[1] = Dialog.getString();
		addNewClass = Dialog.getCheckbox();

		while (addNewClass) {
			Dialog.create("Choose class");
			Dialog.addString("Class name "+ classNumber+1 +": ", "");
			Dialog.addMessage("PS: You need to define at least two class: class of interest + Background");
			Dialog.addMessage("You can add more than two class, it can improve the detection of specific signal");
			Dialog.addCheckbox("Define another class: ", true);
			Dialog.show();
			
			newClass = Dialog.getString();
			addNewClass = Dialog.getCheckbox();
			if (newClass != "") {
				classList[classNumber] = newClass;
				classNumber = classNumber+1;
			}	
		}
	
	 	for (class = 0; class < 2; class++) {
	 		call("trainableSegmentation.Weka_Segmentation.changeClassName", class, classList[class]);
	 	}
	 
	 	for (class = 2; class < classList.length; class++) {
	 		call("trainableSegmentation.Weka_Segmentation.createNewClass", classList[class]);
	 	}
	}
	
	//Save Setting chosen
	if(count==0) {
		if (bits != 24 && channels > 1) {
			Table.create("Training Setting"); // Probleme of the code, if user change setting not added in table.
	 		Table.setColumn("nameChannels", nameChannels);
	 		Table.setColumn("useForTraining", useForTraining);
	 		Table.setColumn("colorChannel", colorChannel);
	 		Table.set("convertToRGB", 0, convertToRGB);
	 		Table.setColumn("classList", classList);
	 		Table.update;
	 		Table.save(outputDir+"trainingSetting.csv");
		}
		
		if (bits != 24 && channels > 1) {
			Table.create("Training Setting");
			Table.set("nameChannels", 0, nameChannels);
			Table.set("colorChannel", 0, colorChannel);
			Table.setColumn("classList", classList);
	 		Table.update;
	 		Table.save(outputDir+"trainingSetting.csv");
		}
		
		if (bits == 24) {
			Table.create("Training Setting");
			Table.set("nameChannels", 0, "RBG");
			Table.setColumn("classList", classList);
			Table.update;
			Table.save(outputDir+"trainingSetting.csv");
		}
	}
	
	//Start training.
	Dialog.createNonBlocking("Traine Weka");
	if (count == 0) {
		Dialog.addMessage("This is the first image you use for training.\n Go first to setting to set up training features");
		Dialog.addMessage("Choose them carefully—you won't be able to change them after the first image.");
		Dialog.addMessage("Then do the training, and click to OK");
	} else {
		Dialog.addMessage("Image n°: " + count+1);
		Dialog.addMessage("You can no longer modify the training features");
	}
	Dialog.addCheckbox("Continue the training with next image", true);
	Dialog.show();
	continueTraining = Dialog.getCheckbox();
	
	call("trainableSegmentation.Weka_Segmentation.saveData", outputDir+modelName+".arff");
	checkSave (outputDir, modelName+".arff");
	
	if (!continueTraining) {
		call("trainableSegmentation.Weka_Segmentation.saveClassifier", outputDir+modelName+".model");
		checkSave (outputDir, modelName+".model");
		break;
	}
	count++;
	}
	}
}

run("Close All");

function checkSave (directory, file) {
	path = directory +  File.separator + file;
	if(File.isDirectory(path)) {
		waitForUser("Problem while saving: File " +file+ " cannot be found. Please save it manually in the graphical interface before continuing.");
	}	
}
