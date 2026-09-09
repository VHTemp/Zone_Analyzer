// Segmentation of RGB images

close("Log");
run("Close All");

print("#######################################");
print("### Start define Signal Of Interest (SOI) from RGB images ###");
print("#######################################");

// Initialization
run("Set Measurements...", "  redirect=None decimal=0");

// Ask input folder and get/created output directory
print("");
print("~~~~~~~~~~~~~~~~~~~~~~~~~");
print("User choose image folder ");
print("~~~~~~~~~~~~~~~~~~~~~~~~~");
print("");

Dialog.create("Choose Directory");
Dialog.addDirectory("Indicate the folder containing the images","");
Dialog.addCheckbox("Check the box if you want to open a specific image to set up threshold: ", false);
Dialog.addMessage("If not checked, the first image present on the folder will be used to set up threshold");
Dialog.show();

print("Get input file names");
inputDir = Dialog.getString();
print("Directory containing the images: " + inputDir);

useRefImg = Dialog.getCheckbox();

imgList = getFileList(inputDir);
print("Number of images detected: " + imgList.length);

print("Set up output folder...");
parentDir = File.getParent(inputDir);
print("Parent directory: " + parentDir);

soiDir = parentDir + "/SOI/";
print("Directory where Particule of Interest will be saved: " + soiDir);

if (!File.exists(soiDir)) {
	File.makeDirectory(soiDir);
	print("Output directory not found.\n SOI folder was created.");
}

for (img = 0; img < imgList.length; img++) {
	if (!File.exists(soiDir+imgList[img])) {
		File.makeDirectory(soiDir);
	}
}

print("Define required array...");
// Define Array that will be used to define thresholding, size circularity for analyze particule.
markerArray = newArray(); // name of the marker
/// variable for Threshold color
colorSpace = newArray(); // Need to choose between HSB, RGB, Lab, YUV
possibleColorSpace = newArray("HSB", "RGB", "Lab", "YUV");
blurSigma = newArray();

// following array containg for each marker (one marker per index) a str that will contain information for thresholding (filtre, min, max) separated by |
tops = newArray(); // For each color, whether the signal is pass or not, the min and the max threshold
middles = newArray();
bottoms = newArray();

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
print("User define markers...");
roiManager("reset");
close("*");
imgCount = 0;

