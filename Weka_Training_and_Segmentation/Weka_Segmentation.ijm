close("Log");
run("Close All");

Dialog.create("Set directory");
Dialog.addDirectory("Input directory containing the image: ", "");
Dialog.show();
inputDir = Dialog.getString();
print(File.getParent(inputDir));

// Setup output directory in which segmented image will be saved
outputDir = File.getParent(inputDir);
outputDir = outputDir+File.separator+"analysis"+File.separator;
if(!File.exists(outputDir)) {
	File.makeDirectory(outputDir);
}

// Get Weka model
modelDirPath = File.getParent(inputDir) +File.separator+ "CZA_setting" + File.separator;
filelist = getFileList(modelDirPath);
Array.print(filelist);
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
Table.open(modelDirPath+"trainingSetting.csv");
classList = Table.getColumn("classList");
nameChannels = Table.getColumn("nameChannels");
colorChannel = Table.getColumn("colorChannel");
useForTraining = Table.getColumn("useForTraining");
convertToRGB = Table.getString("convertToRGB", 0);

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

newClassToAnnotate = true;
classToSegment = newArray();
minThreshold = newArray();
maxThreshold = newArray();
adjThreshold = newArray();
saveProbabilityMaps = newArray();

n=0; // 'n' is an index used in the following while loop to store values in arrays

while (newClassToAnnotate == true) {
	
Dialog.create("Class to segment");
Dialog.addChoice("Which class do you want to segment", classList);
Dialog.addMessage("------------------------------------------------------------------------------------------------------");
Dialog.addMessage("Choose confidence thresholding:");
Dialog.addMessage("Weka will create a propability maps which is the probability for a pixel to belong to a certain class");
Dialog.addMessage("0.75 means that there is 75% of chance that the pixel correspond to class");
Dialog.addSlider("Threshold : minimum confidence", 0.00, 1.00, 0.75);
Dialog.addSlider("Threshold : maximum confidence\n(recommanded to keep it at 1): ", 0.01, 1.00, 1.00);
Dialog.addCheckbox("Use same threshold for all images", true);
Dialog.addCheckbox("Save probalility maps (recommanded): ", true);
Dialog.addMessage("------------------------------------------------------------------------------------------------------");
Dialog.addCheckbox("Segment another class?", false);
Dialog.show();

classToSegment[n] = Dialog.getChoice();
minThreshold[n] =Dialog.getNumber();
maxThreshold[n] =Dialog.getNumber();
adjThreshold[n] = Dialog.getCheckbox();
saveProbabilityMaps[n] = Dialog.getCheckbox();
newClassToAnnotate = Dialog.getCheckbox();
n++;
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
	output_img = outputDir+imgName+"\\";
	print("Segmentation of the image: "+ imgName);
	print("Output Image folder: " + output_img);
	
	print("Is a directory: " + File.isDirectory(output_img));
	if (!File.isDirectory(output_img)) {
		File.makeDirectory(output_img);
		print("Create folder...");
	}

	
	if(File.isDirectory(output_img)) {
		// Merge LPlastin and DAPI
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
			run("Threshold...");
			setAutoThreshold("Default dark no-reset");
			setThreshold(minThreshold[class], maxThreshold[class]);
		
			if (!adjThreshold[class]) {
				Dialog.createNonBlocking("Thresholding");
				Dialog.addMessage("Choose appropriate thresholding to define particule of interest");
				Dialog.addMessage("Click on OK when finish (do not click on apply");
				Dialog.addCheckbox("Keep this thresholding for all images", adjThreshold[class]);
				Dialog.show();
		
				adjThreshold[class] = Dialog.getCheckbox();
				getThreshold(lower, upper);
				minThreshold[class] = lower;
				maxThreshold[class] = upper;
			}
			
			selectImage(classToSegment[class]);
			if (saveProbabilityMaps[class]) {
				print("Save probability maps...");
				resetThreshold;
				saveAs("Tiff", output_img + "ProbaMaps_" + imgName + "_" + classToSegment[class] + ".tif");
			}
			
			print("Save Mask...");
			setThreshold(minThreshold[class], maxThreshold[class]);
			run("Convert to Mask");
			saveAs("Tiff", output_img + "Mask_" + imgName + "_" + classToSegment[class] + ".tif");
		}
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