//Macro need a str with commaStrOfDirectory and path separated with ||
// Then commaStrOfDirectory is split with comma

macro "makeMutlipleDirectoryIf" {
	arg = getArgument();
	arg = split(arg, "||");
	
	commaStrOfDirectory = arg[0];
	path = arg[1];
	
	array = split(commaStrOfDirectory, ",");
	
	if(!endsWith(path, "/") && !endsWith(path, "\\")) {
		for (a = 0; a < array.length; a++) {
			array[a] = "/" + array[a];
		}
	}
	
	print("/*****************************/");
	print("call: makeMutlipleDirectoryIf:");
	print("Create the folder if it does not exist in");
	print(path);
	print("");
	
	for (i = 0; i < array.length; i++) {
		directoryName = array[i];
		// Create directory if not yet in dir
		if (!File.exists(path+directoryName)) {
			File.makeDirectory(path+directoryName);
			print("Directory : " + directoryName + " created");
		} else {
			print("Directory : " + directoryName + " already exists");
		}
	}
	print("/*****************************/");
}