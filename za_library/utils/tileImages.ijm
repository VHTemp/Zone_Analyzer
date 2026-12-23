/**
 * @name        tileImages
 * @location    Fiji/macros/za_library/utils/
 * @description Put the windows of the images given side by side in a zone of the screen, as in Segmentation Viewer,
 *              each image fitted in a cell of a grid. The grid (number of rows and columns) is the one that shows the
 *              images the biggest in the zone (e.g. 2 wide images: one above the other; 3 wide images in a wide zone:
 *              side by side). The cells are filled row by row; the windows are put next to each other, without space
 *              between them. The zoom chosen by the user is removed (the whole images are seen, and the windows have
 *              the same size). The images that are not open are ignored. The last image given is the active image at
 *              the end.
 *              Call it out of batch mode (the windows of hidden images cannot be moved). If the windows are
 *              synchronized (synchronizeImages), stop the synchronization first: it puts them back at their place.
 *
 * @usage       runMacro(utilsDir + "tileImages.ijm", "0||0||65||90||" + imgTitleA + "||" + imgTitleB);
 *
 * @param xPercNum      left of the zone, in % of the screen width
 * @param yPercNum      top of the zone, in % of the screen height
 * @param widthPercNum  width of the zone, in % of the screen width
 * @param heightPercNum height of the zone, in % of the screen height
 * @param imgTitles     titles of the images (one argument per image, all with the same size)
 *
 * @return      nothing
 *
 * @output      nothing
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions

var macroNameStr = "tileImages"; // name of the macro: shows in the Debug window where the code stopped

macro "tileImages" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: tileImages");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 5) exit("tileImages: at least 5 arguments expected (x||y||width||height||imgTitle...)");
	zoneXInt = round(parseFloat(argArray[0]) / 100 * screenWidth);
	zoneYInt = round(parseFloat(argArray[1]) / 100 * screenHeight);
	zoneWidthInt = round(parseFloat(argArray[2]) / 100 * screenWidth);
	zoneHeightInt = round(parseFloat(argArray[3]) / 100 * screenHeight);
	titleArray = newArray();
	countInt = 0;
	for (a = 4; a < argArray.length; a++) {
		if (!isOpen(argArray[a])) continue;
		titleArray[countInt] = argArray[a];
		countInt++;
	}

	//===========================================================//
	// 2. Main code
	if (countInt > 0) tileWindows(titleArray, zoneXInt, zoneYInt, zoneWidthInt, zoneHeightInt);

	//===========================================================//
	// 3. Functions

	function tileWindows(titleArray, zoneXInt, zoneYInt, zoneWidthInt, zoneHeightInt) {
		// Windows of the images titleArray in the zone, each fitted in a cell of the grid that shows them the biggest
		countInt = titleArray.length;
		selectImage(titleArray[0]);
		imgWidthInt = getWidth();
		imgHeightInt = getHeight();
		rowInt = 1;
		colInt = countInt;
		bestScaleNum = 0;
		for (r = 1; r <= countInt; r++) {
			c = Math.ceil(countInt / r);
			scaleNum = minOf((zoneWidthInt / c) / imgWidthInt, (zoneHeightInt / r) / imgHeightInt);
			if (scaleNum > bestScaleNum) {
				bestScaleNum = scaleNum;
				rowInt = r;
				colInt = c;
			}
		}
		cellWidthInt = floor(zoneWidthInt / colInt);
		cellHeightInt = floor(zoneHeightInt / rowInt);

		// Twice: a window that has just been shown can still be resized by ImageJ just after the first pass
		for (passInt = 0; passInt < 2; passInt++) {
			if (passInt == 1) wait(150);
			stepXInt = cellWidthInt;
			stepYInt = cellHeightInt;
			for (w = 0; w < countInt; w++) {
				colIndex = w % colInt;
				rowIndex = floor(w / colInt);
				selectImage(titleArray[w]);
				if (passInt == 0) removeZoom();
				// size of a cell: the image is zoomed to fit in it, then the window takes the size of the image
				setLocation(zoneXInt + colIndex * stepXInt, zoneYInt + rowIndex * stepYInt, cellWidthInt, cellHeightInt);
				if (w == 0) {
					// the next windows are put side by side, without space between them
					getLocationAndSize(xInt, yInt, stepXInt, stepYInt);
				} else {
					// a stack has a slider below the image: its window is higher
					getLocationAndSize(xInt, yInt, winWidthInt, winHeightInt);
					stepYInt = maxOf(stepYInt, winHeightInt);
				}
			}
		}
	}

	function removeZoom() {
		// Remove the zoom of the user from the active image: the whole image is seen (otherwise the window of a zoomed
		// image has another size). "Original Scale" does nothing if the zoom is already the original one, even if only
		// a part of the image is seen (window synchronized): the image is zoomed in between.
		run("Original Scale");
		run("In [+]");
		run("Original Scale");
	}
}
