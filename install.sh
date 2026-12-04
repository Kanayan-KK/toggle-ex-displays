#!/bin/bash
# GitHub の Releases から、組み立て済みの toggle-ex-displays.app を取ってきて ~/Applications に入れる。
set -euo pipefail
repo="Kanayan-KK/toggle-ex-displays"
url="https://github.com/$repo/releases/latest/download/toggle-ex-displays.zip"
dest="$HOME/Applications"
app="$dest/toggle-ex-displays.app"

if [[ "$(uname -m)" != "arm64" ]]; then
  echo "Apple シリコンの Mac でだけ動きます。" >&2
  exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
echo "ダウンロードしています: $url"
curl -fsSL "$url" -o "$work/app.zip"
ditto -x -k "$work/app.zip" "$work"
mkdir -p "$dest"
rm -rf "$app"
mv "$work/toggle-ex-displays.app" "$app"
echo "入れました: $app"
