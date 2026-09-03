// This macro is part of CustomeZoneAnalyzer and come dowmstream CZA_drawer macro and CZA_segmentation

print("######################################");
print("##### Start CZA_analysis #####");
print("######################################");


// Initialization
run("Close All");
close("ROI Manager");
close("Summary");
close("Results");
close("Log");

// Get directory and image list
typeAnalysisArray = newArray("Perc_Area_stained", "check_image");

Dialog.create("Directory");
Dialog.addDirectory("Choose the directory that contains the images","");
Dialog.addMessage("Note: the parent folder should contains SOI folder and ZOI folder");
Dialog.addChoice("What do you want to do?", typeAnalysisArray);
Dialog.show();

imgDir = Dialog.getString();
typeAnalysis = Dialog.getChoice();

imgList = getFileList(imgDir);
print("");
print("Directory containing the images: " + imgDir);
print("Number of folder: " + imgList.length);
print("");


// Check whether appropriate folder required for the analysis are present.
parentDir = File.getParent(imgDir);

/// Check whether SOI folder exist, is empty or not, number of folder diff than number of images
soiDir = parentDir + File.separator + "SOI";
if (!File.exists(soiDir)) exit("The parent folder " +parentDir+ " does not contain SOI folder");
soiList = getFileList(soiDir);
if (soiList.length == 0) exit("SOI folder in " +parentDir+ " is empty");
if (imgList.length != soiList.length) {
	Dialog.create("WARNING");
	Dialog.addMessage("The number of images and folders of Particule of Interest (within SOI folder) are different.");
	Dialog.addChoice("What do you want to do?", newArray("Continue", "Cancel"));
	Dialog.addMessage("");
	Dialog.addMessage("Only images for which a SOI folder is found will be analyzed.");
	Dialog.show();
	
	if (Dialog.getChoice() == "Cancel") exit("The user ask to stop CZA_analysis macro");
}
print("");
print("Directory of SOI folder: " + soiDir);
print("Number of folder: " + soiList.length);
print("");

/// Check whether SOI folder exist, is empty or not, number of folder diff than number of images
drawerDir = parentDir + File.separator + "ZOI";
if (!File.exists(drawerDir)) exit("The parent folder " +parentDir+ " does not contain ZOI folder");
drawerList = getFileList(drawerDir);
if (drawerList.length == 0) exit("ZOI folder in " +parentDir+ " is empty");

// If several drawer found, ask which one to use
if (drawerList.length > 1) {
	Dialog.create("Choose drawer");
	Dialog.addMessage("The images were preprocessed using several drawer algorithms,\nand several types of regions of interest were defined.");
	Dialog.addChoice("Which one do you want to use", drawerList);
	Dialog.show();
	
	drawer = Dialog.getChoice();
} else {
	drawer = drawerList[0];
}
if (endsWith(drawer, "/")) drawer = replace(drawer, "/", "");
if (endsWith(drawer, "\\")) drawer = replace(drawer, "\\", "");

drawer = replace(drawerList[0], "/", ""); // To avoid problem between linux and windows

zoiDir = drawerDir + File.separator + drawer;
zoiList = getFileList(zoiDir);
if (zoiList.length == 0) exit(drawer + " folder in " +parentDir+ " is empty");
if (imgList.length != zoiList.length) {
	Dialog.create("WARNING");
	Dialog.addMessage("The number of images and folders of Zone of Interest (within ZOI folder) are different.");
	Dialog.addChoice("What do you want to do?", newArray("Continue", "Cancel"));
	Dialog.addMessage("");
	Dialog.addMessage("Only images for which a ZOI folder is found will be analyzed.");
	Dialog.show();
	
	if (Dialog.getChoice() == "Cancel") exit("The user ask to stop CZA_analysis macro");
}
print("");
print("Zone of Interest chosen: " + drawer);
print("Directory of ZOI folder: " + zoiDir);
print("Number of folder: " + zoiList.length);
print("");

/// Check whether SOI folder and ZOI folder has the same number of folders
if (soiList.length != zoiList.length) {
	Dialog.create("WARNING");
	Dialog.addMessage("The number of folders of Particule of Interest (within SOI folder)\nand folders of Zone of Interest (within ZOI folder) are different.");
	Dialog.addChoice("What do you want to do?", newArray("Continue", "Cancel"));
	Dialog.addMessage("");
	Dialog.addMessage("Only images for which a SOI and ZOI file is found will be analyzed.");
	Dialog.show();
	
	if (Dialog.getChoice() == "Cancel") exit("The user ask to stop CZA_analysis macro");
}

/// Check whether the Quantification folder exist and has already some data.
quantifDir = parentDir + File.separator + "Quantification";
if (!File.exists(quantifDir)) File.makeDirectory(quantifDir);
quantifList = getFileList(quantifDir);

