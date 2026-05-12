// This code is used within the Custome Zone Analyser plugin
// The goal is to help users define the whole tissue section (such as the heart section...)

// Initialization
title = getTitle();
getDimensions(width, height, channels, slices, frames);
run("Set Measurements...", "area display redirect=None decimal=3");
setForegroundColor(255, 255, 255);
setBackgroundColor(0, 0, 0);
roiManager("reset");
close("Mask");


print("Define the whole section");
// First, get approximativelt the section of interet within mutliple ROI
selectImage(title);
run("Flatten");
rename("Mask");
run("8-bit");
setOption("BlackBackground", true);
setAutoThreshold("IsoData dark no-reset");
run("Convert to Mask");

run("Fill Holes");
run("Watershed");
averageSectionSize = ((width+height)/2)/10;
run("Analyze Particles...", "size="+averageSectionSize+"-Infinity show=Overlay exclude include add");

// Second, remove ROI that does not corresponds to the section of interet
if(roiManager("count")>1) {
	n = roiManager("count");
	columns = 4;
	rows = Math.floor((n/columns)+1);
	roiNameList = newArray(n);
	falseArray = newArray(n);
	for (i = 0; i < roiNameList.length; i++) {
		falseArray[i] = false;
		roiNameList[i] = i+1;
	}
	
	Dialog.create("ROI to delete");
	Dialog.addMessage("Choose the ROI that does not correspond to the ventricle according the number");
	Dialog.addMessage("If no number appears on the Mask image, clisk on Labels within ROI Manager windows");
	Dialog.addCheckboxGroup(rows, columns, roiNameList, falseArray);
	Dialog.show();
	
	ROIToDeleteList = newArray();
	nameROIToDelete = newArray();
	count = 0;
	for (ROIToDelete = 0; ROIToDelete < n; ROIToDelete++) {
		if(Dialog.getCheckbox()==1){
			ROIToDeleteList[count] = ROIToDelete;
			nameROIToDelete[count] = ROIToDelete+1;
			count++;
		}
	}
	
	print("Chosen ROI to delete: ");
	Array.print(nameROIToDelete);
	roiManager("select", ROIToDeleteList);
	roiManager("delete");
	roiManager("deselect");
	makeNewMask();
	
	// Third, in case the section contains mutliple big hole, try to fill these hoes using convexify from MorphoLibJ
	run("Analyze Particles...", "size="+averageSectionSize+"-Infinity show=Overlay exclude include summarize add");
	percROI=Table.get("%Area", 0);
	erodeSize = Math.sqrt(width * height * percROI)*0.01;
	run("Convexify");
	selectImage("Mask-convex");
	roiManager("deselect");
	roiManager("delete");
	run("Analyze Particles...", "size="+averageSectionSize+"-Infinity exclude add");
	roiManager("select", 0);
	run("Enlarge...", "enlarge=-"+erodeSize+" pixel");
	roiManager("update");
	close("Mask-convex");
	selectImage("Mask");
	roiManager("select", 0);
	roiManager("fill");
	roiManager("delete");
	run("Analyze Particles...", "size="+averageSectionSize+"-Infinity show=Overlay exclude include add");
	
	// Fourth, in the case when section is still part of several ROI (instead of a single one), enlarge the ROI to make them overlaping.
	// This will allow analyze particle to define a single ROI
	enlargeCount = 0;
	while (true) {
		n = roiManager("count");
		print(n + " ROI detected");
		roiManager("deselect");
		
		print("Enlarge the " +n+ " ROI of 15 pixels");
		for (roi = 0; roi < n; roi++) {
			roiManager("select", roi);
			run("Enlarge...", "enlarge=15 pixel");
			roiManager("add");
			roiManager("Update");
		}
		enlargeCount++;
		
		combine = Array.getSequence(roiManager("count"));
		roiManager("Select", combine);
		roiManager("Combine");
		roiManager("add");
		roiManager("Select", combine);
		roiManager("delete");
		makeNewMask();
		roiManager("reset");
		run("Analyze Particles...", "size="+averageSectionSize+"-Infinity show=Overlay exclude include add");
		if (roiManager("count") == 1) break;
	}
	roiManager("select", 0);
	for (enlarge = 0; enlarge < enlargeCount; enlarge++) {
		run("Enlarge...", "enlarge=-15 pixel");
	}
	roiManager("rename", "section");
}

function makeNewMask() {
		close("Mask");
		newImage("Mask", "8-bit black", width, height, 1);
		selectArray = Array.getSequence(roiManager("count"));
		roiManager("select", selectArray);
		roiManager("Fill");
		run("Convert to Mask");
		run("Fill Holes");
	
}


