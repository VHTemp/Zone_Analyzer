/**
 * @name        synchronizeWindows
 * @location    Fiji/macros/za_library/utils/
 * @description JavaScript used by Segmentation_Viewer and utils/synchronizeImages (the macro language cannot do it):
 *                - keeps the size and the location of the windows shown (a zoom no longer enlarges a window):
 *                  checked every 100 ms by a timer, which stops by itself when the macro is no longer running,
 *                - same zoom and same position in all the windows shown (zoom with the mouse wheel too),
 *                - cursor and slice synchronized with the tool Analyze > Tools > Synchronize Windows.
 *              Only the windows shown are used (an image hidden by the batch mode has no window), and only the windows
 *              of the images named in titlesStr if it is given.
 *
 * @usage       jsStr = "var keepInt = 1; var syncInt = 1;\n" + File.openAsString(utilsDir + "synchronizeWindows.js");
 *              eval("script", jsStr);
 *
 * @param keepInt  1: start (or restart) for the windows shown. 0: stop everything (timer and tool).
 * @param syncInt  1: zoom, position, cursor and slice synchronized. 0: only the size of the windows is kept.
 * @param titlesStr  (optional) titles of the images to synchronize, separated by "||" (all the windows shown if
 *                   it is not defined or empty)
 * @param cellWidth, cellHeight  (optional, Segmentation_Viewer) size given to each window (its location is kept),
 *                   the whole image zoomed to be seen in it. Not defined or 0: the windows keep their size.
 *
 * @return      nothing (errors are written in the Log window)
 */

var IJ = Java.type('ij.IJ');
var WindowManager = Java.type('ij.WindowManager');
var Interpreter = Java.type('ij.macro.Interpreter');
var SyncWindows = Java.type('ij.plugin.frame.SyncWindows');
var WindowEvent = Java.type('java.awt.event.WindowEvent');
var Rectangle = Java.type('java.awt.Rectangle');
var Timer = Java.type('javax.swing.Timer');
var Vector = Java.type('java.util.Vector');
var Integer = Java.type('java.lang.Integer');

// 1. Stop the timer of the previous windows
var oldTimer = IJ.getProperty('ZoneAnalyzer.windowTimer');
if (oldTimer != null) oldTimer.stop();
IJ.setProperty('ZoneAnalyzer.windowTimer', null);

// 2. Windows shown (only the images of titlesStr if it is given), with their size and location.
//    cellWidth and cellHeight given: a window that does not have this size takes it (its location is kept),
//    and its image is zoomed to be seen entirely in it
var titleFilterArray = null;
if (typeof titlesStr !== 'undefined' && titlesStr != '') titleFilterArray = titlesStr.split('||');
var isCellSize = keepInt == 1 && typeof cellWidth !== 'undefined' && typeof cellHeight !== 'undefined' && cellWidth > 0 && cellHeight > 0;
var winArray = [];
var boundsArray = [];
var idVector = new Vector();
var idArray = WindowManager.getIDList();
if (idArray != null) {
	for (var i = 0; i < idArray.length; i++) {
		var imp = WindowManager.getImage(idArray[i]);
		var isKept = imp != null && imp.getWindow() != null;
		if (isKept && titleFilterArray != null) isKept = titleFilterArray.indexOf(String(imp.getTitle())) >= 0;
		if (isKept) {
			var win = imp.getWindow();
			var cellBounds = null;
			if (isCellSize) cellBounds = new Rectangle(win.getX(), win.getY(), cellWidth, cellHeight);
			if (cellBounds != null && !win.getBounds().equals(cellBounds)) {
				win.setBounds(cellBounds);
				var ic = win.getCanvas();
				ic.setSourceRect(new Rectangle(0, 0, imp.getWidth(), imp.getHeight())); // whole image
				ic.fitToWindow();
				win.validate();
				ic.repaint();
			}
			winArray.push(win);
			boundsArray.push(new Rectangle(win.getBounds()));
			idVector.add(Integer.valueOf(idArray[i]));
		}
	}
}

