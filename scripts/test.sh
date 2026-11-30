#!/bin/bash
# Runs the tests. With only the Command Line Tools installed, SwiftPM sometimes
# fails to find the swift-testing macro plugin, so pass its path explicitly.
set -euo pipefail
cd "$(dirname "$0")/.."

plugins="$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
if [[ -d "$plugins" ]]; then
    exec swift test -Xswiftc -plugin-path -Xswiftc "$plugins" "$@"
fi
exec swift test "$@"
