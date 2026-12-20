# 把 App 装到自己的 iPhone 上跑起来

> 目标：**不上架**，只在自己的一台 iPhone 上把这个 App 装上、跑起来、能用。
> 适用人群：开发机是 Windows（本项目的实际情况），但手上有一台 iPhone。

---

## ⚠️ 先看这条：目标机是 iPhone 11 / iOS 14.2

本项目的 **deployment target 是 iOS 14.0**，为的是能装到 **iPhone 11（iOS 14.2）** 上。
这带来两条**绕不开的工具链约束**，先知道能少走很多弯路：

| 约束 | 原因 | 怎么办 |
|---|---|---|
| **Xcode 26 编不出这个包** | iOS 26 SDK 的底座（`SDKSettings.json` 里的 `MinimumDeploymentTarget`）是 **iOS 15.0**，deployment target 14.0 会被 SDK 拒掉 | 用 **Xcode 15.x / 16.x**；或者**直接用 CI 产出的 ipa**（CI 跑的是 Xcode 16.4，正好支持降到 iOS 12） |
| **Xcode 16+ 认不出 iOS 14.2 的设备** | Xcode 16 的「设备支持下限」是 iOS 15，`devicectl` 装不上去 | 装机走 **Sideloadly**（Windows 上就能跑）或 **TrollStore**（iOS 14.0–14.8.1 支持永久安装） |

> 只有 **Xcode 15.4** 是「既能编出 14.0 的包、又能装到 iOS 14.2 真机上」的版本。
> 但 Xcode 15.4 要求 macOS 14.5 以下的新版本系统，装在 macOS 26 上多半装不了。
>
> **所以对「Windows 开发 + iPhone 11」这个组合，最省事的路线是：**
> **CI 编包 → Windows 上用 Sideloadly 装 → 手机上开 App**（就是下面的「路 B」）。
> 整条路不需要 Mac，也不需要 Xcode 26。

---

## 0. 先看这里：两条路，选一条

| | **路 A：有 Mac** | **路 B：没有 Mac（只有 Windows）** |
|---|---|---|
| 需要什么 | 一台 Mac + Xcode | 一个 iPhone + 一个数据线 + **Sideloadly**（Windows 上就能跑） |
| 谁来编译 | 你的 Mac（Xcode） | **GitHub Actions**（已经配好了，本仓库 `ios-device` job） |
| 谁来签名 | Xcode（选你的 Apple ID，勾 "Personal Team"） | Sideloadly（填你的 Apple ID） |
| 签名有效期 | 免费 Apple ID：**7 天** / 付费开发者：**1 年** | 同左 |
| 好处 | 能断点调试、能看日志、改代码秒级重装 | 不用碰 Mac，改代码 → 推 git → CI 出新包 |
| 坏处 | 需要 Mac | 装不了调试器（看日志只能靠 `Console.app` 连着看） |

**建议**：先用**路 B**把 App 装上、确认能用（这条路本仓库已经全部自动化了）；
等确认功能没问题了，如果想改代码调试，再买/借一台 Mac 走路 A。

> **如果你手上已经有 Mac + iPhone** —— 直接看 **§2**，那条路能装、能调、能改代码，
> 是有 Mac 时的推荐路线。（§1 的路 B 留着给「只有 Windows」的情况。）
> 一句话版本：
> ```bash
> # Mac 上
> brew install xcodegen
> git clone git@github.com:wgcgit/WorkToolsIOS.git   # 私有仓库，要先配 SSH key
> cd WorkToolsIOS && bash tools/gen-project.sh && open WorkToolsIOS.xcodeproj
> # 然后在 Xcode 里：Settings → Accounts → 登录 Apple ID
> #                  Target → Signing → Team 选 Personal Team、改 Bundle ID
> #                  选你的 iPhone → ⌘R
> ```
> 完整步骤和所有坑见 §2。

### 路 B 的「一条龙」（三步）

```bash
# ① 拿到并验收 ipa（自动找 CI 上最新的包）
set GITHUB_TOKEN=ghp_xxxx          # GitHub token（勾 repo 权限）
python tools/fetch-ipa.py            # 装完 Sideloadly 后，产出 build/ipa/WorkToolsIOS.ipa

# ② 用 Sideloadly 装（见 §2）
#    选 ipa → 填 Apple ID → 选设备 → Start

# ③ iPhone 上：设置 → 隐私与安全性 → 开发者模式 → 打开
#    然后从桌面点开「办公常用工具」
```

