// This code is used within the Custome Zone Analyser plugin
// The goal is to help users define the whole tissue section (such as the heart section...)

// Initialization
run("Set Measurements...", "area display redirect=None decimal=3");
setForegroundColor(255, 255, 255);
setBackgroundColor(0, 0, 0);
roiManager("reset");
close("Mask");

/// Flat the image and put it as 8-bits
title = getTitle();
selectImage(title);
run("Flatten");
rename("Mask");
run("8-bit");
Image.removeScale; // Remove scale

/// Get dimension of the image and color of the background
getDimensions(width, height, channels, slices, frames);
run("Histogram");
Table.showHistogramTable;
wait(50);
Table.sort("count");
max = Table.get("value", 255);

if (max > 130) {
	setOption("BlackBackground", false);
	setForegroundColor(0, 0, 0);
	setBackgroundColor(255, 255, 255);
}
if (max < 124) {
	setOption("BlackBackground", true);
	setForegroundColor(255, 255, 255);
	setBackgroundColor(0, 0, 0);
}
close("Histogram of Mask");

// Start segmentation of the section
print("Define the whole section");

/// First, get approximativelt the section of interet within mutliple ROI
selectImage("Mask");
if (max > 130) setAutoThreshold("IsoData");
if (max < 124) setAutoThreshold("IsoData dark");
run("Convert to Mask");

run("Fill Holes");
if (max > 130) run("Watershed");
run("Analyze Particles...", "size=0-Infinity summarize");
selectWindow("Summary");
avrSize = Table.get("Average Size", 0);

roiManager("reset");
selectImage("Mask");
run("Analyze Particles...", "size="+avrSize+"-Infinity show=Overlay include add");

	/// Second, remove ROI that does not corresponds to the section of interet
if(roiManager("count")<25) {
	if(roiManager("count")>1) {
		n = roiManager("count");
		columns = 4;
		rows = Math.floor((n/columns)+1);
		roiNameList = newArray(n);
		checkArray = newArray(n);
		
		if (roiManager("count")<10) {
			for (i = 0; i < roiNameList.length; i++) {
				checkArray[i] = false;
				roiNameList[i] = i+1;
			}
		} else {
			for (i = 0; i < roiNameList.length; i++) {
				checkArray[i] = true;
				roiNameList[i] = i+1;
			}
		}
		
		run("Tile");
		Dialog.create("ROI to keep");
		Dialog.addMessage("Choose the ROI(s) do correspond to the ventricle according the number");
		Dialog.addMessage("If no number appears on the Mask image, clisk on 'Labels' within ROI Manager windows");
		Dialog.addCheckboxGroup(rows, columns, roiNameList, checkArray);
		Dialog.show();
		
		ROIToDeleteList = newArray();
		nameROIToDelete = newArray();
		count = 0;
		for (ROIToKeep = 0; ROIToKeep < n; ROIToKeep++) {
			if(Dialog.getCheckbox()==0){ // If checkbox is not checked, then must delete the ROI.
				ROIToDeleteList[count] = ROIToKeep;
				nameROIToDelete[count] = ROIToKeep+1;
				count++;
			}
		}
		
		print("Chosen ROI to delete: ");
		if (count ==0) {
			print("No ROI to delete");
		} else {
			Array.print(nameROIToDelete);
			roiManager("select", ROIToDeleteList);
			roiManager("delete");
			roiManager("deselect");
		}
		makeNewMask();
	}
	
	/// Third, in case the section contains mutliple big hole, try to fill these hoes using convexify from MorphoLibJ
	roiManager("reset");
	selectImage("Mask");
	run("Analyze Particles...", "size="+avrSize+"-Infinity show=Overlay include summarize add");
	
	if(roiManager("count")>1) {
		percROI=Table.get("%Area", 0);
		erodeSize = Math.sqrt(width * height * percROI)*0.01;
		run("Convexify");
		roiManager("deselect");
		roiManager("delete");
		selectImage("Mask-convex");
		run("Analyze Particles...", "size="+avrSize+"-Infinity add");
		roiManager("select", 0);
		run("Enlarge...", "enlarge=-"+erodeSize+" pixel");
		roiManager("update");
		close("Mask-convex");
		selectImage("Mask");
		roiManager("select", 0);
		
		if (max > 130) {
				setForegroundColor(0, 0, 0);
				setBackgroundColor(255, 255, 255);
			}
		if (max < 124) {
				setForegroundColor(255, 255, 255);
				setBackgroundColor(0, 0, 0);
			}
		
		roiManager("fill");
	}
	
	// Fourth, in the case when section still contains part of several ROI (instead of a single one), enlarge the ROI to make them overlaping.
	// This will allow analyze particle to define a single ROI
	roiManager("reset");
	selectImage("Mask");
	run("Analyze Particles...", "size="+avrSize+"-Infinity show=Overlay include add");

	if(roiManager("count")>1) {
		enlargeCount = 0;
		for (count = 0; count < 5; count++) {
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
			run("Analyze Particles...", "size="+avrSize+"-Infinity show=Overlay display include add");
			if (roiManager("count") == 1) break;
		}
		
		if (roiManager("count") > 1) { /// After 5 round or enlargement, stop the loop and get the biggest ROI
			run("Analyze Particles...", "size=0-Infinity show=Overlay display include add");
			selectWindow("Results");
			areaArray = Table.getColumn("Area");
			index = ArrayFindMaxIndex(areaArray);
	
			n = roiManager("count");
			roiToDelete = newArray();
			count = 0;
			for (i = 0; i < n; i++) {
				if (i !=index) {
				roiToDelete[count] = i;
				count++;
				}
			}
	
			Array.print(roiToDelete);
			roiManager("select", roiToDelete);
			roiManager("delete");
		}
		
		roiManager("select", 0);
		for (enlarge = 0; enlarge < enlargeCount; enlarge++) {
			run("Enlarge...", "enlarge=-15 pixel");
		}
	}
	roiManager("select", 0);
	roiManager("rename", "section");
	roiManager("deselect");
	
	selectImage(title);
	setForegroundColor(0, 255, 255); // choose cyan as line color
	roiManager("Select", 0);
	setTool("freehand");
	waitForUser("Has the section been circled correctly?\nIf so, just click 'OK'.\nIf not, circle the section and then click 'OK'.");
	close("Mask");
	close("Summary");
	close("Results");
	
	if (selectionType()!=-1) {
		selectImage(title);
		roiManager("deselect");
		roiManager("delete");
		roiManager("add");
		roiManager("select", 0);
		roiManager("rename", "section");
	}
} else {
	setTool("freehand");
	selectImage(title);
	roiManager("deselect");
	roiManager("delete");
	waitForUser("There are too many ROIs to define the section semi-automatically.\nPlease circle it manually.");
	roiManager("add");
	roiManager("select", 0);
	roiManager("rename", "section");
}

roiManager("draw");
close("Mask");
close("Summary");
close("Results");




function makeNewMask() {
		close("Mask");
		newImage("Mask", "8-bit black", width, height, 1);
		selectArray = Array.getSequence(roiManager("count"));
		roiManager("select", selectArray);
		setForegroundColor(255, 255, 255);
		setBackgroundColor(0, 0, 0);
		roiManager("Fill");
		run("Convert to Mask");
		run("Fill Holes");
}

function ArrayFindMaxIndex(array) {
	indexMax=0;
	max=0;
	for (i = 0; i < array.length; i++) {
		if (array[i] > max) {
			max = areaArray[i];
			indexMax = i;
		}
	}
	return indexMax;
}


