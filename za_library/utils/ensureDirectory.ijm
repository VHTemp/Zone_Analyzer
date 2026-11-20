//Macro need a str with directoryName and path separated with ||

macro "ensureDirectory" {
	arg = getArgument();
	arg = split(arg, "||");
	
	directoryName = arg[0];
	path = arg[1];
	
	// Create directory if not yet in dir
	if (!File.exists(path+directoryName)) {
		File.makeDirectory(path+directoryName);
		print("Directory : " + directoryName + " created in " + path);
	} else {
		print("Directory : " + directoryName + " already exist in " + path);
	}
}