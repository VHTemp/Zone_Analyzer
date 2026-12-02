/**
 * @name        selectChannels
 * @location    Fiji/macros/za_library/core/
 * @description Define which channels are used (e.g. to define the Zones Of Interest with a segmenter).
 *              The choice is saved in usedChannels.csv. If this file exists and the user wants to use the same
 *              settings, the saved choice is returned directly; otherwise the user chooses the channels.
 *              (Former code of ZOI_Segmentation and Interactive_Segmentation_(Grayscale).)
 *
 * @usage       usedChannelsStr = runMacro(coreDir + "selectChannels.ijm", zoiSettingDir + "||" + String.join(nameChannelArray, ",") + "||" + useSameSettingStr);
 *              usedChannelArray = split(usedChannelsStr, ",");
 *
 * @param channelSettingDir  folder where usedChannels.csv is saved (e.g. za_setting/ZOI/Whole-tissue/)
 * @param nameChannelsStr    names of all channels (from general_setting.csv), separated by ","
 * @param useSameSettingStr  "yes" to reuse the saved choice if it exists, "no" to ask the user again
 * @param messageStr         (optional) message displayed above the checkboxes (lines separated by "\n")
 *
 * @return      names of the used channels separated by ",", or "stop macro"
 *
 * @output      channelSettingDir/usedChannels.csv (columns nameChannelUse, indexChannelUse, nameChannelNotUse, indexChannelNotUse)
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions

var macroNameStr = "selectChannels"; // name of the macro: shows in the Debug window where the code stopped
var nameChannelArray;

macro "selectChannels" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: selectChannels");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 3) exit("selectChannels: 3 arguments expected (channelSettingDir||nameChannelsStr||useSameSettingStr)");
	channelSettingDir = argArray[0];
	if (!endsWith(channelSettingDir, "/") && !endsWith(channelSettingDir, "\\")) channelSettingDir = channelSettingDir + "/";
	nameChannelArray = split(argArray[1], ",");
	useSameSettingStr = toLowerCase(argArray[2]);
	messageStr = "";
	if (argArray.length > 3) messageStr = argArray[3];
	tablePath = channelSettingDir + "usedChannels.csv";

	//===========================================================//
	// 2. Main code

	// RGB images: nothing to choose
	if (nameChannelArray.length == 1 && nameChannelArray[0] == "RGB") return "RGB";

	// Previous choice
	previousUsedArray = newArray();
	if (File.exists(tablePath)) previousUsedArray = readUsedChannels(tablePath);
	if (useSameSettingStr == "yes" && previousUsedArray.length > 0) {
		usedChannelsStr = String.join(previousUsedArray, ",");
		print("Channels used (saved setting): " + usedChannelsStr);
		return usedChannelsStr;
	}

	// Ask the user
	defaultArray = newArray(nameChannelArray.length);
	for (c = 0; c < nameChannelArray.length; c++) {
		defaultArray[c] = true;
		if (previousUsedArray.length > 0) defaultArray[c] = isInArray(nameChannelArray[c], previousUsedArray);
	}

	usedChannelArray = newArray();
	while (usedChannelArray.length == 0) {
		Dialog.create("Choose Channels");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		if (messageStr != "") Dialog.addMessage(messageStr);
		Dialog.addMessage("Choose the channel(s) to use:");
		Dialog.addCheckboxGroup(nameChannelArray.length, 1, nameChannelArray, defaultArray);
		Dialog.show();

		usedChannelArray = newArray();
		usedIndexArray = newArray();
		notUsedChannelArray = newArray();
		notUsedIndexArray = newArray();
		useCountInt = 0;
		notUseCountInt = 0;
		for (c = 0; c < nameChannelArray.length; c++) {
			if (Dialog.getCheckbox()) {
				print(nameChannelArray[c] + " chosen");
				usedChannelArray[useCountInt] = nameChannelArray[c];
				usedIndexArray[useCountInt] = c;
				useCountInt++;
			} else {
				print(nameChannelArray[c] + " won't be used");
				notUsedChannelArray[notUseCountInt] = nameChannelArray[c];
				notUsedIndexArray[notUseCountInt] = c;
				notUseCountInt++;
			}
		}
		if (usedChannelArray.length == 0) showMessage("Zone Analyzer", "Please choose at least one channel.");
	}

	// Save the choice (same columns as previous versions)
	Table.create("usedChannels.csv");
	Table.setColumn("nameChannelUse", usedChannelArray);
	Table.setColumn("indexChannelUse", usedIndexArray);
	if (notUsedChannelArray.length > 0) {
		Table.setColumn("nameChannelNotUse", notUsedChannelArray);
		Table.setColumn("indexChannelNotUse", notUsedIndexArray);
	}
	Table.update;
	Table.save(tablePath);
	close("usedChannels.csv");

	usedChannelsStr = String.join(usedChannelArray, ",");
	return usedChannelsStr;

	//===========================================================//
	// 3. Functions

	function readUsedChannels(tablePath) {
		// Read the names of the used channels from usedChannels.csv. Only names present in nameChannelArray are kept.
		// (Indexes are not read: in tables with columns of different lengths, empty numeric cells are read as 0.)
		close("usedChannels.csv");
		Table.open(tablePath);
		usedArray = newArray();
		countInt = 0;
		if (Table.size("usedChannels.csv") > 0 && Table.columnExists("nameChannelUse", "usedChannels.csv")) {
			for (r = 0; r < Table.size("usedChannels.csv"); r++) {
				nameChannel = Table.getString("nameChannelUse", r, "usedChannels.csv");
				if (isInArray(nameChannel, nameChannelArray)) {
					usedArray[countInt] = nameChannel;
					countInt++;
				}
			}
		}
		close("usedChannels.csv");
		return usedArray;
	}

	function isInArray(valueStr, inputArray) {
		// Return 1 if valueStr is an element of inputArray
		for (i = 0; i < inputArray.length; i++) {
			if ("" + inputArray[i] == valueStr) return 1;
		}
		return 0;
	}
}
