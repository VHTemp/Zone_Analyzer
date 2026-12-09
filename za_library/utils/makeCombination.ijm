/**
 * @name        makeCombination
 * @location    Fiji/macros/za_library/utils/
 * @description Make all the possible combinations of the channels, except the reference channel.
 *              Example with A, B, C (reference: DAPI): A, B, A-B, C, A-C, B-C, A-B-C.
 *              Channel names are first replaced by letters to avoid problems caused by the names.
 *
 * @usage       combinationStr = runMacro(utilsDir + "makeCombination.ijm", String.join(nameChannelArray, ",") + "||" + refChannel);
 *              combinationArray = split(combinationStr, "(\\|\\|)");
 *
 * @param nameChannelsStr  names of all channels, separated by ","
 * @param refChannel       name of the reference channel (excluded from the combinations)
 *
 * @return      all combinations separated by "||" (channels of a combination are separated by "-")
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions

var macroNameStr = "makeCombination"; // name of the macro: shows in the Debug window where the code stopped

macro "makeCombination" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: makeCombination");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 2) exit("makeCombination: 2 arguments expected (nameChannelsStr||refChannel)");
	nameChannelArray = split(argArray[0], ",");
	refChannel = argArray[1];

	//===========================================================//
	// 2. Main code

	// Array containing the name of the channels except the reference channel, in alphabetical order
	nonRefChannelArray = newArray();
	countInt = 0;
	for (c = 0; c < nameChannelArray.length; c++) {
		if (nameChannelArray[c] != refChannel) {
			nonRefChannelArray[countInt] = nameChannelArray[c];
			countInt++;
		}
	}
	nonRefChannelArray = Array.sort(nonRefChannelArray);

	// To avoid any problem caused by the names of the channels, each channel is replaced by a letter
	List.clear();
	letterArray = newArray(nonRefChannelArray.length);
	for (c = 0; c < nonRefChannelArray.length; c++) {
		letterStr = fromCharCode(65 + c);
		List.set(letterStr, nonRefChannelArray[c]);
		letterArray[c] = letterStr;
	}

	// Create the combinations. For each letter:
	//   - add the letter alone
	//   - then add this letter to all the combinations already created
	combinationCountInt = pow(2, nonRefChannelArray.length) - 1;
	letterCombinationArray = newArray(combinationCountInt);
	combinationIndexInt = 0;
	for (l = 0; l < letterArray.length; l++) {
		existingCountInt = combinationIndexInt; // number of combinations on which the new letter is concatenated
		letterCombinationArray[combinationIndexInt] = letterArray[l];
		combinationIndexInt++;
		for (k = 0; k < existingCountInt; k++) {
			letterCombinationArray[combinationIndexInt] = letterCombinationArray[k] + "-" + letterArray[l];
			combinationIndexInt++;
		}
	}

	// Replace the letters by the true channel names
	print("Total number of combinations: " + combinationCountInt);
	combinationArray = newArray(letterCombinationArray.length);
	for (k = 0; k < letterCombinationArray.length; k++) {
		combinationArray[k] = convertLettersToNames(letterCombinationArray[k]);
		print("Combination " + (k + 1) + ": " + combinationArray[k]);
	}

	combinationStr = String.join(combinationArray, "||");
	return combinationStr;

	//===========================================================//
	// 3. Functions

	function convertLettersToNames(letterCombinationStr) {
		// Transform a combination of letters ("A-C") into a combination of channel names ("GFP-RFP")
		letterArray = split(letterCombinationStr, "-");
		nameArray = newArray(letterArray.length);
		for (l = 0; l < letterArray.length; l++) {
			nameArray[l] = List.get(letterArray[l]);
		}
		return String.join(nameArray, "-");
	}
}
