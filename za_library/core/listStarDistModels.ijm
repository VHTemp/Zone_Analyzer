/**
 * @name        listStarDistModels
 * @location    Fiji/macros/za_library/core/
 * @description List the StarDist models that can be used for a type of image:
 *                - grayscale images: the 2 models of the StarDist plugin trained on fluorescence images,
 *                  Versatile (fluorescent nuclei) and DSB 2018 (from StarDist 2D paper), and the models of the folder
 *                  za_models/StarDist/grayscale/
 *                - RGB images: the model of the StarDist plugin trained on histology images, Versatile (H&E nuclei),
 *                  and the models of the folder za_models/StarDist/rgb/
 *              A model added by the user is one file <name>.zip (model exported for Fiji), with an optional file
 *              <name>_thresholds.json (thresholds optimized during the training).
 *
 * @usage       modelListStr = runMacro(coreDir + "listStarDistModels.ijm", modelDir + "||" + imageTypeStr);
 *              modelArray = split(modelListStr, "(\\|\\|)");
 *
 * @param modelDir      folder of the StarDist models added by the user for this type of image (see manageStarDistModels)
 * @param imageTypeStr  "grayscale" or "rgb"
 *
 * @return      names of the models separated by "||": the models of the plugin first, then the models of the
 *              folder (file name without ".zip", alphabetical order)
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code

var macroNameStr = "listStarDistModels"; // name of the macro: shows in the Debug window where the code stopped

macro "listStarDistModels" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: listStarDistModels");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("listStarDistModels: 2 arguments expected (modelDir||imageTypeStr)");
	modelDir = argArray[0];
	if (modelDir != "" && !endsWith(modelDir, "/") && !endsWith(modelDir, "\\")) modelDir = modelDir + "/";
	imageTypeStr = toLowerCase(argArray[1]);

	//===========================================================//
	// 2. Main code

	// Models of the StarDist plugin (names used by the plugin: do not change them)
	if (imageTypeStr == "rgb") modelArray = newArray("Versatile (H&E nuclei)");
	else modelArray = newArray("Versatile (fluorescent nuclei)", "DSB 2018 (from StarDist 2D paper)");
	countInt = modelArray.length;

	// Models added by the user
	userModelArray = newArray();
	userCountInt = 0;
	if (modelDir != "" && File.isDirectory(modelDir)) {
		fileArray = getFileList(modelDir);
		for (f = 0; f < fileArray.length; f++) {
			if (!endsWith(toLowerCase(fileArray[f]), ".zip")) continue;
			userModelArray[userCountInt] = substring(fileArray[f], 0, lengthOf(fileArray[f]) - 4);
			userCountInt++;
		}
	}
	if (userCountInt > 0) {
		userModelArray = Array.sort(userModelArray);
		for (m = 0; m < userCountInt; m++) {
			modelArray[countInt] = userModelArray[m];
			countInt++;
		}
	}
	print(userCountInt + " StarDist model(s) found in " + modelDir);

	modelListStr = String.join(modelArray, "||");
	return modelListStr;
}
