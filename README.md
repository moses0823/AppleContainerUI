# AppleContainerUI

<p align="center">
  <img src="README_assets/app-icon.png" alt="AppleContainerUI App Icon" width="160">
</p>

<p align="center">
  原生 SwiftUI macOS Apple Container 管理工具
  ·
  <a href="README_EN.md">English</a>
</p>

AppleContainerUI 以原生 SwiftUI 打造，提供清晰的介面來檢視及管理 Apple Container 執行環境。

## 功能

- **總覽**：查看容器、映像檔、儲存區與執行環境資源使用情況。
- **容器管理**：檢視容器狀態、啟動／停止、重新命名、刪除、查看日誌及建立容器。
- **映像檔**：檢視本機映像檔並拉取映像。
- **執行環境工具**：查看 Volume 與 Network、檢視日誌，並使用主機或容器終端機。
- **狀態列背景運作**：從 macOS 狀態列查看容器狀態；關閉主視窗後，背景仍會持續更新。
- **雙語介面**：支援繁體中文與英文，可在「Settings／設定 → Language／語言」選擇「System Default／系統預設」、「English」或「Traditional Chinese／繁體中文」。
- **版本更新**：以 `x.y.z` 格式的 Git tag 比較版本；新版本的 GitHub Release 若附有 DMG，App 會下載至「下載項目」並嘗試開啟，安裝仍由使用者手動完成。
- **About 頁面**：顯示 App 圖示、版本與專案連結。

## 系統需求

- macOS 13 或以上版本。
- 已安裝並可使用 Apple Container CLI。App 目前會呼叫 `/usr/local/bin/container`；若 CLI 不在此路徑，App 將無法連線。
- 建置與封裝需要 Swift 6.4 工具鏈及 Xcode（封裝時會使用 `actool`）。Apple Container 執行環境本身的相容性需求，請以 [Apple Container 專案](https://github.com/apple/container)說明為準。

## 建置與測試

在專案根目錄執行：

```bash
swift build
swift test
```

建立並啟動 App：

```bash
./Scripts/build_app.sh
open dist/AppleContainerUI.app
```

建立 DMG：

```bash
./Scripts/package_app.sh
```

封裝完成後，DMG 位於 `dist/AppleContainerUI.dmg`。

## 發佈更新

1. 在 [Info.plist](Sources/AppleContainerUI/Resources/Info.plist) 將 `CFBundleShortVersionString` 設為三段式版本，例如 `1.2.0`。
2. 建立同名 Git tag，例如 `1.2.0`，並為該 tag 建立 GitHub Release。
3. 將發佈用的 `.dmg` 加到該 Release。

更新檢查會依數字版本比較 tag（例如 `1.10.0` 會高於 `1.9.0`）。`CFBundleVersion` 是獨立的 build number，不用於更新版本比較。

## 專案

- GitHub：[moses0823/AppleContainerUI](https://github.com/moses0823/AppleContainerUI)
- Copyright © moses0823
