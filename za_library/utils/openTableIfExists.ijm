/**
 * @name        openTableIfExists
 * @location    Fiji/macros/za_library/utils/
 * @description Open a table saved in a folder if it is not open yet, and select it.
 *
 * @usage       isOpenedStr = runMacro(utilsDir + "openTableIfExists.ijm", tableNameStr + "||" + tableDir);
 *
 * @param tableNameStr  name of the table, with its extension (e.g. "usedChannels.csv")
 * @param tableDir      folder where the table is saved
 *
 * @return      "1" if the table is open (and selected), "0" if it was neither open nor found in tableDir
 *
 * @output      nothing
 */

// Plan (in runMainCode)
// 1. Initialization
// 2. Main code

var macroNameStr = "openTableIfExists"; // name of the macro: shows in the Debug window where the code stopped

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
	print("call: openTableIfExists");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("openTableIfExists: 2 arguments expected (tableNameStr||tableDir)");
	tableNameStr = argArray[0];
	tableDir = argArray[1];
	if (!endsWith(tableDir, "/") && !endsWith(tableDir, "\\")) tableDir = tableDir + "/";

	//===========================================================//
	// 2. Main code
	if (!isOpen(tableNameStr)) {
		if (File.exists(tableDir + tableNameStr)) {
			Table.open(tableDir + tableNameStr);
		} else {
			print("ERROR: " + tableNameStr + " is neither open in ImageJ nor present in " + tableDir);
			return "0";
		}
	}
	selectWindow(tableNameStr);
	return "1";
}