outputDir = quantifDir + File.separator + drawer;
if (!File.exists(outputDir)) File.makeDirectory(outputDir);

////////////////////
////////////// Here's need to define output directory according type of analysis
///////////////////
if (typeAnalysis == "Perc_Area_stained") {
	outputDir = outputDir + File.separator + "Area_Stained";
	if (!File.exists(outputDir)) File.makeDirectory(outputDir);
}

outputList = getFileList(outputDir);
if(outputList.length > 0) {
	Dialog.create("Note");
	Dialog.addMessage("Please note that the quantification already contains data");
	Dialog.addMessage("Only images for which no quantification is found will be analyzed.");
	Dialog.show();
}
print("");
print("Directory of output folder: " + outputDir);
print("Number of folder: " + outputList.length);
print("");

/////////////////////
// Start performing analysis
print("######################################");
print("Start of analysis");
print("");

setBatchMode("hide");

if (typeAnalysis == "Perc_Area_stained") {
	// Initialization
	setMeasurements();
	setForegroundColor(255, 255, 255);
	setBackgroundColor(0, 0, 0);

	for (img = 0; img < imgList.length; img++) {
		if (endsWith(imgList[img], ".tif") || endsWith(imgList[img], ".tiff")) {
			print("Image number "+ img+1 +" (total: "+imgList.length+")");
			print("Image ID: "+ imgList[img]);
			image = imgDir + File.separator + imgList[img];
		
			zoiImgZIP = zoiDir + File.separator + imgList[img] + ".zip";
			print("ZOI in: " + zoiImgZIP);
		
			soiImgDir = soiDir + File.separator + imgList[img];
			print("SOI in: " + soiImgDir);
			soiImgList = getFileList(soiImgDir);
			
			outputImgDir = outputDir + File.separator + imgList[img]+".csv";
			print("Save data in: " + outputImgDir);
		
			if (!File.exists(outputImgDir)) {
				if (File.exists(zoiImgZIP) && File.exists(soiImgDir)) {
					print("Open image and get dimension...");
					open(image);
					getDimensions(width, height, channels, slices, frames);
				
					close(imgList[img]);
					print("Close image...");
				
					for (soi = 0; soi < soiImgList.length; soi++) { // Each roi.zip of each soi of interest will be open one by one
					
						// First create a black image of the same size than the initial image with name composed of image name and markers/SOI
						markerZIP = soiImgList[soi];
					
						if (endsWith(markerZIP, ".zip")) {
							marker = replace(markerZIP, ".zip", "");
							print("Presence of " +marker+ " in " + imgList[img]);
							maskImgTitle = imgList[img] + "__" + marker + "__";
							newImage(maskImgTitle, "8-bit black", width, height, 1);
						
					
							roiManager("open", soiImgDir + File.separator + markerZIP);	// Open ROI 
					
						} else if (endsWith(markerZIP, "_abs.txt")) { // If no signal detected, _abs.txt file created
							marker = replace(markerZIP, "_abs.txt", "");
							print("Absence of " +marker+ " in " + imgList[img]);
							maskImgTitle = imgList[img] + "__" + marker + "__";
							newImage(maskImgTitle, "8-bit black", width, height, 1);
						
						
							makeRectangle(0, 0, 1, 1); // Create a fake ROI
							roiManager("add");
						}
	
						selectImage(maskImgTitle);
						roiManager("Fill"); // On a black image, SOI is fill in white
						roiManager("reset");	
						roiManager("open", zoiImgZIP);
						roiManager("deselect");
						selectImage(maskImgTitle);
						roiManager("Measure");
					
						roiManager("reset");
						}
				
					saveAs("Results", outputDir + File.separator + imgList[img]+".csv");
					run("Close All");
					close("roiManager");
					close("Summary");
					close("Results");
				} else {
					print("Related ZOI or SOI folder not found");
				}
			} else {
				print("Data already exist for this image");
			}
		}
	}
	setBatchMode("exit and display");
	print("Analysis done !");
}

