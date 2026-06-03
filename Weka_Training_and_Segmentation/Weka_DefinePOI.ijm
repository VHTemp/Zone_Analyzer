close("Log");
run("Close All");

print("#######################################");
print("### Start define POI from ProbaMaps ###");
print("#######################################");

print("User choose the setting ");

Dialog.create("Directory of the POI");
Dialog.getDirectory("Indicate the folder folder contain the image");
Dialog.show();

imgDir = Dialog.getString();
print("Directory of image folder: " + imgDir);

parentDir = File.getParent(imgDir);
poiDir = imgDir + "POI/";

fileList = getFileList(poiDir);
print("Number of files detected: " + fileList.length);

for ( file = 0; file < fileList.length; file++) {
	if (startsWith(filelist[file], "ProbaMaps_")) { 
		print("Open file " + fileList[file]);
		dir = poiDir + fileList[file] + "/";
		probaMapsList = getFileList(dir);
	
		if (file == 0) {
			//Define name of the marker from ProbaMaps image name as well as array to save min for thresholding 
			markerArray = newArray();
			
			for (probaMaps = 0; probaMaps < probaMapsList.length; probaMaps++) {
				array = split(probaMapsList[probaMaps], "_");
				marker = Array.slice(array,array.length-1,array.length);
				markerArray[probaMaps] = replace(marker[0], "\\.[^.]+$", "");
			}
			
			minThresholdingArray = newArray(markerArray.length);
			maxThresholdingArray = newArray(markerArray.length);
			checkThresholdingArray = newArray(markerArray.length);
			minSize = newArray(markerArray.length);
			maxSize = newArray(markerArray.length);
			minCircularity = newArray(markerArray.length);
			maxCircularity = newArray(markerArray.length);
			
			for (marker = 0; marker < markerArray.length; marker++) {
				checkThresholdingArray[marker] = true;
				minThresholdingArray[marker] = 0.60;
				maxThresholdingArray[marker] = 1;
				minSize[marker] = "0";
				maxSize[marker] = "Infinity"
				minCircularity[marker] = "0";
				maxCircularity[marker] = "1";
			}
		}
	
		for (probaMaps = 0; probaMaps < probaMapsList.length; probaMaps++) {
			print("Define Particule of Interest for " + markerArray[probaMaps]);
			open(dir + probaMapsList[probaMaps]);
			mapTitle = getTitle();
			defineThreshold = true;
			while (defineThreshold) {
				if (checkThresholdingArray[probaMaps]) {
					run("Threshold...");
					
					Dialog.createNonBlocking("Manual thresholding");
					Dialog.addMessage("In the Threshold window, define min and max.");
					Dialog.addMessage("Don't clikc on 'Apply'.");
					Dialog.addNumber("Minimal Size (µm^2): ", minThresholdingArray[probaMaps]);
					Dialog.addNumber("Maximal Size (µm^2): ", maxThresholdingArray[probaMaps]);
					Dialog.addNumber("Minimal Circulariy: ", minCircularity[probaMaps]);
					Dialog.addNumber("Maximal Circulariy: ", maxCircularity[probaMaps]);
					Dialog.show();
				
					getMinAndMax(minThresholdingArray[marker], maxThresholdingArray[marker]);
					minThresholdingArray[probaMaps] = Dialog.getNumber();
					maxThresholdingArray[probaMaps] = Dialog.getNumber();
					minSize[probaMaps] = Dialog.getString();
					maxSize[probaMaps] = Dialog.getString();
					minCircularity[probaMaps] = Dialog.getString();
					maxCircularity[probaMaps] = Dialog.getString();
				}
				
			resetThreshold;
			selectImage(mapTitle);
			run("Duplicate...", "title=Mask");
			setThreshold(minThresholdingArray[probaMaps], maxThresholdingArray[probaMaps]);
			run("Convert to Mask");
			run("Analyze Particles...", "include add");
			
			if (checkThresholdingArray[probaMaps]) {
				open(imgDir + fileList[file]);
				imgTitle = getTitle();
				
				roiManager("deselect");
				roiManager("Show All without labels");
				
				Dialog.createNonBlocking("Checking");
				Dialog.addChoice("Do you want to redefine the thresholding? ", newArray("no", "yes"));
				Dialog.addChoice("Do you want to keep the same setting for all images", newArray("no", "yes"));
				Dialog.show();

				if (Dialog.getChoice() == "no") {
					defineThreshold = false;
				}
			
				if (Dialog.getChoice() == "yes") {
					checkThresholdingArray[probaMaps] = false;
				}
			} else {
				defineThreshold = false;
			}
		
		roiManager("save", dir+marker+".zip");
	}
}

