#!/usr/bin/env bash
# macOS 环境自检 —— 判断「这台 Mac 能不能装这个 App 到 iPhone 上」。
#
# 用法：
#   bash tools/mac-preflight.sh
#
# 退出码：
#   0 = 全部就绪，可以直接跑 tools/mac-install.sh
#   1 = 有硬性缺失（见输出里的 [必须] 标记）
#
# 本脚本只读不写，不会改任何配置。

set -uo pipefail
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

cd "$(dirname "$0")/.."

FAIL=0
WARN=0

ok()   { printf '  [OK]   %s\n' "$1"; }
bad()  { printf '  [必须] %s\n' "$1"; FAIL=$((FAIL + 1)); }
warn() { printf '  [注意] %s\n' "$1"; WARN=$((WARN + 1)); }
info() { printf '         %s\n' "$1"; }

echo "=============================================="
echo " WorkToolsIOS · macOS 环境自检"
echo "=============================================="
echo

# ---------------------------------------------------------------- macOS 版本
echo "[1] macOS"
if sw_vers >/dev/null 2>&1; then
    MACOS_VER="$(sw_vers -productVersion)"
    MACOS_MAJOR="${MACOS_VER%%.*}"
    MACOS_MINOR="$(echo "$MACOS_VER" | cut -d. -f2)"
    info "系统版本 $MACOS_VER"
    # Xcode 16 要求 macOS 14.5；Xcode 15 要求 macOS 13.5
    if [ "$MACOS_MAJOR" -lt 13 ] || { [ "$MACOS_MAJOR" -eq 13 ] && [ "$MACOS_MINOR" -lt 5 ]; }; then
        bad "macOS $MACOS_VER 太旧，至少要 13.5（推荐 14.5+ 装 Xcode 16）"
    else
        ok "macOS $MACOS_VER 够用"
    fi
else
    bad "不是 macOS（sw_vers 不可用）"
fi
echo

# ---------------------------------------------------------------- Xcode
echo "[2] Xcode"
if command -v xcodebuild >/dev/null 2>&1; then
    XCODE_PATH="$(xcode-select -p 2>/dev/null || echo '?')"
    info "xcode-select -p → $XCODE_PATH"
    # 注意：Xcode 也可能装在带版本号的路径下（/Applications/Xcode_16.4.app），
    # 所以不能只认「Xcode.app」—— 要看它是不是 Command Line Tools。
    case "$XCODE_PATH" in
        *CommandLineTools*)
            warn "当前选中的是 Command Line Tools，需要执行：sudo xcode-select -s /Applications/Xcode.app"
            ;;
        *)
            ok "当前选中的是完整的 Xcode"
            ;;
    esac
    XCODE_VER="$(xcodebuild -version 2>/dev/null | head -1 | awk '{print $2}')"
    XCODE_MAJOR="${XCODE_VER%%.*}"
    info "Xcode 版本 $XCODE_VER"
    if [ -n "$XCODE_MAJOR" ] && [ "$XCODE_MAJOR" -lt 15 ]; then
        bad "Xcode $XCODE_VER 太旧，要能装到 iOS 14.2 的机器上，至少需要 Xcode 15"
    elif [ -n "$XCODE_MAJOR" ] && [ "$XCODE_MAJOR" -ge 26 ]; then
        # iOS 26 SDK 的 MinimumDeploymentTarget 是 15.0，deployment target 14.0 会被 SDK 拒掉。
        warn "Xcode $XCODE_VER 的 iOS 26 SDK 底座是 iOS 15，编不出 deployment target 14.0 的包。改用 Xcode 15.x / 16.x，或直接用 CI 产出的 ipa（见 docs/RUN-ON-IPHONE.md）"
    elif [ -n "$XCODE_MAJOR" ]; then
        if [ "$XCODE_MAJOR" -ge 16 ]; then
            warn "Xcode $XCODE_VER 的设备支持下限是 iOS 15，装不到 iOS 14.2 的机器上。要装真机请用 Xcode 15.4，或走 CI ipa + Sideloadly / TrollStore（见 docs/RUN-ON-IPHONE.md）"
        else
            ok "Xcode $XCODE_VER 满足要求（15.x 能编能装）"
        fi
    else
        bad "读不到 Xcode 版本，可能还没装好或首次启动正在下 SDK"
    fi
else
    bad "没找到 xcodebuild，Xcode 没装或没选好"
fi
echo

