//Macro need a str with name of the table first and path second separated with ||

macro "ensureTable" {
	// check whether a specific table with tableName is open
	// is false : check whether the table is present in output directory. 
		// Is false : create it
	// is true : do nothing
	
	arg = getArgument();
	arg = split(arg, "||");
	
	tableName = arg[0];
	
	path = arg[1];

	if(!isOpen(tableName)) {
		if (File.exists(path+tableName)) {
			 print(tableName + " already present in " + path);
			 return "1";
		} else {
			Table.create(tableName);
			Table.save(path+tableName);
			print(tableName + " created and saved in " + path);	
			return "0";
		}
	} else {
		print(tableName + " already open in " + path);
		return "1";
	}
}