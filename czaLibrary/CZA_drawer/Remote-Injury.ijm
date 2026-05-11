// This code is used within the Custome Zone Analyser plugin
// The goal is to help users define injured and uninjured regions within a tissue section (such as the heart...)

print("Define the injured and non-injured areas");
roiManager("reset");
setTool("freehand");

waitForUser("Encircle the entire ventricle.\nThen click on 'OK'");
setForegroundColor(0, 255, 255);
roiManager("add & draw");
roiManager("Select", 0);
roiManager("Rename", "Remote");
run("Select None")
	
waitForUser("If there is an injury, circle it as follows:\n - Inside the ventricle: draw the boundary between the remote and injured areas as precisely as possible\n - Outside the ventricle: draw a line outside the ventricle's outline and connect it back to the starting point. No need to be precise.\n Then click on 'OK'.\n \nIf there is not wound, click directly on 'ok'");
getBoundingRect(x, y, width, height);
if (x>0 && y>0) {
	roiManager("add");
	roiManager("Select", newArray(0,1));
	roiManager("AND");
	setForegroundColor(255, 0, 255);
	roiManager("add & draw");
	roiManager("Select", 2);
	roiManager("Rename", "Wound");
	roiManager("Select", 1);
	roiManager("delete");
}