**就这三步。** 细节和报错处理往下看。

---

## 1. 路 B：Windows + Sideloadly（推荐先走这条）

### 1.1 拿到 ipa

本仓库的 CI 每次 push 到 `master` 都会编一个**真机版**（未签名）的 ipa。

**最省事的方式 —— 一条命令**（Windows 上就能跑）：

```bash
# 先准备一个 GitHub token（下载 artifact 必须认证，公开仓库也一样）
#   token 在 https://github.com/settings/tokens 生成，勾 "repo" 就行
set GITHUB_TOKEN=ghp_xxxx        # Windows CMD
export GITHUB_TOKEN=ghp_xxxx     # PowerShell / Git Bash

python tools/fetch-ipa.py
```

它会：找最新一次 CI → 下载 `ios-ipa` artifact → 解开 → **当场验架构** →
告诉你 ipa 在哪儿（`build/ipa/WorkToolsIOS.ipa`）。

> 国内网络连不上 `api.github.com` 就加 `--proxy`（走 gh-proxy.com）。

**手工下载也行**：

1. 打开 <https://github.com/wgcgit/WorkToolsIOS/actions>
2. 选最新的一次 **CI** 运行（commit 是你想装的那个版本）
3. 找到 job **`iOS (真机 ipa，未签名)`**，在它下面的 **Artifacts** 区域
   下载 **`ios-ipa`**（是个 zip，解开里面就是 `WorkToolsIOS.ipa`）

### 1.2 在 Windows 上先验一下这个包

**别跳过这步。** 装之前先确认它是**真机版（arm64）**而不是模拟器版 ——
模拟器包装到 iPhone 上会直接闪退，而且往往是你折腾完签名才发现。

仓库里有个专门干这个的工具（纯 Python，Windows 上就能跑）：

```bash
python tools/check_ipa.py path/to/WorkToolsIOS.ipa
```

输出应该长这样：

```
检查 ipa：WorkToolsIOS.ipa（11.6 MB）
  可执行文件：WorkToolsIOS
  架构：arm64
  平台：iOS（最低 14.0.0，SDK 18.5.0）
  Bundle ID：com.worktools.ios
  版本：1.0.0 (1)
  内嵌框架：SherpaOnnxC.framework, onnxruntime.framework
    SherpaOnnxC.framework：arm64
    onnxruntime.framework：arm64
  签名：未签（正常，用 Sideloadly 签）
  提示：最低系统版本要求 iOS 14.0
[OK] 是能装到 iPhone 上的真机包。
```

如果它说 `[FAIL] 没有 arm64 架构`，那这个包是废的，别浪费时间装。
如果「最低系统版本要求」比手机上的 iOS 还高，那就**装不上**，让 CI 重新编一个
（deployment target 在 `project.yml` 里改，改完要重新 push 才生效）。

### 1.3 装 Sideloadly

Sideloadly 是 Windows / macOS / Linux 都能跑的免费工具，专门干「用你自己的
Apple ID 给一个 ipa 签名并装进 iPhone」这件事。

1. 官网下载：<https://sideloadly.io/>（Windows 版是 `.exe`）
2. 解压/安装后打开
3. 用**数据线**把 iPhone 连到电脑
   - 第一次连会弹「信任此电脑吗」→ 点**信任**
   - iPhone 上「设置 → 隐私与安全性 → 开发者模式」→ **打开**（iOS 16+ 必须）
     - 打开后要**重启手机**
     - **iOS 14 不需要开发者模式**（那是 iOS 16 才引入的），跳过这步
   - iPhone 上「设置 → 通用 → VPN与设备管理」→ 信任你的 Apple ID
     （这一步 Sideloadly 会提示你做）

### 1.4 装 App

Sideloadly 窗口里：

