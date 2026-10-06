// This macro is part of CustomeZoneAnalyzer and come dowmstream CZA_drawer macro

print("######################################");
print("##### Start CZA_analysis #####");
print("######################################");


// Initialization
run("Close All");
close("ROI Manager");
close("Summary");
close("Results");
close("Log");
close("*");
roiManager("reset");

// Get inuput path, Quantification path in CZA_setting path
print("Ask user input directory");
Dialog.create("Input directory");
Dialog.addMessage("#### Start Measure ROI ####");
Dialog.addMessage("This macro allow you to measure ROI.");
Dialog.addMessage("");
Dialog.addDirectory("Select folder containing images", "");
Dialog.show();

inputDir = Dialog.getString();
imgArray = getFileList(inputDir);
parentDir = File.getParent(inputDir);
quantiDir = parentDir+"/Quantification/";
if (!File.exists(quantiDir)) exit("error message: the project seems to not have been initiated.\nQuantification directory not present");

// Get ZOI subdirectory, ask to user to choose one to analyze
print("Get ZOI...");
zoiDir = parentDir+"/ZOI/";
if (!File.exists(zoiDir)) exit("error message: the project seems to not have been initiated.\nZOI directory not present");
zoiArray = getFileList(zoiDir);

for (i = 0; i < zoiArray.length; i++) {
	zoiArray[i] = replace(zoiArray[i], "/", "");
	zoiArray[i] = replace(zoiArray[i], "\\", "");	
}

if(zoiArray.length > 1) {
	print("Several ZOI found, ask user which one to analyze.");
	Dialog.create("Choose ZOI");
	Dialog.addMessage("Several ZOI were found");
	Dialog.addChoice("Which one do you want to analyze?", zoiArray);
	Dialog.show();
	
	zoiName = Dialog.getChoice();
} else {
	print("Only one ZOI found");
	zoiName = zoiArray[0];
}
print(zoiName + " will be analyzed");
zoiDir = zoiDir+zoiName+"/";

// Get name segmented image in ZOI subdirectory, check if same nbr of image and segmented image
segImgArray = getFileList(zoiDir);

if (imgArray.length != segImgArray.length) {
	Dialog.create("Différent number of input image and ROI");
	Dialog.addMessage("There are a different number of input images and segmented images");
	Dialog.addMessage("");
	Dialog.addMessage("Input images");
	Dialog.addMessage("Present in " + inputDir);
	Dialog.addMessage("Number of image: " + imgArray.length);
	Dialog.addMessage("");
	Dialog.addMessage("Input images");
	Dialog.addMessage("Present in " + zoiDir);
	Dialog.addMessage("Number of image: " + segImgArray.length);
	Dialog.addMessage("");
	Dialog.addChoice("What do you want to do? ", newArray("Continue", "Stop"), "Continue");
	Dialog.show();
	
	if (Dialog.getChoice() == "Stop") exit("Macro is stopped");
}

// remove .zip from ROI files
segImgNameArray = newArray(segImgArray.length);
for (segImg = 0; segImg < segImgArray.length; segImg++) {
	segImgNameArray[segImg] = replace(segImgArray[segImg], ".zip", "");
}


// Perform analysis
setBatchMode(true);
finalImgColumn = newArray();
finalZoneColumn = newArray();
finalAreaColumn = newArray();
finalUnitColumn = newArray();
finalTotAreaColumn = newArray();
finalPercTotAreaColumn = newArray();
imgColumn = newArray();
zoneColumn = newArray();
areaColumn = newArray();
unitColumn = newArray();
totAreaColumn = newArray();
percTotAreaColumn = newArray();

for (img = 0; img < imgArray.length; img++) {
	print("-----------------------------------------------------------------");
	print("Progression... " + img + " out of " + imgArray.length + " done...");
	imgTitle = imgArray[img];
	
	isFound = false;
	for (segImg = 0; segImg < segImgArray.length; segImg++) {
		if (imgTitle == segImgNameArray[segImg]) {
			print("ROI found for image " + imgTitle);
			isFound = true;
			
			//Reinitiatilization of array
			imgColumn = newArray();
			zoneColumn = newArray();
			areaColumn = newArray();
			unitColumn = newArray();
			totAreaColumn = newArray();
			percTotAreaColumn = newArray();

			open(inputDir+imgTitle);
			roiManager("open", zoiDir+segImgArray[segImg]);
			getPixelSize(unit, pixelWidth, pixelHeight);
			
			totArea = 0; // sum of all area
			for (roi = 0; roi < roiManager("count"); roi++) {
				roiManager("select", roi);
				imgColumn[roi] = imgTitle;
				zoneColumn[roi] = Roi.getName();
				areaColumn[roi] = getValue("Area");
				unitColumn[roi] = unit;
				totArea += areaColumn[roi];
				print("Image: " + imgColumn[roi]);
				print("Zone: " + zoneColumn[roi]);
				print("Area: " + areaColumn[roi]);
				print("Unit: " + unitColumn[roi]);
			}
			
			for (roi = 0; roi < roiManager("count"); roi++) {
				totAreaColumn[roi] = totArea;
				percTotAreaColumn[roi] = (areaColumn[roi] / totArea) *100;
				print("Zone: " + zoneColumn[roi]);
				print("Total Area: " + totAreaColumn[roi]);
				print("Perc total area: " + percTotAreaColumn[roi]);
			}
			finalImgColumn = Array.concat(finalImgColumn,imgColumn);
			finalZoneColumn = Array.concat(finalZoneColumn,zoneColumn);
			finalAreaColumn = Array.concat(finalAreaColumn,areaColumn);
			finalUnitColumn = Array.concat(finalUnitColumn,unitColumn);
			finalTotAreaColumn = Array.concat(finalTotAreaColumn,totAreaColumn);
			finalPercTotAreaColumn = Array.concat(finalPercTotAreaColumn,percTotAreaColumn);	
			break;
		} 
	}
	if(!isFound) print("ROI NOT found for image " + imgTitle);
	close("*");
	roiManager("reset");
}
setBatchMode(false);
print("-----------------------------------------------------------------");

print("");
print("All ZOI of all images measured");
print("Create final table");

Table.create("ZOI_measure");
Table.setColumn("image", finalImgColumn);
Table.setColumn("zone", finalZoneColumn);
Table.setColumn("area", finalAreaColumn);
Table.setColumn("unit", finalUnitColumn);
Table.setColumn("total_area", finalTotAreaColumn);
Table.setColumn("perc_area", finalPercTotAreaColumn);
Table.update();

Table.save(quantiDir+"ZOI_area_measure.csv");

waitForUser("Congrat ! All Zoi of all images were measured. Final table is present in\n" + quantiDir+"ZOI_area_measure.csv");



