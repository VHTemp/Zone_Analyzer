/**
 * @name        checkPlugins
 * @location    Fiji/macros/za_library/utils/
 * @description Check that the commands (plugins) required by a Zone Analyzer script are installed.
 *              If one is missing, a message explains how to install it.
 *
 * @usage       retStr = runMacro(utilsDir + "checkPlugins.ijm", "Convexify,Trainable Weka Segmentation");
 *              StarDist: "StarDist 2D,Command From Macro" (update sites CSBDeep, StarDist and TensorFlow)
 *
 * @param commandsStr  names of the required commands (as they appear in the ImageJ menus), separated by ","
 *
 * @return      "ok" if all commands are installed, "stop macro" otherwise
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions

var macroNameStr = "checkPlugins"; // name of the macro: shows in the Debug window where the code stopped

macro "checkPlugins" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: checkPlugins");

	commandArray = split(getArgument(), ",");

	//===========================================================//
	// 2. Main code
	List.setCommands;
	missingStr = "";
	for (c = 0; c < commandArray.length; c++) {
		commandStr = String.trim(commandArray[c]);
		if (commandStr == "") continue;
		if (List.get(commandStr) == "") {
			print("Missing plugin: " + commandStr);
			missingStr = missingStr + "\n - " + commandStr + ": " + getInstallHelp(commandStr);
		} else {
			print("Plugin found: " + commandStr);
		}
	}
	List.clear();

	if (missingStr != "") {
		showMessage("Missing plugin(s)", "The following plugin(s) required by Zone Analyzer are not installed:" + missingStr +
					"\n \nInstall them with Help > Update... > Manage Update Sites, then restart Fiji.");
		return "stop macro";
	}
	return "ok";

	//===========================================================//
	// 3. Functions

	function getInstallHelp(commandStr) {
		// Return where the plugin providing the command can be found
		if (commandStr == "Convexify") return "MorphoLibJ (activate the 'IJPB-plugins' update site)";
		if (commandStr == "Trainable Weka Segmentation") return "Trainable Weka Segmentation (included in Fiji, update Fiji)";
		if (commandStr == "StarDist 2D" || commandStr == "Command From Macro") {
			return "StarDist (activate the update sites 'CSBDeep', 'StarDist' and 'TensorFlow')";
		}
		return "plugin providing this command";
	}
}
