# 给 macOS 上 AI Agent 的操作手册

> **这份文档是写给 AI Agent 看的，不是写给人看的。**
> 把你（AI Agent）能干的活儿都列出来了，每一步都有「完成判据」。
> 遇到标了 `[需要人]` 的步骤，**停下来把要做的事原样转达给用户**，等用户做完再继续。
>
> 人类可读的版本在 `docs/RUN-ON-IPHONE.md` §2。

---

## 0. 你的任务

把 WorkToolsIOS 这个 iOS App **编译、签名、装到用户手上那台用数据线连着的 iPhone 上，并启动它**。

最终用户看到的效果：iPhone 桌面上出现一个叫「**办公常用工具**」的图标，点开能进首页。

### 0.0 还没拿到代码？先拿代码

这份手册在仓库里。如果你的工作目录还不是仓库，**第一步先克隆**（仓库是私有的，
需要用户自己的 GitHub 凭据）：

```bash
cd ~ && git clone git@github.com:wgcgit/WorkToolsIOS.git
cd WorkToolsIOS && cat docs/MAC-AGENT-RUNBOOK.md     # 就是这份手册
```

克隆不了（SSH 没配、没 PAT）就**停下来问用户**要一个 PAT
（<https://github.com/settings/tokens> 生成，勾 `repo`），不要自己猜凭据。

> 用户如果已经在 Mac 上把仓库克隆好了，就直接进仓库根目录读这份手册。

## 0.1 硬规则（务必遵守）

1. **每一步都要验证，不要假设成功。** 跑完命令要看输出，输出不对就按「失败怎么办」处理。
2. **不要绕过 `[需要人]` 的步骤去猜。** 签名证书和开发者模式必须由真人在真机上操作，猜不出来。
3. **不要删用户的任何东西**，不要动 `~/Library` 里除了「读」以外的操作。
4. **不要为了让编译通过而随意改业务代码。** 如果是代码问题，报告给用户，别自己改。
5. **可以改 `project.yml` 里的 bundle id**（这是必须的，且脚本已经自动做了备份）。
6. **失败了就停下来报告**，别连续重试超过 3 次。
7. 全程用中文跟用户沟通。

## 0.2 环境事实（省得你重新调研）

| 事实 | 值 |
|---|---|
| 仓库地址 | `https://github.com/wgcgit/WorkToolsIOS`（owner = `wgcgit`，就是用户自己的账号） |
| 仓库可见性 | **private** —— 克隆要认证（SSH key 或 PAT） |
| 主分支 | `master` |
| Xcode 工程 | **不入 git**，靠 `project.yml` + XcodeGen 现场生成 |
| XcodeGen 版本 | 2.49.1（CI 里用的就是这个版本） |
| 最低 iOS | 14.0（目标机是 iPhone 11 / iOS 14.2，见 `docs/RUN-ON-IPHONE.md`） |
| Swift Package 依赖 | `sherpa-onnx` 2.0.4（~25 MB）、`onnxruntime-libs` 1.28.2（~15 MB） |
| 首次要下的模型 | 231 MB（走 hf-mirror 镜像，在 App 里点「下载模型」触发，不归你管） |
| 免费 Apple ID 签名有效期 | **7 天** |

---

## Phase 0 · 环境自检 `[自动]`

**目的**：确认这台 Mac 具备编译条件。

```bash
bash tools/mac-preflight.sh
```

（如果在仓库根目录，就 `cd ~/WorkToolsIOS` 后跑。）

**完成判据**：脚本退出码为 0，输出里没有 `[必须]` 行。

**失败怎么办**：

| 输出 | 处置 |
|---|---|
| `[必须] macOS 太旧` | 停下来告诉用户要升级系统 |
| `[必须] Xcode 没装` | `[需要人]` 让用户去 App Store 装 Xcode，**装完必须打开一次让它下完 iOS SDK** |
| `[必须] Xcode 太旧` | `[需要人]` 让用户升级 Xcode。⚠️ 但**上限是 15.x**：见下面的「Xcode 版本闸门」 |
| `[必须] xcodegen 没装` | `[自动]` `brew install xcodegen`；没有 brew 就 `curl -LO https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip && unzip xcodegen.zip && sudo mv xcodegen /usr/local/bin/` |
| `[必须] 当前目录没有 project.yml` | `[自动]` 克隆仓库（见 Phase 0.5） |
| `[注意] 没检测到 iPhone` | `[需要人]` 让用户插数据线、解锁、点「信任此电脑」 |

