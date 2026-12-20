#!/usr/bin/env bash
# 在 macOS 上把 App 编译、签名、装到连接的 iPhone 上、并启动它。
#
# 用法：
#   bash tools/mac-install.sh                  # 用 project.yml 里现有的 bundle id
#   bash tools/mac-install.sh com.me.worktools # 指定一个肯定没被占用的 bundle id
#
# 前置条件（跑之前先过一遍 tools/mac-preflight.sh）：
#   1. Xcode 已装好、已选好（xcode-select -p 指向 /Applications/Xcode.app）
#   2. 有人在 Xcode → Settings → Accounts 里登录过 Apple ID
#   3. iPhone 用数据线连着、解锁了、点了「信任此电脑」、开了开发者模式
#
# 本脚本会做的事：
#   找设备 → 检查 iOS 版本 → 找签名 Team → 改 bundle id → 编译 → 装机 → 启动 → 验收

set -uo pipefail
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

cd "$(dirname "$0")/.."

BUNDLE_ID_ARG="${1:-}"
DERIVED="build/mac-dd"
APP_PATH=""

say()  { printf '\n\033[1m==> %s\033[0m\n' "$1"; }
info() { printf '    %s\n' "$1"; }
fail() { printf '\n\033[31m失败：%s\033[0m\n' "$1"; exit 1; }

say "第 1 步：找 iPhone"

if ! command -v xcrun >/dev/null 2>&1; then
    fail "没有 xcrun。先装 Xcode 并执行 sudo xcode-select -s /Applications/Xcode.app"
fi

UDID="$(python3 - <<'PY'
import json, subprocess, sys, os

# 优先用 devicectl 的 JSON 输出
tmp = "/tmp/devicectl_devices.json"
ok = False
try:
    subprocess.run(["xcrun", "devicectl", "list", "devices",
                    "--json-output", tmp],
                   capture_output=True, timeout=60)
    ok = os.path.exists(tmp)
except Exception:
    pass

if ok:
    try:
        d = json.load(open(tmp))
        for dev in d.get("result", {}).get("devices", []):
            hw = dev.get("hardwareProperties", {})
            props = dev.get("hardwareProperties", {}) or {}
            name = (dev.get("deviceProperties", {}) or {}).get("name", "")
            if name.lower().startswith("iphone"):
                print(hw.get("udid", ""))
                sys.exit(0)
    except Exception:
        pass

# 退路：文本输出
try:
    out = subprocess.run(["xcrun", "xctrace", "list", "devices"],
                         capture_output=True, text=True, timeout=60).stdout
    for line in out.splitlines():
        if "iPhone" in line and "(" in line:
            parts = line.split("(")
            udid = parts[-1].rstrip(")").strip()
            if len(udid) == 25 or len(udid) == 40:
                print(udid)
                sys.exit(0)
except Exception:
    pass
sys.exit(1)
PY
)"

if [ -z "${UDID:-}" ]; then
    fail "没找到 iPhone。用数据线连电脑、解锁手机、点「信任此电脑」、在 iPhone 上打开开发者模式，然后重跑。"
fi
info "设备 UDID：$UDID"

# ---------------------------------------------------------------- iOS 版本
IOS_VER="$(xcrun devicectl device info details --device "$UDID" 2>/dev/null \
    | grep -i -m1 -E "osVersion|OS Version|iOS" \
    | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -1)"
info "iOS 版本：${IOS_VER:-读不到}"

if [ -n "${IOS_VER:-}" ]; then
    IOS_MAJOR="${IOS_VER%%.*}"
    if [ "$IOS_MAJOR" -lt 14 ]; then
        fail "iOS $IOS_VER 太低，这个 App 要 iOS 14.0 以上"
    fi
fi

# ---------------------------------------------------------------- Xcode 版本
# 目标机是 iOS 14.2。Xcode 16 及以上的「设备支持下限」是 iOS 15，
# 也就是说它们**认不出** iOS 14.x 的设备，devicectl 装不上。
# 只有 Xcode 15.x 能既编出 deployment target 14.0 的包、又能装到 iOS 14.2 上。
XCODE_VER="$(xcodebuild -version 2>/dev/null | head -1 | awk '{print $2}')"
XCODE_MAJOR="${XCODE_VER%%.*}"
info "Xcode 版本：${XCODE_VER:-读不到}"
if [ -n "$XCODE_MAJOR" ] && [ "$XCODE_MAJOR" -ge 16 ]; then
    fail "Xcode $XCODE_VER 装不到 iOS 14.2 的机器上（设备支持下限是 iOS 15），而且 iOS 26 SDK 的底座也是 iOS 15，编不出 14.0 的包。请改用 Xcode 15.4，或走 CI ipa + Sideloadly / TrollStore 的路子（见 docs/RUN-ON-IPHONE.md）"
elif [ -n "$XCODE_MAJOR" ] && [ "$XCODE_MAJOR" -lt 15 ]; then
    fail "Xcode $XCODE_VER 太旧，至少需要 Xcode 15"
fi

say "第 2 步：找签名用的 Team"

