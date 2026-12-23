# Changelog

Notable changes to Zone Analyzer, by version.

## [Unreleased]

### Added
- `za_setting/SOI/soi_channel.csv` (`utils/soiChannel`): channel each SOI comes from, for the SOI that are not channels
  (Weka class, SOI of StarDist), or `none` (several channels). Written by StarDist segmentation (grayscale), Weka
  segmentation (model trained on one channel: its channel; several channels: chosen by the user) and Colocalization
  analysis (asked for a SOI not in the table). A name of SOI is linked to one channel only: StarDist segmentation and
  Weka segmentation refuse a name already linked to another channel.
- `utils/tileImages`, `utils/synchronizeImages`, `utils/drawRoisOnOverlay`, `utils/showSegmentationTry`,
  `utils/getChannelTextColor`: windows side by side and synchronized (zoom, position, cursor, as in Segmentation Viewer),
  outlines of the ROIs in an overlay, check of a try of segmentation, color of the name of a channel in the dialogs.
- StarDist segmentation (grayscale and RGB): step Analyze Particles after StarDist. The objects of StarDist are filtered
  (size, circularity, exclude on edges) without being merged in a mask: touching objects stay separated. Settings in
  `thresholdSetting.csv` / `rgbThresholdSetting.csv` (the size filter of the StarDist dialog is removed).
- Analysis report (`utils/writeAnalysisReport`): each segmentation (ZOI, Interactive, Weka, StarDist), session of
  correction of the ZOI and analysis (ZOI, SOI, colocalization) adds one entry to `analysis_report.md` (Markdown) in the
  project folder, to write the Materials and Methods. The top of the file gives a short introduction and the channels
  of the project. Each entry: date, versions of Zone Analyzer, ImageJ and the plugins, image folder, type and number of
  images, parameters, settings used (tables of `za_setting/` with readable names), and result (completed, stopped by
  the user with Stop Macro, aborted or stopped by Zone Analyzer, number of images processed, duration from the launch
  of the script, pixel size of the images (sizes within 1 % are grouped; several sizes are reported with their
  images), images skipped, ZOI corrected or deleted). The entry is opened once the dialogs are validated and completed
  when the run ends or stops.
- Segmentation Viewer (`Validation/Segmentation_Viewer`): check the ZOI, the SOI and the colocalizations, image by image.
- Colocalization analysis saves the SOI of the reference channel that colocalize
  (`Colocalization/<image>/<combination>_in_<reference>.zip`) and its settings (`za_setting/Colocalization/`).
- `utils/isSoiSaved`: is a SOI (or a colocalization) saved for an image.
- Colocalization analysis: one overlap factor per channel, chosen on an image where the outline of each SOI of the
  reference channel has the color of its class of overlap (21 classes: every 5 %, Ice lookup table, legend below the
  images with a bar plot of the percentages and a line at the median of the colocalization events). The status bar
  shows the overlap of the SOI under the cursor, and a double-click on a SOI sets the overlap factor to the minimum of
  its class (`utils/pickOverlapClass`). Each window has 2 slices: with SOI (merge: SOI of the reference channel from 1 %
  of overlap, colored; reference channel and channel: their own SOI, in orange), then without SOI. The overlap factors
  are saved and can be used again when the same analysis is run again.
- `utils/resetImgView`: removes the zoom of the user and puts the image back at the standard location (whole image, centered).
- `core/runInteractiveRGBSegmentation`: segmentation of a marker on an RGB image, with the same logic as
  `runInteractiveSegmentation` (steps, Next/Previous step, setup and batch modes, one row of settings per marker in
  `za_setting/SOI/RGB/rgbThresholdSetting.csv`). Steps: color correction, brightness, subtract background and blur,
  RGB threshold, analyze particles.
- `core/runInteractiveColorBalance`: color correction (white balance) of an RGB image, using the background detected
  automatically (Gaussian blur, automatic threshold, background shrunk away from the tissue) as a gray reference.
