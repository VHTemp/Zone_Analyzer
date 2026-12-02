/**
 * @name        listWekaModels
 * @location    Fiji/macros/za_library/core/
 * @description List the Weka models (folders "<name>_WekaModel") of a project:
 *                - za_setting/SOI/ (current location)
 *                - CZA_setting/ (location used by previous versions, still read)
 *
 * @usage       modelListStr = runMacro(coreDir + "listWekaModels.ijm", parentDir);
 *              modelDirArray = split(modelListStr, "(\\|\\|)");
 *
 * @param parentDir  project folder (parent folder of the image folder)
 *
 * @return      full paths of the model folders (ending with "/") separated by "||", or "" if there is no model
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions

var macroNameStr = "listWekaModels"; // name of the macro: shows in the Debug window where the code stopped
var modelDirArray, modelCountInt;

macro "listWekaModels" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: listWekaModels");

	parentDir = getArgument();
	if (!endsWith(parentDir, "/") && !endsWith(parentDir, "\\")) parentDir = parentDir + "/";

	//===========================================================//
	// 2. Main code
	modelDirArray = newArray();
	modelCountInt = 0;
	addModels(parentDir + "za_setting/SOI/");
	addModels(parentDir + "CZA_setting/");
	print(modelCountInt + " Weka model(s) found");
	if (modelCountInt == 0) return "";
	modelListStr = String.join(modelDirArray, "||");
	return modelListStr;

	//===========================================================//
	// 3. Functions

	function addModels(searchDir) {
		// Add the folders "<name>_WekaModel" of searchDir to modelDirArray
		if (!File.isDirectory(searchDir)) return;
		fileArray = getFileList(searchDir);
		for (f = 0; f < fileArray.length; f++) {
			nameStr = replace(fileArray[f], "/", "");
			nameStr = replace(nameStr, "\\", "");
			if (endsWith(nameStr, "_WekaModel") && File.isDirectory(searchDir + nameStr)) {
				modelDirArray[modelCountInt] = searchDir + nameStr + "/";
				modelCountInt++;
			}
		}
	}
}