| 字段 | 填什么 |
|---|---|
| **iPhone IP Address** | 一般自动填（USB 连接就是 `127.0.0.1`；Wi-Fi 的话在 iPhone「设置 → 开发者 → Wi-Fi 调试」里能看到 IP） |
| **IPA File** | 选你下载的 `WorkToolsIOS.ipa` |
| **Apple ID** | 填你的 Apple ID（**建议单独用一个没在用的 Apple ID**，见下面的提醒） |
| **Password** | 你的 Apple ID 密码 |
| **Bypass Apple ID** | **不要勾**。这个选项是给「不想用自己的 Apple ID、想去解绑别人的设备」用的，Apple 明确禁止，勾了可能被封号 |
| 右上角 **Start** | 点它 |

等它跑完（几分钟），iPhone 上就会出现「办公常用工具」图标。

### 1.5 关于 Apple ID 的三件事（很重要）

1. **免费 Apple ID 只能签 7 天。** 到期后 App 会闪退打不开，
   重新用 Sideloadly 装一次就行（重新走一遍 1.4）。
   如果想一年不用管，得花 **99 美元/年** 买一个 Apple Developer Program。
2. **别用主 Apple ID。** 免费个人团队签名的设备数上限是 3 台、
   App ID 上限 10 个，而且偶尔 Apple 会风控要求验证。
   **强烈建议注册一个专门的小号**（只需要一个能收验证码的邮箱，
   不需要手机号），专门用来签这个 App。
3. **Apple ID 密码会传给 Sideloadly。** Sideloadly 是本地工具，
   密码不会离开你的电脑，但既然你在用一个第三方工具，
   用小号的意义也在这里。

### 1.6 备选：AltStore / TrollStore

**AltStore**（如果你更希望在 iPhone 上直接装，不想每次开电脑）：

1. iPhone 上装 **AltStore**（或 AltStore 官方的 AltServer）
2. 把 ipa 传到 iPhone 上，用 AltStore 打开它 → 用你的 Apple ID 签名 → 安装
3. AltStore 会每 7 天在后台「刷新」一次续签，不用重装

AltStore 的坑是：**iPhone 必须和电脑连着网**（同一 Wi-Fi 或 USB）才能刷新，
过 7 天没刷新就会失效。

**TrollStore**（iOS 14.0–14.8.1 专属，装完永久有效、不过期、不用电脑）：

1. 先用 Sideloadly（§1.3）在 iPhone 上装一个 **TrollHelperOTA.ipa**
   —— TrollStore 靠的是系统漏洞做永久签名，不需要 Apple ID，也就没有 7 天过期
2. 打开 iPhone 的 **设置 → 通用 → 关于本机**，等它提示「已检测到 OTA 更新」，
   点进去按提示走完，中途会重启一次手机
3. 重启后桌面出现 **TrollStore** 图标 → 打开它 → 右上角 **Settings** →
   装 **Persistence Helper**（装进「提示」App 里）→ 这一步做完 TrollStore 才算装稳
4. 把 ipa 传到 iPhone（隔空投送 / 邮件 / 云盘都行），用 **TrollStore** 打开它安装
5. 装完这个 App 就一直在，没有过期时间

> ⚠️ **别装错安装器**：不同芯片走不同路子。
> - **iPhone 11（A13，arm64e）→ 用 `TrollHelperOTA`** ← 你这台是这个
> - iPhone 5s / 6 / 7 / 8 / X（A8–A11，arm64）→ 才是 `TrollInstallerX`
> - `TrollMisaka` **不是**给 iPhone 11 / iOS 14 用的（它只覆盖 A8/A8X 的 iPad 15.7.2–15.8.6），
>   网上很多教程会误导
>
> iPhone 11 跑 iOS 14.2，正好落在 TrollStore 的支持范围内（14.0–14.8.1）。
> 如果不想被 7 天过期折腾，这是最省心的方案。
> 另外：**装好之后千万别升级系统**（TrollStore 的永久性依赖那个系统漏洞，升级就没了）。

---

## 2. 路 A：有 Mac，用 Xcode 直接装

这条路适合「想改代码、想调试」，也是**有 Mac 时的推荐路线**。

