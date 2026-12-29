// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DigitPad",
    defaultLocalization: "en",
    platforms: [.iOS(.v16), .macOS(.v13), .watchOS(.v9), .visionOS(.v1)],
    products: [
        .library(name: "DigitPad", targets: ["DigitPad"]),
        .library(name: "DigitPadKana", targets: ["DigitPadKana"])
    ],
    targets: [
        .target(name: "DigitPad", resources: [.process("Resources")]),
        .target(name: "DigitPadKana", dependencies: ["DigitPad"], resources: [.process("Resources")]),
        .testTarget(name: "DigitPadTests", dependencies: ["DigitPad"]),
        .testTarget(name: "DigitPadKanaTests", dependencies: ["DigitPadKana"])
    ]
)
