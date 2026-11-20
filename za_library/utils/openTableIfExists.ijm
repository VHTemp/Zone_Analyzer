//Macro need a str with name of the table first and path second separated with ||

macro "openTableIfExists" {
	//function to open Table if not yet open, and select it
	
	arg = getArgument();
	arg = split(arg, "||");
	
	tableName = arg[0];
	path = arg[1];
	
	if(!isOpen(tableName)) {
		if(File.exists(path+tableName)) {
			Table.open(path+tableName);
		} else {
			print("ERROR: " + tableName + " not open in ImageJ neither present in " + path);
		}
	}
	selectWindow(tableName);
}