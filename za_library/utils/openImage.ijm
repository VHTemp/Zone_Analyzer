/**
 * @name        openImage
 * @location    Fiji/macros/za_library/utils/
 * @description Open an image of the project. All the images of a project must be saved in the same format:
 *              one TIFF per image, with the channels in the "C" dimension and NOT displayed as a composite.
 *              If the image is displayed as a composite, its display mode is set to "Color" and the
 *              file is saved again (same name, same folder). Pixel values and calibration are not modified.
 *              Images with 1 channel and several slices are reported in the Log (channels may be saved as slices).
 *
 * @usage       imgTitle = runMacro(utilsDir + "openImage.ijm", imgDir + imgTitle);
 *
 * @param imgPath  full path of the image
 *
 * @return      title of the opened image, or "[aborted]" if the file does not exist
 *
 * @output      the image file may be saved again (only if it was displayed as a composite)
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "openImage"; // name of the macro: shows in the Debug window where the code stopped

macro "openImage" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: openImage");

	imgPath = getArgument();
	if (!File.exists(imgPath)) exit("openImage: image not found\n" + imgPath);

	//===========================================================//
	// 2. Main code
	open(imgPath);
	imgTitle = getTitle();
	getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);

	lowerPathStr = toLowerCase(imgPath);
	isTiff = endsWith(lowerPathStr, ".tif") || endsWith(lowerPathStr, ".tiff");

	if (is("composite")) {
		Stack.getDisplayMode(displayModeStr);
		if (displayModeStr == "composite" && isTiff) {
			Stack.setDisplayMode("color");
			saveAs("Tiff", imgPath);
			print(imgTitle + ": display mode changed from 'composite' to 'color' and image saved again");
		}
	}

	if (channelsInt == 1 && slicesInt > 1 && bitDepth() != 24) {
		print("WARNING: " + imgTitle + " has 1 channel and " + slicesInt + " slices. If the slices are channels, " +
			  "use Image > Hyperstacks > Re-order Hyperstack before using Zone Analyzer.");
	}
	return imgTitle;
}
