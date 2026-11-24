macro "getOrCreateImgDuplicate" {
	// Duplicate the image only is not yet duplicated (with name duplicated name)
	arg = getArgument();
	arg = split(arg, "||");
	imgTitle = arg[0];
	duplicateTitle = arg[1];
	
	wdArray = getList("image.titles");
	isDuplicated = false;
	
	for (wd = 0; wd < wdArray.length; wd++) {
		if (wdArray[wd] == duplicateTitle) {
			isDuplicated = true;
			break;
		}	
	}
	
	if(!isDuplicated) {
		selectImage(imgTitle);
		run("Duplicate...","title="+duplicateTitle);
	}
	
	runMacro(utils+"/setMultipleImagesLocation.ijm");
	selectImage(duplicateTitle);
}
