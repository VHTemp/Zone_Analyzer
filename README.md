# Zone Analyzer

Zone Analyzer is an ImageJ / Fiji plugin, written in the ImageJ macro language, to:

1. define **Zones Of Interest (ZOI)** in images (whole tissue, wound / remote regions, border zones...),
2. define **Signals Of Interest (SOI)** in each image (grayscale threshold, color threshold, Trainable Weka Segmentation or StarDist),
3. **quantify** the SOI in each zone (area of the zones, area covered by each signal, colocalization).

Author: Dr. Vincent Hisler, Jazwinska lab, University of Fribourg.

## Installation

1. Install [Fiji](https://fiji.sc) and update it (ImageJ 1.54p or later: `Help > Update ImageJ...`).
2. Activate the update site **IJPB-plugins** (MorphoLibJ, used by the Whole-tissue segmenter):
   `Help > Update... > Manage Update Sites`, then restart Fiji.
   For StarDist segmentation (grayscale and RGB), also activate the update sites **CSBDeep**, **StarDist** and **TensorFlow**.
3. Copy the folder `za_library/` into `Fiji.app/macros/`.
4. Copy the folder `Zone_Analyzer/` into `Fiji.app/plugins/`.
5. Restart Fiji. The scripts are in `Plugins > Zone Analyzer`.

When updating, delete the old `za_library/` and `Zone_Analyzer/` folders first (some files were renamed).
The StarDist models added by the user are in `Fiji.app/za_models/StarDist/grayscale/` and `Fiji.app/za_models/StarDist/rgb/`
(by default): this folder is kept.

## Menu

| Menu | Script | Use |
|---|---|---|
| Zone Analyzer | ZOI segmentation | Define the ZOI with a segmenter, or check and correct them |
| SOI segmentation | Interactive segmentation | SOI from a threshold: grayscale images (one or several channels) or RGB images (one or several markers, color correction, color threshold); the type of images is detected |
| SOI segmentation | Weka training | Train a Trainable Weka Segmentation model |
| SOI segmentation | Weka segmentation | SOI from a trained Weka model |
| SOI segmentation | StarDist segmentation | SOI from a StarDist model (nuclei, cells): grayscale images (one model per channel) or RGB images (one model per marker, color correction); the type of images is detected |
| Analysis | ZOI analysis | Area of each zone |
| Analysis | SOI analysis | Area of each SOI in each zone |
| Analysis | Colocalization analysis | Colocalization of the SOI in each zone |
| Validation | Segmentation Viewer | Check the ZOI, the SOI and the colocalizations, image by image |

## Workflow

```mermaid
flowchart LR
    IMG["Images<br/>(one .tif per image)"] --> ZOI["ZOI segmentation<br/>(zones)"]
    IMG --> SOI["SOI segmentation<br/>(grayscale, RGB, Weka or StarDist)"]
    ZOI --> ZA["ZOI analysis"]
    ZOI --> SA["SOI analysis"]
    SOI --> SA
    ZOI --> CA["Colocalization analysis"]
    SOI --> CA
    ZA --> RES["Quantification/<br/>(.csv tables)"]
    SA --> RES
    CA --> RES
    ZOI --> SV["Segmentation Viewer<br/>(check)"]
    SOI --> SV
    CA --> SV
```

## Folders of a project

All the images of a project are in one folder (any name). Zone Analyzer creates its folders next to it,
in the same parent folder.

```mermaid
flowchart LR
    P["Project folder"] --> IMG["img/ (any name)<br/>one .tif per image"]
    P --> CITE["how_to_cite.txt"]
    P --> LOG["analysis_report.md"]
    P --> SET["za_setting/"]
    P --> SOI["SOI/"]
    P --> ZOI["ZOI/"]
    P --> Q["Quantification/"]
    P --> COL["Colocalization/"]
    SET --> GS["general_setting.csv<br/>name, color and position of the channels"]
    SET --> SETSOI["SOI/<br/>settings used to define the SOI<br/>+ one folder per Weka model<br/>+ StarDist/ (StarDist settings)<br/>+ soi_channel.csv (channel of each SOI)"]
    SET --> SETZOI["ZOI/<br/>one folder per segmenter:<br/>settings used to define the ZOI"]
    SET --> SETCOL["Colocalization/<br/>settings of each colocalization analysis"]
    SOI --> SOIIMG["one folder per image:<br/>[SOI name].zip or [SOI name]_abs.txt"]
    ZOI --> ZOISEG["one folder per segmenter:<br/>[image].zip"]
    COL --> COLIMG["one folder per image:<br/>[combination]_in_[reference].zip<br/>or [combination]_in_[reference]_abs.txt"]
    Q --> QZ["zoi_area/"]
    Q --> QS["soi_area/"]
    Q --> QC["colocalization/"]
```

## Scripts

The scripts of the menu (`Fiji.app/plugins/Zone_Analyzer/`) use the macros of the library
(`Fiji.app/macros/za_library/`):

- `utils/`: small basic macros (location of the windows, folders, tables...), and `synchronizeWindows.js`,
  the only JavaScript (used by Segmentation Viewer to keep the size of the windows and synchronize them),
- `core/`: bigger macros used by the scripts of the menu (interactive segmentation, correction of the ZOI...),
- `ZOI_Segmenter_helper/`: segmenters that help the user to define the ZOI,
- `SOI_Segmentation/`: the grayscale and RGB versions of Interactive segmentation and StarDist segmentation; the script
  of the menu runs the version that matches the type of the images of the project (`general_setting.csv`).

```mermaid
flowchart TB
    subgraph MENU["plugins/Zone_Analyzer/ (menu)"]
        ZS["ZOI_segmentation"]
        subgraph SOIS["SOI_segmentation/"]
            IS["Interactive_Segmentation"]
            WT["Weka_training"]
            WS["Weka_segmentation"]
            SD["StarDist_Segmentation"]
        end
        subgraph ANA["Analysis/"]
            ZA["ZOI_analysis"]
            SA["SOI_analysis"]
            CA["Colocalization_analysis"]
        end
        subgraph VAL["Validation/"]
            SV["Segmentation_Viewer"]
        end
    end
    subgraph LIB["macros/za_library/"]
        subgraph SOIL["SOI_Segmentation/ (chosen by the type of images)"]
            GR["Interactive_Segmentation_(Grayscale)"]
            RGB["Interactive_Segmentation_(RGB)"]
            SDG["StarDist_Segmentation_(Grayscale)"]
            SDR["StarDist_Segmentation_(RGB)"]
        end
        subgraph HELP["ZOI_Segmenter_helper/"]
            BZ["Border-Zone-From-Wound"]
            RI["Remote-Injury"]
            WTI["Whole-tissue"]
            WSE["Whole-section (old version)"]
        end
        subgraph CORE["core/"]
            ENV["setupEnvironment<br/>initializeProject"]
            SEG["runInteractiveSegmentation<br/>brightness, sbb, threshold,<br/>analyze particles, stardist"]
            RSEG["runInteractiveRGBSegmentation<br/>color correction, brightness, sbb,<br/>RGB threshold, analyze particles, stardist"]
            COR["correctZoi"]
            TIS["getSingleTissueRoi"]
            WEK["prepareWekaImage<br/>runInteractiveWekaPreprocessing<br/>readWekaSetting<br/>listWekaModels"]
            SDC["runInteractiveStarDist<br/>manageStarDistModels<br/>listStarDistModels"]
            OTH["selectChannels<br/>findUnprocessedImages"]
        end
        UT["utils/<br/>small basic macros"]
    end
    MENU --> ENV
    ZS --> OTH
    ZS --> HELP
    BZ --> RI
    RI --> WTI
    WTI --> SEG
    WTI --> TIS
    WSE --> TIS
    HELP --> COR
    IS --> GR
    IS --> RGB
    SD --> SDG
    SD --> SDR
    GR --> SEG
    RGB --> RSEG
    WS --> SEG
    WT --> WEK
    WS --> WEK
    SDG --> SEG
    SEG --> SDC
    SDG --> OTH
    SDR --> RSEG
    RSEG --> SDC
    CORE --> UT
    ANA --> UT
    VAL --> UT
```

## Documentation

The documentation (Quarto website, R engine) is in `docs/`. See `docs/README.md` to build it.

## How to cite

Each script of the menu writes the file `how_to_cite.txt` in the project folder. It lists the references to cite
according to the tools used in the project:

- ImageJ / Fiji: Schneider et al. 2012, *Nature Methods* 9:671-675; Schindelin et al. 2012, *Nature Methods* 9:676-682.
- MorphoLibJ (Whole-tissue / Whole-section): Legland et al. 2016, *Bioinformatics* 32:3532-3534.
- Trainable Weka Segmentation (Weka scripts): Arganda-Carreras et al. 2017, *Bioinformatics* 33:2424-2426.
- StarDist (StarDist segmentation): Schmidt et al. 2018, *MICCAI 2018*, LNCS 11071:265-273.
- Zone Analyzer: publication in preparation.

## Analysis report

Each segmentation (ZOI segmentation, Interactive segmentation, Weka segmentation, StarDist segmentation), each
session of correction of the ZOI and each analysis adds an entry to the file `analysis_report.md` (Markdown) in the
project folder. The top of the file gives the channels of the project (defined at the first use of Zone Analyzer).
One entry per run, with the date, the versions of Zone Analyzer, ImageJ and the plugins used, the image folder and
the number of images, the parameters, the settings used (tables of `za_setting/`), and the result (completed or
stopped, number of images processed, duration from the launch of the script, pixel size of the images, images skipped,
ZOI corrected...). It helps to write the Materials and Methods and to reproduce an analysis.

To stop Zone Analyzer, use **Stop Macro** in its dialogs: the result of the run is then written. A run stopped by
ImageJ (Abort Macro, Esc key) or by Fiji (closed, crash) cannot write anything: its entry has no "Result" section.

## Conventions (for developers)

- Every macro starts with a header (`@name`, `@location`, `@description`, `@usage`, `@param`, `@return`, `@output`)
  and the plan of the script, then *1. Initialization / 2. Main code / 3. Functions*.
- `requires("1.54p")`, `setOption("ExpandableArrays", true)` and `print("call: <name>")` in every macro.
- Names: lowerCamelCase; functions and macros start with a verb; suffixes `Str` (text), `Int` (integer),
  `Num` (decimal), `Array`, `Dir` (folder), `Path` (file); booleans start with `is`.
  `imgTitle` = title of the analyzed image, `nameChannel` = name of a channel/marker.
- Arguments of a macro: one text, values separated by `||` (`split(arg, "(\\|\\|)")`). A macro can only return a text.
- A called macro never uses `exit` to stop the plugin: it returns `"stop macro"`; every caller checks
  `"stop macro"` / `"[aborted]"` after `runMacro()`.
- Batch mode: a `return` inside a block of a called macro (`macro "..." { }` block included) ends the batch mode of
  the caller and its hidden images are lost. The macros called during the batch mode are *batch-safe*: no `macro`
  block, the code in the function `runMainCode()`, a single `return` at the top level (see `docs/known-bugs.qmd`).
  Steps that need displayed images (StarDist, Weka) are not run in batch mode.
- Choices of the dialogs are written in Title Case and converted to lower case before being used.
- Analysis report (`utils/writeAnalysisReport`): the scripts that save SOI, ZOI or tables open the entry of the run once the
  dialogs are validated (`startAnalysisReport`), count the images processed (`reportDoneInt`), and close it at the end
  (`endAnalysisReport("completed")`), in `stopMacro` (`"stopped"` or `"error:<message>"`) and in `stopFromCalledMacro`
  (`"aborted"`). An entry is written once per run, never per image.
- Limits of the ImageJ macro language to keep in mind:
  - no condition as argument of a function: `f(a == b)` fails;
  - no comparison assigned to an array element: `arr[i] = a >= b;` fails (`x = a >= b;` works);
  - a function returning a text cannot be the first term of a comparison (`if (f() == "a")`), cannot be returned
    directly by another function (`return f();`) and cannot start a concatenation in an assignment (`x = f() + "a";`):
    store its result in a variable first;
  - `==` between texts ignores the case;
  - numbers stored as text are compared as texts: use `parseInt()` / `parseFloat()`.
