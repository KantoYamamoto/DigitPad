// swift-tools-version: 6.0
import PackageDescription

// Build the example as a separate app-facing module using only DigitPad's public API.
let package = Package(
    name: "DigitPadExample",
    platforms: [.iOS(.v16), .macOS(.v13), .watchOS(.v9), .visionOS(.v1)],
    dependencies: [.package(name: "DigitPad", path: "..")],
    targets: [
        .target(
            name: "DigitPadExample",
            dependencies: [
                .product(name: "DigitPad", package: "DigitPad"),
                .product(name: "DigitPadKana", package: "DigitPad")
            ],
            path: ".",
            sources: ["DigitEntry.swift", "CharacterEntry.swift"]
        )
    ]
)
