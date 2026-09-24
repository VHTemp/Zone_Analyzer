macro "isDarkBackground" { 
	
	dark = isDarkBackground();
	return dark;
	
	
	
	function isDarkBackground() { 
	// Estimate whether the background is dark or light
	run("Duplicate...","title=temp");
	run("8-bit");
	run("Select All");
	getStatistics(area, mean, min, max, std, histogram);
	close("temp");
	if (mean > 130) {
		bg = "light";
	} else if (mean < 80) {
		bg = "dark";
	} else {
		Dialog.create("Choose background");
		Dialog.addChoice("Is the background darker or lighter?", newArray("light", "dark"), "dark");
		Dialog.show();
		if (Dialog.getChoice() == "light") {
			bg = "light";
		} else {
			bg = "dark";
		}
	}
	if (bg == "light") {
		return "0"
	} else {
		return "1"
	}
}
