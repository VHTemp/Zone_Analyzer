// This macro is part of Zone Analyzer Plugin and come dowmstream zone segmenter macro and one of the ROI segmenter

print("#########################################");
print("##### Start colocalization analysis #####");
print("#########################################");

// Initialization
setOption("ExpandableArrays", true);
run("Set Measurements...", "min area_fraction display redirect=None decimal=0");
var parentDir, settingDir, soiDir, zoiDir, quantifDir;
var imgArray, soiArray, zoiArray;

/// Install library
library = getDirectory("macros") + "czaLibrary/function/";
runMacro(library+"closeAllWindows.ijm");

// Get directory 
Dialog.create("Directory");
Dialog.addDirectory("Choose the directory that contains the images","");
Dialog.addMessage("Note: the parent folder should contains SOI folder and ZOI folder");
Dialog.show();

imgDir = Dialog.getString();

// Run checkPriorAnalysis to check the presence and get folder directory
arg = runMacro(library+"checkPriorAnalysis.ijm", imgDir);
if (arg=="") exit;

argArray = split(arg, "||");

parentDir = argArray[0]+File.separator();
settingDir = argArray[1]+File.separator();
soiDir = argArray[2]+File.separator();
zoiDir = argArray[3]+File.separator();
quantifDir = argArray[4]+File.separator();

// Make colocalization folder in quantifDir if not present
if(!File.exists(quantifDir+"Colocalization")) File.makeDirectory(quantifDir+"Colocalization");
quantifDir = quantifDir+"Colocalization/";

imgArray = getFileList(imgDir);
soiArray = getFileList(soiDir); // Array of folder named with name of the image. In it .zip for each marker
zoiArray = getFileList(zoiDir); // Array of .zip for roiManager. One per image, named with name of the image

// Define channel that have to take into account in the analysis
/// Load general setting
open(settingDir+"/genSetting.csv");
print("");
print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
if (Table.columnExists("nameChannel")) {
	nameChannelArray = Table.getColumn("nameChannel");
	nameChannelArray = Array.deleteValue(nameChannelArray, "");
	print("Channel: ");
	Array.print(nameChannelArray);
	print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
	print("");
}

/// Define channel to use
falseArray = newArray(nameChannelArray.length);
falseArray = Array.fill(falseArray, false);
Dialog.create("Choose channel");
Dialog.addMessage("Choose channel to use for the colocalization analysis");
Dialog.addCheckboxGroup(nameChannelArray.length, 1, nameChannelArray, falseArray);
Dialog.show();

useChannelArray = newArray();
count = 0;
for (nchannel = 0; nchannel < nameChannelArray.length; nchannel++) {
	if (Dialog.getCheckbox() == 1) {
		useChannelArray[count] = nameChannelArray[nchannel];
		count++;
	}
}

print("Channel chosen for analysis: ");
Array.print(useChannelArray);
print("");

// Define channel of reference and overlap factors
Dialog.create("Choose channel of reference");
Dialog.addMessage("Choose a channel to use as reference channel:");
Dialog.addRadioButtonGroup("Channel", useChannelArray, useChannelArray.length, 1, useChannelArray[0]);
Dialog.addMessage("");
Dialog.addMessage("Define a percentage of overlapping above is considered as overlapping");
Dialog.addSlider("Overlaping factor", 0, 100, 75);
Dialog.show();

refChannel = Dialog.getRadioButton();
overlapF = Dialog.getNumber();
print("Channel of reference: " + refChannel);
print("Overlap factor: " + overlapF);

// Define non reference channel
nonRefChannelArray = newArray(nameChannelArray.length-1);
count = 0;
for (nChannel = 0; nChannel < nameChannelArray.length; nChannel++) {
	if (nameChannelArray[nChannel] != refChannel) {
		nonRefChannelArray[count] = useChannelArray[nChannel];
		count++;
		if (count == nonRefChannelArray.length) break;
	}
}

nonRefChannelArray = Array.sort(nonRefChannelArray);

