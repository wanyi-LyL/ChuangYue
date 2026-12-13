#!/bin/sh
set -eu
cd "$(dirname "$0")"
build="${1:-build}"
app="$build/WindowSwipe.app"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/Info.plist"
for arch in arm64 x86_64; do
  xcrun swiftc -O -target "$arch-apple-macos13.0" main.swift Dock.swift Swipe.swift -o "$build/WindowSwipe-$arch"
done
xcrun lipo -create "$build/WindowSwipe-arm64" "$build/WindowSwipe-x86_64" -output "$app/Contents/MacOS/WindowSwipe"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --all-architectures --strict --verbose=2 "$app"
/usr/bin/file "$app/Contents/MacOS/WindowSwipe"
