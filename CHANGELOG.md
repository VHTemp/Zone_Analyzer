# Changelog

Notable changes to Zone Analyzer, by version.

## [Unreleased]

### Added
- Segmentation Viewer (`Validation/Segmentation_Viewer`): check the ZOI, the SOI and the colocalizations, image by image.
- Colocalization analysis saves the SOI of the reference channel that colocalize
  (`Colocalization/<image>/<combination>_in_<reference>.zip`) and its settings (`za_setting/Colocalization/`).
- `utils/isSoiSaved`: is a SOI (or a colocalization) saved for an image.

### Changed
- Images renamed because of spaces: their `Colocalization/` folders are renamed too.
- Segmentation Viewer: a colocalization shows only the SOI of the reference channel that colocalize (thin orange
  lines); the windows are tiled in the left part of the screen with a fixed size, and synchronized (zoom and
  position, also with the mouse wheel, cursor and slice) with `utils/synchronizeWindows.js`.

### Fixed
- Interactive segmentation (grayscale): the channels are displayed with the colors chosen at the start of the project (`colorChannel` of `general_setting.csv`).
- Interactive segmentation: at the Analyze Particles step, the image put in front to measure the particles is the image after the brightness step (`_brightness`), no longer `_sbb`.
- Interactive segmentation: the images no longer turn red after the threshold step (the 'Threshold' window is closed when leaving the step); the threshold is shown on a gray Mask.
- ZOI segmentation: when a single channel is chosen, this channel is used (previously, another channel of the image was shown).
## [1.0] - 2026-12-02

First public release.
