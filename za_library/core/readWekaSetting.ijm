/**
 * @name        readWekaSetting
 * @location    Fiji/macros/za_library/core/
 * @description Read the training settings of a Weka model (trainingSetting.csv of the model folder).
 *              Empty cells of the table (columns of different lengths) are ignored.
 *
 * @usage       settingStr = runMacro(coreDir + "readWekaSetting.ijm", modelDir);
 *              Fields (separated by "||"), values separated by ",":
 *                nameChannels=DAPI,GFP||useForTraining=1,1||colorChannel=Magenta,Green||convertToRGB=composite||classList=Nuclei,Background
 *              convertToRGB: "rgb image" (RGB images), "composite" (2 or 3 channels merged), "single channel" (one channel),
 *              or, for the models of previous versions, "rgb image" / "stack image" (channels merged)
 *
 * @param modelDir  folder of the Weka model (ending with "_WekaModel/")
 *
 * @return      the settings as described above, or "stop macro" if trainingSetting.csv is missing or corrupted
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions

var macroNameStr = "readWekaSetting"; // name of the macro: shows in the Debug window where the code stopped

macro "readWekaSetting" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: readWekaSetting");

	modelDir = getArgument();
	if (!endsWith(modelDir, "/") && !endsWith(modelDir, "\\")) modelDir = modelDir + "/";
	tablePath = modelDir + "trainingSetting.csv";
	tableNameStr = "trainingSetting.csv";

	//===========================================================//
	// 2. Main code
	if (!File.exists(tablePath)) {
		showMessage("Zone Analyzer", "The Weka model does not contain trainingSetting.csv:\n" + modelDir);
		return "stop macro";
	}
	close(tableNameStr);
	Table.open(tablePath);
	if (!Table.columnExists("classList", tableNameStr) || !Table.columnExists("nameChannels", tableNameStr)) {
		close(tableNameStr);
		showMessage("Zone Analyzer", "trainingSetting.csv is corrupted (columns classList / nameChannels missing):\n" + modelDir);
		return "stop macro";
	}

	nameChannelArray = getColumnValues("nameChannels", -1);
	channelCountInt = nameChannelArray.length;
	if (channelCountInt == 1 && nameChannelArray[0] == "RBG") nameChannelArray[0] = "RGB"; // typo of previous versions

	useForTrainingArray = newArray(channelCountInt);
	colorChannelArray = newArray(channelCountInt);
	for (c = 0; c < channelCountInt; c++) {
		useForTrainingArray[c] = 1;
		colorChannelArray[c] = "Grays";
	}
	if (Table.columnExists("useForTraining", tableNameStr)) useForTrainingArray = getColumnValues("useForTraining", channelCountInt);
	if (Table.columnExists("colorChannel", tableNameStr)) colorChannelArray = getColumnValues("colorChannel", channelCountInt);

	convertToRgbStr = "stack image";
	if (nameChannelArray[0] == "RGB") convertToRgbStr = "rgb image";
	if (Table.columnExists("convertToRGB", tableNameStr)) {
		valueStr = toLowerCase(Table.getString("convertToRGB", 0, tableNameStr));
		if (valueStr == "rgb image" || valueStr == "stack image" || valueStr == "composite" || valueStr == "single channel") convertToRgbStr = valueStr;
	}
	classArray = getColumnValues("classList", -1);
	close(tableNameStr);

	settingStr = "nameChannels=" + String.join(nameChannelArray, ",") +
				 "||useForTraining=" + String.join(useForTrainingArray, ",") +
				 "||colorChannel=" + String.join(colorChannelArray, ",") +
				 "||convertToRGB=" + convertToRgbStr +
				 "||classList=" + String.join(classArray, ",");
	print("Weka setting: " + settingStr);
	return settingStr;

	//===========================================================//
	// 3. Functions

	function getColumnValues(columnNameStr, rowCountInt) {
		// Values of a column. rowCountInt = -1: all non-empty values; otherwise the first rowCountInt values.
		valueArray = newArray();
		countInt = 0;
		sizeInt = Table.size(tableNameStr);
		if (rowCountInt >= 0 && rowCountInt < sizeInt) sizeInt = rowCountInt;
		for (r = 0; r < sizeInt; r++) {
			valueStr = String.trim(Table.getString(columnNameStr, r, tableNameStr));
			if (rowCountInt < 0 && (valueStr == "" || valueStr == "NaN" || valueStr == "0")) continue;
			valueArray[countInt] = valueStr;
			countInt++;
		}
		return valueArray;
	}
}
