#!/bin/bash
# Builds "Not Notepad.app" into ./build.
# Usage: scripts/build-app.sh [debug|release] [--universal]
#
# The version comes from git: on a tag such as v0.2.0 it is "0.2.0"; after it,
# "0.2.0-3-gabc1234" (commits since the tag and the commit), with "-dirty" for
# uncommitted changes. The build number is the number of commits on HEAD.
set -euo pipefail
cd "$(dirname "$0")/.."

config="release"
arch_flags=()
for arg in "$@"; do
    case "$arg" in
        debug|release) config="$arg" ;;
        --universal) arch_flags=(--arch arm64 --arch x86_64) ;;
        *) echo "Unknown argument: $arg" >&2; exit 2 ;;
    esac
done

swift build -c "$config" ${arch_flags[@]+"${arch_flags[@]}"}
bin_path="$(swift build -c "$config" ${arch_flags[@]+"${arch_flags[@]}"} --show-bin-path)"

app="build/Not Notepad.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_path/NotNotepad" "$app/Contents/MacOS/NotNotepad"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"

# Stamp the version from git; without git history, Info.plist's values stay.
if version="$(git describe --tags --match 'v[0-9]*' --dirty 2>/dev/null)"; then
    version="${version#v}"
    build="$(git rev-list --count HEAD)"
    /usr/libexec/PlistBuddy \
        -c "Set :CFBundleShortVersionString $version" \
        -c "Set :CFBundleVersion $build" \
        "$app/Contents/Info.plist"
fi

codesign --force --sign - "$app" >/dev/null

short="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
echo "Built $app ($short)"
