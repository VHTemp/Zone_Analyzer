/**
 * @name        getSoiNameList
 * @location    Fiji/macros/za_library/utils/
 * @description List the names of the Signals Of Interest saved in the SOI folder (channels, RGB markers, Weka classes).
 *              SOI folder > one sub-folder per image > one file per SOI: <name>.zip, or <name>_abs.txt if there is
 *              no signal. Files "__<name>.zip" (RGB SOI saved by previous versions) are also read.
 *              The folder ProbaMaps is ignored.
 *
 * @usage       soiNameArray = split(runMacro(utilsDir + "getSoiNameList.ijm", soiDir), "(\\|\\|)");
 *
 * @param soiDir  SOI folder of the project
 *
 * @return      names of the SOI separated by "||" (alphabetical order), or "" if there is no SOI
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "getSoiNameList"; // name of the macro: shows in the Debug window where the code stopped

macro "getSoiNameList" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: getSoiNameList");

	soiDir = getArgument();
	if (!endsWith(soiDir, "/") && !endsWith(soiDir, "\\")) soiDir = soiDir + "/";
	if (!File.isDirectory(soiDir)) return "";

	//===========================================================//
	// 2. Main code
	soiNameArray = newArray();
	countInt = 0;
	folderArray = getFileList(soiDir);
	for (f = 0; f < folderArray.length; f++) {
		folderStr = replace(folderArray[f], "/", "");
		folderStr = replace(folderStr, "\\", "");
		if (folderStr == "ProbaMaps") continue;
		if (!File.isDirectory(soiDir + folderStr)) continue;

		fileArray = getFileList(soiDir + folderStr + "/");
		for (i = 0; i < fileArray.length; i++) {
			nameStr = "";
			if (endsWith(fileArray[i], ".zip")) nameStr = substring(fileArray[i], 0, lengthOf(fileArray[i]) - 4);
			if (endsWith(fileArray[i], "_abs.txt")) nameStr = substring(fileArray[i], 0, lengthOf(fileArray[i]) - 8);
			if (startsWith(nameStr, "__")) nameStr = substring(nameStr, 2);
			if (nameStr == "") continue;

			isFound = 0;
			for (k = 0; k < countInt; k++) {
				if (soiNameArray[k] == nameStr) isFound = 1;
			}
			if (!isFound) {
				soiNameArray[countInt] = nameStr;
				countInt++;
			}
		}
	}
	print(countInt + " type(s) of SOI found");
	if (countInt == 0) return "";
	soiNameArray = Array.sort(soiNameArray);
	soiNameListStr = String.join(soiNameArray, "||");
	return soiNameListStr;
}
