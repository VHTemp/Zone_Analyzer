
macro "getBackground" { 
	// Estimate whether the background is dark or light
	run("Duplicate...","title=temp");
	run("8-bit");
	run("Select All");
	getStatistics(area, mean, min, max, std, histogram);
	if (mean > 130) {
		return "light"
	} else if (mean < 80) {
		return "dark"
	} else {
		Dialog.create("Choose background");
		Dialog.addChoice("Is the background darker or lighter?", newArray("light", "dark"), "dark");
		Dialog.show();
		return Dialog.getChoice();
	}
	close("temp");
}
