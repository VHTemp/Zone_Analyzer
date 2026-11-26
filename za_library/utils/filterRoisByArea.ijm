macro "filterRoisByArea" {
	// Delete all Rois from roiManager with an area smaller than minArea
	// return number of Rois with an area smaller than minArea or -1 if no ROI define by Analyze particle.
	
	
	arg = getArgument();
	arg = split(arg, "||");
	
	maskImgTitle = arg[0];
	minArea = arg[1];
	
	close("Results");
	roiManager("reset");
	roiManager("deselect");
	run("Select None");
	run("Set Measurements...", "area display redirect=None decimal=3");
	
	selectImage(maskImgTitle);
	run("Analyze Particles...", "  show=Overlay display add");
	
	if (roiManager("count") == 0) {
		print("filterRoisByArea: Analyze Particle did not return any regions of interest ");
		return "-1"
	}
	
	val = Table.getColumn("Area");
	
	// Delete all ROI with Area smaller than 5000
	smallRoiIndexArray = newArray();
	nSmallROI = 0;
	
	for (i = 0; i < val.length; i++) {
		if (val[i] < minArea) 	{
			smallRoiIndexArray[nSmallROI] = i;
			nSmallROI++;
		}
	}
	
	if (nSmallROI == 0) {
		print("filterRoisByArea: No ROI with an area smaller than " + minArea);
		return "0";
	
	} else {
		print("filterRoisByArea: "+ nSmallROI+ " ROIs deleted with an area smaller than " + minArea);
		roiManager("select", smallRoiIndexArray);
		roiManager("delete");
		nSmallROI = ""+nSmallROI;
		return nSmallROI;
}