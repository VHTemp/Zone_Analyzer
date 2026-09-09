//General function
function closeAllwindows() {
	array = Array.concat(getList("window.titles"), getList("image.titles"));
	
	for (a = 0; a < array.length; a++) {
		close(array[a]);
		}
	
	print("All windows/images were closed");
}

function makeDirectoryIf(directoryName, path) {
	// Create directory if not yet in dir
	if (!File.exists(path+directoryName)) {
		File.makeDirectory(path+directoryName);
		print("Directory : " + directoryName + " created in " + path);
	} else {
		print("Directory : " + directoryName + " already exist in " + path);
	}
}

function makeMutlipleDirectoryIf(commaStrOfDirectory, path) {
	array = split(commaStrOfDirectory, ",");
	for (i = 0; i < array.length; i++) {
		array[i] = String.trim(array[i]);
		makeDirectoryIf(array[i], path);
	}
}

function makeTableIf(tableName, path) {
	// check whether a specific table with tableName is open
	// is false : check whether the table is present in output directory. 
		// Is false : create it
	// is true : do nothing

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

function openTableIf(tableName, path) {
	//function to open Table if not yet open, and select it
	
	if(!isOpen(tableName)) {
		if(File.exists(path+tableName+".csv")) {
			Table.open(path+tableName+".csv");
		} else {
			print("ERROR: " + tableName + " not open in ImageJ neither present in " + path);
		}
	}
	selectWindow(tableName);
}

function deleteAllFiles(path) {
	array = getFileList(path);
	for (i = 0; i < array.length; i++) {
		File.delete(path+array[i]);
	}
	print("All files in " + dir + " were deleted");
}

function setUp(commaStrOfDirectory) {
	closeAllwindows();
	makeMutlipleDirectoryIf(commaStrOfDirectory);
}

function tearDown(path) {
	closeAllwindows();
	deleteAllFiles(path);
}



// function trackingTable
function trackingTable_update(imgTitle, tableName, outputDir) { 
	// Get image name, put it in a table and save it with a specific name
	
	makeTableIf(tableName, outputDir);
	openTableIf(tableName, outputDir); // table selected end of the function
	
	Table.set("Image", Table.size(), imgTitle);
	Table.update();
	Table.save(outputDir+tableName+".csv");
}

function trackingTable_check(imgTable, tableName, outputDir) { 
	// check whether the imgTitle already in tableName and return true/false
	
	openTableIf(tableName, outputDir); // table selected end of the function
	imgArray = Table.getColumn("Image");
	isPresent = false;
	
	for (i = 0; i < imgArray.length; i++) {
		if (imgArray[i] == imgTable) {
			isPresent = true;
			break;
		}
	}
	return isPresent;
}

function trackingTable_overcheck(imageDirectory, tableName, outputDir) {
	openTableIf(tableName, outputDir);
	tableArray = Table.getColumn("Image");
	tableSize = Table.size();
	
	imgArray = getFileList(imageDirectory);
	nbrImg = imgArray.length;
	
	print(tableSize + " out of " + nbrImg + " images analyzed");
	
	toBeAnalyzed = newArray();
	n = 0;
	
	if (tableSize != nbrImg) {
		for (img = 0; img < imgArray.length; img++) {
			isImageAnalyzed = false; 
			for (count = 0; count < tableArray.length; count++) {
				if (imgArray[img] == tableArray[count]) {
					isImageAnalyzed = true;
				}
			}
			if(!isImageAnalyzed) {
				toBeAnalyzed[n] = imgArray[img];
				n++;
			}
		}
		toBeAnalyzed = String.join(toBeAnalyzed);
	} else {
		print("All images were analyzed");
	}
	
	return toBeAnalyzed;
}
	