- StarDist segmentation (`SOI_Segmentation/StarDist_segmentation`): SOI defined with StarDist 2D (nuclei, cells), one model per channel. Each channel goes through 3 steps of `runInteractiveSegmentation`: brightness, subtract background and blur (optional preprocessing), then StarDist (`core/runInteractiveStarDist`); an RGB image goes directly to StarDist (H&E model). In the StarDist step, the thresholds are either optimized for the model or custom, the image is always normalized, and the result of new settings is shown above the result of the previous settings. Models: the 3 models of the StarDist plugin and the models added by the user to a folder shared by all the projects (by default `Fiji.app/za_models/StarDist/`, can be changed; models exported for Fiji, with their optimized thresholds `thresholds.json`), listed by `core/listStarDistModels`. Settings in `za_setting/SOI/StarDist/` (`starDistSetting.csv` and `thresholdSetting.csv`); SOI named `<channel>_StarDist` by default. Requires the update sites CSBDeep, StarDist and TensorFlow.
- how_to_cite.txt: StarDist reference (Schmidt et al. 2018) when StarDist segmentation is used.
- StarDist segmentation (RGB) (`za_library/SOI_Segmentation/StarDist_Segmentation_(RGB)`): StarDist on RGB images, with several
  markers (one model and one set of settings per marker, default name `Nuclei_StarDist`) and the same dialogs as
  Interactive segmentation (RGB). Each marker is segmented with `core/runInteractiveRGBSegmentation` in 4 steps: color
  correction, brightness, subtract background and blur, then StarDist (`core/runInteractiveStarDist`, as for grayscale
  images). Models: Versatile (H&E nuclei) and the models of `za_models/StarDist/rgb/`. Settings in
  `za_setting/SOI/StarDist/` (`starDistSetting.csv` and `rgbThresholdSetting.csv`, one row per marker).
- StarDist segmentation (grayscale): each channel is segmented with `core/runInteractiveSegmentation` in 3 steps
  (brightness, subtract background and blur, then the step "stardist": `core/runInteractiveStarDist`), with Next/Previous
  step. At the end of the steps (`runInteractiveSegmentation` and `runInteractiveRGBSegmentation`), a final dialog
  proposes to open the next image/channel (or marker), to go back to one of the steps, or to stop. StarDist thresholds:
  optimized for the model or custom; the image is always normalized; the result of new settings is shown above the
  previous one.
- `core/manageStarDistModels`: folder of the StarDist models and dialog to add a model or change the folder (former
  code of StarDist segmentation). The sub-folders `grayscale/` and `rgb/` are created the first time StarDist is used.
- Weka: preparation of the images before Weka (`core/runInteractiveWekaPreprocessing`), defined on the first image of a
  new model and saved with the model (`preprocessingSetting.csv`): applied to all the images of the training and by
  Weka segmentation. Grayscale (one channel): brightness, subtract background and blur. RGB: color correction,
  brightness, subtract background and blur. 2 or 3 channels: display range of each channel (the same for all the
  images), conversion to RGB, color correction, subtract background and blur.
- Weka training: the colors of the merged channels are chosen by the user (other colors than red, green and blue for
  color-blind users) and checked (colors too close, e.g. Blue and Cyan, are refused); saved in
  `za_setting/SOI/weka/speColor_<channels>.csv` and proposed again for the same channels.
- `core/runInteractiveRGBThreshold`: RGB threshold step (Color Threshold of ImageJ), with the "Watershed / Fill Holes"
  option of the threshold step of the grayscale images.

### Changed
- "Open a specific image" (ZOI segmentation, Interactive segmentation and StarDist segmentation, grayscale and RGB): the
  file browser opens in the image folder of the project, as in Segmentation Viewer.
