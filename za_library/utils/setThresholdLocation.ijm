macro "setThresholdLocation" {
	close("Threshold");
	run("Threshold...");
	selectWindow("Threshold");
	setLocation(0.67*screenWidth(), 0.60*screenHeight());		
}
