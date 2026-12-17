/**
 * @name        ensureTable
 * @location    Fiji/macros/za_library/utils/
 * @description Check whether a table is open or saved in a folder. If neither, create an empty table and save it.
 *
 * @usage       isTablePresentStr = runMacro(utilsDir + "ensureTable.ijm", tableNameStr + "||" + tableDir);
 *
 * @param tableNameStr  name of the table, with its extension (e.g. "thresholdSetting.csv")
 * @param tableDir      folder where the table is (or will be) saved
 *
 * @return      "1" if the table already existed (open or saved), "0" if it has just been created
 *
 * @output      tableDir/tableNameStr (empty table) if it did not exist
 */

// Plan (in runMainCode)
// 1. Initialization
// 2. Main code

var macroNameStr = "ensureTable"; // name of the macro: shows in the Debug window where the code stopped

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
	print("call: ensureTable");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("ensureTable: 2 arguments expected (tableNameStr||tableDir)");
	tableNameStr = argArray[0];
	tableDir = argArray[1];
	if (!endsWith(tableDir, "/") && !endsWith(tableDir, "\\")) tableDir = tableDir + "/";

	//===========================================================//
	// 2. Main code
	if (isOpen(tableNameStr)) {
		print(tableNameStr + " already open");
		return "1";
	}
	if (File.exists(tableDir + tableNameStr)) {
		print(tableNameStr + " already present in " + tableDir);
		return "1";
	}
	Table.create(tableNameStr);
	Table.save(tableDir + tableNameStr);
	print(tableNameStr + " created and saved in " + tableDir);
	return "0";
}
