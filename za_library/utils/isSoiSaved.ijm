/**
 * @name        isSoiSaved
 * @location    Fiji/macros/za_library/utils/
 * @description Check whether a SOI (or a colocalization) named nameChannel was saved for an image:
 *              dir > one sub-folder per image (named by the image title) > <nameChannel>.zip, or
 *              <nameChannel>_abs.txt if there is no signal. Files "__<nameChannel>.zip" (RGB SOI saved by
 *              previous versions) are also found.
 *              Useful to count how many images were segmented for a channel, or to get the images segmented
 *              for a channel.
 *
 * @usage       isSaved = runMacro(utilsDir + "isSoiSaved.ijm", dir + "||" + imgTitle + "||" + nameChannel);
 *              if (isSaved == "1") ...
 *
 * @param dir          full path of the SOI folder (e.g. parent/SOI/) or of the Colocalization folder
 *                     (e.g. parent/Colocalization/)
 * @param imgTitle     name of the image
 * @param nameChannel  name of the SOI (channel, marker, Weka class) or of the colocalization
 *
 * @return      "1" if the SOI was saved (.zip or _abs.txt), "0" otherwise.
 *              Note: a macro can only return a string: compare the result with "1" or "0".
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "isSoiSaved"; // name of the macro: shows in the Debug window where the code stopped

macro "isSoiSaved" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	print("call: isSoiSaved");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 3) {
		print("isSoiSaved: 3 arguments expected (dir||imgTitle||nameChannel)");
		return "0";
	}
	dir = argArray[0];
	imgTitle = argArray[1];
	nameChannel = argArray[2];
	if (!endsWith(dir, "/") && !endsWith(dir, "\\")) dir = dir + "/";

	//===========================================================//
	// 2. Main code: was the SOI of the channel saved for the image?
	imgDir = dir + imgTitle + "/";
	if (File.exists(imgDir + nameChannel + ".zip")) return "1";
	if (File.exists(imgDir + "__" + nameChannel + ".zip")) return "1";
	if (File.exists(imgDir + nameChannel + "_abs.txt")) return "1";
	return "0";
}
