macro "setThreshold" {
	// Perform threshold from input
	
	arg = getArgument();
	arg = split(arg, "||");
	thresholdMethod = arg[0];
	minThreshold = arg[1];
	maxThreshold = arg[2];
	darkBackground = arg[3];
	
	resetThreshold;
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
