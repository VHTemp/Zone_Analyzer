/**
 * @name        getTableValue
 * @location    Fiji/macros/za_library/utils/
 * @description Check that a column exists in an open table and return the value of a cell.
 *              (Former function checkAndGetColumn of interactiveSegmentation.)
 *
 * @usage       valueStr = runMacro(utilsDir + "getTableValue.ijm", tableNameStr + "||" + columnNameStr + "||" + rowInt + "||" + typeStr);
 *              if (valueStr == "[missing]") ...           // the column does not exist
 *              valueNum = parseFloat(valueStr);           // for numbers
 *
 * @param tableNameStr   title of the open table (e.g. "thresholdSetting.csv")
 * @param columnNameStr  name of the column
 * @param rowInt         index of the row
 * @param typeStr        "num" (numeric value) or "str" (text value)
 *
 * @return      the value as a string, or "[missing]" if the table, the column or the row does not exist
 *
 * @output      nothing
 */

// Plan (in runMainCode)
// 1. Initialization
// 2. Main code

var macroNameStr = "getTableValue"; // name of the macro: shows in the Debug window where the code stopped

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
	print("call: getTableValue");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 4) exit("getTableValue: 4 arguments expected (tableNameStr||columnNameStr||rowInt||typeStr)");
	tableNameStr = argArray[0];
	columnNameStr = argArray[1];
	rowInt = parseInt(argArray[2]);
	typeStr = toLowerCase(argArray[3]);

	//===========================================================//
	// 2. Main code
	if (!isOpen(tableNameStr)) {
		print("getTableValue: table " + tableNameStr + " is not open");
		return "[missing]";
	}
	if (!Table.columnExists(columnNameStr, tableNameStr)) {
		print("getTableValue: column **" + columnNameStr + "** NOT found in " + tableNameStr);
		return "[missing]";
	}
	if (rowInt >= Table.size(tableNameStr)) {
		print("getTableValue: row " + rowInt + " does not exist in " + tableNameStr);
		return "[missing]";
	}

	if (typeStr == "num") valueStr = "" + Table.get(columnNameStr, rowInt, tableNameStr);
	else valueStr = Table.getString(columnNameStr, rowInt, tableNameStr);
	print("Column **" + columnNameStr + "** found and contains: " + valueStr);
	return valueStr;
}
