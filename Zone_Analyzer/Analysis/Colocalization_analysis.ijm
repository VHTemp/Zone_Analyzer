/**
 * @name        Colocalization_analysis
 * @location    Fiji/plugins/Zone_Analyzer/Analysis/
 * @description Script of the Zone Analyzer menu used to count, in each Zone Of Interest (ZOI), the Signals Of Interest
 *              (SOI) of a reference channel that colocalize with the SOI of the other channels.
 *                - Each SOI (ROI) of the reference channel is assigned to the zone that contains its centroid.
 *                - A SOI of the reference channel colocalizes with a channel if at least <overlap factor> % of its
 *                  area is covered by the SOI of this channel.
 *                - Second level: a SOI colocalizes with a combination of channels (e.g. GFP-RFP) if it colocalizes
 *                  with each channel of the combination.
 *              Note: the zones must not overlap; channel names should not contain "-" (used in the combinations).
 *
 * @usage       Plugins > Zone Analyzer > Analysis > Colocalization analysis
 *                1. Choose the folder containing the images.
 *                2. Choose the ZOI (if several), the channels, the reference channel and the overlap factor.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      Quantification/colocalization/Colocalization_<channels>_in_<reference>.csv : one row per SOI of the
 *              reference channel (image, id, zone, 1/0 for each channel and each combination)
 *              Quantification/colocalization/Resum_Colocalization_<channels>_in_<reference>.csv : number of
 *              colocalization events per image, combination and zone
 *              Colocalization/<image>/<combination>_in_<reference>.zip : SOI of the reference channel that colocalize
 *              with the channel or combination of channels (or <combination>_in_<reference>_abs.txt if none),
 *              used by Segmentation_Viewer
 *              za_setting/Colocalization/Colocalization_<channels>_in_<reference>_setting.csv : settings used
 *              (reference channel, channels, overlap factor, date)
 *              HOW_TO_CITE.txt
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Working directory
//    2.2 Colocalization settings
//    2.3 Combinations of channels
//    2.4 Colocalization analysis of each image
//    2.5 Save the tables and the settings
// 3. Functions

var macroNameStr = "Colocalization_analysis"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;
var imgDir, parentDir, settingDir, soiDir, zoiDir, quantifDir, colocDir, settingColocDir;
var imgArray, useChannelArray, refChannel, nonRefChannelArray, overlapFactorNum;
var channelCombiArray, trueChannelCombiArray, tableNameStr;

macro "Colocalization_analysis" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	retStr = runMacro(coreDir + "setupEnvironment.ijm", "Colocalization analysis");
	print("call: Colocalization_analysis");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Working directory
	askWorkingDirectory();
	initializeWorkingDirectory();

	//------------------------------------------------------------
	// 2.2 Colocalization settings (channels, reference channel, overlap factor)
	setColocSetting();

	//------------------------------------------------------------
	// 2.3 Combinations of the non-reference channels
	makeCombination();
	makeColocTable();

	//------------------------------------------------------------
	// 2.4 Colocalization analysis of each image
	setBatchMode(true);
	detailRowInt = 0; // rows of the detailed table (one row per SOI of the reference channel)
	resumRowInt = 0;  // rows of the summary table (one row per image, combination and zone)

	for (i = 0; i < imgArray.length; i++) {
		imgTitle = imgArray[i];
		print("");
		print("----------------------------------------------");
		print("Image: " + imgTitle);
		imgSoiDir = soiDir + imgTitle + "/";
		zoiPath = zoiDir + imgTitle + ".zip";
		if (!File.isDirectory(imgSoiDir)) {
			print("SOI not found for this image");
			continue;
		}
		if (!File.exists(zoiPath)) {
			print("ZOI not found for this image");
			continue;
		}
		refZipPath = getSoiZipPath(imgSoiDir, refChannel);
		if (refZipPath == "") {
			print("No SOI of the reference channel " + refChannel + " for this image");
			continue;
		}

		// Black image of the same dimensions as the image
		print("Get the zone of each SOI...");
		// Note: in batch mode, an image opened by another macro (runMacro) cannot be selected: open() is used here
		open(imgDir + imgTitle);
		selectImage(imgTitle);
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		close(imgTitle);
		newImage("blackImg", "8-bit black", widthInt, heightInt, 1);

		// Image of the zones: each zone is filled with its own gray value (255, 254, ...)
		selectImage("blackImg");
		run("Duplicate...", "title=zoiImg");
		roiManager("reset");
		roiManager("open", zoiPath);
		zoneNameArray = newArray(roiManager("count"));
		List.clear();
		for (z = 0; z < roiManager("count"); z++) {
			selectImage("zoiImg");
			colorInt = 255 - z;
			roiManager("select", z);
			zoneNameArray[z] = RoiManager.getName(z);
			List.set("" + colorInt, zoneNameArray[z]);
			setForegroundColor(colorInt, colorInt, colorInt);
			roiManager("Fill");
		}
		roiManager("deselect");
		run("Select None");

		// Zone of each SOI of the reference channel: gray value of zoiImg at its centroid
		run("Set Measurements...", "centroid redirect=None decimal=3");
		roiManager("reset");
		run("Clear Results");
		roiManager("open", refZipPath);
		selectImage("zoiImg");
		roiManager("deselect");
		roiManager("Measure");
		refCountInt = roiManager("count");
		firstRowInt = detailRowInt;
		for (r = 0; r < refCountInt; r++) {
			xInt = floor(getResult("X", r));
			yInt = floor(getResult("Y", r));
			selectImage("zoiImg");
			pixelValueInt = getPixel(xInt, yInt);
			zoneStr = "none"; // centroid outside all the zones
			if (pixelValueInt > 0) zoneStr = List.get("" + pixelValueInt);
			idStr = RoiManager.getName(r);
			Table.set("image", detailRowInt, imgTitle, tableNameStr);
			Table.set("id", detailRowInt, idStr, tableNameStr);
			Table.set("zone", detailRowInt, zoneStr, tableNameStr);
			detailRowInt++;
		}
		run("Clear Results");
		print("Get zone done! " + refCountInt + " SOI of " + refChannel);

		// First level: colocalization with each non-reference channel
		print("Start getting the colocalization events");
		run("Set Measurements...", "area_fraction redirect=None decimal=3");
		for (c = 0; c < nonRefChannelArray.length; c++) {
			channel = nonRefChannelArray[c];
			channelZipPath = getSoiZipPath(imgSoiDir, channel);
			roiManager("reset");
			run("Clear Results");

			if (channelZipPath != "") {
				print("SOI of " + channel + " found");
				// Mask image: SOI of the channel filled in white
				close("mask");
				selectImage("blackImg");
				run("Duplicate...", "title=mask");
				roiManager("open", channelZipPath);
				selectImage("mask");
				setForegroundColor(255, 255, 255);
				roiManager("deselect");
				roiManager("Fill");

				// Percentage of each SOI of the reference channel covered by the channel
				roiManager("reset");
				roiManager("open", refZipPath);
				selectImage("mask");
				roiManager("deselect");
				roiManager("Measure");
				for (r = 0; r < refCountInt; r++) {
					colocInt = 0;
					if (getResult("%Area", r) >= overlapFactorNum) colocInt = 1;
					Table.set(channel, firstRowInt + r, colocInt, tableNameStr);
				}
				close("mask");
			} else {
				print("No SOI of " + channel + " for this image");
				for (r = 0; r < refCountInt; r++) {
					Table.set(channel, firstRowInt + r, 0, tableNameStr);
				}
			}
			print("Colocalization " + refChannel + "-" + channel + " done!");
		}

		// Second level: colocalization with combinations of channels (1 if colocalization with each channel)
		print("Start the second level of colocalization...");
		for (k = 0; k < trueChannelCombiArray.length; k++) {
			combiStr = trueChannelCombiArray[k];
			for (r = 0; r < refCountInt; r++) {
				colocInt = 1;
				for (c = 0; c < nonRefChannelArray.length; c++) {
					if (isChannelInCombination(nonRefChannelArray[c], combiStr)) {
						if (Table.get(nonRefChannelArray[c], firstRowInt + r, tableNameStr) == 0) colocInt = 0;
					}
				}
				Table.set(combiStr, firstRowInt + r, colocInt, tableNameStr);
			}
		}
		print("Second level of colocalization done!");

		// ROIs of the SOI of the reference channel that colocalize (checked with Segmentation_Viewer)
		saveColocRois(imgTitle, refZipPath, firstRowInt, refCountInt);

		// Summary: number of colocalization events per combination and zone
		for (k = 0; k < channelCombiArray.length; k++) {
			combiStr = channelCombiArray[k];
			for (z = 0; z < zoneNameArray.length; z++) {
				countInt = 0;
				for (r = 0; r < refCountInt; r++) {
					if (Table.getString("zone", firstRowInt + r, tableNameStr) == zoneNameArray[z]) {
						countInt = countInt + Table.get(combiStr, firstRowInt + r, tableNameStr);
					}
				}
				resumTableStr = "Resum_" + tableNameStr;
				Table.set("image", resumRowInt, imgTitle, resumTableStr);
				Table.set("combination", resumRowInt, combiStr, resumTableStr);
				Table.set("zone", resumRowInt, zoneNameArray[z], resumTableStr);
				Table.set("count", resumRowInt, countInt, resumTableStr);
				resumRowInt++;
			}
		}

		close("zoiImg");
		close("blackImg");
		roiManager("reset");
	}
	setBatchMode(false);

	//------------------------------------------------------------
	// 2.5 Save the tables and the settings
	if (detailRowInt == 0) stopMacro("No image could be analyzed (no image with ZOI and SOI of the reference channel).");
	saveColocSetting();
	Table.update(tableNameStr);
	Table.save(quantifDir + tableNameStr, tableNameStr);
	Table.update("Resum_" + tableNameStr);
	Table.save(quantifDir + "Resum_" + tableNameStr, "Resum_" + tableNameStr);
	print("Colocalization tables saved in " + quantifDir);
	print("Name of the tables: " + tableNameStr + " and Resum_" + tableNameStr);

	runMacro(utilsDir + "closeAllWindows.ijm");
	showMessage("Zone Analyzer", "Colocalization analysis done!\nThe tables are in:\n" + quantifDir +
				"\n \nThe SOI that colocalize are in:\n" + colocDir);

	//===========================================================//
	// 3. Functions

	function askWorkingDirectory() {
		// Get the folder containing the images
		Dialog.create("Directory");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addDirectory("Choose the folder containing the images:", "");
		Dialog.addMessage("Note: the parent folder should contain the SOI folder and the ZOI folder.");
		Dialog.show();
		imgDir = Dialog.getString();
		if (imgDir == "") stopMacro("Please select the folder containing the images.");
		if (!endsWith(imgDir, "/") && !endsWith(imgDir, "\\")) imgDir = imgDir + "/";
	}

	function initializeWorkingDirectory() {
		// Check the working directory (required files and folders) with checkPriorAnalysis, and get the folders
		retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||Colocalization_analysis||imagej");
		if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
		retStr = runMacro(utilsDir + "checkPriorAnalysis.ijm", imgDir);
		if (isStopRequested(retStr)) stopFromCalledMacro(retStr);
		dirArray = split(retStr, "(\\|\\|)");
		parentDir = dirArray[0];
		settingDir = dirArray[1];
		soiDir = dirArray[2];
		zoiDir = dirArray[3];
		quantifDir = runMacro(utilsDir + "ensureDirectory.ijm", "colocalization||" + dirArray[4]);
		colocDir = runMacro(utilsDir + "ensureDirectory.ijm", "Colocalization||" + parentDir);
		settingColocDir = runMacro(utilsDir + "ensureDirectory.ijm", "Colocalization||" + settingDir);
		imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
	}

	function setColocSetting() {
		// Channels used for the analysis, reference channel and overlap factor
		soiNameListStr = runMacro(utilsDir + "getSoiNameList.ijm", soiDir);
		if (soiNameListStr == "") stopMacro("No SOI found in " + soiDir);
		soiNameArray = split(soiNameListStr, "(\\|\\|)");
		falseArray = newArray(soiNameArray.length);

		Dialog.create("Choose The Channels");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Choose the channels (SOI) to use for the colocalization analysis:");
		Dialog.addCheckboxGroup(soiNameArray.length, 1, soiNameArray, falseArray);
		Dialog.show();
		useChannelArray = newArray();
		countInt = 0;
		for (c = 0; c < soiNameArray.length; c++) {
			if (Dialog.getCheckbox()) {
				useChannelArray[countInt] = soiNameArray[c];
				countInt++;
			}
		}
		if (countInt < 2) stopMacro("Please choose at least two channels (the reference channel and another channel).");
		print("Channels chosen for the analysis: ");
		Array.print(useChannelArray);

		// Reference channel and overlap factor
		Dialog.create("Choose The Reference Channel");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Choose the reference channel:");
		Dialog.addRadioButtonGroup("Channel", useChannelArray, useChannelArray.length, 1, useChannelArray[0]);
		Dialog.addMessage("");
		Dialog.addMessage("Percentage of the area of a SOI of the reference channel that must be covered");
		Dialog.addMessage("by another channel to consider that they colocalize:");
		Dialog.addSlider("Overlap factor (%)", 0, 100, 75);
		Dialog.show();
		refChannel = Dialog.getRadioButton();
		overlapFactorNum = Dialog.getNumber();
		print("Reference channel: " + refChannel);
		print("Overlap factor: " + overlapFactorNum);

		// Non-reference channels (alphabetical order)
		nonRefChannelArray = newArray();
		countInt = 0;
		for (c = 0; c < useChannelArray.length; c++) {
			if (useChannelArray[c] != refChannel) {
				nonRefChannelArray[countInt] = useChannelArray[c];
				countInt++;
			}
		}
		nonRefChannelArray = Array.sort(nonRefChannelArray);
		print("Non-reference channels: ");
		Array.print(nonRefChannelArray);
	}

	function makeCombination() {
		// All combinations of the non-reference channels (see utils/makeCombination.ijm).
		// trueChannelCombiArray contains only the combinations of several channels (second level).
		combinationStr = runMacro(utilsDir + "makeCombination.ijm", String.join(useChannelArray, ",") + "||" + refChannel);
		channelCombiArray = split(combinationStr, "(\\|\\|)");
		trueChannelCombiArray = newArray();
		countInt = 0;
		for (k = 0; k < channelCombiArray.length; k++) {
			isSingleChannel = 0;
			for (c = 0; c < nonRefChannelArray.length; c++) {
				if (channelCombiArray[k] == nonRefChannelArray[c]) isSingleChannel = 1;
			}
			if (!isSingleChannel) {
				trueChannelCombiArray[countInt] = channelCombiArray[k];
				countInt++;
			}
		}
		print("Number of combinations: " + channelCombiArray.length);
		print("----------------------------------------------");
	}

	function makeColocTable() {
		// Create the colocalization tables. If they already exist, ask the user what to do.
		tableNameStr = "Colocalization_" + String.join(nonRefChannelArray, "_") + "_in_" + refChannel + ".csv";
		if (File.exists(quantifDir + tableNameStr)) {
			Dialog.create("Warning");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("A dataset of the same analysis already exists.");
			Dialog.addMessage("Dataset: " + tableNameStr);
			Dialog.addMessage("Directory: " + quantifDir);
			Dialog.addMessage("If you continue, the dataset will be replaced.");
			Dialog.addChoice("What do you want to do?", newArray("Continue", "Stop Macro"));
			Dialog.show();
			if (toLowerCase(Dialog.getChoice()) != "continue") stopMacro("");
		}
		close(tableNameStr);
		close("Resum_" + tableNameStr);
		Table.create(tableNameStr);
		Table.create("Resum_" + tableNameStr);
	}

	function saveColocRois(imgTitle, refZipPath, firstRowInt, refCountInt) {
		// For each channel and combination of channels, save the SOI of the reference channel that colocalize:
		// Colocalization/<image>/<combination>_in_<reference>.zip, or <combination>_in_<reference>_abs.txt if none
		// Note: no runMacro here: a called macro that ends with "return" stops the batch mode of this macro
		imgColocDir = colocDir + imgTitle + "/";
		if (!File.isDirectory(imgColocDir)) File.makeDirectory(imgColocDir);
		selectImage("blackImg");
		roiManager("reset");
		roiManager("open", refZipPath);
		for (k = 0; k < channelCombiArray.length; k++) {
			combiStr = channelCombiArray[k];
			nameStr = combiStr + "_in_" + refChannel;
			indexArray = newArray();
			countInt = 0;
			for (r = 0; r < refCountInt; r++) {
				if (Table.get(combiStr, firstRowInt + r, tableNameStr) == 1) {
					indexArray[countInt] = r;
					countInt++;
				}
			}
			if (countInt == 0) {
				File.saveString("", imgColocDir + nameStr + "_abs.txt");
				if (File.exists(imgColocDir + nameStr + ".zip")) File.delete(imgColocDir + nameStr + ".zip");
			} else {
				roiManager("select", indexArray);
				roiManager("save selected", imgColocDir + nameStr + ".zip");
				roiManager("deselect");
				if (File.exists(imgColocDir + nameStr + "_abs.txt")) File.delete(imgColocDir + nameStr + "_abs.txt");
			}
		}
		roiManager("reset");
		run("Select None");
		print("SOI that colocalize saved in " + imgColocDir);
	}

	function saveColocSetting() {
		// Save the settings of the analysis in za_setting/Colocalization/ (one file per analysis)
		settingTableStr = substring(tableNameStr, 0, lengthOf(tableNameStr) - 4) + "_setting.csv";
		getDateAndTime(yearInt, monthInt, dayOfWeekInt, dayOfMonthInt, hourInt, minuteInt, secondInt, msecInt);
		dateStr = "" + yearInt + "-" + IJ.pad(monthInt + 1, 2) + "-" + IJ.pad(dayOfMonthInt, 2) + " " + IJ.pad(hourInt, 2) + ":" + IJ.pad(minuteInt, 2);
		close(settingTableStr);
		Table.create(settingTableStr);
		Table.set("referenceChannel", 0, refChannel);
		Table.set("channels", 0, String.join(nonRefChannelArray, "-"));
		Table.set("overlapFactor", 0, overlapFactorNum);
		Table.set("date", 0, dateStr);
		Table.update(settingTableStr);
		Table.save(settingColocDir + settingTableStr, settingTableStr);
		close(settingTableStr);
		print("Settings saved in " + settingColocDir + settingTableStr);
	}

	function getSoiZipPath(imgSoiDir, soiNameStr) {
		// Path of the SOI file of an image (<name>.zip, or __<name>.zip saved by previous versions of the RGB script),
		// or "" if there is no SOI (no file, or <name>_abs.txt = absence of signal)
		zipPath = imgSoiDir + soiNameStr + ".zip";
		if (File.exists(zipPath)) return zipPath;
		zipPath = imgSoiDir + "__" + soiNameStr + ".zip";
		if (File.exists(zipPath)) return zipPath;
		return "";
	}

	function isChannelInCombination(channel, combiStr) {
		// 1 if the channel is one of the channels of the combination (channels separated by "-")
		combiChannelArray = split(combiStr, "-");
		for (j = 0; j < combiChannelArray.length; j++) {
			if (combiChannelArray[j] == channel) return 1;
		}
		return 0;
	}

	function isStopRequested(retStr) {
		// 1 if a called macro was stopped by the user or aborted
		if (retStr == "stop macro" || retStr == "[aborted]") return 1;
		return 0;
	}

	function stopFromCalledMacro(retStr) {
		// "stop macro": stopped by the user -> close everything. "[aborted]": error or cancelled dialog -> windows left open.
		if (retStr == "[aborted]") {
			setBatchMode("exit and display");
			print("Colocalization analysis stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		print("Colocalization_analysis stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}
}
