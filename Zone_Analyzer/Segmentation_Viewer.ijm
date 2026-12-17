/**
 * @name        Segmentation_Viewer
 * @location    Fiji/plugins/Zone_Analyzer/Validation/
 * @description Script of the Zone Analyzer menu used to check the Zones Of Interest (ZOI), the Signals Of Interest
 *              (SOI) and the colocalizations defined previously (ZOI_segmentation, SOI segmentation scripts and
 *              Colocalization_analysis).
 *              Each image is shown as a stack: first slice = merge of all the channels, next slices = each channel
 *              in gray (an RGB image is shown alone). The display range of the channels is not changed.
 *              One copy of this stack is shown for each element checked (a segmenter, a SOI or a colocalization),
 *              with the ROIs drawn on every slice. The copies are named by the element and tiled in the left part
 *              of the screen (65 % of the width, 90 % of the height), with a fixed size: in columns of 3 windows at
 *              most, or in rows of 3 windows at most if the image is higher than wide. They are synchronized:
 *              zoom and position (also with the mouse wheel), cursor and slice (Analyze > Tools > Synchronize Windows).
 *              (see utils/synchronizeWindows.js: the macro language cannot do it)
 *                - ZOI: colors of the zones (see setZoneColors), with the names of the zones
 *                - SOI: color of the channel (lighter, also for <channel>_StarDist), yellow for RGB markers and Weka classes
 *                - Colocalization: SOI of the reference channel that colocalize, in orange
 *
 * @usage       Plugins > Zone Analyzer > Validation > Segmentation Viewer
 *                1. Choose the folder containing the images.
 *                2. Choose what to check: ZOI, SOI or Colocalization, then one or several segmenters / SOI /
 *                   colocalizations.
 *                3. Follow the instructions of the dialog to add another element to check, or to open another image.
 *                   The elements checked are kept when another image is opened: close the window of an element to
 *                   stop checking it. Untick "Synchronize the windows" to move in each window separately.
 *
 * @param       none (the parameters are asked in dialogs)
 *
 * @return      nothing
 *
 * @output      nothing (the images are not modified)
 */

// Plan
// 1. Initialization
// 2. Main code
//    2.1 Working directory and channels
//    2.2 Segmentations found (ZOI, SOI, colocalization)
//    2.3 First element to check
//    2.4 Check the images one by one
// 3. Functions
//    3.1 Working directory and settings
//    3.2 What to check
//    3.3 Display of the images
//    3.4 Drawing of the ROIs
//    3.5 Tools

var macroNameStr = "Segmentation_Viewer"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir;
var imgDir, parentDir, settingDir, soiDir, zoiDir, colocDir;
var imgArray, nameChannelArray, colorChannelArray;
var zoiNameArray, soiNameArray, colocNameArray;  // what can be checked
var checkTypeArray, checkNameArray;               // what is checked: "ZOI", "SOI" or "Colocalization" + name
var messageStr;                                   // elements that could not be drawn for the current image
var isSyncOn, isSyncAvailable;                    // synchronization of the windows (Synchronize Windows tool)

