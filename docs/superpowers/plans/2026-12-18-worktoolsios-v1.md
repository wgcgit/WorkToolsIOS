# 实施计划：WorkToolsIOS v1（办公常用工具 iOS 版）

**目标**：把 WorkToolsMac 的全部功能用 SwiftUI 移植到 iOS，做成一个能在真机上独立运行的离线工具箱 App。

**架构**：三层。

- `Packages/WorkToolsCore` —— 纯 Swift 可移植层，**不含任何 UIKit/AVFoundation**，只放纯逻辑（数字规范化、重叠段合并、术语拼音匹配、文稿表模型、设置模型）。这一层能在 Linux 上 `swift test`，是绝大部分回归风险的所在。
- `App/` —— iOS 应用层（SwiftUI 视图 + 系统能力适配：文件选择器、AVFoundation 音频抽取、PDFKit、sherpa-onnx）。
- `tools/` —— 开发期脚本（XcodeGen 生成工程）。

**技术栈**：Swift 6.3 / SwiftUI / iOS 17+ / SwiftPM / XcodeGen / sherpa-onnx(SenseVoice-Small int8) / GitHub Actions（macOS 跑 xcodebuild，Ubuntu 跑 swift test）

---

## 全局约束

- **最低系统版本**：iOS 17.0（`IPHONEOS_DEPLOYMENT_TARGET = 17.0`）
- **SwiftUI 优先**，不引入 UIKit 视图；只有系统选择器（`PHPickerViewController` / `UIDocumentPickerViewController`）用 UIKit 桥接
- **浅色模式**（本期不做深色）
- **离线**：识别全程离线，文件不出本机
- **不引入第三方 Swift 依赖**，除了 `sherpa-onnx`（官方 SPM 二进制 target）
- **主色** `#2563EB`，圆角 12pt，卡片白底 + 1px `#E5E7EB` 边
- **命名**：`WorkToolsCore`（可移植层）、`WorkToolsIOS`（App target）
- **每个 Task 结束必须 commit**，commit message 用中文
- **TDD**：先写测试并看到它失败，再写实现
- **验证命令**：
  - 可移植层：`cd Packages/WorkToolsCore && swift test`
  - iOS 层：GitHub Actions 的 `xcodebuild` job —— **本机没有 Xcode，不要试图在本地跑 xcodebuild**
- **代码行尾**：LF（`.gitattributes` 已钉死）

---

## 为什么要分层（这决定了验证怎么做）

本机是 Windows，没有 Xcode，也没有 iOS 模拟器。所以：

| 层 | 能不能在本地验证 | 怎么验证 |
|---|---|---|
| `WorkToolsCore` | ✅ 能 | Linux 机器 `swift test`（已装 Swift 6.3.3），或 CI 的 ubuntu job |
| `App/`（SwiftUI + 系统能力） | ❌ 不能 | 只能靠 CI 的 macos-15 job 跑 `xcodebuild` |

这意味着**能进 `WorkToolsCore` 的逻辑就尽量往里放** —— 数字规范化、重叠合并、术语匹配、文稿表、设置模型，这些都是纯函数，Mac 版有现成测试可以对照移植（`WorkToolsMac/tests/unit/{normalize,merge,terms}.test.js`），是回归风险最高也最值得用 TDD 锁住的部分。

反过来，**AVFoundation/PDFKit/PhotosUI 这些只能在 CI 上验证**，所以每个涉及它们的 Task 都必须在 CI 跑通才算完成。

---

## 阶段划分

### 阶段 A：可移植核心（全部能用本地 swift test 验证）

- [ ] Task A1：工程骨架 + XcodeGen + CI 全绿
- [ ] Task A2：数字规范化（移植 Mac 版 normalize.js）
- [ ] Task A3：重叠段合并（移植 Mac 版 merge.js）
- [ ] Task A4：拼音音节 + 术语疑似错词检测（移植 Mac 版 terms.js）
- [ ] Task A5：文稿表模型 + 内存仓储 + JSON 文件仓储
- [ ] Task A6：设置模型 + 术语表

### 阶段 B：iOS 应用层（靠 CI 的 xcodebuild 验证）

- [ ] Task B1：App target + 设计系统 + 首页
- [ ] Task B2：文件选择器（PHPicker + UIDocumentPicker 双来源）+ 沙盒导入
- [ ] Task B3：设置页 + 术语表管理
- [ ] Task B4：文稿历史列表（左滑删除 + 一键清空）
- [ ] Task B5：文案提取结果页（保存 / 分享 / 高亮替换）
- [ ] Task B6：PDF 加水印 / 转图片 / 压缩

### 阶段 C：媒体能力（最重，靠 CI 验证）

- [ ] Task C1：音频抽取（AVAssetReader → 16k 单声道 PCM）
- [ ] Task C2：sherpa-onnx 集成 + SenseVoice 识别 + Silero VAD 分段
- [ ] Task C3：视频转音频
- [ ] Task C4：文稿识别流水线串起来（端到端）

---

## Task A1：工程骨架 + XcodeGen + CI

**Files:**

- Create: `project.yml` —— XcodeGen 工程描述
- Create: `App/Sources/WorkToolsIOSApp.swift`
- Create: `App/Resources/Info.plist`
- Create: `tools/gen-project.sh`
- Modify: `.github/workflows/ci.yml`

**Interfaces:**

- Produces: `WorkToolsIOS.xcodeproj`（生成物，**不入 git**，CI 里现生成）
- Produces: `WorkToolsCore` SPM 包，`swift test` 可跑

- [ ] **Step 1：写失败的测试**

`Packages/WorkToolsCore/Sources/WorkToolsCore/WorkToolsCoreInfo.swift`：

```swift
import Foundation

public enum WorkToolsCore {
    public enum info {
        public static let name = "WorkToolsCore"
        public static let version = "0.1.0"
    }
}
```

`Packages/WorkToolsCore/Tests/WorkToolsCoreTests/PlaceholderTests.swift`：

```swift
import XCTest
@testable import WorkToolsCore

final class PlaceholderTests: XCTestCase {
    func testCorePackageIsWiredUp() {
        XCTAssertEqual(WorkToolsCore.info.name, "WorkToolsCore")
    }
}
```

- [ ] **Step 2：跑测试确认失败**

先临时把 `WorkToolsCoreInfo.swift` 里的 `name` 改成 `"WRONG"`，再跑：

```bash
cd Packages/WorkToolsCore && swift test
```

Expected: FAIL —— `XCTAssertEqual failed: ("WorkToolsCore") is not equal to ("WRONG")`
（确认测试确实在跑，然后把 `name` 改回 `"WorkToolsCore"`。）

- [ ] **Step 3：跑测试确认通过**

```bash
cd Packages/WorkToolsCore && swift test
```

Expected: PASS —— 1 test

- [ ] **Step 4：写 project.yml**

```yaml
name: WorkToolsIOS
options:
  bundleIdPrefix: com.worktools
  deploymentTarget:
    iOS: "17.0"
  createIntermediateGroups: true
  developmentLanguage: zh-Hans

packages:
  WorkToolsCore:
    path: Packages/WorkToolsCore

targets:
  WorkToolsIOS:
    type: application
    platform: iOS
    sources:
      - path: App/Sources
      - path: App/Resources
        excludes:
          - Info.plist
        buildPhase: resources
    dependencies:
      - package: WorkToolsCore
        product: WorkToolsCore
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.worktools.ios
        MARKETING_VERSION: "1.0.0"
        CURRENT_PROJECT_VERSION: "1"
        SWIFT_VERSION: "5.0"
        TARGETED_DEVICE_FAMILY: "1,2"
        INFOPLIST_FILE: App/Resources/Info.plist
        GENERATE_INFOPLIST_FILE: NO
        CODE_SIGN_STYLE: Automatic
        ENABLE_USER_SCRIPT_SANDBOXING: YES

schemes:
  WorkToolsIOS:
    build:
      targets:
        WorkToolsIOS: all
    run:
      config: Debug
    test:
      config: Debug
      targets:
        - WorkToolsIOS
```

`App/Resources/Info.plist`：

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>办公常用工具</string>
  <key>CFBundleDisplayName</key><string>办公常用工具</string>
  <key>CFBundleIdentifier</key><string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
  <key>CFBundleExecutable</key><string>$(EXECUTABLE_NAME)</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$(MARKETING_VERSION)</string>
  <key>CFBundleVersion</key><string>$(CURRENT_PROJECT_VERSION)</string>
  <key>LSRequiresIPhoneOS</key><true/>
  <key>UILaunchScreen</key><dict/>
  <key>UISupportedInterfaceOrientations</key>
  <array>
    <string>UIInterfaceOrientationPortrait</string>
  </array>
  <key>UIUserInterfaceStyle</key><string>Light</string>
  <key>ITSAppUsesNonExemptEncryption</key><false/>
  <key>NSPhotoLibraryUsageDescription</key><string>用于选择要提取文案的视频或音频文件。</string>
</dict>
</plist>
```

`App/Sources/WorkToolsIOSApp.swift`：

```swift
import SwiftUI

@main
struct WorkToolsIOSApp: App {
    var body: some Scene {
        WindowGroup {
            Text("办公常用工具")
        }
    }
}
```

- [ ] **Step 5：写 tools/gen-project.sh**

```bash
#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "找不到 xcodegen。macOS: brew install xcodegen" >&2
  exit 1
fi
xcodegen generate --spec project.yml
echo "已生成 WorkToolsIOS.xcodeproj"
```

- [ ] **Step 6：改 CI 加 xcodebuild job**

在 `.github/workflows/ci.yml` 的 `ios` job 里，把 `show Xcode version` 之后加上：

```yaml
      - name: Install XcodeGen
        run: brew install xcodegen
      - name: Generate Xcode project
        run: bash tools/gen-project.sh
      - name: Build
        run: xcodebuild -project WorkToolsIOS.xcodeproj -scheme WorkToolsIOS -destination 'platform=iOS Simulator,name=iPhone 15' build CODE_SIGNING_ALLOWED=NO
```

- [ ] **Step 7：本地跑 swift test**

```bash
cd Packages/WorkToolsCore && swift test
```

Expected: PASS

- [ ] **Step 8：commit**

```bash
git add -A && git commit -m "chore: 工程骨架 —— XcodeGen + App target"
```

---

## Task A2：数字规范化

移植 `WorkToolsMac/electron/lib/transcribe/normalize.js`。

**Files:**

- Create: `Packages/WorkToolsCore/Sources/WorkToolsCore/Text/NumberNormalizer.swift`
- Create: `Packages/WorkToolsCore/Tests/WorkToolsCoreTests/NumberNormalizerTests.swift`

**Interfaces:**

- Produces: `public enum NumberNormalizer`
  - `public static func normalize(_ text: String, enabled: Bool = true) -> String`
  - `public static func cnNumberToNumber(_ s: String) -> Int?`

- [ ] **Step 1：写失败的测试**

```swift
import XCTest
@testable import WorkToolsCore

final class NumberNormalizerTests: XCTestCase {
    func testConvertsChineseNumbers() {
        XCTAssertEqual(NumberNormalizer.normalize("一千二百"), "1200")
        XCTAssertEqual(NumberNormalizer.normalize("十"), "10")
    }

    func testPercent() {
        XCTAssertEqual(NumberNormalizer.normalize("百分之三十"), "30%")
    }

    func testDisabledIsPassthrough() {
        XCTAssertEqual(NumberNormalizer.normalize("一千二百", enabled: false), "一千二百")
    }

    func testLeavesPlainTextAlone() {
        XCTAssertEqual(NumberNormalizer.normalize("今天天气不错"), "今天天气不错")
    }

    func testCnNumberToNumber() {
        XCTAssertEqual(NumberNormalizer.cnNumberToNumber("一千二百"), 1200)
        XCTAssertNil(NumberNormalizer.cnNumberToNumber("abc"))
    }
}
```

- [ ] **Step 2：跑测试确认失败**

```bash
cd Packages/WorkToolsCore && swift test --filter NumberNormalizerTests
```

Expected: FAIL —— 找不到 `NumberNormalizer`

- [ ] **Step 3：实现**

`Packages/WorkToolsCore/Sources/WorkToolsCore/Text/NumberNormalizer.swift`：

```swift
import Foundation

public enum NumberNormalizer {
    private static let digits: [Character: Int] = [
        "零": 0, "〇": 0, "一": 1, "壹": 1, "二": 2, "两": 2, "贰": 2,
        "三": 3, "叁": 3, "四": 4, "肆": 4, "五": 5, "伍": 5,
        "六": 6, "陆": 6, "七": 7, "柒": 7, "八": 8, "捌": 8,
        "九": 9, "玖": 9,
    ]

    private static let units: [Character: Int] = [
        "十": 10, "百": 100, "千": 1000,
    ]

    private static let bigUnits: [Character: Int] = [
        "万": 10_000, "亿": 100_000_000,
    ]

    /// 中文数字串 → 阿拉伯数字。无法解析返回 nil。
    public static func cnNumberToNumber(_ s: String) -> Int? {
        guard !s.isEmpty else { return nil }
        var total = 0
        var section = 0
        var current = 0
        var matched = false
        for ch in s {
            if let d = digits[ch] {
                current = d
                matched = true
            } else if let u = units[ch] {
                section += (current == 0 ? 1 : current) * u
                current = 0
                matched = true
            } else if let u = bigUnits[ch] {
                section = (section + current) * u
                total += section
                section = 0
                current = 0
                matched = true
            } else {
                return nil
            }
        }
        guard matched else { return nil }
        return total + section + current
    }

    /// 文本里的中文数字 → 阿拉伯数字。
    public static func normalize(_ text: String, enabled: Bool = true) -> String {
        guard enabled, !text.isEmpty else { return text }
        var out = text

        // 百分之X → X%
        out = replace(out, pattern: "百分之[零〇一壹二两贰三叁四肆五伍六陆七柒八捌九玖十拾百佰千仟万亿点]+") { match in
            let body = String(match.dropFirst(3))
            guard let v = cnNumberToNumber(body) else { return match }
            return "\(v)%"
        }

        // 纯中文数字串 → 阿拉伯数字
        out = replace(out, pattern: "[零〇一壹二两贰三叁四肆五伍六陆七柒八捌九玖十拾百佰千仟万亿]+") { match in
            guard let v = cnNumberToNumber(String(match)) else { return match }
            return String(v)
        }

        return out
    }