> **⚡ 你 Mac 上有 AI Agent 的话 —— 别手动照着做。**
> 仓库里有一套专门给 AI Agent 的东西：
> - [`docs/MAC-AGENT-RUNBOOK.md`](MAC-AGENT-RUNBOOK.md) —— 分 Phase 的操作手册，
>   每步带「完成判据」，并明确标出哪几步必须人来做
> - `tools/mac-preflight.sh` —— 环境自检（一条命令）
> - `tools/mac-install.sh` —— 编译 + 签名 + 装机 + 启动 + 验收（一条命令）
>
> 把 `docs/MAC-AGENT-RUNBOOK.md` 甩给那个 Agent，让它照着跑就行。

### 2.0 开始之前先确认三件事

| 检查项 | 要求 | 怎么查 |
|---|---|---|
| macOS 版本 | 14.5 以上（Xcode 16 要求）。⚠️ 若要用 Xcode 装到 iOS 14.2 的手机，见下面那行 | 左上角  → 关于本机 |
| Xcode | **能编出 iOS 14 的包**：**15.x 或 16.x**。⚠️ **Xcode 26 编不出 iOS 14 的包**（SDK 底座是 iOS 15） | `xcodebuild -version` |
| **要装到这台 iPhone 11（iOS 14.2）上** | ⚠️ **必须 Xcode 15.x** —— Xcode 16+ 的设备支持下限是 iOS 15，**认不出这台手机**。Xcode 15.4 要 macOS ≤ 14.5 | `xcodebuild -version` + `xcrun devicectl list devices` 里能看到手机才算数 |
| 网络 | 能连 `github.com` 和 `objects.githubusercontent.com` | 见 §4 排查表 |

磁盘：Xcode 本体十几 GB，SPM 依赖还要再下 ~60 MB。

> **为什么 Xcode 26 不行？** iOS 26 SDK 把自己的最低 deployment target 提到了
> **iOS 15.0**，Xcode 会直接报
> `the range of supported deployment target versions is 15.0 to 26.x`，
> 或者链接时报 `building for iOS 14.0, but linking in dylib built for iOS 15.0`。
> 这跟本项目的代码无关，是 SDK 本身的限制 —— 只能换 Xcode，或者用 CI 出的包。

> **Xcode 16 也不行？** Xcode 16 能编出 14.0 的包，但它的**设备支持下限是 iOS 15**，
> 也就是说 Xcode 认不出 iOS 14.2 的 iPhone，装不上。
> **只有 Xcode 15.4 能既编又能装到 iOS 14.2 的真机。**
> 如果你就是想在 Mac 上直接 ⌘R 装到那台 iPhone 11，装 Xcode 15.4；
> 如果不想折腾 Xcode 版本，走 §1 的 Sideloadly 路线。


### 2.1 装 Xcode

- App Store 搜 "Xcode" 安装，或从 <https://developer.apple.com/download/> 下载
- **第一次打开 Xcode 会自动装 iOS SDK**，等它跑完（十几分钟），
  期间 Xcode 界面可能是空的
- 装完确认命令行工具：
  ```bash
  xcodebuild -version      # 应该输出 Xcode 16.x + Build version
  xcode-select -p          # 应该指向 /Applications/Xcode.app/...
  ```
  如果指向 Command Line Tools：`sudo xcode-select -s /Applications/Xcode.app`

### 2.2 装 XcodeGen（生成 Xcode 工程用）

仓库里的 `.xcodeproj` **不入 git**，每次都是用 `project.yml` 现场生成的。

```bash
# 有 Homebrew 的话（推荐）
brew install xcodegen

# 没有 Homebrew：直接下二进制
cd ~/Downloads
curl -LO https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip
unzip xcodegen.zip
sudo mv xcodegen /usr/local/bin/
xcodegen --version        # 应该是 2.49.1
```

### 2.3 拉代码（**这个仓库是私有的**，要用你的 GitHub 账号）

仓库地址：<https://github.com/wgcgit/WorkToolsIOS>（owner 就是你自己）

**方式一：GitHub Desktop（最省心，Mac 上推荐）**

1. 装 <https://desktop.github.com>
2. 菜单 **File → Clone Repository…**
3. 选 `wgcgit/WorkToolsIOS` → Clone
4. 它会自动处理登录（浏览器里授权一次就行）

**方式二：命令行 + SSH**

