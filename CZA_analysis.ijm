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

// Get directory and image Array
typeAnalysisArray = newArray("Perc_Area_stained", "check_image");

Dialog.create("Directory");
Dialog.addDirectory("Choose the directory that contains the images","");
Dialog.addMessage("Note: the parent folder should contains SOI folder and ZOI folder");
Dialog.addChoice("What do you want to do?", typeAnalysisArray);
Dialog.show();

imgDir = Dialog.getString();
typeAnalysis = Dialog.getChoice();

imgArray = getFileList(imgDir);
print("");
print("Directory containing the images: " + imgDir);
print("Number of folder: " + imgArray.length);
print("");


// Check whether appropriate folder required for the analysis are present.
parentDir = File.getParent(imgDir);

/// Check whether SOI folder exist, is empty or not, number of folder diff than number of images
soiDir = parentDir + File.separator + "SOI";
if (!File.exists(soiDir)) exit("The parent folder " +parentDir+ " does not contain SOI folder");
soiArray = getFileList(soiDir);
if (soiArray.length == 0) exit("SOI folder in " +parentDir+ " is empty");
if (imgArray.length != soiArray.length) {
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
print("Number of folder: " + soiArray.length);
print("");

/// Check whether SOI folder exist, is empty or not, number of folder diff than number of images
drawerDir = parentDir + File.separator + "ZOI";
if (!File.exists(drawerDir)) exit("The parent folder " +parentDir+ " does not contain ZOI folder");
drawerArray = getFileList(drawerDir);
if (drawerArray.length == 0) exit("ZOI folder in " +parentDir+ " is empty");

// If several drawer found, ask which one to use
if (drawerArray.length > 1) {
	Dialog.create("Choose drawer");
	Dialog.addMessage("The images were preprocessed using several drawer algorithms,\nand several types of regions of interest were defined.");
	Dialog.addChoice("Which one do you want to use", drawerArray);
	Dialog.show();
	
	drawer = Dialog.getChoice();
} else {
	drawer = drawerArray[0];
}
if (endsWith(drawer, "/")) drawer = replace(drawer, "/", "");
if (endsWith(drawer, "\\")) drawer = replace(drawer, "\\", "");

drawer = replace(drawer, "/", ""); // To avoid problem between linux and windows

zoiDir = drawerDir + File.separator + drawer;
imgSegArray = getFileList(zoiDir);
if (imgSegArray.length == 0) exit(drawer + " folder in " +parentDir+ " is empty");
if (imgArray.length != imgSegArray.length) {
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
print("Number of folder: " + imgSegArray.length);
print("");

/// Check whether SOI folder and ZOI folder has the same number of folders
if (soiArray.length != imgSegArray.length) {
	Dialog.create("WARNING");
	Dialog.addMessage("The number of folders of Particule of Interest (within SOI folder)\nand folders of Zone of Interest (within ZOI folder) are different.");
	Dialog.addChoice("What do you want to do?", newArray("Continue", "Cancel"));
	Dialog.addMessage("");
	Dialog.addMessage("Only images for which a SOI and ZOI file is found will be analyzed.");
	Dialog.show();
	
	if (Dialog.getChoice() == "Cancel") exit("The user ask to stop CZA_analysis macro");
}

/// Check whether the Quantification folder exist and has already some data.
outputDir = parentDir + File.separator + "Quantification";
if (!File.exists(outputDir)) File.makeDirectory(outputDir);
outputDirArray = getFileList(outputDir);

/// Ask which channel should be quantify among those segmented
soiSetDir = parentDir + File.separator + "CZA_setting" + File.separator + "SOI";
Table.open(soiSetDir+ File.separator +"thresholdSetting.csv");
segChannel = Table.getColumn("channel"); // get Channel that were segmented
trueArray = newArray(segChannel.length);
for (i = 0; i < segChannel.length; i++) {
	trueArray[i] = true;
}

Dialog.create("Choose channel");
Dialog.addMessage("Indicate the channel you want to use for quantification:");
Dialog.addCheckboxGroup(segChannel.length, 1, segChannel, trueArray);
Dialog.show();

channelUsedQuantifArray = newArray();
count = 0;
for (i = 0; i < segChannel.length; i++) {
	if(Dialog.getCheckbox() == 1) {
		channelUsedQuantifArray[count] = segChannel[i];
		count++;
	}
}

if (channelUsedQuantifArray.length == 0) {
	exit("error message: You need to choose at least one channel");
} else {
	print("User choose " + channelUsedQuantifArray.length + "marker for the quantification");
	Array.print(channelUsedQuantifArray);
	channelUsedQuantifStr = String.join(channelUsedQuantifArray, "_");
}


////////////////////
////////////// Here's need to define output directory according type of analysis
///////////////////
if (typeAnalysis == "Perc_Area_stained") {
	outputDir = outputDir + File.separator + "Area_Stained";
	if (!File.exists(outputDir)) File.makeDirectory(outputDir);
}

outputArray = getFileList(outputDir);
if(outputArray.length > 0) {
	Dialog.create("Note");
	Dialog.addMessage("Please note that the quantification already contains data");
	Dialog.addMessage("Only images for which no quantification is found will be analyzed.");
	Dialog.show();
}
print("");
print("Directory of output folder: " + outputDir);
print("Number of folder: " + outputArray.length);
print("");

/////////////////////
// Start performing analysis
print("######################################");
print("Start of analysis");
print("");

setBatchMode("hide");

if (typeAnalysis == "Perc_Area_stained") {
	// Analysis of percentage of Area stained is achieved as follow: 
	/// First the dimension of the image if retrieve to be able to make a black and white image of the exacte same size, called mask image
	/// Second, the ROI of signal of interest are loaded in ROI manager and used to draw on the mask image the ROI (using Fill tool)
	/// Third, after clean ROI manager, ROI of the Zone of interest are loaded in ROI manager and Measure are performed with Area and Area Fraction
	/// Note : "Area Fraction - The percentage of pixels in the image or selection that have been highlighted in red using Image>Adjust>Threshold. For non-thresholded images, the percentage of non-zero pixels."
	/// In Mask image, Non-zero pixel correspond to the white signal coming from SOI.


	// Initialization
	run("Set Measurements...", "area area_fraction redirect=None decimal=3");
	setForegroundColor(255, 255, 255);
	setBackgroundColor(0, 0, 0);
	
	measureCount=0;
	
	//Create all array that will be used to create the final table
	// each array will be one column
	// the array will be updated after each image by concatenate temp array to final arrat
	finalImgArray = newArray();
	finalMarkerArray = newArray();
	finalZoneArray = newArray();
	finalAreaZOIArray = newArray();
	finalPercSOIperZOIArray = newArray();	
	finalAreaSOIArray = newArray();
	finalTotAreaSOIArray = newArray();
	finalPercSOIperTotSOIArray = newArray();
	firstImg = true;
	
	for (img = 0; img < imgArray.length; img++) {
		if (endsWith(imgArray[img], ".tif") || endsWith(imgArray[img], ".tiff")) {
			print("");
			print("-----------------------------------------------------");
			print("Image number "+ img+1 +" (total: "+imgArray.length+")");
			print("Image ID: "+ imgArray[img]);
			imgTitle = imgArray[img];
			image = imgDir + File.separator + imgTitle;
			
			//zoiImgZIP : the ROI file produce by ROI manager that contains the ROI of the different zones
			zoiImgZIP = zoiDir + File.separator + imgArray[img] + ".zip";
			print("ZOI in: " + zoiImgZIP);
		
			//soiImgDir : folder contains the different .zip from roi Manager. There are 1 per markers segmented
			soiImgDir = soiDir + File.separator + imgArray[img];
			print("SOI in: " + soiImgDir);
			soiImgArray = getFileList(soiImgDir); //soiImgArray : array of .zip : one by markers
			
			outputImgDir = outputDir + File.separator + imgArray[img]+".csv";
			print("Save data in: " + outputImgDir);
		
			if (!File.exists(outputImgDir)) {
				if (File.exists(zoiImgZIP) && File.exists(soiImgDir)) {
					print("Open image and get dimension...");
					open(image);
					getDimensions(width, height, channels, slices, frames);
				
					close(imgArray[img]);
					print("Close image...");
					
					// create array that will temporarly saved the information prior adding them to the final array
					print("Create temporary arrays...");
					tempImgArray = newArray();
					tempMarkerArray = newArray();
					tempZoneArray = newArray();
					tempAreaZOIArray = newArray();
					tempPercSOIperZOIArray = newArray();	
					tempAreaSOIArray = newArray();
					tempTotAreaSOIArray = newArray();
					tempPercSOIperTotSOIArray = newArray();
					tempMeasureCount = 0; // count measure to fill temp table
					
					for (soi = 0; soi < soiImgArray.length; soi++) { // Each roi.zip of each signal of interest will be open one by one
						markerZIP = soiImgArray[soi];
						marker = replace(markerZIP, ".zip", "");
						print("");
						print("Processing " + marker);
						
						//Check whether the channel was chosen for quantification
						isChosenForQuantif = false;
						for (usedI = 0; usedI < channelUsedQuantifArray.length; usedI++) {
							if (soiImgArray[soi] == channelUsedQuantifArray[usedI]+".zip") isChosenForQuantif = true;
						}
						
						if (isChosenForQuantif) {
							// First create a black image of the same size than the initial image with name composed of image name and markers/SOI
							if (endsWith(markerZIP, ".zip")) {
								print("Presence of " +marker+ " in " + imgArray[img]);
								maskImgTitle = imgArray[img] + "__" + marker + "__";
								newImage(maskImgTitle, "8-bit black", width, height, 1);
								roiManager("open", soiImgDir + File.separator + markerZIP);	// Open ROI 
								print("Create black image & Load SOI done...");
						
							} else if (endsWith(markerZIP, "_abs.txt")) { // If no signal detected, _abs.txt file created
								marker = replace(markerZIP, "_abs.txt", "");
								print("Absence of " +marker+ " in " + imgArray[img]);
								maskImgTitle = imgArray[img] + "__" + marker + "__";
								newImage(maskImgTitle, "8-bit black", width, height, 1);
								print("Create black image done...");
							
							
								makeRectangle(0, 0, 1, 1); // Create a fake ROI
								roiManager("add");
								print("Fake ROI done...");
							}
		
							selectImage(maskImgTitle);
							roiManager("Fill"); // On a black image, SOI is fill in white
							print("Create mask image done...");
							
							print("Open each ZOI now");
							roiManager("reset");	
							roiManager("open", zoiImgZIP);
							
							/// Get name ZOI for the first image
							/// Bug: If the first image has fewer ROIs than the subsequent ones
							if (firstImg) {
								nZOI = roiManager("count");
								zoiArray = newArray(nZOI);
								for (zoi = 0; zoi < nZOI; zoi++) {
									roiManager("select", zoi);
									zoiArray[zoi] =  Roi.getName();
								}
								print("The measurements are taken for "+nZOI+" ROI: ");
								Array.print(zoiArray); // required for to calculate per SOI arez relative to whole stained area
								firstImg = false;
							}
							///
							
							roiManager("deselect");
							selectImage(maskImgTitle);
							
							// roiManager Measure allow to get one measure for a single SOI for all Zone of Interest
							roiManager("Measure");
							selectWindow("Results");
							areaZOIArray = Table.getColumn("Area");
							percSOIperZOIArray = Table.getColumn("%Area");
							areaSOIArray = newArray(zoiArray.length);
							
							for (zoi = 0; zoi < areaZOIArray.length; zoi++) {
								areaSOIArray[zoi] = areaZOIArray[zoi] * percSOIperZOIArray[zoi];
							}
							close("Results");
							
							print("Length of areaZOIArray: " + areaZOIArray.length );
							
							// Temporarily store the measurements in a temporary table until all SOI measurements from all ZOIs have been retrieved
							for (measure = 0; measure < areaZOIArray.length; measure++) {
								// Get results and name of ZOI
								tempImgArray[tempMeasureCount] = imgTitle;
								tempMarkerArray[tempMeasureCount] = marker;
								tempZoneArray[tempMeasureCount] = zoiArray[measure];
								tempAreaZOIArray[tempMeasureCount] = areaZOIArray[measure];
								tempPercSOIperZOIArray[tempMeasureCount] = percSOIperZOIArray[measure];
								tempAreaSOIArray[tempMeasureCount] = areaSOIArray[measure];
								tempMeasureCount++;
							}
							nZOI = roiManager("count");
							roiManager("reset");
							
							/// At the end of each soi, there are 6 array updated
							/// - imgArray = name of the image analyzed
							/// - markerArray = name of the marker analyzed
							/// - zoneArray = name of the zone in which the marker was analyzed
						} else {
							print(marker + " was not chosen for quantification");
						}
					}
						
					// Now that all the measurements have been collected, calculate for each ZOI the total area stained for each SOI,
					// and then the percentage of the area corresponding to a specific SOI out of the total stained area.
					tempTotAreaSOIArray = newArray(tempZoneArray.length);
					tempPercSOIperTotSOIArray = newArray(tempZoneArray.length);
					
					for (zoi = 0; zoi < zoiArray.length; zoi++) {
						totSOIArea = 0;
						zoiName = zoiArray[zoi];
						
						for (tempZone = 0; tempZone < tempZoneArray.length; tempZone++) {
							if (tempZoneArray[tempZone] == zoiName) {
								totSOIArea = totSOIArea + tempAreaSOIArray[tempZone];
							}
						}
						for (tempZone = 0; tempZone < tempZoneArray.length; tempZone++) {
							if (tempZoneArray[tempZone] == zoiName) {
								tempTotAreaSOIArray[tempZone] = totSOIArea;
								tempPercSOIperTotSOIArray[tempZone] = (tempAreaSOIArray[tempZone] / totSOIArea) * 100;
							}
						}
						print("For ZOI n°" + zoi + ": " + zoiName);
					}
					
					finalImgArray = Array.concat(finalImgArray, tempImgArray);
					finalMarkerArray = Array.concat(finalMarkerArray, tempMarkerArray);
					finalZoneArray = Array.concat(finalZoneArray, tempZoneArray);
					finalAreaZOIArray = Array.concat(finalAreaZOIArray, tempAreaZOIArray);
					finalPercSOIperZOIArray = Array.concat(finalPercSOIperZOIArray, tempPercSOIperZOIArray);		
					finalAreaSOIArray = Array.concat(finalAreaSOIArray, tempAreaSOIArray);
					finalTotAreaSOIArray = Array.concat(finalTotAreaSOIArray, tempTotAreaSOIArray);
					finalPercSOIperTotSOIArray = Array.concat(finalPercSOIperTotSOIArray, tempPercSOIperTotSOIArray);
				
				} else {
					print("No corresponding ZOI or SOI file found");
				}
			} else {
				print("Data already exist for this image");
			}
		}
	}
	
	Table.create("Measure");
	Table.setColumn("Image", finalImgArray);
	Table.setColumn("Marker", finalMarkerArray);
	Table.setColumn("Zone", finalZoneArray);
	Table.setColumn("Area_ZOI", finalAreaZOIArray);
	Table.setColumn("perc_SOI_relativeto_ZOI", finalPercSOIperZOIArray);
	Table.setColumn("Area_SOI", finalAreaSOIArray);
	Table.setColumn("totArea_SOI", finalTotAreaSOIArray);
	Table.setColumn("perc_SOI_relativeto_totSOI", finalPercSOIperTotSOIArray);
	Table.update;
	Table.save(outputDir + File.separator + drawer + "_" + channelUsedQuantifStr + ".csv");
	
	run("Close All");
	close("Measure");
	setBatchMode("exit and display");
	print("Analysis done !");
}

if(typeAnalysis == "check_image") {
	//Initialization
	close("*");
	close("Results");
	close("goodSection.csv");

	// Get directory and image Array
	Dialog.create("Directory");
	Dialog.addDirectory("Choose the directory that contains the images","");
	Dialog.show();

	imgDir = Dialog.getString();
	imgArray = getFileList(imgDir);
	parentDir = File.getParent(imgDir);
	quantifDir = parentDir + File.separator + "Quantification";

	Table.create("goodSection.csv");

	for (img = 0; img < imgArray.length; img++) {
		if (endsWith(imgArray[img], ".tif") || endsWith(imgArray[img], ".tiff")) {
			print("Image number "+ img+1 +" (total: "+imgArray.length+")");
			print("Image ID: "+ imgArray[img]);
			image = imgDir + File.separator + imgArray[img];
		
			zoiImgZIP = zoiDir + imgArray[img] + ".zip";
			print("ZOI in: " + zoiImgZIP);
		
			soiImgDir = soiDir + File.separator + imgArray[img];
			print("SOI in: " + soiImgDir);
			soiImgArray = getFileList(soiImgDir);
			
			
			open(imgDir + File.separator + imgArray[img]);
			title = getTitle();
			
			for (soi = 0; soi < soiImgArray.length; soi++) { // Each roi.zip of each soi of interest will be open one by one
					// First create a black image of the same size than the initial image with name composed of image name and markers/SOI
					markerZIP = soiImgArray[soi];
					
					if (endsWith(markerZIP, ".zip")) {
						marker = replace(markerZIP, ".zip", "");
						print("Presence of " +marker+ " in " + imgArray[img]);
						roiManager("open", soiImgDir+"/"+markerZIP);	// Open ROI 
						roiManager("draw");
					
					} else if (endsWith(markerZIP, "_abs.txt")) { // If no signal detected, _abs.txt file created
						marker = replace(markerZIP, "_abs.txt", "");
						print("Absence of " +marker+ " in " + imgArray[img]);
						maskImgTitle = imgArray[img] + "__" + marker + "__";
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
	
		for (soi = 0; soi < soiImgArray.length; soi++) { // Each roi.zip of each soi of interest will be open one by one
					
					// First create a black image of the same size than the initial image with name composed of image name and markers/SOI
					markerZIP = soiImgArray[soi];
					
					if (endsWith(markerZIP, ".zip")) {
						marker = replace(markerZIP, ".zip", "");
						print("Presence of " +marker+ " in " + imgArray[img]);
						maskImgTitle = imgArray[img] + "__" + marker + "__";
						newImage(maskImgTitle, "8-bit black", width, height, 1);
						
					
						roiManager("open", soiImgDir + File.separator + markerZIP);	// Open ROI 
					
					} else if (endsWith(markerZIP, "_abs.txt")) { // If no signal detected, _abs.txt file created
						marker = replace(markerZIP, "_abs.txt", "");
						print("Absence of " +marker+ " in " + imgArray[img]);
						maskImgTitle = imgArray[img] + "__" + marker + "__";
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
	














