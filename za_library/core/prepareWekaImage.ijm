/**
 * @name        prepareWekaImage
 * @location    Fiji/macros/za_library/core/
 * @description Open an image and prepare it as the images used to train the Weka model:
 *                - RGB or single-channel image: nothing to do
 *                - multichannel image: the channels used for the training are colored with their LUT and merged
 *                  (composite); the merged image is converted to RGB if the model was trained on RGB images
 *              The prepared image keeps the title of the original image.
 *
 * @usage       imgTitle = runMacro(coreDir + "prepareWekaImage.ijm", imgPath + "||" + nameChannelsStr + "||" + useForTrainingStr + "||" +
 *                                  colorChannelsStr + "||" + convertToRgbStr);
 *
 * @param imgPath            full path of the image
 * @param nameChannelsStr    names of the channels, separated by ","
 * @param useForTrainingStr  1 (used) or 0 (not used) for each channel, separated by ","
 * @param colorChannelsStr   LUT of each channel (e.g. Red, Green, Grays), separated by ","
 * @param convertToRgbStr    "rgb image" (convert the merged image to RGB) or "stack image"
 *
 * @return      title of the prepared image, or "stop macro" if the image does not match the model
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "prepareWekaImage"; // name of the macro: shows in the Debug window where the code stopped

macro "prepareWekaImage" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: prepareWekaImage");
	utilsDir = getDirectory("macros") + "za_library/utils/";

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 5) exit("prepareWekaImage: 5 arguments expected");
	imgPath = argArray[0];
	nameChannelArray = split(argArray[1], ",");
	useForTrainingArray = split(argArray[2], ",");
	colorChannelArray = split(argArray[3], ",");
	convertToRgbStr = toLowerCase(argArray[4]);

	//===========================================================//
	// 2. Main code
	imgTitle = runMacro(utilsDir + "openImage.ijm", imgPath);
	if (imgTitle == "[aborted]") return "stop macro";
	selectImage(imgTitle);
	getDimensions(widthInt, heightInt, channelsInt, slicesInt, framesInt);
	if (bitDepth() == 24 || channelsInt == 1) return imgTitle;

	if (channelsInt != nameChannelArray.length) {
		showMessage("Zone Analyzer", imgTitle + " has " + channelsInt + " channels,\nbut the Weka model was trained with " +
					nameChannelArray.length + " channels.");
		return "stop macro";
	}

	// Merge the channels used for the training, colored with their LUT
	lutArray = getList("LUTs");
	run("Split Channels");
	mergeArray = newArray("*None*", "*None*", "*None*", "*None*", "*None*", "*None*", "*None*");
	for (c = 0; c < channelsInt; c++) {
		channelTitleStr = "C" + (c + 1) + "-" + imgTitle;
		selectImage(channelTitleStr);
		if (parseInt(useForTrainingArray[c]) == 1 && c < 7) {
			for (l = 0; l < lutArray.length; l++) {
				if (lutArray[l] == colorChannelArray[c]) run(colorChannelArray[c]);
			}
			mergeArray[c] = channelTitleStr;
		} else {
			close(channelTitleStr);
		}
	}
	run("Merge Channels...", "c1=[" + mergeArray[0] + "] c2=[" + mergeArray[1] + "] c3=[" + mergeArray[2] + "] c4=[" + mergeArray[3] +
		"] c5=[" + mergeArray[4] + "] c6=[" + mergeArray[5] + "] c7=[" + mergeArray[6] + "] create");

	if (convertToRgbStr == "rgb image") {
		tempTitleStr = getTitle();
		run("Flatten");
		flatTitleStr = getTitle();
		close(tempTitleStr);
		selectImage(flatTitleStr);
	}
	rename(imgTitle);
	return imgTitle;
}
