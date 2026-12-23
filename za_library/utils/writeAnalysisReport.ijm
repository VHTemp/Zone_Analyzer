/**
 * @name        writeAnalysisReport
 * @location    Fiji/macros/za_library/utils/
 * @description Write the analysis report of a project: analysis_report.md (Markdown) in the project folder (parent folder of
 *              the images). Each segmentation, analysis or correction of the ZOI adds one entry (one entry per run, not
 *              per image) with the date, the versions of Zone Analyzer, ImageJ and the plugins used, the folder and the
 *              number of images, the parameters and the settings used, and the result of the run. The log helps to
 *              write the Materials and Methods and to reproduce an analysis.
 *              An entry is written in several steps (actions):
 *                start   -> title of the entry, versions, folder and number of images, parameters
 *                setting -> a settings file (.csv) of the run, written as a Markdown table
 *                file    -> name, size and date of a file used by the run (e.g. the classifier of a Weka model)
 *                end     -> result of the run: status, images processed, end, duration, other results
 *              An entry without "Result" section was stopped outside Zone Analyzer (Abort Macro, Esc, Fiji closed or
 *              crashed): no code can run in this case. "Stop Macro" in the dialogs of Zone Analyzer writes the result.
 *
 * @usage       runMacro(utilsDir + "writeAnalysisReport.ijm", "start||" + parentDir + "||" + titleStr + "||" + toolKeysStr + "||" +
 *                       imgDir + "||" + totalInt + "||" + paramStr);
 *              runMacro(utilsDir + "writeAnalysisReport.ijm", "setting||" + parentDir + "||" + titleStr + "||" + tablePath + "||" +
 *                       keyColumnStr + "||" + keepValuesStr);
 *              runMacro(utilsDir + "writeAnalysisReport.ijm", "file||" + parentDir + "||" + labelStr + "||" + filePath);
 *              runMacro(utilsDir + "writeAnalysisReport.ijm", "end||" + parentDir + "||" + statusStr + "||" + countLabelStr + "||" +
 *                       doneInt + "||" + totalInt + "||" + durationSecInt + "||" + resultStr);
 *
 * @param action         start, setting, file or end
 * @param parentDir      project folder (parent folder of the image folder)
 * @param ...            other arguments, according to the action:
 *                         start:   titleStr (title of the entry), toolKeysStr (tools used, separated by ",": imagej,
 *                                  morpholibj, weka, stardist: versions of their plugins), imgDir, totalInt (number of
 *                                  images to process), then the parameters as "name||value" pairs (no empty value: "-")
 *                         setting: titleStr, tablePath (.csv file), keyColumnStr (column naming the rows, e.g.
 *                                  "channel": one column of the Markdown table per row of the file; "-": the rows of
 *                                  the file are kept as rows), keepValuesStr (values of the key column to keep,
 *                                  separated by ","; "-": all rows)
 *                         file:    labelStr (e.g. "Classifier"), filePath
 *                         end:     statusStr (completed, stopped = Stop Macro, aborted = [aborted], ended = end of a
 *                                  session of correction, or "error:<message>" = stopped by Zone Analyzer),
 *                                  countLabelStr (e.g. "Images segmented"), doneInt, totalInt, durationSecInt, then
 *                                  other results as "name||value" pairs (e.g. images skipped)
 *
 * @return      nothing
 *
 * @output      parentDir/analysis_report.md
 */

// Plan
// 1. Initialization
// 2. Main code
// 3. Functions
//    3.1 Entry: start, settings, file, end
//    3.2 Settings files (.csv) as Markdown tables
//    3.3 Versions and tools

var macroNameStr = "writeAnalysisReport"; // name of the macro: shows in the Debug window where the code stopped

