/**
 * @name        setZoneColors
 * @location    Fiji/macros/za_library/utils/
 * @description Give each Zone Of Interest (ROI of the ROI Manager) a fixed color according to its name,
 *              so that a zone always has the same color:
 *                - Wound: blue
 *                - Uninjured: yellow
 *                - Remote: red
 *                - BZ1, BZ2... (border zones): gradient of orange (BZ1 dark orange -> last BZ light orange).
 *                  Not green: green is the usual color of the muscle / myocardium markers.
 *                - tissue / section: cyan
 *                - any other name: white
 *
 * @usage       runMacro(utilsDir + "setZoneColors.ijm");
 *
 * @return      nothing
 *
 * @output      nothing (the color of the ROIs of the ROI Manager is modified)
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions

var macroNameStr = "setZoneColors"; // name of the macro: shows in the Debug window where the code stopped

macro "setZoneColors" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: setZoneColors");

	roiCountInt = roiManager("count");
	if (roiCountInt == 0) exit;

	//===========================================================//
	// 2. Main code

	// Number of border zones, to build the gradient of orange
	bzCountInt = 0;
	for (r = 0; r < roiCountInt; r++) {
		nameZoneStr = RoiManager.getName(r);
		if (matches(nameZoneStr, "(?i)BZ[0-9]+")) {
			bzNumberInt = parseInt(substring(nameZoneStr, 2));
			if (bzNumberInt > bzCountInt) bzCountInt = bzNumberInt;
		}
	}

	for (r = 0; r < roiCountInt; r++) {
		nameZoneStr = toLowerCase(RoiManager.getName(r));
		colorStr = "#FFFFFF";
		if (nameZoneStr == "wound") colorStr = "#0000FF";
		else if (nameZoneStr == "uninjured") colorStr = "#FFFF00";
		else if (nameZoneStr == "remote") colorStr = "#FF0000";
		else if (nameZoneStr == "tissue" || nameZoneStr == "section") colorStr = "#00FFFF";
		else if (matches(nameZoneStr, "bz[0-9]+")) colorStr = getBorderZoneColor(parseInt(substring(nameZoneStr, 2)), bzCountInt);
		roiManager("select", r);
		roiManager("Set Color", colorStr);
	}
	roiManager("deselect");
	run("Select None");

	//===========================================================//
	// 3. Functions

	function getBorderZoneColor(bzNumberInt, bzCountInt) {
		// Gradient from dark orange (BZ1: #CC5500) to light orange (last BZ: #FFC878)
		if (bzCountInt <= 1) return "#FF8C00";
		tNum = (bzNumberInt - 1) / (bzCountInt - 1);
		redInt = round(204 + 51 * tNum);
		greenInt = round(85 + 115 * tNum);
		blueInt = round(0 + 120 * tNum);
		return "#" + convertToHex2(redInt) + convertToHex2(greenInt) + convertToHex2(blueInt);
	}

	function convertToHex2(valueInt) {
		// Convert an integer (0-255) to a 2-character hexadecimal string
		hexStr = toHex(valueInt);
		if (lengthOf(hexStr) < 2) hexStr = "0" + hexStr;
		return hexStr;
	}
}
