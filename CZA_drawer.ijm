
// Start the plugin 
print("#################################################");
print("#### Start Drawer from Custome Zone Analyzer ####");
print("#################################################");

// Ask the input directory

Dialog.create("Input directory");
Dialog.addMessage("#### Start CZA Drawer ####");
Dialog.addMessage("This macro allow you to define Zone in which particule analysis should be achieved.");
Dialog.addMessage("");
Dialog.addDirectory("Select folder containing this image", "");
Dialog.show();

// Get inuput path, parent path as well as CZA_setting path + Creation of pathTable (allow to communicate with other macro)
print("Get input path....");
inputDir = Dialog.getString();
parentDir = File.getParent(inputDir);
imgList = getFileList(inputDir);
fileList = getFileList(parentDir);
settingDir = parentDir+"/CZA_setting";
drawerDir = getDirectory("macros") + "/CZA_drawer";
drawerList = getFileList(drawerDir);

print("Make pathTable....");
Table.create("pathTable");
Table.set("inputDir", 0, inputDir);
Table.set("parentDir", 0, parentDir);
Table.set("settingDir", 0, settingDir);
Table.update;

// Look whether the folder CZA_setting is present in the parent path
print("Check presence of CZA_setting....");
run("czaSettingCreator"); // macro to create the CZA_setting folder if does not exist yet

// Load general setting
open(settingDir+"/genSetting.csv");
nameChannel = Table.getColumn("nameChannel");
colorChannel = Table.getColumn("colorChannel"); 
positionChannel = Table.getColumn("positionChannel");
sigmaChannel = Table.getColumn("sigmaChannel");
ftSbBgChannel = Table.getColumn("ftSbBgChannel");

// Look whether the folder Drawer_setting is present in the parent path + ask what user want to do
print("Check presence of drawer setting....");
drawerFolder = settingDir + "/Drawer";
isDrawerSelected = false;

print("Look for Drawer Folder...");

for (file = 0; file < fileList.length; file++) {
	if (File.exists(drawerFolder)) {
		
			drawer = getFileList(drawerFolder);
			drawer[drawer] = "Create new one";
			
			Dialog.create("Pre-existing drawer");
			Dialog.addMessage("Several pre exisint drawer was found");
			Dialog.addChoice("Select the one you want to use, or use 'Create a new one'", drawer, "Create new one");
			Dialog.addMessage("By selecting a drawer already existing,\nyou will restart when you stopped to draw zone of interest");
			Dialog.show();
			drawer = Dialog.getChoice();
		
		if (drawer != "Create new one") {
			isDrawerSelected = true;
			imgDoneList = getFileList(drawerFolder+"/"+drawer);
		} else if(drawer == "Create new one") {
			isDrawerSelected = false;
			imgDoneList = "";
		}
		break;
	}
}

if(!isDrawerSelected) {
	Dialog.create("Choose a drawer");
	Dialog.addMessage("Choose one of the drawer available");
	Dialog.addChoice("Drawer: ", drawerDir); /// Need to create this drawerDir that will contains the different drawer
	Dialog.show();
	drawer = Dialog.getChoice();
}

for (img = 0; img < imgList.length; img++) {
	done = false;
	for(imgDone = 0; imgDone < imgDoneList.length; imgDone++) {
		if (imgList[img] == imgDoneList[imgDone]) {
			done=true;
		}
	
		if (!done) {
			open(inputDir+"/"+imgList[img]);
			run(drawerDir+"/"+drawer);
		}
	}
}





























