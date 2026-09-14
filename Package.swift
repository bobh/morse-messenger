// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MorseCorrectness",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(name: "MorseCore", targets: ["MorseCore"])
    ],
    targets: [
        .target(name: "MorseCore", path: "Shared"),
        .testTarget(
            name: "MorseCoreTests",
            dependencies: ["MorseCore"],
            path: "Tests/MorseCoreTests"
        )
    ]
)
