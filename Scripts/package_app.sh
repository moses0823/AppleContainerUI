mkdir -p dist/dmg

APP_PATH="$PWD/dist/AppleContainerUI.app"
STAGING="$PWD/dist/dmg"

# 複製 App
ditto "$APP_PATH" "$STAGING/AppleContainerUI.app"

# 建立 Applications 捷徑
ln -s /Applications "$STAGING/Applications"

hdiutil create \
  -volname "AppleContainerUI" \
  -srcfolder "$STAGING" \
  -ov \
  -format UDZO \
  dist/AppleContainerUI.dmg