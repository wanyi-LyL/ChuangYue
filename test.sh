#!/bin/sh
set -eu
cd "$(dirname "$0")"
temp=$(mktemp -d)
trap 'rm -f "$temp/SwipeTests"; rmdir "$temp"' EXIT
xcrun swiftc -D WINDOWSWIPE_TESTS main.swift Dock.swift Swipe.swift Tests/SwipeTests.swift -o "$temp/SwipeTests"
"$temp/SwipeTests"