macro "writeAnalysisReport" {
	//===========================================================//
	// 1. Initialization
	requires("1.54p");
	setOption("ExpandableArrays", true);
	print("call: writeAnalysisReport");

	argArray = split(getArgument(), "(\\|\\|)");
	if (argArray.length < 3) exit("writeAnalysisReport: at least 3 arguments expected (action||parentDir||...)");
	actionStr = toLowerCase(argArray[0]);
	parentDir = argArray[1];
	if (!endsWith(parentDir, "/") && !endsWith(parentDir, "\\")) parentDir = parentDir + "/";
	reportPath = parentDir + "analysis_report.md";

	//===========================================================//
	// 2. Main code
	if (!File.exists(reportPath)) {
		headerTextStr = getReportHeaderText(parentDir);
		File.saveString(headerTextStr, reportPath);
	}

	textStr = "";
	if (actionStr == "start") textStr = getStartText(argArray, parentDir);
	else if (actionStr == "setting") textStr = getSettingText(argArray, parentDir);
	else if (actionStr == "file") textStr = getFileText(argArray);
	else if (actionStr == "end") textStr = getEndText(argArray);
	else exit("writeAnalysisReport: unknown action " + actionStr + " (start, setting, file or end)");

	// File.append adds the end of line
	if (endsWith(textStr, "\n")) textStr = substring(textStr, 0, lengthOf(textStr) - 1);
	File.append(textStr, reportPath);
	print("Analysis report updated (" + actionStr + "): " + reportPath);

	//===========================================================//
	// 3. Functions

	//------------------------------------------------------------
	// 3.1 Entry: start, settings, file, end

	function getReportHeaderText(parentDir) {
		// Text at the top of a new analysis_report.md: title, introduction (how to read the file; no hyperlink: the text must
		// stay readable in a simple text editor) and channels of the project (general_setting.csv, defined at the first
		// use of Zone Analyzer)
		textStr = "# Zone Analyzer - Analysis report\n" +
				  "\n" +
				  "This report is created and updated automatically each time Zone Analyzer is used in this project.\n" +
				  "It helps you keep track of all your analyses (images, settings and results), for example to write the\n" +
				  "Materials and Methods.\n" +
				  "\n" +
				  "The report is written in Markdown: it can be read with any text editor (e.g. Notepad). For a nicer layout,\n" +
				  "you can open it with free tools, for example:\n" +
				  "\n" +
				  "- MarkView (https://markview.io): very simple desktop app to open Markdown files.\n" +
				  "- MDHero (https://mdhero.app) and Zettlr (https://www.zettlr.com): two more elaborate desktop apps to write,\n" +
				  "  edit and open Markdown files.\n" +
				  "- BentoPDF (https://www.bentopdf.com): web application to work with PDF files; it can also create a PDF from\n" +
				  "  a Markdown file.\n" +
				  "\n" +
				  "## Channels of the project\n\n";
		settingPath = parentDir + "za_setting/general_setting.csv";
		nameArray = getCsvColumn(settingPath, "nameChannel");
		if (nameArray.length == 0) {
			textStr = textStr + "Not defined yet (`za_setting/general_setting.csv` not found).\n";
			return textStr;
		}
		if (nameArray[0] == "RGB") {
			textStr = textStr + "RGB images: the markers are given in each segmentation.\n";
			return textStr;
		}
		colorArray = getCsvColumn(settingPath, "colorChannel");
		textStr = textStr + "Defined at the first use of Zone Analyzer (`za_setting/general_setting.csv`).\n\n" +
				  "| Channel | Name | Color |\n|---|---|---|\n";
		for (c = 0; c < nameArray.length; c++) {
			colorStr = "-";
			if (c < colorArray.length) colorStr = colorArray[c];
			nameStr = escapeCell(nameArray[c]);
			colorStr = escapeCell(colorStr);
			textStr = textStr + "| " + (c + 1) + " | " + nameStr + " | " + colorStr + " |\n";
		}
		return textStr;
	}

	function getImageTypeText(parentDir) {
		// Type of the images of the project (general_setting.csv): RGB, or grayscale with the number of channels
		nameArray = getCsvColumn(parentDir + "za_setting/general_setting.csv", "nameChannel");
		if (nameArray.length == 0) return "unknown (za_setting/general_setting.csv not found)";
		if (nameArray[0] == "RGB") return "RGB";
		typeStr = "grayscale, " + nameArray.length + " channel(s): " + String.join(nameArray, ", ");
		return typeStr;
	}

	function getStartText(argArray, parentDir) {
		// Title of the entry, versions, folder and number of images, then the parameters (name||value pairs)
		if (argArray.length < 6) exit("writeAnalysisReport start: 6 arguments expected (start||parentDir||title||tools||imgDir||totalInt||params)");
		titleStr = argArray[2];
		toolKeysStr = toLowerCase(argArray[3]);
		imgDir = replace(argArray[4], "\\\\", "/");
		totalStr = argArray[5];

		// Start of the run: when the script was launched from the menu (setupEnvironment), or the end of the previous entry
		dateStr = call("java.lang.System.getProperty", "za.runStartDate", "");
		if (lengthOf(dateStr) != 19) dateStr = getDateTimeStr();
		versionStr = getZoneAnalyzerVersion();
		systemStr = "Java " + getInfo("java.version") + ", " + getInfo("os.name") + " " + getInfo("os.version");
		pluginStr = getPluginVersions(toolKeysStr);
		imageTypeStr = getImageTypeText(parentDir);

		textStr = "\n---\n\n" +
				  "## " + substring(dateStr, 0, 16) + " - " + titleStr + "\n\n" +
				  "- **Started:** " + dateStr + "\n" +
				  "- **Zone Analyzer:** " + versionStr + "\n" +
				  "- **ImageJ:** " + getVersion() + " (" + systemStr + ")\n";
		if (pluginStr != "") textStr = textStr + "- **Plugins:** " + pluginStr + "\n";
		textStr = textStr + "- **Image folder:** `" + imgDir + "`\n" +
				  "- **Type of images:** " + imageTypeStr + "\n" +
				  "- **Images to process:** " + totalStr + "\n";

		// Parameters of the run
		if (argArray.length > 7) {
			textStr = textStr + "\n### Parameters\n\n";
			for (a = 6; a + 1 < argArray.length; a = a + 2) {
				textStr = textStr + "- **" + argArray[a] + ":** " + argArray[a + 1] + "\n";
			}
		}
		return textStr;
	}

	function getSettingText(argArray, parentDir) {
		// A settings file (.csv) written as a Markdown table, with its path relative to the project folder
		if (argArray.length < 4) exit("writeAnalysisReport setting: 4 arguments expected (setting||parentDir||title||tablePath||keyColumn||keepValues)");
		titleStr = argArray[2];
		tablePath = argArray[3];
		keyColumnStr = "-";
		if (argArray.length > 4) keyColumnStr = argArray[4];
		keepValuesStr = "-";
		if (argArray.length > 5) keepValuesStr = argArray[5];

		// Path of the file relative to the project folder
		shownPath = replace(tablePath, "\\\\", "/");
		projectPath = replace(parentDir, "\\\\", "/");
		if (startsWith(shownPath, projectPath)) shownPath = substring(shownPath, lengthOf(projectPath));

		textStr = "\n### " + titleStr + "\n\n";
		if (!File.exists(tablePath)) {
			textStr = textStr + "File not found: `" + shownPath + "`\n";
			return textStr;
		}
		tableTextStr = getMarkdownTable(tablePath, keyColumnStr, keepValuesStr);
		textStr = textStr + "File: `" + shownPath + "`\n\n" + tableTextStr;
		return textStr;
	}

	function getFileText(argArray) {
		// Name, size and date of a file used by the run (e.g. the classifier of a Weka model)
		if (argArray.length < 4) exit("writeAnalysisReport file: 4 arguments expected (file||parentDir||label||filePath)");
		labelStr = argArray[2];
		filePath = argArray[3];
		if (!File.exists(filePath)) {
			textStr = "- **" + labelStr + ":** file not found (`" + replace(filePath, "\\\\", "/") + "`)\n";
			return textStr;
		}
		sizeStr = d2s(File.length(filePath) / 1024, 1) + " KB";
		textStr = "- **" + labelStr + ":** `" + File.getName(filePath) + "` (" + sizeStr + ", modified " + File.dateLastModified(filePath) + ")\n";
		return textStr;
	}

	function getEndText(argArray) {
		// Result of the run: status, number of images processed, end, duration, other results (name||value pairs)
		if (argArray.length < 7) exit("writeAnalysisReport end: 7 arguments expected (end||parentDir||status||countLabel||done||total||duration||results)");
		statusStr = getStatusText(argArray[2]);
		countLabelStr = argArray[3];
		doneStr = argArray[4];
		totalStr = argArray[5];
		durationSecInt = parseInt(argArray[6]);
		durationStr = getDurationText(durationSecInt);

		// The next entry of the same run (e.g. another segmenter of ZOI segmentation) starts now
		endDateStr = getDateTimeStr();
		call("java.lang.System.setProperty", "za.runStartTime", d2s(getTime(), 0));
		call("java.lang.System.setProperty", "za.runStartDate", endDateStr);

		textStr = "\n### Result\n\n" +
				  "- **Status:** " + statusStr + "\n" +
				  "- **" + countLabelStr + ":** " + doneStr + " / " + totalStr + "\n" +
				  "- **Ended:** " + endDateStr + " (duration: " + durationStr + ")\n";
		for (a = 7; a + 1 < argArray.length; a = a + 2) {
			textStr = textStr + "- **" + argArray[a] + ":** " + argArray[a + 1] + "\n";
		}
		return textStr;
	}

	function getStatusText(statusKeyStr) {
		// Text of the status of a run
		if (startsWith(statusKeyStr, "error:")) {
			messageStr = substring(statusKeyStr, 6);
			messageStr = replace(messageStr, "\n", " ");
			return "Stopped by Zone Analyzer: " + messageStr;
		}
		statusKeyStr = toLowerCase(statusKeyStr);
		if (statusKeyStr == "completed") return "Completed";
		if (statusKeyStr == "stopped") return "Stopped by the user (Stop Macro)";
		if (statusKeyStr == "aborted") return "Aborted: a called macro ended with an error, or a dialog was cancelled";
		if (statusKeyStr == "ended") return "Session ended by the user";
		return statusKeyStr;
	}

	function getDurationText(durationSecInt) {
		// Duration in h, min and s
		if (isNaN(durationSecInt) || durationSecInt < 0) return "unknown";
		hourInt = floor(durationSecInt / 3600);
		minuteInt = floor((durationSecInt - hourInt * 3600) / 60);
		secondInt = durationSecInt - hourInt * 3600 - minuteInt * 60;
		if (hourInt > 0) return "" + hourInt + " h " + IJ.pad(minuteInt, 2) + " min";
		if (minuteInt > 0) return "" + minuteInt + " min " + IJ.pad(secondInt, 2) + " s";
		return "" + secondInt + " s";
	}

	function getDateTimeStr() {
		// Current date and time: yyyy-mm-dd hh:mm:ss
		getDateAndTime(yearInt, monthInt, dayOfWeekInt, dayOfMonthInt, hourInt, minuteInt, secondInt, msecInt);
		dateStr = "" + yearInt + "-" + IJ.pad(monthInt + 1, 2) + "-" + IJ.pad(dayOfMonthInt, 2) + " " +
				  IJ.pad(hourInt, 2) + ":" + IJ.pad(minuteInt, 2) + ":" + IJ.pad(secondInt, 2);
		return dateStr;
	}

	//------------------------------------------------------------
	// 3.2 Settings files (.csv) as Markdown tables

	function getMarkdownTable(tablePath, keyColumnStr, keepValuesStr) {
		// Markdown table of a .csv file. The file is read as text: the values are written exactly as saved
		// (Table.getString would round the numbers to 3 decimals).
		// With a key column (e.g. "channel"): one row per setting, one column per channel/marker kept.
		// Without key column: the rows of the file (one row only: one row per setting, column "Value").
		fileStr = File.openAsString(tablePath);
		fileStr = replace(fileStr, "\r", "");
		lineArray = split(fileStr, "\n");
		lineArray = Array.deleteValue(lineArray, "");
		if (lineArray.length < 2) return "(empty table)\n";

		headerLineStr = lineArray[0];
		headerArray = splitCsvLine(headerLineStr);
		keepArray = newArray();
		if (keepValuesStr != "-" && keepValuesStr != "") keepArray = split(keepValuesStr, ",");

		// Column of the key, and columns to write (the column of the row numbers has no name)
		keyIndexInt = -1;
		columnArray = newArray();
		for (c = 0; c < headerArray.length; c++) {
			headerStr = String.trim(headerArray[c]);
			if (headerStr == "") continue;
			if (isHiddenColumn(headerStr)) continue;
			if (keyColumnStr != "-" && headerStr == keyColumnStr) keyIndexInt = c;
			else columnArray[columnArray.length] = c;
		}

		// Rows to write: all the rows, or the rows whose key is one of the values kept
		rowArray = newArray();
		for (r = 1; r < lineArray.length; r++) {
			rowLineStr = lineArray[r];
			valueArray = splitCsvLine(rowLineStr);
			if (keyIndexInt >= 0 && keepArray.length > 0) {
				keyValueStr = getCell(valueArray, keyIndexInt);
				keyValueStr = String.trim(keyValueStr);
				if (!isInArray(keyValueStr, keepArray)) continue;
			}
			rowArray[rowArray.length] = rowLineStr;
		}
		if (rowArray.length == 0) {
			textStr = "(no row for: " + replace(keepValuesStr, ",", ", ") + ")\n";
			return textStr;
		}

		textStr = "";
		if (keyIndexInt >= 0 || rowArray.length == 1) {
			// One row per setting, one column per row of the file
			headStr = "| Setting |";
			lineStr = "|---|";
			for (r = 0; r < rowArray.length; r++) {
				valueArray = splitCsvLine(rowArray[r]);
				if (keyIndexInt >= 0) cellStr = getCell(valueArray, keyIndexInt);
				else cellStr = "Value";
				headStr = headStr + " " + escapeCell(cellStr) + " |";
				lineStr = lineStr + "---|";
			}
			textStr = headStr + "\n" + lineStr + "\n";
			for (k = 0; k < columnArray.length; k++) {
				columnNameStr = String.trim(headerArray[columnArray[k]]);
				labelStr = getSettingLabel(columnNameStr);
				rowStr = "| " + escapeCell(labelStr) + " |";
				for (r = 0; r < rowArray.length; r++) {
					valueArray = splitCsvLine(rowArray[r]);
					cellStr = getCell(valueArray, columnArray[k]);
					cellStr = getShownValue(columnNameStr, cellStr);
					rowStr = rowStr + " " + escapeCell(cellStr) + " |";
				}
				textStr = textStr + rowStr + "\n";
			}
		} else {
			// Rows of the file kept as rows
			headStr = "|";
			lineStr = "|";
			for (k = 0; k < columnArray.length; k++) {
				columnNameStr = String.trim(headerArray[columnArray[k]]);
				labelStr = getSettingLabel(columnNameStr);
				headStr = headStr + " " + escapeCell(labelStr) + " |";
				lineStr = lineStr + "---|";
			}
			textStr = headStr + "\n" + lineStr + "\n";
			for (r = 0; r < rowArray.length; r++) {
				valueArray = splitCsvLine(rowArray[r]);
				rowStr = "|";
				for (k = 0; k < columnArray.length; k++) {
					columnNameStr = String.trim(headerArray[columnArray[k]]);
					cellStr = getCell(valueArray, columnArray[k]);
					cellStr = getShownValue(columnNameStr, cellStr);
					rowStr = rowStr + " " + escapeCell(cellStr) + " |";
				}
				textStr = textStr + rowStr + "\n";
			}
		}
		return textStr;
	}

	function getCsvColumn(tablePath, columnNameStr) {
		// Non-empty values of a column of a .csv file (empty array if the file or the column does not exist)
		valueArray = newArray();
		if (!File.exists(tablePath)) return valueArray;
		fileStr = File.openAsString(tablePath);
		fileStr = replace(fileStr, "\r", "");
		lineArray = split(fileStr, "\n");
		lineArray = Array.deleteValue(lineArray, "");
		if (lineArray.length < 2) return valueArray;
		headerLineStr = lineArray[0];
		headerArray = splitCsvLine(headerLineStr);
		columnIndexInt = -1;
		for (c = 0; c < headerArray.length; c++) {
			if (String.trim(headerArray[c]) == columnNameStr) columnIndexInt = c;
		}
		if (columnIndexInt < 0) return valueArray;
		for (r = 1; r < lineArray.length; r++) {
			rowLineStr = lineArray[r];
			rowArray = splitCsvLine(rowLineStr);
			cellStr = getCell(rowArray, columnIndexInt);
			cellStr = String.trim(cellStr);
			if (cellStr != "") valueArray[valueArray.length] = cellStr;
		}
		return valueArray;
	}

	function isHiddenColumn(columnNameStr) {
		// Columns not written in the log: date of the settings, last custom StarDist thresholds (only proposed again in the
		// dialog: the thresholds used are probThresh and nmsThresh)
		if (columnNameStr == "date") return 1;
		if (columnNameStr == "customProbThresh" || columnNameStr == "customNmsThresh") return 1;
		return 0;
	}

	function getShownValue(columnNameStr, valueStr) {
		// Value written in the log: yes / no for the columns saved as 1 / 0
		isYesNo = 0;
		if (columnNameStr == "needConversion" || columnNameStr == "darkBackground" || columnNameStr == "edgesExclusion") isYesNo = 1;
		if (columnNameStr == "holesInclusion" || columnNameStr == "colorBalance" || columnNameStr == "normalizeInput") isYesNo = 1;
		if (columnNameStr == "useForTraining") isYesNo = 1;
		if (!isYesNo) return valueStr;
		valueNum = parseFloat(valueStr);
		if (valueNum == 1) return "yes";
		if (valueNum == 0) return "no";
		return valueStr;
	}

	function getSettingLabel(columnNameStr) {
		// Readable name of a column of a settings file (the name of the column if it is not known)
		// General settings, Weka model
		if (columnNameStr == "nameChannel" || columnNameStr == "nameChannels") return "channel";
		if (columnNameStr == "colorChannel") return "color";
		if (columnNameStr == "positionChannel") return "position in the image (0 = first channel)";
		if (columnNameStr == "useForTraining") return "used for the training";
		if (columnNameStr == "convertToRGB") return "channels given to Weka";
		if (columnNameStr == "classList") return "classes";
		if (columnNameStr == "imageType") return "type of image";
		if (columnNameStr == "channels") return "channels merged";
		if (columnNameStr == "channelMin") return "display range of the channels: minimum";
		if (columnNameStr == "channelMax") return "display range of the channels: maximum";
		// Color correction, brightness, subtract background and blur
		if (columnNameStr == "needConversion") return "RGB image converted to 8-bit";
		if (columnNameStr == "colorBalance") return "color correction (white balance on the background)";
		if (columnNameStr == "colorBalanceSigma") return "color correction: blur to detect the background, sigma (pixels)";
		if (columnNameStr == "colorBalanceMethod") return "color correction: threshold method to detect the background";
		if (columnNameStr == "colorBalanceShrink") return "color correction: background shrunk by (pixels)";
		if (columnNameStr == "minBrightness") return "brightness: minimum";
		if (columnNameStr == "maxBrightness") return "brightness: maximum";
		if (columnNameStr == "subtBackgroundSigma") return "subtract background: rolling ball radius (pixels, 0 = none)";
		if (columnNameStr == "subtBackgroundOptStr") return "subtract background: options";
		if (columnNameStr == "blurSigma") return "Gaussian blur: sigma (pixels, 0 = none)";
		// Threshold and analyze particles
		if (columnNameStr == "thresholdMethod") return "threshold: method";
		if (columnNameStr == "minThreshold") return "threshold: minimum";
		if (columnNameStr == "maxThreshold") return "threshold: maximum";
		if (columnNameStr == "darkBackground") return "threshold: dark background";
		if (columnNameStr == "colorSpace") return "color threshold: color space";
		if (columnNameStr == "topPanel") return "color threshold: 1st component (filter|min|max)";
		if (columnNameStr == "middlePanel") return "color threshold: 2nd component (filter|min|max)";
		if (columnNameStr == "bottomPanel") return "color threshold: 3rd component (filter|min|max)";
		if (columnNameStr == "watershedFillHole") return "watershed / fill holes";
		if (columnNameStr == "minSize") return "minimum size (calibrated unit^2)";
		if (columnNameStr == "maxSize") return "maximum size (calibrated unit^2)";
		if (columnNameStr == "minCircularity") return "minimum circularity";
		if (columnNameStr == "maxCircularity") return "maximum circularity";
		if (columnNameStr == "edgesExclusion") return "particles on the edges excluded";
		if (columnNameStr == "holesInclusion") return "holes included";
		// StarDist
		if (columnNameStr == "soiName") return "name of the SOI";
		if (columnNameStr == "source") return "defined by";
		if (columnNameStr == "model") return "StarDist model";
		if (columnNameStr == "modelFile") return "model file";
		if (columnNameStr == "modelFileSize") return "model file: size";
		if (columnNameStr == "modelFileDate") return "model file: date";
		if (columnNameStr == "normalizeInput") return "image normalized";
		if (columnNameStr == "percentileLow") return "normalization: low percentile";
		if (columnNameStr == "percentileHigh") return "normalization: high percentile";
		if (columnNameStr == "thresholdMode") return "thresholds (optimized for the model or custom)";
		if (columnNameStr == "probThresh") return "probability threshold";
		if (columnNameStr == "nmsThresh") return "overlap threshold (NMS)";
		if (columnNameStr == "nTiles") return "number of tiles (0 = automatic)";
		if (columnNameStr == "excludeBoundary") return "objects excluded near the border (pixels)";
		// Colocalization
		if (columnNameStr == "referenceChannel") return "channel of reference";
		if (columnNameStr == "overlapFactor") return "overlapping factor (%)";
		return columnNameStr;
	}

	function splitCsvLine(lineStr) {
		// Values of a line of a .csv file saved by ImageJ (a value containing "," is between quotes)
		valueArray = newArray();
		valueStr = "";
		isInQuotes = 0;
		for (i = 0; i < lengthOf(lineStr); i++) {
			charStr = substring(lineStr, i, i + 1);
			if (charStr == "\"") {
				isInQuotes = !isInQuotes;
			} else if (charStr == "," && !isInQuotes) {
				valueArray[valueArray.length] = valueStr;
				valueStr = "";
			} else {
				valueStr = valueStr + charStr;
			}
		}
		valueArray[valueArray.length] = valueStr;
		return valueArray;
	}

	function getCell(valueArray, indexInt) {
		// Value of a column of a row ("" if the row is shorter)
		if (indexInt >= valueArray.length) return "";
		cellStr = "" + valueArray[indexInt];
		return cellStr;
	}

	function escapeCell(cellStr) {
		// Value written in a cell of a Markdown table: "|" would end the cell
		cellStr = String.trim(cellStr);
		cellStr = replace(cellStr, "|", "\\|");
		return cellStr;
	}

	function isInArray(valueStr, inputArray) {
		// Return 1 if valueStr is an element of inputArray (case does not matter)
		for (i = 0; i < inputArray.length; i++) {
			if (String.trim("" + inputArray[i]) == valueStr) return 1;
		}
		return 0;
	}

	//------------------------------------------------------------
	// 3.3 Versions and tools

	function getZoneAnalyzerVersion() {
		// First line of za_library/version.txt
		versionPath = getDirectory("macros") + "za_library/version.txt";
		versionStr = "unknown";
		if (File.exists(versionPath)) {
			versionLineArray = split(File.openAsString(versionPath), "\n");
			if (versionLineArray.length > 0) versionStr = String.trim(versionLineArray[0]);
		}
		return versionStr;
	}

	function getPluginVersions(toolKeysStr) {
		// Versions of the plugins of the tools used, read in the names of their .jar files (Fiji.app/plugins/ and
		// Fiji.app/jars/), e.g. StarDist_-0.3.0-scijava. "" if no plugin is used.
		prefixArray = newArray();
		if (indexOf(toolKeysStr, "morpholibj") >= 0) prefixArray[prefixArray.length] = "morpholibj";
		if (indexOf(toolKeysStr, "weka") >= 0) {
			prefixArray[prefixArray.length] = "trainable_segmentation";
			prefixArray[prefixArray.length] = "weka-dev";
		}
		if (indexOf(toolKeysStr, "stardist") >= 0) {
			prefixArray[prefixArray.length] = "stardist";
			prefixArray[prefixArray.length] = "csbdeep";
			prefixArray[prefixArray.length] = "libtensorflow";
		}
		if (prefixArray.length == 0) return "";

		jarArray = newArray();
		dirArray = newArray(getDirectory("imagej") + "plugins/", getDirectory("imagej") + "jars/");
		for (d = 0; d < dirArray.length; d++) {
			if (!File.isDirectory(dirArray[d])) continue;
			fileArray = getFileList(dirArray[d]);
			for (f = 0; f < fileArray.length; f++) {
				nameStr = toLowerCase(fileArray[f]);
				if (!endsWith(nameStr, ".jar")) continue;
				for (p = 0; p < prefixArray.length; p++) {
					if (startsWith(nameStr, prefixArray[p])) jarArray[jarArray.length] = replace(fileArray[f], "\\.jar$", "");
				}
			}
		}
		if (jarArray.length == 0) return "not found in Fiji.app/plugins/ and Fiji.app/jars/ (versions unknown)";
		jarStr = String.join(jarArray, ", ");
		return jarStr;
	}
}
