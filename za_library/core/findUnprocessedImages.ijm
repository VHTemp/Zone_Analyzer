/**
 * @name        findUnprocessedImages
 * @location    Fiji/macros/za_library/core/
 * @description List the images of imgDir that do not have a ZOI file (imgTitle.zip) in zoiDir yet.
 *
 * @usage       toBeAnalyzedStr = runMacro(coreDir + "findUnprocessedImages.ijm", imgDir + "||" + zoiDir);
 *              toBeAnalyzedArray = split(toBeAnalyzedStr, "(\\|\\|)");
 *
 * @param imgDir  folder containing the images
 * @param zoiDir  folder containing the ZOI (.zip) of one segmenter
 *
 * @return      names of the images to process separated by "||" (empty string if all images are processed)
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "findUnprocessedImages"; // name of the macro: shows in the Debug window where the code stopped

macro "findUnprocessedImages" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: findUnprocessedImages");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("findUnprocessedImages: 2 arguments expected (imgDir||zoiDir)");
	imgDir = argArray[0];
	zoiDir = argArray[1];
	if (!endsWith(zoiDir, "/") && !endsWith(zoiDir, "\\")) zoiDir = zoiDir + "/";

	//===========================================================//
	// 2. Main code
	print("Image folder: " + imgDir);
	imgListStr = runMacro(utilsDir + "getImageList.ijm", imgDir);
	if (imgListStr == "") return "";
	imgArray = split(imgListStr, "(\\|\\|)");
	print("Output folder: " + zoiDir);

	// Creation of the array of the images to analyze
	toBeAnalyzedArray = newArray();
	countInt = 0;
	for (i = 0; i < imgArray.length; i++) {
		if (!File.exists(zoiDir + imgArray[i] + ".zip")) {
			toBeAnalyzedArray[countInt] = imgArray[i];
			countInt++;
		}
	}
	print(countInt + " image(s) out of " + imgArray.length + " image(s) need to be processed");
	if (countInt == 0) return "";
	toBeAnalyzedStr = String.join(toBeAnalyzedArray, "||");
	return toBeAnalyzedStr;
}
