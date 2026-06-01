// This code is used within the Custome Zone Analyser plugin
// The goal is to help users define injured and uninjured regions within a tissue section (such as the heart...)
drawerDir = getDirectory("macros") + "/czaLibrary/CZA_drawer/";

runMacro(drawerDir + "Whole-section.ijm");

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