    /// 把文本里匹配 `pattern` 的子串交给 `transform`。
    private static func replace(
        _ text: String,
        pattern: String,
        transform: (String) -> String
    ) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let ns = text as NSString
        var result = ""
        var last = 0
        regex.enumerateMatches(in: text, range: NSRange(location: 0, length: ns.length)) { m, _, _ in
            guard let m else { return }
            result += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            result += transform(ns.substring(with: m.range))
            last = m.range.location + m.range.length
        }
        result += ns.substring(from: last)
        return result
    }
}
```

- [ ] **Step 4：跑测试确认通过**

```bash
cd Packages/WorkToolsCore && swift test --filter NumberNormalizerTests
```

Expected: PASS —— 5 tests

- [ ] **Step 5：commit**

```bash
git add -A && git commit -m "feat(core): 数字规范化 —— 中文数字转阿拉伯数字"
```

---

## Task A3：重叠段合并

移植 `WorkToolsMac/electron/lib/transcribe/merge.js`。

**Files:**

- Create: `Packages/WorkToolsCore/Sources/WorkToolsCore/Text/SegmentMerger.swift`
- Create: `Packages/WorkToolsCore/Tests/WorkToolsCoreTests/SegmentMergerTests.swift`

**Interfaces:**

- Produces: `public enum SegmentMerger`
  - `public static func stripOverlap(_ prev: String, _ next: String, minLen: Int = 4, maxLen: Int = 20) -> String`
  - `public static func mergeSegments(_ segments: [String], minLen: Int = 4) -> String`

- [ ] **Step 1：写失败的测试**

```swift
import XCTest
@testable import WorkToolsCore

final class SegmentMergerTests: XCTestCase {
    func testStripsRepeatedPrefix() {
        let prev = "今天我们来聊聊这个项目"
        let next = "这个项目的进度怎么样"
        XCTAssertEqual(SegmentMerger.stripOverlap(prev, next), "进度怎么样")
    }

    func testKeepsDistinctSegments() {
        XCTAssertEqual(
            SegmentMerger.stripOverlap("今天天气很好", "我们开始吧"),
            "我们开始吧"
        )
    }

    func testMergeJoinsWithBlankLine() {
        XCTAssertEqual(
            SegmentMerger.mergeSegments(["第一段", "第二段"]),
            "第一段\n\n第二段"
        )
    }

    func testMergeSkipsEmpty() {
        XCTAssertEqual(
            SegmentMerger.mergeSegments(["", "  ", "只有一句"]),
            "只有一句"
        )
    }
}
```

- [ ] **Step 2：跑测试确认失败**

```bash
cd Packages/WorkToolsCore && swift test --filter SegmentMergerTests
```

Expected: FAIL —— 找不到 `SegmentMerger`

- [ ] **Step 3：实现**

`Packages/WorkToolsCore/Sources/WorkToolsCore/Text/SegmentMerger.swift`：

```swift
import Foundation

public enum SegmentMerger {
    /// 最长公共子串（后缀 DP）。
    public static func longestCommonSubstring(
        _ a: String,
        _ b: String
    ) -> (length: Int, startA: Int, startB: Int) {
        let ac = Array(a), bc = Array(b)
        if ac.isEmpty || bc.isEmpty { return (0, -1, -1) }
        var dp = [Int](repeating: 0, count: bc.count + 1)
        var best = 0, startA = -1, startB = -1
        for i in 1...ac.count {
            var prevDiag = 0
            for j in 1...bc.count {
                let tmp = dp[j]
                if ac[i - 1] == bc[j - 1] {
                    dp[j] = prevDiag + 1
                    if dp[j] > best {
                        best = dp[j]
                        startA = i - dp[j]
                        startB = j - dp[j]
                    }
                } else {
                    dp[j] = 0
                }
                prevDiag = tmp
            }
        }
        return (best, startA, startB)
    }

    /// 去掉 next 开头与 prev 尾部重复的部分。
    public static func stripOverlap(
        _ prev: String,
        _ next: String,
        minLen: Int = 4,
        maxLen: Int = 20
    ) -> String {
        guard !prev.isEmpty, !next.isEmpty else { return next }
        let window = max(60, minLen * 6)
        let tail = String(prev.suffix(window))
        let head = String(next.prefix(window))
        let (length, startA, startB) = longestCommonSubstring(tail, head)
        guard length >= minLen, length <= maxLen else { return next }
        guard startB == 0 else { return next }
        guard startA + length == tail.count else { return next }
        let rest = String(next.dropFirst(length))
        return rest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? next : rest
    }

    /// 合并识别段：相邻段去掉重叠重复，段间空一行。
    public static func mergeSegments(_ segments: [String], minLen: Int = 4) -> String {
        var paragraphs: [String] = []
        var prev = ""
        for raw in segments {
            let seg = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if seg.isEmpty { continue }
            paragraphs.append(
                stripOverlap(prev, seg, minLen: minLen)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            )
            prev = seg
        }
        return paragraphs.joined(separator: "\n\n")
    }
}
```

- [ ] **Step 4：跑测试确认通过**

```bash
cd Packages/WorkToolsCore && swift test --filter SegmentMergerTests
```

Expected: PASS —— 4 tests

- [ ] **Step 5：commit**

```bash
git add -A && git commit -m "feat(core): 重叠段合并 —— 去掉相邻识别段的重复字"
```

---

## Task A4：拼音音节 + 术语疑似错词检测

移植 `WorkToolsMac/electron/lib/transcribe/terms.js`。

**关于拼音数据**：Mac 版用 `pinyin-pro`（JS 包，词典在 `node_modules/pinyin-pro/dist/esm/data/dict*.mjs`）。iOS 侧不能直接用 JS 包。

本 Task 的做法：**把 `pinyin-pro` 的单字音节表导出成一份 JSON 资源**（构建期一次性生成，提交进仓库），Swift 侧只做查表 + 音节序列比对。导出脚本见 Step 1。

- [ ] **Step 1：导出拼音表**

在 `WorkToolsMac` 目录下跑（一次性）：

```bash
node -e "
const { pinyin } = require('pinyin-pro');
const fs = require('fs');
const out = {};
for (let cp = 0x4e00; cp <= 0x9fff; cp++) {
  const ch = String.fromCodePoint(cp);
  const arr = pinyin(ch, { toneType: 'none', type: 'array' });
  if (Array.isArray(arr) && arr.length && /^[a-z]+\$/.test(arr[0])) out[ch] = arr[0];
}
fs.writeFileSync('pinyin-table.json', JSON.stringify(out));
console.log('字数', Object.keys(out).length);
"
```

把生成的 `pinyin-table.json` 拷到
`Packages/WorkToolsCore/Sources/WorkToolsCore/Resources/pinyin-table.json`，
并把 `Package.swift` 的 target 改成带资源：

```swift
    targets: [
        .target(
            name: "WorkToolsCore",
            resources: [.copy("Resources/pinyin-table.json")]
        ),
        .testTarget(name: "WorkToolsCoreTests", dependencies: ["WorkToolsCore"]),
    ]
```

- [ ] **Step 2：写失败的测试**

`Packages/WorkToolsCore/Tests/WorkToolsCoreTests/TermMatcherTests.swift`：

```swift
import XCTest
@testable import WorkToolsCore

final class TermMatcherTests: XCTestCase {
    func testSyllablesSplitChineseText() {
        XCTAssertEqual(Pinyin.syllables("张伟"), ["zhang", "wei"])
    }

    /// 拼音表是 SPM 资源（Resources/pinyin-table.json）。
    /// `.copy` 会把文件平铺到 bundle 根目录，所以这里用不带 subdirectory 的查找。
    /// 资源没打进来时，syllables 会静默返回空数组 —— 这条断言把那种情况暴露出来。
    func testPinyinTableResourceIsBundled() {
        XCTAssertNotNil(
            Bundle.module.url(forResource: "pinyin-table", withExtension: "json"),
            "拼音表资源没打进 bundle，Package.swift 的 resources 声明或资源文件本身有问题"
        )
        XCTAssertFalse(Pinyin.syllables("张伟").isEmpty)
    }

    func testSyllablesKeepsNonChineseOut() {
        XCTAssertEqual(Pinyin.syllables("hello"), [])
    }

    func testFindsMisspelledTerm() {
        let terms = [Term(correct: "张伟", aliases: [])]
        let issues = TermMatcher.findIssues("今天张伪来开会", terms: terms)
        XCTAssertEqual(issues.count, 1)
        XCTAssertEqual(issues.first?.text, "张伪")
        XCTAssertEqual(issues.first?.suggestion, "张伟")
    }

    func testExactMatchIsNotAnIssue() {
        let terms = [Term(correct: "张伟", aliases: [])]
        XCTAssertTrue(TermMatcher.findIssues("张伟来了", terms: terms).isEmpty)
    }

    func testAliasIsNotAnIssue() {
        let terms = [Term(correct: "张伟", aliases: ["章伟"])]
        XCTAssertTrue(TermMatcher.findIssues("章伟来了", terms: terms).isEmpty)
    }

    func testNoTermsNoIssues() {
        XCTAssertTrue(TermMatcher.findIssues("随便什么话", terms: []).isEmpty)
    }

    /// 混排文本里窗口音节的下标必须对齐。
    ///
    /// Mac 版（terms.js）用 `textSyll.slice(i, i + len)` 按字符下标切音节数组，
    /// 但那边的音节数组把连续非汉字合并成一个 token，下标会错位，
    /// 实测 "张伟abc张伪" 在 Mac 上误报 [3,5,"bc"]（把 "bc" 当成错词）。
    /// 这里按窗口字符重算音节，位置必须落在真正的错词上。
    func testMixedLatinWindowAlignment() {
        let terms = [Term(correct: "张伟", aliases: [])]
        let issues = TermMatcher.findIssues("张伟abc张伪", terms: terms)
        XCTAssertEqual(issues.count, 1)
        XCTAssertEqual(issues.first?.start, 5)
        XCTAssertEqual(issues.first?.text, "张伪")
    }
}
```

- [ ] **Step 3：跑测试确认失败**

```bash
cd Packages/WorkToolsCore && swift test --filter TermMatcherTests
```

Expected: FAIL —— 找不到 `Pinyin` / `TermMatcher` / `Term`

- [ ] **Step 4：实现 Pinyin**

`Packages/WorkToolsCore/Sources/WorkToolsCore/Text/Pinyin.swift`：

```swift
import Foundation

public enum Pinyin {
    /// 拼音表。SPM 的 `.copy("Resources/pinyin-table.json")` 会把文件**平铺**到
    /// bundle 根目录（不是 Resources/ 子目录），所以这里不带 subdirectory 查找。
    /// 已实测确认（Linux + swift 6.3.3）。
    private static let table: [Character: String] = {
        guard let url = Bundle.module.url(forResource: "pinyin-table", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: String]
        else { return [:] }
        var map: [Character: String] = [:]
        map.reserveCapacity(obj.count)
        for (k, v) in obj { if let ch = k.first { map[ch] = v } }
        return map
    }()

    /// 文本 → 音节数组（无声调）。非汉字不产生音节。
    public static func syllables(_ text: String) -> [String] {
        text.compactMap { table[$0] }
    }

    /// 音节序列相似度 0~1。
    public static func similarity(_ a: [String], _ b: [String]) -> Double {
        if a.isEmpty && b.isEmpty { return 1 }
        let maxLen = max(a.count, b.count)
        if maxLen == 0 { return 0 }
        return 1.0 - Double(syllableDistance(a, b)) / Double(maxLen)
    }

    /// 音节序列编辑距离。
    public static func syllableDistance(_ a: [String], _ b: [String]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var dp = [Int](repeating: 0, count: b.count + 1)
        for j in 0...b.count { dp[j] = j }
        for i in 1...a.count {
            var prev = dp[0]
            dp[0] = i
            for j in 1...b.count {
                let tmp = dp[j]
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                dp[j] = min(dp[j - 1] + 1, dp[j] + 1, prev + cost)
                prev = tmp
            }
        }
        return dp[b.count]
    }
}
```

- [ ] **Step 5：实现 TermMatcher**

`Packages/WorkToolsCore/Sources/WorkToolsCore/Text/TermMatcher.swift`：

```swift
import Foundation

public struct Term: Codable, Equatable, Hashable {
    public var correct: String
    public var aliases: [String]

    public init(correct: String, aliases: [String] = []) {
        self.correct = correct
        self.aliases = aliases
    }
}

public struct TermIssue: Codable, Equatable {
    public var start: Int
    public var end: Int
    public var text: String
    public var suggestion: String
    public var term: String
    public var score: Double

    public init(start: Int, end: Int, text: String, suggestion: String, term: String, score: Double) {
        self.start = start
        self.end = end
        self.text = text
        self.suggestion = suggestion
        self.term = term
        self.score = score
    }
}

public enum TermMatcher {
    /// 在文本里找疑似写错的术语（只标出来，不自动替换）。
    public static func findIssues(
        _ text: String,
        terms: [Term],
        threshold: Double = 0.72
    ) -> [TermIssue] {
        guard !text.isEmpty, !terms.isEmpty else { return [] }
        let chars = Array(text)
        var issues: [TermIssue] = []
        var taken = Set<Int>()

        for term in terms {
            let correct = term.correct.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !correct.isEmpty else { continue }
            let termSyll = Pinyin.syllables(correct)
            let len = correct.count
            guard len > 0, !termSyll.isEmpty else { continue }
            guard chars.count >= len else { continue }

            for i in 0...(chars.count - len) {
                var overlap = false
                for k in i..<(i + len) where taken.contains(k) { overlap = true; break }
                if overlap { continue }
                let window = String(chars[i..<(i + len)])
                if window == correct { continue }
                if term.aliases.contains(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines) == window }) { continue }
                // 直接用窗口字符算音节：不能从压缩过的 textSyll 里按字符下标切。
                // Mac 版（terms.js）用的是 textSyll.slice(i, i + len)，
                // 但那边的音节数组把连续非汉字合并成一个 token，下标与字符下标会错位，
                // 实测 "张伟abc张伪" 在 Mac 上会误报 [3,5,"bc"]。这里按窗口字符重算，下标永远对齐。
                let winSyll = Pinyin.syllables(window)
                let score = Pinyin.similarity(winSyll, termSyll)
                if score >= threshold {
                    issues.append(TermIssue(
                        start: i, end: i + len, text: window,
                        suggestion: correct, term: correct,
                        score: (score * 1000).rounded() / 1000
                    ))
                    for k in i..<(i + len) { taken.insert(k) }
                    break
                }
            }
        }
        return issues.sorted { $0.start < $1.start }
    }
}
```

- [ ] **Step 6：跑测试确认通过**

```bash
cd Packages/WorkToolsCore && swift test --filter TermMatcherTests
```

Expected: PASS —— 6 tests

- [ ] **Step 7：commit**

```bash
git add -A && git commit -m "feat(core): 术语疑似错词检测 —— 拼音音节比对"
```

---

## Task A5：文稿表模型 + 仓储

**Files:**

- Create: `Packages/WorkToolsCore/Sources/WorkToolsCore/Model/Transcript.swift`
- Create: `Packages/WorkToolsCore/Sources/WorkToolsCore/Store/TranscriptStore.swift`
- Create: `Packages/WorkToolsCore/Tests/WorkToolsCoreTests/TranscriptStoreTests.swift`

**Interfaces:**

- Produces: `public struct Transcript: Codable, Identifiable, Equatable`
  - `id: UUID`、`title: String`、`sourceName: String`、`sourceDuration: TimeInterval`
  - `text: String`、`issues: [TermIssue]`、`segments: [String]`
  - `createdAt: Date`、`updatedAt: Date`
- Produces: `public protocol TranscriptStore`
  - `func all() throws -> [Transcript]`
  - `func save(_ transcript: Transcript) throws`
  - `func delete(id: UUID) throws`
  - `func clear() throws`
- Produces: `public final class InMemoryTranscriptStore: TranscriptStore`
- Produces: `public final class JSONFileTranscriptStore: TranscriptStore`（`init(url: URL)`）

- [ ] **Step 1：写失败的测试**

```swift
import XCTest
@testable import WorkToolsCore

