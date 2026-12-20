# 办公常用工具 · iOS 版

WorkToolsMac（macOS/Windows Electron 版）的 iOS 原生移植版，SwiftUI 实现。

## 现状

- **UI 设计**：Stitch 项目「办公常用工具 iOS 版」（projectId `16201920599506923031`），11 个屏幕
- **设计规格**：[`docs/DESIGN-SPEC.md`](docs/DESIGN-SPEC.md)
- **代码**：11 个屏幕已全部实现（SwiftUI，31 个源文件 + `WorkToolsCore` 可移植包）
- **装到自己的 iPhone 上**：[`docs/RUN-ON-IPHONE.md`](docs/RUN-ON-IPHONE.md)
  （有 Mac 走 Xcode；只有 Windows 走 CI 出 ipa + Sideloadly）
- **最低系统版本**：**iOS 14.0**（目标机 iPhone 11 / iOS 14.2）。
  iOS 15/16/17 才有的 SwiftUI API 都做了降级，收口在
  [`App/Sources/DesignSystem/Compat.swift`](App/Sources/DesignSystem/Compat.swift)
- **Mac 上有 AI Agent？** 用 [`docs/MAC-AGENT-RUNBOOK.md`](docs/MAC-AGENT-RUNBOOK.md)
  —— 分 Phase 的操作手册 + `tools/mac-preflight.sh` / `tools/mac-install.sh` 两个脚本
- **验证**：
  - `WorkToolsCore` 的纯逻辑 → `swift test`（CI 的 `ubuntu-24.04` job）
  - App 层编译 → `xcodebuild build`（CI 的 `macos-15` job）
  - App 层**运行时** → `xcodebuild test` 在模拟器上真跑一遍 UI 冒烟测试
    （CI 的 `macos-15` job，artifact `ui-screenshots` 里有每个页面的截图）
  - App 层**真机包** → `xcodebuild build -destination 'generic/platform=iOS'` 打成 ipa，
    并用 `tools/check_ipa.py` 验架构确实是 arm64
    （CI 的 `macos-15` job，artifact `ios-ipa`）

### 还没做的

- 识别模型的下载**断点续传**（当前是「下不完就整个重下」，并且会按字节数校验，
  对不上会删掉让你重来）

## 目录

```
docs/DESIGN-SPEC.md     设计规格（颜色/尺寸/每个页面的控件清单）
                        + 产品逻辑（本地表存储模型、选文件双来源）
                        + Mac 版功能对照表 + iOS 平台差异清单
design/html/*.html      Stitch 导出的权威实现参考
design/screens/*.png    Stitch 导出的截图
design/prompts/*.txt    生成每个屏幕用的 Stitch prompt
tools/                  Stitch MCP 客户端脚本（本机 MCP 连接超时时的直连兜底）
                        + gen-project.sh / run-ui-tests.sh / test-core.sh
```

### 构建与验证脚本

| 脚本 | 干什么 |
|---|---|
| `tools/gen-project.sh` | `xcodegen generate` —— `project.yml` 是唯一事实来源，`.xcodeproj` 不入 git |
| `tools/run-ui-tests.sh` | 在模拟器上真跑一遍 App，导出截图到 `build/screenshots`（CI 里叫 `ui-screenshots`） |
| `tools/build-device.sh` | 编真机版并打成 `build/WorkToolsIOS.ipa`（未签名，用 Sideloadly 签） |
| `tools/check_ipa.py` | 验 ipa 确实是 **arm64 真机版**（Windows 上就能跑，纯 Python） |
| `tools/selftest-check-ipa.py` | 上面那个工具的自测 |
| `tools/make-appicon.py` | 生成 App 图标（纯 Python，不依赖 PIL/numpy） |
| `tools/test-core.sh` | 把 `WorkToolsCore` 同步到一台 Linux 机器上跑 `swift test` |

## 11 个屏幕

| # | 屏幕 | 说明 |
|---|---|---|
| 01 | 首页 | 5 个工具入口 |
| 02 | PDF 加水印 · 空状态 | 选择 PDF（仅「文件」来源） |
| 03 | PDF 加水印 | 预览 + 水印内容 + 排列 + 页面范围 |
| 04 | PDF 转图片 PDF | 预览 + 开始转换 |
| 05 | PDF 压缩 | 原文件信息 + 目标大小 |
| 06 | 视频转音频 · 空状态 | 选择文件（图库 / 文件 双来源） |
| 07 | 视频转音频 | 文件 + 音质预设 + 输出位置 + 转换/导出 |
| 08 | 音视频文案提取 | 模型状态 + 术语表 + 文件 + 开始提取/历史 |
| 09 | 文案提取结果 | 提取完成 + 保存/分享 + 文稿预览（高亮可替换）+ 历史 |
| 10 | 历史文案 | 搜索 + 列表（左滑单条删）+ 清空 |
| 11 | 设置 | 数字规范化 / 默认音质 / 模型 / 术语表 / 关于 |

## tools/ 说明

`mcp__stitch__*` 在部分会话里连不上（30s 超时）。`tools/stitch-mcp.cjs` 用同一套
DNS 补丁 + API key 直连 Stitch 的 MCP 端点，功能等价：

```bash
node tools/stitch-mcp.cjs tools/list
node tools/stitch-mcp.cjs call '{"name":"list_screens","arguments":{"projectId":"16201920599506923031"}}'
```

`tools/stitch-batch.cjs` 按顺序批量执行（**必须串行** —— Stitch 的生成接口并发调用会导致
屏幕建好却不落到画布上）。
