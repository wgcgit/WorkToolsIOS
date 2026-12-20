// swift-tools-version: 5.9
import Foundation
import PackageDescription

// 这是一个「本地镜像」包，存在的唯一原因：上游 `k2-fsa/sherpa-onnx` 与 `csukuangfj/onnxruntime-libs`
// 的清单里写死了 `platforms: [.iOS(.v15)]`。SwiftPM 会把这条当成硬约束：
// 一旦 App 的 deployment target 低于 15.0，依赖解析就直接报
//   "the product 'sherpa-onnx' requires minimum platform version 15.0 for the iOS platform"
//
// 但实测两个预编译产物真正的最低系统版本都是 **iOS 13.0**（xcframework 的 Info.plist 里
// `MinimumOSVersion = 13.0`，每个 Mach-O 目标文件的 LC_BUILD_VERSION 也是 minos=13.0）。
// 上游那个 .v15 只是保守声明，不是二进制本身的限制。
//
// 所以这里把同样的二进制原样接进来，只是把清单底座降到 .iOS(.v13)：
//   - 二进制 URL 与 checksum 与上游逐字一致（可用 tools/fetch-asr-binaries.sh 校验）；
//   - Swift 包装层 SherpaOnnx.swift 原样 vendored（Apache-2.0，见 LICENSE / NOTICE.md）；
//   - 支持「本地已下载」的形态：本机访问不了 github.com 时，先跑 fetch 脚本把 xcframework
//     放到 Vendor/ 下，清单会自动改用本地路径，不再走网络。

let sherpaIOSZip = "https://github.com/k2-fsa/sherpa-onnx/releases/download/xcframework/sherpa-onnx-v2.0.4-ios-static.xcframework.zip"
let sherpaIOSChecksum = "4a4e58ea56acfb240003cb2fcf15c88117b3afbc75e779ab7fa12c7a005c8979"
let sherpaIOSName = "sherpa-onnx-v2.0.4-ios-static.xcframework"

let ortIOSZip = "https://github.com/csukuangfj/onnxruntime-libs/releases/download/v1.28.2/onnxruntime-ios-static-xcframework-1.28.2.xcframework.zip"
let ortIOSChecksum = "2c2299acbb461d26d4bac4bc85985d40e7c7177ed6072703ae0846d88b0b4599"
let ortIOSName = "onnxruntime-ios-static-xcframework-1.28.2.xcframework"

/// `Vendor/<name>` 里已经有解压好的 xcframework 就用本地，否则回落到远端 URL。
func vendoredXCFrameworkPath(_ name: String) -> String? {
    let vendor = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("Vendor", isDirectory: true)
        .appendingPathComponent(name, isDirectory: true)
    guard FileManager.default.fileExists(atPath: vendor.path) else { return nil }
    return vendor.path
}

func binaryTarget(name: String, remoteName: String, url: String, checksum: String) -> Target {
    if let local = vendoredXCFrameworkPath(remoteName) {
        return .binaryTarget(name: name, path: local)
    }
    return .binaryTarget(name: name, url: url, checksum: checksum)
}

let package = Package(
    name: "sherpa-onnx",
    platforms: [
        .iOS(.v13),
        .macOS(.v10_15),
    ],
    products: [
        .library(name: "sherpa-onnx", targets: ["SherpaOnnx"]),
    ],
    targets: [
        binaryTarget(
            name: "SherpaOnnxIOS",
            remoteName: sherpaIOSName,
            url: sherpaIOSZip,
            checksum: sherpaIOSChecksum
        ),
        binaryTarget(
            name: "OnnxruntimeIOS",
            remoteName: ortIOSName,
            url: ortIOSZip,
            checksum: ortIOSChecksum
        ),
        // 上游是 .target(name: "SherpaOnnx", path: "swift-api-examples", sources: ["SherpaOnnx.swift"])，
        // 这里等价：只取那一个 Swift 文件当源。
        .target(
            name: "SherpaOnnx",
            dependencies: ["SherpaOnnxIOS", "OnnxruntimeIOS"],
            path: "Sources/SherpaOnnx",
            linkerSettings: [
                // 与上游 onnxruntime-libs 的 OnnxRuntimeKit 保持一致：ORT 静态库引用了
                // CoreML / CoreFoundation 的符号。
                .linkedFramework("CoreFoundation"),
                .linkedFramework("Foundation"),
                .linkedFramework("CoreML"),
                .linkedLibrary("c++"),
            ]
        ),
    ]
)
