# Changelog

This file lists the changes of this fork. Full details are in the [release notes](https://github.com/Gotcha26/Piwigo-LRC-Publish-Service/releases).

The history before the fork belongs to the original project: see [its changelog](https://github.com/Piwigo/PiwigoPublish-lrc-plugin/blob/v20260920.36/CHANGELOG.md), up to version `20260920.36`, the starting point of this fork.

## [Unreleased]

### Added

- Sign in with a personal API key (Piwigo 16.1 or later): each person publishes under their own account, without sharing a password (#75). User name and password remain available, and existing publish services are not affected.
- The settings open your Piwigo profile to create a key, and take its ID and its secret in two fields, as Piwigo shows them.

### Changed

- An administrator account can publish, not only the webmaster (#78).
- A publish service made with the original plugin 3.x keeps working with its API key.

## [100.0.0] - 2026-12-28

Numbering jumps from 3.0.0 to 100.0.0 on purpose, so that versions of this fork cannot be confused with those of the original project.

### Changed

- New name: Piwigo-LRC-Publish-Service (#65). In the Publish Services panel, each service is shown as `Piwigo`.
- Credits: maintainer and original author (Fiona Boston).
- Diagnostic logging is one choice out of three: off, log file or Lightroom console (#72).

### Added

- French interface; the plugin can be translated (#63).
- Videos can be published without a Lightroom Companion Pro licence, and without the Video Toolkit.
- The photo order is applied to the album by Lightroom Companion.
- French version of the Video Toolkit user guide.

### Fixed

- The Video Toolkit could overwrite or delete original video files (#68).
- "Check and Link" no longer relinks or recreates albums that are already linked.
- Albums created by the plugin keep the visibility of their collection, so private albums stay private.
- Importing albums no longer empties collection descriptions.
- Renaming a collection only renames the Piwigo album.
- A public/private setting changed on a parent album is read back from Piwigo.
- Server answers containing PHP warnings are still understood.
- Large videos are uploaded in pieces.
- Display of the server plugin status, the update status and long labels.
- "Log extra information for failed uploads" is remembered and honoured: the copy on the desktop is made only when it is ticked.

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
