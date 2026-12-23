/**
 * @name        Colocalization_analysis
 * @location    Fiji/plugins/Zone_Analyzer/Analysis/
 * @description Script of the Zone Analyzer menu used to count, in each Zone Of Interest (ZOI), the Signals Of Interest
 *              (SOI) of a reference channel that colocalize with the SOI of the other channels.
 *                - Each SOI (ROI) of the reference channel is assigned to the zone that contains its centroid.
 *                - A SOI of the reference channel colocalizes with a channel if at least <overlap factor> % of its
 *                  area is covered by the SOI of this channel. Each channel has its own overlap factor.
 *                - Second level: a SOI colocalizes with a combination of channels (e.g. GFP-RFP) if it colocalizes
 *                  with each channel of the combination.
 *              The overlap factor of each channel is chosen on an image shown in 3 synchronized windows (merge of the
 *              reference channel and the channel, reference channel, channel): the outline of each SOI of the reference
 *              channel has the color of its class of overlap (21 classes: less than 1 %, 1 to 5 %, then every 5 %),
 *              overlap = percentage of its area covered by the channel (legend with the histogram of the percentages in
 *              a window below the images). The status bar shows the class of the SOI under the cursor, and a
 *              double-click on a SOI sets the overlap factor to the minimum of its class (see utils/pickOverlapClass).
 *              Each window has 2 slices, the second one is the image without SOI. First slice: merge: SOI of the reference
 *              channel (color of their class, only from 1 % of overlap); reference channel: its SOI (orange); channel:
 *              its SOI (orange).
 *              Image shown for a SOI: the channel of the same name in gray; for a SOI that is not a channel (Weka class,
 *              SOI of StarDist), the channel it comes from in gray (za_setting/SOI/soi_channel.csv, asked to the user if
 *              the SOI is not in it); for a SOI that comes from several channels ("none") or a SOI of an RGB image, the
 *              image in color, only inside the SOI (black elsewhere).
 *              Name of a combination: names of its channels separated by "-", in alphabetical order (e.g. GFP-RFP).
 *              The channels of a combination are never read from its name: names of SOI with "-" can be used.
 *              Note: the zones must not overlap.
 *
 * @usage       Plugins > Zone Analyzer > Analysis > Colocalization analysis
 *                1. Choose the folder containing the images.
 *                2. Choose the ZOI (if several), the channels and the reference channel (and the channel each SOI comes
 *                   from, for the SOI that are not channels and not in za_setting/SOI/soi_channel.csv).
 *                3. For each channel, check on an image the percentage of the area of the SOI of the reference
 *                   channel covered by the channel, and choose the overlap factor of the channel
 *                   (or use the overlap factors saved by a previous run of the same analysis).
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      Quantification/colocalization/Colocalization_<channels>_in_<reference>.csv : one row per SOI of the
 *              reference channel (image, id, zone, 1/0 for each channel and each combination)
 *              Quantification/colocalization/Resum_Colocalization_<channels>_in_<reference>.csv : number of
 *              colocalization events per image, combination and zone (count), number of SOI of the reference channel
 *              in the zone (count_<reference>) and percentage of them that colocalize (Percentage)
 *              Colocalization/<image>/<combination>_in_<reference>.zip : SOI of the reference channel that colocalize
 *              with the channel or combination of channels (or <combination>_in_<reference>_abs.txt if none),
 *              used by Segmentation_Viewer
 *              za_setting/Colocalization/Colocalization_<channels>_in_<reference>_setting.csv : settings used,
 *              one row per channel (reference channel, channel, overlap factor, date)
 *              za_setting/SOI/soi_channel.csv : channel each SOI comes from, for the SOI chosen by the user
 *              (see utils/soiChannel)
 *              how_to_cite.txt
 *              analysis_report.md : entry of the analysis (versions, parameters, overlap factors, result)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Working directory
//    2.2 Colocalization settings (channels, reference channel, channel of the SOI that are not channels)
//    2.3 Combinations of channels
//    2.4 Overlap factor of each channel
//    2.5 Colocalization analysis of each image
//    2.6 Save the tables
// 3. Functions
//    3.1 Working directory and settings
//    3.2 Overlap factor of each channel
//    3.3 Colocalization
//    3.4 Tools
//    3.5 Analysis report

var macroNameStr = "Colocalization_analysis"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;
var imgDir, parentDir, settingDir, soiDir, zoiDir, quantifDir, colocDir, settingColocDir;
var imgArray, nameChannelArray, colorChannelArray;
var useChannelArray, refChannel, nonRefChannelArray, overlapFactorArray; // overlapFactorArray[c]: nonRefChannelArray[c]
var linkSoiArray, linkChannelArray; // SOI that are not channels and their channel (soi_channel.csv; "none": several channels)
var channelCombiArray, trueChannelCombiArray, tableNameStr;
var trueCombiMaskArray; // channels of trueChannelCombiArray[k]: bit c of trueCombiMaskArray[k] = 1 if nonRefChannelArray[c] is in it
var reportParentDir = "";   // analysis report: project folder ("" when no entry is open)
var reportDoneInt, reportTotalInt, reportStartTimeNum; // analysis report: images processed, images to process, start (ms)
var reportCountLabelStr = "Images analyzed"; // analysis report: label of the number of images processed
var reportResultStr = "";   // analysis report: other results ("||name||value||...")
var reportPixelUnitArray, reportPixelRefWArray, reportPixelRefHArray; // analysis report: groups of pixel sizes (unit, reference size)
var reportPixelMinWArray, reportPixelMaxWArray, reportPixelMinHArray, reportPixelMaxHArray; // analysis report: range of each group
var reportPixelSquareArray, reportPixelCountArray, reportPixelImagesArray; // analysis report: square pixels, number and names of images
var reportPixelUnitStr = "";  // analysis report: unit of the current image ("" = not read, see readReportPixelSize)
var reportPixelWidthNum, reportPixelHeightNum; // analysis report: pixel size of the current image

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
	loadGeneralSetting();

	//------------------------------------------------------------
	// 2.2 Colocalization settings (channels, reference channel, channel of the SOI that are not channels)
	setColocSetting();
	linkSoiToChannels();

	//------------------------------------------------------------
	// 2.3 Combinations of the non-reference channels
	makeCombination();
	makeColocTable();

	//------------------------------------------------------------
	// 2.4 Overlap factor of each channel (checked on an image), saved at once in za_setting/Colocalization/
	setOverlapFactors();
	saveColocSetting();

	// Analysis report: parameters and settings of the analysis
	nonRefLogStr = String.join(nonRefChannelArray, ", ");
	combiLogStr = String.join(channelCombiArray, ", ");
	zoiLogStr = File.getName(zoiDir);
	paramStr = "Channel of reference||" + refChannel + "||Other channels||" + nonRefLogStr + "||Channels and combinations||" + combiLogStr +
			   "||ZOI||" + zoiLogStr + " (`ZOI/" + zoiLogStr + "/`)" +
			   "||Rule||a SOI of the reference channel colocalizes with a channel when at least the overlap factor of the channel " +
			   "(% of its area) is covered by the SOI of this channel; zone = zone containing its centroid" +
			   "||Tables||`Quantification/colocalization/" + tableNameStr + "` and `Resum_" + tableNameStr + "`" +
			   "||SOI that colocalize||`Colocalization/<image>/<combination>_in_" + refChannel + ".zip`";
	startAnalysisReport(imgDir, "Analysis - Colocalization analysis", "imagej", imgArray.length, paramStr);
	settingTableStr = getSettingTableName();
	addReportSetting("Overlapping factors", settingColocDir + settingTableStr, "channel", "-");
	linkSoiLogStr = String.join(linkSoiArray, ",");
	if (linkSoiArray.length > 0) addReportSetting("Channel of the SOI that are not channels", settingDir + "SOI/soi_channel.csv", "soiName", linkSoiLogStr);
	skippedStr = "";

	//------------------------------------------------------------
	// 2.5 Colocalization analysis of each image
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
			skippedStr = addSkippedImage(skippedStr, imgTitle, "no SOI");
			continue;
		}
		if (!File.exists(zoiPath)) {
			print("ZOI not found for this image");
			skippedStr = addSkippedImage(skippedStr, imgTitle, "no ZOI");
			continue;
		}
		refZipPath = getSoiZipPath(imgSoiDir, refChannel);
		if (refZipPath == "") {
			print("No SOI of the reference channel " + refChannel + " for this image");
			skippedStr = addSkippedImage(skippedStr, imgTitle, "no SOI of " + refChannel);
			continue;
		}

		// Black image of the same dimensions as the image
		print("Get the zone of each SOI...");
		// Note: in batch mode, an image opened by another macro (runMacro) cannot be selected: open() is used here
		open(imgDir + imgTitle);
		selectImage(imgTitle);
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		readReportPixelSize(); // analysis report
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

		// First level: colocalization with each non-reference channel (overlap factor of the channel)
		print("Start getting the colocalization events");
		for (c = 0; c < nonRefChannelArray.length; c++) {
			channel = nonRefChannelArray[c];
			channelZipPath = getSoiZipPath(imgSoiDir, channel);
			roiManager("reset");
			run("Clear Results");

			if (channelZipPath != "") {
				print("SOI of " + channel + " found (overlap factor: " + overlapFactorArray[c] + " %)");
				// Percentage of the area of each SOI of the reference channel covered by the channel (Results table)
				measureCoveredArea(channelZipPath, refZipPath, widthInt, heightInt);
				for (r = 0; r < refCountInt; r++) {
					colocInt = 0;
					if (getResult("%Area", r) >= overlapFactorArray[c]) colocInt = 1;
					Table.set(channel, firstRowInt + r, colocInt, tableNameStr);
				}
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
					if (isChannelInCombination(c, trueCombiMaskArray[k])) {
						if (Table.get(nonRefChannelArray[c], firstRowInt + r, tableNameStr) == 0) colocInt = 0;
					}
				}
				Table.set(combiStr, firstRowInt + r, colocInt, tableNameStr);
			}
		}
		print("Second level of colocalization done!");

		// ROIs of the SOI of the reference channel that colocalize (checked with Segmentation_Viewer)
		saveColocRois(imgTitle, refZipPath, firstRowInt, refCountInt);

		// Summary: number of colocalization events per combination and zone, and number of SOI of the reference
		// channel in the zone (count_<reference>; the percentage is computed when the table is saved, see 2.6)
		for (k = 0; k < channelCombiArray.length; k++) {
			combiStr = channelCombiArray[k];
			for (z = 0; z < zoneNameArray.length; z++) {
				countInt = 0;
				refZoneCountInt = 0;
				for (r = 0; r < refCountInt; r++) {
					if (Table.getString("zone", firstRowInt + r, tableNameStr) == zoneNameArray[z]) {
						countInt = countInt + Table.get(combiStr, firstRowInt + r, tableNameStr);
						refZoneCountInt++;
					}
				}
				resumTableStr = "Resum_" + tableNameStr;
				Table.set("image", resumRowInt, imgTitle, resumTableStr);
				Table.set("combination", resumRowInt, combiStr, resumTableStr);
				Table.set("zone", resumRowInt, zoneNameArray[z], resumTableStr);
				Table.set("count", resumRowInt, countInt, resumTableStr);
				Table.set("count_" + refChannel, resumRowInt, refZoneCountInt, resumTableStr);
				resumRowInt++;
			}
		}

		close("zoiImg");
		close("blackImg");
		roiManager("reset");
		reportDoneInt++;
		addReportPixelSize(imgTitle);
	}
	setBatchMode(false);
	if (skippedStr != "") reportResultStr = "||Images skipped||" + skippedStr;

	//------------------------------------------------------------
	// 2.6 Save the tables (the settings were saved in 2.4)
	if (detailRowInt == 0) stopMacro("No image could be analyzed (no image with ZOI and SOI of the reference channel).");
	Table.update(tableNameStr);
	Table.save(quantifDir + tableNameStr, tableNameStr);

	// Percentage of the SOI of the reference channel that colocalize, per row of the summary table:
	// (count / count_<reference>) * 100. NaN when the zone contains no SOI of the reference channel.
	resumTableStr = "Resum_" + tableNameStr;
	countArray = Table.getColumn("count", resumTableStr);
	refZoneCountArray = Table.getColumn("count_" + refChannel, resumTableStr);
	percentageArray = newArray(countArray.length);
	for (r = 0; r < countArray.length; r++) {
		if (refZoneCountArray[r] > 0) percentageArray[r] = (countArray[r] / refZoneCountArray[r]) * 100;
		else percentageArray[r] = NaN;
	}
	Table.setColumn("Percentage", percentageArray, resumTableStr);

	Table.update("Resum_" + tableNameStr);
	Table.save(quantifDir + "Resum_" + tableNameStr, "Resum_" + tableNameStr);
	print("Colocalization tables saved in " + quantifDir);
	print("Name of the tables: " + tableNameStr + " and Resum_" + tableNameStr);

	endAnalysisReport("completed");
	runMacro(utilsDir + "closeAllWindows.ijm");
	showMessage("Zone Analyzer", "Colocalization analysis done!\nThe tables are in:\n" + quantifDir +
				"\n \nThe SOI that colocalize are in:\n" + colocDir);

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Working directory and settings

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

	function loadGeneralSetting() {
		// Names and colors (LUT) of the channels (general_setting.csv), used to show the images when the overlap
		// factors are checked. Without general_setting.csv, the channels are shown in gray.
		nameChannelArray = newArray();
		colorChannelArray = newArray();
		if (!File.exists(settingDir + "general_setting.csv")) {
			print("general_setting.csv not found in " + settingDir + ": the channels will be shown in gray");
			return;
		}
		close("general_setting.csv");
		Table.open(settingDir + "general_setting.csv");
		if (!Table.columnExists("nameChannel", "general_setting.csv")) stopMacro("general_setting.csv is corrupted:\n" + settingDir);
		nameChannelArray = Table.getColumn("nameChannel", "general_setting.csv");
		nameChannelArray = Array.deleteValue(nameChannelArray, "");
		colorChannelArray = newArray(nameChannelArray.length);
		for (c = 0; c < nameChannelArray.length; c++) {
			colorChannelArray[c] = "Grays";
		}
		if (Table.columnExists("colorChannel", "general_setting.csv")) {
			for (c = 0; c < nameChannelArray.length; c++) {
				colorChannelArray[c] = Table.getString("colorChannel", c, "general_setting.csv");
			}
		}
		close("general_setting.csv");
		print("Channels of the images: ");
		Array.print(nameChannelArray);
	}

	function setColocSetting() {
		// Channels used for the analysis and reference channel (the overlap factors are defined later, see setOverlapFactors)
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

		// Reference channel
		Dialog.create("Choose The Reference Channel");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Choose the reference channel:");
		Dialog.addRadioButtonGroup("Channel", useChannelArray, useChannelArray.length, 1, useChannelArray[0]);
		Dialog.addMessage("");
		Dialog.addMessage("The overlap factor of each other channel is chosen in the next step, on an image.");
		Dialog.show();
		refChannel = Dialog.getRadioButton();
		print("Reference channel: " + refChannel);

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

	function linkSoiToChannels() {
		// Channel each chosen SOI comes from, for the SOI that are not channels of the images (Weka class, SOI of
		// StarDist): read in za_setting/SOI/soi_channel.csv (see utils/soiChannel). Its gray image is shown when the
		// overlap factors are checked. The user chooses the channel of the SOI that are not in the table (saved in the
		// table). "none": the SOI does not come from one channel (its image is shown in color, only inside the SOI).
		// RGB images: nothing to link (the image of each SOI is shown in color, only inside the SOI).
		linkSoiArray = newArray();
		linkChannelArray = newArray();
		if (nameChannelArray.length == 0) return;
		if (nameChannelArray[0] == "RGB") return;
		missingArray = newArray();
		for (k = 0; k < useChannelArray.length; k++) {
			soiNameStr = useChannelArray[k];
			if (isChannelName(soiNameStr)) continue;
			linkedChannelStr = runMacro(utilsDir + "soiChannel.ijm", "get||" + settingDir + "||" + soiNameStr);
			if (linkedChannelStr == "") {
				missingArray[missingArray.length] = soiNameStr;
			} else {
				linkSoiArray[linkSoiArray.length] = soiNameStr;
				linkChannelArray[linkChannelArray.length] = linkedChannelStr;
			}
		}

		// SOI not in the table: the user chooses their channel (default: <channel> for a SOI <channel>_StarDist)
		if (missingArray.length > 0) {
			noneStr = "None (several channels)";
			choiceArray = Array.concat(nameChannelArray, noneStr);
			defaultArray = newArray(missingArray.length);
			for (k = 0; k < missingArray.length; k++) {
				defaultArray[k] = noneStr;
				for (c = 0; c < nameChannelArray.length; c++) {
					if (missingArray[k] == nameChannelArray[c] + "_StarDist") defaultArray[k] = nameChannelArray[c];
				}
			}

			Dialog.create("Channel Of The SOI");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("These SOI are not channels of the images (Weka class, SOI of StarDist...).\n" +
							  "Choose the channel each SOI comes from: its image in gray is shown to check the overlap factors.");
			for (k = 0; k < missingArray.length; k++) {
				Dialog.addChoice(missingArray[k] + ":", choiceArray, defaultArray[k]);
			}
			Dialog.addMessage("None: the SOI does not come from one channel (e.g. Weka model trained on several channels):\n" +
							  "the image is shown in color, only inside the SOI.\n" +
							  "The choice is saved in za_setting/SOI/soi_channel.csv.");
			Dialog.show();
			for (k = 0; k < missingArray.length; k++) {
				linkedChannelStr = Dialog.getChoice();
				if (linkedChannelStr == noneStr) linkedChannelStr = "none";
				retStr = runMacro(utilsDir + "soiChannel.ijm", "set||" + settingDir + "||" + missingArray[k] + "||" + linkedChannelStr + "||Colocalization analysis (user)");
				linkSoiArray[linkSoiArray.length] = missingArray[k];
				linkChannelArray[linkChannelArray.length] = linkedChannelStr;
			}
		}
		for (k = 0; k < linkSoiArray.length; k++) {
			print("SOI " + linkSoiArray[k] + ": channel " + linkChannelArray[k]);
		}
	}

	function makeCombination() {
		// All combinations of the non-reference channels (alphabetical order), in the same order as the previous
		// versions: A, B, A-B, C, A-C, B-C, A-B-C... Combination number m (from 1) contains channel c
		// (nonRefChannelArray[c]) if bit c of m is 1 (see isChannelInCombination). Its name is the names of its channels
		// separated by "-". The channels of a combination are never read from its name: a name of SOI can contain "-"
		// (e.g. Tpm-pos_muscle). trueChannelCombiArray (and trueCombiMaskArray): combinations of several channels
		// (second level).
		channelCombiArray = newArray();
		trueChannelCombiArray = newArray();
		trueCombiMaskArray = newArray();
		combiCountInt = pow(2, nonRefChannelArray.length) - 1;
		for (m = 1; m <= combiCountInt; m++) {
			combiStr = "";
			channelCountInt = 0;
			for (c = 0; c < nonRefChannelArray.length; c++) {
				if (isChannelInCombination(c, m)) {
					if (combiStr != "") combiStr = combiStr + "-";
					combiStr = combiStr + nonRefChannelArray[c];
					channelCountInt++;
				}
			}
			channelCombiArray[m - 1] = combiStr;
			if (channelCountInt > 1) {
				trueChannelCombiArray[trueChannelCombiArray.length] = combiStr;
				trueCombiMaskArray[trueCombiMaskArray.length] = m;
			}
		}

		// Names put back in the tables: two combinations with the same name (e.g. channels "A", "B" and "A-B"), or a
		// combination named as another column of the detailed table, would mix up the columns
		for (k = 0; k < channelCombiArray.length; k++) {
			if (channelCombiArray[k] == "image" || channelCombiArray[k] == "id" || channelCombiArray[k] == "zone") {
				stopMacro("'" + channelCombiArray[k] + "' cannot be the name of a channel for the colocalization analysis\n" +
						  "(name of a column of the tables). Please rename this SOI.");
			}
			for (j = 0; j < k; j++) {
				if (channelCombiArray[j] == channelCombiArray[k]) {
					stopMacro("Two combinations of channels have the same name: " + channelCombiArray[k] + "\n" +
							  "(names of channels separated by \"-\"). Please choose other channels for the analysis.");
				}
			}
		}
		print("Number of combinations: " + channelCombiArray.length);
		for (k = 0; k < channelCombiArray.length; k++) {
			print("Combination " + (k + 1) + ": " + channelCombiArray[k]);
		}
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

	//------------------------------------------------------------
	// 3.2 Overlap factor of each channel

	function setOverlapFactors() {
		// Overlap factor of each non-reference channel: percentage of the area of a SOI of the reference channel that
		// must be covered by the SOI of the channel to consider that they colocalize.
		// If the overlap factors were saved by a previous run of the same analysis, the user can use them directly.
		// Otherwise, the overlap factor of each channel is chosen on an image (see askOverlapFactor).
		savedDateStr = loadOverlapFactors();
		if (savedDateStr != "") {
			Dialog.create("Saved Overlap Factors");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("Overlap factors saved for this analysis (" + savedDateStr + "):");
			for (c = 0; c < nonRefChannelArray.length; c++) {
				Dialog.addMessage("     " + nonRefChannelArray[c] + " in " + refChannel + ": " + overlapFactorArray[c] + " %");
			}
			Dialog.addMessage("");
			choiceArray = newArray("Use the saved overlap factors", "Check the overlap factors on an image");
			Dialog.addChoice("What do you want to do?", choiceArray, choiceArray[0]);
			Dialog.show();
			if (Dialog.getChoice() == choiceArray[0]) {
				print("Saved overlap factors used");
				printOverlapFactors();
				return;
			}
		}

		for (c = 0; c < nonRefChannelArray.length; c++) {
			overlapFactorArray[c] = askOverlapFactor(c);
		}
		printOverlapFactors();
	}

	function printOverlapFactors() {
		// Print the overlap factor of each channel in the Log
		for (c = 0; c < nonRefChannelArray.length; c++) {
			print("Overlap factor of " + nonRefChannelArray[c] + " in " + refChannel + ": " + overlapFactorArray[c] + " %");
		}
		print("----------------------------------------------");
	}

	function getSettingTableName() {
		// Name of the settings file of the analysis: Colocalization_<channels>_in_<reference>_setting.csv
		return substring(tableNameStr, 0, lengthOf(tableNameStr) - 4) + "_setting.csv";
	}

	function loadOverlapFactors() {
		// Overlap factor of each channel (overlapFactorArray): 75 % by default, or the value saved by a previous run of
		// the same analysis (za_setting/Colocalization/). The settings saved by the previous versions (one overlap factor
		// for all the channels, column "channels") are also read.
		// Return the date of the saved settings if the overlap factors of all the channels were found, "" otherwise.
		overlapFactorArray = newArray(nonRefChannelArray.length);
		for (c = 0; c < nonRefChannelArray.length; c++) {
			overlapFactorArray[c] = 75;
		}
		settingPath = settingColocDir + getSettingTableName();
		if (!File.exists(settingPath)) return "";

		close("za_tempSetting");
		close(getSettingTableName());
		Table.open(settingPath);
		tableTitleStr = Table.title;
		Table.rename(tableTitleStr, "za_tempSetting");
		foundCountInt = 0;
		if (Table.columnExists("channel", "za_tempSetting")) {
			// one row per channel
			for (c = 0; c < nonRefChannelArray.length; c++) {
				for (r = 0; r < Table.size("za_tempSetting"); r++) {
					if (Table.getString("channel", r, "za_tempSetting") == nonRefChannelArray[c]) {
						overlapFactorArray[c] = Table.get("overlapFactor", r, "za_tempSetting");
						foundCountInt++;
						break;
					}
				}
			}
		} else if (Table.columnExists("overlapFactor", "za_tempSetting")) {
			// previous versions: one overlap factor for all the channels
			for (c = 0; c < nonRefChannelArray.length; c++) {
				overlapFactorArray[c] = Table.get("overlapFactor", 0, "za_tempSetting");
			}
			foundCountInt = nonRefChannelArray.length;
		}
		dateStr = "date unknown";
		if (Table.columnExists("date", "za_tempSetting")) dateStr = Table.getString("date", 0, "za_tempSetting");
		close("za_tempSetting");

		if (foundCountInt < nonRefChannelArray.length) {
			print("Overlap factors not saved for all the channels in " + settingPath);
			return "";
		}
		print("Overlap factors found in " + settingPath);
		return dateStr;
	}

	function saveColocSetting() {
		// Save the settings of the analysis in za_setting/Colocalization/ (one file per analysis, one row per channel):
		// reference channel, channel, overlap factor of the channel, date
		settingTableStr = getSettingTableName();
		getDateAndTime(yearInt, monthInt, dayOfWeekInt, dayOfMonthInt, hourInt, minuteInt, secondInt, msecInt);
		dateStr = "" + yearInt + "-" + IJ.pad(monthInt + 1, 2) + "-" + IJ.pad(dayOfMonthInt, 2) + " " + IJ.pad(hourInt, 2) + ":" + IJ.pad(minuteInt, 2);
		close(settingTableStr);
		Table.create(settingTableStr);
		for (c = 0; c < nonRefChannelArray.length; c++) {
			Table.set("referenceChannel", c, refChannel);
			Table.set("channel", c, nonRefChannelArray[c]);
			Table.set("overlapFactor", c, overlapFactorArray[c]);
			Table.set("date", c, dateStr);
		}
		Table.update(settingTableStr);
		Table.save(settingColocDir + settingTableStr, settingTableStr);
		close(settingTableStr);
		print("Settings saved in " + settingColocDir + settingTableStr);
	}

	function askOverlapFactor(c) {
		// Show an image where the outline of each SOI of the reference channel is colored according to the percentage of
		// its area covered by the SOI of channel c, and ask the overlap factor of channel c (non-blocking dialog).
		// The user can look at the next images before validating. Return the overlap factor.
		channel = nonRefChannelArray[c];
		overlapFactorNum = overlapFactorArray[c];
		imgIndex = getNextImgIndex(-1, channel);
		if (imgIndex < 0) {
			// no image to show: the overlap factor is asked without image
			Dialog.create("Overlap Factor: " + channel + " in " + refChannel);
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("No image has SOI of both " + refChannel + " and " + channel + ": the overlap cannot be shown.");
			Dialog.addMessage("");
			Dialog.addMessage("Percentage of the area of a SOI of " + refChannel + " that must be covered by " + channel + "\n" +
							  "to consider that they colocalize:");
			Dialog.addSlider("Overlap factor (%)", 0, 100, overlapFactorNum);
			Dialog.show();
			return Dialog.getNumber();
		}

		radButArray = newArray("Validate the overlap factor", "Show the next image", "Stop Macro");
		refNoteStr = getImageNote(refChannel);
		channelNoteStr = getImageNote(channel);
		while (true) {
			previewTitleStr = showOverlapPreview(imgArray[imgIndex], channel);
			// titles of the windows (see showOverlapPreview)
			previewArray = split(previewTitleStr, "(\\|\\|)");

			// How to choose the overlap factor. Without JavaScript (see utils/pickOverlapClass), the SOI cannot be picked.
			dialogTitleStr = "Overlap Factor: " + channel + " in " + refChannel;
			helpStr = "1. Point at a SOI on the merge: its color and overlap are shown in the ImageJ status bar.\n" +
					  "2. Double-click on a SOI of the lowest color to keep: this sets the overlap factor.\n" +
					  "3. Adjust the overlap factor if needed.";
			if (call("ij.IJ.getProperty", "ZoneAnalyzer.javaScript") != "ok") {
				helpStr = "Compare the color of the SOI with the legend, then set the overlap factor\n" +
						  "to the minimum of the lowest color to keep.";
			}
			// Hand tool: a click on an image does not draw a selection
			toolStr = IJ.getToolName();
			setTool("hand");

			Dialog.createNonBlocking(dialogTitleStr);
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("Colocalization of " + channel + " in " + refChannel +
							  "   (channel " + (c + 1) + "/" + nonRefChannelArray.length + ")", 14, "blue");
			Dialog.addMessage("Reference channel: " + refChannel + refNoteStr + "\nChannel of interest: " + channel + channelNoteStr);
			Dialog.addMessage("Image " + (imgIndex + 1) + "/" + imgArray.length + ": " + imgArray[imgIndex]);
			Dialog.addMessage("");
			Dialog.addMessage(helpStr);
			Dialog.addMessage("");
			Dialog.addMessage("Percentage of the area of a SOI of " + refChannel + " that must be covered by " + channel + "\n" +
							  "to consider that they colocalize:");
			Dialog.addSlider("Overlap factor (%)", 0, 100, overlapFactorNum);
			Dialog.addMessage("");
			Dialog.addRadioButtonGroup("What do you want to do?", radButArray, radButArray.length, 1, radButArray[0]);
			Dialog.show();
			overlapFactorNum = Dialog.getNumber();
			choiceStr = Dialog.getRadioButton();
			print("Overlap factor: " + overlapFactorNum + " %. Choice is: " + choiceStr);

			// The windows are no longer synchronized, and closed
			setTool(toolStr);
			runMacro(utilsDir + "synchronizeImages.ijm", "stop");
			for (k = 0; k < previewArray.length; k++) {
				close(previewArray[k]);
			}
			roiManager("reset");
			run("Clear Results");
			if (choiceStr == "Stop Macro") stopMacro("");
			if (choiceStr == radButArray[0]) return overlapFactorNum;
			imgIndex = getNextImgIndex(imgIndex, channel);
		}
	}

	function getNextImgIndex(imgIndex, channel) {
		// Index of the next image after imgIndex (back to the first image after the last one) that has SOI of the
		// reference channel and of the channel, or -1 if there is none. imgIndex = -1: first image.
		for (k = 1; k <= imgArray.length; k++) {
			i = (imgIndex + k) % imgArray.length;
			imgSoiDir = soiDir + imgArray[i] + "/";
			refZipPath = getSoiZipPath(imgSoiDir, refChannel);
			channelZipPath = getSoiZipPath(imgSoiDir, channel);
			if (refZipPath != "" && channelZipPath != "") return i;
		}
		return -1;
	}

	function showOverlapPreview(imgTitle, channel) {
		// Show the image to check the overlap of the channel in the reference channel, in 4 windows:
		//   - 3 images, synchronized (zoom, position, cursor: see utils/synchronizeImages), side by side in the
		//     image zone of the screen: merge of the reference channel and the channel (in their colors), reference
		//     channel in gray, channel in gray. Each image has 2 slices: 1. with SOI, 2. without SOI (see addSliceWithoutSoi).
		//     First slice of the merge: SOI of the reference channel from 1 % of overlap, with the color of their class
		//     (%Area, see getOverlapClass); of the reference channel: its SOI in orange; of the channel: its SOI in orange.
		//   - legend below the images: colors and histogram of the percentages
		//   - Results table: percentage of the area of each SOI of the reference channel covered by the channel (%Area);
		//     ROI Manager: SOI of the reference channel (same order), outline colored according to %Area
		// Return the titles of the 4 windows, separated by "||" (merge, reference channel, channel, legend).
		print("Overlap of " + channel + " in " + refChannel + ", image: " + imgTitle);
		imgSoiDir = soiDir + imgTitle + "/";
		refZipPath = getSoiZipPath(imgSoiDir, refChannel);
		channelZipPath = getSoiZipPath(imgSoiDir, channel);
		mergeTitleStr = "Merge " + refChannel + " + " + channel;
		refTitleStr = refChannel + " (reference)";
		channelTitleStr = channel + " (channel of interest)";
		legendTitleStr = "Legend " + channel + " in " + refChannel;
		if (refTitleStr == channelTitleStr) channelTitleStr = channel + " (channel of interest, 2)";

		// The ROI Manager window must be open (the user may have closed it), out of batch mode:
		// otherwise, in batch mode, a hidden ROI Manager is used
		runMacro(utilsDir + "setROIManagerLocation.ijm");
		setBatchMode(true);

		// Note: in batch mode, an image opened by another macro (runMacro) cannot be selected: open() is used here
		open(imgDir + imgTitle);
		selectImage(imgTitle);
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		makePreviewImages(imgTitle, channel, refZipPath, channelZipPath, mergeTitleStr, refTitleStr, channelTitleStr);

		// Percentage of the area of each SOI of the reference channel covered by the channel
		measureCoveredArea(channelZipPath, refZipPath, widthInt, heightInt);
		overlapArray = newArray(roiManager("count"));
		for (r = 0; r < roiManager("count"); r++) {
			overlapArray[r] = getResult("%Area", r);
		}
		makeLegend(legendTitleStr, widthInt, channel, overlapArray);

		// Slices and outlines of the SOI. At the end, the ROI Manager contains the SOI of the reference channel.
		addSliceWithoutSoi(mergeTitleStr, "SOI of " + refChannel + " from 1 %, color: overlap");
		addSliceWithoutSoi(refTitleStr, "SOI of " + refChannel);
		addSliceWithoutSoi(channelTitleStr, "SOI of " + channel);
		roiManager("reset");
		roiManager("open", channelZipPath);
		drawOrangeRois(channelTitleStr);
		roiManager("reset");
		roiManager("open", refZipPath);
		drawOrangeRois(refTitleStr);
		colorRoisByOverlap(mergeTitleStr, overlapArray);

		// The 4 windows are displayed when the batch mode stops: the 3 images above, the legend below
		setBatchMode("exit and display");
		runMacro(utilsDir + "tileImages.ijm", "0||0||65||73||" + mergeTitleStr + "||" + refTitleStr + "||" + channelTitleStr);
		selectImage(legendTitleStr);
		setLocation(0.20 * screenWidth, 0.75 * screenHeight, 0.40 * screenWidth, 0.90 * screenHeight);
		runMacro(utilsDir + "synchronizeImages.ijm", "start||" + mergeTitleStr + "||" + refTitleStr + "||" + channelTitleStr);
		startOverlapPicker(mergeTitleStr, channel, overlapArray);
		selectImage(mergeTitleStr);
		roiManager("Show None");
		return mergeTitleStr + "||" + refTitleStr + "||" + channelTitleStr + "||" + legendTitleStr;
	}

	function makePreviewImages(imgTitle, channel, refZipPath, channelZipPath, mergeTitleStr, refTitleStr, channelTitleStr) {
		// 3 images (8-bit or RGB) of the image imgTitle (the display range of the channels is not changed):
		//   - mergeTitleStr: merge of the reference channel and the channel, in their colors (general_setting.csv)
		//   - refTitleStr: image of the reference channel
		//   - channelTitleStr: image of the channel
		// Image of a SOI (see getChannelIndex): the channel of the same name, or the channel the SOI comes from
		// (soi_channel.csv), in gray. For a SOI that does not come from one channel ("none"), or a SOI of an RGB image:
		// all the channels in their colors (RGB image: the image), only inside the SOI (black elsewhere, see makeSoiRgb);
		// the merge is then the merge of all the channels (RGB image: copy of the image). The image imgTitle is closed.
		selectImage(imgTitle);
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		refIndex = -1;
		channelIndex = -1;
		if (bitDepth() != 24) {
			refIndex = getChannelIndex(refChannel, channelsInt);
			channelIndex = getChannelIndex(channel, channelsInt);
		}

		// All the channels in their colors (RGB image: copy of the image)
		makeAllChannelsRgb(imgTitle, "za_allChannels");

		// Merge (sum of the two channels in their colors, as a composite image), or all the channels
		if (refIndex >= 0 && channelIndex >= 0) {
			makeChannelRgb(imgTitle, refIndex, getChannelLut(refIndex), "refColor");
			makeChannelRgb(imgTitle, channelIndex, getChannelLut(channelIndex), "channelColor");
			imageCalculator("Add create", "refColor", "channelColor");
			rename(mergeTitleStr);
			close("refColor");
			close("channelColor");
		} else {
			selectImage("za_allChannels");
			run("Duplicate...", "title=[" + mergeTitleStr + "]");
		}

		// Reference channel and channel: channel in gray, or all the channels only inside the SOI
		makeSoiImage(imgTitle, refIndex, refZipPath, widthInt, heightInt, refTitleStr);
		makeSoiImage(imgTitle, channelIndex, channelZipPath, widthInt, heightInt, channelTitleStr);
		close("za_allChannels");
		close(imgTitle);
	}

	function makeSoiImage(imgTitle, c, zipPath, widthInt, heightInt, newTitleStr) {
		// Image of a SOI: 8-bit copy of channel c of the image in gray, or (c = -1) all the channels in their colors
		// (image za_allChannels) only inside the SOI of zipPath
		if (c >= 0) {
			makeChannelRgb(imgTitle, c, "Grays", newTitleStr);
			run("8-bit"); // gray image: 3 times less memory than RGB (the image is shown on 2 slices)
			return;
		}
		makeSoiRgb("za_allChannels", zipPath, widthInt, heightInt, newTitleStr);
	}

	function makeChannelRgb(imgTitle, c, lutStr, newTitleStr) {
		// RGB copy of channel c of the image, with the lookup table lutStr and the display range of the channel
		selectImage(imgTitle);
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		if (channelsInt > 1) Stack.setChannel(c + 1);
		getMinAndMax(minNum, maxNum);
		if (channelsInt > 1) run("Duplicate...", "title=[" + newTitleStr + "] duplicate channels=" + (c + 1));
		else run("Duplicate...", "title=[" + newTitleStr + "]");
		selectImage(newTitleStr);
		applyLut(lutStr);
		setMinAndMax(minNum, maxNum);
		run("RGB Color");
	}

	function makeSoiRgb(imgTitle, zipPath, widthInt, heightInt, newTitleStr) {
		// Copy of the RGB image imgTitle where only the pixels inside the SOI of zipPath are kept (black elsewhere).
		// The SOI are filled in white on a black RGB image (mask), then the image and the mask are combined (AND).
		newImage("soiMask", "RGB black", widthInt, heightInt, 1);
		roiManager("reset");
		roiManager("open", zipPath);
		selectImage("soiMask");
		setForegroundColor(255, 255, 255);
		roiManager("deselect");
		roiManager("Fill");
		roiManager("reset");
		run("Select None");
		imageCalculator("AND create", imgTitle, "soiMask");
		rename(newTitleStr);
		close("soiMask");
	}

	function makeAllChannelsRgb(imgTitle, newTitleStr) {
		// RGB copy of the image: merge of all the channels with the colors of general_setting.csv (RGB image: copy)
		selectImage(imgTitle);
		run("Duplicate...", "title=[" + newTitleStr + "] duplicate");
		selectImage(newTitleStr);
		if (bitDepth() == 24) return;
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		if (channelsInt > 1) Stack.setDisplayMode("composite");
		for (c = 0; c < channelsInt; c++) {
			if (channelsInt > 1) Stack.setChannel(c + 1);
			applyLut(getChannelLut(c));
		}
		run("RGB Color");
		if (channelsInt > 1) {
			// composite image: "RGB Color" creates a new image "<title> (RGB)"
			close(newTitleStr);
			selectImage(newTitleStr + " (RGB)");
			rename(newTitleStr);
		}
	}

	function makeLegend(legendTitleStr, widthInt, channel, overlapArray) {
		// Image legendTitleStr (RGB, as wide as the image: widthInt), with the legend of the colors of the SOI of the
		// reference channel: one block per class of overlap (see getOverlapClass), less than 1 % on the left, then
		// from 1 % to 100 % (one block every 5 %, labels every 10 %). Above the blocks: bar plot of the percentages (overlapArray, see drawBarPlot) and white line at the
		// percentage above which there are half of the colocalization events (see drawHalfLine).
		// It is shown in its own window, below the images.
		fontSizeInt = maxOf(12, round(widthInt / 40));
		marginInt = round(fontSizeInt / 2);
		barXInt = round(widthInt * 0.12);                          // the class "less than 1 %" is on its left, after a gap
		barWidthInt = round(widthInt * 0.84);
		barHeightInt = fontSizeInt;
		tickHeightInt = round(fontSizeInt / 3);

		// Font of the labels (ticks, half line): smaller if "100%" does not fit between two ticks
		labelFontSizeInt = round(fontSizeInt * 0.8);
		setFont("SansSerif", labelFontSizeInt, "antialiased");
		while (getStringWidth("100%") > 0.85 * barWidthInt / 10 && labelFontSizeInt > 6) {
			labelFontSizeInt--;
			setFont("SansSerif", labelFontSizeInt, "antialiased");
		}
		titleYInt = marginInt + fontSizeInt;                       // base line of the title
		halfLabelYInt = titleYInt + marginInt + labelFontSizeInt;  // base line of the label of the half line
		plotTopInt = halfLabelYInt + round(fontSizeInt / 4);       // top of the bar plot
		plotHeightInt = 3 * fontSizeInt;
		barYInt = plotTopInt + plotHeightInt + round(fontSizeInt / 6);
		labelYInt = barYInt + barHeightInt + tickHeightInt + labelFontSizeInt; // base line of the labels of the ticks
		bandHeightInt = labelYInt + marginInt;

		// Legend: one colored block with a white frame per class, ticks and labels at the limits of the classes
		newImage("legend", "RGB black", widthInt, bandHeightInt, 1);
		classWidthNum = barWidthInt / 20;
		setLineWidth(maxOf(1, round(fontSizeInt / 12)));
		for (k = 0; k <= 20; k++) {
			blockXInt = round(barXInt + (k - 1) * classWidthNum);
			if (k == 0) blockXInt = round(barXInt - 2 * classWidthNum); // on the left of the bar, after a gap
			colorStr = getClassColor(k);
			setColor(colorStr);
			fillRect(blockXInt, barYInt, round(classWidthNum), barHeightInt);
			setColor(255, 255, 255);
			drawRect(blockXInt, barYInt, round(classWidthNum), barHeightInt);
		}
		setJustification("center");
		setFont("SansSerif", labelFontSizeInt, "antialiased");
		drawString("<1%", round(barXInt - 1.5 * classWidthNum), labelYInt);
		for (t = 0; t <= 10; t++) {
			tickXInt = barXInt + round(t * (barWidthInt - 1) / 10);
			drawLine(tickXInt, barYInt + barHeightInt, tickXInt, barYInt + barHeightInt + tickHeightInt);
			tickLabelStr = "" + (t * 10) + "%";
			if (t == 0) tickLabelStr = "1%";
			drawString(tickLabelStr, tickXInt, labelYInt);
		}

		// Bar plot and half line (above the bar plot, through the colored bar)
		zeroCountInt = drawBarPlot(overlapArray, barXInt, barWidthInt, plotTopInt, plotHeightInt);
		halfLineTopInt = halfLabelYInt - labelFontSizeInt;
		halfLineBottomInt = barYInt + barHeightInt + tickHeightInt;
		halfNum = drawHalfLine(overlapArray, barXInt, barWidthInt, halfLineTopInt, halfLineBottomInt, halfLabelYInt, labelFontSizeInt, maxOf(1, round(fontSizeInt / 10)));
		print("SOI of " + refChannel + ": " + overlapArray.length + ", " + zeroCountInt + " below 1 %");
		if (halfNum >= 0) print("Half of the colocalization events (above 0 %) above " + d2s(halfNum, 1) + " %");
		else print("No SOI of " + refChannel + " covered by " + channel);

		// Title (with the number of SOI of the reference channel), smaller if it is wider than the image
		setColor(255, 255, 255);
		setJustification("center");
		titleStr = "% of the area of each SOI of " + refChannel + " covered by " + channel + " (n = " + overlapArray.length + " SOI, " + zeroCountInt + " below 1 %)";
		titleFontSizeInt = fontSizeInt;
		setFont("SansSerif", titleFontSizeInt, "antialiased");
		while (getStringWidth(titleStr) > 0.95 * widthInt && titleFontSizeInt > 8) {
			titleFontSizeInt--;
			setFont("SansSerif", titleFontSizeInt, "antialiased");
		}
		drawString(titleStr, round(widthInt / 2), titleYInt);
		run("Select None");
		rename(legendTitleStr);
	}

	function drawBarPlot(overlapArray, barXInt, barWidthInt, plotTopInt, plotHeightInt) {
		// Bar plot drawn on the active image, above the colored blocks of the legend: number of SOI of the reference
		// channel in each class of overlap (see getOverlapClass). Each bar has the color of its class and a white frame.
		// Linear y scale (no y axis), set by the highest class from 1 %: the bar "less than 1 %" is cut at the top of the
		// plot (black gap) when it is higher. A class with at least one SOI is at least 2 pixels high.
		// Return the number of SOI below 1 %.
		classCountInt = 21;
		countArray = newArray(classCountInt);
		for (r = 0; r < overlapArray.length; r++) {
			classInt = getOverlapClass(overlapArray[r]);
			countArray[classInt] = countArray[classInt] + 1;
		}
		maxCountInt = 0; // highest class from 1 %
		for (k = 1; k < classCountInt; k++) {
			maxCountInt = maxOf(maxCountInt, countArray[k]);
		}
		if (maxCountInt == 0) maxCountInt = countArray[0];
		if (maxCountInt == 0) return 0;

		classWidthNum = barWidthInt / (classCountInt - 1);
		gapInt = maxOf(1, round(classWidthNum / 10));
		plotBottomInt = plotTopInt + plotHeightInt;
		setLineWidth(1);
		for (k = 0; k < classCountInt; k++) {
			if (countArray[k] > 0) {
				xInt = round(barXInt + (k - 1) * classWidthNum) + gapInt;
				if (k == 0) xInt = round(barXInt - 2 * classWidthNum) + gapInt; // on the left of the bar, after a gap
				wInt = round(classWidthNum) - 2 * gapInt;
				hInt = maxOf(2, round(minOf(1, countArray[k] / maxCountInt) * plotHeightInt));
				yInt = plotBottomInt - hInt;
				colorStr = getClassColor(k);
				setColor(colorStr);
				fillRect(xInt, yInt, wInt, hInt);
				setColor(255, 255, 255);
				drawRect(xInt, yInt, wInt, hInt);
				// bar higher than the plot (less than 1 %): cut near the top
				if (countArray[k] > maxCountInt) {
					setColor(0, 0, 0);
					fillRect(xInt - 1, yInt + round(plotHeightInt / 5), wInt + 2, maxOf(2, round(plotHeightInt / 12)));
				}
			}
		}
		setColor(255, 255, 255);
		return countArray[0];
	}

	function drawHalfLine(overlapArray, barXInt, barWidthInt, lineTopInt, lineBottomInt, labelYInt, labelFontSizeInt, lineWidthInt) {
		// White vertical line drawn on the active image at the percentage above which there are half of the
		// colocalization events (median of the percentages above 0 %), with its label.
		// Return this percentage, or -1 if no SOI is covered by the channel (no line).
		positiveCountInt = 0;
		for (r = 0; r < overlapArray.length; r++) {
			if (overlapArray[r] > 0) positiveCountInt++;
		}
		if (positiveCountInt == 0) return -1;
		positiveArray = newArray(positiveCountInt);
		i = 0;
		for (r = 0; r < overlapArray.length; r++) {
			if (overlapArray[r] > 0) {
				positiveArray[i] = overlapArray[r];
				i++;
			}
		}
		Array.sort(positiveArray);
		if (positiveCountInt % 2 == 1) halfNum = positiveArray[(positiveCountInt - 1) / 2];
		else halfNum = (positiveArray[positiveCountInt / 2 - 1] + positiveArray[positiveCountInt / 2]) / 2;

		xInt = barXInt + round(halfNum / 100 * (barWidthInt - 1));
		setColor(255, 255, 255);
		setLineWidth(lineWidthInt);
		drawLine(xInt, lineTopInt, xInt, lineBottomInt);
		// label on the right of the line, or on its left if there is no room
		labelStr = "Half of coloc. events above " + d2s(halfNum, 1) + "%";
		setFont("SansSerif", labelFontSizeInt, "antialiased");
		gapInt = round(labelFontSizeInt / 3);
		if (xInt + gapInt + getStringWidth(labelStr) < getWidth()) {
			setJustification("left");
			drawString(labelStr, xInt + gapInt, labelYInt);
		} else {
			setJustification("right");
			drawString(labelStr, xInt - gapInt, labelYInt);
		}
		setJustification("center");
		return halfNum;
	}

	function getOverlapClass(percentNum) {
		// Class of overlap (0 to 20) of a SOI of the reference channel, percentNum = percentage of its area covered by the
		// channel: 0: less than 1 %, 1: from 1 % to less than 5 %, 2: from 5 % to less than 10 %... 20: from 95 % to 100 %.
		// The minimum is in the class: with this minimum as overlap factor, all the SOI of the class colocalize.
		if (percentNum < 1) return 0;
		return minOf(20, floor(percentNum / 5) + 1);
	}

	function getClassColor(classInt) {
		// Color "#rrggbb" of a class of overlap: white for less than 1 %, then the Ice lookup table (color at the center of
		// each class of 5 %, from green to red)
		colorArray = newArray("#ffffff", "#00a291", "#00b3a1", "#00beaa", "#0bc2c4", "#1fb6dd", "#30a4e3",
							  "#5b8aef", "#866bfa", "#ac57fa", "#cb57f9", "#e25fe9", "#f55ee3", "#fa5dcc",
							  "#fa57ab", "#fa448b", "#fa3874", "#fa2c67", "#fa1555", "#f7022d", "#e6001b");
		return colorArray[classInt];
	}

	function getClassName(classInt) {
		// Color and limits of a class of overlap (status bar, see utils/pickOverlapClass). Neighboring classes can have the
		// same color name: the limits give the class.
		nameArray = newArray("white", "teal", "teal", "teal", "teal", "blue", "blue",
							 "blue", "violet", "violet", "violet", "magenta", "magenta", "magenta",
							 "pink", "pink", "pink", "pink", "red", "red", "red");
		limitStr = "less than 1 %";
		if (classInt == 1) limitStr = "1 to 5 %";
		if (classInt > 1) limitStr = "" + ((classInt - 1) * 5) + " to " + (classInt * 5) + " %";
		return nameArray[classInt] + " (" + limitStr + ")";
	}

	function startOverlapPicker(mergeTitleStr, channel, overlapArray) {
		// On the first slice of the merge: overlap and class of the SOI under the cursor in the status bar; double-click on
		// a SOI: the overlap factor of the dialog is set to the minimum of its class (see utils/pickOverlapClass).
		// Only the SOI drawn on the merge (from 1 %), in the same order (see colorRoisByOverlap).
		valueArray = newArray();
		classArray = newArray();
		countInt = 0;
		for (r = 0; r < overlapArray.length; r++) {
			classInt = getOverlapClass(overlapArray[r]);
			if (classInt > 0) {
				valueArray[countInt] = d2s(overlapArray[r], 3);
				classArray[countInt] = classInt;
				countInt++;
			}
		}
		if (countInt == 0) return; // no SOI on the merge
		nameArray = newArray(21);
		minimumArray = newArray(21);
		for (k = 0; k <= 20; k++) {
			nameStr = getClassName(k);
			nameArray[k] = nameStr;
			minimumArray[k] = (k - 1) * 5;
		}
		minimumArray[0] = 0; // less than 1 %: not on the merge
		minimumArray[1] = 1;
		dialogTitleStr = "Overlap Factor: " + channel + " in " + refChannel;
		valuesStr = String.join(valueArray, ",");
		classesStr = String.join(classArray, ",");
		namesStr = String.join(nameArray, ",");
		minimumsStr = String.join(minimumArray, ",");
		runMacro(utilsDir + "pickOverlapClass.ijm", dialogTitleStr + "||" + channel + "||" + valuesStr + "||" + classesStr + "||" +
				 namesStr + "||" + minimumsStr + "||" + mergeTitleStr);
	}

	function addSliceWithoutSoi(titleStr, labelStr) {
		// The image titleStr becomes a stack of 2 slices with the same image: 1. with SOI (labelStr, shown above the image;
		// outlines added by drawOrangeRois or colorRoisByOverlap), 2. without SOI
		selectImage(titleStr);
		run("Select All");
		run("Copy");
		run("Add Slice");
		run("Paste");
		run("Select None");
		setMetadata("Label", "without SOI");
		setSlice(1);
		setMetadata("Label", labelStr);
	}

	function drawOrangeRois(titleStr) {
		// Draw the outlines of the ROIs of the ROI Manager in orange, in the overlay of the first slice of titleStr
		roiManager("Remove Slice Info");
		selectImage(titleStr);
		lineWidthInt = getOutlineWidth();
		for (r = 0; r < roiManager("count"); r++) {
			roiManager("select", r);
			Overlay.addSelection("orange", lineWidthInt);
			Overlay.setPosition(1);
		}
		roiManager("deselect");
		run("Select None");
		Overlay.selectable(false); // a double-click does not select the outline (see utils/pickOverlapClass)
	}

	function getOutlineWidth() {
		// Width of the outlines on the active image. Thin line (zoom in to see the colors better): 1 pixel for an image
		// up to 7499 pixels, then 2 pixels...
		return maxOf(1, round(maxOf(getWidth(), getHeight()) / 5000));
	}

	function colorRoisByOverlap(titleStr, overlapArray) {
		// Color the outline of each ROI of the ROI Manager (SOI of the reference channel) with the color of its class of
		// overlap (overlapArray, same order as the ROI Manager; see getOverlapClass). The outlines are drawn in the overlay
		// of the first slice of the image titleStr (merge), only for the SOI from 1 % of overlap; all the ROIs keep their
		// color in the ROI Manager.
		roiManager("Remove Slice Info");
		selectImage(titleStr);
		lineWidthInt = getOutlineWidth();
		for (r = 0; r < roiManager("count"); r++) {
			classInt = getOverlapClass(overlapArray[r]);
			colorStr = getClassColor(classInt);
			roiManager("select", r);
			roiManager("Set Color", colorStr);
			if (classInt > 0) {
				roiManager("select", r);
				Overlay.addSelection(colorStr, lineWidthInt);
				Overlay.setPosition(1);
			}
		}
		roiManager("deselect");
		roiManager("Set Line Width", lineWidthInt);
		run("Select None");
		Overlay.selectable(false); // a double-click does not select the outline (see utils/pickOverlapClass)
	}

	//------------------------------------------------------------
	// 3.3 Colocalization

	function measureCoveredArea(channelZipPath, refZipPath, widthInt, heightInt) {
		// Percentage of the area of each SOI of the reference channel covered by the SOI of a channel:
		// the SOI of the channel are filled in white on a black image (mask), then the SOI of the reference channel are
		// measured on this mask (%Area). At the end, the ROI Manager contains the SOI of the reference channel and the
		// Results table their %Area (row r = ROI r).
		newImage("mask", "8-bit black", widthInt, heightInt, 1);
		roiManager("reset");
		roiManager("open", channelZipPath);
		selectImage("mask");
		setForegroundColor(255, 255, 255);
		roiManager("deselect");
		roiManager("Fill");

		roiManager("reset");
		run("Clear Results");
		roiManager("open", refZipPath);
		run("Set Measurements...", "area_fraction redirect=None decimal=3");
		selectImage("mask");
		roiManager("deselect");
		roiManager("Measure");
		close("mask");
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

	//------------------------------------------------------------
	// 3.4 Tools

	function getSoiZipPath(imgSoiDir, soiNameStr) {
		// Path of the SOI file of an image (<name>.zip, or __<name>.zip saved by previous versions of the RGB script),
		// or "" if there is no SOI (no file, or <name>_abs.txt = absence of signal)
		zipPath = imgSoiDir + soiNameStr + ".zip";
		if (File.exists(zipPath)) return zipPath;
		zipPath = imgSoiDir + "__" + soiNameStr + ".zip";
		if (File.exists(zipPath)) return zipPath;
		return "";
	}

	function isChannelInCombination(c, maskInt) {
		// 1 if channel c (nonRefChannelArray[c]) is in the combination maskInt (bit c of maskInt = 1), see makeCombination
		if (floor(maskInt / pow(2, c)) % 2 == 1) return 1;
		return 0;
	}

	function getChannelIndex(soiNameStr, channelsInt) {
		// Index of the channel of the image shown for the SOI soiNameStr: the channel of the same name
		// (general_setting.csv), or the channel the SOI comes from (soi_channel.csv, see linkSoiToChannels).
		// -1 if the SOI does not come from one channel of the image ("none", RGB marker).
		nameChannel = soiNameStr;
		for (k = 0; k < linkSoiArray.length; k++) {
			if (linkSoiArray[k] == soiNameStr) nameChannel = linkChannelArray[k];
		}
		for (c = 0; c < nameChannelArray.length; c++) {
			if (nameChannelArray[c] == nameChannel && c < channelsInt) return c;
		}
		return -1;
	}

	function isChannelName(soiNameStr) {
		// 1 if soiNameStr is the name of a channel of the images (general_setting.csv)
		for (c = 0; c < nameChannelArray.length; c++) {
			if (nameChannelArray[c] == soiNameStr) return 1;
		}
		return 0;
	}

	function getImageNote(soiNameStr) {
		// Image shown for the SOI, written after its name in the dialog of the overlap factor:
		// "" (channel of the same name), " (image of <channel>)", or " (image inside the SOI)"
		if (isChannelName(soiNameStr)) return "";
		for (k = 0; k < linkSoiArray.length; k++) {
			if (linkSoiArray[k] == soiNameStr && linkChannelArray[k] != "none") {
				noteStr = " (image of " + linkChannelArray[k] + ")";
				return noteStr;
			}
		}
		return " (image inside the SOI)";
	}

	function getChannelLut(c) {
		// Lookup table (color) of channel c (general_setting.csv), or Grays
		if (c < colorChannelArray.length) return colorChannelArray[c];
		return "Grays";
	}

	function applyLut(lutStr) {
		// Apply the lookup table lutStr to the active image (only the display changes, not the pixel values),
		// or Grays if lutStr is not a lookup table of ImageJ
		lutArray = getList("LUTs");
		for (l = 0; l < lutArray.length; l++) {
			if (lutArray[l] == lutStr) {
				run(lutStr);
				return;
			}
		}
		run("Grays");
	}

	function getHexStr(valueInt) {
		// Value 0-255 as 2 hexadecimal digits (e.g. 10 -> "0a"), to write a color "#rrggbb"
		hexStr = toHex(valueInt);
		if (lengthOf(hexStr) < 2) hexStr = "0" + hexStr;
		return hexStr;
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
			endAnalysisReport("aborted");
			print("Colocalization analysis stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(messageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		if (messageStr == "") endAnalysisReport("stopped");
		else endAnalysisReport("error:" + messageStr);
		print("Colocalization_analysis stopped. " + messageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (messageStr != "") exit(messageStr);
		exit;
	}

	//------------------------------------------------------------
	// 3.5 Analysis report (analysis_report.md in the project folder, see utils/writeAnalysisReport)

	function addSkippedImage(skippedStr, imgTitle, reasonStr) {
		// Analysis report: add an image not analyzed, with the reason, to the list
		if (skippedStr != "") skippedStr = skippedStr + ", ";
		skippedStr = skippedStr + imgTitle + " (" + reasonStr + ")";
		return skippedStr;
	}

	function startAnalysisReport(reportImgDir, titleStr, toolKeysStr, totalInt, paramStr) {
		// Write the start of the entry of this run in the analysis report: versions, images, parameters ("name||value||...")
		reportParentDir = File.getParent(reportImgDir) + "/";
		reportTotalInt = totalInt;
		reportDoneInt = 0;
		// Start of the run: when the script was launched from the menu (setupEnvironment), or the end of the previous entry
		reportStartTimeNum = getTime();
		startTimeStr = call("java.lang.System.getProperty", "za.runStartTime", "");
		startTimeNum = parseFloat(startTimeStr);
		if (!isNaN(startTimeNum) && startTimeNum <= reportStartTimeNum) reportStartTimeNum = startTimeNum;
		reportPixelUnitArray = newArray();
		reportPixelRefWArray = newArray();
		reportPixelRefHArray = newArray();
		reportPixelMinWArray = newArray();
		reportPixelMaxWArray = newArray();
		reportPixelMinHArray = newArray();
		reportPixelMaxHArray = newArray();
		reportPixelSquareArray = newArray();
		reportPixelCountArray = newArray();
		reportPixelImagesArray = newArray();
		reportPixelUnitStr = "";
		runMacro(utilsDir + "writeAnalysisReport.ijm", "start||" + reportParentDir + "||" + titleStr + "||" + toolKeysStr + "||" + reportImgDir + "||" +
				 totalInt + "||" + paramStr);
		print("Analysis report: " + reportParentDir + "analysis_report.md (use 'Stop Macro' in the dialogs to stop: the log is then completed)");
	}

	function addReportSetting(titleStr, tablePath, keyColumnStr, keepValuesStr) {
		// Write a settings file (.csv) in the entry of this run (keyColumnStr / keepValuesStr: "-" for none / all rows)
		if (reportParentDir == "") return;
		runMacro(utilsDir + "writeAnalysisReport.ijm", "setting||" + reportParentDir + "||" + titleStr + "||" + tablePath + "||" + keyColumnStr + "||" +
				 keepValuesStr);
	}

	function readReportPixelSize() {
		// Analysis report: read the pixel size of the current image (recorded by addReportPixelSize once the image is processed)
		getPixelSize(unitStr, pixelWidthNum, pixelHeightNum);
		micronStr = fromCharCode(181) + "m";
		if (unitStr == micronStr || unitStr == "microns") unitStr = "micron";
		if (unitStr == "inches") unitStr = "inch";
		if (unitStr == "" || unitStr == "pixel" || unitStr == "pixels") unitStr = "not calibrated";
		reportPixelUnitStr = unitStr;
		reportPixelWidthNum = pixelWidthNum;
		reportPixelHeightNum = pixelHeightNum;
	}

	function addReportPixelSize(imgTitle) {
		// Analysis report: count the image in the group of its pixel size (read by readReportPixelSize). Pixel sizes that
		// differ by 1 % at most from the first image of a group are the same pixel size (e.g. 0.5047 and 0.5048 microns).
		if (reportParentDir == "" || reportPixelUnitStr == "") return;
		indexInt = -1;
		for (k = 0; k < reportPixelUnitArray.length; k++) {
			if (indexInt >= 0) continue;
			if (reportPixelUnitArray[k] != reportPixelUnitStr) continue;
			if (reportPixelUnitStr == "not calibrated") indexInt = k;
			else if (isSamePixelSize(reportPixelWidthNum, reportPixelRefWArray[k]) && isSamePixelSize(reportPixelHeightNum, reportPixelRefHArray[k])) indexInt = k;
		}
		if (indexInt < 0) {
			indexInt = reportPixelUnitArray.length;
			reportPixelUnitArray[indexInt] = reportPixelUnitStr;
			reportPixelRefWArray[indexInt] = reportPixelWidthNum;
			reportPixelRefHArray[indexInt] = reportPixelHeightNum;
			reportPixelMinWArray[indexInt] = reportPixelWidthNum;
			reportPixelMaxWArray[indexInt] = reportPixelWidthNum;
			reportPixelMinHArray[indexInt] = reportPixelHeightNum;
			reportPixelMaxHArray[indexInt] = reportPixelHeightNum;
			reportPixelSquareArray[indexInt] = 1;
			reportPixelCountArray[indexInt] = 0;
			reportPixelImagesArray[indexInt] = "";
		}
		reportPixelMinWArray[indexInt] = minOf(reportPixelMinWArray[indexInt], reportPixelWidthNum);
		reportPixelMaxWArray[indexInt] = maxOf(reportPixelMaxWArray[indexInt], reportPixelWidthNum);
		reportPixelMinHArray[indexInt] = minOf(reportPixelMinHArray[indexInt], reportPixelHeightNum);
		reportPixelMaxHArray[indexInt] = maxOf(reportPixelMaxHArray[indexInt], reportPixelHeightNum);
		if (!isSamePixelSize(reportPixelHeightNum, reportPixelWidthNum)) reportPixelSquareArray[indexInt] = 0;
		reportPixelCountArray[indexInt] = reportPixelCountArray[indexInt] + 1;
		if (reportPixelImagesArray[indexInt] != "") reportPixelImagesArray[indexInt] = reportPixelImagesArray[indexInt] + ", ";
		reportPixelImagesArray[indexInt] = reportPixelImagesArray[indexInt] + imgTitle;
		reportPixelUnitStr = "";
	}

	function isSamePixelSize(valueNum, refNum) {
		// 1 if valueNum differs by 1 % at most from refNum
		if (abs(valueNum - refNum) <= 0.01 * abs(refNum)) return 1;
		return 0;
	}

	function getReportPixelSizeText() {
		// Analysis report: pixel size of the images processed (range of each group of sizes). Several groups: the images
		// of the other groups than the most frequent one are listed.
		if (reportPixelUnitArray.length == 0) return "";
		mainInt = 0;
		for (k = 0; k < reportPixelUnitArray.length; k++) {
			if (reportPixelCountArray[k] > reportPixelCountArray[mainInt]) mainInt = k;
		}
		groupStr = getPixelGroupText(mainInt);
		textStr = groupStr + " (" + reportPixelCountArray[mainInt] + " image(s))";
		if (reportPixelUnitArray.length == 1) return textStr;
		textStr = "several values! " + textStr;
		for (k = 0; k < reportPixelUnitArray.length; k++) {
			if (k == mainInt) continue;
			groupStr = getPixelGroupText(k);
			textStr = textStr + "; " + groupStr + " (" + reportPixelCountArray[k] + " image(s): " + reportPixelImagesArray[k] + ")";
		}
		return textStr;
	}

	function getPixelGroupText(k) {
		// Pixel size of a group: one value, or the range of the values (min-max); "width x height" if the pixels are not square
		if (reportPixelUnitArray[k] == "not calibrated") return "not calibrated (sizes in pixels)";
		unitStr = reportPixelUnitArray[k];
		if (unitStr == "micron") unitStr = "microns";
		if (unitStr == "inch") unitStr = "inches";
		if (reportPixelSquareArray[k] == 1) {
			minNum = minOf(reportPixelMinWArray[k], reportPixelMinHArray[k]);
			maxNum = maxOf(reportPixelMaxWArray[k], reportPixelMaxHArray[k]);
			rangeStr = getRangeText(minNum, maxNum);
			textStr = rangeStr + " " + unitStr;
			return textStr;
		}
		widthStr = getRangeText(reportPixelMinWArray[k], reportPixelMaxWArray[k]);
		heightStr = getRangeText(reportPixelMinHArray[k], reportPixelMaxHArray[k]);
		textStr = widthStr + " x " + heightStr + " " + unitStr;
		return textStr;
	}

	function getRangeText(minNum, maxNum) {
		// "min-max", or one value if both are written the same way
		minStr = getReportNumberText(minNum);
		maxStr = getReportNumberText(maxNum);
		if (minStr == maxStr) return minStr;
		textStr = minStr + "-" + maxStr;
		return textStr;
	}

	function getReportNumberText(valueNum) {
		// Number with 4 significant digits, without the final zeros (0.3250 -> 0.325, 0.00032500 -> 0.000325, 1.0000 -> 1):
		// small pixel sizes (mm, inch) keep their digits
		decimalInt = 4;
		if (valueNum > 0 && valueNum < 1) decimalInt = 3 - floor(log(valueNum) / log(10));
		if (decimalInt > 9) decimalInt = 9;
		valueStr = d2s(valueNum, decimalInt);
		valueStr = replace(valueStr, "0+$", "");
		valueStr = replace(valueStr, "\\.$", "");
		return valueStr;
	}

	function endAnalysisReport(statusStr) {
		// Write the result of this run in the analysis report (only once): completed, stopped, aborted, ended or error:<message>
		if (reportParentDir == "") return;
		durationSecInt = round((getTime() - reportStartTimeNum) / 1000);
		pixelSizeStr = getReportPixelSizeText();
		pixelResultStr = "";
		if (pixelSizeStr != "") pixelResultStr = "||Pixel size||" + pixelSizeStr;
		runMacro(utilsDir + "writeAnalysisReport.ijm", "end||" + reportParentDir + "||" + statusStr + "||" + reportCountLabelStr + "||" + reportDoneInt + "||" +
				 reportTotalInt + "||" + durationSecInt + pixelResultStr + reportResultStr);
		reportParentDir = "";
	}
}