- The citation file of the project is named `how_to_cite.txt` (lower case).
- ZOI segmentation: first dialog as in Interactive segmentation (folder, "Open a specific image to set up", "Start
  with the setup mode"), then a dialog listing the ZOI already defined in `ZOI/` (number of images per segmenter) and
  the action. The specific image is segmented first (then the other images of the folder), or is the first image
  checked (Check And Correct). The setup mode is given to the segmenters with settings (Whole-tissue: no more
  "Threshold setting found" dialog). The single-image mode is removed.
- Check And Correct The Zones (`correctZoi`): the other images (Mask...) are stacked behind the image to correct.
- Remote-Injury: the drawing of the wound is asked in a non-blocking dialog on the right (with Stop Macro).
- Interactive segmentation (grayscale), StarDist segmentation (grayscale) and Weka: the channels are displayed in gray
  during the steps (Weka with merged channels: in gray while their display range is set, in their colors once merged).
  The first line of each dialog of the steps names the channel / marker / class, in the color of the channel.
- Check of the threshold (grayscale and RGB) and of Analyze Particles: the image to compare and the mask take the whole
  image zone, synchronized; outlines of the new try in orange, of the previous try (or of the previous step for the
  first try of Analyze Particles) in cyan on the mask, without labels.
- Check of StarDist (grayscale and RGB): the result and the image (first try) or the result of the previous settings
  ("Reset") take the whole image zone, synchronized (zoom, position, cursor), as in Segmentation Viewer. After "Reset",
  they stay synchronized until the new settings are validated.
- `utils/tileImages`: the zoom of the user is removed when the windows are tiled (after "Reset", a window that had been
  zoomed did not have the same size as the other one: threshold, StarDist and Analyze Particles).
- StarDist step: the dialog of the settings is always shown first (also when the user comes back to this step): StarDist
  is no longer run before the settings are validated.
- Interactive segmentation (grayscale and RGB): the segmentation of all the images runs in the batch mode of ImageJ
  (images not displayed: faster). `runInteractiveSegmentation`, `runInteractiveRGBSegmentation`, `getTableValue`,
  `ensureTable` and `openTableIfExists` are batch-safe (no `macro` block, see `docs/known-bugs.qmd`).
- Colocalization analysis: the image is shown in 3 synchronized windows (merge of the two channels, reference channel
  and channel in gray, outlines in their overlay) and the legend (histogram) in its own window below the images.
- `runInteractiveSegmentation`: new step `stardist`; after the last step, a final dialog proposes to move on (e.g. "Open Next Image/Channel"), to go back to one of the steps, or to stop (Interactive segmentation (grayscale), Weka segmentation and the ZOI segmenters too).
- Segmentation Viewer and Colocalization analysis: a SOI named <channel>_StarDist` is linked to its channel (color of the channel, channel shown when the overlap factors are chosen).
- `utils/checkPlugins`: installation help for StarDist (update sites CSBDeep, StarDist and TensorFlow).
- Menu SOI segmentation: one entry per method. Interactive segmentation and StarDist segmentation detect the type of the
  images of the project (`general_setting.csv`) and run the grayscale or the RGB version, moved to
  `za_library/SOI_Segmentation/` (`Interactive_Segmentation_(Grayscale)`, `Interactive_Segmentation_(RGB)`,
  `StarDist_Segmentation_(Grayscale)`, `StarDist_Segmentation_(RGB)`). The folder, the setup mode and the
  initialization of the project are done by the script of the menu.
- Weka training: 3 channels at most; several channels are always merged into one RGB image (the "stack image" option is
  removed; the models of previous versions are still used, without preparation). To segment channels independently,
  one model is trained per channel. One channel of a multichannel image is kept alone (grayscale image).
- Color correction: skipped without dialog when the background is dark (fluorescence).
- StarDist segmentation (grayscale) (`za_library/SOI_Segmentation/StarDist_Segmentation_(Grayscale)`): grayscale images
  only. `core/runInteractiveStarDist` proposes the models of the type of the image (grayscale: Versatile (fluorescent
  nuclei), DSB 2018 and `za_models/StarDist/grayscale/`; RGB: Versatile (H&E nuclei) and `za_models/StarDist/rgb/`),
  without conversion of RGB images to 8-bit (column `convertRgbTo8bit` removed); `core/listStarDistModels` lists the
  models of a type of image.
- Interactive segmentation (RGB) and StarDist segmentation (RGB) refuse a name of marker used by the other script
  (their SOI are in the same folder).
- Interactive segmentation (RGB) rewritten with the same dialogs as Interactive segmentation (grayscale) and StarDist
  segmentation: setup mode on random or chosen images (the SOI are not saved), then segmentation of the images not
  segmented yet (or of all images again). The markers of the last segmentation are proposed
  (`za_setting/SOI/RGB/usedMarkers.csv`) with the number of images already segmented. Each marker is segmented with
  `runInteractiveRGBSegmentation`; the Gaussian blur of the previous version is now in the "Subtract Background and Blur"
  step. The settings are saved in `za_setting/SOI/RGB/rgbThresholdSetting.csv` (`colorThresholdSetting.csv` is no longer written).
- Images renamed because of spaces: their `Colocalization/` folders are renamed too.
- Colocalization analysis: the overlap factor is no longer asked with the reference channel. The settings file
  (`za_setting/Colocalization/`) has one row per channel (column `channel` instead of `channels`) and is saved before
  the analysis of the images; the files of version 1.0 are still read.
- Segmentation Viewer: a colocalization shows only the SOI of the reference channel that colocalize (thin orange
  lines); the windows are tiled in the left part of the screen (65 % of the width, 90 % of the height), in columns of
  3 windows at most; their size depends only on their number, and the whole image is seen in each window. They are
  synchronized (zoom and position, also with the mouse wheel, cursor and slice) with `utils/synchronizeWindows.js`;
  several elements of the same kind can be chosen at once (checkboxes).
- ZOI segmentation, "Check And Correct The Zones": the action and the zone are chosen with radio buttons (actions on
  2 columns, zones on a single column) instead of drop-down lists; a corrected zone keeps its place in the list.
- ZOI segmentation: at each step where the user draws or corrects the zones (correctZoi, wound of Remote-Injury,
  manual drawing of the tissue), the image location is reset without the zoom of the previous step (`utils/resetImgView`)
- Border zones (BZ1, BZ2...): gradient of orange instead of green (green is the usual color of the muscle / myocardium markers).

### Fixed
- SOI segmentation (threshold + Analyze Particles, grayscale, RGB and Weka): when "Include holes" was not checked, the
  ROIs saved still contained the holes (only the outer outline of each particle was saved), so the area of the SOI was
  overestimated in SOI analysis, and the colocalizations in Colocalization analysis. The holes are now excluded from the
  ROIs. The particles selected (size, circularity, edges) do not change. **The images already segmented must be
  segmented again** (the saved settings can be used) before running the analyses again.
- Colocalization analysis, second level: the channels of a combination were found by splitting its name at "-". With
  names of SOI that contain "-" (e.g. `Tpm-pos_muscle`), some channels of the combination were not checked: a
  combination could count more SOI than one of its channels (up to all the SOI of the reference channel). The channels
  of a combination are now kept by their position (bit c of the number of the combination = channel c), the names are
  only used for the columns and the files. Two combinations with the same name, or a channel named `image`, `id` or
  `zone`, stop the analysis with a message. `utils/makeCombination` is no longer used.
- Colocalization analysis, check of the overlap factors: the window of the reference channel showed the same image as
  the window of the channel of interest when the SOI are not channels (RGB images, Weka classes, SOI of StarDist with
  another name). Image of a SOI: its channel in gray (channel of the same name, or linked in `soi_channel.csv`); RGB
  image or SOI from several channels: the image in color, only inside the SOI. The dialog no longer lists the windows.
- Batch mode: a `return` inside the `macro` block of a called macro ended the batch mode of the caller and lost its
  hidden images (silent error "'}' expected", see `docs/known-bugs.qmd`).
- StarDist: the custom thresholds were read with 3 decimals only (`Table.getString` on a number of a `.csv` file).
- Brightness step on RGB images in batch mode: the color correction made by the previous step was undone (`setMinAndMax`
  on an RGB image restores the last snapshot of the image).
- Weka: a multichannel image with one channel used for the training is no longer given to "Merge Channels" (which does
  nothing with one channel).
- StarDist segmentation: the thresholds of the channels already set up lost their precision (3 decimals) when the
  settings of another channel were saved (`Table.open` reads them as numbers).
- The window of the Color Threshold ('Threshold Color') is closed after the RGB threshold step and by `utils/closeAllWindows`
  (`close("Threshold Color")` does not close it).
- Interactive segmentation (grayscale): the channels are displayed with the colors chosen at the start of the project (`colorChannel` of `general_setting.csv`).
- Interactive segmentation: at the Analyze Particles step, the image put in front to measure the particles is the image after the brightness step (`_brightness`), no longer `_sbb`.
- Interactive segmentation: the images no longer turn red after the threshold step (the 'Threshold' window is closed when leaving the step); the threshold is shown on a gray Mask.
- ZOI segmentation: when a single channel is chosen, this channel is used (previously, another channel of the image was shown).
- ZOI segmentation (Whole-tissue / Whole-section, `core/getSingleTissueRoi`): the ROI of the tissue was the whole
  image when the kept tissue covered more than half of the image ("Convert to Mask" without threshold inverted the mask).
  
## [1.0] - 2026-12-02

First public release.
