//Macro need a str with name of the table first and path second separated with ||

macro "makeTableIf" {
	// check whether a specific table with tableName is open
	// is false : check whether the table is present in output directory. 
		// Is false : create it
	// is true : do nothing
	
	arg = getArgument();
	arg = split(arg, "||");
	
	tableName = arg[0];
	path = arg[1];

	if(!isOpen(tableName)) {
		if (File.exists(path+tableName+".csv")) {
			 print(tableName + " already present in " + path);
		} else {
			Table.create(tableName);
		Table.save(path+tableName+".csv");
		print(tableName + " created and saved in " + path);	
		}
	} else {
		print(tableName + " already open in " + path);
	}
}