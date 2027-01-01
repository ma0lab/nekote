#!/bin/bash
# Resources/AppIcon.svg から AppIcon.icns を作る。rsvg-convert（brew install librsvg）を使う。
# 小さいサイズでは線が消えないように、太くする。
set -euo pipefail

cd "$(dirname "$0")/../Resources"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
set_dir="$work/AppIcon.iconset"
mkdir "$set_dir"

render() { # 実際の大きさ 線の太さ ファイル名
    sed "s/stroke-width=\"1.8\"/stroke-width=\"$2\"/" AppIcon.svg | rsvg-convert -w "$1" -h "$1" -o "$set_dir/$3"
}
render 16 4.8 icon_16x16.png
render 32 4 icon_16x16@2x.png
render 32 4 icon_32x32.png
render 64 2.8 icon_32x32@2x.png
render 128 2.2 icon_128x128.png
render 256 1.8 icon_128x128@2x.png
render 256 1.8 icon_256x256.png
render 512 1.8 icon_256x256@2x.png
render 512 1.8 icon_512x512.png
render 1024 1.8 icon_512x512@2x.png

iconutil -c icns "$set_dir" -o AppIcon.icns
echo "✓ Resources/AppIcon.icns"
