#!/usr/bin/env bash
# 在 iOS 模拟器上真的把 App 跑起来，跑 UI 冒烟测试，并把截图导出来。
#
# 为什么不用 `xcodebuild build` 就完事：编译通过 ≠ 能跑。
# SwiftUI 的大部分坑（body 求值崩溃、缺 EnvironmentObject、导航目标构造失败）
# 只有真正启动进程才会暴露。
#
# 用法：
#   bash tools/run-ui-tests.sh              # 跑测试
#   bash tools/run-ui-tests.sh --keep       # 跑完保留模拟器不关机
set -euo pipefail
cd "$(dirname "$0")/.."

RESULT_BUNDLE="build/UITests.xcresult"
ATTACHMENTS_DIR="build/ui-attachments"
SCREENSHOT_DIR="build/screenshots"

echo "==> 查找可用的 iOS 模拟器"
# 不用写死机型名：GitHub runner 的镜像里带哪些模拟器是会变的，
# 写死 "iPhone 15" 早晚会因为机型下线而整个 job 挂掉。
# 这里动态挑：版本号最高的 runtime 里的第一个 iPhone。
# JSON 拿不到就退回解析纯文本输出 —— simctl 的输出格式偶尔会变，两条路都留着。
UDID=""
if LIST_JSON="$(xcrun simctl list --json devices available 2>/dev/null)"; then
  UDID="$(printf '%s' "$LIST_JSON" | python3 -c '
import json, sys, re

data = json.load(sys.stdin)["devices"]

def runtime_version(identifier: str):
    # com.apple.CoreSimulator.SimRuntime.iOS-18-4 -> (18, 4)
    m = re.search(r"iOS-(\d+(?:-\d+)*)$", identifier)
    if not m:
        return (0,)
    return tuple(int(p) for p in m.group(1).split("-"))

best = None
for runtime, devices in data.items():
    if "iOS" not in runtime:
        continue
    for device in devices:
        if "iPhone" not in device.get("name", ""):
            continue
        if not device.get("isAvailable", False):
            continue
        # 同名排序里 "iPhone SE" 会排在 "iPhone 16" 后面（字母 S > 数字 1），
        # 但 SE 屏幕最小，页面最容易挤不下 —— 同样的 runtime 下优先挑大屏。
        name = device["name"]
        key = (runtime_version(runtime), 0 if "SE" in name else 1, name)
        if best is None or key > best[0]:
            best = (key, device["udid"], name)

if best is None:
    print("找不到可用的 iPhone 模拟器", file=sys.stderr)
    sys.exit(1)

print(best[1])
' 2>/dev/null || true)"
fi

if [ -z "$UDID" ]; then
  # 兜底：解析 `xcrun simctl list devices available` 的纯文本输出
  # 形如 "    iPhone 16 Pro (18.4) (UDID) (Shutdown)"
  UDID="$(xcrun simctl list devices available | python3 -c '
import re, sys

text = sys.stdin.read()
# 抓 "-- iOS 18.4 --" 这个 runtime 段标题，取版本号
runtime = None
best = None
for line in text.splitlines():
    header = re.match(r"^-- (iOS [\d.]+) --$", line.strip())
    if header:
        runtime = tuple(int(p) for p in header.group(1).split()[1].split("."))
        continue
    device = re.match(r"^\s+(iPhone [^()]+) \(([^)]+)\) \(([0-9A-F-]{36})\)", line)
    if device and runtime:
        name = device.group(1)
        key = (runtime, 0 if "SE" in name else 1, name)
        if best is None or key > best[0]:
            best = (key, device.group(3))
if best is None:
    sys.exit(1)
print(best[1])
' || true)"
fi

if [ -z "$UDID" ]; then
  echo "!! 找不到可用的 iPhone 模拟器" >&2
  exit 1
fi

DEVICE_NAME="$(xcrun simctl list --json devices 2>/dev/null | python3 -c '
import json, sys
try:
    data = json.load(sys.stdin)["devices"]
except Exception:
    raise SystemExit(0)
for devices in data.values():
    for device in devices:
        if device.get("udid") == sys.argv[1]:
            print(device["name"])
            raise SystemExit(0)
' "$UDID" || true)"

echo "    选中：${DEVICE_NAME:-未知机型} ($UDID)"

echo "==> 启动模拟器"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b

echo "==> 跑 UI 冒烟测试"
rm -rf "$RESULT_BUNDLE" "$ATTACHMENTS_DIR" "$SCREENSHOT_DIR"

# -parallel-testing-enabled NO：不开并行，避免 runner 上克隆多个模拟器把资源吃光。
# -resultBundlePath：xcodebuild 要求这个目录事先不存在，所以上面 rm 掉了。
set +e
xcodebuild test \
  -project WorkToolsIOS.xcodeproj \
  -scheme WorkToolsIOS \
  -destination "platform=iOS Simulator,id=$UDID" \
  -resultBundlePath "$RESULT_BUNDLE" \
  -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=NO
TEST_STATUS=$?
set -e

echo "==> 导出截图"
if xcrun xcresulttool export attachments \
  --path "$RESULT_BUNDLE" \
  --output-path "$ATTACHMENTS_DIR" >/dev/null 2>&1; then
  # 导出来的文件名是 UUID 样子，得靠 manifest.json 把名字还原回去。
  python3 - "$ATTACHMENTS_DIR" "$SCREENSHOT_DIR" <<'PY'
import json, os, shutil, sys

src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)

manifest_path = os.path.join(src, "manifest.json")
if not os.path.exists(manifest_path):
    print("    没有 manifest.json，跳过重命名")
    raise SystemExit(0)

with open(manifest_path, encoding="utf-8") as f:
    manifest = json.load(f)

# 不同 Xcode 版本的 manifest 结构不一样：可能是顶层数组，
# 也可能是 {"attachments": [...]}。两种都兼容一下。
if isinstance(manifest, dict):
    items = manifest.get("attachments") or manifest.get("Attachments") or []
else:
    items = manifest

count = 0
for item in items:
    exported = item.get("exportedFileName")
    if not exported:
        continue
    exported_path = os.path.join(src, exported)
    if not os.path.exists(exported_path):
        continue

    # 用导出的文件本身判断是不是图片 —— 附件名（suggestedHumanReadableName）
    # 不一定带扩展名，靠它过滤会漏。
    ext = os.path.splitext(exported)[1].lower()
    if ext not in (".png", ".jpg", ".jpeg"):
        continue

    name = item.get("suggestedHumanReadableName") or os.path.splitext(exported)[0]
    safe = name.replace("/", "_").replace("\\", "_")
    if not safe.lower().endswith(ext):
        safe += ext

    shutil.copyfile(exported_path, os.path.join(dst, safe))
    count += 1

print(f"    导出 {count} 张截图到 {dst}/")
PY
else
  echo "    截图导出失败（xcresulttool export attachments 不支持？），不影响测试结果"
fi

if [ "$TEST_STATUS" -ne 0 ]; then
  echo "==> UI 测试失败"
  exit "$TEST_STATUS"
fi

echo "==> UI 冒烟测试全部通过"

if [ "${1:-}" != "--keep" ]; then
  xcrun simctl shutdown "$UDID" 2>/dev/null || true
fi
