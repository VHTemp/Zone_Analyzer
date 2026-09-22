markerName = "DAPI";


selectImage(markerName);
duplicateIf(markerName, markerName+"_Initial");
nextStep = "brightness";

// Enhance contrast
/////////////////////
close(markerName+"_BrightnessStep");
selectImage(markerName+"_Initial");
run("Duplicate...", "title="markerName+"_BrightnessStep");
setLocation_img;

run("Brightness/Contrast...");
selectWindow("B&C");
setLocation(0.67*screenWidth(), 0.60*screenHeight());

Dialog.create("Brightness step");
Dialog.addMessage("Brightness: open it in Image>Adjust>Brightness/Contrast...");
Dialog.addMessage("Choose the min and max of brightness");
Dialog.addMessage("Note: do not click on Apply");
Dialog.show();
close();
getMinAndMax(minBrightness[channel], maxBrightness[channel]);
setMinAndMax(minBrightness[channel], maxBrightness[channel]);
nextStep = "brb";
/////////////////////

// Blur or Remove background from the image
/////////////////////
close(markerName+"_BRBStep");
selectImage(markerName+"_BrightnessStep");
run("Duplicate...", "title="markerName+"_BRBStep");

Dialog.create("BRB step");
Dialog.addMessage("Blur and/or remove blackground");
Dialog.addMessage("Try to blur or substract the background and note sigme you used");
Dialog.addMessage("Subtract background: open it in Process>Subtract background");
Dialog.addNumber("Subtract background: ", subtBackgroundArray[channel]);
Dialog.addMessage("");
Dialog.addMessage("Gaussian blur: open it in Process>Filters>Gaussian");
Dialog.addNumber("Sigma (blur): ", blurSigmaArray[channel]);
Dialog.addMessage("Note: substract background performed before blurring");
Dialog.addMessage("");
Dialog.addRadioButtonGroup("What do you want to do?", newArray("Go to next step: set up thresholding", "Go to previous step: set up brightness", "Reset"), 3, 1, "Go to next step: set up thresholding");
Dialog.show();

subtBackgroundArray[channel] = Dialog.getNumber();
blurSigmaArray[channel] = Dialog.getNumber();
choice = Dialog.getChoice();

if (choice == "Go to next step: set up thresholding") {
	print("Go to the next step");
	nextStep = "threshold";
} else if (choice ==  "Go to previous step: set up brightness") {
	print("Go to the previous step");
	nextStep = "brightness";
} else {
	print("Reset image");
}

/////////////////////

// Define Thresholding
/////////////////////
performThresholding=true;
while (performThresholding) {
	close(markerName+"_ThresholdStep");
	selectImage(markerName+"_BRBStep");
	run("Duplicate...", "title="markerName+"_ThresholdStep");

	Dialog.create("Threshold step");
	Dialog.addMessage("Threshold: open it in Image>Adjust>Threshold...");
	Dialog.addMessage("In Threshold window: define min and max");
	Dialog.addMessage("Note: do not click on Apply");
	Dialog.addMessage("");
	Dialog.addChoice("For mask creation, do you want to fill hole and perform watersheld", newArray("None", "Watersheld", "Fill hole", "Watersheld and then fill hole", "Fill hole and then watersheld"));
	Dialog.addMessage("");
	Dialog.addRadioButtonGroup("What do you want to do?", newArray("Try segmentation", "Go to previous step: set up Blur and Remove Background");
	Dialog.show();
	watersheldFillHoleArray[channel] = Dialog.getChoice();
	choice = Dialog.getChoice();
	
	if (choice=="Try segmentation") {
		selectImage(markerName+"_ThresholdStep");
		run("Duplicate...", "title=Mask");
		
		setLocation_Threshold();
		setThreshold(minThreshold, maxThreshold);
		setOption("BlackBackground", true);
		setAutoThreshold("Default dark no-reset");
		run("Convert to Mask");
		
		if (watersheldFillHoleArray[channel]=="Watersheld"){
			run("Watershed");	
		} else if(watersheldFillHoleArray[channel]=="Fill hole") {
			run("Fill Holes");
		} else if (watersheldFillHoleArray[channel]=="Watersheld and then fill hole") {
			run("Watershed");
			run("Fill Holes");		
		} else if (watersheldFillHoleArray[channel]=="Fill hole and then watersheld") {
			run("Fill Holes");
			run("Watershed");		
		}
		
		run("Analyze Particles...", "  show=Overlay exclude add");
		selectImage(markerName+"_ThresholdStep");
		roiManager("Show All without labels");
		
		Dialog.create("Check Thresholding");
		Dialog.addMessage("Check the thresholding on the image " + markerName+"_ThresholdStep");
		Dialog.addMessage("Please note that particle may be more precisely defined with the next step");
		Dialog.addMessage("");
		Dialog.addRadioButtonGroup("What do you want to do?", newArray("Go to next step: set up Analyse Particle", "Go to previous step: set up Blur and Remove Background", "Reset"), 3, 1, "Go to next step: set up Analyse Particle");
		Dialog.show();
		
		choice = Dialog.getChoice();
		
		if (choice == "Go to next step: set up Analyse Particle") {
			print("Go to the next step");
			nextStep = "analyseParticle";
		} else if (choice ==  "Go to previous step: set up brightness") {
			print("Go to the previous step");
			nextStep = "brb";
		} else {
			print("Reset image");
		}
	
	} else if (choice ==  "Go to previous step: set up brightness") {
		print("Go to the previous step");
		nextStep = "brb";
		break;
	}

/////////////////////

// Define parameter for analyse particle
/////////////////////
close(markerName+"_AnalyseParticleStep");
selectImage(markerName+"_ThresholdStep");
run("Duplicate...", "title="markerName+"_AnalyseParticleStep");

Dialog.createNonBlocking("Analyse particle step");
Dialog.addString("Minimal Size (µm^2): ", minSize[marker]);
Dialog.addString("Maximal Size (µm^2): ", maxSize[marker]);
Dialog.addString("Minimal Circulariy: ", minCircularity[marker]);
Dialog.addString("Maximal Circulariy: ", maxCircularity[marker]);
Dialog.addChoice("Exclude on edges during Analyze Particles", yesno, edgesExclusion[marker]);
Dialog.addChoice("Include holes during Analyze Particles", yesno, holesInclusion[marker]);
Dialog.show();

minSize[marker] = Dialog.getString();
maxSize[marker] = Dialog.getString();
minCircularity[marker] = Dialog.getString();
maxCircularity[marker] = Dialog.getString();
if (Dialog.getChoice() == "yes") watershed[marker] = true;
if (Dialog.getChoice() == "no") edgesExclusion[marker] = false;
if (Dialog.getChoice() == "no") holesInclusion[marker] = false;
/////////////////////



function setLocation_img() {
	setLocation(0.20*screenWidth(), 0*screenHeight(), 0.35*screenWidth(), 0.90*screenHeight());
}
