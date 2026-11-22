#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
swift build -c release
app=build/toggle-ex-displays.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/toggle-ex-displays" "$app/Contents/MacOS/toggle-ex-displays"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$app"
echo "$app"
