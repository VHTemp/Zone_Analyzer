/**
 * @name        getChannelTextColor
 * @location    Fiji/macros/za_library/utils/
 * @description Color of the text that names a channel in the dialogs (first line of the dialogs of the segmentation
 *              steps), from the color (LUT) of the channel in general_setting.csv. The colors are a bit darker than the
 *              LUT (green, cyan and yellow are hard to read on the gray background of the dialogs).
 *              Grays and the other LUTs (Fire...): black.
 *
 * @usage       colorStr = runMacro(utilsDir + "getChannelTextColor.ijm", colorChannelStr);
 *              Dialog.addMessage("Channel: " + nameChannel, 14, colorStr);
 *
 * @param colorChannelStr  LUT of the channel (e.g. "Green", "Magenta", "Grays")
 *
 * @return      color of the text, for Dialog.addMessage (e.g. "#00A000", "black")
 *
 * @output      nothing
 */

// Plan (in runMainCode)
// 1. Initialization
// 2. Main code

var macroNameStr = "getChannelTextColor"; // name of the macro: shows in the Debug window where the code stopped

// Batch-safe macro: no "macro" block, the result is returned at the top level. It can be called during the batch
// mode of ImageJ: a "return" inside a block (macro block included) ends the batch mode of the caller and its hidden
// images are lost (see docs/known-bugs.qmd, section 3). The code is in the function runMainCode().
resultStr = runMainCode();
return resultStr;

function runMainCode() {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: getChannelTextColor");

	colorChannelStr = String.trim(getArgument());

	//===========================================================//
	// 2. Main code
	// Note: == between texts ignores the case ("green" == "Green")
	if (colorChannelStr == "Red") return "#E00000";
	if (colorChannelStr == "Green") return "#00A000";
	if (colorChannelStr == "Blue") return "#0000FF";
	if (colorChannelStr == "Magenta") return "#D000D0";
	if (colorChannelStr == "Cyan") return "#00A0A0";
	if (colorChannelStr == "Yellow") return "#B09000";
	return "black";
}
