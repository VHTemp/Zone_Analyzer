/**
 * @name        writeCitation
 * @location    Fiji/macros/za_library/utils/
 * @description Write (or update) the file how_to_cite.txt in the project folder (parent folder of the images).
 *              The file thanks the user, gives the version of Zone Analyzer and lists the articles that must be
 *              cited, according to the tools that were used in the project (ImageJ/Fiji, MorphoLibJ, Weka, StarDist).
 *              The tools already recorded in the file are kept: the list only grows.
 *
 * @usage       runMacro(utilsDir + "writeCitation.ijm", parentDir + "||" + "imagej,morpholibj" + "||" + scriptNameStr);
 *
 * @param parentDir      project folder (parent folder of the image folder)
 * @param toolKeysStr    tools used, separated by ",": imagej, morpholibj, weka, stardist
 * @param scriptNameStr  name of the script that updates the file (written in the file)
 *
 * @return      nothing
 *
 * @output      parentDir/how_to_cite.txt
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions

var macroNameStr = "writeCitation"; // name of the macro: shows in the Debug window where the code stopped

macro "writeCitation" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: writeCitation");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("writeCitation: at least 2 arguments expected (parentDir||toolKeysStr)");
	parentDir = argArray[0];
	if (!endsWith(parentDir, "/") && !endsWith(parentDir, "\\")) parentDir = parentDir + "/";
	newToolKeysStr = toLowerCase(argArray[1]);
	scriptNameStr = "Zone Analyzer";
	if (argArray.length > 2) scriptNameStr = argArray[2];

	citationPath = parentDir + "how_to_cite.txt";
	versionPath = getDirectory("macros") + "za_library/version.txt";
	githubStr = "https://github.com/VHTemp/Zone_Analyzer";

	//===========================================================//
	// 2. Main code

	// Version of Zone Analyzer (first line of za_library/version.txt)
	versionStr = "unknown";
	if (File.exists(versionPath)) {
		versionLineArray = split(File.openAsString(versionPath), "\n");
		if (versionLineArray.length > 0) versionStr = String.trim(versionLineArray[0]);
	}

	// Tools already recorded in the file + new tools
	toolKeysStr = "imagej," + newToolKeysStr;
	if (File.exists(citationPath)) {
		lineArray = split(File.openAsString(citationPath), "\n");
		for (l = 0; l < lineArray.length; l++) {
			if (startsWith(lineArray[l], "[tools] ")) toolKeysStr = toolKeysStr + "," + substring(lineArray[l], 8);
		}
	}
	isMorphoLibJUsed = indexOf(toolKeysStr, "morpholibj") >= 0;
	isWekaUsed = indexOf(toolKeysStr, "weka") >= 0;
	isStarDistUsed = indexOf(toolKeysStr, "stardist") >= 0;

	// Recorded keys (without duplicates)
	recordedKeysStr = "imagej";
	if (isMorphoLibJUsed) recordedKeysStr = recordedKeysStr + ",morpholibj";
	if (isWekaUsed) recordedKeysStr = recordedKeysStr + ",weka";
	if (isStarDistUsed) recordedKeysStr = recordedKeysStr + ",stardist";

	getDateAndTime(yearInt, monthInt, dayOfWeekInt, dayOfMonthInt, hourInt, minuteInt, secondInt, msecInt);
	dateStr = "" + yearInt + "-" + IJ.pad(monthInt + 1, 2) + "-" + IJ.pad(dayOfMonthInt, 2);

	lineStr = "--------------------------------------------------------------------------------";
	textStr = "================================================================================\n" +
			  "                                  HOW TO CITE\n" +
			  "================================================================================\n" +
			  "\n" +
			  "Thank you for using Zone Analyzer!\n" +
			  "\n" +
			  "Zone Analyzer was developed by Dr. Vincent Hisler from Jazwinska lab - University of Fribourg.\n" +
			  "Source code: " + githubStr + "\n" +
			  "Version: " + versionStr + "\n" +
			  "Last update of this file: " + dateStr + " (" + scriptNameStr + ")\n" +
			  "\n" +
			  "The use of Zone Analyzer requires to cite the following references in your publication.\n" +
			  "\n" +
			  lineStr + "\n" +
			  "Zone Analyzer\n" +
			  lineStr + "\n" +
			  "  Publication in preparation: the reference will be added here.\n" +
			  "  In the meantime, please cite the repository:\n" +
			  "  Hisler V. Zone Analyzer (version " + versionStr + "). " + githubStr + "\n" +
			  "\n" +
			  lineStr + "\n" +
			  "ImageJ / Fiji (ImageJ macro language)\n" +
			  lineStr + "\n" +
			  "  - Schneider CA, Rasband WS, Eliceiri KW. NIH Image to ImageJ: 25 years of image analysis.\n" +
			  "    Nature Methods. 2012;9(7):671-675. doi:10.1038/nmeth.2089\n" +
			  "  - Schindelin J, Arganda-Carreras I, Frise E, et al. Fiji: an open-source platform for\n" +
			  "    biological-image analysis. Nature Methods. 2012;9(7):676-682. doi:10.1038/nmeth.2019\n";

	if (isMorphoLibJUsed) {
		textStr = textStr + "\n" +
				  lineStr + "\n" +
				  "MorphoLibJ (used by the Whole-tissue / Whole-section segmenters: Convexify)\n" +
				  lineStr + "\n" +
				  "  - Legland D, Arganda-Carreras I, Andrey P. MorphoLibJ: integrated library and plugins for\n" +
				  "    mathematical morphology with ImageJ. Bioinformatics. 2016;32(22):3532-3534.\n" +
				  "    doi:10.1093/bioinformatics/btw413\n";
	}
	if (isWekaUsed) {
		textStr = textStr + "\n" +
				  lineStr + "\n" +
				  "Trainable Weka Segmentation (used by the Weka scripts)\n" +
				  lineStr + "\n" +
				  "  - Arganda-Carreras I, Kaynig V, Rueden C, Eliceiri KW, Schindelin J, Cardona A, Seung HS.\n" +
				  "    Trainable Weka Segmentation: a machine learning tool for microscopy pixel classification.\n" +
				  "    Bioinformatics. 2017;33(15):2424-2426. doi:10.1093/bioinformatics/btx180\n";
	}
	if (isStarDistUsed) {
		textStr = textStr + "\n" +
				  lineStr + "\n" +
				  "StarDist (used by StarDist segmentation)\n" +
				  lineStr + "\n" +
				  "  - Schmidt U, Weigert M, Broaddus C, Myers G. Cell detection with star-convex polygons.\n" +
				  "    Medical Image Computing and Computer Assisted Intervention - MICCAI 2018. Lecture Notes in\n" +
				  "    Computer Science, vol 11071. Springer; 2018:265-273. doi:10.1007/978-3-030-00934-2_30\n";
	}
	textStr = textStr + "\n" +
			  "(Do not modify the line below: it records the tools used in this project)\n" +
			  "[tools] " + recordedKeysStr + "\n";

	File.saveString(textStr, citationPath);
	print("Citation file updated: " + citationPath);
}
