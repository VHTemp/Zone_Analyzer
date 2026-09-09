function zoiCorrection(arrayPossibleAction) {
	//possibleActionArray can be newArray("Continue/Open next image", "Redraw manually", "Combine", "Substract", "Delete", "Open previous image");
		
		for (i = 0; i < arrayPossibleAction.length; i++) {
			if (arrayPossibleAction[i] == "Continue/Open next image") continue = true;
			if (arrayPossibleAction[i] == "Redraw manually") redraw = true;
			if (arrayPossibleAction[i] == "Combine") combine = true;
			if (arrayPossibleAction[i] == "Substract") substract = true;
			if (arrayPossibleAction[i] == "Delete") delete = true;
			if (arrayPossibleAction[i] == "Open previous image") previous = true;
		}

		
		roiArray = newArray();
		for (roi = 0; roi < roiManager("count"); roi++) {
				roiManager("select", roi);
				roiArray[roi] = Roi.getName();
		}
	
		keepGoing = true;
		while (keepGoing) {
			roiManager("deselect");
			roiManager("show all with labels");
			setTool("free hand");
			Dialog.createNonBlocking("Check and Correct");
			setLocation_Log();
			Dialog.addChoice("What do you want to do? ", arrayPossibleAction);
			Dialog.addChoice("To which Zone (only for 'add' or 'substract')", roiArray);
			Dialog.addMessage("______________________________________________________");
			if (continue) Dialog.addMessage("Continue/Open next image: Continue to define zone with the next step or close the images and go to the next one");
			if (redraw) Dialog.addMessage("Redraw manually: Redraw completely the Zone you selected");
			if (combine) Dialog.addMessage("Combine: draw a new area of the image, overlapping a Zone already drawn, it will be added to the zone");
			if (substract) Dialog.addMessage("Remove: draw new area of the image, overlapping a Zone already drawn, it will be removed from the zone");
			if (delete) Dialog.addMessage("Delete: Delete the Zone drawn, if it is too complicated to fix. You can restart later the macro to redraw properly the zone(s)");
			if (delete) Dialog.addMessage("Open previous image: close the images and go to the previous one");
			Dialog.addMessage("______________________________________________________");
			Dialog.show();
	
			action = Dialog.getChoice();
			nameZone = Dialog.getChoice();
	
		if(selectionType() != -1 && action == "Combine" || action == "Substract") {
			roiManager("add");
			indexRoi = ROIgetIndex(nameZone);
			roiManager("select", indexRoi);
			roiManager("rename", "temp");
			roiManager("Select", newArray(indexRoi,roiCount));   // roiCount will be the number of roi before adding the new one
			roiManager("AND");									// however roi is the index so if there are 5 roi, the last one will be index 4
			if(selectionType() != -1) {
				if (action == "Combine") {
					roiManager("Combine");
					roiManager("add");
					roiManager("select", roiCount+1);
				} else if (action == "Substract") {
					roiManager("Add");
					roiManager("select", newArray(indexRoi,roiCount+1));
					roiManager("XOR");
					roiManager("Add");
					roiManager("select", roiCount+2);
				}
				roiManager("rename", nameZone);
				ROIkeep(roiArray);
				roiManager("deselect");
				roiManager("save", ZoiDir+imgTitle+".zip");
				print("Save ROI in: " + ZoiDir);
			} else {
				waitForUser("error: the zone you want to add or substract to a zone should overlapp this zone");
				roiManager("select", indexRoi);
				roiManager("rename", nameZone);
				ROIkeep(roiArray);
				roiManager("deselect");
				
			}
		} else if (selectionType() != -1 && action == "Redraw manually") {
			roiManager("add");
			indexRoi = ROIgetIndex(nameZone);
			roiManager("select", indexRoi);
			roiManager("delete");
			roiManager("select", roiManager("count")-1);
			roiManager("rename", nameZone);					
		} else if(action == "Delete") {
			File.delete(ZoiDir+imgArray[img]+".zip");
			print("ROI deleted");
			keepGoing = false;
			
		} else if (action == "Continue/Open next image") {
			keepGoing = false;
			
		} else if (action == "Open previous image") {
			keepGoing = false;
		}
	}
	return action;
}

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