print("Non-reference channel: ");
Array.print(nonRefChannelArray);
nonRefChannelStr = String.join(nonRefChannelArray, "_");

// Define all possible combinaison for colocalization
/// To avoid any problem can be caused by the name of the channel, channelName will be simplified using simple lettre
lettreArray= newArray(nonRefChannelArray.length);
for (i = 0; i < nonRefChannelArray.length; i++) {
	lettre = fromCharCode(65 + i);
	List.set(lettre, nonRefChannelArray[i]);
	lettreArray[i] = lettre;
}

/// Create all combinaison
	// For each lettre: 
	//   - Add the lettre
	//   - then add this lettre to all other value in the combiArray
nbrCombinaison = pow(2, nonRefChannelArray.length) - 1;
combiArray = newArray(nbrCombinaison); 
trueCombiArray = newArray(nbrCombinaison);
nCombi = 0;
nTrueCombi = 0;

for (ch = 0; ch < nonRefChannelArray.length; ch++) {
	nExisting = nCombi; // Keep the number of combinaison on which the the new lettre should be concatenate on.

	combiArray[nCombi] = lettreArray[ch];
	nCombi++;

	for (k = 0; k < nExisting; k++) { // For loop activated after the first channel A, allow to concatenate new lettre to previous combinaison.
		combiArray[nCombi] = combiArray[k] + "-" + lettreArray[ch];
		trueCombiArray[nTrueCombi] = combiArray[nCombi]; // To get only combinaison with more than one channel
		nCombi++;
		nTrueCombi++;
	}
}

// Recreate appropriate combinaison with true channel name
print("Number total of combinaison: " + nbrCombinaison);

channelCombiArray = newArray(combiArray.length);
for (i = 0; i < combiArray.length; i++) {
	channelCombiArray[i] = lettersToNames(combiArray[i]);
	print("Combinaison " + (i + 1) + ": " + channelCombiArray[i]);
}

trueChannelCombiArray = newArray(trueCombiArray.length);
for (i = 0; i < trueCombiArray.length; i++) {
	trueChannelCombiArray[i] = lettersToNames(trueCombiArray[i]);
}

function lettersToNames(combi) {
	// Transforme lettre to name channel according list
	letters = split(combi, "-");
	names = newArray(letters.length);
	for (k = 0; k < letters.length; k++) {
		names[k] = List.get(letters[k]);
	}
	return String.join(names, "-");
}
exit;
print("");
print("----------------------------------------------");

// Create colocalization table if not exist, else ask user what to do.
tableName = "Colocalization_"+nonRefChannelStr+"_in_"+refChannel;

if (File.exists(quantifDir+tableName)) {
	Dialog.create("WARNING");
	Dialog.addMessage("Note that a data set of the same analysis already exists");
	Dialog.addMessage("Dataset: " + tableName);
	Dialog.addMessage("Directory: " + quantifDir);
	Dialog.addMessage("If you continue, the dataset will be deleted");
	Dialog.addChoice("What do you want to do?", newArray("Continue", "Stop"));
	Dialog.show();
	
	if (Dialog.getChoice() == "Continue") {
		File.delete(quantifDir+tableName);
	} else {
		exit;
	}
}

Table.create(tableName);

///////// Start colocalization analysis //////////