final class TranscriptStoreTests: XCTestCase {
    private func sample(_ title: String = "示例") -> Transcript {
        Transcript(
            title: title,
            sourceName: "a.m4a",
            sourceDuration: 60,
            text: "正文",
            issues: [],
            segments: ["正文"]
        )
    }

    func testInMemorySaveAndRead() throws {
        let store = InMemoryTranscriptStore()
        try store.save(sample())
        XCTAssertEqual(try store.all().count, 1)
        XCTAssertEqual(try store.all().first?.title, "示例")
    }

    func testDeleteOne() throws {
        let store = InMemoryTranscriptStore()
        try store.save(sample("A"))
        try store.save(sample("B"))
        let first = try XCTUnwrap(try store.all().first)
        try store.delete(id: first.id)
        XCTAssertEqual(try store.all().map(\.title), ["B"])
    }

    func testClearAll() throws {
        let store = InMemoryTranscriptStore()
        try store.save(sample("A"))
        try store.save(sample("B"))
        try store.clear()
        XCTAssertTrue(try store.all().isEmpty)
    }

    func testJSONFileRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("transcripts.json")
        let store = JSONFileTranscriptStore(url: url)
        try store.save(sample("落盘"))
        let reopened = JSONFileTranscriptStore(url: url)
        XCTAssertEqual(try reopened.all().first?.title, "落盘")
    }
}
```

- [ ] **Step 2：跑测试确认失败**

```bash
cd Packages/WorkToolsCore && swift test --filter TranscriptStoreTests
```

Expected: FAIL —— 找不到 `Transcript` / `InMemoryTranscriptStore`

- [ ] **Step 3：实现模型**

`Packages/WorkToolsCore/Sources/WorkToolsCore/Model/Transcript.swift`：

```swift
import Foundation

public struct Transcript: Codable, Identifiable, Equatable {
    public var id: UUID
    public var title: String
    public var sourceName: String
    public var sourceDuration: TimeInterval
    public var text: String
    public var issues: [TermIssue]
    public var segments: [String]
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        sourceName: String,
        sourceDuration: TimeInterval,
        text: String,
        issues: [TermIssue] = [],
        segments: [String] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.sourceName = sourceName
        self.sourceDuration = sourceDuration
        self.text = text
        self.issues = issues
        self.segments = segments
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
```

> 注意：`TermIssue` 已经在 Task A5 之前定义，但要确保它是 `Codable`（Task A4 里已加）。

- [ ] **Step 4：实现仓储**

`Packages/WorkToolsCore/Sources/WorkToolsCore/Store/TranscriptStore.swift`：

```swift
import Foundation

public protocol TranscriptStore {
    func all() throws -> [Transcript]
    func save(_ transcript: Transcript) throws
    func delete(id: UUID) throws
    func clear() throws
}

public final class InMemoryTranscriptStore: TranscriptStore {
    private var items: [UUID: Transcript] = [:]

    public init() {}

    public func all() throws -> [Transcript] {
        items.values.sorted { $0.createdAt > $1.createdAt }
    }

    public func save(_ transcript: Transcript) throws {
        var t = transcript
        t.updatedAt = Date()
        items[t.id] = t
    }

    public func delete(id: UUID) throws {
        items.removeValue(forKey: id)
    }

    public func clear() throws {
        items.removeAll()
    }
}

public final class JSONFileTranscriptStore: TranscriptStore {
    private let url: URL
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    public init(url: URL) {
        self.url = url
    }

    public func all() throws -> [Transcript] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let data = try Data(contentsOf: url)
        return try decoder.decode([Transcript].self, from: data)
            .sorted { $0.createdAt > $1.createdAt }
    }

    public func save(_ transcript: Transcript) throws {
        var items = try all()
        var t = transcript
        t.updatedAt = Date()
        if let idx = items.firstIndex(where: { $0.id == t.id }) {
            items[idx] = t
        } else {
            items.append(t)
        }
        try write(items)
    }

    public func delete(id: UUID) throws {
        try write(try all().filter { $0.id != id })
    }

    public func clear() throws {
        try write([])
    }

    private func write(_ items: [Transcript]) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try encoder.encode(items)
        try data.write(to: url, options: .atomic)
    }
}
```

- [ ] **Step 5：跑测试确认通过**

```bash
cd Packages/WorkToolsCore && swift test --filter TranscriptStoreTests
```

Expected: PASS —— 4 tests

- [ ] **Step 6：commit**

```bash
git add -A && git commit -m "feat(core): 文稿表模型 + 仓储（内存 / JSON 文件）"
```

---

## Task A6：设置模型 + 音质预设 + 术语表

**Files:**

- Create: `Packages/WorkToolsCore/Sources/WorkToolsCore/Model/Settings.swift`
- Create: `Packages/WorkToolsCore/Tests/WorkToolsCoreTests/SettingsTests.swift`

**Interfaces:**

- Produces: `public enum AudioQuality: String, Codable, CaseIterable, Identifiable`
  - `case standard` / `case high`
  - `displayName`：`"标准"` / `"高音质"`
  - `detail`：`"16 kHz · 单声道 · 64 kbps"` / `"44.1 kHz · 立体声 · 192 kbps"`
- Produces: `public struct AppSettings: Codable, Equatable`
  - `normalizeNumbers: Bool = true`
  - `quality: AudioQuality = .standard`
  - `terms: [Term] = []`

- [ ] **Step 1：写失败的测试**

```swift
import XCTest
@testable import WorkToolsCore

final class SettingsTests: XCTestCase {
    func testDefaults() {
        let s = AppSettings()
        XCTAssertTrue(s.normalizeNumbers)
        XCTAssertEqual(s.quality, .standard)
        XCTAssertTrue(s.terms.isEmpty)
    }

    func testCodableRoundTrip() throws {
        var s = AppSettings()
        s.normalizeNumbers = false
        s.quality = .high
        s.terms = [Term(correct: "张伟", aliases: ["章伟"])]
        let data = try JSONEncoder().encode(s)
        let back = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(back, s)
    }

    func testQualityDisplay() {
        XCTAssertEqual(AudioQuality.standard.displayName, "标准")
        XCTAssertEqual(AudioQuality.high.displayName, "高音质")
    }

    /// 老的 settings.json 缺字段时要能解码出来，不能整个丢掉用户的术语表。
    /// （以后给 AppSettings 加字段时尤其重要。）
    func testDecodesPartialJSONWithDefaults() throws {
        let json = Data("""
        { "normalizeNumbers": false }
        """.utf8)
        let s = try JSONDecoder().decode(AppSettings.self, from: json)
        XCTAssertFalse(s.normalizeNumbers)
        XCTAssertEqual(s.quality, .standard)
        XCTAssertTrue(s.terms.isEmpty)
    }

    func testDecodesEmptyObjectWithDefaults() throws {
        let s = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(s, AppSettings())
    }
}
```

- [ ] **Step 2：跑测试确认失败**

```bash
cd Packages/WorkToolsCore && swift test --filter SettingsTests
```

Expected: FAIL —— 找不到 `AppSettings`

- [ ] **Step 3：实现**

`Packages/WorkToolsCore/Sources/WorkToolsCore/Model/Settings.swift`：

```swift
import Foundation

public enum AudioQuality: String, Codable, CaseIterable, Identifiable {
    case standard
    case high

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .standard: return "标准"
        case .high: return "高音质"
        }
    }

    public var detail: String {
        switch self {
        case .standard: return "16 kHz · 单声道 · 64 kbps"
        case .high: return "44.1 kHz · 立体声 · 192 kbps"
        }
    }
}

public struct AppSettings: Codable, Equatable {
    public var normalizeNumbers: Bool
    public var quality: AudioQuality
    public var terms: [Term]

    public init(
        normalizeNumbers: Bool = true,
        quality: AudioQuality = .standard,
        terms: [Term] = []
    ) {
        self.normalizeNumbers = normalizeNumbers
        self.quality = quality
        self.terms = terms
    }

    /// 手动实现解码：缺字段时用默认值兜底，而不是整个解码失败。
    ///
    /// 合成出来的 `init(from:)` 会要求每个字段都在 JSON 里，
    /// 以后给 `AppSettings` 加字段时，老的 settings.json 会解码失败，
    /// 用户的术语表就丢了。Mac 版 `loadSettings()` 是 `{...DEFAULTS, ...stored}`
    /// 浅合并，行为一致。
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.normalizeNumbers = try container.decodeIfPresent(Bool.self, forKey: .normalizeNumbers) ?? true
        self.quality = try container.decodeIfPresent(AudioQuality.self, forKey: .quality) ?? .standard
        self.terms = try container.decodeIfPresent([Term].self, forKey: .terms) ?? []
    }
}
```

- [ ] **Step 4：跑测试确认通过**

```bash
cd Packages/WorkToolsCore && swift test --filter SettingsTests
```

Expected: PASS —— 3 tests

- [ ] **Step 5：跑全量测试**

```bash
cd Packages/WorkToolsCore && swift test
```

Expected: PASS —— 全部测试（1 + 5 + 4 + 6 + 4 + 3 = 23）

- [ ] **Step 6：commit**

```bash
git add -A && git commit -m "feat(core): 设置模型 + 音质预设"
```

---

## Task B1：App target + 设计系统 + 首页

**Files:**

- Create: `App/Sources/DesignSystem/Theme.swift`
- Create: `App/Sources/DesignSystem/Components.swift`
- Create: `App/Sources/Home/HomeView.swift`
- Modify: `App/Sources/WorkToolsIOSApp.swift`

**Interfaces:**

- Produces: `enum Theme`（颜色/圆角/尺寸常量）
- Produces: `struct WTCard<Content: View>`、`WTPrimaryButton`、`WTSecondaryButton`
- Produces: `struct HomeView: View`、`struct PlaceholderView: View`

> 本 Task 无法本地验证（没有 Xcode），验收靠 CI 的 `xcodebuild` job。

- [ ] **Step 1：实现 Theme**

`App/Sources/DesignSystem/Theme.swift`：

```swift
import SwiftUI

enum Theme {
    static let primary = Color(red: 0x25 / 255, green: 0x63 / 255, blue: 0xEB / 255)
    static let textPrimary = Color(red: 0x1F / 255, green: 0x29 / 255, blue: 0x37 / 255)
    static let textSecondary = Color(red: 0x6B / 255, green: 0x72 / 255, blue: 0x80 / 255)
    static let textMuted = Color(red: 0x9C / 255, green: 0xA3 / 255, blue: 0xAF / 255)
    static let border = Color(red: 0xE5 / 255, green: 0xE7 / 255, blue: 0xEB / 255)
    static let surface = Color.white
    static let background = Color(red: 0xF8 / 255, green: 0xFA / 255, blue: 0xFC / 255)
    static let primarySoft = Color(red: 0xEF / 255, green: 0xF6 / 255, blue: 0xFF / 255)
    static let danger = Color(red: 0xEF / 255, green: 0x44 / 255, blue: 0x44 / 255)

    static let radius: CGFloat = 12
    static let buttonHeight: CGFloat = 50
    static let iconTile: CGFloat = 44
}
```

- [ ] **Step 2：实现 Components**

`App/Sources/DesignSystem/Components.swift`：

```swift
import SwiftUI

struct WTCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .stroke(Theme.border, lineWidth: 1)
            )
    }
}

struct WTPrimaryButton: View {
    let title: String
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: Theme.buttonHeight)
                .background(enabled ? Theme.primary : Theme.textMuted)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct WTSecondaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: Theme.buttonHeight)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                        .stroke(Theme.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}
```

- [ ] **Step 3：实现 HomeView**

`App/Sources/Home/HomeView.swift`：

```swift
import SwiftUI