### Phase 0.2 · Xcode 版本闸门 `[自动]` —— 决定你能不能装到这台手机

**用户的手机是 iPhone 11，系统 iOS 14.2**（本仓库的 deployment target 就是为此降到 14.0 的）。

先把 Xcode 版本查出来：

```bash
xcodebuild -version
```

| Xcode 版本 | 能不能装到 iOS 14.2 的手机 | 你该做什么 |
|---|---|---|
| **15.x**（15.0–15.4） | ✅ 能（Xcode 15 的设备支持下限是 iOS 12） | 走正常流程：编译 → 签名 → 装机 → 启动 |
| **16.x** | ❌ **认不出这台手机**（Xcode 16 的设备支持下限是 iOS 15） | **只编译出 ipa**，然后停下来告诉用户：用 Windows 上的 Sideloadly 装 |
| **26.x** | ❌❌ **连 iOS 14 的包都编不出来**（iOS 26 SDK 底座是 iOS 15） | 同上：只出 ipa，告诉用户换 Xcode 或走 Sideloadly |

> 判断依据要看 `xcrun devicectl list devices` 的输出里**有没有这台 iPhone**，
> 不要只看 Xcode 版本号 —— 以实际列出来的为准。

**如果 Xcode 版本不够装到手机**，执行到 Phase 2 的「无签名真机编译」就停，
把编出来的 ipa 交给用户（用户会在 Windows 上用 Sideloadly 装），
并在 Phase 5 的汇报里说明：**这条路只能出包，装机得用户自己在 Windows 上做**。

### Phase 0.5 · 拿代码 `[自动]`

仓库是私有的，三选一，**优先用已有的**：

```bash
# 先看是不是已经克隆过了
ls ~/WorkToolsIOS/project.yml 2>/dev/null && echo "已经有了"
```

没有的话：

```bash
cd ~
git clone git@github.com:wgcgit/WorkToolsIOS.git     # 需要 SSH key
# 或
git clone https://github.com/wgcgit/WorkToolsIOS.git # Username: wgcgit / Password: <PAT>
```

**失败怎么办**：
- SSH 报 `Permission denied (publickey)` → `[需要人]` 让用户把 `~/.ssh/id_ed25519.pub` 贴到 GitHub 的 Settings → SSH and GPG keys
- HTTPS 报 `Authentication failed` → `[需要人]` 让用户在 <https://github.com/settings/tokens> 生成一个勾了 `repo` 的 PAT

---

## Phase 1 · 生成 Xcode 工程 `[自动]`

```bash
cd ~/WorkToolsIOS
bash tools/gen-project.sh
ls -d WorkToolsIOS.xcodeproj
```

**完成判据**：`WorkToolsIOS.xcodeproj` 目录存在。

---

## Phase 2 · 解析依赖并做一次「无签名真机编译」 `[自动]`

**这一步是整个流程里最重要的一次验证**：它证明源码能在**真机架构**上编译通过
（`sherpa-onnx` 和 `onnxruntime` 必须带 `ios-arm64` 切片，只有这一编译能证明）。

```bash
cd ~/WorkToolsIOS
xcodebuild build \
  -project WorkToolsIOS.xcodeproj \
  -scheme WorkToolsIOS \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build/mac-dd \
  CODE_SIGNING_ALLOWED=NO \
  ONLY_ACTIVE_ARCH=NO \
  -quiet
```

**完成判据**：退出码 0，且 `build/mac-dd/Build/Products/Release-iphoneos/WorkToolsIOS.app` 存在。

顺便验一下架构（可选但推荐）：

```bash
lipo -info build/mac-dd/Build/Products/Release-iphoneos/WorkToolsIOS.app/WorkToolsIOS
# 期望输出里包含 arm64
```

