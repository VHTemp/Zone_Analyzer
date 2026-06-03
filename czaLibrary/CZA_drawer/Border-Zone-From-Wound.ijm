// This code is used within the Custome Zone Analyser plugin
// The goal is to help users define injured and uninjured regions within a tissue section (such as the heart...)
drawerDir = getDirectory("macros") + "/czaLibrary/CZA_drawer/";

IsBZTableOpen = false;
list = getList("window.titles");
for (wd = 0; wd < list.length; wd++) {
	if (list[wd] == "BZTable") {
		IsBZTableOpen = true;
	}
}

if (!IsBZTableOpen) {
	getPixelSize(unit, pixelWidth, pixelHeight);
	Dialog.create("Feature to define border zone");
	Dialog.addMessage("First you will define the Wound and Remote region");
	Dialog.addMessage("Then, the border areas will be defined automatically based on the settings below.");
	Dialog.addChoice("Direction of border zones creation", newArray("toward the wound", "toward the remote"), "toward the remote");
	Dialog.addNumber("Size of the border zone in " + unit, 100);
	Dialog.show();
	
	bzDir = Dialog.getChoice();
	bzSize = Dialog.getNumber();
	
	Table.create("BZTable");
	Table.set("bzDir", 0, bzDir);
	Table.set("bzSize", 0, bzSize);
	Table.update;
} else (IsBZTableOpen) {
	selectWindow("BZTable");
	bzDir = Table.getString("bzDir", bzDir);
	bzSize = Table.get("bzSize", bzSize);
}

runMacro(drawerDir + "Remote-Injury.ijm");
roiManager("deselect");
setBatchMode("hide");

for (bz = 0; bz < bzs; bz++) {
	roi0=bz;
	roi1=bz+1;
	roi2=bz+2;
	bzName = "BZ"+bz+1;
	
	if (bzDir == "toward the wound" && bz == 0) {
		roi0=1;
		roi1=0;
		roi2=2;
	}
	
	roiManager("Select", roi0);
	run("Enlarge...", "enlarge="+bzSize);
	roiManager("Add");
	roiManager("Select", newArray(roi1,roi2));
	roiManager("AND");
	roiManager("Add");
	roiManager("Select", roi2);
	roiManager("Delete");
	roiManager("Select", roi2);
	roiManager("Rename", bzName);
	// Check whether last bzName == Remote
	roiManager("Select", roi1);
	area1=getValue("Area");
	roiManager("Select", roi2);
	area2=getValue("Area");
	// If yes, stop the creation of the bz since we reach the extremity of the section
	if (area1 == area2) {
		print(bzName + " is the last possible border zone.\nThe section limit has been reached.");
		roiManager("Select", roi1);
		roiManager("delete");
		break;
	} else { // If not, update Remote ROI and continue
	roiManager("Select", newArray(roi1,roi2));
	roiManager("XOR");
	roiManager("Add");
	roiManager("Select", roi1);
	roiManager("Delete");
	roiManager("Select", roi2);
	roiManager("Rename", "Remote");
	}
}

setBatchMode("exit and display");