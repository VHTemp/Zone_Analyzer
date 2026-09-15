//Macro need a str with name of the table first and path second separated with ||
	
macro "trackingTable_update" {
	arg = getArgument();
	arg = split(arg, "||");
	
	imgTitle = arg[0];
	tableName = arg[1];
	outputDir = arg[2];

	// Get image name, put it in a table and save it with a specific name
	
	runMacro("makeTableIf",tableName+"||"+outputDir);
	runMacro("openTableIf",tableName+"||"+outputDir); // table selected end of the function
	
	Table.set("Image", Table.size(), imgTitle);
	Table.update();
	Table.save(outputDir+tableName+".csv");
}