**失败怎么办**：
- 报 `Could not resolve package dependencies` / 下载失败 → `[自动]` 先直连试：
  ```bash
  curl -sI --max-time 20 https://github.com/k2-fsa/sherpa-onnx/releases | head -1
  ```
  不通就 `[需要人]` 让用户开代理并执行：
  ```bash
  git config --global http.proxy  http://127.0.0.1:<端口>
  git config --global https.proxy http://127.0.0.1:<端口>
  ```
  然后删掉缓存重来：`rm -rf ~/Library/Caches/org.swift.swiftpm`
- 报 `Missing required API` / 找不到 `SherpaOnnxC` → 把完整报错贴给用户，别自己猜

---

## Phase 3 · 签名 `[需要人] + [自动]`

### 3.1 `[需要人]` —— 必须人来做，你做不了

请用户做这三件事，**原样转达**：

> 1. 打开 Xcode → 菜单 **Xcode → Settings…** → **Accounts** 标签 → 左下角 **+** → 选 **Apple ID** → 登录你的 Apple ID（输密码 + 2FA 验证码）
> 2. 手机上（数据线连着 Mac）：**设置 → 通用 → VPN与设备管理** → 找到你的 Apple ID → 点进去 → **信任**
> 3. 手机上：**设置 → 隐私与安全性 → 开发者模式** → 打开 → **按提示重启手机**；重启后再进去确认一下它还是打开的

> 第 3 步特别容易漏：开发者模式没开的话，App 装上去**点开直接闪退**，
> 而且系统的提示**只出现一次**，很多人根本不知道要去开。

等用户回复「做完了」再往下。

### 3.2 `[自动]` —— 编译 + 装机 + 启动

用户确认上面做完了之后，直接跑这个脚本：

```bash
cd ~/WorkToolsIOS
bash tools/mac-preflight.sh     # 再确认一遍
bash tools/mac-install.sh
```

这个脚本会依次做：找设备 UDID → 检查 iOS 版本 → 从描述文件里解析 `DEVELOPMENT_TEAM`
→ 必要时改 bundle id（自动备份 `project.yml`）→ 生成工程 → 用 Personal Team 编译
→ `devicectl` 装机 → 启动 → 验收。

**完成判据**：脚本最后打印「iPhone 上确实装上了 …」，且没有 `[FAIL]`。

**失败怎么办**：

| 报错 | 原因 | 处置 |
|---|---|---|
| `找不到签名用的 Team` | Apple ID 没在 Xcode 里登录 | 回到 3.1 |
| `Failed to register bundle identifier` | bundle id 被别人占了 | `bash tools/mac-install.sh com.<你的名字>.worktools` 重跑 |
| `Unable to install` / 装不上 | 开发者模式没开 / 没信任证书 / 7 天过期 | 回到 3.1 第 2、3 条；过期就重跑脚本重签 |
| `device not found` | iPhone 没连 / 没解锁 / 没信任 | 让用户插好线、解锁、点信任 |

**注意**：如果 7 天签名过期了，重跑 `bash tools/mac-install.sh` 就能重新签一次，
不用改任何代码。

---

## Phase 4 · 启动后验收 `[自动] + [需要人]`

### 4.1 `[自动]` 确认 App 真的装上了

```bash
xcrun devicectl list devices
xcrun devicectl device info apps --device <UDID> | grep -i worktools
```

### 4.2 `[自动]` 抓启动日志，确认没崩

```bash
# 前台跑 15 秒，把输出存下来
timeout 15 xcrun devicectl device console --device <UDID> > /tmp/wt-console.log 2>&1
grep -iE "crash|fatal|error" /tmp/wt-console.log | head -30
```

**完成判据**：日志里**没有** `fatalError` / `crash`。

> 重点看有没有 `Fatal error: ... SherpaOnnxOfflineRecognizer` 这类。
> 那是模型文件缺失/损坏导致的**必然闪退**。如果出现，检查 App 里的模型下载功能。

### 4.3 `[需要人]` 让用户肉眼确认

转达这句话：

> 1. iPhone 桌面上应该有个蓝色的「**办公常用工具**」图标 —— 看到了吗？
> 2. 点开，首页应该有 **5 张卡片**（PDF 水印 / PDF 转图片 / PDF 压缩 / 视频转音频 / 音视频文案提取），能点进去吗？
> 3. 点「音视频文案提取」→ 点【下载模型】→ 会下 **231 MB**，下完才能识别。让它下完。