# ---------------------------------------------------------------- XcodeGen
echo "[3] XcodeGen（用来生成 .xcodeproj，仓库里没提交工程文件）"
if command -v xcodegen >/dev/null 2>&1; then
    XG_VER="$(xcodegen --version 2>/dev/null | head -1)"
    ok "xcodegen 已安装 $XG_VER"
else
    bad "没装 xcodegen。装法：brew install xcodegen  或  下载 https://github.com/yonaskolb/XcodeGen/releases 的 xcodegen.zip 放到 /usr/local/bin/"
fi
echo

# ---------------------------------------------------------------- git / 仓库
echo "[4] 代码"
if command -v git >/dev/null 2>&1; then
    ok "git $(git --version | awk '{print $3}')"
else
    bad "没装 git"
fi
if [ -f project.yml ]; then
    ok "当前目录就是 WorkToolsIOS 仓库（含 project.yml）"
else
    warn "当前目录没有 project.yml —— 脚本要从仓库根目录跑"
fi
if [ -d WorkToolsIOS.xcodeproj ]; then
    ok "WorkToolsIOS.xcodeproj 已存在"
else
    warn "还没有 .xcodeproj，跑 bash tools/gen-project.sh 生成"
fi
echo

# ---------------------------------------------------------------- Apple ID / 签名
echo "[5] 签名凭据（Apple ID + Personal Team）"
if [ -d "$HOME/Library/MobileDevice/Provisioning Profiles" ]; then
    N_PROF="$(find "$HOME/Library/MobileDevice/Provisioning Profiles" -name '*.mobileprovision' 2>/dev/null | wc -l | tr -d ' ')"
    if [ "$N_PROF" -gt 0 ]; then
        ok "找到 $N_PROF 个描述文件，说明 Apple ID 已经在 Xcode 里登录过"
    else
        warn "描述文件目录是空的 —— 需要人手动在 Xcode 里登录 Apple ID"
    fi
else
    warn "没有描述文件目录 —— 需要人手动在 Xcode → Settings → Accounts 登录 Apple ID"
fi
echo

# ---------------------------------------------------------------- iPhone
echo "[6] iPhone（USB 连接）"
if command -v xcrun >/dev/null 2>&1; then
    DEVICES="$(xcrun devicectl list devices 2>/dev/null | grep -i 'iPhone' || true)"
    if [ -n "$DEVICES" ]; then
        ok "检测到 iPhone："
        echo "$DEVICES" | sed 's/^/         /'
    else
        if [ -n "${XCODE_MAJOR:-}" ] && [ "$XCODE_MAJOR" -ge 16 ]; then
            # Xcode 16+ 的设备支持下限是 iOS 15：iOS 14.2 的机器**根本不会出现在列表里**，
            # 所以「没检测到」更可能是 Xcode 版本问题，而不是线没插好。
            warn "没检测到 iPhone。⚠️ Xcode $XCODE_VER 的设备支持下限是 iOS 15 —— iOS 14.2 的机器**连列都不会列出来**，所以大概率是 Xcode 版本问题，不是线的问题"
            info "要装到这台 iOS 14.2 的手机上得用 Xcode 15.x；或者只出 ipa，用 Windows 上的 Sideloadly / TrollStore 装（见 docs/RUN-ON-IPHONE.md）"
        else
            warn "没检测到 iPhone。用数据线连电脑、解锁手机、点「信任此电脑」"
        fi
    fi
else
    warn "没有 xcrun（Xcode 命令行工具缺失）"
fi
echo

# ---------------------------------------------------------------- SPM 缓存
echo "[7] Swift Package 依赖缓存"
SPM_DIR="$HOME/Library/Caches/org.swift.swiftpm"
if [ -d "$SPM_DIR" ]; then
    ok "有 SPM 缓存：$SPM_DIR"
else
    warn "还没有 SPM 缓存 —— 首次构建要下 sherpa-onnx(~25MB) 和 onnxruntime(~34MB)"
    warn "网络下不动的话，先跑 bash tools/fetch-asr-binaries.sh 把二进制放进 Packages/SherpaOnnxIOS/Vendor/，清单会自动改用本地路径"
fi
echo

# ---------------------------------------------------------------- 结论
echo "=============================================="
if [ "$FAIL" -eq 0 ]; then
    echo " 结论：环境就绪，可以跑 tools/mac-install.sh"
    [ "$WARN" -gt 0 ] && echo "       （有 $WARN 项提醒，不挡路）"
    echo "=============================================="
    exit 0
else
    echo " 结论：有 $FAIL 项必须先处理（见上面 [必须]）"
    echo "=============================================="
    exit 1
fi