```bash
# 1. 有没有现成的 key？
ls ~/.ssh/id_ed25519.pub || ssh-keygen -t ed25519 -C "你的邮箱"

# 2. 复制公钥，粘到 GitHub → Settings → SSH and GPG keys → New SSH key
pbcopy < ~/.ssh/id_ed25519.pub

# 3. 拉代码
cd ~
git clone git@github.com:wgcgit/WorkToolsIOS.git
```

**方式三：命令行 + Personal Access Token**

1. <https://github.com/settings/tokens> → Generate new token (classic) → 勾 `repo`
2. ```bash
   cd ~
   git clone https://github.com/wgcgit/WorkToolsIOS.git
   # Username: wgcgit
   # Password: 粘贴那个 token（GitHub 早就不接受账号密码了）
   ```

### 2.4 生成 Xcode 工程

```bash
cd ~/WorkToolsIOS
bash tools/gen-project.sh      # 等价于 xcodegen generate --spec project.yml
open WorkToolsIOS.xcodeproj
```

**第一次打开会先解析 Swift Package 依赖**（右下角有进度条）：

| 包 | 下载量 | 干什么 |
|---|---|---|
| `sherpa-onnx` 2.0.4 | ~25 MB | 语音识别内核（**含 ios-arm64 真机切片**） |
| `onnxruntime-libs` 1.28.2 | ~34 MB | ONNX 推理引擎 |

> 这两个包在仓库里是**本地镜像**（`Packages/SherpaOnnxIOS/`），不是直接指向上游：
> 上游的清单写死 `platforms: [.iOS(.v15)]`，会把 deployment target 14.0 的依赖解析
> 直接卡死。镜像包的二进制 URL 和 checksum 与上游**逐字一致**，只把清单底座降到
> `.iOS(.v13)` —— 这两个 xcframework 实测的真正最低系统版本就是 **iOS 13.0**。
> 详见 [`Packages/SherpaOnnxIOS/NOTICE.md`](../Packages/SherpaOnnxIOS/NOTICE.md)。

> **网络下不动 github.com？** 先把二进制抓到本地，清单会自动改用本地路径：
> ```bash
> bash tools/fetch-asr-binaries.sh                       # 直连
> PROXY=https://gh-proxy.com bash tools/fetch-asr-binaries.sh   # 走代理
> ```

等它跑完。**别急着点 Run** —— 依赖没下完会报奇怪的错。

### 2.5 登录 Apple ID（拿签名证书）

1. Xcode 菜单 **Xcode → Settings…**（或 ⌘,）→ **Accounts** → 左下角 **+** → **Apple ID**
2. 填 Apple ID + 密码 → 输 2FA 验证码（发到你其他设备上）
3. 登录成功后，右边会多出一个 **Personal Team**（形如 `你的名字 (Personal Team)`）

> 证书是 Apple 发的，需要跟 Apple 的开发者服务通信 —— 这一步**只有 macOS 上的
> Xcode 能做**。用 Apple ID 登录电脑的话 2FA 码会发到手机/其他设备上。

### 2.6 改 Bundle ID（**大概率必须改**）

默认是 `com.worktools.ios`，这个 ID 全网唯一，很可能已经被别人注册了，
Apple 会报 "Failed to register bundle identifier"。

改成你自己的，比如 `com.你的名字.worktools`。**两处都要改**：

1. Xcode 里：左侧点项目图标（蓝色 `WorkToolsIOS`）→ 顶部选 **Target `WorkToolsIOS`**
   → **Signing & Capabilities** → **Bundle Identifier** → 改成 `com.你的名字.worktools`
2. `project.yml` 里：把 `PRODUCT_BUNDLE_IDENTIFIER: com.worktools.ios` 改成一样的
   —— 不改的话，下次跑 `tools/gen-project.sh` 又会被覆盖回去

### 2.7 设置签名

还在 **Signing & Capabilities** 页：

- **Team**：下拉选 **你的名字 (Personal Team)**
- 勾上 **Automatically manage signing**

### 2.8 iPhone 准备

1. **数据线连电脑**，手机解锁，弹出「信任此电脑吗」→ 点**信任**
2. iPhone 上：**设置 → 隐私与安全性 → 开发者模式** → 打开 → **手机会重启**
3. 重启后再进 **设置 → 隐私与安全性 → 开发者模式**，确认还是打开的状态
   （第一次打开需要再确认一次）

