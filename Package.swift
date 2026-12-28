// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DigitPad",
    platforms: [.iOS(.v16), .macOS(.v13), .watchOS(.v9), .visionOS(.v1)],
    products: [.library(name: "DigitPad", targets: ["DigitPad"])],
    targets: [
        .target(name: "DigitPad"),
        .testTarget(name: "DigitPadTests", dependencies: ["DigitPad"])
    ]
)
