/**
 * @name        initializeProject
 * @location    Fiji/macros/za_library/core/
 * @description Prepare the project folder (parent folder of the image folder) for Zone Analyzer:
 *                - create the folders za_setting (+ SOI, ZOI), SOI, ZOI and Quantification if they do not exist
 *                - rename the images whose name contains spaces (spaces replaced by "_"), after confirmation.
 *                  The files linked to these images (ZOI .zip, SOI folders, probability maps, colocalization folders)
 *                  are renamed too.
 *                - create za_setting/general_setting.csv (name, color and position of each channel) if it does not exist
 *                - write / update how_to_cite.txt in the project folder
 *
 * @usage       retStr = runMacro(coreDir + "initializeProject.ijm", imgDir + "||" + scriptNameStr + "||" + toolKeysStr);
 *              if (retStr == "stop macro" || retStr == "[aborted]") exit;
 *
 * @param imgDir         folder containing the images
 * @param scriptNameStr  name of the script of the menu (written in how_to_cite.txt)
 * @param toolKeysStr    (optional) tools used by the script, separated by ",": imagej, morpholibj, weka, stardist
 *
 * @return      "ok", or "stop macro" if the user stops or if the project cannot be initialized
 *
 * @output      folders za_setting/, za_setting/SOI/, za_setting/ZOI/, SOI/, ZOI/, Quantification/
 *              za_setting/general_setting.csv
 *              how_to_cite.txt
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions

var macroNameStr = "initializeProject"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, imgDir, parentDir, settingDir;

macro "initializeProject" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: initializeProject");
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("initializeProject: at least 2 arguments expected (imgDir||scriptNameStr)");
	imgDir = argArray[0];
	scriptNameStr = argArray[1];
	toolKeysStr = "imagej";
	if (argArray.length > 2) toolKeysStr = argArray[2];

	if (!endsWith(imgDir, "/") && !endsWith(imgDir, "\\")) imgDir = imgDir + "/";
	if (!File.isDirectory(imgDir)) {
		showMessage("Zone Analyzer", "The image folder does not exist:\n" + imgDir);
		return "stop macro";
	}
	parentDir = File.getParent(imgDir) + "/";
	settingDir = parentDir + "za_setting/";

	//===========================================================//
	// 2. Main code

	// Folders of the project
	runMacro(utilsDir + "ensureDirectories.ijm", "za_setting,SOI,ZOI,Quantification||" + parentDir);
	runMacro(utilsDir + "ensureDirectories.ijm", "SOI,ZOI||" + settingDir);

	// Images
	imgListStr = runMacro(utilsDir + "getImageList.ijm", imgDir);
	if (imgListStr == "") {
		showMessage("Zone Analyzer", "No image (.tif / .tiff) found in:\n" + imgDir);
		return "stop macro";
	}
	isRenamed = renameImagesWithSpace(imgListStr);
	if (!isRenamed) return "stop macro";

	// General setting (channels)
	print("Look for Zone Analyzer setting...");
	print("Setting should be in: " + settingDir);
	if (File.exists(settingDir + "general_setting.csv")) {
		print("Setting found");
	} else {
		print("Setting not found: define the channels");
		imgArray = split(runMacro(utilsDir + "getImageList.ijm", imgDir), "(\\|\\|)");
		retStr = defineGeneralSetting(imgArray[0]);
		if (retStr != "ok") return "stop macro";
	}

	// Citation file
	runMacro(utilsDir + "writeCitation.ijm", parentDir + "||" + toolKeysStr + "||" + scriptNameStr);
	return "ok";

	//===========================================================//
	// 3. Functions

	function renameImagesWithSpace(imgListStr) {
		// Rename the images (and the files linked to them) whose name contains a space. Return 1 if ok, 0 if stopped.
		imgArray = split(imgListStr, "(\\|\\|)");
		toRenameArray = newArray();
		countInt = 0;
		for (i = 0; i < imgArray.length; i++) {
			if (indexOf(imgArray[i], " ") >= 0) {
				toRenameArray[countInt] = imgArray[i];
				countInt++;
			}
		}
		if (countInt == 0) return 1;

		// Check that the new names are free
		conflictStr = "";
		for (i = 0; i < toRenameArray.length; i++) {
			newNameStr = replace(toRenameArray[i], " ", "_");
			if (File.exists(imgDir + newNameStr)) conflictStr = conflictStr + "\n - " + toRenameArray[i] + " -> " + newNameStr;
		}
		if (conflictStr != "") {
			showMessage("Zone Analyzer", "Some images contain spaces in their name, but they cannot be renamed\n" +
						"because an image with the new name already exists:" + conflictStr +
						"\n \nPlease rename these images manually (without spaces) and restart the macro.");
			return 0;
		}

		Dialog.create("Rename Images");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage(countInt + " image name(s) contain spaces, which can cause errors in ImageJ.");
		Dialog.addMessage("Zone Analyzer will rename the original images (spaces replaced by '_'),\n" +
						  "as well as the files linked to them (ZOI, SOI, probability maps, colocalizations).");
		Dialog.addMessage("Example: " + toRenameArray[0] + " -> " + replace(toRenameArray[0], " ", "_"));
		Dialog.addChoice("What do you want to do?", newArray("Rename Images", "Stop Macro"));
		Dialog.show();
		if (toLowerCase(Dialog.getChoice()) != "rename images") {
			print("The user stopped the macro (image renaming refused)");
			return 0;
		}

		zoiRootDir = parentDir + "ZOI/";
		soiDir = parentDir + "SOI/";
		probaMapsDir = soiDir + "ProbaMaps/";
		colocDir = parentDir + "Colocalization/";
		segmenterArray = newArray();
		if (File.isDirectory(zoiRootDir)) segmenterArray = getFileList(zoiRootDir);

		for (i = 0; i < toRenameArray.length; i++) {
			oldNameStr = toRenameArray[i];
			newNameStr = replace(oldNameStr, " ", "_");
			renameFile(imgDir + oldNameStr, imgDir + newNameStr);
			// ZOI: one .zip per image in each segmenter folder
			for (s = 0; s < segmenterArray.length; s++) {
				segmenterSubDir = zoiRootDir + segmenterArray[s];
				if (!File.isDirectory(segmenterSubDir)) continue;
				if (!endsWith(segmenterSubDir, "/") && !endsWith(segmenterSubDir, "\\")) segmenterSubDir = segmenterSubDir + "/";
				if (File.exists(segmenterSubDir + oldNameStr + ".zip")) renameFile(segmenterSubDir + oldNameStr + ".zip", segmenterSubDir + newNameStr + ".zip");
			}
			// SOI: one folder per image
			if (File.isDirectory(soiDir + oldNameStr)) renameFile(soiDir + oldNameStr, soiDir + newNameStr);
			// Probability maps: one folder per image
			if (File.isDirectory(probaMapsDir + oldNameStr)) renameFile(probaMapsDir + oldNameStr, probaMapsDir + newNameStr);
			// Colocalizations: one folder per image
			if (File.isDirectory(colocDir + oldNameStr)) renameFile(colocDir + oldNameStr, colocDir + newNameStr);
		}
		print(countInt + " image(s) renamed");
		return 1;
	}

	function renameFile(oldPath, newPath) {
		// Rename a file or a folder and report it in the Log
		isDone = File.rename(oldPath, newPath);
		if (isDone) print("Renamed: " + oldPath + " -> " + File.getName(newPath));
		else print("WARNING: could not rename " + oldPath);
	}

	function defineGeneralSetting(firstImgTitle) {
		// Ask the name and the color of each channel, using the first image, and save general_setting.csv
		imgTitle = runMacro(utilsDir + "openImage.ijm", imgDir + firstImgTitle);
		if (imgTitle == "[aborted]") return "stop macro";
		runMacro(utilsDir + "setImgLocation.ijm");
		getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);

		if (bitDepth() == 24) {
			print("Define setting for RGB images");
			Table.create("general_setting.csv");
			Table.set("nameChannel", 0, "RGB");
			Table.update;
			Table.save(settingDir + "general_setting.csv");
			close("general_setting.csv");
			close(imgTitle);
			return "ok";
		}

		if (channelsInt > 1) {
			print("Define setting for non-RGB multichannel images");
			run("Split Channels");
			runMacro(utilsDir + "setMultipleImagesLocation.ijm");
		} else {
			print("Define setting for non-RGB single-channel images");
		}

		lutArray = getList("LUTs");
		nameChannelArray = newArray(channelsInt);
		colorChannelArray = newArray(channelsInt);
		positionChannelArray = newArray(channelsInt);
		for (c = 0; c < channelsInt; c++) {
			if (channelsInt > 1) channelTitleStr = "C" + (c + 1) + "-" + imgTitle;
			else channelTitleStr = imgTitle;
			selectImage(channelTitleStr);
			runMacro(utilsDir + "setImgLocation.ijm");
			runMacro(utilsDir + "setBCLocation.ijm");
			selectImage(channelTitleStr);
			positionChannelArray[c] = c;

			nameChannel = "";
			while (nameChannel == "") {
				Dialog.createNonBlocking("Channel " + (c + 1));
				Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
				Dialog.addMessage("Specify the name and the color of channel " + (c + 1) + " (image " + channelTitleStr + ").");
				Dialog.addMessage("The name of the channel is usually the name of the marker (e.g. DAPI).");
				Dialog.addString("Name of the channel:", "", 20);
				Dialog.addChoice("Color of the channel:", lutArray);
				Dialog.show();
				nameChannel = String.trim(Dialog.getString());
				colorChannelArray[c] = Dialog.getChoice();
				nameChannel = cleanChannelName(nameChannel);
				for (k = 0; k < c; k++) {
					if (nameChannelArray[k] == nameChannel) {
						showMessage("Zone Analyzer", "The name '" + nameChannel + "' is already used by channel " + (k + 1) + ".");
						nameChannel = "";
					}
				}
				if (nameChannel == "") print("Please give a (new) name to channel " + (c + 1));
			}
			nameChannelArray[c] = nameChannel;
			print("Channel " + (c + 1) + ": " + nameChannel + " (" + colorChannelArray[c] + ")");
		}

		Table.create("general_setting.csv");
		Table.setColumn("nameChannel", nameChannelArray);
		Table.setColumn("colorChannel", colorChannelArray);
		Table.setColumn("positionChannel", positionChannelArray);
		Table.update;
		Table.save(settingDir + "general_setting.csv");
		close("general_setting.csv");
		close("B&C");
		run("Close All");
		print("General setting saved in " + settingDir + "general_setting.csv");
		return "ok";
	}

	function cleanChannelName(nameChannel) {
		// Channel names are used in file names and in lists separated by ",": spaces and "," are replaced by "_"
		cleanNameStr = replace(nameChannel, " ", "_");
		cleanNameStr = replace(cleanNameStr, ",", "_");
		cleanNameStr = replace(cleanNameStr, "|", "_");
		if (cleanNameStr != nameChannel) print("Channel name '" + nameChannel + "' changed to '" + cleanNameStr + "'");
		return cleanNameStr;
	}
}
