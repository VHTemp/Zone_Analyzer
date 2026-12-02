/**
 * @name        getImageList
 * @location    Fiji/macros/za_library/utils/
 * @description List the images (.tif / .tiff files) of a folder. Sub-folders, hidden files and
 *              files with another extension (e.g. Thumbs.db, .DS_Store) are ignored.
 *
 * @usage       imgListStr = runMacro(utilsDir + "getImageList.ijm", imgDir);
 *              imgArray = split(imgListStr, "(\\|\\|)");
 *
 * @param imgDir  folder containing the images
 *
 * @return      names of the images separated by "||" (empty string if there is no image)
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "getImageList"; // name of the macro: shows in the Debug window where the code stopped

macro "getImageList" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: getImageList");

	imgDir = getArgument();
	if (!File.isDirectory(imgDir)) {
		print("getImageList: " + imgDir + " is not a folder");
		return "";
	}

	//===========================================================//
	// 2. Main code
	fileArray = getFileList(imgDir);
	imgArray = newArray();
	imgCountInt = 0;
	for (f = 0; f < fileArray.length; f++) {
		fileNameStr = fileArray[f];
		if (startsWith(fileNameStr, ".")) continue;
		if (endsWith(fileNameStr, "/") || endsWith(fileNameStr, "\\")) continue;
		lowerNameStr = toLowerCase(fileNameStr);
		if (endsWith(lowerNameStr, ".tif") || endsWith(lowerNameStr, ".tiff")) {
			imgArray[imgCountInt] = fileNameStr;
			imgCountInt++;
		}
	}
	print(imgCountInt + " image(s) found in " + imgDir);
	if (imgCountInt == 0) return "";
	imgListStr = String.join(imgArray, "||");
	return imgListStr;
}
