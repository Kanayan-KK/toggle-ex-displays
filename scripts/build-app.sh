#!/bin/sh
# toggle-ex-displays.app を build/ に作る。
# 引数に release を付けると、配布用の zip を build/ に作る。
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
if [ "${1:-}" = "release" ]; then
  zip=build/toggle-ex-displays.zip
  rm -f "$zip"
  ditto -c -k --keepParent "$app" "$zip"
  echo "$zip"
fi
