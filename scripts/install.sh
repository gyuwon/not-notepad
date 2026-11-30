#!/bin/bash
# Builds Not Notepad (ad-hoc signed) and installs it into /Applications, then opens it.
# Usage: scripts/install.sh [destination-dir]   (default: /Applications)
# A running copy is quit first; it saves its session, so open tabs come back.
set -euo pipefail
cd "$(dirname "$0")/.."

app_name="Not Notepad.app"
bundle_id="io.github.gyuwon.notnotepad"
dest_dir="${1:-/Applications}"
target="$dest_dir/$app_name"

scripts/build-app.sh release

if pgrep -xq NotNotepad; then
    echo "Quitting the running Not Notepad…"
    osascript -e "tell application id \"$bundle_id\" to quit" >/dev/null
    for _ in $(seq 50); do
        pgrep -xq NotNotepad || break
        sleep 0.2
    done
    if pgrep -xq NotNotepad; then
        echo "Not Notepad did not quit; close it and run this again." >&2
        exit 1
    fi
fi

mkdir -p "$dest_dir"
# Replace the whole bundle so no files from an older build are left behind.
rm -rf "$target"
ditto "build/$app_name" "$target"
codesign --verify "$target"

echo "Installed $target"
open "$target"
