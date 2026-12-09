/**
 * @name        isDarkBackground
 * @location    Fiji/macros/za_library/utils/
 * @description Estimate whether the background of the current image is dark or light (mean of the 8-bit image).
 *              If the mean is ambiguous (between 80 and 130), the user is asked.
 *
 * @usage       isDarkBackgroundStr = runMacro(utilsDir + "isDarkBackground.ijm");
 *
 * @return      "1" if the background is dark, "0" if it is light
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "isDarkBackground"; // name of the macro: shows in the Debug window where the code stopped

macro "isDarkBackground" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: isDarkBackground");

	//===========================================================//
	// 2. Main code
	run("Select None");
	run("Duplicate...", "title=temp");
	run("8-bit");
	run("Select All");
	getStatistics(areaNum, meanNum, minNum, maxNum, stdNum, histogramArray);
	close("temp");

	if (meanNum > 130) {
		backgroundStr = "light";
	} else if (meanNum < 80) {
		backgroundStr = "dark";
	} else {
		Dialog.create("Choose Background");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addChoice("Is the background darker or lighter?", newArray("Light", "Dark"), "Dark");
		Dialog.show();
		backgroundStr = toLowerCase(Dialog.getChoice());
	}

	if (backgroundStr == "light") return "0";
	return "1";
}
