macro "setMultipleImagesLocation" {
	// Relocate all images to specific location.
	imgArray = getList("image.titles");
	for (img = 0; img < imgArray.length; img++) {
		selectImage(imgArray[img]);
		setLocation_img();
	}
}
