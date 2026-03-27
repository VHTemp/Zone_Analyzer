diff --git a/Train_Weka.ijm b/Train_Weka.ijm
index d8de9b3..e69de29 100644
--- a/Train_Weka.ijm
+++ b/Train_Weka.ijm
@@ -1,400 +0,0 @@
-print("\\Clear");
-run("Close All");
-close("*");
-
-print("#########################################");
-print("Start training Weka segmentation");
-print("#########################################");
-print("");
-
-Dialog.create("Choose directory...");
-	Dialog.addString("Model Name: ", "");
-	Dialog.addDirectory("input dir: ", "");
-	Dialog.addDirectory("output dir model: ", "");
-	Dialog.show();
-	
-	modelName = Dialog.getString();
-	inputDir = Dialog.getString();
-	outputDir = Dialog.getString() + modelName + "_model\\";
-	
-	inputImgList = getFileList(inputDir);
-	open(inputDir + inputImgList[0]);
-	nameImg = getTitle();
-	getDimensions(width, height, channels, slices, frames);
-	
-	print("Input folder: " + inputDir);
-	print(inputImgList.length + " images are present in the input folder.");
-	print("Images are composed of " + channels + " channels");
-	print("");
-	print("Output folder: " + outputDir);
-	
-	
-	usePreviousSetting = false;
-	
-	////////////////////////////////
-	//If model are already present in the output folder
-	if(File.isDirectory(outputDir)) {
-		
-		if(File.exists(outputDir+"trainingSetting.csv")){
-		Dialog.create("Training Setting found");
-		Dialog.addMessage("In the output folder, a previous setting for training was found.");
-		Dialog.addCheckbox("Do you want to use them: ", true);
-		Dialog.addMessage("Warning: if yes, new models will be overwrite on it");
-		Dialog.show();
-		
-		usePreviousSetting = Dialog.getCheckbox();
-		
-		if (usePreviousSetting) {
-			Table.open(outputDir+"trainingSetting.csv");
-			nameChannels = Table.getColumn("nameChannels");
-			nameChannels = Array.deleteValue(nameChannels, "");
-			useForTraining = Table.getColumn("useForTraining");
-			colorChannel = Table.getColumn("colorChannel");
-			convertToRGB = Table.getString("convertToRGB", 0);
-			classList = Table.getColumn("classList");
-			featureList = Table.getColumn("featureList");
-			MembraneThickness = Table.getString("MembraneThickness", 0);
-			MembranePatchSize = Table.getString("MembranePatchSize", 0);
-			MinimumSigma = Table.getString("MinimumSigma", 0);
-			MaximumSigma = Table.getString("MaximumSigma", 0);
-			
-			print("Number of channels in loaded setting: " + nameChannels.length);
-			
-			if(channels != nameChannels.length) exit("Loading setting has a different number of channel than the images");
-			
-		}}
-		
-		if(File.exists(outputDir+modelName+".arff") || File.exists(outputDir+modelName+".model")){
-			Dialog.create("Warning");
-			Dialog.addMessage("Files from previous weka training were found with the exact model name.\n If you continue, new training file will override the previous one");
-			Dialog.addCheckbox("Do you want to continue? ", false);
-			Dialog.show();
-		if (Dialog.getCheckbox()) print("Restart the macro and choose another Model Name... ");
-		} 
-	} else {
-		File.makeDirectory(outputDir); /// ?ake directory if no modele were found in the output folder
-	}
-
-////////////////////////////////
-// If not previous setting found or don t want to use it, set up the training
-if (!usePreviousSetting) {
-	run("Split Channels");
-	colors = getList("LUTs");
-	nameChannels = newArray(channels);
-	useForTraining = newArray(channels);
-	colorChannel = newArray(channels);
-	classList = newArray();
-	featureList = newArray();
-	trainingFeatures = newArray("Glaussian blur", "Hessian", "Membrane projection", "Mean", "Maximum", "Anisotropic diffusion", "Lips chitz", "Gabor", "Entropy", "Sobel Filter", "Difference of gaussians", "Variance", "Minimum", "Median", "Bilateral", "Kuwahara","Neighbors");
-
-	for (channel = 0; channel < channels; channel++) {
-		nameChannel = "C"+channel+1+"-"+nameImg;
-		selectImage(nameChannel);
-		wait(60);
-	
-		Dialog.createNonBlocking("Choose Channel for training...");
-		Dialog.addString("Name Channel: ", "");
-		Dialog.addCheckbox("Use for training: ", false);
-		Dialog.addChoice("Colors channel: ", colors);
-		Dialog.show();
-	
-		nameChannels[channel] = Dialog.getString();
-		useForTraining[channel] = Dialog.getCheckbox();
-		colorChannel[channel] = Dialog.getChoice();
-	}
-	 if (channels > 1) {
-	 	Dialog.create("Multi-Channel Training");
-		Dialog.addMessage("You have selected several images for training and segmentation using Weka.");
-		Dialog.addChoice("Do you want to convert the merged image to RGB or train with the stack image?", newArray("RGB image", "stack image"), "stack image");
-		Dialog.addMessage("Segmentation will be more precise with the stack image, but it takes longer to train and segmentation will be slower.");
-		Dialog.show();
-	
-	convertToRGB = Dialog.getChoice();
-}
-
-continueTraining = true;
-count = 0;
-imageUsedTrainingList = newArray();
-
-while (continueTraining) {
-
-for (img = 0; img < inputImgList.length; img++) {
-	run("Close All");
-	merge = newArray("*None*", "*None*", "*None*", "*None*", "*None*", "*None*", "*None*");
-	isUsed = false; 
-	
-	randomImage = floor(random() * inputImgList.length);
-	randomImageName = inputDir + inputImgList[randomImage];
-		
-	for (imageUsed = 0; imageUsed < imageUsedTrainingList.length; imageUsed++) {
-		if (imageUsedTrainingList[imageUsed] == randomImageName) {
-			isUsed = true;
-			break;
-		} 
-	}
-
-	if (!isUsed) {
-		open(inputDir + inputImgList[randomImage]);
-		nameImg = getTitle();
-		run("Split Channels");
-	
-	for (channel = 0; channel < channels; channel++) {
-		nameChannel = "C"+channel+1+"-"+nameImg;
-		selectImage(nameChannel);
-		
-		if (useForTraining[channel]) {
-			print(colorChannel[channel]);
-			run(colorChannel[channel]);
-			merge[channel] = nameChannel;
-		} else {
-			close();
-		}
-	}
-	
-	Array.print(merge);
-	run("Merge Channels...", "c1=["+merge[0]+"] c2=["+merge[1]+"] c3=["+merge[2]+"] c4=["+merge[3]+"] c5=["+merge[4]+"] c6=["+merge[5]+"] c7=["+merge[6]+"] create");
-	
-	if(convertToRGB=="RGB image"){
-	tempName = getTitle();
-	run("Flatten");
-	nameImg = getTitle();
-	close(tempName);
-	} else {
-		nameImg = getTitle();
-	}
-	
-	selectImage(nameImg);
-	run("Trainable Weka Segmentation");
-	wait(1000);
-	selectImage("Trainable Weka Segmentation v4.0.0");
-	setTool("freehand");
-	print("Training number: " + count);
-	
-	if ( (count > 0 && File.exists(outputDir + modelName + ".arff")) || (count == 0 && usePreviousSetting)) {
-		print("Loading previous setting...");
-		print("Loading class...");
-		
-		// Problem windows appear "Invalid name for Class"
-		for (class = 0; class < 2; class++) {
-			print(class + ": " + classList[class]);
-	 		call("trainableSegmentation.Weka_Segmentation.changeClassName", class, classList[class]);
-	 	}
-	 	
-	 	for (class = 2; class < classList.length; class++) {
-	 		print(class + ": " + classList[class]);
-	 		call("trainableSegmentation.Weka_Segmentation.createNewClass", classList[class]);
-	 	}
-	 	// End problem windows appear "Invalid name for Class"
-	 	
-	 	print("Loading data...");
-		call("trainableSegmentation.Weka_Segmentation.loadData", outputDir+modelName+".arff");
-		call("trainableSegmentation.Weka_Segmentation.trainClassifier");
-	} else {
-		print("No previous setting found");
-		addNewClass = true;
-		
-		Dialog.create("Choose class");
-		Dialog.addString("Name of the class of interest: ", "");
-		Dialog.addString("Background class name: ", "Background");
-		Dialog.addMessage("PS: You need to define at least two class: class of interest + Background");
-		Dialog.addMessage("You can add more than two class, it can improve the detection of specific signal");
-		Dialog.addCheckbox("Define another class: ", true);
-		Dialog.show();
-		
-		classNumber = 2;
-		classList[0] = Dialog.getString();
-		classList[1] = Dialog.getString();
-		addNewClass = Dialog.getCheckbox();
-
-		while (addNewClass) {
-		Dialog.create("Choose class");
-		Dialog.addString("Class name "+ classNumber+1 +": ", "");
-		Dialog.addMessage("PS: You need to define at least two class: class of interest + Background");
-		Dialog.addMessage("You can add more than two class, it can improve the detection of specific signal");
-		Dialog.addCheckbox("Define another class: ", true);
-		Dialog.show();
-		classList[classNumber] = Dialog.getString();
-		addNewClass = Dialog.getCheckbox();
-		classNumber = classNumber+1;	
-	}
-	
-	 for (class = 0; class < 2; class++) {
-	 	call("trainableSegmentation.Weka_Segmentation.changeClassName", class, classList[class]);
-	 }
-	 
-	 for (class = 2; class < classList.length; class++) {
-	 		call("trainableSegmentation.Weka_Segmentation.createNewClass", classList[class]);
-	 }
-	 
-	 addNewFeature = true;
-	 featureNumber = 0;
-	 
-	 while (addNewFeature) {
-	 	Dialog.create("Choose feature");
-	 	Dialog.addChoice("Training feature "+ featureNumber+1 +": ", trainingFeatures);
-	 	Dialog.addCheckbox("Define another feature: ", true);
-	 	Dialog.show();
-	 	
-	 	featureList[featureNumber] = Dialog.getChoice();
-		addNewFeature = Dialog.getCheckbox();
-		featureNumber++;
-	 }
-	 
-	 setFeature();
-	 
-	 Dialog.create("Choose feature");
-	 Dialog.addNumber("Membrane Thickness", 1);
-	 Dialog.addNumber("Membrane Patch Size", 19);
-	 Dialog.addNumber("Minimum Sigma", 1);
-	 Dialog.addNumber("Maximum Sigma", 16);
-	 Dialog.show();
-	 
-	 MembraneThickness = Dialog.getNumber();
-	 MembranePatchSize = Dialog.getNumber();
-	 MinimumSigma = Dialog.getNumber();
-	 MaximumSigma = Dialog.getNumber();
-	 
-	 Table.create("Training Setting"); // Probleme of the code, if user change setting not added in table.
-	 Table.setColumn("nameChannels", nameChannels);
-	 Table.setColumn("useForTraining", useForTraining);
-	 Table.setColumn("colorChannel", colorChannel);
-	 Table.set("convertToRGB", 0, convertToRGB);
-	 Table.setColumn("classList", classList);
-	 Table.setColumn("featureList", featureList);
-	 Table.set("MembraneThickness", 0, MembraneThickness);
-	 Table.set("MembranePatchSize", 0, MembranePatchSize);
-	 Table.set("MinimumSigma", 0, MinimumSigma);
-	 Table.set("MaximumSigma", 0, MaximumSigma);
-	 Table.update;
-	 Table.save(outputDir+"trainingSetting.csv");
-	}
-	
-	Dialog.createNonBlocking("Traine Weka");
-	Dialog.addMessage("If this is the first image you use for training\n go first to setting to set up name of Labels \n and training features");
-	Dialog.addMessage("Then do the training, and click to OK");
-	Dialog.addCheckbox("Continue the training with next image", true);
-	Dialog.show();
-	continueTraining = Dialog.getCheckbox();
-	
-	call("trainableSegmentation.Weka_Segmentation.saveData", outputDir+modelName+".arff");
-	checkSave (outputDir, modelName+".arff");
-	if (!continueTraining) {
-		call("trainableSegmentation.Weka_Segmentation.saveClassifier", outputDir+modelName+".model");
-		checkSave (outputDir, modelName+".model");
-		break;
-	}
-	count++;
-	}
-	}
-}
-
-run("Close All");
-
-
-function setFeature() {
-
-	featureString = String.join(featureList);
-	 if(featureString.contains("Glaussian blur")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Gaussian_blur=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Gaussian_blur=false");
-	 }
-	 
-	 if(featureString.contains("Hessian")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Hessian=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Hessian=false");
-	 }
-	 
-	 if(featureString.contains("Membrane projection")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Membrane_projections=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Membrane_projections=false");
-	 }
-	 
-	 if(featureString.contains("Mean")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Mean=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Mean=false");
-	 }
-	 
-	 if(featureString.contains("Maximum")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Maximum=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Maximum=false");
-	 }
-	 
-	 if(featureString.contains("Anisotropic diffusion")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Anisotropic_diffusion=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Anisotropic_diffusion=false");
-	 }
-	 
-	 if(featureString.contains("Lips chitz")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Lipschitz=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Lipschitz=false");
-	 }
-	 
-	 if(featureString.contains("Gabor")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Gabor=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Gabor=false");
-	 }
-	 
-	 if(featureString.contains("Entropy")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Entropy=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Entropy=false");
-	 }
-	 
-	 if(featureString.contains("Sobel Filter")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Sobel_filter=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Sobel_filter=false");
-	 }
-	 
-	 if(featureString.contains("Difference of gaussians")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Difference_of_gaussians=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Difference_of_gaussians=false");
-	 }
-	 
-	 if(featureString.contains("Variance")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Variance=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Variance=false");
-	 }
-	 
-	 if(featureString.contains("Minimum")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Minimum=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Minimum=false");
-	 }
-	 
-	 if(featureString.contains("Median")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Median=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Median=false");
-	 }
-	 
-	 if(featureString.contains("Kuwahara")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Kuwahara=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Kuwahara=false");
-	 }
-	 
-	 if(featureString.contains("Neighbors")) {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Neighbors=true");
-	 } else {
-	 	call("trainableSegmentation.Weka_Segmentation.setFeature", "Neighbors=false");
-	 }
-}
-
-function checkSave (directory, file) {
-	path = directory +  File.separator + file;
-	if(File.isDirectory(directory)) {
-		waitForUser("Problem while saving: File " +file+ " cannot be found. Please save it manually in the graphical interface before continuing.");
-	}	
-}
-
diff --git a/Weka_Segmentation.ijm b/Weka_Segmentation.ijm
index c36df41..db24227 100644
--- a/Weka_Segmentation.ijm
+++ b/Weka_Segmentation.ijm
@@ -1,220 +1,212 @@
-close("Log");
-run("Close All");
-
-//Dialog.create("Set directory");
-//Dialog.addDirectory("Input directory containing the image: ", "");
-//Dialog.addDirectory("Output directory containing the image folder: ", "");
-//Dialog.addDirectory("Weka model directory: ", "");
-//Dialog.show();
-
-
-//inputPath = Dialog.getString();
-//outputPath = Dialog.getString();
-//modelDirPath = Dialog.getString();
-
-inputPath = "C:\\Users\\Hislerv\\Desktop\\Lplastin\\img\\";
-outputPath = "C:\\Users\\Hislerv\\Desktop\\Lplastin\\data\\LPlastin\\";
-modelDirPath = "C:\\Users\\Hislerv\\Desktop\\Lplastin\\Lplastin_model\\";
-
-//Check directory:
-print("Image folder: " + inputPath);
-print("Is a directory: " + File.isDirectory(inputPath));
-
-print("Output data folder: " + outputPath);
-print("Is a directory: " + File.isDirectory(outputPath));
-
-print("Output data folder: " + modelDirPath);
-print("Is a directory: " + File.isDirectory(modelDirPath));
-
-modelPath = getFileList(modelDirPath);
-for (file = 0; file < modelPath.length; file++) {
-	if (endsWith(modelPath[file], ".model")) {
-		print("Weka model use is: " + modelPath[file]);
-		modelPath = modelDirPath+modelPath[file];
-		break;
-	}
-}
-
-// Load setting from weka training folder
-Table.open(modelDirPath+"trainingSetting.csv");
-classList = Table.getColumn("classList");
-nameChannels = Table.getColumn("nameChannels");
-colorChannel = Table.getColumn("colorChannel");
-useForTraining = Table.getColumn("useForTraining");
-convertToRGB = Table.getString("convertToRGB", 0);
-
-// merge is an array that will be use to merge channel according whether there were used for training.
-channels = newArray(7);
-colors = newArray(7);
-merge = newArray("*None*", "*None*", "*None*", "*None*", "*None*", "*None*", "*None*");
-
-print("Channel previously use for training: ");
-for (use = 0; use < useForTraining.length; use++) {
-	if (useForTraining[use] == 1) {
-		channels[use] = nameChannels[use];
-		merge[use] = nameChannels[use];
-		colors[use] = colorChannel[use];
-		print(channels[use] + " in " + colors[use]);
-	}
-}
-
-newClassToAnnotate = true;
-classToSegment = newArray();
-minThreshold = newArray();
-maxThreshold = newArray();
-adjThreshold = newArray();
-saveProbabilityMaps = newArray();
-
-n=0;
-
-while (newClassToAnnotate == true) {
-	
-Dialog.create("Class to segment");
-Dialog.addChoice("Which class do you want to segment", classList);
-Dialog.addMessage("------------------------------------------------------------------------------------------------------");
-Dialog.addMessage("Choose confidence thresholding:");
-Dialog.addMessage("Weka will create a propability maps which is the probability for a pixel to belong to a certain class");
-Dialog.addMessage("0.75 means that there is 75% of chance that the pixel correspond to class");
-Dialog.addSlider("Threshold : minimum confidence", 0.00, 1.00, 0.75);
-Dialog.addSlider("Threshold : maximum confidence\n(recommanded to keep it at 1): ", 0.01, 1.00, 1.00);
-Dialog.addCheckbox("Use same threshold for all images", true);
-Dialog.addCheckbox("Save probalility maps (recommanded): ", true);
-Dialog.addMessage("------------------------------------------------------------------------------------------------------");
-Dialog.addCheckbox("Segment another class?", false);
-Dialog.show();
-
-classToSegment[n] = Dialog.getChoice();
-minThreshold[n] =Dialog.getNumber();
-maxThreshold[n] =Dialog.getNumber();
-adjThreshold[n] = Dialog.getCheckbox();
-saveProbabilityMaps[n] = Dialog.getCheckbox();
-newClassToAnnotate = Dialog.getCheckbox();
-n++;
-}
-
-// Define thresholding for each class to segment
-classToSegmentStr = String.join(classToSegment);
-
-print("Ask to segment the following class: " + classToSegmentStr);
-imgFile = getFileList(inputPath);
-
-setBatchMode("hide");
-
-for (img = 0; img < imgFile.length; img++) {
-	//setBatchMode("hide");
-	open(inputPath + imgFile[img]);
-	imgName = imgFile[img];
-	output_img = outputPath+imgName+"\\";
-	print("Segmentation of the image: "+ imgName);
-	print("Output Image folder: " + output_img);
-	
-	print("Is a directory: " + File.isDirectory(output_img));
-	if (!File.isDirectory(output_img)) {
-		File.makeDirectory(output_img);
-		print("Create folder...");
-	}
-
-	
-	if(File.isDirectory(output_img)) {
-		// Merge LPlastin and DAPI
-		run("Split Channels");
-		for (channel = 0; channel < nameChannels.length; channel++) {
-			if (useForTraining[channel] == 1) {
-				selectImage("C"+ channel+1 + "-" + imgName);
-				rename(nameChannels[channel]);
-				run(colorChannel[channel]);
-			} else {
-				close("C"+ channel+1 + "-" + imgName);
-			}
-		}
-		run("Merge Channels...", "c1=["+merge[0]+"] c2=["+merge[1]+"] c3=["+merge[2]+"] c4=["+merge[3]+"] c5=["+merge[4]+"] c6=["+merge[5]+"] c7=["+merge[6]+"] create");
+close("Log");
+run("Close All");
+
+//Dialog.create("Set directory");
+//Dialog.addDirectory("Input directory containing the image: ", "");
+//Dialog.addDirectory("Output directory containing the image folder: ", "");
+//Dialog.addDirectory("Weka model directory: ", "");
+//Dialog.show();
+
+
+//inputPath = Dialog.getString();
+//outputPath = Dialog.getString();
+//modelDirPath = Dialog.getString();
+
+inputPath = "C:\\Users\\Hislerv\\Desktop\\Lplastin\\img\\";
+outputPath = "C:\\Users\\Hislerv\\Desktop\\Lplastin\\data\\";
+modelDirPath = "C:\\Users\\Hislerv\\Desktop\\Lplastin\\lplastin_model\\";
+
+//Check directory:
+print("Image folder: " + inputPath);
+print("Is a directory: " + File.isDirectory(inputPath));
+
+print("Output data folder: " + outputPath);
+print("Is a directory: " + File.isDirectory(outputPath));
+
+print("Output data folder: " + modelDirPath);
+print("Is a directory: " + File.isDirectory(modelDirPath));
+
+modelPath = getFileList(modelDirPath);
+for (file = 0; file < modelPath.length; file++) {
+	if (endsWith(modelPath[file], ".model")) {
+		print("Weka model use is: " + modelPath[file]);
+		modelPath = modelDirPath+modelPath[file];
+		break;
+	}
+}
+
+// Load setting from weka training folder
+Table.open(modelDirPath+"trainingSetting.csv");
+classList = Table.getColumn("classList");
+nameChannels = Table.getColumn("nameChannels");
+colorChannel = Table.getColumn("colorChannel");
+useForTraining = Table.getColumn("useForTraining");
+convertToRGB = Table.getString("convertToRGB", 0);
+
+// merge is an array that will be use to merge channel according whether there were used for training.
+channels = newArray(7);
+colors = newArray(7);
+merge = newArray("*None*", "*None*", "*None*", "*None*", "*None*", "*None*", "*None*");
+
+print("Channel previously use for training: ");
+for (use = 0; use < useForTraining.length; use++) {
+	if (useForTraining[use] == 1) {
+		channels[use] = nameChannels[use];
+		merge[use] = nameChannels[use];
+		colors[use] = colorChannel[use];
+		print(channels[use] + " in " + colors[use]);
+	}
+}
+
+newClassToAnnotate = true;
+classToSegment = newArray();
+minThreshold = newArray();
+maxThreshold = newArray();
+adjThreshold = newArray();
+saveProbabilityMaps = newArray();
+
+n=0;
+
+while (newClassToAnnotate == true) {
+	
+Dialog.create("Class to segment");
+Dialog.addChoice("Which class do you want to segment", classList);
+Dialog.addMessage("------------------------------------------------------------------------------------------------------");
+Dialog.addMessage("Choose confidence thresholding:");
+Dialog.addMessage("Weka will create a propability maps which is the probability for a pixel to belong to a certain class");
+Dialog.addMessage("0.75 means that there is 75% of chance that the pixel correspond to class");
+Dialog.addSlider("Threshold : minimum confidence", 0.00, 1.00, 0.75);
+Dialog.addSlider("Threshold : maximum confidence\n(recommanded to keep it at 1): ", 0.01, 1.00, 1.00);
+Dialog.addCheckbox("Use same threshold for all images", true);
+Dialog.addCheckbox("Save probalility maps (recommanded): ", true);
+Dialog.addMessage("------------------------------------------------------------------------------------------------------");
+Dialog.addCheckbox("Segment another class?", false);
+Dialog.show();
+
+classToSegment[n] = Dialog.getChoice();
+minThreshold[n] =Dialog.getNumber();
+maxThreshold[n] =Dialog.getNumber();
+adjThreshold[n] = Dialog.getCheckbox();
+saveProbabilityMaps[n] = Dialog.getCheckbox();
+newClassToAnnotate = Dialog.getCheckbox();
+n++;
+}
+
+// Define thresholding for each class to segment
+classToSegmentStr = String.join(classToSegment);
+
+print("Ask to segment the following class: " + classToSegmentStr);
+imgFile = getFileList(inputPath);
+
+for (img = 0; img < imgFile.length; img++) {
+	print("Progression: " + img + "/" + imgFile.length + "images analyzed");
+	setBatchMode("hide");
+	open(inputPath + imgFile[img]);
+	imgName = imgFile[img];
+	output_img = outputPath+imgName+"\\";
+	print("Segmentation of the image: "+ imgName);
+	print("Output Image folder: " + output_img);
+	
+	print("Is a directory: " + File.isDirectory(output_img));
+	if (!File.isDirectory(output_img)) {
+		File.makeDirectory(output_img);
+		print("Create folder...");
+	}
+
+	
+	if(File.isDirectory(output_img)) {
+		// Merge LPlastin and DAPI
+		run("Split Channels");
+		for (channel = 0; channel < nameChannels.length; channel++) {
+			if (useForTraining[channel] == 1) {
+				selectImage("C"+ channel+1 + "-" + imgName);
+				rename(nameChannels[channel]);
+				run(colorChannel[channel]);
+			} else {
+				close("C"+ channel+1 + "-" + imgName);
+			}
+		}
+		run("Merge Channels...", "c1=["+merge[0]+"] c2=["+merge[1]+"] c3=["+merge[2]+"] c4=["+merge[3]+"] c5=["+merge[4]+"] c6=["+merge[5]+"] c7=["+merge[6]+"] create");
+		
+		if(convertToRGB=="RGB image"){
+			tempName = getTitle();
+			run("Flatten");
+			rename(imgName);
+			close(tempName);
+		} else {
+			rename(imgName);
+		}
+		
+		selectImage(imgName);
+		setBatchMode("exit and display");
 		
-		if(convertToRGB=="RGB image"){
-			tempName = getTitle();
-			run("Flatten");
-			nameImg = getTitle();
-			close(tempName);
-		} else {
-			nameImg = getTitle();
-		}
-		
-		selectImage(nameImg);
-		
-		// STEP 1: Open TWS GUI (holds the WekaSegmentation instance)
-		if (img == 0) { //If this is the first time the magnifying glass has been turned on
-
-		run("Trainable Weka Segmentation");
-		wait(2000);  // let GUI fully load
-		wekaName = getTitle();
-
-		// STEP 2: Load model into the GUI instance
-		call("trainableSegmentation.Weka_Segmentation.loadClassifier", modelPath);
-
-		// STEP3: get Results
-		call("trainableSegmentation.Weka_Segmentation.getProbability");
-		wait(1000); 
-		
-		} else (img > 0) { //If Trainable Weka Segmentation is already open
-			call("trainableSegmentation.Weka_Segmentation.applyClassifier","", nameImg, "showResults=true","storeResults=false", "probabilityMaps=true", "");
-			wait(1000); 
-		}
-	
-		selectImage("Probability maps");
-		run("Stack to Images");
-	
-		for (class = 0; class < classToSegment.length; class++) {
-			selectImage(classToSegment[class]);
-			run("Threshold...");
-			setAutoThreshold("Default dark no-reset");
-			setThreshold(minThreshold[class], maxThreshold[class]);
-		
-			if (adjThreshold[class]) {
-				Dialog.createNonBlocking("Thresholding");
-				Dialog.addMessage("Choose appropriate thresholding to define particule of interest");
-				Dialog.addMessage("Click on OK when finish (do not click on apply");
-				Dialog.addCheckbox("Keep this thresholding for all images", adjThreshold[class]);
-				Dialog.show();
-		
-				adjThreshold[class] = Dialog.getCheckbox();
-				saveProbabilityMaps[class] = Dialog.getCheckbox();
-				getThreshold(lower, upper);
-				minThreshold[class] = lower;
-				maxThreshold[class] = upper;
-			}
-			
-			selectImage(classToSegment[class]);
-			if (saveProbabilityMaps[class]) {
-				resetThreshold;
-				saveAs("Tiff", output_img + "ProbaMaps_" + imgName + "_" + classToSegment[class] + ".tif");
-			}
-	
-			setThreshold(minThreshold[class], maxThreshold[class]);
-			run("Convert to Mask");
-			saveAs("Tiff", output_img + "Mask_" + imgName + "_" + classToSegment[class] + ".tif");
-			if (saveProbabilityMaps[class]) {
-				saveAs("Tiff", output_img + "Mask_" + imgName + "_" + classToSegment[class] + ".tif");
-			}
-		}
-	}
-	selectImage(wekaName);
-	close("\\Others");
-}
-
-
-
-//Function
-function ArrayIndexOf(array, value) {
-	for (i = 0; i < array.length; i++) {
-		if (array[i] == value) return i;
-}
-
-function ArrayIndexOf(arrayInput, arrayOutput, value) {
-	n = 0;
-	for (i = 0; i < arrayInput.length; i++) {
-		if (arrayInput[i] == value) {
-			arrayOutput [n] = i;
-			n ++;
-		}
-}
-return arrayOutput;
+		// STEP 1: Open TWS GUI (holds the WekaSegmentation instance)
+			print("Open Weka...");
+			run("Trainable Weka Segmentation");
+			wait(2000);  // let GUI fully load
+			wekaName = getTitle();
+
+		// STEP 2: Load model into the GUI instance
+			call("trainableSegmentation.Weka_Segmentation.loadClassifier", modelPath);
+
+		// STEP3: get Results
+			call("trainableSegmentation.Weka_Segmentation.getProbability");
+			wait(1000); 
+		
+		selectImage("Probability maps");
+		run("Stack to Images");
+	
+		for (class = 0; class < classToSegment.length; class++) {
+			print("Perform thresholding on " + classToSegment[class]);
+			selectImage(classToSegment[class]);
+			run("Threshold...");
+			setAutoThreshold("Default dark no-reset");
+			setThreshold(minThreshold[class], maxThreshold[class]);
+		
+			if (!adjThreshold[class]) {
+				Dialog.createNonBlocking("Thresholding");
+				Dialog.addMessage("Choose appropriate thresholding to define particule of interest");
+				Dialog.addMessage("Click on OK when finish (do not click on apply");
+				Dialog.addCheckbox("Keep this thresholding for all images", adjThreshold[class]);
+				Dialog.show();
+		
+				adjThreshold[class] = Dialog.getCheckbox();
+				getThreshold(lower, upper);
+				minThreshold[class] = lower;
+				maxThreshold[class] = upper;
+			}
+			
+			selectImage(classToSegment[class]);
+			if (saveProbabilityMaps[class]) {
+				print("Save probability maps...");
+				resetThreshold;
+				saveAs("Tiff", output_img + "ProbaMaps_" + imgName + "_" + classToSegment[class] + ".tif");
+			}
+			
+			print("Save Mask...");
+			setThreshold(minThreshold[class], maxThreshold[class]);
+			run("Convert to Mask");
+			saveAs("Tiff", output_img + "Mask_" + imgName + "_" + classToSegment[class] + ".tif");
+		}
+	}
+	run("Close All");
+}
+
+
+
+//Function
+function ArrayIndexOf(array, value) {
+	for (i = 0; i < array.length; i++) {
+		if (array[i] == value) return i;
+}
+
+function ArrayIndexOf(arrayInput, arrayOutput, value) {
+	n = 0;
+	for (i = 0; i < arrayInput.length; i++) {
+		if (arrayInput[i] == value) {
+			arrayOutput [n] = i;
+			n ++;
+		}
+}
+return arrayOutput;
 }
\ No newline at end of file
