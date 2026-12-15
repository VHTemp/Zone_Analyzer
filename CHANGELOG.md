# Changelog

Notable changes to Zone Analyzer, by version.

## [Unreleased]

### Added
- Segmentation Viewer (`Validation/Segmentation_Viewer`): check the ZOI, the SOI and the colocalizations, image by image.
- Colocalization analysis saves the SOI of the reference channel that colocalize
  (`Colocalization/<image>/<combination>_in_<reference>.zip`) and its settings (`za_setting/Colocalization/`).
- `utils/isSoiSaved`: is a SOI (or a colocalization) saved for an image.
- Colocalization analysis: one overlap factor per channel, chosen on an image where the outline of each SOI of the
  reference channel is colored according to the percentage of its area covered by the channel (Ice lookup table,
  legend below the image with ticks every 10 %, bar plot of the percentages and line at the median of the
  colocalization events). The overlap factors are saved and can be used again when the same analysis is run again.
- `utils/resetImgView`: removes the zoom of the user and puts the image back at the standard location (whole image, centered).

### Changed
- Images renamed because of spaces: their `Colocalization/` folders are renamed too.
- Colocalization analysis: the overlap factor is no longer asked with the reference channel. The settings file
  (`za_setting/Colocalization/`) has one row per channel (column `channel` instead of `channels`) and is saved before
  the analysis of the images; the files of version 1.0 are still read.
- Segmentation Viewer: a colocalization shows only the SOI of the reference channel that colocalize (thin orange lines); the windows are tiled in the left part of the screen with a fixed size, and synchronized (zoom and position, also with the mouse wheel, cursor and slice) with `utils/synchronizeWindows.js`.
- Segmentation Viewer: a colocalization shows only the SOI of the reference channel that colocalize (thin orange
  lines); the windows are tiled in the left part of the screen with a fixed size (in rows when the image is
  higher than wide), and synchronized (zoom and
  position, also with the mouse wheel, cursor and slice) with `utils/synchronizeWindows.js`; several elements of
  the same kind can be chosen at once (checkboxes).
- ZOI segmentation, "Check And Correct The Zones": the action and the zone are chosen with radio buttons (actions on
  2 columns, zones on a single column) instead of drop-down lists; a corrected zone keeps its place in the list.
- ZOI segmentation: at each step where the user draws or corrects the zones (correctZoi, wound of Remote-Injury,
  manual drawing of the tissue), the image location is reset without the zoom of the previous step (`utils/resetImgView`)
- Border zones (BZ1, BZ2...): gradient of orange instead of green (green is the usual color of the muscle / myocardium markers).

### Fixed
- Interactive segmentation (grayscale): the channels are displayed with the colors chosen at the start of the project (`colorChannel` of `general_setting.csv`).
- Interactive segmentation: at the Analyze Particles step, the image put in front to measure the particles is the image after the brightness step (`_brightness`), no longer `_sbb`.
- Interactive segmentation: the images no longer turn red after the threshold step (the 'Threshold' window is closed when leaving the step); the threshold is shown on a gray Mask.
- ZOI segmentation: when a single channel is chosen, this channel is used (previously, another channel of the image was shown).
- ZOI segmentation (Whole-tissue / Whole-section, `core/getSingleTissueRoi`): the ROI of the tissue was the whole
  image when the kept tissue covered more than half of the image ("Convert to Mask" without threshold inverted the mask).
  
## [1.0] - 2026-12-02

First public release.
