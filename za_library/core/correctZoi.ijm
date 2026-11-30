//Macro need a str with all possible action possible, all separated with ||
//possibleActionArray can be newArray("Continue/Open next image", "Redraw manually", "Combine", "Remove", "Delete", "Open previous image", "Stop Segmentation");
var utils;

macro "correctZoi" {

	utils = getDirectory("macros") + "za_library/utils/";
	setBatchMode("hide");
	print("Start zoiCorrection macro");
	arg = getArgument();
	arrayPossibleAction = split(arg, "||");
	
	keepGoing = false;
	redraw = false; 
	combine = false; 
	remove = false; 
	delete = false; 
	previous = false;
	stop = false;
		
		count=0;
		actionArray = newArray();
		for (i = 0; i < arrayPossibleAction.length-2; i++) {
			if (arrayPossibleAction[i] == "Continue/Open next image") {
				actionArray[count] = "Continue/Open next image";
			 	keepGoing = true;
			 	count++;
			} else if (arrayPossibleAction[i] == "Redraw manually") {
				actionArray[count] = "Redraw manually";
				redraw = true;
				count++;
			} else if (arrayPossibleAction[i] == "Combine") {
				actionArray[count] = "Combine";
				combine = true;
				count++;
			} else if (arrayPossibleAction[i] == "Remove") {
				actionArray[count] = "Remove";
				remove = true;
				count++;
			} else if (arrayPossibleAction[i] == "Delete") {
				actionArray[count] = "Delete";
				delete = true;
				count++;
			} else if (arrayPossibleAction[i] == "Open previous image") {
				actionArray[count] = "Open previous image";
				previous = true;
				count++;
			} else if (arrayPossibleAction[i] == "Stop Segmentation") {
				actionArray[count] = "Stop Segmentation";
				stop = true;
				count++;
			}
		}
		
		imgTitle = arrayPossibleAction[arrayPossibleAction.length-2];
		ZoiDir = arrayPossibleAction[arrayPossibleAction.length-1];
		if (ZoiDir == "") {
			exit("error message. In zoiCorrection: ZoiDir is empty");
		}
		print("Get imgTitle: "+ imgTitle);
		print("Get ZoiDir: "+ ZoiDir);

		
		roiArray = newArray();
		for (roi = 0; roi < roiManager("count"); roi++) {
				roiManager("select", roi);
				roiArray[roi] = Roi.getName();
		}
		print("ROI: ");
		Array.print(roiArray);
		print("");
	
		keepGoing = true;
		while (keepGoing) {
			setBatchMode("exit and display");
			roiManager("deselect");
			roiManager("show all without labels");
			setTool("free hand");
			selectImage(imgTitle);
			setLocation_multipleImg();
			
			Dialog.createNonBlocking("Check and Correct");
			setLocation_Dialog();
			Dialog.addChoice("What do you want to do? ", actionArray);
			Dialog.addChoice("To which Zone (only for 'add' or 'substract')", roiArray);
			Dialog.addMessage("______________________________________________________");
			if (keepGoing) Dialog.addMessage("Continue/Open next image: Continue to define zone with the next step or close the images and go to the next one");
			if (redraw) Dialog.addMessage("Redraw manually: Redraw completely the Zone you selected");
			if (combine) Dialog.addMessage("Combine: draw a new area of the image, overlapping a Zone already drawn, it will be added to the zone");
			if (remove) Dialog.addMessage("Remove: draw new area of the image, overlapping a Zone already drawn, it will be removed from the zone");
			if (delete) Dialog.addMessage("Delete: Delete the Zone drawn, if it is too complicated to fix. You can restart later the macro to redraw properly the zone(s)");
			if (previous) Dialog.addMessage("Open previous image: close the images and go to the previous one");
			if (stop) Dialog.addMessage("Stop the plugin");
			Dialog.addMessage("______________________________________________________");
			Dialog.show();
	
			action = Dialog.getChoice();
			nameZone = Dialog.getChoice();
			roiManager("Show None");
	
			if(selectionType() != -1 && action == "Combine" || action == "Remove") {
				roiManager("add");
				roiCount = roiManager("count");
				indexRoi = ROIgetIndex(nameZone);
				roiManager("select", indexRoi);
				roiManager("rename", "temp");
				roiManager("Select", newArray(indexRoi,roiCount-1));   // roiCount = nbr of roi before adding last one. If there are 5 ROI in ROI manager, the last one in ROI n°4
				roiManager("and");
				if(selectionType() != -1) {
					print("New ROI overlappe with previous one");
					roiManager("Select", newArray(indexRoi,roiCount-1));
					
					if (action == "Combine") {
						roiManager("Combine");
						roiManager("Add");
						roiManager("select", roiCount);
						roiManager("rename", nameZone);
						print("Combine the drawn zone to " + nameZone + "in index" + indexRoi);
						
					} else if (action == "Remove") {
						roiManager("and");
						roiManager("add");
						roiManager("Select", newArray(indexRoi,roiCount));
						roiManager("XOR");
						roiManager("Add");
						roiManager("select", roiCount+1);
						roiManager("rename", nameZone);
						print("Remove the drawn zone to " + nameZone + "in index" + indexRoi);
					}
					ROIkeep(roiArray);
					
				} else {
					waitForUser("error: the zone you want to Combine or Remove to a zone should overlapp this zone");
					roiManager("select", indexRoi);
					roiManager("rename", nameZone);
					ROIkeep(roiArray);
				}
				roiManager("deselect");
				
			} else if (selectionType() != -1 && action == "Redraw manually") {
				nDeleted = runMacro(utils+"removeNumericNamedRois.ijm");
				print(nDeleted + " ROI(s) removed");
				
				roiManager("add");
				indexRoi = ROIgetIndex(nameZone);
				roiManager("select", indexRoi);
				roiManager("delete");
				roiManager("select", roiManager("count")-1);
				roiManager("rename", nameZone);	
				
			} else if(action == "Delete") {
				isDeleted = File.delete(ZoiDir+imgTitle+".zip");
				if (isDeleted) {
					print("ROI deleted");
				} else {
					if (File.exists(ZoiDir+imgTitle+".zip")) {
						print("Problem: ROI NOT deleted");
						waitForUser("Please note that an issue has occurred and the ROI has not been deleted.");
					} else {
						print("ROI was not deleted because it does not exist");
					}
				}
				keepGoing = false;
				
			} else if (action == "Continue/Open next image" || action == "Open previous image" || action == "Stop Segmentation") {
				keepGoing = false;
			}
		}
		
		roiManager("deselect");
		if (action != "Delete") {
			roiManager("save", ZoiDir+imgTitle+".zip");
			print("Save ROI in: " + ZoiDir);
		}
		return action;
	

//Function//

function ROIgetIndex(name) {
	for (i = 0; i < roiManager("count"); i++) {
		roiManager("select", i);
		if (Roi.getName() == name) {
			return i;
		}
		if (i == roiManager("count")-1) {
			exit("ROISelect: name not found");
		}
	}
}
	
function ROIkeep(array) {
	deleteArray = newArray();
	n=0;
	for (i = 0; i < roiManager("count"); i++) {
		roiManager("select", i);
		delete=true;
		for (nameI = 0; nameI < array.length; nameI++) {
			if (Roi.getName() == array[nameI]) {
				delete = false;
			}	
		}
		if (delete) {
			deleteArray[n] = i;
			n++;
		}
	}
	roiManager("select", deleteArray);
	roiManager("delete");
}

function setLocation_Dialog() {
	Dialog.setLocation(screenWidth()*0.64,screenHeight()*0.12);
}

function setLocation_multipleImg() { 
	imgArray = getList("image.titles");
	for (img = 0; img < imgArray.length; img++) {
		selectImage(imgArray[img]);
		setLocation_img();
	}
}

function setLocation_img() {
	setLocation(0.20*screenWidth(), 0*screenHeight(), 0.35*screenWidth(), 0.90*screenHeight());
}

}