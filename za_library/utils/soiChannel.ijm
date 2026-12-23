/**
 * @name        soiChannel
 * @location    Fiji/macros/za_library/utils/
 * @description Read or write the channel linked to a SOI in za_setting/SOI/soi_channel.csv (one row per SOI).
 *              A SOI whose name is not the name of a channel (Weka class, SOI of StarDist) is linked to the channel
 *              of the image it comes from (e.g. the Weka class "CM" comes from the channel "Mef2a"), or to "none" if it
 *              does not come from one channel (Weka model trained on several channels merged). The gray image of the
 *              linked channel is shown by Colocalization analysis. A SOI is linked to one channel only: the scripts
 *              that create SOI (StarDist segmentation, Weka segmentation) refuse a name already linked to another
 *              channel.
 *              Columns: soiName, nameChannel (name of the channel, or "none"), source (script that defined the link),
 *              date.
 *
 * @usage       linkedChannelStr = runMacro(utilsDir + "soiChannel.ijm", "get||" + settingDir + "||" + soiNameStr);
 *              runMacro(utilsDir + "soiChannel.ijm", "set||" + settingDir + "||" + soiNameStr + "||" + nameChannel + "||" + sourceStr);
 *
 * @param actionStr    "get" (channel linked to the SOI) or "set" (link the SOI to a channel, replaces its row)
 * @param settingDir   folder za_setting/ of the project
 * @param soiNameStr   name of the SOI
 * @param nameChannel  ("set") name of the channel, or "none"
 * @param sourceStr    ("set") script that defines the link (e.g. "StarDist segmentation")
 *
 * @return      "get": name of the channel linked to the SOI, "none", or "" if the SOI is not in the table.
 *              "set": "ok".
 *
 * @output      za_setting/SOI/soi_channel.csv ("set")
 */

// Plan (in runMainCode)
// 1. Initialization
// 2. Main code
// 3. Functions

var macroNameStr = "soiChannel"; // name of the macro: shows in the Debug window where the code stopped

// Batch-safe macro: no "macro" block, the result is returned at the top level. It can be called during the batch
// mode of ImageJ: a "return" inside a block (macro block included) ends the batch mode of the caller and its hidden
// images are lost (see docs/known-bugs.qmd, section 3). The code is in the function runMainCode().
resultStr = runMainCode();
return resultStr;

function runMainCode() {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: soiChannel");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 3) exit("soiChannel: 3 arguments expected at least (get||settingDir||soiName or set||settingDir||soiName||nameChannel||source)");
	actionStr = toLowerCase(argArray[0]);
	settingDir = argArray[1];
	if (!endsWith(settingDir, "/") && !endsWith(settingDir, "\\")) settingDir = settingDir + "/";
	soiNameStr = argArray[2];
	tablePath = settingDir + "SOI/soi_channel.csv";

	//===========================================================//
	// 2. Main code
	// Rows of the table (soiNameArray[r] is linked to channelArray[r])
	soiNameArray = newArray();
	channelArray = newArray();
	sourceArray = newArray();
	dateArray = newArray();
	if (File.exists(tablePath)) {
		close("soi_channel.csv");
		close("za_tempSoiChannel");
		Table.open(tablePath);
		tableTitleStr = Table.title;
		Table.rename(tableTitleStr, "za_tempSoiChannel");
		if (Table.columnExists("soiName", "za_tempSoiChannel") && Table.columnExists("nameChannel", "za_tempSoiChannel")) {
			for (r = 0; r < Table.size("za_tempSoiChannel"); r++) {
				soiNameArray[r] = Table.getString("soiName", r, "za_tempSoiChannel");
				channelArray[r] = Table.getString("nameChannel", r, "za_tempSoiChannel");
				sourceArray[r] = "";
				if (Table.columnExists("source", "za_tempSoiChannel")) sourceArray[r] = Table.getString("source", r, "za_tempSoiChannel");
				dateArray[r] = "";
				if (Table.columnExists("date", "za_tempSoiChannel")) dateArray[r] = Table.getString("date", r, "za_tempSoiChannel");
			}
		} else {
			print("WARNING: " + tablePath + " is corrupted (columns soiName and nameChannel expected): it is created again");
		}
		close("za_tempSoiChannel");
	}
	rowInt = -1;
	for (r = 0; r < soiNameArray.length; r++) {
		if (soiNameArray[r] == soiNameStr) rowInt = r;
	}

	// Channel linked to the SOI
	if (actionStr == "get") {
		if (rowInt < 0) return "";
		linkedChannelStr = channelArray[rowInt];
		return linkedChannelStr;
	}

	// Link of the SOI to a channel (new row, or row of the SOI replaced), table saved again
	if (actionStr != "set") exit("soiChannel: unknown action " + actionStr + " (get or set)");
	if (argArray.length < 5) exit("soiChannel set: 5 arguments expected (set||settingDir||soiName||nameChannel||source)");
	if (rowInt < 0) rowInt = soiNameArray.length;
	soiNameArray[rowInt] = soiNameStr;
	channelArray[rowInt] = argArray[3];
	sourceArray[rowInt] = argArray[4];
	dateArray[rowInt] = getDateText();
	if (!File.isDirectory(settingDir + "SOI/")) File.makeDirectory(settingDir + "SOI/");
	Table.create("za_tempSoiChannel");
	Table.setColumn("soiName", soiNameArray, "za_tempSoiChannel");
	Table.setColumn("nameChannel", channelArray, "za_tempSoiChannel");
	Table.setColumn("source", sourceArray, "za_tempSoiChannel");
	Table.setColumn("date", dateArray, "za_tempSoiChannel");
	Table.update("za_tempSoiChannel");
	Table.save(tablePath, "za_tempSoiChannel");
	close("za_tempSoiChannel");
	print("SOI " + soiNameStr + " linked to the channel " + argArray[3] + " in " + tablePath);
	return "ok";
}

//===========================================================//
// 3. Functions

function getDateText() {
	// Date and time: yyyy-mm-dd hh:mm
	getDateAndTime(yearInt, monthInt, dayOfWeekInt, dayOfMonthInt, hourInt, minuteInt, secondInt, msecInt);
	dateStr = "" + yearInt + "-" + IJ.pad(monthInt + 1, 2) + "-" + IJ.pad(dayOfMonthInt, 2) + " " + IJ.pad(hourInt, 2) + ":" + IJ.pad(minuteInt, 2);
	return dateStr;
}
