// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "ARGOClipSearch",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "ARGOClipSearch", targets: ["ARGOClipSearch"]),
        .library(name: "ClipSearchCore", targets: ["ClipSearchCore"])
    ],
    targets: [
        .target(name: "ClipSearchCore"),
        .executableTarget(
            name: "ARGOClipSearch",
            dependencies: ["ClipSearchCore"]
        ),
        .testTarget(
            name: "ClipSearchCoreTests",
            dependencies: ["ClipSearchCore"]
        )
    ]
)
