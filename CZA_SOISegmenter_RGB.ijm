// Segmentation of RGB images

close("Log");
run("Close All");

print("#######################################");
print("### Start define Signal Of Interest (SOI) from RGB images ###");
print("#######################################");

// Initialization
run("Set Measurements...", "  redirect=None decimal=0");

// Ask input folder and get/created output directory
print("User choose the setting ");
Dialog.create("Choose Directory");
Dialog.addDirectory("Indicate the folder containing the images","");
Dialog.show();

imgDir = Dialog.getString();
print("Directory containing the images: " + imgDir);

imgList = getFileList(imgDir);
print("Number of images detected: " + imgList.length);

parentDir = File.getParent(imgDir);
print("Parent directory: " + parentDir);

soiDir = parentDir + "/SOI/";
print("Directory where Particule of Interest will be saved: " + soiDir);
if (!File.exists(soiDir)) {
	File.makeDirectory(soiDir);
	print("Output directory not found.\n SOI folder was created.");
}

// Define Array that will be used to define thresholding, size circularity for analyze particule.
markerArray = newArray(); // name of the marker
/// variable for Threshold color
colorSpace = newArray(); // Need to choose between HSB, RGB, Lab, YUV
possibleColorSpace = newArray("HSB", "RGB", "Lab", "YUV");

// following array containg for each marker (one marker per index) a str that will contain information for thresholding (Filter, min, max) separated by |
top = newArray(); // For each color, whether the signal is pass or not, the min and the max threshold
middle = newArray();
bottom = newArray();

/// variable for Analyze particle
minThresholdingArray = newArray();
maxThresholdingArray = newArray();
checkThresholdingArray = newArray();
minSize = newArray();
maxSize = newArray();
minCircularity = newArray();
maxCircularity = newArray();
watershed = newArray();
edgesExclusion = newArray();
holesInclusion = newArray();
yesno=newArray("yes","no"); 