macro "Segmentation_Viewer" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	retStr = runMacro(coreDir + "setupEnvironment.ijm", "Segmentation Viewer");
	print("call: Segmentation_Viewer");
	if (isStopRequested(retStr)) stopFromCalledMacro(retStr);

	//===========================================================//
	// 2. Main code

	//------------------------------------------------------------
	// 2.1 Working directory and channels
	askWorkingDirectory();
	initializeWorkingDirectory();
	loadGeneralSetting();

	//------------------------------------------------------------
	// 2.2 Segmentations found (ZOI, SOI, colocalization)
	listSegmentations();
	if (zoiNameArray.length + soiNameArray.length + colocNameArray.length == 0) {
		stopMacro("No segmentation (ZOI, SOI or colocalization) found in:\n" + parentDir);
	}

	//------------------------------------------------------------
	// 2.3 First element to check
	checkTypeArray = newArray();
	checkNameArray = newArray();
	while (checkNameArray.length == 0) askWhatToCheck();

	//------------------------------------------------------------
	// 2.4 Check the images one by one
	setBatchMode(true);
	isSyncOn = 1;
	isSyncAvailable = isJavaScriptAvailable();
	if (!isSyncAvailable) {
		print("WARNING: the windows cannot keep a fixed size and be synchronized (JavaScript not available).");
		print("To synchronize them: Analyze > Tools > Synchronize Windows, then select the windows in the list.");
	}
	imgIndex = 0;
	showImage(imgIndex);
	synchronizeWindows(1);

	radButArray = newArray("Check something else in this image", "Open next image", "Open previous image",
						   "Open a specific image", "Stop macro");
	lastRadBut = "Open next image";
	while (true) {
		Dialog.createNonBlocking("Segmentation Viewer");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Image " + (imgIndex + 1) + "/" + imgArray.length + ": " + imgArray[imgIndex]);
		if (messageStr != "") Dialog.addMessage(messageStr);
		Dialog.addMessage("Close the window of an element to stop checking it in the next images.");
		Dialog.addRadioButtonGroup("What do you want to do?", radButArray, radButArray.length, 1, lastRadBut);
		if (isSyncAvailable) Dialog.addCheckbox("Synchronize the windows (zoom, position, cursor, slice)", isSyncOn);
		Dialog.show();
		lastRadBut = Dialog.getRadioButton();
		if (isSyncAvailable) isSyncOn = Dialog.getCheckbox();

		//--------------------------------------------------
		if (lastRadBut == "Stop macro") {
			break;

		//--------------------------------------------------
		} else if (lastRadBut == "Check something else in this image") {
			keepOpenElements();
			askWhatToCheck();
			if (isOpen("ROI Manager")) {
				// show the elements added (no window yet), then tile all the windows
				for (e = 0; e < checkNameArray.length; e++) {
					if (!isOpen(checkNameArray[e])) showElement(imgArray[imgIndex], checkTypeArray[e], checkNameArray[e]);
				}
				tileWindows();
			} else {
				// the ROI Manager window was closed: the image is shown again (see openRoiManager)
				showImage(imgIndex);
			}
			lastRadBut = "Open next image";

		//--------------------------------------------------
		} else {
			newIndex = imgIndex;
			if (lastRadBut == "Open next image") {
				newIndex = imgIndex + 1;
				if (newIndex >= imgArray.length) {
					showMessage("Zone Analyzer", "The last image was reached: back to the first image.");
					newIndex = 0;
				}
			} else if (lastRadBut == "Open previous image") {
				newIndex = imgIndex - 1;
				if (newIndex < 0) {
					showMessage("Zone Analyzer", "The first image was reached: back to the last image (" + imgArray.length + ").");
					newIndex = imgArray.length - 1;
				}
			} else if (lastRadBut == "Open a specific image") {
				newIndex = askSpecificImage();
				lastRadBut = "Open next image";
			}

			if (newIndex >= 0) {
				imgIndex = newIndex;
				keepOpenElements();
				while (checkNameArray.length == 0) askWhatToCheck();
				showImage(imgIndex);
			}
		}
		synchronizeWindows(1);
	}

	synchronizeWindows(0); // stops the synchronization
	close("*");
	setBatchMode(false);
	print("Segmentation_Viewer stopped by the user");
	runMacro(utilsDir + "closeAllWindows.ijm");

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Working directory and settings

	function askWorkingDirectory() {
		// Get the folder containing the images
		Dialog.create("Directory");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addDirectory("Choose the folder containing the images:", "");
		Dialog.addMessage("Note: the parent folder should contain the ZOI, SOI and/or Colocalization folders.");
		Dialog.show();
		imgDir = Dialog.getString();
		if (imgDir == "") stopMacro("Please select the folder containing the images.");
		if (!endsWith(imgDir, "/") && !endsWith(imgDir, "\\")) imgDir = imgDir + "/";
	}

	function initializeWorkingDirectory() {
		// Folders of the project and list of the images.
		// Nothing is created: the viewer only reads the folders that exist.
		parentDir = File.getParent(imgDir) + "/";
		settingDir = parentDir + "za_setting/";
		zoiDir = parentDir + "ZOI/";
		soiDir = parentDir + "SOI/";
		colocDir = parentDir + "Colocalization/";

		imgListStr = runMacro(utilsDir + "getImageList.ijm", imgDir);
		if (imgListStr == "") stopMacro("No image (.tif / .tiff) found in:\n" + imgDir);
		imgArray = split(imgListStr, "(\\|\\|)");

		if (!File.exists(settingDir + "general_setting.csv")) {
			stopMacro("general_setting.csv not found in:\n" + settingDir + "\nPlease segment the images (ZOI or SOI) first.");
		}
	}

	function loadGeneralSetting() {
		// Names and colors (LUT) of the channels (general_setting.csv)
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
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
		print("Channels: ");
		Array.print(nameChannelArray);
		print("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
	}

	//------------------------------------------------------------
	// 3.2 What to check

	function listSegmentations() {
		// List what can be checked, and print how many images were segmented for each element:
		//   - ZOI: one folder per segmenter in ZOI/ (one .zip per image)
		//   - SOI: names of the SOI found in SOI/ (one folder per image)
		//   - colocalization: names of the colocalizations found in Colocalization/ (one folder per image)
		print("===================================");
		print("Segmentations found (" + imgArray.length + " images in the image folder)");
		print("-----------------------------------");

		// ZOI: one folder per segmenter
		zoiNameArray = newArray();
		countInt = 0;
		if (File.isDirectory(zoiDir)) {
			folderArray = getFileList(zoiDir);
			for (f = 0; f < folderArray.length; f++) {
				if (!endsWith(folderArray[f], "/")) continue;
				segmenterStr = substring(folderArray[f], 0, lengthOf(folderArray[f]) - 1);
				zipCountInt = 0;
				fileArray = getFileList(zoiDir + segmenterStr + "/");
				for (i = 0; i < fileArray.length; i++) {
					if (endsWith(fileArray[i], ".zip")) zipCountInt++;
				}
				if (zipCountInt == 0) continue;
				zoiNameArray[countInt] = segmenterStr;
				countInt++;
				print("ZOI " + segmenterStr + ": " + zipCountInt + " image(s)");
			}
		}
		if (zoiNameArray.length == 0) print("No ZOI found");
		print("-----------------------------------");

		// SOI and colocalizations: same structure (one folder per image, one file per SOI / colocalization)
		soiNameArray = getElementList(soiDir, "SOI");
		print("-----------------------------------");
		colocNameArray = getElementList(colocDir, "Colocalization");
		print("===================================");
	}

	function getElementList(dir, typeStr) {
		// Names of the SOI (or colocalizations) saved in dir, and number of images saved for each of them
		nameArray = newArray();
		if (!File.isDirectory(dir)) {
			print("No " + typeStr + " found (no folder " + dir + ")");
			return nameArray;
		}
		nameListStr = runMacro(utilsDir + "getSoiNameList.ijm", dir);
		if (nameListStr == "") {
			print("No " + typeStr + " found");
			return nameArray;
		}
		nameArray = split(nameListStr, "(\\|\\|)");
		for (n = 0; n < nameArray.length; n++) {
			savedCountInt = 0;
			for (i = 0; i < imgArray.length; i++) {
				isSaved = runMacro(utilsDir + "isSoiSaved.ijm", dir + "||" + imgArray[i] + "||" + nameArray[n]);
				if (isSaved == "1") savedCountInt++;
			}
			print(typeStr + " " + nameArray[n] + ": " + savedCountInt + " image(s)");
		}
		return nameArray;
	}

	function askWhatToCheck() {
		// Ask what to check (ZOI, SOI or colocalization), then which segmenters / SOI / colocalizations: several
		// elements of the same kind can be checked together. The elements of this kind already shown are ticked.
		//   - element ticked and not shown yet: added to checkTypeArray and checkNameArray (shown by the caller)
		//   - element shown and unticked: removed, and its window is closed
		typeArray = newArray();
		countInt = 0;
		if (zoiNameArray.length > 0) { typeArray[countInt] = "ZOI"; countInt++; }
		if (soiNameArray.length > 0) { typeArray[countInt] = "SOI"; countInt++; }
		if (colocNameArray.length > 0) { typeArray[countInt] = "Colocalization"; countInt++; }

		typeStr = typeArray[0];
		if (typeArray.length > 1) {
			Dialog.create("What To Check");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addRadioButtonGroup("What do you want to check?", typeArray, typeArray.length, 1, typeArray[0]);
			Dialog.show();
			typeStr = Dialog.getRadioButton();
		}

		if (typeStr == "ZOI") {
			nameArray = zoiNameArray;
			labelStr = "Zones of which segmenters?";
		} else if (typeStr == "SOI") {
			nameArray = soiNameArray;
			labelStr = "Which SOI?";
		} else {
			nameArray = colocNameArray;
			labelStr = "Which colocalizations?";
		}

		// Ticked: the elements already shown (the first element if none is shown)
		tickArray = newArray(nameArray.length);
		isAnyShown = 0;
		for (n = 0; n < nameArray.length; n++) {
			if (getElementIndex(nameArray[n]) >= 0) {
				tickArray[n] = 1;
				isAnyShown = 1;
			}
		}
		if (!isAnyShown) tickArray[0] = 1;
		if (nameArray.length > 1) {
			Dialog.create("Choose The " + typeStr);
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage(labelStr);
			Dialog.addCheckboxGroup(nameArray.length, 1, nameArray, tickArray);
			Dialog.show();
			for (n = 0; n < nameArray.length; n++) {
				tickArray[n] = Dialog.getCheckbox();
			}
		}

		for (n = 0; n < nameArray.length; n++) {
			eInt = getElementIndex(nameArray[n]);
			if (tickArray[n] && eInt < 0) {
				eInt = checkNameArray.length;
				checkTypeArray[eInt] = typeStr;
				checkNameArray[eInt] = nameArray[n];
				print("Check " + typeStr + ": " + nameArray[n]);
			} else if (!tickArray[n] && eInt >= 0) {
				removeElement(eInt);
				print("Stop checking " + typeStr + ": " + nameArray[n]);
			}
		}
	}

	function getElementIndex(nameStr) {
		// Index of an element in checkNameArray, or -1 if it is not checked
		for (e = 0; e < checkNameArray.length; e++) {
			if (checkNameArray[e] == nameStr) return e;
		}
		return -1;
	}

	function removeElement(eInt) {
		// Stop checking element eInt: its window is closed and it is removed from checkTypeArray and checkNameArray
		if (isOpen(checkNameArray[eInt])) close(checkNameArray[eInt]);
		keepTypeArray = newArray();
		keepNameArray = newArray();
		countInt = 0;
		for (e = 0; e < checkNameArray.length; e++) {
			if (e == eInt) continue;
			keepTypeArray[countInt] = checkTypeArray[e];
			keepNameArray[countInt] = checkNameArray[e];
			countInt++;
		}
		checkTypeArray = keepTypeArray;
		checkNameArray = keepNameArray;
	}

	function keepOpenElements() {
		// Keep only the elements whose window is still open (the user closes a window to stop checking it)
		keepTypeArray = newArray();
		keepNameArray = newArray();
		countInt = 0;
		for (e = 0; e < checkNameArray.length; e++) {
			if (!isOpen(checkNameArray[e])) continue;
			keepTypeArray[countInt] = checkTypeArray[e];
			keepNameArray[countInt] = checkNameArray[e];
			countInt++;
		}
		checkTypeArray = keepTypeArray;
		checkNameArray = keepNameArray;
	}

	function askSpecificImage() {
		// Ask an image of the image folder (file browser). Return its index, or -1 if cancelled or not found.
		File.setDefaultDir(imgDir);
		pathStr = File.openDialog("Choose an image of the image folder");
		if (pathStr == "") return -1;
		nameStr = File.getName(pathStr);
		for (i = 0; i < imgArray.length; i++) {
			if (imgArray[i] == nameStr) return i;
		}
		showMessage("Zone Analyzer", "This image is not in the image folder:\n" + nameStr + "\n \nImage folder: " + imgDir);
		return -1;
	}

	//------------------------------------------------------------
	// 3.3 Display of the images

	function showImage(imgIndex) {
		// Close the previous image, open the image, arrange it as a stack,
		// then show one copy of the stack for each element checked (tiled, see tileWindows)
		close("*");
		openRoiManager();
		roiManager("reset");
		imgTitle = imgArray[imgIndex];
		print("");
		print("----------------------------------------------");
		print("Image " + (imgIndex + 1) + "/" + imgArray.length + ": " + imgTitle);
		// Note: in batch mode, an image opened by another macro (runMacro) cannot be selected: open() is used here
		open(imgDir + imgTitle);
		arrangeImg(imgTitle);
		messageStr = "";
		for (e = 0; e < checkNameArray.length; e++) {
			showElement(imgTitle, checkTypeArray[e], checkNameArray[e]);
		}
		tileWindows();
	}

	function arrangeImg(imgTitle) {
		// Stack of the image: first slice = merge of all the channels (RGB, colors of general_setting.csv),
		// next slices = each channel in gray. An RGB image is kept alone.
		// The display range of the channels is not changed (no automatic contrast).
		selectImage(imgTitle);
		if (bitDepth() == 24) return;
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
		if (slicesInt > 1 || framesInt > 1) {
			print("WARNING: " + imgTitle + " is not a 2D image: it is shown as it is");
			return;
		}

		// Merge of all the channels, with the colors of general_setting.csv
		if (channelsInt > 1) Stack.setDisplayMode("composite");
		for (c = 0; c < channelsInt; c++) {
			if (channelsInt > 1) Stack.setChannel(c + 1);
			run(getChannelLut(c));
		}
		run("Duplicate...", "title=Merge duplicate");
		run("RGB Color");
		if (channelsInt > 1) {
			// composite image: "RGB Color" creates a new image "Merge (RGB)"
			close("Merge");
			selectImage("Merge (RGB)");
			rename("Merge");
		}

		// Each channel in gray (single channel: copied, so that it comes after the merge in the stack)
		selectImage(imgTitle);
		if (channelsInt > 1) {
			run("Split Channels");
		} else {
			run("Duplicate...", "title=C1-" + imgTitle);
			close(imgTitle);
		}
		for (c = 0; c < channelsInt; c++) {
			selectImage("C" + (c + 1) + "-" + imgTitle);
			rename(getChannelName(c));
			run("Grays");
		}

		// Note: "Images to Stack" uses all the open images, in the order they were created:
		// only the merge and the channels must be open
		run("Images to Stack", "use");
		rename(imgTitle);
	}

	function showElement(imgTitle, typeStr, nameStr) {
		// Copy of the stack of the image, named by the element, with the ROIs of the element drawn on every slice
		selectImage(imgTitle);
		run("Duplicate...", "title=[" + nameStr + "] duplicate");
		selectImage(nameStr);
		if (typeStr == "ZOI") drawZoi(imgTitle, nameStr);
		else if (typeStr == "SOI") drawSoi(imgTitle, nameStr);
		else drawColoc(imgTitle, nameStr);
		selectImage(nameStr);
		setSlice(1);
		setBatchMode("show");
	}

	//------------------------------------------------------------
	// 3.4 Drawing of the ROIs

	function drawZoi(imgTitle, segmenterStr) {
		// Zones of the segmenter: colors of the zones (setZoneColors), thick lines, names of the zones
		zoiPath = zoiDir + segmenterStr + "/" + imgTitle + ".zip";
		if (!File.exists(zoiPath)) {
			addMissingMessage(segmenterStr + ": no ZOI for this image");
			return;
		}
		roiManager("reset");
		roiManager("open", zoiPath);
		runMacro(utilsDir + "setZoneColors.ijm");
		selectImage(segmenterStr);
		lineWidthInt = maxOf(2, round(getMaxSize() / 400));
		moveRoisToOverlay("", lineWidthInt);

		// Names of the zones
		if (Overlay.size == 0) return;
		fontSizeInt = maxOf(12, round(getMaxSize() / 40));
		Overlay.drawLabels(true);
		Overlay.useNamesAsLabels(true);
		Overlay.setLabelFontSize(fontSizeInt, "bold scale");
	}

	function drawSoi(imgTitle, soiNameStr) {
		// SOI: color of the channel (lighter), thin lines (the smallest SOI are a few pixels wide)
		zipPath = getSoiZipPath(soiDir + imgTitle + "/", soiNameStr);
		if (zipPath == "") {
			if (File.exists(soiDir + imgTitle + "/" + soiNameStr + "_abs.txt")) addMissingMessage(soiNameStr + ": no signal in this image");
			else addMissingMessage(soiNameStr + ": not segmented for this image");
			return;
		}
		roiManager("reset");
		roiManager("open", zipPath);
		selectImage(soiNameStr);
		moveRoisToOverlay(getSoiColor(soiNameStr), getSoiLineWidth());
	}

	function drawColoc(imgTitle, colocNameStr) {
		// Colocalization <combination>_in_<reference>: SOI of the reference channel that colocalize with the
		// combination, in orange (same line width as the SOI)
		colocPath = colocDir + imgTitle + "/" + colocNameStr + ".zip";
		if (File.exists(colocPath)) {
			roiManager("reset");
			roiManager("open", colocPath);
			selectImage(colocNameStr);
			moveRoisToOverlay("#FF9900", getSoiLineWidth());
		} else if (File.exists(colocDir + imgTitle + "/" + colocNameStr + "_abs.txt")) {
			addMissingMessage(colocNameStr + ": no colocalization in this image");
		} else {
			addMissingMessage(colocNameStr + ": colocalization not analyzed for this image");
		}
	}

	function moveRoisToOverlay(colorStr, lineWidthInt) {
		// Add the ROIs of the ROI Manager to the overlay of the active image, visible on every slice
		// (colorStr = "": the color of each ROI is kept), then empty the ROI Manager.
		// Note: run("From ROI Manager") is not used: it fails if the user closed the ROI Manager window.
		for (r = 0; r < roiManager("count"); r++) {
			roiManager("select", r);
			Overlay.addSelection(colorStr, lineWidthInt);
			Overlay.setPosition(0);
		}
		roiManager("reset");
		run("Select None");
	}

	function openRoiManager() {
		// The ROI Manager window must be open (the user may have closed it): otherwise, in batch mode, this macro
		// and the macros it calls (setZoneColors) each use their own hidden ROI Manager.
		// The window can only be opened out of batch mode: call this function when no image is open.
		if (isOpen("ROI Manager")) return;
		setBatchMode(false);
		run("ROI Manager...");
		runMacro(utilsDir + "setROIManagerLocation.ijm");
		setBatchMode(true);
	}

	function tileWindows() {
		// Windows of the elements in the image zone of the screen (left: 65 % of the width, top: 90 % of the height),
		// each fitted in a cell of a grid:
		//   - image wider than high: at most 3 windows per column, filled column by column
		//     1 window: the whole zone; 2-3: one column; 4: 2 columns x 2 rows; 5-6: 2 x 3; 7-9: 3 x 3...
		//   - image higher than wide: at most 3 windows per row, filled row by row
		//     1 window: the whole zone; 2-3: one row; 4: 2 rows x 2 columns; 5-6: 2 rows x 3 columns; 7-9: 3 x 3...
		stopWindowTimer(); // otherwise the timer of synchronizeWindows puts the windows back at their old place
		titleArray = newArray();
		countInt = 0;
		for (e = 0; e < checkNameArray.length; e++) {
			if (!isOpen(checkNameArray[e])) continue;
			titleArray[countInt] = checkNameArray[e];
			countInt++;
		}
		if (countInt == 0) return;
		selectImage(titleArray[0]);
		isPortrait = (getHeight() > getWidth());
		if (isPortrait) {
			rowInt = Math.ceil(countInt / 3);
			colInt = Math.ceil(countInt / rowInt);
		} else {
			colInt = Math.ceil(countInt / 3);
			rowInt = Math.ceil(countInt / colInt);
		}
		cellWidthInt = floor(screenWidth * 0.65 / colInt);
		cellHeightInt = floor(screenHeight * 0.90 / rowInt);
		// Twice: a window that has just been shown can still be resized by ImageJ just after the first pass
		for (passInt = 0; passInt < 2; passInt++) {
			if (passInt == 1) wait(150);
			stepXInt = cellWidthInt;
			stepYInt = cellHeightInt;
			for (w = 0; w < countInt; w++) {
				if (isPortrait) {
					colIndex = w % colInt;
					rowIndex = floor(w / colInt);
				} else {
					colIndex = floor(w / rowInt);
					rowIndex = w % rowInt;
				}
				selectImage(titleArray[w]);
				// size of a cell: the image is zoomed to fit in it, then the window takes the size of the image
				setLocation(colIndex * stepXInt, rowIndex * stepYInt, cellWidthInt, cellHeightInt);
				if (w == 0) {
					// the next windows are put side by side, without space between them
					getLocationAndSize(xInt, yInt, stepXInt, stepYInt);
				}
			}
		}
	}

	function synchronizeWindows(keepInt) {
		// Windows shown (see utils/synchronizeWindows.js, the macro language cannot do it):
		//   - their size and location are kept (a zoom no longer enlarges a window),
		//   - isSyncOn = 1: same zoom and position in all the windows, cursor and slice synchronized with the tool
		//     Analyze > Tools > Synchronize Windows,
		//   - keepInt = 0 (end of the macro): everything is stopped.
		// If JavaScript is not available, nothing is done (see isJavaScriptAvailable).
		if (!isSyncAvailable) return;
		isToolOpen = isOpen("Synchronize Windows");
		jsStr = "var keepInt = " + keepInt + "; var syncInt = " + isSyncOn + "; var titlesStr = '';\n"; // all the windows shown
		jsStr = jsStr + File.openAsString(utilsDir + "synchronizeWindows.js");
		eval("script", jsStr);
		if (!isToolOpen && isOpen("Synchronize Windows")) {
			runMacro(utilsDir + "setWindowLocation.ijm", "Synchronize Windows||67||45");
		}
	}

	function isJavaScriptAvailable() {
		// 1 if this ImageJ can run JavaScript (Fiji can), 0 otherwise
		eval("script", "Java.type('ij.IJ').setProperty('ZoneAnalyzer.javaScript', 'ok');");
		if (call("ij.IJ.getProperty", "ZoneAnalyzer.javaScript") == "ok") return 1;
		return 0;
	}

	function stopWindowTimer() {
		// Stop the timer of synchronizeWindows (the windows can be moved and resized again)
		if (!isSyncAvailable) return;
		eval("script", "var t = Java.type('ij.IJ').getProperty('ZoneAnalyzer.windowTimer'); if (t != null) t.stop();");
	}

	function getSoiColor(soiNameStr) {
		// Color of the SOI: color of the channel (general_setting.csv), lighter to be visible on a black background.
		// A SOI <channel>_StarDist (StarDist segmentation) has the color of its channel.
		// Yellow for the SOI that are not a channel (RGB markers, Weka classes) and for the gray channels.
		lutStr = "";
		for (c = 0; c < nameChannelArray.length; c++) {
			if (nameChannelArray[c] == soiNameStr || nameChannelArray[c] + "_StarDist" == soiNameStr) lutStr = toLowerCase(colorChannelArray[c]);
		}
		if (lutStr == "blue") return "#00FFFF";
		if (lutStr == "green") return "#80FF80";
		if (lutStr == "red") return "#FF8080";
		if (lutStr == "magenta") return "#FF80FF";
		if (lutStr == "cyan") return "#80FFFF";
		if (lutStr == "yellow") return "#FFFF80";
		return "#FFFF00";
	}

	//------------------------------------------------------------
	// 3.5 Tools

	function getMaxSize() {
		// Largest dimension (width or height) of the active image, in pixels
		return maxOf(getWidth(), getHeight());
	}

	function getSoiLineWidth() {
		// Width of the lines of the SOI: 1 pixel for an image up to 2999 pixels, 2 pixels up to 4999 pixels...
		return maxOf(1, round(getMaxSize() / 2000));
	}

	function getChannelName(c) {
		// Name of channel c (general_setting.csv), or C<c+1> if the channel is not in general_setting.csv
		if (c < nameChannelArray.length) return nameChannelArray[c];
		return "C" + (c + 1);
	}

	function getChannelLut(c) {
		// Lookup table (color) of channel c (general_setting.csv), or Grays
		if (c < colorChannelArray.length) return colorChannelArray[c];
		return "Grays";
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

	function addMissingMessage(lineStr) {
		// Add a line to the message shown in the dialog (elements that could not be drawn)
		print(lineStr);
		if (messageStr == "") messageStr = lineStr;
		else messageStr = messageStr + "\n" + lineStr;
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
			print("Segmentation Viewer stopped: a called macro ended with an error, or a dialog was cancelled.");
			print("The windows are left open (see the Debug window in case of error).");
			exit;
		}
		stopMacro("");
	}

	function stopMacro(stopMessageStr) {
		// Close everything and stop the macro (the Log and Debug windows are kept)
		setBatchMode("exit and display");
		print("Segmentation_Viewer stopped. " + stopMessageStr);
		runMacro(utilsDir + "closeAllWindows.ijm");
		if (stopMessageStr != "") exit(stopMessageStr);
		exit;
	}
}
