test=false;
if (test) {
	channel = newArray("DAPI", "Phalloidin", "Mef2c", "BrdU");
	refChannel = "DAPI";
}

macro "makeCombinaison" {
	//Need the following argument
	// - array of the channel
	// - name of the refChannel
	
	if (!test) {
		arg = getArgument();
		arg = split(arg, "||");
		channelNameArray = split(arg[0], ",");
		refChannel = arg[1];
	}

	// Create array containing name of channel - ref channel + ordre it in alphabetic order
	nonRefChannelNameArray = newArray(channel.length - 1);
	count = 0;
	for (i = 0; i < channel.length; i++) {
		if (channel[i] != refChannel) {
			nonRefChannelNameArray[count] = channel[i];
			count++;
		}
	}
	nonRefChannelNameArray = Array.sort(nonRefChannelNameArray);
	
	// To avoid any problem can be caused by the name of the channel, channelName will be simplified using simple lettre
	simpleNameArray = newArray(nonRefChannelNameArray.length);
	for (i = 0; i < nonRefChannelNameArray.length; i++) {
		lettre = fromCharCode(65 + i);
		List.set(lettre, nonRefChannelNameArray[i]);
		simpleNameArray[i] = lettre;
	}
	
	// Create combinaison
	// For each lettre: 
	//   - Add the lettre
	//   - then add this lettre to all other value in the combiArray
	
	nbrCombinaison = pow(2, nonRefChannelNameArray.length) - 1;
	combiArray = newArray(nbrCombinaison); 
	nCombi = 0;
	
	for (ch = 0; ch < nonRefChannelNameArray.length; ch++) {
		lettre = simpleNameArray[ch];
		nExisting = nCombi; // Keep the number of combinaison on which the the new lettre should be concatenate on.
	
		combiArray[nCombi] = lettre;
		nCombi++;
	
		for (k = 0; k < nExisting; k++) { // For loop activated after the first channel A, allow to concatenate new lettre to previous combinaison.
			combiArray[nCombi] = combiArray[k] + "-" + lettre;
			nCombi++;
		}
	}
	
	// Recreate appropriate combinaison with true name channel
	print("Number total of combinaison: " + nbrCombinaison);
	trueCombiArray = newArray(combiArray.length);
	
	for (i = 0; i < combiArray.length; i++) {
		trueCombiArray[i] = lettersToNames(combiArray[i]);
		print("Combinaison " + (i + 1) + ": " + trueCombiArray[i]);
	}
	
	
	function lettersToNames(combi) {
		// Transforme lettre to name channel according list
		letters = split(combi, "-");
		names = newArray(letters.length);
		for (k = 0; k < letters.length; k++) {
			names[k] = List.get(letters[k]);
		}
		return String.join(names, "-");
	}
}