> 开发者模式是 iOS 16+ 的硬性要求。没开的话装上去会闪退，
> 而且**提示只在第一次启动时出现一次**，很容易错过。
>
> **iOS 14 不用开开发者模式** —— 这一步跳过。

### 2.9 跑起来

1. Xcode 顶部工具栏的设备下拉框 → 选你的 iPhone
   - **列表里没有？** 打开 **Window → Devices and Simulators** 看它报什么错
2. 点 **▶ Run**（或 **⌘R**）
3. Xcode 会自动编译 → 签名 → 装机 → 启动。第一次要几分钟
4. 装完手机上会多出「**办公常用工具**」图标

### 2.10 第一次可能还要做一次「信任」

如果点开就闪退，或者提示「不受信任的开发者」：

- iPhone：**设置 → 通用 → VPN与设备管理**
- 找到 **开发者 App** → 点你的 Apple ID → **信任**

### 2.11 装完就能用了吗？还差一步

- 首页 5 个卡片里的 **4 个**（PDF 水印 / PDF 转图片 / PDF 压缩 / 视频转音频）
  立刻能用
- **「音视频文案提取」** 第一次用要先点【下载模型】，联网下 **231 MB**
  （国内走 hf-mirror 镜像，不用梯子）。下完才能识别

### 2.12 以后怎么改代码

- 改完 Swift 代码 → 直接 **⌘R**，Xcode 会重新编译装到手机上（几秒钟）
- 改 `project.yml`（比如换了依赖、加了文件）→ 先跑 `bash tools/gen-project.sh` 再 ⌘R
- 语音识别的模型和推理代码在 `Packages/WorkToolsCore`，改完跑 `swift test` 验证

### 2.13 在 Xcode 里看日志 / 断点

- Xcode 直接跑（⌘R）时，底部 Console 面板就是 App 的 `print` 输出
- 可以下断点、单步、看变量 —— 这是路 B（CI 出的包）做不到的

### 2.14 签名有效期

- 免费 Apple ID 签的：**7 天**。到期后 App 打不开，**重新 ⌘R 一次**就好
- 想一年不用管：Apple Developer Program，99 美元/年，选成付费 Team 即可

### 2.15 用 Xcode 打一个 ipa（如果想跟 CI 的产物一致）

```bash
bash tools/build-device.sh Release
# 产物：build/WorkToolsIOS.ipa（**未签名**）
# 签名还是得靠 Xcode 的 Organizer 或者你的证书
```

或者在 Xcode 里：Product → Archive → Distribute App → Ad Hoc / Development。

---

## 3. 装上之后：这些事要知道

### 3.1 第一次用「音视频文案提取」要先下模型（231 MB）

- 模型**不在 app 里**，首次点【下载模型】时联网从 `hf-mirror.com` 拉
- 三个文件、大小分别是：
  | 文件 | 大小 |
  |---|---|
  | `model.int8.onnx`（SenseVoice 识别模型） | 239,233,841 字节 |
  | `tokens.txt`（词表） | 315,894 字节 |
  | `silero_vad_v5.onnx`（语音分段） | 2,313,101 字节 |
- 下完存在 App 的「文档/models」目录里（设置页能看到占用空间）
  - 这个目录**标记了「不进 iCloud 备份」** —— 231 MB 的模型被备份走太浪费，
    删了重下就行
- **国内网络可达**（hf-mirror 是国内镜像），不用梯子
- 下载完**校验字节数**，对不上会删掉让你重下 —— 宁可重下也不能让半个模型
  进到识别器里（那会当场闪退）

> 想省这 231 MB：可以在 Mac 上跑 `bash tools/fetch-models.sh` 把模型放进
> `App/Resources/models/`，然后重新编一个把模型打包进去的 ipa。
> 但这样 ipa 会变成 ~270 MB，装到手机上更慢，而且每次改模型都要重编。

### 3.2 系统版本要求

**iOS 14.0 或更高**（`project.yml` 里的 `deploymentTarget: iOS 14.0`）。
iOS 13 及更低的机器装不上。

代码里凡是 iOS 15/16/17 才有的 SwiftUI API 都做了降级，
统一收口在 [`App/Sources/DesignSystem/Compat.swift`](../App/Sources/DesignSystem/Compat.swift)：