TEAM=""
for prof in "$HOME/Library/MobileDevice/Provisioning Profiles"/*.mobileprovision; do
    [ -e "$prof" ] || continue
    t="$(security cms -D -i "$prof" 2>/dev/null \
         | plutil -extract TeamIdentifier.0 raw - 2>/dev/null)"
    if [ -n "$t" ]; then TEAM="$t"; break; fi
done

if [ -z "$TEAM" ]; then
    fail "找不到签名用的 Team。请人手动做：Xcode → Settings → Accounts → + → Apple ID 登录（要输密码和 2FA 验证码），然后重跑。"
fi
info "DEVELOPMENT_TEAM = $TEAM"

say "第 3 步：确定 bundle id"

CURRENT_ID="$(grep -E '^\s*PRODUCT_BUNDLE_IDENTIFIER:' project.yml | head -1 | sed -E 's/.*PRODUCT_BUNDLE_IDENTIFIER:\s*//' | tr -d '"' | tr -d ' ')"
info "project.yml 里现在是：${CURRENT_ID:-（没找到）}"

if [ -n "$BUNDLE_ID_ARG" ]; then
    NEW_ID="$BUNDLE_ID_ARG"
elif [ -n "$CURRENT_ID" ] && [ "$CURRENT_ID" != "com.worktools.ios" ]; then
    NEW_ID="$CURRENT_ID"
else
    # 默认 com.worktools.ios 很可能已被别人占用 —— 用用户名生成一个
    WHO="$(id -un | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9.-')"
    NEW_ID="com.${WHO}.worktools"
    info "默认 bundle id 可能被占用，自动改成：$NEW_ID"
fi

if [ "$NEW_ID" != "$CURRENT_ID" ]; then
    cp project.yml "project.yml.bak.$(date +%s)"
    if grep -q "PRODUCT_BUNDLE_IDENTIFIER:" project.yml; then
        python3 - "$NEW_ID" <<'PY'
import io, re, sys
new = sys.argv[1]
p = "project.yml"
s = io.open(p, encoding="utf-8").read()
s = re.sub(r'(^\s*PRODUCT_BUNDLE_IDENTIFIER:\s*).*$',
           lambda m: m.group(1) + new, s, count=1, flags=re.M)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
PY
        info "已把 project.yml 里的 bundle id 改成 $NEW_ID（原文件备份为 project.yml.bak.*）"
    fi
fi
info "最终 bundle id：$NEW_ID"

say "第 4 步：生成 Xcode 工程"
if ! command -v xcodegen >/dev/null 2>&1; then
    fail "没装 xcodegen。brew install xcodegen"
fi
xcodegen generate --spec project.yml >/dev/null || fail "xcodegen 生成工程失败"
info "WorkToolsIOS.xcodeproj 已生成"

say "第 5 步：编译（会下载 SPM 依赖，第一次要几分钟）"
info "目标设备 id=$UDID，Team=$TEAM"
xcodebuild build \
    -project WorkToolsIOS.xcodeproj \
    -scheme WorkToolsIOS \
    -configuration Debug \
    -destination "id=$UDID" \
    -derivedDataPath "$DERIVED" \
    DEVELOPMENT_TEAM="$TEAM" \
    PRODUCT_BUNDLE_IDENTIFIER="$NEW_ID" \
    CODE_SIGN_STYLE=Automatic \
    -allowProvisioningUpdates \
    -quiet
BUILD_RC=$?
if [ $BUILD_RC -ne 0 ]; then
    echo
    info "编译失败。常见原因："
    info "  · Apple ID 没登录 → Xcode → Settings → Accounts 登录"
    info "  · bundle id 被占用 → 用别的 id 重跑：bash tools/mac-install.sh com.xxx.yyy"
    info "  · SPM 依赖没下下来 → 检查网络；国内可先配 git proxy"
    exit $BUILD_RC
fi

APP_PATH="$(find "$DERIVED/Build/Products" -maxdepth 2 -name '*.app' -type d 2>/dev/null | head -1)"
if [ -z "$APP_PATH" ]; then
    fail "编译完了但找不到 .app，看下 build 日志"
fi
info "产物：$APP_PATH"

# 确认签上了
if codesign -dv "$APP_PATH" >/dev/null 2>&1; then
    SIGN_ID="$(codesign -dv "$APP_PATH" 2>&1 | grep -m1 'Authority=' | sed 's/.*Authority=//')"
    info "签名：${SIGN_ID:-（读不到）}"
else
    info "签名：（读不到，但装机时如果报签名问题，用 Xcode 打开工程直接 ⌘R）"
fi

say "第 6 步：装到 iPhone"
xcrun devicectl device install app --device "$UDID" "$APP_PATH"
if [ $? -ne 0 ]; then
    echo
    info "装机失败。常见原因："
    info "  · iPhone 没解锁 / 没点「信任此电脑」"
    info "  · 开发者模式没开（设置 → 隐私与安全性 → 开发者模式，打开后要重启手机）"
    info "  · 7 天签名过期（重跑本脚本重新签一次）"
    exit 1
fi
info "装好了"

say "第 7 步：启动"
xcrun devicectl device process launch --device "$UDID" "$NEW_ID" || \
    info "自动启动失败 —— 你在 iPhone 桌面上点一下「办公常用工具」就行"

say "第 8 步：验收"
if xcrun devicectl device info apps --device "$UDID" 2>/dev/null | grep -q "$NEW_ID"; then
    ok "iPhone 上确实装上了 $NEW_ID"
else
    warn "apps 列表里没查到 —— 手动看一眼 iPhone 桌面有没有「办公常用工具」"
fi

cat <<EOF

==============================================
 搞定。iPhone 桌面上应该已经有「办公常用工具」了。

 还差一步（要人在 iPhone 上操作）：
   1. 设置 → 通用 → VPN与设备管理 → 开发者 App → 点你的 Apple ID → 信任
      （不做这步点开就闪退）
   2. 首页「音视频文案提取」→ 点【下载模型】→ 下 231 MB

 想看日志：
   xcrun devicectl device console --device $UDID
==============================================
EOF
