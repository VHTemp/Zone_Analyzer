/**
 * @name        pickOverlapClass
 * @location    Fiji/macros/za_library/utils/
 * @description JavaScript used by utils/pickOverlapClass.ijm (the macro language cannot do it while a dialog is open):
 *                - cursor on a SOI: its overlap and the color of its class are shown in the status bar of ImageJ,
 *                - double-click on a SOI: the first slider of the dialog is set to the minimum of its class.
 *              The main window of ImageJ is moved to the right of the images, so that its status bar is visible.
 *              If several SOI are under the cursor, the smallest one is used.
 *
 * @usage       see utils/pickOverlapClass.ijm, which defines dialogTitleStr, channelStr, valuesStr, classesStr, namesStr,
 *              minimumsStr and titlesStr
 *
 * @return      "ok"
 */

(function() {
	var IJ = Java.type('ij.IJ');
	var WindowManager = Java.type('ij.WindowManager');
	var GenericDialog = Java.type('ij.gui.GenericDialog');
	var AwtWindow = Java.type('java.awt.Window');
	var MouseAdapter = Java.type('java.awt.event.MouseAdapter');
	var Adapter = Java.extend(MouseAdapter);

	// Copies: these values are kept if the script is run again for another channel
	var dialogStr = dialogTitleStr;
	var channel = channelStr;
	var valueArray = valuesStr.split(',');
	var classArray = classesStr.split(',');
	var nameArray = namesStr.split(',');
	var minimumArray = minimumsStr.split(',');
	var titleArray = titlesStr.split('||');

	// SOI of the reference channel: first elements of the overlay of the first image (the tool Synchronize Windows can add
	// its cursor at the end), with their bounds
	var roiArray = WindowManager.getImage(titleArray[0]).getOverlay().toArray();
	var boundsArray = [];
	for (var i = 0; i < valueArray.length; i++) boundsArray.push(roiArray[i].getBounds());

	function findSoi(x, y) {
		// Index of the smallest SOI that contains the pixel (x, y), or -1
		var foundInt = -1;
		var foundAreaNum = 0;
		for (var i = 0; i < valueArray.length; i++) {
			var b = boundsArray[i];
			if (!b.contains(x, y) || !roiArray[i].contains(x, y)) continue;
			var areaNum = b.width * b.height;
			if (foundInt < 0 || areaNum < foundAreaNum) {
				foundInt = i;
				foundAreaNum = areaNum;
			}
		}
		return foundInt;
	}

	function getSoi(e) {
		// Index of the SOI under the cursor, or -1 (or if the SOI are not shown: other slices of the stack)
		var ic = e.getSource();
		if (ic.getImage().getCurrentSlice() != 1) return -1;
		return findSoi(ic.offScreenX(e.getX()), ic.offScreenY(e.getY()));
	}

	function getSoiText(i) {
		// The value is cut, not rounded: 39.98 % is not shown as 40.0 % in the class 30 to 40 %
		var valueNum = Math.floor(parseFloat(valueArray[i]) * 10) / 10;
		return 'Overlap with ' + channel + ': ' + valueNum.toFixed(1) + ' %, color: ' + nameArray[parseInt(classArray[i])];
	}

	function setOverlapFactor(minimumStr) {
		// Set the first slider of the dialog. Return false if the dialog is not open.
		var windows = AwtWindow.getWindows();
		for (var i = 0; i < windows.length; i++) {
			var w = windows[i];
			if (!(w instanceof GenericDialog) || !w.isShowing() || String(w.getTitle()) != dialogStr) continue;
			w.getNumericFields().get(0).setText(minimumStr); // the slider follows the text
			return true;
		}
		return false;
	}

	var listener = new Adapter({
		mouseMoved: function(e) {
			var i = getSoi(e);
			if (i >= 0) IJ.showStatus(getSoiText(i));
		},
		mousePressed: function(e) {
			if (e.getClickCount() != 2 || e.getButton() != 1) return;
			var i = getSoi(e);
			if (i < 0) return;
			var classInt = parseInt(classArray[i]);
			if (classInt == 0) {
				IJ.showStatus(getSoiText(i) + ': not an overlap, factor not changed');
			} else if (setOverlapFactor(minimumArray[classInt])) {
				IJ.showStatus('Overlap factor set to ' + minimumArray[classInt] + ' %, color: ' + nameArray[classInt]);
			}
		}
	});

	// The status bar must be visible: the main window of ImageJ is put on the right of the images, above the dialog
	var ij = IJ.getInstance();
	if (ij != null) {
		var screen = Java.type('java.awt.Toolkit').getDefaultToolkit().getScreenSize();
		ij.setLocation(Math.max(0, Math.min(Math.round(screen.width * 0.67), screen.width - ij.getWidth())), 0);
		ij.toFront();
	}

	for (var t = 0; t < titleArray.length; t++) {
		var imp = WindowManager.getImage(titleArray[t]);
		if (imp == null || imp.getCanvas() == null) continue;
		imp.getCanvas().addMouseListener(listener);
		imp.getCanvas().addMouseMotionListener(listener);
	}
	return 'ok';
})();