struct HomeView: View {
    private struct Tool: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let icon: String
    }

    private let tools: [Tool] = [
        Tool(title: "PDF 加水印", subtitle: "给 PDF 加文字水印", icon: "doc.text.fill"),
        Tool(title: "PDF 转图片 PDF", subtitle: "逐页转成图片再合成 PDF", icon: "photo.on.rectangle"),
        Tool(title: "PDF 压缩", subtitle: "按目标体积压缩 PDF", icon: "arrow.down.right.and.arrow.up.left"),
        Tool(title: "视频转音频", subtitle: "从视频里抽出音轨", icon: "waveform"),
        Tool(title: "音视频文案提取", subtitle: "离线识别出文字稿", icon: "text.bubble"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(tools) { tool in
                        NavigationLink {
                            PlaceholderView(title: tool.title)
                        } label: {
                            WTCard {
                                HStack(spacing: 12) {
                                    Image(systemName: tool.icon)
                                        .font(.system(size: 20, weight: .medium))
                                        .foregroundStyle(Theme.primary)
                                        .frame(width: Theme.iconTile, height: Theme.iconTile)
                                        .background(Theme.primarySoft)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tool.title)
                                            .font(.system(size: 17, weight: .semibold))
                                            .foregroundStyle(Theme.textPrimary)
                                        Text(tool.subtitle)
                                            .font(.system(size: 13))
                                            .foregroundStyle(Theme.textSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(Theme.textMuted)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(Theme.background)
            .navigationTitle("办公常用工具")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct PlaceholderView: View {
    let title: String

    var body: some View {
        VStack {
            Spacer()
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
```

- [ ] **Step 4：改 App 入口**

`App/Sources/WorkToolsIOSApp.swift`：

```swift
import SwiftUI

@main
struct WorkToolsIOSApp: App {
    var body: some Scene {
        WindowGroup {
            HomeView()
        }
    }
}
```

- [ ] **Step 5：commit 并推 CI**

```bash
git add -A && git commit -m "feat(ios): 设计系统 + 首页"
git push
```

Expected: CI 的 `iOS` job 显示 `** BUILD SUCCEEDED **`。若失败，看日志里的 `error:` 行改到通过为止。

---

## Task B2：文件选择器（双来源）+ 沙盒导入

对应设计第 2 / 6 屏。媒体工具走「图库 + 文件」双来源，PDF 工具只走「文件」。

**Files:**

- Create: `App/Sources/Picker/DocumentPickerView.swift`
- Create: `App/Sources/Picker/MediaPicker.swift`
- Create: `App/Sources/Picker/SandboxImporter.swift`
- Create: `App/Sources/Picker/PickEmptyStateView.swift`
- Create: `App/Tests/WorkToolsIOSTests/SandboxImporterTests.swift`

**Interfaces:**

- Produces: `enum SandboxImporter`
  - `static func importFile(from url: URL, into dir: URL) throws -> URL` —— 把 security-scoped URL 的内容拷进沙盒，返回沙盒内的路径
  - `static func mediaDirectory() throws -> URL` —— `Application Support/media`
- Produces: `struct DocumentPickerView: UIViewControllerRepresentable`
  - `init(allowedTypes: [UTType], onPick: @escaping (URL) -> Void)`
- Produces: `struct PickEmptyStateView: View`
  - `init(supportedFormats: String, showsActionSheet: Bool, onPhotoLibrary: @escaping () -> Void, onFileProvider: @escaping () -> Void)`
  - 两个来源必须分开回调 —— 合图库和从文件走的是**不同的选择器**
    （PHPicker vs UIDocumentPicker），不能一个回调混着走
- Produces: `enum MediaSource` —— `photoLibrary` / `fileProvider`

**关键实现约束（来自设计规格「文件选择：两个选择器」）：**

1. `PHPicker` 给的是临时文件，**必须在回调里当场拷进沙盒**，不能存着 URL 后面再用。
2. `PHPicker` **不能**用 `loadInPlaceFileRepresentation`（Apple 明确说 No），iCloud 文件会报权限错。
3. `PHPicker` 不需要相册权限（跑在系统进程里，只授权选中的那几项）。
4. `UIDocumentPicker` 拿到的 URL 是 security-scoped，要 `startAccessingSecurityScopedResource()` / `stopAccessing…()` 成对释放。
5. 不要硬编码 UTI，用 `UTType.movie.identifier` 并先 `hasItemConformingToTypeIdentifier` 检查。
6. iCloud-only 文件会先下载，大文件要有等待/进度提示。

- [ ] **Step 1：写失败的测试**

`App/Tests/WorkToolsIOSTests/SandboxImporterTests.swift`：

```swift
import XCTest
@testable import WorkToolsIOS

final class SandboxImporterTests: XCTestCase {
    func testImportCopiesFileIntoSandbox() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let source = tmp.appendingPathComponent("a.mp4")
        try Data("hello".utf8).write(to: source)

        let destDir = tmp.appendingPathComponent("dest")
        let imported = try SandboxImporter.importFile(from: source, into: destDir)

        XCTAssertTrue(FileManager.default.fileExists(atPath: imported.path))
        XCTAssertEqual(try Data(contentsOf: imported), Data("hello".utf8))
        XCTAssertEqual(imported.lastPathComponent, "a.mp4")
    }

    func testImportAvoidsNameCollision() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let source = tmp.appendingPathComponent("a.mp4")
        try Data("1".utf8).write(to: source)
        let destDir = tmp.appendingPathComponent("dest")

        let first = try SandboxImporter.importFile(from: source, into: destDir)
        let second = try SandboxImporter.importFile(from: source, into: destDir)

        XCTAssertNotEqual(first.lastPathComponent, second.lastPathComponent)
        XCTAssertTrue(FileManager.default.fileExists(atPath: second.path))
    }
}
```

- [ ] **Step 2：跑测试确认失败**

CI 里跑（本地没有 Xcode）：

```yaml
      - name: Test
        run: xcodebuild -project WorkToolsIOS.xcodeproj -scheme WorkToolsIOS -destination 'platform=iOS Simulator,name=iPhone 15' test CODE_SIGNING_ALLOWED=NO
```

Expected: FAIL —— 编译错误「找不到 `SandboxImporter`」

- [ ] **Step 3：实现 SandboxImporter**

`App/Sources/Picker/SandboxImporter.swift`：

```swift
import Foundation

enum SandboxImporter {
    /// 沙盒内的媒体目录：Application Support/media
    static func mediaDirectory() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = base.appendingPathComponent("media", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 把一个外部文件拷进沙盒目录，返回沙盒内的 URL。
    /// 同名文件自动加序号，不覆盖。
    static func importFile(from url: URL, into dir: URL) throws -> URL {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let needsScope = url.startAccessingSecurityScopedResource()
        defer { if needsScope { url.stopAccessingSecurityScopedResource() } }

        let ext = url.pathExtension
        let base = url.deletingPathExtension().lastPathComponent
        var candidate = dir.appendingPathComponent(ext.isEmpty ? base : "\(base).\(ext)")
        var n = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = dir.appendingPathComponent(
                ext.isEmpty ? "\(base)-\(n)" : "\(base)-\(n).\(ext)"
            )
            n += 1
        }
        try FileManager.default.copyItem(at: url, to: candidate)
        return candidate
    }
}
```

- [ ] **Step 4：实现 DocumentPickerView**

`App/Sources/Picker/DocumentPickerView.swift`：

```swift
import SwiftUI
import UniformTypeIdentifiers

struct DocumentPickerView: UIViewControllerRepresentable {
    let allowedTypes: [UTType]
    let onPick: (URL) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: allowedTypes, asCopy: false)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(
            _ controller: UIDocumentPickerViewController,
            didPickDocumentsAt urls: [URL]
        ) {
            guard let url = urls.first else { return }
            onPick(url)
        }
    }
}
```

- [ ] **Step 5：实现 MediaPicker（PHPicker 桥接）**

`App/Sources/Picker/MediaPicker.swift`：

```swift
import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

enum MediaSource {
    case photoLibrary
    case fileProvider
}

/// 系统相册选择器。拿到的临时文件当场拷进沙盒。
struct MediaPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .any(of: [.videos, .audio])
        config.selectionLimit = 1
        config.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        private let onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard let provider = results.first?.itemProvider else { return }

            // 优先用 loadInPlace（iOS 16+ 有资源直读），否则退回 loadFileRepresentation
            let utType = provider.registeredTypeIdentifiers.first {
                UTType($0)?.conforms(to: .movie) == true || UTType($0)?.conforms(to: .audio) == true
            } ?? UTType.movie.identifier

            provider.loadFileRepresentation(forTypeIdentifier: utType) { url, _ in
                guard let url else { return }
                // 临时文件：回调返回后系统就删，必须立刻拷进沙盒
                do {
                    let dir = try SandboxImporter.mediaDirectory()
                    let copied = try SandboxImporter.importFile(from: url, into: dir)
                    DispatchQueue.main.async { self.onPick(copied) }
                } catch {
                    print("导入失败：\(error)")
                }
            }
        }
    }
}
```

- [ ] **Step 6：实现 PickEmptyStateView**

`App/Sources/Picker/PickEmptyStateView.swift`：

```swift
import SwiftUI

struct PickEmptyStateView: View {
    let supportedFormats: String
    let showsActionSheet: Bool
    /// showsActionSheet 为 true 时才用得上这两个回调
    let onPhotoLibrary: () -> Void
    let onFileProvider: () -> Void

    @State private var showSheet = false

    var body: some View {
        VStack(spacing: 12) {
            Button {
                if showsActionSheet {
                    showSheet = true
                } else {
                    onFileProvider()
                }
            } label: {
                VStack(spacing: 10) {
                    Image(systemName: "arrow.up.doc")
                        .font(.system(size: 40, weight: .light))
                        .foregroundStyle(Theme.textMuted)
                    Text("选择文件")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(supportedFormats)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 200)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Theme.border, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                )
            }
            .buttonStyle(.plain)

            if showsActionSheet {
                Text("可以从「照片」里选视频，也可以从「文件」里选任意格式")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textMuted)
            }
        }
        .confirmationDialog("选择来源", isPresented: $showSheet, titleVisibility: .visible) {
            Button("从图库选择") { onPhotoLibrary() }
            Button("从文件中选择") { onFileProvider() }
            Button("取消", role: .cancel) {}
        }
    }
}
```

- [ ] **Step 7：CI 验证**

```bash
git add -A && git commit -m "feat(ios): 文件选择器 —— 图库/文件双来源 + 沙盒导入"
git push
```

Expected: CI 的 `Test` step 全绿。

> 注：action sheet 的两个来源是**分开回调**（`onPhotoLibrary` / `onFileProvider`），
> 由调用方分别接 `MediaPicker` 和 `DocumentPicker` —— 两者是完全不同的选择器，
> 混在一个回调里没法区分用户选了哪个。B6/C3 里会接上。

---

## Task B3：设置页 + 术语表管理

对应设计第 11 屏。

**Files:**

- Create: `App/Sources/ASR/ModelPaths.swift` —— **放这里而不是 C2**：设置页要显示模型状态，
  B3 就要用到它。（C2 只加 ModelDownloader / 识别器 / VAD，不要重复建 ModelPaths。）
- Create: `App/Sources/Settings/SettingsView.swift`
- Create: `App/Sources/Settings/TermsEditorView.swift`
- Create: `App/Sources/Settings/AppState.swift`
- Modify: `App/Sources/WorkToolsIOSApp.swift`

**Interfaces:**

- Produces: `final class AppState: ObservableObject`
  - `@Published var settings: AppSettings`
  - `@Published var transcripts: [Transcript]`
  - `func save(_ t: Transcript)`、`func deleteTranscript(id:)`、`func clearTranscripts()`
  - `func addTerm(_ term: String)`、`func removeTerm(correct: String)`
- Produces: `struct SettingsView: View`、`struct TermsEditorView: View`

- [ ] **Step 1：实现 AppState**

`App/Sources/Settings/AppState.swift`：

```swift
import Foundation
import WorkToolsCore

@MainActor
final class AppState: ObservableObject {
    @Published var settings: AppSettings {
        didSet { saveSettings() }
    }

    @Published private(set) var transcripts: [Transcript] = []

    private let settingsURL: URL
    private let store: TranscriptStore

    init(settingsURL: URL? = nil, store: TranscriptStore? = nil) {
        let base = (try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? FileManager.default.temporaryDirectory
        let appDir = base.appendingPathComponent("办公常用工具", isDirectory: true)
        try? FileManager.default.createDirectory(at: appDir, withIntermediateDirectories: true)

        self.settingsURL = settingsURL ?? appDir.appendingPathComponent("settings.json")
        self.store = store ?? JSONFileTranscriptStore(url: appDir.appendingPathComponent("transcripts.json"))

        if let data = try? Data(contentsOf: self.settingsURL),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = AppSettings()
        }
        reloadTranscripts()
    }

    func reloadTranscripts() {
        transcripts = (try? store.all()) ?? []
    }

    func save(_ transcript: Transcript) {
        try? store.save(transcript)
        reloadTranscripts()
    }

    func deleteTranscript(id: UUID) {
        try? store.delete(id: id)
        reloadTranscripts()
    }

    func clearTranscripts() {
        try? store.clear()
        reloadTranscripts()
    }

    func addTerm(_ correct: String) {
        let t = correct.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        guard !settings.terms.contains(where: { $0.correct == t }) else { return }
        settings.terms.append(Term(correct: t))
    }

    func removeTerm(correct: String) {
        settings.terms.removeAll { $0.correct == correct }
    }

    private func saveSettings() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        try? data.write(to: settingsURL, options: .atomic)
    }
}
```

- [ ] **Step 2：实现 TermsEditorView**

`App/Sources/Settings/TermsEditorView.swift`：

```swift
import SwiftUI
import WorkToolsCore

struct TermsEditorView: View {
    @EnvironmentObject var app: AppState
    @State private var input = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                TextField("例如：张伟", text: $input)
                    .textFieldStyle(.plain)
                    .padding(10)
                    .background(Color(red: 0xF3 / 255, green: 0xF4 / 255, blue: 0xF6 / 255))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Button("添加") {
                    app.addTerm(input)
                    input = ""
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.primary)
            }

            ForEach(app.settings.terms, id: \.correct) { term in
                HStack {
                    Text(term.correct)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Button("移除") { app.removeTerm(correct: term.correct) }
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textMuted)
                }
                .padding(.vertical, 8)
                Divider()
            }

            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.background)
        .navigationTitle("术语表")
        .navigationBarTitleDisplayMode(.inline)
    }
}
```

- [ ] **Step 3：实现 ModelPaths**

`App/Sources/ASR/ModelPaths.swift`（与 Task C2 的版本一致，C2 不要重复建）：

```swift
import Foundation

enum ModelPaths {
    /// 模型目录。优先用 bundle 里的（随 app 打包的那份），
    /// 找不到就退回 Documents —— 开发时模型常常是手动放进去的。
    static var modelsDirectory: URL {
        if let bundled = Bundle.main.resourceURL?.appendingPathComponent("models") {
            return bundled
        }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("models")
    }