| 功能 | iOS 15+ | iOS 14 上的做法 |
|---|---|---|
| 前景色 | `foregroundStyle` | `foregroundColor` |
| 导航容器 | `NavigationStack` | `NavigationView` |
| 条件跳转 | `navigationDestination(isPresented:)` | 隐藏的 `NavigationLink(isActive:)` |
| 列表背景 | `scrollContentBackground(.hidden)` | `UITableView` 全局外观 |
| 行分隔线 | `listRowSeparatorTint` | `UITableView` 全局外观 |
| 左滑删除 | `swipeActions` | 长按菜单里删除（提示文案同步改） |
| 底部固定区 | `safeAreaInset` | `Spacer` 顶到底 |
| 输入框聚焦 | `@FocusState` | 无（旁边有「添加」按钮，不影响用） |
| 数字输入框 | `TextField(value:format:)` | 字符串中转 |
| 确认弹窗 | `confirmationDialog` | `actionSheet` + `ActionSheet` 结构体（iOS 14 的 `confirmationDialog` 要 iOS 15） |
| 媒体时长 | `await asset.load(.duration)` | 同步的 `asset.duration` |

**iOS 14 上的已知差异**（都是有意为之，不是 bug）：
- 历史列表里删除记录是**长按**而不是左滑（iOS 14 的 SwiftUI `List` 没有左滑手势）
- 术语表输入框点【添加】不会自动聚焦（`@FocusState` 是 iOS 15 才有的）
- 术语表输入框的回车键不触发添加（`.onSubmit` 是 iOS 15 才有的），旁边的【添加】按钮照常

### 3.3 iPad

`TARGETED_DEVICE_FAMILY` 是 `"1,2"`（iPhone + iPad 都能装），
但 Info.plist 只声明了竖屏，所以 iPad 上会竖屏显示、左右留黑边。
能用，但不好看。

### 3.4 App 图标

已经有了（`App/Resources/Assets.xcassets`，纯 Python 生成的 1024 图标，
见 `tools/make-appicon.py`）。桌面上显示「办公常用工具」的蓝色文档图标。

---

## 4. 出问题了怎么查

| 现象 | 大概率原因 | 怎么办 |
|---|---|---|
| Xcode 报 **the range of supported deployment target versions is 15.0 to …** | Xcode 26 的 iOS 26 SDK 底座是 iOS 15，编不出 14.0 的包 | 换 **Xcode 15.x / 16.x**；或直接用 CI 出的 ipa（§1） |
| Xcode 报 **building for iOS 14.0, but linking in dylib built for iOS 15.0** | 同上 | 同上 |
| Xcode 设备列表里没有 iOS 14.2 的 iPhone | Xcode 16+ 的设备支持下限是 iOS 15 | 用 **Xcode 15.4**，或走 Sideloadly / TrollStore（§1） |
| 依赖解析报 **requires minimum platform version 15.0 for the iOS platform** | 用了上游的 `sherpa-onnx` 包 | 本仓库已改成本地镜像包 `Packages/SherpaOnnxIOS`；确认 `project.yml` 里 `sherpa-onnx` 指向的是 `path:` 而不是 `url:` |
| 装的时候报 **bundle id 已被占用** | `com.worktools.ios` 别人也在用 | Sideloadly 里改 bundle id，或者在 `project.yml` 里改成你自己的 |
| 装上了，**点开就闪退** | ① 7 天签名过期 ② 装的是模拟器包 ③ 没开开发者模式 ④ 没信任证书 | 见 §2.8 / §2.10；再跑 `python tools/check_ipa.py` 确认是 arm64 |
| Xcode 报 **Failed to register bundle identifier** | Bundle ID 被别人占了 | 改 Bundle ID（§2.6），**`project.yml` 里也要一起改** |
| Xcode 卡在「Resolve Package Dependencies」 | github.com 连不上 | 跑 `bash tools/fetch-asr-binaries.sh`（可加 `PROXY=` 走代理）把二进制放本地；或改用 §1 的路 B |
| 装完打开是白屏 / 一进去就退 | 缺 `.xcprivacy` 之类资源？ | 正常应该不会；把 Xcode Console 里的报错发我 |
| 装上了，**过几天打不开** | 免费 Apple ID 的 7 天到期 | 重新装一遍；或改用 TrollStore 永久安装（§1.6） |
| **提示开发者模式没开** | iOS 16+ 的硬性要求 | 设置 → 隐私与安全性 → 开发者模式 → 打开 → 重启（**iOS 14 不用**） |
| iOS 14 上历史列表删不掉 | iOS 14 的 List 没有左滑手势，改成了长按菜单 | 长按那条记录 → 删除 |
| 语音识别**一点就闪退** | 模型没下全（以前是这个 bug，现在会提示「下载不完整」并让你重下） | 删掉重下模型 |
| 模型**下载不动** | 网络到不了 hf-mirror | 换个网络/代理；或自己在电脑上把三个文件下好，用「文件」App 传到手机，再从 App 的 Documents 用 iOS 的「文件」App 放进去（路径：我的 iPhone → 办公常用工具 → Documents → models） |
| **PDF 相关的功能没反应** | iOS 的文件访问授权 | 按提示在「设置 → 办公常用工具」里允许「文件」访问 |

