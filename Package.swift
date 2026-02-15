// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "TranslationApp",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "TranslationApp", targets: ["TranslationApp"])
    ],
    targets: [
        .executableTarget(
            name: "TranslationApp",
            path: "Sources/TranslationApp"
        ),
        .testTarget(
            name: "TranslationAppTests",
            dependencies: ["TranslationApp"],
            path: "Tests/TranslationAppTests"
        )
    ]
)