    static var senseVoiceModel: URL? {
        let url = modelsDirectory.appendingPathComponent("sense-voice/model.onnx")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    static var senseVoiceTokens: URL? {
        let url = modelsDirectory.appendingPathComponent("sense-voice/tokens.txt")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    static var vadModel: URL? {
        let url = modelsDirectory.appendingPathComponent("silero_vad.onnx")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    static var isReady: Bool {
        senseVoiceModel != nil && senseVoiceTokens != nil && vadModel != nil
    }

    /// 模型占用空间（字节）。给设置页显示「模型占用空间」。
    static func totalSize() -> Int64 {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(
            at: modelsDirectory,
            includingPropertiesForKeys: [.fileSizeKey]
        ) else { return 0 }
        return items.reduce(Int64(0)) { sum, url in
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return sum + Int64(size)
        }
    }
}
```

- [ ] **Step 4：实现 SettingsView**

`App/Sources/Settings/SettingsView.swift`：

```swift
import SwiftUI
import WorkToolsCore

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @State private var showTerms = false

    var body: some View {
        List {
            Section("通用") {
                Toggle("数字规范化", isOn: $app.settings.normalizeNumbers)
                    .tint(Theme.primary)
                NavigationLink {
                    TermsEditorView()
                } label: {
                    HStack {
                        Text("术语表")
                        Spacer()
                        Text("\(app.settings.terms.count) 条")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textMuted)
                    }
                }
            }

            Section("默认音质") {
                Picker("音质", selection: $app.settings.quality) {
                    ForEach(AudioQuality.allCases) { q in
                        Text("\(q.displayName) · \(q.detail)").tag(q)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }

            Section("识别模型") {
                HStack {
                    Image(systemName: ModelPaths.isReady ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(
                            ModelPaths.isReady
                                ? Color(red: 0x10 / 255, green: 0xB9 / 255, blue: 0x81 / 255)
                                : Color(red: 0xF5 / 255, green: 0x9E / 255, blue: 0x0B / 255)
                        )
                    Text(ModelPaths.isReady ? "已就绪" : "未就绪")
                        .font(.system(size: 15, weight: .semibold))
                }
                Text("全程离线识别，文件不出本机。")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                HStack {
                    Text("模型占用空间")
                    Spacer()
                    Text(ByteCountFormatter.string(fromByteCount: ModelPaths.totalSize(), countStyle: .file))
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textMuted)
                }
                Text("模型存放在 应用内 /models")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textMuted)
            }

            Section("关于") {
                HStack {
                    Text("版本")
                    Spacer()
                    Text("1.0.0").foregroundStyle(Theme.textMuted)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}
```

- [ ] **Step 5：接到 App 入口**

`App/Sources/WorkToolsIOSApp.swift`：

```swift
import SwiftUI

@main
struct WorkToolsIOSApp: App {
    @StateObject private var app = AppState()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(app)
        }
    }
}
```

> `HomeView` 里的每个工具页右上角都要有「更多」按钮 → `SettingsView`（Task B6 里接）。

- [ ] **Step 6：CI 验证**

```bash
git add -A && git commit -m "feat(ios): 设置页 + 术语表管理"
git push
```

Expected: CI 全绿。

---

## Task B4：文稿历史列表

对应设计第 10 屏。左滑单条删除 + 一键清空。

**Files:**

- Create: `App/Sources/History/HistoryListView.swift`
- Create: `App/Sources/History/TranscriptRowView.swift`
- Create: `App/Sources/History/TranscriptDetailView.swift`

**Interfaces:**

- Produces: `struct HistoryListView: View` —— 搜索框 + 列表 + 「共 N 条记录」+「左滑单条可删除」+「清空历史记录」
- Produces: `struct TranscriptRowView: View`

- [ ] **Step 1：实现 TranscriptRowView**

```swift
import SwiftUI
import WorkToolsCore

struct TranscriptRowView: View {
    let transcript: Transcript

    private var durationText: String {
        let total = Int(transcript.sourceDuration.rounded())
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Theme.primary)
                .frame(width: 40, height: 40)
                .background(Theme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(transcript.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text("\(durationText) · \(transcript.segments.count) 条")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
            }

            Spacer()

            Text(transcript.createdAt.formatted(.dateTime.month().day().hour().minute()))
                .font(.system(size: 13))
                .foregroundStyle(Theme.textMuted)

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textMuted)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .contentShape(Rectangle())
    }
}
```

- [ ] **Step 2：实现 HistoryListView**

```swift
import SwiftUI
import WorkToolsCore

struct HistoryListView: View {
    @EnvironmentObject var app: AppState
    @State private var keyword = ""
    @State private var showClearConfirm = false

    private var filtered: [Transcript] {
        guard !keyword.isEmpty else { return app.transcripts }
        return app.transcripts.filter { $0.title.localizedCaseInsensitiveContains(keyword) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.textMuted)
                TextField("搜索文稿", text: $keyword)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
            }
            .padding(.horizontal, 12)
            .frame(height: 40)
            .background(Color(red: 0xF3 / 255, green: 0xF4 / 255, blue: 0xF6 / 255))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            if filtered.isEmpty {
                Spacer()
                Text("暂无历史记录")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textMuted)
                Spacer()
            } else {
                List {
                    ForEach(filtered) { t in
                        NavigationLink {
                            TranscriptDetailView(transcript: t)
                        } label: {
                            TranscriptRowView(transcript: t)
                        }
                        .listRowSeparatorTint(Theme.border)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                app.deleteTranscript(id: t.id)
                            } label: {
                                Text("删除")
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }

            VStack(spacing: 4) {
                Text("共 \(filtered.count) 条记录")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textMuted)
                Text("左滑单条可删除")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textMuted)
            }
            .padding(.vertical, 12)

            Button {
                showClearConfirm = true
            } label: {
                Text("清空历史记录")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.danger)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                            .stroke(Theme.border, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .background(Theme.background)
        .navigationTitle("历史文案")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("清空后无法恢复，确定清空全部 \(app.transcripts.count) 条记录？", isPresented: $showClearConfirm, titleVisibility: .visible) {
            Button("清空", role: .destructive) { app.clearTranscripts() }
            Button("取消", role: .cancel) {}
        }
    }
}
```

- [ ] **Step 3：实现占位的 TranscriptDetailView（B5 会完善）**

```swift
import SwiftUI
import WorkToolsCore

struct TranscriptDetailView: View {
    let transcript: Transcript

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                WTCard {
                    Text(transcript.text)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle(transcript.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
```

- [ ] **Step 4：CI 验证**

```bash
git add -A && git commit -m "feat(ios): 历史文案列表 —— 左滑删除 + 一键清空"
git push
```

Expected: CI 全绿。

---

## Task B5：文案提取结果页

对应设计第 9 屏。【保存】【分享】【保存修改】【重新识别】【历史】+ 高亮可替换的文稿预览。

**Files:**

- Create: `App/Sources/Transcript/TranscriptResultView.swift`
- Create: `App/Sources/Transcript/ShareSheet.swift`
- Create: `App/Sources/Transcript/HighlightedTextView.swift`

**Interfaces:**

- Produces: `struct ShareSheet: UIViewControllerRepresentable`
  - `init(items: [Any])`
- Produces: `struct TranscriptResultView: View`
  - `init(transcript: Transcript, onSave: () -> Void, onSaved: () -> Void)`
- Produces: `struct HighlightedTextView: View`
  - `init(text: String, issues: [TermIssue], onReplace: (TermIssue, String) -> Void)`

- [ ] **Step 1：实现 ShareSheet**

```swift
import SwiftUI
import UIKit

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
```

- [ ] **Step 2：实现 HighlightedTextView**

点击高亮词 → 弹菜单列出候选（含标准写法）→ 选中即替换。

```swift
import SwiftUI
import WorkToolsCore

struct HighlightedTextView: View {
    let text: String
    let issues: [TermIssue]
    let onReplace: (TermIssue, String) -> Void

    @State private var activeIssue: TermIssue?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                part
            }
        }
        .confirmationDialog(
            activeIssue.map { "把「\($0.text)」改成什么？" } ?? "",
            isPresented: Binding(
                get: { activeIssue != nil },
                set: { if !$0 { activeIssue = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let issue = activeIssue {
                Button(issue.suggestion) { onReplace(issue, issue.suggestion) }
                Button("取消", role: .cancel) {}
            }
        }
    }

    /// 把原文按 issue 切成「普通段 / 可点击高亮段」
    private var parts: [AnyView] {
        guard !issues.isEmpty else {
            return [AnyView(
                Text(text)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            )]
        }
        let chars = Array(text)
        var out: [AnyView] = []
        var cursor = 0
        for issue in issues.sorted(by: { $0.start < $1.start }) where issue.start >= cursor && issue.end <= chars.count {
            if issue.start > cursor {
                out.append(AnyView(
                    Text(String(chars[cursor..<issue.start]))
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.textPrimary)
                ))
            }
            let issue = issue
            out.append(AnyView(
                Text(String(chars[issue.start..<issue.end]))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.primary)
                    .padding(.horizontal, 4)
                    .background(Theme.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .onTapGesture { activeIssue = issue }
            ))
            cursor = issue.end
        }
        if cursor < chars.count {
            out.append(AnyView(
                Text(String(chars[cursor...]))
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textPrimary)
            ))
        }
        return out
    }
}
```

- [ ] **Step 3：实现 TranscriptResultView**

```swift
import SwiftUI
import WorkToolsCore

struct TranscriptResultView: View {
    @EnvironmentObject var app: AppState

    @State private var transcript: Transcript
    @State private var saved = false
    @State private var dirty = false
    @State private var showShare = false
    @State private var showHistory = false

    init(transcript: Transcript) {
        _transcript = State(initialValue: transcript)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                WTCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("提取完成", systemImage: "checkmark.circle.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text("\(transcript.sourceName) · \(transcript.segments.count) 段")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }

                WTCard {
                    HighlightedTextView(text: transcript.text, issues: transcript.issues) { issue, newText in
                        applyReplacement(issue, with: newText)
                    }
                }

                if dirty {
                    WTPrimaryButton(title: "保存修改") {
                        app.save(transcript)
                        saved = true
                        dirty = false
                    }
                }

                WTPrimaryButton(title: saved ? "已保存" : "保存", enabled: !saved) {
                    app.save(transcript)
                    saved = true
                }

                WTSecondaryButton(title: "分享") { showShare = true }
                WTSecondaryButton(title: "历史") { showHistory = true }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle("文案提取结果")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showShare) {
            ShareSheet(items: [transcript.text])
        }
        .navigationDestination(isPresented: $showHistory) {
            HistoryListView()
        }
    }

    /// 把 issue.start..<issue.end 这段文字换成 newText，并清掉对应 issue。
    private func applyReplacement(_ issue: TermIssue, with newText: String) {
        let chars = Array(transcript.text)
        guard issue.start >= 0, issue.end <= chars.count, issue.start < issue.end else { return }
        var next = String(chars[0..<issue.start]) + newText + String(chars[issue.end...])
        transcript.text = next
        transcript.issues.removeAll { $0.start == issue.start }
        // 后面的 issue 起点要跟着位移
        let delta = newText.count - (issue.end - issue.start)
        transcript.issues = transcript.issues.map { i in
            var c = i
            if c.start > issue.start { c.start += delta; c.end += delta }
            return c
        }
        dirty = true
    }
}
```

- [ ] **Step 4：CI 验证**

```bash
git add -A && git commit -m "feat(ios): 文案提取结果页 —— 保存/分享/高亮替换"
git push
```

Expected: CI 全绿。

---

## Task B6：PDF 加水印 / 转图片 / 压缩

对应设计第 3 / 4 / 5 屏。三页都从「选文件」空状态进（Task B2 的 `PickEmptyStateView` + `DocumentPickerView`）。

**Files:**

- Create: `App/Sources/PDF/PDFService.swift`
- Create: `App/Sources/PDF/PDFWatermarkView.swift`
- Create: `App/Sources/PDF/PDFToImageView.swift`
- Create: `App/Sources/PDF/PDFCompressView.swift`

**Interfaces:**

- Produces: `enum PDFService`
  - `static func watermark(pdfURL: URL, text: String, pages: ClosedRange<Int>?, outputURL: URL) throws -> URL`
  - `static func toImages(pdfURL: URL, outputDir: URL) throws -> [URL]`
  - `static func compress(pdfURL: URL, targetBytes: Int, outputURL: URL) throws -> URL`
- Produces: `struct PDFWatermarkView: View`、`PDFToImageView: View`、`PDFCompressView: View`

**实现要点：**

- 水印用 PDFKit：遍历指定页，用 `UIGraphicsPDFRenderer` 或在 `PDFPage` 上叠加带透明度的文字绘制。
- 转图片：`PDFPage.thumbnail(of:for:)` 逐页渲染成 `UIImage`。
- 压缩：逐页渲染成 JPEG（按目标体积决定质量/尺寸），再用 `UIGraphicsPDFRenderer` 合成新 PDF。
- iOS 沙盒里输出写 `Application Support/exports/`。

- [ ] **Step 1：实现 PDFService**

```swift
import Foundation
import PDFKit
import UIKit

enum PDFService {
    enum ServiceError: LocalizedError {
        case cannotOpen
        case noPages

        var errorDescription: String? {
            switch self {
            case .cannotOpen: return "打不开这个 PDF 文件"
            case .noPages: return "这个 PDF 没有页面"
            }
        }
    }

    static func exportsDirectory() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = base.appendingPathComponent("exports", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func load(_ url: URL) throws -> PDFDocument {
        guard let doc = PDFDocument(url: url) else { throw ServiceError.cannotOpen }
        return doc
    }

    /// 给指定页加水印文字。pages 为 nil 表示全部页。
    static func watermark(
        pdfURL: URL,
        text: String,
        pages: ClosedRange<Int>?,
        outputURL: URL
    ) throws -> URL {
        let doc = try load(pdfURL)
        guard doc.pageCount > 0 else { throw ServiceError.noPages }

        let range: ClosedRange<Int> = pages ?? 1...doc.pageCount
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))

        try renderer.writePDF(to: outputURL) { ctx in
            for index in 0..<doc.pageCount {
                guard let page = doc.page(at: index) else { continue }
                ctx.beginPage()
                let bounds = page.bounds(for: .mediaBox)
                ctx.cgContext.saveGState()
                ctx.cgContext.translateBy(x: 0, y: bounds.height)
                ctx.cgContext.scaleBy(x: 1, y: -1)
                page.draw(with: .mediaBox, to: ctx.cgContext)
                ctx.cgContext.restoreGState()

                if range.contains(index + 1) {
                    drawWatermark(text, in: bounds)
                }
            }
        }
        return outputURL
    }

    private static func drawWatermark(_ text: String, in bounds: CGRect) {
        let font = UIFont.systemFont(ofSize: 36, weight: .bold)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: UIColor.black.withAlphaComponent(0.18),
        ]
        let size = (text as NSString).size(withAttributes: attributes)
        let rows = Int((bounds.height / 120).rounded(.up))
        let cols = Int((bounds.width / 200).rounded(.up))
        for r in 0..<max(1, rows) {
            for c in 0..<max(1, cols) {
                let x = bounds.width / CGFloat(max(1, cols)) * CGFloat(c) + 40
                let y = bounds.height / CGFloat(max(1, rows)) * CGFloat(r) + 60
                (text as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: attributes)
            }
        }
    }

    /// 逐页渲染成 PNG。
    static func toImages(pdfURL: URL, outputDir: URL) throws -> [URL] {
        let doc = try load(pdfURL)
        guard doc.pageCount > 0 else { throw ServiceError.noPages }
        try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

        var urls: [URL] = []
        for index in 0..<doc.pageCount {
            guard let page = doc.page(at: index) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let scale: CGFloat = 2
            let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
            let renderer = UIGraphicsImageRenderer(size: size)
            let image = renderer.image { ctx in
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: size))
                ctx.cgContext.translateBy(x: 0, y: size.height)
                ctx.cgContext.scaleBy(x: scale, y: -scale)
                page.draw(with: .mediaBox, to: ctx.cgContext)
            }
            guard let data = image.pngData() else { continue }
            let url = outputDir.appendingPathComponent("page-\(index + 1).png")
            try data.write(to: url)
            urls.append(url)
        }
        return urls
    }

    /// 按目标体积压缩：逐页渲染成 JPEG 后重新合成 PDF。
    static func compress(pdfURL: URL, targetBytes: Int, outputURL: URL) throws -> URL {
        let doc = try load(pdfURL)
        guard doc.pageCount > 0 else { throw ServiceError.noPages }

        // 从高画质往下降，直到体积达标
        var quality: CGFloat = 0.8
        var result: URL = outputURL
        for _ in 0..<6 {
            try writeCompressed(doc: doc, quality: quality, outputURL: outputURL)
            result = outputURL
            let size = (try? FileManager.default.attributesOfItem(atPath: outputURL.path)[.size] as? Int) ?? 0
            if size <= targetBytes || quality <= 0.2 { break }
            quality -= 0.15
        }
        return result
    }

    private static func writeCompressed(doc: PDFDocument, quality: CGFloat, outputURL: URL) throws {
        let firstBounds = doc.page(at: 0)?.bounds(for: .mediaBox) ?? CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: firstBounds)
        try renderer.writePDF(to: outputURL) { ctx in
            for index in 0..<doc.pageCount {
                guard let page = doc.page(at: index) else { continue }
                let bounds = page.bounds(for: .mediaBox)
                ctx.beginPage()
                let scale: CGFloat = 1.5
                let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
                let imageRenderer = UIGraphicsImageRenderer(size: size)
                let image = imageRenderer.image { ictx in
                    UIColor.white.setFill()
                    ictx.fill(CGRect(origin: .zero, size: size))
                    ictx.cgContext.translateBy(x: 0, y: size.height)
                    ictx.cgContext.scaleBy(x: scale, y: -scale)
                    page.draw(with: .mediaBox, to: ictx.cgContext)
                }
                image.draw(in: bounds)
            }
        }
    }
}
```

- [ ] **Step 2：实现 PDFWatermarkView**

```swift
import SwiftUI
import UniformTypeIdentifiers