---

## 5. 哪些事**必须**在 macOS 上做

Windows 上做不到 / 做不了很不方便的：

### 5.1 必须的（但已经自动化在 CI 上了）

| 事情 | 在哪做 | 备注 |
|---|---|---|
| 编译成 iOS 二进制 | **CI 的 macos-15 runner** | 本仓库已配好，不用你操心 |
| 链接 `sherpa-onnx` / `onnxruntime` 的 arm64 切片 | 同上 | 这两个是二进制 xcframework，只能在 macOS 上链接 |
| 打包成 ipa | 同上 | `tools/build-device.sh` |
| 生成 `.xcodeproj` | **任何装了 XcodeGen 的机器** | `project.yml` 是唯一事实来源，`.xcodeproj` 不入 git |

### 5.2 只有 macOS 能做的（如果你想继续开发）

| 事情 | 为什么必须 macOS |
|---|---|
| **在 Xcode 里跑 / 断点调试** | Xcode 只在 macOS 上 |
| **Xcode 自动签名**（选 Personal Team、生成 provisioning profile） | 证书和描述文件要跟 Apple's Developer 服务交互，这块只有 Xcode 的代码签名服务能做 |
| **模拟器上跑 UI 测试** | `xcodebuild test` 需要模拟器 |
| **Archive / 导出 ipa** | Xcode 的 Archive 流程 macOS 独占 |
| **在真机上跑性能测试 / Instruments** | 同上 |

### 5.3 在 Windows 上也能做的（本仓库已经配好）

| 事情 | 用什么 |
|---|---|
| 改 Swift 代码、写 UI 冒烟测试 | 直接改 `App/Sources`、`App/UITests` |
| 跑纯逻辑的单元测试 | `Packages/WorkToolsCore` → `swift test`（CI 的 ubuntu job） |
| 验证 App 能编译 | CI 的 `ios (xcodebuild)` job |
| 验证 App 能真启动、页面能点开 | CI 的 `iOS (模拟器 UI 冒烟测试)` job（会出每个页面的截图） |
| 验证能装到 iPhone 的真机包 | CI 的 `iOS (真机 ipa，未签名)` job + `tools/check_ipa.py` |
| 装到 iPhone | **Sideloadly**（Windows 版） |

---

## 6. 常用命令速查

```bash
# 生成 Xcode 工程（改了 project.yml 之后要跑）
bash tools/gen-project.sh

# 编译并跑 UI 冒烟测试（在有 Xcode 的机器上）
bash tools/run-ui-tests.sh

# 打真机 ipa（未签名）
bash tools/build-device.sh Release

# 验收 ipa 是不是真机版（Windows 也能跑）
python tools/check_ipa.py build/WorkToolsIOS.ipa

# 下载 CI 上最新的 ipa 并当场验收（Windows 也能跑）
python tools/fetch-ipa.py            # 加 --proxy 走 gh-proxy.com

# 自测上面的验收工具
python tools/selftest-check-ipa.py

# 跑纯逻辑的单元测试（本地有 Swift 的话）
cd Packages/WorkToolsCore && swift test
```