setBatchMode("hide");
for (img = 0; img < imgArray.length; img++) {
	imgTitle = imgArray[img];
	imgName = replace(imgTitle, ".tiff|.tif", "");
	print("");
	print("----------------------------------------------");
	print("Image: " + imgTitle);
	zoiPresent = false;
	soiPresent = false;
	Array.print(soiArray);
	
	for (soi = 0; soi < soiArray.length; soi++) {
		print(soiArray[soi]);
		if (soiArray[soi].contains(imgTitle)) {
			soiPresent = true;
			print("SOI found");
			break;
		}
	}
	
	for (zoi = 0; zoi < zoiArray.length; zoi++) {
		if (zoiArray[zoi] == imgTitle+".zip") {
			zoiPresent = true;
			print("ZOI found");
			break;
		}
	}
	
	if (!soiPresent) {
		print("SOI not found for this image");
		continue;
	}
	if (!zoiPresent) {
		print("ZOI not found for this image");
		continue;
	}
	
	
	print("Get zone for each SOI...");
	// Create black image of the same dimension of the image
	open(imgDir+imgTitle);
	getDimensions(width, height, channels, slices, frames);
	close(imgTitle);
	newImage("blackImg", "8-bit black", width, height, 1);
	
	// Create color code for each zoi & Create zoiImg
	selectImage("blackImg");
	run("Duplicate...", "title=zoiImg");
	
	roiManager("open", zoiDir+imgTitle+".zip");
	zoiIdArray = newArray(roiManager("count"));
	
	for (zoi = 0; zoi < roiManager("count"); zoi++) {
		selectImage("zoiImg");
		color = 255-zoi;
		roiManager("select", zoi);
		zoiIdArray[zoi] = Roi.getName();
		List.set(color, zoiIdArray[zoi]);
		setForegroundColor(color, color, color);
		roiManager("Fill");
	}
	
	// Measure pixel value of the centroid of each roi of the refChannel
	run("Set Measurements...", "centroid redirect=None decimal=0");
	roiManager("reset");
	run("Clear Results");
	roiManager("open", soiDir+imgTitle+File.separator+refChannel+".zip");
	roiManager("measure");
	selectWindow("Results");
	nRefChannelROI = Table.size();
	xCol = Table.getColumn("X");
	yCol = Table.getColumn("Y");
	idArray = newArray(nRefChannelROI);
	zoneArray = newArray(nRefChannelROI);
	
	for (roi = 0; roi < nRefChannelROI; roi++) {
		x = xCol[roi];
		y = yCol[roi];
		toUnscaled(x, y);
		zoneArray[roi] = List.get(getPixel(floor(x), floor(y)));
		roiManager("select", roi);
		idArray[roi] = Roi.getName();
	}
	
	// Update Table
	print("Get zone done!");
	selectWindow(tableName);
	Table.setColumn("id", idArray);
	Table.setColumn("zone", zoneArray);
	Table.update();
	
	// Start to get colocalization events
	print("Start getting colocalization events");
	run("Set Measurements...", "area_fraction display redirect=None decimal=0");
	
	for (soi = 0; soi < nonRefChannelArray.length; soi++) {
		
		//Initialization: retrieve marker of interest, reinitialize colocArray, open SOI
		print("Initialization...");
		channel = nonRefChannelArray[soi];
		colocArray = newArray(nRefChannelROI);
		roiManager("reset");
		run("Clear Results");
		
		if (File.exists(soiDir+imgTitle+File.separator+channel+".zip")) {
			print("ROI.zip file for " + channel + " detected");
			roiManager("open", soiDir+imgTitle+File.separator+channel+".zip");
			
			// Make mask image
			print("Make mask image...");
			selectImage("blackImg");
			run("Duplicate...", "title=mask");
			setForegroundColor(255, 255, 255);
			roiManager("Fill");
			
			// Measure mask image using ROI from reference channel 
			print("Measure percentage of refChannel ROIs stained in white");
			roiManager("reset");
			roiManager("open", soiDir+imgTitle+File.separator+refChannel+".zip");
			roiManager("measure");
			selectWindow("Results");
			percAreaArray = Table.getColumn("%Area");
			
			// Define if there is colocalization according user threshold
			for (n = 0; n < percAreaArray.length; n++) {
				if (percAreaArray[n] >= overlapF) {
					colocArray[n]=1;
				} else {
					colocArray[n]=0;
				}
			}
			
		} else if (File.exists(soiDir+imgTitle+File.separator+channel+"_abs.txt")) {
			print("No SOI detected for " + channel);
			colocArray = Array.fill(colocArray, 0);
		}
		
		// Update Table
		selectWindow(tableName);
		Table.setColumn(channel, colocArray);
		Table.update();
		
		print("Colocalization " + refChannel + "-" + channel + " done!");
	}
	
	
}








