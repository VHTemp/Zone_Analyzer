macro "closeAllWindows" {
	array = Array.concat(getList("window.titles"), getList("image.titles"));
	
	for (a = 0; a < array.length; a++) {
		close(array[a]);
		}
	
	print("All windows/images were closed");
}