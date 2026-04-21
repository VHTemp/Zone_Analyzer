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
	waitForUser("You have chosen to use a pre-trained Weka model.\nIf you continue, the new training will replace the previous one.\nIf you are sure you want to continue, click ‘OK’\nOtherwise, click ‘Cancel’ ");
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
getDimensions(width, height, channels, slices, frames);
print(inputImgList.length + " images are present in the input folder.");
print("Images are composed of " + channels + " channels");
	
////////////////////////////////
//If it has been decided to use an existing model.
if(usePreexisitingWeka) {
	print("Upload setting...");
	Table.open(outputDir+"trainingSetting.csv");
	nameChannels = Table.getColumn("nameChannels");
	nameChannels = Array.deleteValue(nameChannels, "");
	useForTraining = Table.getColumn("useForTraining");
	colorChannel = Table.getColumn("colorChannel");
	convertToRGB = Table.getString("convertToRGB", 0);
	classList = Table.getColumn("classList");
	featureList = Table.getColumn("featureList");
	MembraneThickness = Table.getString("MembraneThickness", 0);
	MembranePatchSize = Table.getString("MembranePatchSize", 0);
	MinimumSigma = Table.getString("MinimumSigma", 0);
	MaximumSigma = Table.getString("MaximumSigma", 0);
			
	print("Number of channels in loaded setting: " + nameChannels.length);
	if(channels != nameChannels.length) exit("Loading setting has a different number of channel than the images");
}

////////////////////////////////
// If it has been decided to use a new model
if (!usePreexisitingWeka) {
	run("Split Channels");
	colors = getList("LUTs");
	nameChannels = newArray(channels);
	useForTraining = newArray(channels);
	colorChannel = newArray(channels);
	classList = newArray();
	featureList = newArray();
	trainingFeatures = newArray("Glaussian blur", "Hessian", "Membrane projection", "Mean", "Maximum", "Anisotropic diffusion", "Lips chitz", "Gabor", "Entropy", "Sobel Filter", "Difference of gaussians", "Variance", "Minimum", "Median", "Bilateral", "Kuwahara","Neighbors");

	for (channel = 0; channel < channels; channel++) {
		nameChannel = "C"+channel+1+"-"+nameImg;
		selectImage(nameChannel);
		wait(60);
	
		Dialog.createNonBlocking("Choose Channel for training...");
		Dialog.addString("Name Channel: ", "");
		Dialog.addCheckbox("Use for training: ", false);
		Dialog.addChoice("Colors channel: ", colors);
		Dialog.show();
	
		nameChannels[channel] = Dialog.getString();
		useForTraining[channel] = Dialog.getCheckbox();
		colorChannel[channel] = Dialog.getChoice();
	}
	if (channels > 1) {
	 	Dialog.create("Multi-Channel Training");
		Dialog.addMessage("You have selected several images for training and segmentation using Weka.");
		Dialog.addChoice("Do you want to convert the merged image to RGB or train with the stack image?", newArray("RGB image", "stack image"), "stack image");
		Dialog.addMessage("Segmentation will be more precise with the stack image, but it takes longer to train and segmentation will be slower.");
		Dialog.show();
		convertToRGB = Dialog.getChoice();
	}
}

continueTraining = true;
count = 0;
imageUsedTrainingList = newArray();

