macro "setThreshold" {
	// Perform threshold from input
	
	arg = getArgument();
	arg = split(arg, "||");
	darkBackground = arg[0];
	thresholdMethod = arg[1];
	minThreshold = arg[2];
	maxThreshold = arg[3];
	
	
	if (thresholdMethod != "Manual") {
		if (darkBackground) {
			setAutoThreshold(thresholdMethod + " dark");
		} else {
			setAutoThreshold(thresholdMethod);
		}
	} else {
		if (darkBackground) {
			setAutoThreshold("dark");
		} else {
			setAutoThreshold();
		}
		setThreshold(minThreshold, maxThreshold);
	}
}
