//Macro need a str with:
/// - first : imageDirectory
/// - second : zoiDirectory 
/// all separated with ||

macro "tracking_overcheck" {
	arg = getArgument();
	arg = split(arg, "||");
	
	imageDirectory = arg[0];
	zoiDirectory = arg[1];
	
	zoiArray = getFileList(zoiDirectory);
	for (i = 0; i < zoiArray.length; i++) {
		zoiArray[i] = replace(zoiArray[i], ".zip", "");
	}
	
	imgArray = getFileList(imageDirectory);
	nbrImg = imgArray.length;
		
	toBeAnalyzed = newArray();
	
	if (zoiArray.length != 0) {
		n = 0;
		for (img = 0; img < imgArray.length; img++) {
			isImageAnalyzed = false; 
			for (zoi = 0; zoi < zoiArray.length; zoi++) {
				if (imgArray[img] == zoiArray[zoi]) {
					isImageAnalyzed = true;
				}
			}
			if(!isImageAnalyzed) {
				toBeAnalyzed[n] = imgArray[img];
				n++;
			}
		}
	} else {
		toBeAnalyzed = imgArray;
	}
	nbrImgToAnalyzed = toBeAnalyzed.length;
	toBeAnalyzed = String.join(toBeAnalyzed);
	
	print(nbrImgToAnalyzed + " out of " + nbrImg + " images analyzed");
	
	return toBeAnalyzed;
}