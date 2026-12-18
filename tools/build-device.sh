#!/usr/bin/env bash
# 打一个能装到自己 iPhone 上的 ipa（**未签名**）。
#
# 用途：手上没有 Mac / Xcode，但想先把 App 装到自己的 iPhone 上跑起来。
# 产物是未签名的 ipa —— 拿 Sideloadly（Windows / Mac / Linux 都有）
# 或者 AltStore 之类的工具，用自己的 Apple ID 签一下就能装进手机。
#
# 签名有效期：
#   - 免费 Apple ID（个人团队）：**7 天**，到期重新装一次
#   - 付费开发者账号（99 美元/年）：**1 年**
#
# 用法：
#   bash tools/build-device.sh            # Release（默认）
#   bash tools/build-device.sh Debug
set -euo pipefail

# 强制 UTF-8 locale：不然 bash 在解析 "$VAR，"（中文全角逗号）时，
# 会把逗号的第一个字节当成变量名的一部分，报 "unbound variable"。
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

cd "$(dirname "$0")/.."
# 一律用绝对路径：脚本里会 cd 到别的目录，相对路径会指错地方。
ROOT="$(pwd)"

CONFIG="${1:-Release}"
DD="$ROOT/build/device-dd"
APP="$DD/Build/Products/$CONFIG-iphoneos/WorkToolsIOS.app"
OUT="$ROOT/build/WorkToolsIOS.ipa"

if [ ! -f WorkToolsIOS.xcodeproj/project.pbxproj ]; then
  echo "==> 先生成 Xcode 工程"
  bash tools/gen-project.sh
fi

echo "==> 编真机版（${CONFIG}，generic/platform=iOS）"
rm -rf "$DD"

# CODE_SIGNING_ALLOWED=NO：这里不签，签名留给用户自己的 Apple ID。
# ONLY_ACTIVE_ARCH=NO：Release 默认会只编当前架构，关掉才能保证 arm64 设备可用。
xcodebuild build \
  -project WorkToolsIOS.xcodeproj \
  -scheme WorkToolsIOS \
  -configuration "$CONFIG" \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$DD" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  ONLY_ACTIVE_ARCH=NO

if [ ! -d "$APP" ]; then
  echo "!! 没找到 $APP" >&2
  exit 1
fi

echo "==> 打成 ipa：$OUT"
rm -rf "$OUT" "$ROOT/build/Payload"
mkdir -p "$ROOT/build/Payload"

# ipa 就是个 zip，里面是 Payload/xxx.app
cp -R "$APP" "$ROOT/build/Payload/"
( cd "$ROOT/build" && zip -q -r -X "$OUT" Payload )

# 顺手报一下体积和架构，方便确认装的是真机版
echo "    体积：$(du -h "$OUT" | cut -f1)"

BIN="build/Payload/WorkToolsIOS.app/WorkToolsIOS"
if [ -f "$BIN" ]; then
  echo "    架构：$(lipo -archs "$BIN" 2>/dev/null || echo '（读不出来）')"
fi

if [ -d "$ROOT/build/Payload/WorkToolsIOS.app/Frameworks" ]; then
  echo "    内嵌框架："
  ls "$ROOT/build/Payload/WorkToolsIOS.app/Frameworks" | sed 's/^/      - /'
fi

echo "==> 完成。下一步：用 Sideloadly 选这个 ipa + 你的 Apple ID 装到 iPhone。"