for (img = 0; img < imgList.length; img++) {
		setBatchMode("hide");
		
		if (imgCount == 0 && useRefImg) {
			imgDir = File.openDialog("Select image : ");
			open(imgDir);
			refImgName = getTitle();
			img--; // In case ref image used, substract one to index img to start again from the same image of the folder containing image
		} else {
			imgDir = inputDir+File.separator+imgList[img];
			open(imgDir);
			refImgName = false;
		}
		imgTitle = getTitle();
	
	if (imgCount == 0) {
		setBatchMode("exit and display");
		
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
					markerArray[nbrOfMarker] = markerName;
					nbrOfMarker++;
				}
			}
			print("User define " + nbrOfMarker + " : ");
			Array.print(markerArray);
	
			for (marker = 0; marker < nbrOfMarker; marker++) {
				//Define name of the marker from ProbaMaps image name as well as array to save min for thresholding
				colorSpace[marker] = "Lab";
				blurSigma[marker] = "0";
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
			
				// Creation array required to extract from string parametre of Threshold color
				min=newArray(3);
				max=newArray(3);
				filtre=newArray(3);
			}
		}
		run("Close All");
		setBatchMode("hide");
	}
	
	if (imgCount == 0 || imgTitle != refImgName) {
		outputDir = soiDir + imgTitle + File.separator;
		if (!File.exists(outputDir)) File.makeDirectory(outputDir);
		
		tryAgain = true;
		for (marker = 0; marker < nbrOfMarker; marker++) {
			isFirstRound = true; // variable to reask user to define thresholding if current thresholding not good
			markerName = markerArray[marker];
			
			while (tryAgain) {
				roiManager("reset");
				print("Analyse image "+imgCount+1+"/"+imgList.length);
				print("Name image : " + imgTitle);
				setfiltreMinMax(marker, tops, middles, bottoms, filtre, min, max); // See function to understand the variable
				
				for (filtreI = 0; filtreI < 3; filtreI++) {
					filtre[filtreI] = setFiltreFromStr(filtre[filtreI]);
				}
				
				if (checkThresholdingArray[marker] && (imgCount == 0 || !isFirstRound)) {
					// First user manually select the signal of interest
					print("");
					print("~~~~~~~~~~~~~~~~~~~~~~~");
					print("User defines setting...");
					print("~~~~~~~~~~~~~~~~~~~~~~~");
				
					print("Marker n°"+marker);
					print("Define Particule of Interest for " + markerName);

					while (true) {
						open(imgDir);
						selectImage(imgTitle);
						run("Duplicate...","title="+markerName);
						initBlur = blurSigma[marker];
						if (blurSigma[marker] > 0) run("Gaussian Blur...", "size="+blurSigma[marker]);
						setBatchMode("exit and display");
						run("Color Threshold...");
					
						Dialog.createNonBlocking("Manual thresholding");
						Dialog.addMessage("Define manual thresholding setting for : " + markerName);
						Dialog.addMessage("-----------------------------------------");
						Dialog.addMessage("In the Threshold window, define for each pannel :  ");
						Dialog.addMessage("		- Color space");
						Dialog.addMessage("		- min and max.");
						Dialog.addMessage("By clicking on the checlbox Pass, you can indicate if you want to use this specific filtre ");
						Dialog.addMessage("");
						Dialog.addMessage("Blurring a little bit the image can make easier the selection of the signal of interest");
						Dialog.addNumber("Gaussian Blur - Sigma : ", blurSigma[marker]);
						Dialog.addMessage("When you managed to select signal of interest (SOI), fill the entry bellow.");
						Dialog.addChoice("Color space : ", possibleColorSpace, colorSpace[marker]);
						Dialog.addMessage("~~~ Top pannel ~~~");
						Dialog.addNumber("Min : ", min[0]);
						Dialog.addNumber("Max : ", max[0]);
						Dialog.addCheckbox("Pass : ", filtre[0]);
						Dialog.addMessage("~~~~~~~~~~~~~~~~~~");
						Dialog.addMessage("~~~ Middle pannel ~~~");
						Dialog.addNumber("Min : ", min[1]);
						Dialog.addNumber("Max : ", max[1]);
						Dialog.addCheckbox("Pass : ", filtre[1]);
						Dialog.addMessage("~~~~~~~~~~~~~~~~~~");
						Dialog.addMessage("~~~ Bottom pannel ~~~");
						Dialog.addNumber("Min : ", min[2]);
						Dialog.addNumber("Max : ", max[2]);
						Dialog.addCheckbox("Pass : ", filtre[2]);
						Dialog.addMessage("~~~~~~~~~~~~~~~~~~");
						Dialog.show();
				
						colorSpace[marker] = Dialog.getChoice();
						blurSigma[marker] = Dialog.getNumber();
						topMin = Dialog.getNumber();
						topMax = Dialog.getNumber();
						topFiltre = setFiltreFromBoolean(Dialog.getCheckbox());
						midMin = Dialog.getNumber();
						midMax = Dialog.getNumber();
						midFiltre = setFiltreFromBoolean(Dialog.getCheckbox());
						botMin = Dialog.getNumber();
						botMax = Dialog.getNumber();
						botFiltre = setFiltreFromBoolean(Dialog.getCheckbox());
						
						if (initBlur == blurSigma[marker]) break;
					}
				
					print("For marker " + markerName);
					print("topMin : " + topMin);
					print("topMax : " + topMax);
					print("topFiltre : " + topFiltre);
					print("midMin : " + midMin);
					print("midMax : " + midMax);
					print("midFiltre : " + midFiltre);
					print("botMin : " + botMin);
					print("botMax : " + botMax);
					print("botFiltre : " + botFiltre);
					
					tops[marker] = topFiltre + "|" + topMin + "|" + topMax;
					print("tops : ");
					Array.print(tops);
					middles[marker] = midFiltre + "|" + midMin + "|" + midMax;
					print("middles : ");
					Array.print(middles);
					bottoms[marker] = botFiltre + "|" + botMin + "|" + botMax;
					print("bottoms : ");
					Array.print(bottoms);
					
					Dialog.createNonBlocking("Analyze particle parameter");
					Dialog.addString("Minimal Size (µm^2): ", minSize[marker]);
					Dialog.addString("Maximal Size (µm^2): ", maxSize[marker]);
					Dialog.addString("Minimal Circulariy: ", minCircularity[marker]);
					Dialog.addString("Maximal Circulariy: ", maxCircularity[marker]);
					Dialog.addChoice("Perform watershed prior Analyze Particles", yesno, watershed[marker]);
					Dialog.addChoice("Exclude on edges during Analyze Particles", yesno, edgesExclusion[marker]);
					Dialog.addChoice("Include holes during Analyze Particles", yesno, holesInclusion[marker]);
					Dialog.show();
					
					minSize[marker] = Dialog.getString();
					maxSize[marker] = Dialog.getString();
					minCircularity[marker] = Dialog.getString();
					maxCircularity[marker] = Dialog.getString();
					if (Dialog.getChoice() == "yes") watershed[marker] = true;
					if (Dialog.getChoice() == "no") edgesExclusion[marker] = false;
					if (Dialog.getChoice() == "no") holesInclusion[marker] = false;
					
					run("Close All");
					setBatchMode("hide");
				}
				
				// Perform Thresholding and masking
				// Colour Thresholding-------------
				// Color Thresholder 2.16.0/1.54p
				// Adapted from Autogenerated macro when clicking on 'Macro' button within Threshold Color
				print("");
				print("~~~~~~~~~~~~~~~~~~~~~~~");
				print("Perfrom thresholding, analyzer particle and generate mask...");
				print("~~~~~~~~~~~~~~~~~~~~~~~");
				open(imgDir);
				selectImage(imgTitle);
				
				if (blurSigma[marker] > 0) run("Gaussian Blur...", "size="+blurSigma[marker]);
				print("Select Color Space : " + colorSpace[marker]);			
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
				
				print("Get Color Threshold setting");	
				setfiltreMinMax(marker, tops, middles, bottoms, filtre, min, max);
				
				for (i=0;i<3;i++){
					selectWindow(""+i);
					setThreshold(min[i], max[i]);
					run("Convert to Mask");
					if (filtre[i]=="stop")  run("Invert");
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
					setBatchMode("exit and display");
					open(imgDir);
				
					roiManager("deselect");
					roiManager("Show All without labels");
							
					Dialog.createNonBlocking("Checking");
					Dialog.addMessage("Image n° " + imgCount+1);
					Dialog.addMessage("Image name : " + imgTitle);
					Dialog.addMessage("");
					Dialog.addMessage("Segmentation of " + markerName);
					Dialog.addMessage("");
					Dialog.addChoice("Do you want to redefine the thresholding? ", newArray("no", "yes"), "no");
					Dialog.addChoice("Do you want to keep the same setting for all images", newArray("no", "yes"), "no");
					Dialog.show();
				
					if (Dialog.getChoice() == "no") {
						tryAgain = false;
					} else {
						isFirstRound = false;
					}
					
					if (Dialog.getChoice() == "yes") {
						checkThresholdingArray[marker] = false;
					}
					
				} else {
					tryAgain = false;
				}
				setBatchMode("hide");
			}
		
			print("Save SOI...");
			
			if (roiManager("count") == 0) {
				roi = File.open(outputDir+markerArray[marker]+"_abs.txt"); // ROI manager can not save if empty. Workaround : save txt indicate the absence of signal
				File.close(roi);
			} else {
				roiManager("save", outputDir+"__"+markerArray[marker]+".zip");
			}
			print(markerName + " segmented !");
			tryAgain = true;
		}
		
		print("Image n°" + imgCount + " done !");
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~");
		imgCount++;
		close("*");
		roiManager("reset");
	}
}
close("*");
print("Work Done");


