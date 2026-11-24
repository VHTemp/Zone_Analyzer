macro "doWatershedFillHole" {
	watershedFillHole = getArgument();
	// Performing watersheld Fill hole according user input
	if (watershedFillHole=="Watersheld"){
		run("Watershed");	
	} else if(watershedFillHole=="Fill hole") {
		run("Fill Holes");
	} else if (watershedFillHole=="Watersheld and then fill hole") {
		run("Watershed");
		run("Fill Holes");		
	} else if (watershedFillHole=="Fill hole and then watersheld") {
		run("Fill Holes");
		run("Watershed");		
	}
}
