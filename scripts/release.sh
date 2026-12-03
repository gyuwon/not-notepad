#!/bin/bash
# Releases a version: tags HEAD of main, builds a universal app, and publishes
# a GitHub Release with the app in a disk image and the version's CHANGELOG.md
# notes.
# Usage: scripts/release.sh 0.2.0
set -euo pipefail
cd "$(dirname "$0")/.."

version="${1:-}"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Usage: scripts/release.sh <major.minor.patch>" >&2
    exit 2
fi
tag="v$version"
dmg="build/Not-Notepad-$version.dmg"

fail() { echo "$1" >&2; exit 1; }

# Release only what is on origin/main, so the tag points at a published commit.
[[ -z "$(git status --porcelain)" ]] || fail "Commit or discard local changes first."
git fetch --quiet origin main --tags
[[ "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ]] \
    || fail "HEAD is not origin/main; push or pull first."
! git rev-parse --quiet --verify "refs/tags/$tag" >/dev/null || fail "$tag already exists."

# The notes are the lines under "## [x.y.z]" up to the next "## " heading.
notes="$(awk -v v="$version" '
    index($0, "## [" v "]") == 1 { found = 1; next }
    found && /^## / { exit }
    found { print }
' CHANGELOG.md)"
[[ -n "${notes//[[:space:]]/}" ]] || fail "Add a \"## [$version]\" section to CHANGELOG.md first."

echo "Release notes for $tag:"
echo "$notes"
read -r -p "Tag $(git rev-parse --short HEAD) as $tag and publish the release? [y/N] " answer
[[ "$answer" == [yY] ]] || fail "Cancelled."

git tag -a "$tag" -m "Not Notepad $version"
# Drop the local tag if anything fails before it is pushed, so the release can be rerun.
trap 'git tag -d "$tag" >/dev/null' ERR
scripts/build-app.sh release --universal
scripts/make-dmg.sh "$dmg" "Not Notepad $version"

git push origin "$tag"
trap - ERR

install_note="
---
**Install**: open the disk image and drag \`Not Notepad\` onto \`Applications\`. The app is ad-hoc signed, not notarized, so macOS blocks the first launch: open it, then choose **Open Anyway** in System Settings > Privacy & Security. Requires macOS 14 or later (Apple silicon or Intel)."
gh release create "$tag" "$dmg" --title "Not Notepad $version" --notes "$notes$install_note"
