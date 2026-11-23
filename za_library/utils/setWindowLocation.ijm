
macro "setWindowLocation" {
	// Function to relocate windows according a certain percentage of width and height of the screen.
	arg = getArgument();
	window = arg[0];
	percCoordWidth = arg[1];
	percCoordHeight = arg[2];
		
	x = (percCoordWidth/100)*screenWidth;
	y = (percCoordHeight/100)*screenWidth;
	
	script = "lw = WindowManager.getFrame('"+window+"');\n"+ 
		 "if (lw!=null) {\n"+
		 "   lw.setLocation("+x+", "+y+");\n"+        //position                                        
		 "}\n";
	eval("script", script);
}