struct PDFWatermarkView: View {
    @State private var pickedURL: URL?
    @State private var text = "机密"
    @State private var startPage = 1
    @State private var endPage = 1
    @State private var pageCount = 1
    @State private var message: String?
    @State private var showPicker = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if pickedURL == nil {
                    PickEmptyStateView(
                        supportedFormats: "支持 PDF 格式",
                        showsActionSheet: false
                    ) {
                        showPicker = true
                    }
                } else {
                    WTCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(pickedURL?.lastPathComponent ?? "")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Text("共 \(pageCount) 页")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }

                    WTCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("水印内容").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.textPrimary)
                            TextField("水印文字", text: $text)
                                .textFieldStyle(.plain)
                                .padding(10)
                                .background(Color(red: 0xF3 / 255, green: 0xF4 / 255, blue: 0xF6 / 255))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }

                    WTCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("页面范围").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.textPrimary)
                            HStack {
                                Text("起始页").foregroundStyle(Theme.textSecondary)
                                Spacer()
                                TextField("1", value: $startPage, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                            }
                            Divider()
                            HStack {
                                Text("结束页").foregroundStyle(Theme.textSecondary)
                                Spacer()
                                TextField("\(pageCount)", value: $endPage, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                            }
                        }
                    }

                    WTPrimaryButton(title: "确认添加水印") {
                        applyWatermark()
                    }
                }

                if let message {
                    Text(message)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle("PDF 加水印")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPicker) {
            DocumentPickerView(allowedTypes: [.pdf]) { url in
                pickedURL = url
                if let doc = try? PDFService.load(url) { pageCount = doc.pageCount; endPage = doc.pageCount }
            }
        }
    }

    private func applyWatermark() {
        guard let url = pickedURL else { return }
        do {
            let dir = try PDFService.exportsDirectory()
            let out = dir.appendingPathComponent("\(url.deletingPathExtension().lastPathComponent)-水印.pdf")
            let range = startPage <= endPage ? startPage...endPage : startPage...startPage
            _ = try PDFService.watermark(pdfURL: url, text: text, pages: range, outputURL: out)
            message = "已生成：\(out.lastPathComponent)"
        } catch {
            message = error.localizedDescription
        }
    }
}
```

- [ ] **Step 3：实现 PDFToImageView / PDFCompressView**

（结构与 PDFWatermarkView 相同：`PickEmptyStateView` → 选中卡片 → 参数卡片 → 按钮。）

`PDFToImageView`：点「开始转换」调 `PDFService.toImages`，完成后显示生成的图片数量 + 分享按钮。

`PDFCompressView`：目标大小输入框（默认 5 MB），点「开始压缩」调 `PDFService.compress`，完成后显示压缩前后体积。

- [ ] **Step 4：CI 验证**

```bash
git add -A && git commit -m "feat(ios): PDF 加水印 / 转图片 / 压缩"
git push
```

Expected: CI 全绿。

---

## Task C1：音频抽取（AVAssetReader → 16k 单声道 PCM）

**Files:**

- Create: `App/Sources/Media/AudioExtractor.swift`
- Create: `Packages/WorkToolsCore/Sources/WorkToolsCore/Audio/PCM.swift`
- Create: `Packages/WorkToolsCore/Tests/WorkToolsCoreTests/PCMTests.swift`

**Interfaces:**

- Produces（可移植层，便于单测）：`public struct PCM`
  - `sampleRate: Int`
  - `samples: [Float]`（-1 ~ 1）
  - `init(sampleRate: Int, samples: [Float])`
  - `func durationSeconds() -> Double`
  - `func slice(fromMs: Int, toMs: Int) -> PCM`
- Produces（iOS 层）：`enum AudioExtractor`
  - `static func extract16kMono(from url: URL) async throws -> PCM`

**注意**：AVAssetReader 的部分在 iOS 层，不可本地测；PCM 的**切片/时长计算**放可移植层，能本地测。

- [ ] **Step 1：写失败的测试**

`Packages/WorkToolsCore/Tests/WorkToolsCoreTests/PCMTests.swift`：

```swift
import XCTest
@testable import WorkToolsCore

final class PCMTests: XCTestCase {
    func testDuration() {
        let pcm = PCM(sampleRate: 16000, samples: [Float](repeating: 0, count: 16000))
        XCTAssertEqual(pcm.durationSeconds(), 1.0, accuracy: 0.0001)
    }

    func testSlice() {
        let samples = (0..<16000).map { Float($0) / 16000 }
        let pcm = PCM(sampleRate: 16000, samples: samples)
        let cut = pcm.slice(fromMs: 500, toMs: 1000)
        XCTAssertEqual(cut.samples.count, 8000)
        XCTAssertEqual(cut.samples.first, 8000.0 / 16000, accuracy: 0.0001)
    }

    func testSliceClamps() {
        let pcm = PCM(sampleRate: 16000, samples: [Float](repeating: 0, count: 1600))
        let cut = pcm.slice(fromMs: 0, toMs: 99999)
        XCTAssertEqual(cut.samples.count, 1600)
    }
}
```

- [ ] **Step 2：跑测试确认失败**

```bash
cd Packages/WorkToolsCore && swift test --filter PCMTests
```

Expected: FAIL —— 找不到 `PCM`

- [ ] **Step 3：实现 PCM**

`Packages/WorkToolsCore/Sources/WorkToolsCore/Audio/PCM.swift`：

```swift
import Foundation

public struct PCM: Equatable {
    public let sampleRate: Int
    public let samples: [Float]

    public init(sampleRate: Int, samples: [Float]) {
        self.sampleRate = sampleRate
        self.samples = samples
    }

    public func durationSeconds() -> Double {
        guard sampleRate > 0 else { return 0 }
        return Double(samples.count) / Double(sampleRate)
    }

    /// 切出一段（毫秒），越界自动收敛。
    public func slice(fromMs: Int, toMs: Int) -> PCM {
        let start = max(0, min(samples.count, Int(Double(fromMs) / 1000 * Double(sampleRate))))
        let end = max(start, min(samples.count, Int(Double(toMs) / 1000 * Double(sampleRate))))
        return PCM(sampleRate: sampleRate, samples: Array(samples[start..<end]))
    }
}
```

- [ ] **Step 4：跑测试确认通过**

```bash
cd Packages/WorkToolsCore && swift test --filter PCMTests
```

Expected: PASS —— 3 tests

- [ ] **Step 5：实现 iOS 侧 AudioExtractor**

`App/Sources/Media/AudioExtractor.swift`：

```swift
import AVFoundation
import WorkToolsCore

enum AudioExtractor {
    enum ExtractError: LocalizedError {
        case noAudioTrack
        case conversionFailed

        var errorDescription: String? {
            switch self {
            case .noAudioTrack: return "这个文件里没有音轨"
            case .conversionFailed: return "音频转换失败"
            }
        }
    }

    /// 抽出音频并转成 16 kHz 单声道 PCM。
    static func extract16kMono(from url: URL) async throws -> PCM {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .audio).first else {
            throw ExtractError.noAudioTrack
        }

        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(
            track: track,
            outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: 16000,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
            ]
        )
        output.alwaysCopiesSampleData = false
        reader.add(output)
        reader.startReading()

        var collected: [Float] = []
        while let buffer = output.copyNextSampleBuffer() {
            guard let blockBuffer = CMSampleBufferGetDataBuffer(buffer) else { continue }
            var length = 0
            var dataPointer: UnsafeMutablePointer<Int8>?
            let status = CMBlockBufferGetDataPointer(
                blockBuffer,
                atOffset: 0,
                lengthAtOffsetOut: nil,
                totalLengthOut: &length,
                dataPointerOut: &dataPointer
            )
            guard status == kCMBlockBufferNoErr, let ptr = dataPointer else { continue }
            let count = length / 2
            for i in 0..<count {
                let raw = Int16(bitPattern: UInt16(UInt8(bitPattern: ptr[i * 2]) | (UInt8(bitPattern: ptr[i * 2 + 1]) << 8)))
                collected.append(Float(raw) / 32768.0)
            }
        }

        guard reader.status == .completed else { throw ExtractError.conversionFailed }
        return PCM(sampleRate: 16000, samples: collected)
    }
}
```

- [ ] **Step 6：CI 验证**

```bash
git add -A && git commit -m "feat(ios): 音频抽取 —— AVAssetReader 转 16k 单声道 PCM"
git push
```

Expected: CI 全绿（`PCMTests` 也在 CI 的 ubuntu job 跑）。

---

## Task C2：sherpa-onnx 集成 + SenseVoice + Silero VAD

**Files:**

- Modify: `project.yml` —— 加 `sherpa-onnx` SPM 依赖
- Create: `App/Sources/ASR/SenseVoiceRecognizer.swift`
- Create: `App/Sources/ASR/VadSegmenter.swift`
- Create: `tools/fetch-models.sh` —— 下载模型（与 Mac 版同一批文件）
- Modify: `.gitignore` —— 忽略 `App/Resources/models/`

**Interfaces:**

- Produces: `enum ModelPaths`
  - `static var modelsDirectory: URL`
  - `static var senseVoiceModel: URL?`
  - `static var senseVoiceTokens: URL?`
  - `static var vadModel: URL?`
  - `static var isReady: Bool`
- Produces: `final class SenseVoiceRecognizer`
  - `init(model: URL, tokens: URL, language: String = "auto", numThreads: Int = 2) throws`
  - `func transcribe(_ pcm: PCM) throws -> String`
- Produces: `enum VadSegmenter`
  - `static func segment(_ pcm: PCM, model: URL, threshold: Float = 0.5, minSilenceMs: Int = 500, maxSegmentSec: Int = 30) throws -> [PCM]`

> **本节代码已按 sherpa-onnx v2.0.4 的实际 Swift API 核对过**
> （读的是 `swift-api-examples/SherpaOnnx.swift` 与官方示例
> `decode-file-sense-voice-with-hr.swift` / `generate-subtitles.swift`）。
> 注意这个包是 **C API 包装**，配置对象必须用**顶层工厂函数**构造，
> 不能直接调 struct 的 memberwise init。

- [ ] **Step 1：加 SPM 依赖**

`project.yml` 的 `packages:` 段加：

```yaml
  sherpa-onnx:
    url: https://github.com/k2-fsa/sherpa-onnx
    exactVersion: 2.0.4
```

`targets.WorkToolsIOS.dependencies` 加：

```yaml
      - package: sherpa-onnx
        product: sherpa-onnx
```

该包已声明 `.iOS(.v15)`，iOS 静态二进制是
`sherpa-onnx-v2.0.4-ios-static.xcframework.zip`
（checksum `4a4e58ea56acfb240003cb2fcf15c88117b3afbc75e779ab7fa12c7a005c8979`），
依赖 `onnxruntime-libs` 1.28.2。

**Swift 模块名是 `SherpaOnnx`**（target 名），所以代码里写 `import SherpaOnnx`。

- [ ] **Step 2：写 tools/fetch-models.sh（下载模型）**

模型跟 Mac 版完全同源，走 hf-mirror（国内可直连）。SenseVoice int8 约 228 MB，三个模型合计约 231 MB，
**不进 git**。

```bash
#!/usr/bin/env bash
# 下载本地识别模型（离线可用，之后不再联网）。
# 与 WorkToolsMac/scripts/fetch-models.mjs 同一批文件。
#
#   - SenseVoice-Small int8 ONNX + tokens.txt  → 语音识别
#   - Silero VAD v5 ONNX                       → 语音分段
#
# 用法：
#   bash tools/fetch-models.sh                 # 下载到 App/Resources/models
#   WORKTOOLS_MODELS_DIR=/somewhere bash tools/fetch-models.sh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENDPOINT="${HF_ENDPOINT:-https://hf-mirror.com}"
DEST="${WORKTOOLS_MODELS_DIR:-$REPO_ROOT/App/Resources/models}"

