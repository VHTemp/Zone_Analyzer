// This code is used within the Custome Zone Analyser plugin
// The goal is to help users define injured and uninjured regions within a tissue section (such as the heart...)

macro "Remote-Injury" {
	print("");
	print("Start segmenter to define Remote and Injury zone");
	macroName = "Remote-Injury"; // Just to find out, in the debug window, which macro has a bug
	ZoiDir = getArgument();
	core = getDirectory("macros") + "za_library/core/";
	utils = getDirectory("macros") + "za_library/utils/";
	wholeSectionDirectory = File.getParent(ZoiDir) + "/Whole-section/";
	segmenterDir = getDirectory("macros") + "/czaLibrary/CZA_drawer/";
	
	imgTitle = getTitle();
	selectImage(imgTitle);
	
	wholeSectionROIpresent = false;
	if (File.exists(wholeSectionDirectory)) {
		array = getFileList(wholeSectionDirectory);
		Array.print(array);
		
		for (a = 0; a < array.length; a++) {
			roiName = replace(array[a], ".zip", "");
			if (roiName == imgTitle) {
				roiManager("open", wholeSectionDirectory+roiName+".zip");
				wholeSectionROIpresent = true;
				print("Whole-section ROI found");
			}
		}
	}
	
	if (!wholeSectionROIpresent) {
		print("Whole-section ROI NOT found");
		action = runMacro(segmenterDir + "Whole-section.ijm", ZoiDir);
		if (action == "Delete" || action=="Stop Segmentation" || action=="[aborted]") exit;
	}
	
	roiManager("deselect");
	waitForUser("If there is an injury, circle it as follows:\n - Inside the ventricle: draw the boundary between the remote and injured areas as precisely as possible\n - Outside the ventricle: draw a line outside the ventricle's outline and connect it back to the starting point. No need to be precise.\n Then click on 'OK'.\n \nIf there is not wound, click directly on 'ok'");
	getBoundingRect(x, y, width, height);
	if (x>0 && y>0) {
		roiManager("Add");
		roiManager("Select", newArray(0,1));
		roiManager("AND");
		roiManager("Add");
		roiManager("Select", 2);
		roiManager("Rename", "Wound");
		roiManager("Select", newArray(0,2));
		roiManager("XOR");
		roiManager("Add");
		roiManager("Select", 3);
		roiManager("Rename", "Remote");
		roiManager("Select", newArray(0,1));
		roiManager("Delete");
	} else {
		roiManager("Select", 0);
		roiManager("Rename", "Uninjured");
	}
	
	actionStr = "Continue/Open next image||Redraw manually||Combine||Remove||Delete||Stop Segmentation";
	action = runMacro(core+"correctZoi.ijm", actionStr+"||"+imgTitle+"||"+ZoiDir);
	return action;
	
	if (action=="Stop Segmentation") {
		runMacro(utils+"closeAllWindows.ijm");
		exit("Macro stopped");
	}
	
	close("Mask");
	close("Summary");
	close("Results");
}


