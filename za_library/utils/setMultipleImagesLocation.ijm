macro "setMultipleImagesLocation" {
	// Relocate all images to specific location.
	imgArray = getList("image.titles");
	for (img = 0; img < imgArray.length; img++) {
		selectImage(imgArray[img]);
		setLocation(0.20*screenWidth(), 0*screenHeight(), 0.40*screenWidth(), 0.90*screenHeight());
	}
}
