# AppleContainerUI

<p align="center">
  <img src="README_assets/app-icon.png" alt="AppleContainerUI app icon" width="160">
</p>

<p align="center">
  A native SwiftUI app for managing Apple Container on macOS
  ·
  <a href="README.md">繁體中文</a>
</p>

AppleContainerUI provides a native macOS interface for viewing and managing an Apple Container runtime.

## Features

- **Overview:** See containers, images, volumes, and runtime resource usage.
- **Container management:** Inspect status, start or stop containers, rename or delete them, view logs, and create containers.
- **Images:** Browse local images and pull images.
- **Runtime tools:** View volumes and networks, inspect logs, and use host or container terminals.
- **Menu bar background mode:** Check container status from the macOS menu bar. Background updates continue after the main window is closed.
- **Bilingual UI:** Traditional Chinese and English. Choose **System Default**, **English**, or **Traditional Chinese** in **Settings → Language**.
- **Updates:** Compare versions using `x.y.z` Git tags. If a newer tag has a GitHub Release with a DMG asset, the app downloads it to Downloads and attempts to open it. Installation remains a manual step.
- **About page:** Displays the app icon, version, and project link.

## Requirements

- macOS 13 or later.
- Apple Container CLI installed and working. The app currently invokes `/usr/local/bin/container`; it cannot connect if the CLI is installed at a different path.
- Swift 6.4 toolchain and Xcode are required to build and package the app (packaging uses `actool`). See the [Apple Container project](https://github.com/apple/container) for the runtime's compatibility requirements.

## Build and test

From the project root:

```bash
swift build
swift test
```

Build and launch the app:

```bash
./Scripts/build_app.sh
open dist/AppleContainerUI.app
```

Create a DMG:

```bash
./Scripts/package_app.sh
```

The resulting disk image is `dist/AppleContainerUI.dmg`.

## Publishing an update

1. Set `CFBundleShortVersionString` in [Info.plist](Sources/AppleContainerUI/Resources/Info.plist) to a three-part version, for example `1.2.0`.
2. Create a Git tag with the same version, such as `1.2.0`, and create a GitHub Release for that tag.
3. Attach the release `.dmg` to the GitHub Release.

The updater compares tag components numerically, so `1.10.0` is newer than `1.9.0`. `CFBundleVersion` is a separate build number and is not used for update comparisons.

## Project

- GitHub: [moses0823/AppleContainerUI](https://github.com/moses0823/AppleContainerUI)
- Copyright © moses0823