// 3. Tool Synchronize Windows (cursor and slice): the windows shown are selected in its list
//    (same as the buttons "Unsynchronize All" then "Synchronize All", for these windows only)
var sw = SyncWindows.getInstance();
if (keepInt == 0 || syncInt == 0) {
	if (sw != null) sw.windowClosing(new WindowEvent(sw, WindowEvent.WINDOW_CLOSING));
} else {
	if (sw == null) sw = new SyncWindows();
	var cls = SyncWindows.class;
	var removeMethod = cls.getDeclaredMethod('removeAllWindows', Java.to([], 'java.lang.Class[]'));
	removeMethod.setAccessible(true);
	removeMethod.invoke(sw, Java.to([], 'java.lang.Object[]'));
	var addMethod = cls.getDeclaredMethod('addWindows', Java.to([Vector.class], 'java.lang.Class[]'));
	addMethod.setAccessible(true);
	addMethod.invoke(sw, Java.to([idVector], 'java.lang.Object[]'));
	var listField = cls.getDeclaredField('wList');
	listField.setAccessible(true);
	var mapField = cls.getDeclaredField('vListMap');
	mapField.setAccessible(true);
	var wList = listField.get(sw);
	var vListMap = mapField.get(sw);
	if (wList != null && vListMap != null) {
		for (var k = 0; k < vListMap.size(); k++) {
			if (idVector.contains(vListMap.get(k))) wList.select(k);
			else wList.deselect(k);
		}
	}
}

// 4. Timer: size of the windows kept, same zoom and position in all the windows
//    stateArray[i]: zoom and center of the view of window i, as last seen or set here: a window whose state
//    differs was changed by the user (zoom, scroll, hand tool)
var stateArray = [];

function getState(ic) {
	// Zoom and center of the view (image coordinates) of canvas ic
	var r = ic.getSrcRect();
	return [ic.getMagnification(), r.x + r.width / 2, r.y + r.height / 2];
}

function isChanged(ic, state) {
	// true if the zoom or the center of the view of canvas ic is not state
	var now = getState(ic);
	return Math.abs(now[0] - state[0]) > 1e-6 || Math.abs(now[1] - state[1]) >= 1 || Math.abs(now[2] - state[2]) >= 1;
}

function center(ic, mag, cx, cy) {
	// View of canvas ic centered on (cx, cy)
	var w = Math.round(ic.getWidth() / mag);
	var h = Math.round(ic.getHeight() / mag);
	ic.setSourceRect(new Rectangle(Math.round(cx - w / 2), Math.round(cy - h / 2), w, h));
}

function applyState(win, state) {
	// Zoom and view center of state, canvas adapted to the window (as when the user resizes a window)
	var ic = win.getCanvas();
	ic.setMagnification(state[0]);
	center(ic, state[0], state[1], state[2]);
	win.validate();
	win.doLayout();
	center(ic, state[0], state[1], state[2]);
	ic.repaint();
}

function tick() {
	// The macro is no longer running (stopped or aborted): the timer stops
	if (Interpreter.getInstance() == null) {
		var timer = IJ.getProperty('ZoneAnalyzer.windowTimer');
		if (timer != null) timer.stop();
		IJ.setProperty('ZoneAnalyzer.windowTimer', null);
		return;
	}
	var sourceInt = -1;
	for (var i = 0; i < winArray.length; i++) {
		var win = winArray[i];
		if (!win.isShowing()) continue;
		var ic = win.getCanvas();
		// The window was enlarged, reduced or moved (zoom, mouse): back to its size and location,
		// the zoom is kept and the view is centered on the cursor (or on the center of the view)
		if (!win.getBounds().equals(boundsArray[i])) {
			var p = ic.getCursorLoc();
			var state = getState(ic);
			if (p.x >= 0 && p.y >= 0 && p.x < ic.getImage().getWidth() && p.y < ic.getImage().getHeight()) {
				state[1] = p.x;
				state[2] = p.y;
			}
			win.setBounds(boundsArray[i]);
			applyState(win, state);
		}
		if (sourceInt < 0 && isChanged(ic, stateArray[i])) sourceInt = i;
	}
	if (sourceInt < 0) return;
	// The zoom or the position of a window changed: same zoom and position in the other windows
	stateArray[sourceInt] = getState(winArray[sourceInt].getCanvas());
	if (syncInt == 0) return;
	for (var j = 0; j < winArray.length; j++) {
		if (j == sourceInt || !winArray[j].isShowing()) continue;
		applyState(winArray[j], stateArray[sourceInt]);
		stateArray[j] = getState(winArray[j].getCanvas());
	}
}

if (keepInt == 1 && winArray.length > 0) {
	for (var n = 0; n < winArray.length; n++) {
		if (syncInt == 1 && n > 0) applyState(winArray[n], stateArray[0]);
		stateArray[n] = getState(winArray[n].getCanvas());
	}
	var timer = new Timer(100, function(e) { tick(); });
	timer.start();
	IJ.setProperty('ZoneAnalyzer.windowTimer', timer);
}
