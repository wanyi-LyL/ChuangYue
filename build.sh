#!/bin/sh
set -eu
cd "$(dirname "$0")"
build="${1:-build}"
app="$build/窗跃.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
cp AppIcon.icns "$app/Contents/Resources/"
for arch in arm64 x86_64; do
  xcrun swiftc -O -target "$arch-apple-macos13.0" ./*.swift -o "$build/ChuangYue-$arch"
done
xcrun lipo -create "$build/ChuangYue-arm64" "$build/ChuangYue-x86_64" -output "$app/Contents/MacOS/窗跃"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --all-architectures --strict --verbose=2 "$app"
/usr/bin/file "$app/Contents/MacOS/窗跃"
