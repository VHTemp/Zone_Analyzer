close("Log");
run("Close All");

Dialog.create("Set directory");
Dialog.addDirectory("Input directory containing the image: ", "");
Dialog.show();
inputDir = Dialog.getString();
print(File.getParent(inputDir));

// Setup output directory in which segmented image will be saved
outputDir = File.getParent(inputDir);
outputDir = outputDir+File.separator+"ProbaMaps"+File.separator;
if(!File.exists(outputDir)) {
	File.makeDirectory(outputDir);
}

// Get Weka model
modelDirPath = File.getParent(inputDir) +File.separator+ "CZA_setting" + File.separator;
filelist = getFileList(modelDirPath);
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
}

if (!WekaModelDetected) exit("No Weka models found...");

Dialog.create("Choose Weka model");
Dialog.addMessage(count + " Weka models were detected");
Dialog.addChoice("Choose a pre-trained Weka models", WekaModelList);
Dialog.show();
modelName = Dialog.getChoice();
modelDirPath = modelDirPath + modelName + File.separator;
modelPath = modelDirPath + modelName + ".model";

//Check directory:
print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
print("Image folder: " + inputDir);
print("Is a directory: " + File.isDirectory(inputDir));

print("");
print("Output data folder: " + outputDir);
print("Is a directory: " + File.isDirectory(outputDir));

print("");
print("Weka model folder: " + modelDirPath);
print("Is a directory: " + File.isDirectory(modelDirPath));
print("");
print("Weka model file: " + modelPath);
print("Is a directory: " + File.isDirectory(modelPath));
print("");
print("Weka model use is: " + modelName);
print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");

// Load setting from weka training folder
print("");
print("Load Weka training setting...");
print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
Table.open(modelDirPath+"trainingSetting.csv");
if (Table.columnExists("classList")) {
	classList = Table.getColumn("classList");
	classList = Array.deleteValue(classList, "");
	print("Class: ");
	Array.print(classList);
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}
if (Table.columnExists("nameChannels")) {
	nameChannels = Table.getColumn("nameChannels");
	nameChannels = Array.deleteValue(nameChannels, "");
	print("Channel: ");
	Array.print(nameChannels);
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}
if (Table.columnExists("colorChannel")) {
	colorChannel = Table.getColumn("colorChannel");
	Array.print(colorChannel);
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}
if (Table.columnExists("useForTraining")) {
	useForTraining = Table.getColumn("useForTraining");
	useForTraining = Array.deleteValue(useForTraining, "");
	Array.print("Channel use for training: ");
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}
if (Table.columnExists("convertToRGB")) {
	convertToRGB = Table.getString("convertToRGB", 0);
	convertToRGB = Array.deleteValue(convertToRGB, "");
	Array.print("Stack of channel images converted to RGB: ");
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
}

if (nameChannels.length > 1) {
	// `merge` is an array used to merge channels if a merge image was used for training
	channels = newArray(7);
	colors = newArray(7);
	merge = newArray("*None*", "*None*", "*None*", "*None*", "*None*", "*None*", "*None*");

	print("Channel previously use for training: ");
	for (use = 0; use < useForTraining.length; use++) {
		if (useForTraining[use] == 1) {
			channels[use] = nameChannels[use];
			merge[use] = nameChannels[use];
			colors[use] = colorChannel[use];
			print(channels[use] + " in " + colors[use]);
		}
	}
}

classToSegment = newArray();

Dialog.create("Class to segment");
for (class = 0; class < classList.length; class++) {
	Dialog.addCheckbox(classList[class]+": ", false);
}
Dialog.show();

classCounter=0;
for (class = 0; class < classList.length; class++) {
	choice = Dialog.getCheckbox();
	print(choice);
	if (choice==1) {
		classToSegment[classCounter] = classList[class];
		classCounter++;
	}
}

// Define thresholding for each class to segment
classToSegmentStr = String.join(classToSegment);

print("Ask to segment the following class: " + classToSegmentStr);
imgFile = getFileList(inputDir);

for (img = 0; img < imgFile.length; img++) {
	print("Progression: " + img + "/" + imgFile.length + "images analyzed");
	setBatchMode("hide");
	open(inputDir + imgFile[img]);
	imgName = imgFile[img];
	output_img = outputDir+imgName+File.separator;
	print("Segmentation of the image: "+ imgName);
	print("Output Image folder: " + output_img);
	
	print("Is a directory: " + File.isDirectory(output_img));
	if (!File.isDirectory(output_img)) {
		File.makeDirectory(output_img);
		print("Create folder...");
	}

	
	if(nameChannels.length > 1) {
		// Merge channels use previously for training.
		run("Split Channels");
		for (channel = 0; channel < nameChannels.length; channel++) {
			if (useForTraining[channel] == 1) {
				selectImage("C"+ channel+1 + "-" + imgName);
				rename(nameChannels[channel]);
				run(colorChannel[channel]);
			} else {
				close("C"+ channel+1 + "-" + imgName);
			}
		}
		run("Merge Channels...", "c1=["+merge[0]+"] c2=["+merge[1]+"] c3=["+merge[2]+"] c4=["+merge[3]+"] c5=["+merge[4]+"] c6=["+merge[5]+"] c7=["+merge[6]+"] create");
		
		if(convertToRGB=="RGB image"){
			tempName = getTitle();
			run("Flatten");
			rename(imgName);
			close(tempName);
		} else {
			rename(imgName);
		}
	}
	
	selectImage(imgName);
	setBatchMode("exit and display");
		// STEP 1: Open TWS GUI (holds the WekaSegmentation instance)
			print("Open Weka...");
			run("Trainable Weka Segmentation");
			wait(2000);  // let GUI fully load
			wekaName = getTitle();

		// STEP 2: Load model into the GUI instance
			call("trainableSegmentation.Weka_Segmentation.loadClassifier", modelPath);

		// STEP3: get Results
			call("trainableSegmentation.Weka_Segmentation.getProbability");
			wait(1000); 
		
		selectImage("Probability maps");
		run("Stack to Images");
	
		for (class = 0; class < classToSegment.length; class++) {
			print("Perform thresholding on " + classToSegment[class]);
			selectImage(classToSegment[class]);
			resetThreshold;
			print("Save probability maps...");
			saveAs("Tiff", output_img + "ProbaMaps_" + imgName + "_" + classToSegment[class] + ".tif");
		}
	run("Close All");
}




//Function
function ArrayIndexOf(array, value) {
	for (i = 0; i < array.length; i++) {
		if (array[i] == value) return i;
}

function ArrayIndexOf(arrayInput, arrayOutput, value) {
	n = 0;
	for (i = 0; i < arrayInput.length; i++) {
		if (arrayInput[i] == value) {
			arrayOutput [n] = i;
			n ++;
		}
}
return arrayOutput;
}