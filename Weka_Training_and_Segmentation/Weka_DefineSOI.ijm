close("Log");
run("Close All");

print("#######################################");
print("### Start define Signal Of Interest from ProbaMaps ###");
print("#######################################");

// Initialization
run("Set Measurements...", "  redirect=None decimal=0");

//

print("User choose the setting ");
Dialog.create("Choose Directory");
Dialog.addDirectory("Indicate the folder containing the images","");
Dialog.addMessage("Note: the parent folder should contain a ProbaMaps folder and Weka_setting folder.");
Dialog.show();

imgDir = Dialog.getString();
print("Directory containing the images: " + imgDir);
imgList = getFileList(imgDir);
print("Number of images detected: " + imgList.length);

parentDir = File.getParent(imgDir);
print("Parent directory: " + parentDir);
PMDir = parentDir + "/ProbaMaps/";
if (!File.exists(PMDir)) exit("ProbaMaps is not present in the parent folder: " + parentDir);
print("Directory containing the probability maps: " + imgDir);
folderList = getFileList(PMDir);
print("Number of files detected: " + folderList.length);

if (imgList.length != folderList.length) {
	Dialog.create("Warning");
	Dialog.addMessage("Please note that the number of images found is different than the number of file containing the probability maps");
	Dialog.addMessage("");
	Dialog.addMessage("Number of images: " + imgList.length);
	Dialog.addMessage("Number of folder: " + folderList.length);
	Dialog.addMessage("");
	Dialog.addMessage("Only the images detected will be analyzed if a corresponding folder in ProbaMaps folder is found.");
	Dialog.addMessage("");
	Dialog.addChoice("What do you want to do? ", newArray("Cancel", "Continue"), "Continue");
	Dialog.show();
	
	if (Dialog.getChoice() == "Cancel") exit("The Macro is stopped");
}

soiDir = parentDir + "/SOI/";
print("Directory where Particule of Interest will be saved: " + soiDir);

if (!File.exists(soiDir)) {
	File.makeDirectory(soiDir);
	print("Output directory not found.\n SOI folder was created.");
}

// Define Array that will be used to define thresholding, size circularity for analyze particule.
markerArray = newArray();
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
	print("Analyse image "+img+"/"+imgList.length);
	imgPMFolder = PMDir + imgList[img] + "/";
	if (File.exists(imgPMFolder)) {
		probaMapsList = getFileList(imgPMFolder);
	
		for (marker = 0; marker < probaMapsList.length; marker++) {
			if (startsWith(probaMapsList[marker], "ProbaMaps_")) {
				
				imgPM = imgPMFolder + probaMapsList[marker];
				print("Open probability maps from " + imgPM + "/");
				image = imgDir + imgList[img];

				if (img == 0) {
					//Define name of the marker from ProbaMaps image name as well as array to save min for thresholding 
						temp = split(probaMapsList[marker], "_");
						temp = Array.slice(temp,temp.length-1,temp.length);
						markerArray[marker] = replace(temp[0], "\\.[^.]+$", "");
						checkThresholdingArray[marker] = true;
						minThresholdingArray[marker] = 0.60;
						maxThresholdingArray[marker] = 1;
						minSize[marker] = "0";
						maxSize[marker] = "Infinity";
						minCircularity[marker] = "0";
						maxCircularity[marker] = "1";
						watershed[marker] = false;
						edgesExclusion[marker] = true;
						holesInclusion[marker] = true;
				}	

						run("Close All");
						defineThreshold = true;
						while (defineThreshold) {
							print("Marker n°"+marker);
							print("Define Particule of Interest for " + markerArray[marker]);
							
							open(imgPM);
							mapTitle = getTitle();
					
							if (checkThresholdingArray[marker]) {
								resetThreshold;
								run("Threshold...");
								setThreshold(minThresholdingArray[marker], maxThresholdingArray[marker]);
							
								Dialog.createNonBlocking("Manual thresholding");
								Dialog.addMessage("In the Threshold window, define min and max.");
								Dialog.addMessage("Don't clikc on 'Apply'.");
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
								
								getThreshold(minThresholdingArray[marker], maxThresholdingArray[marker]);
							}
							
							resetThreshold;
							selectImage(mapTitle);
							run("Duplicate...", "title=Mask");
							setThreshold(minThresholdingArray[marker], maxThresholdingArray[marker]);
							run("Convert to Mask");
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
								open(image);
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
					outputDir = soiDir + imgList[img] +"/";
					if (!File.exists(outputDir)) File.makeDirectory(outputDir);
					if (roiManager("count") == 0) {
						roi = File.open(outputDir+markerArray[marker]+"_abs.txt"); // ROI manager can not save if empty. Workaround : save txt indicate the absence of signal
						File.close(roi);
					} else {
						roiManager("save", outputDir+markerArray[marker]+".zip");
					}
				}
			} 
	} else print("ProbaMaps folder for the image " + imgList[img] + " not found"); 
} 

