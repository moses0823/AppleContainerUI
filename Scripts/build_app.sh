#!/bin/zsh
set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
APP="$DIST/AppleContainerUI.app"

cd "$ROOT"
swift build

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp ".build/out/Products/Debug/AppleContainerUI" "$APP/Contents/MacOS/AppleContainerUI"
cp "Sources/AppleContainerUI/Resources/Info.plist" "$APP/Contents/Info.plist"
cp -R "Sources/AppleContainerUI/Resources/en.lproj" "$APP/Contents/Resources/"
cp -R "Sources/AppleContainerUI/Resources/zh-Hant.lproj" "$APP/Contents/Resources/"
chmod +x "$APP/Contents/MacOS/AppleContainerUI"

echo "$APP"