> 第 3 条首次要下 231 MB，国内网络走 hf-mirror 镜像，不用梯子，但需要几分钟。
> 这是正常现象，不是 bug。

---

## Phase 5 · 汇报 `[自动]`

给用户一份这样的报告：

```
✅ 已完成
  - 编译：Release 真机架构（arm64），通过
  - 签名：Personal Team（<你的名字>），有效期到 <日期>
  - 装机：<iPhone 名字>，bundle id <bundle id>
  - 启动：正常 / 有崩溃（附日志）

⚠️ 待你确认
  - 桌面图标是否出现
  - 5 个页面能否点开
  - 231 MB 模型是否下完

📌 提醒
  - 免费 Apple ID 的签名 7 天后过期，到时重跑：bash tools/mac-install.sh
```

---

## 附：出问题时先看这张表

| 现象 | 最可能的原因 | 处置 |
|---|---|---|
| Xcode 里没有 iPhone | 没点「信任此电脑」/ 开发者模式没开 | `xcrun devicectl list devices` 看得到吗；让用户重连 |
| 编译报 SPM 下载失败 | 网络 | 配 git proxy + 清 SPM 缓存 |
| 编译报找不到 `SherpaOnnxC` | SPM 没解析完 | 等；或 Xcode → File → Packages → Reset Package Caches |
| 装上了但闪退 | 开发者模式没开 / 没信任证书 / 签名过期 | 三样挨个查 |
| 装上了但一进「音视频文案提取」就闪退 | 模型没下完或损坏 | 让用户重新点【下载模型】 |
| 想改代码重新装 | —— | 改完 `App/Sources` 下的 Swift 文件 → 重跑 `bash tools/mac-install.sh`（约 1 分钟） |
| 改了 `project.yml` | —— | 先 `bash tools/gen-project.sh` 再重跑 install |

## 附：不要做的事

- ❌ 不要改 `App/Sources/` 下的业务代码来「绕过」编译错误 —— 报告给用户
- ❌ 不要删 `~/Library/Developer/Xcode/DerivedData`（除非用户要求，删了要重新下 SPM 依赖）
- ❌ 不要用 `sudo` 干除了装 xcodegen 之外的事
- ❌ 不要把 Apple ID 密码写进任何文件或命令行参数（`xcodebuild` 的 `-allowProvisioningUpdates` 会自己用 Xcode 里存的凭据）
- ❌ 不要上传任何东西到 App Store / TestFlight —— 用户明确说了**只在自己手机上跑**

---

## 附：用户可以直接复制给 Agent 的开场白

> 帮我把 WorkToolsIOS 这个 iOS App 编译、签名、装到我现在用数据线连着的 iPhone 上并启动它。
>
> **先说三件背景事实，别自己重新调研：**
> 1. 目标机是 **iPhone 11，系统 iOS 14.2** —— 这个仓库的 deployment target 就是为它降到
>    **iOS 14.0** 的，所以**不要**把部署目标改回 15/17。
> 2. **Xcode 16 及以上认不出 iOS 14.2 的手机**（设备支持下限是 iOS 15），
>    **Xcode 26 连 iOS 14 的包都编不出来**（iOS 26 SDK 底座是 iOS 15）。
>    先跑 `xcodebuild -version` 和 `xcrun devicectl list devices`：
>    - 设备列表里**看得到这台 iPhone** → 走完整流程（编译 → 签名 → 装机 → 启动）
>    - **看不到** → 只把 ipa 编出来给我，我自己在 Windows 上用 Sideloadly 装。
>      别在这件事上反复重试，也别为了"能装上"去改部署目标或改业务代码。
> 3. 操作手册在仓库里：`docs/MAC-AGENT-RUNBOOK.md`（仓库是私有的，
>    `git@github.com:wgcgit/WorkToolsIOS.git`；如果克隆不了，跟我要一个 PAT）。
>
> 手册里每一步都有「完成判据」，请一步步做、一步步验证。
> 标了 `[需要人]` 的步骤停下来把要做的事告诉我，我做完再继续。
> 不要改业务代码来绕过编译错误 —— 报给我。
>
> 仓库里有两个现成的脚本能省事：
> - `bash tools/mac-preflight.sh` —— 环境自检
> - `bash tools/mac-install.sh` —— 编译 + 签名 + 装机 + 启动 + 验收
