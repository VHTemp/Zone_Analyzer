/**
 * @name        manageStarDistModels
 * @location    Fiji/macros/za_library/core/
 * @description Folder of the StarDist models added by the user, and dialog to manage them.
 *              The folder of the StarDist models is shared by all the projects: by default Fiji.app/za_models/StarDist/
 *              (outside za_library/: kept when Zone Analyzer is updated), or another folder chosen by the user
 *              (e.g. a folder of the lab server), saved in the preferences of ImageJ (key za.stardist.modelDir).
 *              It contains one sub-folder per type of image, both created the first time StarDist is used:
 *                - grayscale/ : models trained on single-channel images (fluorescence), used by StarDist segmentation (grayscale)
 *                - rgb/       : models trained on RGB images (histology), used by StarDist segmentation (RGB)
 *              The dialog shows the models available for the type of image; the user can add a model (.zip exported
 *              for Fiji, with its thresholds.json) or change the folder of the StarDist models.
 *
 * @usage       modelDir = runMacro(coreDir + "manageStarDistModels.ijm", imageTypeStr);
 *              if (modelDir == "stop macro" || modelDir == "[aborted]") ...
 *
 * @param imageTypeStr  "grayscale" or "rgb"
 *
 * @return      folder of the models of this type of image (e.g. .../za_models/StarDist/rgb/), or "[aborted]" if a
 *              dialog is cancelled
 *
 * @output      <folder of the StarDist models>/grayscale/ and rgb/ (created if needed)
 *              <folder of the StarDist models>/<type>/<model>.zip (+ <model>_thresholds.json) : models added by the user
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions

var macroNameStr = "manageStarDistModels"; // name of the macro: shows in the Debug window where the code stopped
var coreDir, utilsDir, imageTypeStr, starDistDir, modelDir;

macro "manageStarDistModels" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: manageStarDistModels");
	coreDir = getDirectory("macros") + "za_library/core/";
	utilsDir = getDirectory("macros") + "za_library/utils/";

	imageTypeStr = toLowerCase(String.trim(getArgument()));
	if (imageTypeStr != "grayscale" && imageTypeStr != "rgb") exit("manageStarDistModels: the type of image must be grayscale or rgb");

	//===========================================================//
	// 2. Main code
	starDistDir = getStarDistDir();
	setModelDir();

	// Show the StarDist models. The user can add a model to the folder of the models, or change this folder.
	while (true) {
		modelArray = split(runMacro(coreDir + "listStarDistModels.ijm", modelDir + "||" + imageTypeStr), "(\\|\\|)");
		modelListStr = "";
		for (m = 0; m < modelArray.length; m++) {
			if (isBuiltInModel(modelArray[m])) modelListStr = modelListStr + "\n   - " + modelArray[m] + "   (StarDist plugin)";
			else modelListStr = modelListStr + "\n   - " + modelArray[m];
		}
		typeMessageStr = "Models trained on single-channel images (fluorescence), for grayscale images.";
		if (imageTypeStr == "rgb") typeMessageStr = "Models trained on RGB images (histology), for RGB images.";

		Dialog.create("StarDist Models");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage(typeMessageStr);
		Dialog.addMessage("Folder of the StarDist models (shared by all your projects):\n" + modelDir);
		Dialog.addMessage("Models available:" + modelListStr);
		Dialog.addMessage("");
		Dialog.addMessage("A model trained in Python must be exported for Fiji (model.export_TF()), then added as a .zip file.");
		Dialog.addRadioButtonGroup("What do you want to do?", newArray("Continue", "Add A Model", "Change The Folder Of The Models"), 3, 1, "Continue");
		Dialog.show();
		choiceStr = toLowerCase(Dialog.getRadioButton());

		if (choiceStr == "continue") return modelDir;
		if (choiceStr == "add a model") addModel();
		if (choiceStr == "change the folder of the models") changeStarDistDir();
	}

	//===========================================================//
	// 3. Functions

	function getStarDistDir() {
		// Folder of the StarDist models, saved in the preferences of ImageJ (key za.stardist.modelDir);
		// by default Fiji.app/za_models/StarDist/ (created if needed)
		defaultDir = getDefaultStarDistDir();
		dir = call("ij.Prefs.get", "za.stardist.modelDir", defaultDir);
		if (!endsWith(dir, "/") && !endsWith(dir, "\\")) dir = dir + "/";
		if (!File.isDirectory(dir)) {
			print("WARNING: the folder of the StarDist models was not found: " + dir);
			print("         The default folder is used: " + defaultDir);
			dir = defaultDir;
		}
		print("Folder of the StarDist models: " + dir);
		return dir;
	}

	function getDefaultStarDistDir() {
		// Default folder of the StarDist models: Fiji.app/za_models/StarDist/ (created if it does not exist)
		fijiDir = getDirectory("imagej");
		runMacro(utilsDir + "ensureDirectory.ijm", "za_models||" + fijiDir);
		defaultDir = runMacro(utilsDir + "ensureDirectory.ijm", "StarDist||" + fijiDir + "za_models/");
		return defaultDir;
	}

	function setModelDir() {
		// Sub-folders grayscale/ and rgb/ of the folder of the StarDist models (both created if needed);
		// modelDir is the sub-folder of the type of image
		grayscaleDir = runMacro(utilsDir + "ensureDirectory.ijm", "grayscale||" + starDistDir);
		rgbDir = runMacro(utilsDir + "ensureDirectory.ijm", "rgb||" + starDistDir);
		if (imageTypeStr == "rgb") modelDir = rgbDir;
		else modelDir = grayscaleDir;
		print("Folder of the StarDist models (" + imageTypeStr + "): " + modelDir);
	}

	function isBuiltInModel(modelName) {
		// 1 if the model is one of the 3 models of the StarDist plugin
		if (modelName == "Versatile (fluorescent nuclei)") return 1;
		if (modelName == "Versatile (H&E nuclei)") return 1;
		if (modelName == "DSB 2018 (from StarDist 2D paper)") return 1;
		return 0;
	}

	function addModel() {
		// Copy a model (.zip exported for Fiji) to the folder of the models of this type of image, with the name chosen
		// by the user. The file thresholds.json of the same folder (thresholds optimized during the training) is
		// copied too, as <name>_thresholds.json.
		Dialog.create("Add A StarDist Model");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("The model is added to the models for " + imageTypeStr + " images:\n" + modelDir);
		Dialog.addFile("Model (.zip file exported for Fiji):", "");
		Dialog.addString("Name of the model (optional):", "", 25);
		Dialog.addMessage("Without name, the name of the file is used (the name of its folder for TF_SavedModel.zip).\n" +
						  "Only letters, digits, '-' and '_' are kept in the name.");
		Dialog.show();
		srcPath = Dialog.getString();
		nameStr = String.trim(Dialog.getString());

		if (srcPath == "" || !File.exists(srcPath) || !endsWith(toLowerCase(srcPath), ".zip")) {
			showMessage("Zone Analyzer", "Please choose the .zip file of a StarDist model.");
			return;
		}
		if (nameStr == "") {
			nameStr = File.getName(srcPath);
			nameStr = substring(nameStr, 0, lengthOf(nameStr) - 4); // without ".zip"
			if (toLowerCase(nameStr) == "tf_savedmodel") nameStr = File.getName(File.getParent(srcPath));
		}
		nameStr = replace(nameStr, "[^A-Za-z0-9_-]", "_");
		targetPath = modelDir + nameStr + ".zip";

		if (File.exists(targetPath)) {
			Dialog.create("Model Already Present");
			Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
			Dialog.addMessage("A model named " + nameStr + " already exists in\n" + modelDir);
			Dialog.addChoice("What do you want to do?", newArray("Cancel", "Replace The Model"), "Cancel");
			Dialog.show();
			if (toLowerCase(Dialog.getChoice()) == "cancel") return;
			File.delete(modelDir + nameStr + "_thresholds.json");
		}

		File.copy(srcPath, targetPath);
		print("StarDist model added: " + targetPath);
		thresholdsPath = File.getParent(srcPath) + File.separator + "thresholds.json";
		if (File.exists(thresholdsPath)) {
			File.copy(thresholdsPath, modelDir + nameStr + "_thresholds.json");
			print("Optimized thresholds of the model added: " + modelDir + nameStr + "_thresholds.json");
		} else {
			print("No thresholds.json next to the model: the default thresholds of StarDist will be proposed");
		}
	}

	function changeStarDistDir() {
		// Choose another folder for the StarDist models (e.g. a folder of the lab server). It is saved in the
		// preferences of ImageJ, for all the projects; its sub-folders grayscale/ and rgb/ are created if needed.
		Dialog.create("Folder Of The StarDist Models");
		Dialog.setLocation(screenWidth * 0.67, screenHeight * 0.12);
		Dialog.addMessage("Current folder:\n" + starDistDir);
		Dialog.addMessage("The folder contains one sub-folder per type of image: grayscale/ and rgb/.");
		Dialog.addDirectory("New folder:", starDistDir);
		Dialog.addCheckbox("Use the default folder (Fiji.app/za_models/StarDist/)", false);
		Dialog.show();
		newDir = Dialog.getString();
		isDefaultUsed = Dialog.getCheckbox();

		if (isDefaultUsed) newDir = getDefaultStarDistDir();
		if (newDir == "" || !File.isDirectory(newDir)) {
			showMessage("Zone Analyzer", "Folder not found:\n" + newDir);
			return;
		}
		if (!endsWith(newDir, "/") && !endsWith(newDir, "\\")) newDir = newDir + "/";
		starDistDir = newDir;
		call("ij.Prefs.set", "za.stardist.modelDir", starDistDir);
		call("ij.Prefs.savePreferences");
		print("New folder of the StarDist models: " + starDistDir);
		setModelDir();
	}
}
