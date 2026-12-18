// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WorkToolsCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v13),
    ],
    products: [
        .library(name: "WorkToolsCore", targets: ["WorkToolsCore"]),
    ],
    targets: [
        .target(name: "WorkToolsCore"),
        .testTarget(name: "WorkToolsCoreTests", dependencies: ["WorkToolsCore"]),
    ]
)
