# Changelog

Notable changes to Not Notepad. Versions follow [Semantic Versioning](https://semver.org); each one is a `v`-prefixed git tag and a GitHub Release.

## [Unreleased]

## [0.5.1] - 2026-12-04

### Changed

- Closing an unsaved tab with no text no longer asks to save, even if text was typed and deleted.

## [0.5.0] - 2026-12-02

### Added

- The app checks GitHub Releases after launch and once a day, and offers to install a newer version and relaunch. Check for Updates… in the app menu checks right away.

### Changed

- Releases ship as a disk image (`Not-Notepad-x.y.z.dmg`) instead of a zip: open it and drag the app onto Applications.

## [0.4.0] - 2026-12-02

### Added

- The first launch offers, once, to open the app at login, so the ⇧⌘J shortcut is always ready.

## [0.3.1] - 2026-12-02

### Changed

- The show and hide shortcut is now ⇧⌘J. ⇧⌘Space is Slack's shortcut for muting in a huddle, and pressing it did both.

## [0.3.0] - 2026-12-02

### Added

- New windows open where the last window was moved or resized to.

### Fixed

- A window saved on a display that is no longer connected opens on a screen that is.

## [0.2.0] - 2026-12-02

### Added

- ⇧⌘Space brings Not Notepad to the front from any app, or hides it when it is already in front.
- Open at Login in the app menu starts the app hidden when you log in.

### Changed

- Closing the last window with the close button no longer quits the app. It keeps running in the background with every tab intact; Quit (⌘Q) ends it.

## [0.1.0] - 2026-11-30

The first release: a macOS text editor that works like Windows Notepad.

- Opens any file as text, detecting the encoding (UTF-8 with or without BOM, UTF-16 LE/BE, ANSI) and line ending (CRLF, LF, CR) and keeping both on save. Both can be changed from the status bar.
- Word wrap, zoom, status bar, Go To, Time/Date (F5), `.LOG` files, find and replace, page setup and printing.
- Tabs, with every window and tab, including unsaved text, restored on the next launch. Quitting never asks to save.
- Unsaved tabs are titled after their first line.
- A Windows-style Font dialog with OK and Cancel.
- Files dropped on a window open in tabs; any file can be dropped on the Dock icon.
- `scripts/install.sh` installs the app into /Applications. Versions come from git tags.