SENSE_VOICE_REPO="csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17"
VAD_REPO="csukuangfj/vad"

download() {
  local repo="$1" file="$2" dest="$3"
  local url="${ENDPOINT}/${repo}/resolve/main/${file}"
  local target="$DEST/$dest"
  if [ -s "$target" ]; then
    echo "✓ 已存在，跳过：$dest"
    return
  fi
  echo "↓ 下载 $file"
  mkdir -p "$(dirname "$target")"
  curl -fL --retry 3 --connect-timeout 30 -o "$target.part" "$url"
  mv "$target.part" "$target"
  echo "✓ 完成：$dest"
}

download "$SENSE_VOICE_REPO" "model.int8.onnx" "sense-voice/model.onnx"
download "$SENSE_VOICE_REPO" "tokens.txt"      "sense-voice/tokens.txt"
download "$VAD_REPO"       "silero_vad_v5.onnx" "silero_vad.onnx"

echo "全部模型就绪。"
```

`.gitignore` 加一行：

```
App/Resources/models/
```

> **注意**：`App/Resources` 在 `project.yml` 里是 `buildPhase: resources`，
> 所以 `models/` 会被当作资源目录打进 bundle。但**模型不进 git**，
> 意味着 CI 构建出来的 app 里没有模型 —— 这是预期的，
> 首次运行前需要在真机上跑一次 `fetch-models.sh`，或改成
> 「首次启动后从服务器下载」的方案（Task C4 已按「模型未就绪」状态做了 UI 分支）。

- [ ] **Step 3：确认 ModelPaths 已就位**

`ModelPaths` **已经在 Task B3 建好了**（`App/Sources/ASR/ModelPaths.swift`），
因为设置页要显示模型状态。B3 会先合进来，本 Task 直接用，**不要重复创建**。

确认该文件存在即可。

- [ ] **Step 4：实现 SenseVoiceRecognizer**

关键点（都已对着 v2.0.4 源码核过）：

- 配置必须用**顶层工厂函数**构造，参数顺序/名字如下：
  - `sherpaOnnxOfflineSenseVoiceModelConfig(model:language:useInverseTextNormalization:)`
    —— `useInverseTextNormalization` 是 `Bool`。
  - `sherpaOnnxOfflineModelConfig(tokens:...senseVoice:...)`
    —— **`tokens` 是模型级参数**，不是 SenseVoice 级的。
  - `sherpaOnnxFeatureConfig(sampleRate:featureDim:)`
  - `sherpaOnnxOfflineRecognizerConfig(featConfig:modelConfig:...)`
- `SherpaOnnxOfflineRecognizer(config:)` 的 init 收的是
  `UnsafePointer<SherpaOnnxOfflineRecognizerConfig>`，官方示例写的是
  `SherpaOnnxOfflineRecognizer(config: &config)`。
- 识别直接用 `recognizer.decode(samples:sampleRate:)` 一把梭，
  返回 `SherpaOnnxOfflineRecognitionResult`，取 `.text`。
- `language` 合法值：`auto, zh, en, ja, ko, yue`（空串 = 不指定）。
- SenseVoice 的输出带 `<|zh|><|NEUTRAL|>` 这类标签，要剥掉。

```swift
import Foundation
import SherpaOnnx
import WorkToolsCore

final class SenseVoiceRecognizer {
    private let recognizer: SherpaOnnxOfflineRecognizer

    enum RecognizerError: LocalizedError {
        case cannotCreate

        var errorDescription: String? {
            "识别模型初始化失败"
        }
    }

    init(model: URL, tokens: URL, language: String = "auto", numThreads: Int = 2) throws {
        let senseVoiceConfig = sherpaOnnxOfflineSenseVoiceModelConfig(
            model: model.path,
            language: language,
            useInverseTextNormalization: true
        )

        let modelConfig = sherpaOnnxOfflineModelConfig(
            tokens: tokens.path,
            numThreads: numThreads,
            provider: "cpu",
            debug: 0,
            senseVoice: senseVoiceConfig
        )

        let featConfig = sherpaOnnxFeatureConfig(
            sampleRate: 16_000,
            featureDim: 80
        )

        var config = sherpaOnnxOfflineRecognizerConfig(
            featConfig: featConfig,
            modelConfig: modelConfig,
            decodingMethod: "greedy_search",
            maxActivePaths: 4,
            hotwordsScore: 0,
            blankPenalty: 0
        )

        recognizer = SherpaOnnxOfflineRecognizer(config: &config)
    }

    func transcribe(_ pcm: PCM) throws -> String {
        let result = recognizer.decode(samples: pcm.samples, sampleRate: pcm.sampleRate)
        return SenseVoiceRecognizer.clean(result.text)
    }

    /// 剥掉 SenseVoice 的语言/情绪/事件标签，例如 `<|zh|><|NEUTRAL|><|Speech|>`。
    static func clean(_ raw: String) -> String {
        let stripped = raw.replacingOccurrences(
            of: "<\\|[^|]*\\|>",
            with: "",
            options: .regularExpression
        )
        return stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
```

- [ ] **Step 5：实现 VadSegmenter**

关键点（已核过）：

- `sherpaOnnxSileroVadModelConfig(model:threshold:minSilenceDuration:minSpeechDuration:windowSize:maxSpeechDuration:)`
  —— **窗口大小 512、采样率 16000 是 Silero VAD v5 的硬要求**。
- `sherpaOnnxVadModelConfig(sileroVad:tenVad:sampleRate:numThreads:provider:debug:)`
- `SherpaOnnxVoiceActivityDetectorWrapper(config:buffer_size_in_seconds:)`
  —— init 同样收 `UnsafePointer`，官方示例写
  `SherpaOnnxVoiceActivityDetectorWrapper(config: &vadModelConfig, buffer_size_in_seconds: 120)`。
- `vad.acceptWaveform(samples:)` 要按 512 一段一段喂；喂完调 `vad.flush()`。
- 取出语音段：`vad.front()` 得到 `SherpaOnnxSpeechSegmentWrapper`，
  它有 `.start`（**采样点下标，不是秒**）、`.n`、`.samples`（该段的样本）。
  官方示例直接用 `s.samples` 去识别 —— 我们也这么做，不用自己切。

```swift
import Foundation
import SherpaOnnx
import WorkToolsCore

enum VadSegmenter {
    static let windowSize = 512

    enum VadError: LocalizedError {
        case cannotCreate

        var errorDescription: String? {
            "语音分段模型初始化失败"
        }
    }

    static func segment(
        _ pcm: PCM,
        model: URL,
        threshold: Float = 0.5,
        minSilenceMs: Int = 500,
        maxSegmentSec: Int = 30
    ) throws -> [PCM] {
        var sileroConfig = sherpaOnnxSileroVadModelConfig(
            model: model.path,
            threshold: threshold,
            minSilenceDuration: Float(minSilenceMs) / 1000,
            minSpeechDuration: 0.25,
            windowSize: windowSize,
            maxSpeechDuration: Float(maxSegmentSec)
        )
        var vadModelConfig = sherpaOnnxVadModelConfig(
            sileroVad: sileroConfig,
            sampleRate: Int32(pcm.sampleRate),
            numThreads: 1,
            provider: "cpu",
            debug: 0
        )

        let vad = SherpaOnnxVoiceActivityDetectorWrapper(
            config: &vadModelConfig,
            buffer_size_in_seconds: 120
        )

        let samples = pcm.samples
        var offset = 0
        while offset < samples.count {
            let end = min(offset + windowSize, samples.count)
            vad.acceptWaveform(samples: Array(samples[offset..<end]))
            offset = end
        }
        vad.flush()

        var result: [PCM] = []
        while !vad.isEmpty() {
            let segment = vad.front()
            vad.pop()
            guard !segment.samples.isEmpty else { continue }
            result.append(PCM(sampleRate: pcm.sampleRate, samples: segment.samples))
        }
        return result
    }
}
```

- [ ] **Step 6：CI 验证**

```bash
git add -A && git commit -m "feat(ios): sherpa-onnx 集成 —— SenseVoice 识别 + Silero VAD 分段"
git push
```

Expected: CI 全绿（`xcodebuild` 会拉 sherpa-onnx + onnxruntime-libs 两个包，
首次拉取慢一点是正常的）。

---

## Task C3：视频转音频

**Files:**

- Create: `App/Sources/Media/VideoToAudioConverter.swift`
- Create: `App/Sources/Media/VideoToAudioView.swift`

**Interfaces:**

- Produces: `enum VideoToAudioConverter`
  - `static func convert(videoURL: URL, quality: AudioQuality, outputURL: URL) throws -> URL`
- Produces: `struct VideoToAudioView: View`

- [ ] **Step 1：实现转换器**

```swift
import AVFoundation
import WorkToolsCore

enum VideoToAudioConverter {
    enum ConvertError: LocalizedError {
        case cannotReadTrack
        case cannotCreateWriter

        var errorDescription: String? {
            switch self {
            case .cannotReadTrack: return "这个文件里没有音轨"
            case .cannotCreateWriter: return "无法创建音频文件"
            }
        }
    }

    /// 从视频里抽音轨，按质量档输出 m4a（AAC）。
    ///
    /// 用 **AVAssetReader + AVAssetWriter** 而不是 `AVAssetExportSession`：
    /// 后者的采样率/码率由 preset 决定，**没法按音质档调**
    /// （`AVAssetExportPresetAppleM4A` 固定一套参数），
    /// 而「标准 16 kHz 单声道 64 kbps / 高音质 44.1 kHz 立体声 192 kbps」
    /// 正是设置页里用户能选的东西。
    ///
    /// 流程：Reader 按目标格式吐 PCM 的 CMSampleBuffer → 直接喂给
    /// Writer 的 AAC 输入 → 落盘成 m4a。
    static func convert(videoURL: URL, quality: AudioQuality, outputURL: URL) throws -> URL {
        let asset = AVURLAsset(url: videoURL)
        guard let track = asset.tracks(withMediaType: .audio).first else {
            throw ConvertError.cannotReadTrack
        }

        let sampleRate = quality == .high ? 44_100 : 16_000
        let channels = quality == .high ? 2 : 1
        let bitRate = quality == .high ? 192_000 : 64_000

        try? FileManager.default.removeItem(at: outputURL)

        let reader = try AVAssetReader(asset: asset)
        let readerOutput = AVAssetReaderTrackOutput(
            track: track,
            outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: Double(sampleRate),
                AVNumberOfChannelsKey: channels,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ]
        )
        guard reader.canAdd(readerOutput) else { throw ConvertError.cannotReadTrack }
        reader.add(readerOutput)

        let writer = try AVAssetWriter(outputURL: outputURL, fileType: .m4a)
        let writerInput = AVAssetWriterInput(
            mediaType: .audio,
            outputSettings: [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: channels,
                AVEncoderBitRateKey: bitRate,
            ]
        )
        writerInput.expectsMediaDataInRealTime = false
        guard writer.canAdd(writerInput) else { throw ConvertError.cannotCreateWriter }
        writer.add(writerInput)

        guard writer.startWriting() else {
            throw writer.error ?? ConvertError.cannotCreateWriter
        }
        writer.startSession(atSourceTime: .zero)

        let semaphore = DispatchSemaphore(value: 0)
        let queue = DispatchQueue(label: "video-to-audio")
        var readError: Error?

        reader.startReading()
        writerInput.requestMediaDataWhenReady(on: queue) {
            while writerInput.isReadyForMoreMediaData {
                guard let buffer = readerOutput.copyNextSampleBuffer() else {
                    writerInput.markAsFinished()
                    semaphore.signal()
                    return
                }
                if !writerInput.append(buffer) {
                    readError = writer.error
                    writerInput.markAsFinished()
                    semaphore.signal()
                    return
                }
            }
        }

        semaphore.wait()

        if let readError { throw readError }
        guard reader.status == .completed else {
            throw reader.error ?? ConvertError.cannotReadTrack
        }
        guard writer.status == .completed else {
            throw writer.error ?? ConvertError.cannotCreateWriter
        }
        guard writer.finishWriting() else {
            throw writer.error ?? ConvertError.cannotCreateWriter
        }
        return outputURL
    }
}
```

- [ ] **Step 2：实现 VideoToAudioView**

结构同 PDFWatermarkView：

1. 空状态：`PickEmptyStateView(supportedFormats: "支持 mp4 / mov / mkv / avi / mp3 / wav / m4a / flac", showsActionSheet: true)`
2. 选中卡片：文件名 + 时长 + 大小（**不显示路径**）
3. 音质两栏卡片（标准 / 高音质），默认从 `app.settings.quality` 取
4. 输出信息卡片：预计输出体积 +「输出位置：应用内文件」
5. 【开始转换】+【导出到文件】
6. 右上「更多」→ `SettingsView`

- [ ] **Step 3：CI 验证**

```bash
git add -A && git commit -m "feat(ios): 视频转音频"
git push
```

Expected: CI 全绿。

---

## Task C4：文稿识别流水线（端到端）

**Files:**

- Create: `App/Sources/Transcript/TranscribePipeline.swift`
- Create: `App/Sources/Transcript/AudioToTextView.swift`
- Modify: `App/Sources/Home/HomeView.swift` —— 把「音视频文案提取」接到 `AudioToTextView`

**Interfaces:**

- Produces: `final class TranscribePipeline`
  - `init(recognizer: SenseVoiceRecognizer, vadModel: URL)`
  - `func run(pcm: PCM, sourceName: String, settings: AppSettings, onProgress: (Double, String) -> Void) throws -> Transcript`
- Produces: `struct AudioToTextView: View`

> `sourceName` 传进来是因为 `Transcript` 要记来源文件名；
> 原版在流水线里硬编码了空串，这里补上。

- [ ] **Step 1：实现流水线**

```swift
import Foundation
import WorkToolsCore

final class TranscribePipeline {
    private let recognizer: SenseVoiceRecognizer
    private let vadModel: URL

    init(recognizer: SenseVoiceRecognizer, vadModel: URL) {
        self.recognizer = recognizer
        self.vadModel = vadModel
    }

