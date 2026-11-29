#!/bin/zsh
set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
APP="$DIST/AppleContainerUI.app"
ICON="$ROOT/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.icon"
ICON_INFO="$ROOT/.build/AppIcon-Info.plist"

cd "$ROOT"
swift build

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp ".build/out/Products/Debug/AppleContainerUI" "$APP/Contents/MacOS/AppleContainerUI"
cp "Sources/AppleContainerUI/Resources/Info.plist" "$APP/Contents/Info.plist"
cp -R "Sources/AppleContainerUI/Resources/en.lproj" "$APP/Contents/Resources/"
cp -R "Sources/AppleContainerUI/Resources/zh-Hant.lproj" "$APP/Contents/Resources/"
cp "Resources/MenuBar/container-logo-flat-white.pdf" "$APP/Contents/Resources/"
xcrun actool "$ICON" \
    --compile "$APP/Contents/Resources" \
    --platform macosx \
    --minimum-deployment-target 13.0 \
    --app-icon AppIcon \
    --output-partial-info-plist "$ICON_INFO" \
    --output-format human-readable-text
/usr/libexec/PlistBuddy -c "Merge '$ICON_INFO'" "$APP/Contents/Info.plist"
chmod +x "$APP/Contents/MacOS/AppleContainerUI"

echo "$APP"

echo "./Scripts/package_app.sh to package the app into a DMG."
