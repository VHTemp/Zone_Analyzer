function getScreenSize() {
	//get width and height of the screen
	sizeScreenHeight = screenHeight;
	sizeScreenWidth = screenWidth;
}

function setLocation_ROIManager() {
	roiManager("reset");
	selectWindow("ROI Manager");
	setLocation(0.55*screenWidth(), 0*screenHeight());
}

function setLocation_Log() {
	setLocationAndSizeWindows("Log", 0, 0, screenWidth()*0.20, screenHeight);
}

function setLocation_img() {
	setLocation(0.20*screenWidth(), 0*screenHeight(), screenWidth()*0.45, screenHeight());
}

function setLocation_BCThreshold() {
	setLocation(0.67*screenWidth(), 0.60*screenHeight());	
}

function setLocation_Dialog() {
	Dialog.setLocation(screenWidth()*0.67,screenHeight()*0.12);
}

function setLocationWindows(windows, percentageWidth, percentageHeight) {
	// Function to relocate windows according a certain percentage of width and height of the screen.
	
	w = (percentageWidth/100)*screenWidth;
	h = (percentageHeight/100)*screenWidth;
	script = "lw = WindowManager.getFrame('"+windows+"');\n"+  //replace "log" with your window name
		 "if (lw!=null) {\n"+
		 "   lw.setLocation("+w+", "+h+");\n"+        //position                                        
		 "}\n";
	eval("script", script);
}

function setLocationAndSizeWindows(windows, percentageWidth, percentageHeight, width, height) {
	// Function to relocate windows according a certain percentage of width and height of the screen, plus resize the window
	
	w = (percentageWidth/100)*screenWidth;
	h = (percentageHeight/100)*screenWidth;
	script = "lw = WindowManager.getFrame('"+windows+"');\n"+  //replace "log" with your window name
		 "if (lw!=null) {\n"+
		 "   lw.setLocation("+w+", "+h+");\n"+        //position
		 "   lw.setSize("+width+", "+height+")\n"+
		 "}\n";
	eval("script", script);
}
