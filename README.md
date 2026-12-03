# Not Notepad

A macOS text editor that works like Windows Notepad. As the name says, it is not Windows Notepad. It is built with AppKit and needs only the Command Line Tools, not Xcode.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/window-dark.png">
  <img src="docs/images/window-light.png" alt="A Not Notepad window with three tabs and the status bar" width="760">
</picture>

## Install

1. Download `Not-Notepad-x.y.z.dmg` from the [latest release](https://github.com/gyuwon/not-notepad/releases/latest).
2. Open it and drag **Not Notepad** onto **Applications**.
3. Open Not Notepad. The app is ad-hoc signed, not notarized, so macOS blocks the first launch: choose **Open Anyway** in System Settings > Privacy & Security, then open it again.

Requires macOS 14 or later, on Apple silicon or Intel. The app offers to open at login so ⇧⌘J can bring it up from any app, and tells you when a new version is out (see [Updates](#features)).

## Build from source

```sh
scripts/build-app.sh          # builds "build/Not Notepad.app" (release; add --universal for arm64 + x86_64)
open "build/Not Notepad.app"
scripts/install.sh            # builds, installs into /Applications and opens it (ad-hoc signed)
scripts/test.sh               # runs the core logic tests
swift run                     # runs without an app bundle (for development)
```

`scripts/install.sh` quits a running copy first (its session is saved), then replaces `/Applications/Not Notepad.app`. To install somewhere else, pass a folder, as in `scripts/install.sh ~/Applications`. The app is ad-hoc signed, so it opens without a prompt on the Mac that built it, but Gatekeeper warns about it on other Macs.

## Versions and releases

Versions follow [Semantic Versioning](https://semver.org) and come from git tags (`v0.1.0`). `scripts/build-app.sh` stamps the app with the tag, or with something like `0.1.0-3-gabc1234` for commits after it (`-dirty` with uncommitted changes); the build number is the commit count. Changes are listed in [CHANGELOG.md](CHANGELOG.md).

To release, add a `## [x.y.z]` section to CHANGELOG.md, push it to `main`, and run `scripts/release.sh x.y.z`. It tags `main`, builds a universal app, and publishes a GitHub Release with `Not-Notepad-x.y.z.dmg` and the section's notes. `scripts/make-dmg.sh` makes the disk image, which holds the app and a shortcut to Applications to drag it onto. Release builds are ad-hoc signed, so macOS asks for **Open Anyway** on first launch.

## Testing

With only the Command Line Tools installed, `swift test` sometimes fails because it cannot find the swift-testing macro plugin (`plugin for module 'TestingMacros' not found`). `scripts/test.sh` passes the plugin path explicitly to avoid this. With Xcode installed, plain `swift test` works too.

## Features

| Menu | Items | Shortcuts |
| --- | --- | --- |
| Not Notepad | Check for Updates… / Open at Login | |
| File | New Tab / New Window | ⌘N / ⇧⌘N |
| | Open… / Open Recent | ⌘O |
| | Save / Save As… | ⌘S / ⇧⌘S |
| | Page Setup… / Print… | ⇧⌘P / ⌘P |
| | Close Tab | ⌘W |
| Edit | Undo / Redo, Cut / Copy / Paste / Delete | ⌘Z / ⇧⌘Z … |
| | Find… / Find Next / Find Previous | ⌘F / ⌘G, F3 / ⇧⌘G, ⇧F3 |
| | Replace… | ⌥⌘F |
| | Go To… | ⌘L |
| | Select All / Time/Date | ⌘A / F5 |
| Format | Word Wrap / Font… | — / ⌘T |
| View | Zoom In / Zoom Out / Restore Default Zoom | ⌘+ / ⌘- / ⌘0, ⌘-scroll |
| | Status Bar | |
| *Any app* | Show / hide Not Notepad | ⇧⌘J |

- **Encoding**: detected on open by checking for a BOM, then UTF-8, then falling back to ANSI (Windows-1252). Files can be saved as UTF-8, UTF-8 with BOM, UTF-16 LE/BE or ANSI.
- **Line endings**: CRLF, LF and CR are detected and kept on save.
- **Status bar**: line and column, zoom, line ending and encoding. Click the line ending or encoding to change the format the file is saved in (undoable).
- **`.LOG`**: opening a file whose first line is `.LOG` appends the current time and date.
- **Session restore**: like Windows 11 Notepad, quitting never asks to save. Open windows and tabs, including unsaved text, encoding, line ending, caret position and zoom, come back on the next launch. The session is also saved shortly after each edit, so text survives a crash. Closing the last window with the close button puts it away without asking: the app keeps running in the background with every tab intact, and ⇧⌘J, the Dock or ⌘Tab brings it back. Quit (⌘Q) ends the app. Close Tab (⌘W), and the close button while other windows are open, ask about unsaved changes like closing a tab in Windows. The session file is `~/Library/Application Support/io.github.gyuwon.notnotepad/Session/session.json`.
- **Temporary titles**: like Windows 11 Notepad, an unsaved new document is titled after its first line (up to 50 characters), or "Untitled" when that line is blank. The save dialog suggests the same title plus `.txt` as the file name.
- **Font dialog**: like Windows Notepad, it has font, style and size lists with a sample, and changes apply only on OK. Typing in a field picks the matching row, and ↑/↓ move through the list. Sizes not in the list (1 to 1638, decimals allowed) can be typed.

  <img src="docs/images/font-dialog.png" alt="The Font dialog with font, style and size lists, a sample and OK and Cancel buttons" width="560">

- Tab stops are 8 spaces wide. Font, word wrap and status bar settings are remembered; zoom is per window.
- **Window position**: like Windows Notepad, a new window opens where the last one was moved or resized to, a step down and right of any window already there. A position on a display that is no longer connected is moved onto a screen that is.
- **Drag and drop**: drop files on a window to open them in tabs, as in Windows Notepad. A blank untitled tab is replaced by the first file. Files can also be dropped on the Dock icon, and any file can be opened with the app from Finder.
- **Show and hide from anywhere**: ⇧⌘J brings Not Notepad to the front from any app, opening a new tab if every window is closed; pressed again while it is in front, it hides the app and returns to the previous one. The shortcut works while the app is running, so the first launch offers to open it at login, and **Open at Login** in the app menu changes that later. Opened at login, it starts hidden.
- **Updates**: shortly after launch and once a day, the app checks GitHub Releases. When a newer version is out, it shows the changes and offers **Install and Relaunch**, **Later** or **Skip This Version**; installing downloads the release's disk image, checks that it holds Not Notepad at that version with an intact signature, replaces the app and opens it again with your tabs. **Check for Updates…** in the app menu checks right away. Builds made between releases (`0.4.0-3-gabc1234`) check only when asked.
- Any file opens as text. Nothing is saved automatically; files are written only when you save.

## Differences from Windows Notepad

These follow macOS conventions.

- Shortcuts use ⌘ instead of Ctrl. Replace is ⌥⌘F because ⌘H hides the app.
- Find and replace use the macOS find bar instead of separate dialogs.
- Tabs are native macOS window tabs. New documents default to LF line endings.
- Closing the last tab with ⌘W keeps the app running (closing the last window with the close button quits).

## Structure

- `Sources/NotepadCore`: logic independent of the UI, such as encoding detection and conversion, line endings, line and column math, time/date strings, zoom steps, temporary titles, font dialog parsing, and the session model and store. Tested in `Tests/NotepadCoreTests`.
- `Sources/NotNotepad`: the AppKit app, with `TextDocument` (NSDocument), `EditorViewController` (TextKit 1 text view), `StatusBarView`, `FontDialog`, `MainMenu`, `AppDelegate` and `SessionManager` (saves and restores the session).
- `Resources/Info.plist`, `scripts/build-app.sh`, `scripts/install.sh`, `scripts/release.sh`: the `.app` bundle, its build, installation and release.
- `scripts/make-icon.swift`: draws the app icon in code and builds `Resources/AppIcon.icns` (`swift scripts/make-icon.swift Resources`). The artwork fills the canvas edge to edge so macOS 26 does not put it in a gray container; the system applies the rounded corners.

## Trademarks

Not Notepad is an independent project, not affiliated with Microsoft. Windows and Windows Notepad are trademarks of Microsoft Corporation.
