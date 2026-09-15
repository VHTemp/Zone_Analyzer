//Macro need a str with:
/// - first : name of the image first
/// - second : name of the table 
/// - third :outputDir
/// all separated with ||
	
	
macro "trackingTable_check" {
	arg = getArgument();
	arg = split(arg, "||");
	
	imgTitle = arg[0];
	tableName = arg[1];
	outputDir = arg[2];
	
	// check whether the imgTitle already in tableName and return true/false
	runMacro("openTableIf",tableName+"||"+outputDir); // table selected end of the function
	imgArray = Table.getColumn("Image");
	
	isPresent = "false";
	
	for (i = 0; i < imgArray.length; i++) {
		if (imgArray[i] == imgTable) {
			isPresent = "true";
			break;
		}
	}
	return isPresent;
}