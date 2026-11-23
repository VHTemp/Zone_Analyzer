macro "setWindowLocationAndSize" {
	// Function to relocate windows according a certain percentage of width and height of the screen, plus resize the window
	arg = getArgument();
	window = arg[0];
	percCoordWidth = arg[1];
	percCoordHeight = arg[2];
	percSizedWidth = arg[3];
	percSizedHeight = arg[4];
	
	x = (percCoordWidth/100)*screenWidth;
	y = (percCoordHeight/100)*screenWidth;
	width = (percSizedWidth/100)*screenWidth;
	height = (percSizedHeight/100)*screenWidth;
	
	script = "lw = WindowManager.getFrame('"+window+"');\n"+  //replace "log" with your window name
		 "if (lw!=null) {\n"+
		 "   lw.setLocation("+x+", "+y+");\n"+        //position
		 "   lw.setSize("+width+", "+height+")\n"+	  //size
		 "}\n";
	eval("script", script);
}
