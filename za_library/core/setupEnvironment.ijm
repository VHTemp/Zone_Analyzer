/**
 * @name        setupEnvironment
 * @location    Fiji/macros/za_library/core/
 * @description First macro called by every script of the Zone Analyzer menu. It initializes the working environment:
 *                - close all images and windows, clear the Log
 *                - record the start of the run (Java properties za.runStartTime and za.runStartDate), used by the
 *                  analysis report (utils/writeAnalysisReport) for the start and the duration of the run
 *                - move the Log and the ROI Manager to their standard locations
 *                - print a welcome message in the Log
 *                - check that the plugins required by the script are installed
 *
 * @usage       retStr = runMacro(coreDir + "setupEnvironment.ijm", "ZOI segmentation" + "||" + "Convexify");
 *              if (retStr == "stop macro" || retStr == "[aborted]") exit;
 *
 * @param scriptNameStr  name of the script of the menu (displayed in the welcome message)
 * @param commandsStr    (optional) commands required by the script, separated by "," (e.g. "Convexify")
 *
 * @return      "ok", or "stop macro" if a required plugin is missing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "setupEnvironment"; // name of the macro: shows in the Debug window where the code stopped

macro "setupEnvironment" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";
	versionPath = getDirectory("macros") + "za_library/version.txt";

	argArray = split(getArgument(), "(\\|\\|)");
	scriptNameStr = "Zone Analyzer";
	commandsStr = "";
	if (argArray.length > 0) scriptNameStr = argArray[0];
	if (argArray.length > 1) commandsStr = argArray[1];

	//===========================================================//
	// 2. Main code

	// Close everything and start with an empty Log
	runMacro(utilsDir + "closeAllWindows.ijm");
	print("\\Clear");
	print("call: setupEnvironment");

	// Start of the run (time in ms and date), read by the analysis report (utils/writeAnalysisReport) for the start and
	// the duration of the run
	getDateAndTime(yearInt, monthInt, dayOfWeekInt, dayOfMonthInt, hourInt, minuteInt, secondInt, msecInt);
	startDateStr = "" + yearInt + "-" + IJ.pad(monthInt + 1, 2) + "-" + IJ.pad(dayOfMonthInt, 2) + " " +
				   IJ.pad(hourInt, 2) + ":" + IJ.pad(minuteInt, 2) + ":" + IJ.pad(secondInt, 2);
	call("java.lang.System.setProperty", "za.runStartTime", d2s(getTime(), 0));
	call("java.lang.System.setProperty", "za.runStartDate", startDateStr);

	// Location of the windows
	runMacro(utilsDir + "setLogLocation.ijm");
	runMacro(utilsDir + "setROIManagerLocation.ijm");

	// Welcome message
	versionStr = "unknown";
	if (File.exists(versionPath)) {
		versionLineArray = split(File.openAsString(versionPath), "\n");
		if (versionLineArray.length > 0) versionStr = String.trim(versionLineArray[0]);
	}
	print("");
	print("################################################################");
	print("####  Zone Analyzer - " + scriptNameStr);
	print("####  Version: " + versionStr);
	print("####  Dr. Vincent Hisler - Jazwinska lab - University of Fribourg");
	print("####  https://github.com/VHTemp/Zone_Analyzer");
	print("################################################################");
	print("Thank you for using Zone Analyzer!");
	print("Please cite Zone Analyzer and the tools it uses: see how_to_cite.txt in your project folder.");
	print("ImageJ version: " + IJ.getFullVersion);
	print("");

	// Required plugins
	if (commandsStr != "") {
		retStr = runMacro(utilsDir + "checkPlugins.ijm", commandsStr);
		if (retStr != "ok") return "stop macro";
	}
	return "ok";
}