if(typeAnalysis == "check_image") {
	//Initialization
	close("*");
	close("Results");
	close("goodSection.csv");

	// Get directory and image list
	Dialog.create("Directory");
	Dialog.addDirectory("Choose the directory that contains the images","");
	Dialog.show();

	imgDir = Dialog.getString();
	imgList = getFileList(imgDir);
	parentDir = File.getParent(imgDir);
	quantifDir = parentDir + File.separator + "Quantification";

	Table.create("goodSection.csv");

	for (img = 0; img < imgList.length; img++) {
		if (endsWith(imgList[img], ".tif") || endsWith(imgList[img], ".tiff")) {
			print("Image number "+ img+1 +" (total: "+imgList.length+")");
			print("Image ID: "+ imgList[img]);
			image = imgDir + File.separator + imgList[img];
		
			zoiImgZIP = zoiDir + imgList[img] + ".zip";
			print("ZOI in: " + zoiImgZIP);
		
			soiImgDir = soiDir + File.separator + imgList[img];
			print("SOI in: " + soiImgDir);
			soiImgList = getFileList(soiImgDir);
			
			
			open(imgDir + File.separator + imgList[img]);
			title = getTitle();
			
			for (soi = 0; soi < soiImgList.length; soi++) { // Each roi.zip of each soi of interest will be open one by one
					// First create a black image of the same size than the initial image with name composed of image name and markers/SOI
					markerZIP = soiImgList[soi];
					
					if (endsWith(markerZIP, ".zip")) {
						marker = replace(markerZIP, ".zip", "");
						print("Presence of " +marker+ " in " + imgList[img]);
						roiManager("open", soiImgDir+"/"+markerZIP);	// Open ROI 
						roiManager("draw");
					
					} else if (endsWith(markerZIP, "_abs.txt")) { // If no signal detected, _abs.txt file created
						marker = replace(markerZIP, "_abs.txt", "");
						print("Absence of " +marker+ " in " + imgList[img]);
						maskImgTitle = imgList[img] + "__" + marker + "__";
						newImage(maskImgTitle, "8-bit black", width, height, 1);
						
						
						makeRectangle(0, 0, 1, 1); // Create a fake ROI
						roiManager("add");
					}
			
			
			
			
	
		Dialog.create("Is the image good for analysis?");
		Dialog.addChoice("Is the image good for analysis?", newArray("yes","no"));
		Dialog.show();
	
		choice = Dialog.getChoice();
		selectWindow("goodSection.csv");
		Table.set("image", img, title);
		Table.set("isGood", img, choice);
		Table.update;
		Table.save(quantifDir + File.separator + "goodSection.csv");
		close(title);
	
		for (soi = 0; soi < soiImgList.length; soi++) { // Each roi.zip of each soi of interest will be open one by one
					
					// First create a black image of the same size than the initial image with name composed of image name and markers/SOI
					markerZIP = soiImgList[soi];
					
					if (endsWith(markerZIP, ".zip")) {
						marker = replace(markerZIP, ".zip", "");
						print("Presence of " +marker+ " in " + imgList[img]);
						maskImgTitle = imgList[img] + "__" + marker + "__";
						newImage(maskImgTitle, "8-bit black", width, height, 1);
						
					
						roiManager("open", soiImgDir + File.separator + markerZIP);	// Open ROI 
					
					} else if (endsWith(markerZIP, "_abs.txt")) { // If no signal detected, _abs.txt file created
						marker = replace(markerZIP, "_abs.txt", "");
						print("Absence of " +marker+ " in " + imgList[img]);
						maskImgTitle = imgList[img] + "__" + marker + "__";
						newImage(maskImgTitle, "8-bit black", width, height, 1);
						
						
						makeRectangle(0, 0, 1, 1); // Create a fake ROI
						roiManager("add");
					}
	
}

//Function 

function setMeasurements() {
	measureSettingUser = newArray("Area", "Mean gray value", "Standard deviation" , "Modal gray value", "Min & Max gray value", "Centroid","Center of mass", "Perimeter","Bounding rectangle", "Fit ellipse", "Shape descriptors", "Feret's diameter", "Integrated density", "Median", "Skewness", "Kurtosis", "Area fraction");
	measureSettingCode = newArray("area","mean","standard","modal","min","centroid","center","perimeter","bounding","fit","shape","feret's","integrated","median","skewness","kurtosis","area_fraction");
	measureCheckArray = newArray(measureSettingUser.length);
	for (i = 0; i < measureSettingUser.length; i++) {
		measureCheckArray[i] = false;
	}

	chosenMesureArray = newArray();
	chosenMeasureCount = 0;

	Dialog.create("Set Measurements");
	Dialog.addMessage("Select the measurements you want to take: ");
	Dialog.addCheckboxGroup(9, 2, measureSettingUser, measureCheckArray);
	Dialog.addMessage("");
	Dialog.addNumber("Decimal places (0-9): ", 3);
	Dialog.addHelp("https://imagej.net/ij/docs/menus/analyze.html#set");
	Dialog.addMessage("");
	Dialog.addMessage("Click “Help” to learn about the features of each measurement.");
	Dialog.show();

	for (i = 0; i < measureSettingUser.length; i++) {
		if (Dialog.getCheckbox()) {
			chosenMesureArray[chosenMeasureCount] = measureSettingCode[i];
			chosenMeasureCount++;
		}
	}
	decimal = Dialog.getNumber();


	chosenMesureStr = String.join(chosenMesureArray);
	chosenMesureStr = chosenMesureStr.replace(",", " ");


	run("Set Measurements...", ""+chosenMesureStr+" redirect=None decimal="+decimal);	
}
	














