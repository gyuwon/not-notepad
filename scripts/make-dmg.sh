#!/bin/bash
# Packs build/Not Notepad.app into a disk image with a shortcut to
# /Applications, so it installs by dragging the app onto the shortcut.
# Usage: scripts/make-dmg.sh <output.dmg> [volume name]
set -euo pipefail
cd "$(dirname "$0")/.."

dmg="${1:?Usage: scripts/make-dmg.sh <output.dmg> [volume name]}"
volume="${2:-Not Notepad}"
app="build/Not Notepad.app"
[[ -d "$app" ]] || { echo "Build $app first (scripts/build-app.sh)." >&2; exit 1; }

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
ditto "$app" "$staging/Not Notepad.app"
ln -s /Applications "$staging/Applications"

rm -f "$dmg"
hdiutil create -quiet -volname "$volume" -srcfolder "$staging" -fs HFS+ -format UDZO "$dmg"
echo "Created $dmg"
