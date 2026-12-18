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

# 强制 UTF-8 locale：不然 bash 在解析 "$VAR，"（中文全角逗号）时，
# 会把逗号的第一个字节当成变量名的一部分，报 "unbound variable"。
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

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
mkdir -p build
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
# xcresulttool 把附件导成一堆「UUID.png」，名字只出现在 manifest.json 和它的
# 标准输出里。manifest 的结构随 Xcode 版本变过好几轮，不可靠；
# 但标准输出一直是「File: X.png, suggested name: "名字_0_UUID.png"」这种格式，
# 直接解析它最稳 —— 名字取 suggested name 里 "_0_" 前面的那段。
if xcrun xcresulttool export attachments \
  --path "$RESULT_BUNDLE" \
  --output-path "$ATTACHMENTS_DIR" > "$ATTACHMENTS_DIR.log" 2>&1; then
  cat "$ATTACHMENTS_DIR.log"
  python3 - "$ATTACHMENTS_DIR" "$SCREENSHOT_DIR" "$ATTACHMENTS_DIR.log" <<'PY2'
import json, os, re, shutil, sys

src, dst, log = sys.argv[1], sys.argv[2], sys.argv[3]
os.makedirs(dst, exist_ok=True)

names = {}

# 1) 首选：解析 xcresulttool 的标准输出
#    形如： File: 939DC524-....png, suggested name: "01-home_0_2D43....png"
if os.path.exists(log):
    with open(log, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = re.search(r'File:\s*(\S+?),\s*suggested name:\s*"(.+?)"', line)
            if not m:
                continue
            exported, suggested = m.group(1), m.group(2)
            # "01-home_0_<uuid>.png" -> "01-home"
            label = suggested.split("_0_")[0]
            label = os.path.splitext(label)[0]
            if label:
                names[exported] = label

# 2) 兜底：manifest.json（结构变过，认不出就算了）
manifest_path = os.path.join(src, "manifest.json")
if os.path.exists(manifest_path):
    try:
        with open(manifest_path, encoding="utf-8") as f:
            manifest = json.load(f)
        items = manifest.get("attachments") if isinstance(manifest, dict) else manifest
        for item in items or []:
            exported = item.get("exportedFileName")
            label = item.get("suggestedHumanReadableName") or item.get("name")
            if exported and label and exported not in names:
                names[exported] = os.path.splitext(label.split("_0_")[0])[0]
    except Exception as exc:
        print(f"    manifest 解析失败（不影响导出）：{exc}")

# 3) 按文件头认图片 —— 不依赖扩展名
def sniff(path):
    try:
        with open(path, "rb") as f:
            head = f.read(12)
    except OSError:
        return None
    if head.startswith(b"\x89PNG\r\n\x1a\n"):
        return ".png"
    if head.startswith(b"\xff\xd8\xff"):
        return ".jpg"
    if head.startswith(b"GIF8"):
        return ".gif"
    return None

count = 0
for index, entry in enumerate(sorted(os.listdir(src))):
    if entry == "manifest.json":
        continue
    path = os.path.join(src, entry)
    if not os.path.isfile(path):
        continue
    ext = sniff(path)
    if ext is None:
        continue

    label = names.get(entry) or names.get(os.path.splitext(entry)[0]) or f"attachment-{index}"
    label = os.path.splitext(label)[0]
    safe = "".join(c if c.isalnum() or c in "-_." else "_" for c in label)
    if not safe:
        safe = f"attachment-{index}"

    shutil.copyfile(path, os.path.join(dst, safe + ext))
    count += 1

print(f"    导出 {count} 张截图到 {dst}/")

# 4) 诊断：一张都没认出来时，把目录内容和 manifest 开头打进 CI 日志，
#    下次再出问题能一眼看出是「没导出」还是「认不出」。
if count == 0:
    print("    没认出任何图片。导出目录里的文件：")
    for entry in sorted(os.listdir(src)):
        full = os.path.join(src, entry)
        if not os.path.isfile(full):
            continue
        print(f"      - {entry} ({os.path.getsize(full)} bytes)")
    if os.path.exists(manifest_path):
        with open(manifest_path, encoding="utf-8") as f:
            print("    manifest.json 开头：")
            print(f.read(2000))

PY2
else
  echo "    截图导出失败："
  cat "$ATTACHMENTS_DIR.log" 2>/dev/null || true
  echo "    （不影响测试结果）"
fi

if [ "$TEST_STATUS" -ne 0 ]; then
  echo "==> UI 测试失败"
  exit "$TEST_STATUS"
fi

echo "==> UI 冒烟测试全部通过"

if [ "${1:-}" != "--keep" ]; then
  xcrun simctl shutdown "$UDID" 2>/dev/null || true
fi