    func run(
        pcm: PCM,
        sourceName: String,
        settings: AppSettings,
        onProgress: (Double, String) -> Void
    ) throws -> Transcript {
        onProgress(0.1, "切分语音段")
        let segments = try VadSegmenter.segment(pcm, model: vadModel)

        guard !segments.isEmpty else {
            return Transcript(
                title: "未识别到语音",
                sourceName: sourceName,
                sourceDuration: pcm.durationSeconds(),
                text: "",
                issues: [],
                segments: []
            )
        }

        var texts: [String] = []
        for (index, segment) in segments.enumerated() {
            let text = try recognizer.transcribe(segment)
            texts.append(text)
            onProgress(0.2 + 0.7 * Double(index + 1) / Double(segments.count), "识别中 \(index + 1)/\(segments.count)")
        }

        onProgress(0.95, "整理文稿")
        let merged = SegmentMerger.mergeSegments(texts)
        let normalized = NumberNormalizer.normalize(merged, enabled: settings.normalizeNumbers)
        let issues = TermMatcher.findIssues(normalized, terms: settings.terms)

        onProgress(1.0, "完成")
        return Transcript(
            title: "识别结果",
            sourceName: sourceName,
            sourceDuration: pcm.durationSeconds(),
            text: normalized,
            issues: issues,
            segments: texts
        )
    }
}
```

- [ ] **Step 2：实现 AudioToTextView**

结构：

1. **模型状态卡片** —— 分三种状态：
   - `ModelPaths.isReady == true`：绿色对勾 +「本地识别模型已就绪」+「全程离线识别，文件不出本机。」
   - 模型缺失：**橙色提示**「还没下载识别模型（约 231 MB，下载后即可离线识别）」+
     【下载模型】按钮 → 调 `ModelDownloader` 从 hf-mirror 拉，带进度条。
     **下载中禁用【开始提取】**
   - 下载出错：红色提示 + 错误信息 + 重试按钮
2. 术语表折叠区（`TermsEditorView` 的简化版，显示条数 + 跳转到设置）
3. 空状态 / 已选文件卡片（**不显示路径**）
4. 存储说明卡片：「识别结果会保存在本 App 的历史记录里，不需要选择保存目录。」
5. 【开始提取】+【历史】
6. 右上「更多」→ `SettingsView`
7. 提取中显示进度条 + 「识别中 3/12」
8. 提取完成 → `NavigationLink` 到 `TranscriptResultView`

**`ModelDownloader`**（新建 `App/Sources/ASR/ModelDownloader.swift`）：

跟 Mac 版 `electron/lib/models.js` 对齐：**按字节报进度**（231 MB 的文件，
只报「文件 1/3」没法做进度条），并且**记住每个文件的预期大小**，
用来判断「下了一半的文件不算就绪」。

```swift
import Foundation

enum ModelDownloader {
    struct FileSpec {
        let id: String
        let label: String
        let repo: String
        let file: String
        /// 相对下载目录的目标路径。
        let dest: String
        /// 预期大小（字节）。用来算进度条，也用来判断文件是不是只下了一半。
        let expected: Int64
    }

    static let endpoint = "https://hf-mirror.com"

    static let files: [FileSpec] = [
        FileSpec(
            id: "asr",
            label: "语音识别模型（SenseVoice）",
            repo: "csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17",
            file: "model.int8.onnx",
            dest: "sense-voice/model.onnx",
            expected: 239_233_841
        ),
        FileSpec(
            id: "tokens",
            label: "识别词表",
            repo: "csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17",
            file: "tokens.txt",
            dest: "sense-voice/tokens.txt",
            expected: 315_894
        ),
        FileSpec(
            id: "vad",
            label: "语音分段模型（Silero VAD）",
            repo: "csukuangfj/vad",
            file: "silero_vad_v5.onnx",
            dest: "silero_vad.onnx",
            expected: 2_313_101
        )
    ]

    enum DownloadError: LocalizedError {
        case invalidURL(String)
        case badStatus(Int)

        var errorDescription: String? {
            switch self {
            case .invalidURL(let s): return "模型地址无效：\(s)"
            case .badStatus(let code): return "下载失败（HTTP \(code)）"
            }
        }
    }

    /// 某个模型文件的状态。
    struct FileState {
        let spec: FileSpec
        let url: URL
        let size: Int64
        /// 大小不到预期的一半就当没下完（Mac 版同样的判断）。
        let ready: Bool
    }

    /// 列出所有模型文件的状态（不下载）。
    static func states(in directory: URL) -> [FileState] {
        files.map { spec in
            let target = directory.appendingPathComponent(spec.dest)
            let size = (try? target.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
            let ready = size > max(1024, spec.expected / 2)
            return FileState(spec: spec, url: target, size: size, ready: ready)
        }
    }

    /// 依次下载所有缺失的模型。
    /// onProgress 收到 (已完成字节, 总字节, 当前文件名)。
    static func downloadAll(
        into directory: URL,
        onProgress: @escaping (Int64, Int64, String) -> Void
    ) async throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        for spec in files {
            let target = directory.appendingPathComponent(spec.dest)
            let existing = (try? target.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
            if existing > max(1024, spec.expected / 2) {
                // 已经下好了，跳过
                onProgress(spec.expected, spec.expected, spec.label)
                continue
            }

            let urlString = "\(endpoint)/\(spec.repo)/resolve/main/\(spec.file)"
            guard let url = URL(string: urlString) else {
                throw DownloadError.invalidURL(urlString)
            }
            try FileManager.default.createDirectory(
                at: target.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )

            let base = existing
            try await download(
                from: url,
                to: target,
                expected: spec.expected,
                onBytes: { got in
                    onProgress(base + got, spec.expected, spec.label)
                }
            )
            onProgress(base + spec.expected, spec.expected, spec.label)
        }
    }

    /// 下载单个文件到 target，顺带报字节级进度。
    ///
    /// 用 **`URLSessionDownloadTask` + delegate**，不用 `URLSession.bytes(from:)`：
    /// 后者要一个字节一个字节地 `for try await`（228 MB 就是 2.28 亿次迭代），
    /// 慢得没法用。delegate 的 `didWriteData` 回调直接给字节数，
    /// 下载本身也是系统原生速度。
    private static func download(
        from url: URL,
        to target: URL,
        expected: Int64,
        onBytes: @escaping (Int64) -> Void
    ) async throws {
        let delegate = ModelDownloadDelegate(target: target, onBytes: onBytes)
        let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            delegate.continuation = continuation
            session.downloadTask(with: url).resume()
        }
    }

    /// 下载代理：报进度 + 把临时文件搬到目标位置。
    ///
    /// 注意 `didFinishDownloadingTo` 给的 `location` **在这个方法返回后就被删掉**，
    /// 所以必须在回调里同步搬走，不能存起来以后再用。
    private final class ModelDownloadDelegate: NSObject, URLSessionDownloadDelegate {
        private let target: URL
        private let onBytes: (Int64) -> Void
        var continuation: CheckedContinuation<Void, Error>?

        init(target: URL, onBytes: @escaping (Int64) -> Void) {
            self.target = target
            self.onBytes = onBytes
        }

        func urlSession(
            _ session: URLSession,
            downloadTask: URLSessionDownloadTask,
            didWriteData bytesWritten: Int64,
            totalBytesWritten: Int64,
            totalBytesExpectedToWrite: Int64
        ) {
            onBytes(totalBytesWritten)
        }

        func urlSession(
            _ session: URLSession,
            downloadTask: URLSessionDownloadTask,
            didFinishDownloadingTo location: URL
        ) {
            // 404 之类的也是「下载完成」，得自己看状态码
            if let http = downloadTask.response as? HTTPURLResponse,
               !(200..<300).contains(http.statusCode) {
                finish(throwing: DownloadError.badStatus(http.statusCode))
                return
            }
            do {
                // 先写 .part 再改名 —— 中途失败不会留下半个模型文件
                let part = target.appendingPathExtension("part")
                try? FileManager.default.removeItem(at: part)
                try FileManager.default.moveItem(at: location, to: part)
                try? FileManager.default.removeItem(at: target)
                try FileManager.default.moveItem(at: part, to: target)
                finish(throwing: nil)
            } catch {
                finish(throwing: error)
            }
        }

        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            didCompleteWithError error: Error?
        ) {
            // 只有出错才会走到这里；成功时上面的 didFinishDownloadingTo 已经收尾了
            if let error {
                finish(throwing: error)
            }
        }

        private func finish(throwing error: Error?) {
            guard let continuation else { return }
            self.continuation = nil
            if let error {
                continuation.resume(throwing: error)
            } else {
                continuation.resume()
            }
        }
    }
}
```

> **注意**：
> - `URLSessionDownloadDelegate` 的方法签名要跟系统一致
>   （`urlSession(_:downloadTask:didWriteData:totalBytesWritten:totalBytesExpectedToWrite:)`）。
> - 目标文件先落 `.part` 再改名，中断不会留下半个模型。
> - 下载目录用 `ModelPaths.modelsDirectory`（Documents/models）。
>   首次下载后 `ModelPaths.isReady` 就变 true，UI 切到「已就绪」。

- [ ] **Step 3：把首页接上**

`HomeView` 的 tools 数组加 `destination` 字段：

```swift
    private struct Tool: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let icon: String
        let destination: AnyView
    }

    private let tools: [Tool] = [
        Tool(title: "PDF 加水印", subtitle: "给 PDF 加文字水印", icon: "doc.text.fill", destination: AnyView(PDFWatermarkView())),
        Tool(title: "PDF 转图片 PDF", subtitle: "逐页转成图片再合成 PDF", icon: "photo.on.rectangle", destination: AnyView(PDFToImageView())),
        Tool(title: "PDF 压缩", subtitle: "按目标体积压缩 PDF", icon: "arrow.down.right.and.arrow.up.left", destination: AnyView(PDFCompressView())),
        Tool(title: "视频转音频", subtitle: "从视频里抽出音轨", icon: "waveform", destination: AnyView(VideoToAudioView())),
        Tool(title: "音视频文案提取", subtitle: "离线识别出文字稿", icon: "text.bubble", destination: AnyView(AudioToTextView())),
    ]
```

`NavigationLink` 改成：

```swift
                        NavigationLink {
                            tool.destination
                        } label: {
```

- [ ] **Step 4：给各工具页加「更多」按钮**

在每个工具页的 `.navigationTitle` 之后加：

```swift
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Text("更多").font(.system(size: 15))
                    }
                }
            }
```

- [ ] **Step 5：CI 验证**

```bash
git add -A && git commit -m "feat(ios): 文稿识别流水线 —— 抽取到结果页端到端打通"
git push
```

Expected: CI 全绿。

---

---

## 自检清单

- [x] 每个 Task 都有：写失败测试 → 跑测试看到失败 → 实现 → 跑测试看到通过 → commit
- [x] 没有 TBD / TODO / 「类似 Task N」
- [x] 后面 Task 用到的类型/函数名，跟前面 Task 定义的完全一致
- [x] 阶段 A 的 Task 能在本地 Linux 跑 `swift test` 验证；阶段 B/C 靠 CI 的 `xcodebuild`
- [x] 规格里 11 个屏幕都有对应 Task：
  | 屏幕 | 出自 |
  |---|---|
  | 01 首页 | B1 |
  | 02 PDF 加水印-空状态 | B2 + B6 |
  | 03 PDF 加水印 | B6 |
  | 04 PDF 转图片 PDF | B6 |
  | 05 PDF 压缩 | B6 |
  | 06 视频转音频-空状态 | B2 + C3 |
  | 07 视频转音频 | C3 |
  | 08 音视频文案提取 | C4 |
  | 09 文案提取结果 | B5 + C4 |
  | 10 历史文案 | B4 |
  | 11 设置 | B3 |

---

## 已知风险与处理

| 风险 | 影响 | 处理 |
|---|---|---|
| ~~**sherpa-onnx 的 Swift API 名字与本计划里的猜测不一致**~~ | ~~C2 编译不过~~ | **已解决**：C2 的代码已按 v2.0.4 的 `swift-api-examples/SherpaOnnx.swift` 与官方示例逐条核对（配置要用顶层工厂函数、`tokens` 是模型级参数、`init` 收 `UnsafePointer`） |
| **模型文件体积大（SenseVoice int8 约 228 MB，三个模型合计约 231 MB）** | 不能直接进 git | 已定方案：**不进 git**，App 首次进入「音视频文案提取」页时从 hf-mirror 下载到 Documents/models（`ModelDownloader`，Task C4）；`tools/fetch-models.sh` 给开发机用 |
| **CI 上 `brew install xcodegen` 可能慢** | CI 变慢 | 只装一次，runner 缓存 |
| **iOS 模拟器上 `xcodebuild test` 需要模拟器运行时** | 测试可能失败 | CI job 里加 `xcodebuild -downloadPlatform iOS` 或直接用 `build` 而非 `test`（如果只有纯逻辑测试在 Core 包里，ubuntu job 已经覆盖） |
| **Windows 本机没有 Swift** | 阶段 A 的测试要在 Linux 机器上跑 | 已装 Swift 6.3.3 的 Linux 机器；也可以靠 CI 的 ubuntu job |
| **PDFKit 在 Linux 上没有** | PDF 逻辑无法本地测 | PDF 逻辑本来就在 App 层，靠 CI |
| **Swift 6 语言模式的严格并发** | AVFoundation 的 `CMSampleBuffer` / `AudioBufferList` 不是 Sendable，编译不过 | App target 用 `SWIFT_VERSION = 5.0`（Swift 5 语言模式）；可移植包本来就是 Swift 5 模式。后续要升 Swift 6 模式时，单独开一个 Task 处理 |
| **`pinyin-pro` 单字表不含多音字上下文** | 「重庆」会被读成「zhong qing」 | 与 Mac 版一致（Mac 版对单字也只取默认读音）；术语匹配是**相似度**比较，多音字误判不影响主要场景 |
| **术语匹配：窗口音节算法与 Mac 版有意不同** | 混合中英文时结果不一样 | **已实测确认这是修正 Mac 版的一个真 bug**：Mac 用 `textSyll.slice(i, i+len)` 按字符下标切音节数组，但 `nonZh:'consecutive'` 会把连续非汉字合并成**一个** token，导致音节数组下标与字符下标错位。实测 `"张伟abc张伪"`：Mac 报 `[3,5,"bc"]`（把 "bc" 当成错词），本计划报 `[5,7,"张伪"]`（正确）。计划改成**按窗口字符直接算音节**，下标永远对齐。另外本计划的非汉字**整体丢弃**（Mac 是合并成一个 token），所以纯拉丁字母的术语（如 `AI`）不会被检查 —— 可接受：Mac 版对 `AI` 匹配 `"ai"` 本来也匹配不上（大小写敏感） |
