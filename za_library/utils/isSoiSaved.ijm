/**
 * @name        isSoiSaved
 * @location    Fiji/macros/za_library/utils/
 * @description Check whether a specific channel (nameChannel), is present in the SOI directory, within the sub-directory named by the image title.
 *              Return 1 is present or 0 is absent. 
 *              Usefull to count how many time a specific channel was segmented, or get name of images for those the images was segmented. 
 *
 * @usage       isSaved = runMacro(utilsDir + "isSoiSaved.ijm", soiDir + "||"+ imgTitle + "||" + nameChannel);
 *
 * @param soiDir  full path of the directory to SOI (e.g. parent/SOI/)
 *        imgTitle  name of the image to check
 *        nameChannel  name of the channel to check
 *
 * @return      “0” if it is absent, or “1” if it is present.
 *              Note: The values 0 and 1 are returned as strings that cannot be used directly as integers.
 *              Treat them as Boolean values. 
 *
 * @output      Nothing
 */

// Plan
// 1. Initialization
// 2. Main code

macro "isSoiSaved" {
	// 1. Initialization
	requires("1.54p");
	print("call: isSoiSaved");
	
	arg = getArgument();
	soiDir = arg[0];
	imgTitle = arg[1];
	nameChannel = arg[2];
	
	// 1 if the SOI of the channel was saved for the image
	imgSoiDir = soiDir + imgTitle + "/";
	if (File.exists(imgSoiDir + nameChannel + ".zip")) return 1;
	if (File.exists(imgSoiDir + nameChannel + "_abs.txt")) return 1;
	return 0;
}