macro "setBCLocation" {
	close("B&C");
	run("Brightness/Contrast...");
	selectWindow("B&C");
	setLocation(0.60*screenWidth(), 0.60*screenHeight());	
}