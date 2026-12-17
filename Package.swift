// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "AssistantKit",
    // macOS is here so that `swift test` runs the core tests on a Mac without a simulator.
    // The UIKit library builds only for iOS; on macOS it is empty.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "AssistantKitCore", targets: ["AssistantKitCore"]),
        .library(name: "AssistantKit", targets: ["AssistantKit"]),
    ],
    targets: [
        .target(name: "AssistantKitCore"),
        .target(name: "AssistantKit", dependencies: ["AssistantKitCore"]),
        .testTarget(name: "AssistantKitCoreTests", dependencies: ["AssistantKitCore"]),
        .testTarget(name: "AssistantKitTests", dependencies: ["AssistantKit"]),
    ]
)
