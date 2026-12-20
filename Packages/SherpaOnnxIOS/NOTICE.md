# NOTICE

本目录下的 `Sources/SherpaOnnx/SherpaOnnx.swift` 与 `LICENSE` 是从上游
[csukuangfj/sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) 原样 vendored 过来的。

- 原始路径：`swift-api-examples/SherpaOnnx.swift`
- 版权：Copyright (c) 2023 Xiaomi Corporation
- 许可证：Apache License 2.0（见同目录 `LICENSE`）

vendored 的原因不是功能改动，而是**清单底座**：上游 `Package.swift` 写死
`platforms: [.iOS(.v15)]`，会让「deployment target < 15.0」的 App 直接解析失败。
本目录把底座降到 `.iOS(.v13)`，二进制本体（URL / checksum）与上游逐字一致。

上游仓库许可证副本：<https://github.com/k2-fsa/sherpa-onnx/blob/xcframework/LICENSE>
