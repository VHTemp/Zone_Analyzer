//Macro need a str with:
/// - first : imageDirectory
/// - second : zoiDirectory 
/// all separated with ||

macro "find_unprocessed_images" {
	print("");
	print("Start finding unprocessed images");
	print("");
	arg = getArgument();
	arg = split(arg, "||");
	
	imageDirectory = arg[0];
	print("Image folder: " + imageDirectory);
	imgArray = getFileList(imageDirectory);
	print(imgArray.length + " images found");
		
	zoiDirectory = arg[1];
	print("output folder: " + zoiDirectory);
	zoiArray = getFileList(zoiDirectory);
	print(zoiArray.length + " zip found");
	
	/// Remove the .zip extension so that the image name and the name zoi match
	for (i = 0; i < zoiArray.length; i++) {
			zoiArray[i] = replace(zoiArray[i], ".zip", "");
	}
		
	/// Creation of array of image to analyze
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
	toBeAnalyzed = String.join(toBeAnalyzed, "||");
	
	print(nbrImgToAnalyzed + "image(s) out of " + imgArray.length + " image(s) need to be processed");
	
	return toBeAnalyzed;
}