// Start loop to open and analyse each probability maps
for (img = 0; img < imgList.length; img++) {
	if (img == 0) {
		moreMarker=true;
		markerIndex = 0;
		if (moreMarker) {
			markerIndex+=4;
			Dialog.create("Marker");
			Dialog.addMessage("Indicate the name of marke you want to analyze");
			Dialog.addString("Marker "+markerIndex-3+" : ", "");
			Dialog.addString("Marker "+markerIndex-2+" : ", "");
			Dialog.addString("Marker "+markerIndex-1+" : ", "");
			Dialog.addString("Marker "+markerIndex+" : ", "");
			Dialog.addChoice("Do you want to analyze more markers?", yesno, "no");
			Dialog.show();
		
			nbrOfMarker = 0;
			for (str = 0; str < 4; str++) {
				markerName = Dialog.getString();
				if (markerName != "") {
					markerArray[nbrOfMarker] == markerName;
					nbrOfMarker++;
				}
			}
		}
	
		for (marker = 0; marker < nbrOfMarker; i++) {
			//Define name of the marker from ProbaMaps image name as well as array to save min for thresholding
			colorSpace[marker] = "Lab";
			tops[marker] = "Pass|0|255";
			middles[marker] = "Pass|0|255";
			bottoms[marker] = "Pass|0|255";
			minThresholdingArray[marker] = 0.60;
			maxThresholdingArray[marker] = 1;
			minSize[marker] = "0";
			maxSize[marker] = "Infinity";
			minCircularity[marker] = "0";
			maxCircularity[marker] = "1";
			watershed[marker] = false;
			edgesExclusion[marker] = true;
			holesInclusion[marker] = true;
			checkThresholdingArray[marker] = true; // In case user want to manually define signal of interest
		}
	}
	
	run("Close All");
	defineThreshold = true;
	for (marker = 0; marker < nbrOfMarker; marker++) {
		while (defineThreshold) {
			print("Analyse image "+img+"/"+imgList.length);
			
			open(imgDir+File.separator+imgList[img]);
			imgTitle = getTitle();
			selectImage(imgTitle);
			if (checkThresholdingArray[marker]) {
			
				// First user manually select the signal of interest
				print("User defines setting...");
				
				markerName = markerArray[marker];
				print("Marker n°"+marker);
				print("Define Particule of Interest for " + markerName);
				run("Duplicate...","title="+markerName);
				run("Color Threshold...");
		
				Dialog.createNonBlocking("Manual thresholding");
				Dialog.addMessage("In the Threshold window, define for each pannel :  ");
				Dialog.addMessage("		- Color space");
				Dialog.addMessage("		- min and max.");
				Dialog.addMessage("By clicking on the checlbox Pass, you can indicate if you want to use this specific filtre ");
				Dialog.addMessage();
				Dialog.addMessage("When you managed to select signal of interest (SOI), fill the entry bellow.");
				Dialog.addChoice("Color space : ", possibleColorSpace);
				Dialog.addMessage("~~~ Top pannel ~~~");
				Dialog.addNumber("Min : ", 0);
				Dialog.addNumber("Max : ", 255);
				Dialog.addCheckbox("Pass : ", true);
				Dialog.addMessage("~~~~~~~~~~~~~~~~~~");
				Dialog.addMessage("~~~ Middle pannel ~~~");
				Dialog.addNumber("Min : ", 0);
				Dialog.addNumber("Max : ", 255);
				Dialog.addCheckbox("Pass : ", true);
				Dialog.addMessage("~~~~~~~~~~~~~~~~~~");
				Dialog.addMessage("~~~ Bottom pannel ~~~");
				Dialog.addNumber("Min : ", 0);
				Dialog.addNumber("Max : ", 255);
				Dialog.addCheckbox("Pass : ", true);
				Dialog.addMessage("~~~~~~~~~~~~~~~~~~");
				Dialog.show();
				
				colorSpace[marker] = Dialog.getChoice();
				topMin = Dialog.getNumber();
				topMax = Dialog.getNumber();
				topFiltre = Dialog.getCheckbox();
				midMin = Dialog.getNumber();
				midMax = Dialog.getNumber();
				midFiltre = Dialog.getCheckbox();
				botMin = Dialog.getNumber();
				botMax = Dialog.getNumber();
				botFiltre = Dialog.getCheckbox();
				
				tops[marker] = topFiltre + "|" + topMin + "|" + topMax;
				middles[marker] = midFiltre + "|" + midMin + "|" + midMax;
				bottoms[marker] = botFiltre + "|" + botMin + "|" + botMax;
				
				Dialog.createNonBlocking("Analyze particle parameter");
				Dialog.addString("Minimal Size (µm^2): ", minSize[marker]);
				Dialog.addString("Maximal Size (µm^2): ", maxSize[marker]);
				Dialog.addString("Minimal Circulariy: ", minCircularity[marker]);
				Dialog.addString("Maximal Circulariy: ", maxCircularity[marker]);
				Dialog.addChoice("Perform watershed prior Analyze Particles", yesno, "no");
				Dialog.addChoice("Exclude on edges during Analyze Particles", yesno, "yes");
				Dialog.addChoice("Include holes during Analyze Particles", yesno, "yes");
				Dialog.show();
				
				minSize[marker] = Dialog.getString();
				maxSize[marker] = Dialog.getString();
				minCircularity[marker] = Dialog.getString();
				maxCircularity[marker] = Dialog.getString();
				if (Dialog.getChoice() == "yes") watershed[marker] = true;
				if (Dialog.getChoice() == "no") edgesExclusion[marker] = false;
				if (Dialog.getChoice() == "no") holesInclusion[marker] = false;
				
				run("Close All");
			}	
			
			// Perform Thresholding and masking
			// Colour Thresholding-------------
			// Color Thresholder 2.16.0/1.54p
			// Adapted from Autogenerated macro when clicking on 'Macro' button within Threshold Color
			print("Perfrom thresholding, analyzer particle and generate mask...");
			open(imgDir+File.separator+imgList[img]);
			imgTitle = getTitle();
			selectImage(imgTitle);
			
			min=newArray(3);
			max=newArray(3);
			filter=newArray(3);
			
			if (colorSpace[marker] == "HSB") {
				run("HSB Stack");
				run("Convert Stack to Images");
				selectWindow("Hue");
				rename("0");
				selectWindow("Saturation");
				rename("1");
				selectWindow("Brightness");
				rename("2");
			} else {
				if (colorSpace[marker] == "Lab") call("ij.plugin.frame.ColorThresholder.RGBtoLab");
				if (colorSpace[marker] == "YUV") call("ij.plugin.frame.ColorThresholder.RGBtoYUV");
				run("RGB Stack");			
				run("Convert Stack to Images");
				selectWindow("Red");
				rename("0");
				selectWindow("Green");
				rename("1");
				selectWindow("Blue");
				rename("2");
			}
			
			top = tops[marker];
			top = split(line, "|"); // retrieve variable from string
			
			filter[0]=top[0];
			min[0]=top[1];
			max[0]=top[2];
			
			filter[1]=middle[0];
			min[1]=middle[1];
			max[1]=middle[2];
			
			filter[2]=bottom[0];
			min[2]=bottom[1];
			max[2]=bottom[2];
			
			for (i=0;i<3;i++){
				selectWindow(""+i);
				setThreshold(min[i], max[i]);
				run("Convert to Mask");
				if (filter[i]=="stop")  run("Invert");
			}
			imageCalculator("AND create", "0","1");
			imageCalculator("AND create", "Result of 0","2");
			for (i=0;i<3;i++){
				  selectWindow(""+i);
				  close();
			}
			selectWindow("Result of 0");
			close();
			selectWindow("Result of Result of 0");
			rename(markerName); // the resulting image should be a mask of the signal of interest.
			
			if (watershed[marker]) run("Watershed");
			roiManager("reset");	
			if (edgesExclusion[marker] && holesInclusion[marker]) {
				run("Analyze Particles...", "size="+minSize[marker]+"-"+maxSize[marker]+" circularity="+minCircularity[marker]+"-"+maxCircularity[marker]+" exclude clear include add");
			} else if (edgesExclusion[marker] && !holesInclusion[marker]) {
				run("Analyze Particles...", "size="+minSize[marker]+"-"+maxSize[marker]+" circularity="+minCircularity[marker]+"-"+maxCircularity[marker]+" exclude clear add");
			} else if (!edgesExclusion[marker] && holesInclusion[marker]) {
				run("Analyze Particles...", "size="+minSize[marker]+"-"+maxSize[marker]+" circularity="+minCircularity[marker]+"-"+maxCircularity[marker]+" clear include add");
			} else if (!edgesExclusion[marker] && !holesInclusion[marker]) {
				run("Analyze Particles...", "size="+minSize[marker]+"-"+maxSize[marker]+" circularity="+minCircularity[marker]+"-"+maxCircularity[marker]+" clear add");
			}
		
			if (checkThresholdingArray[marker]) {
				open(imgDir+File.separator+imgList[img]);
				imgTitle = getTitle();
			
				roiManager("deselect");
				roiManager("Show All without labels");
						
				Dialog.createNonBlocking("Checking");
				Dialog.addChoice("Do you want to redefine the thresholding? ", newArray("no", "yes"), "no");
				Dialog.addChoice("Do you want to keep the same setting for all images", newArray("no", "yes"), "no");
				Dialog.show();
			
				if (Dialog.getChoice() == "no") {
					defineThreshold = false;
				}
				if (Dialog.getChoice() == "yes") {
					checkThresholdingArray[marker] = false;
				}
			} else {
				defineThreshold = false;
			}
		}
	
		print("Save SOI...");
		outputDir = soiDir + imgList[img] + File.separator;
		if (!File.exists(outputDir)) File.makeDirectory(outputDir);
		if (roiManager("count") == 0) {
			roi = File.open(outputDir+markerArray[marker]+"_abs.txt"); // ROI manager can not save if empty. Workaround : save txt indicate the absence of signal
			File.close(roi);
		} else {
			roiManager("save", outputDir+markerArray[marker]+".zip");
		}
		print(markerName + "segmented !");
	}
	print("Image n°" + img + " done !");
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~");
}
print("Work Done");