while (continueTraining) {

for (img = 0; img < inputImgList.length; img++) {
	run("Close All");
	merge = newArray("*None*", "*None*", "*None*", "*None*", "*None*", "*None*", "*None*");
	isUsed = false; 
	
	randomImage = floor(random() * inputImgList.length);
	randomImageName = inputDir + inputImgList[randomImage];
		
	for (imageUsed = 0; imageUsed < imageUsedTrainingList.length; imageUsed++) {
		if (imageUsedTrainingList[imageUsed] == randomImageName) {
			isUsed = true;
			break;
		} 
	}

	if (!isUsed) {
		open(inputDir + inputImgList[randomImage]);
		nameImg = getTitle();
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
	
	rename(nameImg);	
	run("Duplicate...", "title=temp_image duplicate");
	run("RGB Stack");
		
	selectImage(nameImg);
	if(convertToRGB=="RGB image"){
	tempName = getTitle();
	run("Flatten");
	rename(nameImg);
	close(tempName);
	}
	
	run("Tile");
	selectImage(nameImg);
	
	
	run("Trainable Weka Segmentation");
	wait(1000);
	selectImage("Trainable Weka Segmentation v4.0.0");
	setTool("freehand");
	print("Training number: " + count);
	
	if ( (count > 0 && File.exists(outputDir + modelName + ".arff")) || (count == 0 && usePreviousSetting)) {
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
		Dialog.addString("Intermediate class name: ", "Intermediate");
		Dialog.addString("Background class name: ", "Background");
		Dialog.addMessage("PS: You need to define at least two class: class of interest + Background");
		Dialog.addMessage("You can add more than two class, it can improve the detection of specific signal");
		Dialog.addCheckbox("Define another class: ", true);
		Dialog.show();
		
		classList[0] = Dialog.getString();
		classList[1] = Dialog.getString();
		classList[2] = Dialog.getString();
		addNewClass = Dialog.getCheckbox();

		classNumber = 2;
		while (addNewClass) {
			classNumber++;
			Dialog.create("Choose class");
			Dialog.addString("Class name "+ classNumber+1 +": ", "");
			Dialog.addMessage("PS: You need to define at least two class: class of interest + Background");
			Dialog.addMessage("You can add more than two class, it can improve the detection of specific signal");
			Dialog.addCheckbox("Define another class: ", true);
			Dialog.show();
			if(Dialog.getString() != "") classList[classNumber] = Dialog.getString();
			addNewClass = Dialog.getCheckbox();	
		}
	
	 for (class = 0; class < 2; class++) {
	 	call("trainableSegmentation.Weka_Segmentation.changeClassName", class, classList[class]);
	 }
	 
	 for (class = 2; class < classList.length; class++) {
	 		call("trainableSegmentation.Weka_Segmentation.createNewClass", classList[class]);
	 }
	 
	 addNewFeature = true;
	 featureNumber = 0;
	 
	 while (addNewFeature) {
	 	Dialog.create("Choose feature");
	 	Dialog.addChoice("Training feature "+ featureNumber+1 +": ", trainingFeatures);
	 	Dialog.addCheckbox("Define another feature: ", true);
	 	Dialog.show();
	 	
	 	featureList[featureNumber] = Dialog.getChoice();
		addNewFeature = Dialog.getCheckbox();
		featureNumber++;
	 }
	 
	 setFeature();
	 
	 Dialog.create("Choose feature");
	 Dialog.addNumber("Membrane Thickness", 1);
	 Dialog.addNumber("Membrane Patch Size", 19);
	 Dialog.addNumber("Minimum Sigma", 1);
	 Dialog.addNumber("Maximum Sigma", 16);
	 Dialog.show();
	 
	 MembraneThickness = Dialog.getNumber();
	 MembranePatchSize = Dialog.getNumber();
	 MinimumSigma = Dialog.getNumber();
	 MaximumSigma = Dialog.getNumber();
	 
	 Table.create("Training Setting"); // Probleme of the code, if user change setting not added in table.
	 Table.setColumn("nameChannels", nameChannels);
	 Table.setColumn("useForTraining", useForTraining);
	 Table.setColumn("colorChannel", colorChannel);
	 Table.set("convertToRGB", 0, convertToRGB);
	 Table.setColumn("classList", classList);
	 Table.setColumn("featureList", featureList);
	 Table.set("MembraneThickness", 0, MembraneThickness);
	 Table.set("MembranePatchSize", 0, MembranePatchSize);
	 Table.set("MinimumSigma", 0, MinimumSigma);
	 Table.set("MaximumSigma", 0, MaximumSigma);
	 Table.update;
	 Table.save(outputDir+"trainingSetting.csv");
	}
	
	Dialog.createNonBlocking("Traine Weka");
	Dialog.addMessage("If this is the first image you use for training\n go first to setting to set up name of Labels \n and training features");
	Dialog.addMessage("Then do the training, and click to OK");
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


function setFeature() {

	featureString = String.join(featureList);
	 if(featureString.contains("Glaussian blur")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Gaussian_blur=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Gaussian_blur=false");
	 }
	 
	 if(featureString.contains("Hessian")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Hessian=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Hessian=false");
	 }
	 
	 if(featureString.contains("Membrane projection")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Membrane_projections=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Membrane_projections=false");
	 }
	 
	 if(featureString.contains("Mean")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Mean=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Mean=false");
	 }
	 
	 if(featureString.contains("Maximum")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Maximum=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Maximum=false");
	 }
	 
	 if(featureString.contains("Anisotropic diffusion")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Anisotropic_diffusion=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Anisotropic_diffusion=false");
	 }
	 
	 if(featureString.contains("Lips chitz")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Lipschitz=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Lipschitz=false");
	 }
	 
	 if(featureString.contains("Gabor")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Gabor=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Gabor=false");
	 }
	 
	 if(featureString.contains("Entropy")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Entropy=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Entropy=false");
	 }
	 
	 if(featureString.contains("Sobel Filter")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Sobel_filter=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Sobel_filter=false");
	 }
	 
	 if(featureString.contains("Difference of gaussians")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Difference_of_gaussians=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Difference_of_gaussians=false");
	 }
	 
	 if(featureString.contains("Variance")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Variance=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Variance=false");
	 }
	 
	 if(featureString.contains("Minimum")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Minimum=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Minimum=false");
	 }
	 
	 if(featureString.contains("Median")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Median=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Median=false");
	 }
	 
	 if(featureString.contains("Kuwahara")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Kuwahara=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Kuwahara=false");
	 }
	 
	 if(featureString.contains("Neighbors")) {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Neighbors=true");
	 } else {
	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Neighbors=false");
	 }
}

function checkSave (directory, file) {
	path = directory + file;
	if(File.isDirectory(path)) {
		waitForUser("Problem while saving: File " +file+ " cannot be found. Please save it manually in the graphical interface before continuing.");
	}	
}
