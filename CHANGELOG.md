# Changelog

This file lists the changes of this fork. Full details are in the [release notes](https://github.com/Gotcha26/PiwigoPublish-lrc-plugin/releases).

The history before the fork belongs to the original project: see [its changelog](https://github.com/Piwigo/PiwigoPublish-lrc-plugin/blob/v20260920.36/CHANGELOG.md), up to version `20260920.36`, the starting point of this fork.

## [100.0.0] - unreleased

Numbering jumps from 3.0.0 to 100.0.0 on purpose, so that versions of this fork cannot be confused with those of the original project.

### Changed

- New name: Piwigo-LRC-Publish-Service (#65). Fiona Boston is credited as original author.

### Added

- French interface: the plugin can be translated (#63, not merged yet).
- Videos can be published without a Lightroom Companion Pro licence, and without the Video Toolkit.
- The photo order is applied to the album by Lightroom Companion.
- French version of the Video Toolkit user guide.

### Fixed

- The Video Toolkit could overwrite or delete original video files (#68, not merged yet).
- "Check and Link" no longer relinks or recreates albums that are already linked.
- Albums created by the plugin keep the visibility of their collection, so private albums stay private.
- Importing albums no longer empties collection descriptions.
- Renaming a collection only renames the Piwigo album.
- A public/private setting changed on a parent album is read back from Piwigo.
- Server answers containing PHP warnings are still understood.
- Large videos are uploaded in pieces.
- Display of the server plugin status, the update status and long labels.

## [3.0.0] - 2026-12-05

First release of the fork, from upstream `20260920.36`.

### Added

- Video publishing, with the optional Video Toolkit.
- Republishing in another format renames the file on the server (with Lightroom Companion).

### Fixed

- Several publish services running at once no longer log each other out.
- A collection move refused by Piwigo is cancelled in Lightroom.
- Deleting a collection keeps albums used by other collections.
- Clearer connection errors.

### Security

- The log file no longer contains your password, token or session cookies.
