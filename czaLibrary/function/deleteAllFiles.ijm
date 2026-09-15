

macro "deleteAllFiles"(path) {
	array = getFileList(path);
	for (i = 0; i < array.length; i++) {
		File.delete(path+array[i]);
	}
	print("All files in " + path + " were deleted");
}