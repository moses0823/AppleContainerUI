// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "AppleContainerUI",
    platforms: [
        .macOS(.v13),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .executableTarget(
            name: "AppleContainerUI",
            exclude: ["Resources/Info.plist"],
            resources: [
                .copy("Resources/en.lproj"),
                .copy("Resources/zh-Hant.lproj"),
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        ),
        .testTarget(
            name: "AppleContainerUITests",
            dependencies: ["AppleContainerUI"],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        ),
    ]
)
