/**
 * @name        ensureDirectories
 * @location    Fiji/macros/za_library/utils/
 * @description Create several folders inside parentDir if they do not exist yet.
 *
 * @usage       runMacro(utilsDir + "ensureDirectories.ijm", "SOI,ZOI,Quantification" + "||" + parentDir);
 *
 * @param directoryNamesStr  names of the folders to create, separated by ","
 * @param parentDir          folder in which the folders must be created
 *
 * @return      nothing
 *
 * @output      the folders parentDir/<name>/
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "ensureDirectories"; // name of the macro: shows in the Debug window where the code stopped

macro "ensureDirectories" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: ensureDirectories");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("ensureDirectories: 2 arguments expected (directoryNamesStr||parentDir)");
	directoryNamesStr = argArray[0];
	parentDir = argArray[1];
	if (!endsWith(parentDir, "/") && !endsWith(parentDir, "\\")) parentDir = parentDir + "/";
	directoryNameArray = split(directoryNamesStr, ",");

	//===========================================================//
	// 2. Main code
	print("Create the folders if they do not exist in " + parentDir);
	for (d = 0; d < directoryNameArray.length; d++) {
		directoryNameStr = String.trim(directoryNameArray[d]);
		if (directoryNameStr == "") continue;
		if (!File.exists(parentDir + directoryNameStr)) {
			File.makeDirectory(parentDir + directoryNameStr);
			print("Directory: " + directoryNameStr + " created");
		} else {
			print("Directory: " + directoryNameStr + " already exists");
		}
	}
}
