# Changelog

Notable changes to Zone Analyzer, by version.

## [Unreleased]

### Fixed

- Interactive segmentation (grayscale): the channels are displayed with the colors chosen at the start of the project (`colorChannel` of `general_setting.csv`).
- Interactive segmentation: at the Analyze Particles step, the image put in front to measure the particles is the image after the brightness step (`_brightness`), no longer `_sbb`.
- Interactive segmentation: the images no longer turn red after the threshold step (the 'Threshold' window is closed when leaving the step); the threshold is shown on a gray Mask.
- ZOI segmentation: when a single channel is chosen, this channel is used (previously, another channel of the image was shown).

## [1.0] - 2026-12-02

First public release.
