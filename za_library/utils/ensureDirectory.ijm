/**
 * @name        ensureDirectory
 * @location    Fiji/macros/za_library/utils/
 * @description Create the folder directoryNameStr inside parentDir if it does not exist yet.
 *
 * @usage       runMacro(utilsDir + "ensureDirectory.ijm", directoryNameStr + "||" + parentDir);
 *
 * @param directoryNameStr  name of the folder to create
 * @param parentDir         folder in which the folder must be created
 *
 * @return      full path of the folder (ending with "/")
 *
 * @output      the folder parentDir/directoryNameStr/
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "ensureDirectory"; // name of the macro: shows in the Debug window where the code stopped

macro "ensureDirectory" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: ensureDirectory");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("ensureDirectory: 2 arguments expected (directoryNameStr||parentDir)");
	directoryNameStr = argArray[0];
	parentDir = argArray[1];
	if (!endsWith(parentDir, "/") && !endsWith(parentDir, "\\")) parentDir = parentDir + "/";

	//===========================================================//
	// 2. Main code
	if (!File.exists(parentDir + directoryNameStr)) {
		File.makeDirectory(parentDir + directoryNameStr);
		print("Directory: " + directoryNameStr + " created in " + parentDir);
	} else {
		print("Directory: " + directoryNameStr + " already exists in " + parentDir);
	}
	newDir = parentDir + directoryNameStr + "/";
	return newDir;
}