// FUNCTION

function setfiltreMinMax(marker, tops, middles, bottoms, filtre, min, max) {
	//Meaning of the variable
	/// marker = index from 0 to number of marker named by the user
	/// tops, middles and bottoms = str having value for the filtre, min and max of the top pannel
	/// filtre, min and max = arrays with value of filtre, min and max for top (0), middle, (1) and bottom (2) pannels
	print("");
	print("Extract from tops : ");
	Array.print(tops);
	top = tops[marker];
	top = split(top, "|");
	filtre[0]=top[0];
	print("filtre : " + filtre[0]);
	min[0]=top[1];
	print("min : " + min[0]);
	max[0]=top[2];
	print("max : " + max[0]);
	
	print("");
	print("Extract from middles : ");
	Array.print(middles);
	middle = middles[marker];
	middle = split(middle, "|");
	filtre[1]=middle[0];
	print("filtre : " + filtre[1]);
	min[1]=middle[1];
	print("min : " + min[1]);
	max[1]=middle[2];
	print("max : " + max[1]);
	
	print("");
	print("Extract from bottoms : ");
	Array.print(bottoms);
	bottom = bottoms[marker];
	bottom = split(bottom, "|");
	filtre[2]=bottom[0];
	print("filtre : " + filtre[2]);
	min[2]=bottom[1];
	print("min : " + min[2]);
	max[2]=bottom[2];
	print("max : " + max[2]);
}

function setFiltreFromBoolean(boolean) {
	if (boolean) {
		return "Pass";
	} else {
		return "Stop"
	}
}

function setFiltreFromStr(str) {
	if (str == "Pass") {
		return true;
	} else {
		return false
	}
}

