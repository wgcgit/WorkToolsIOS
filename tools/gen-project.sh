#!/usr/bin/env bash
set -euo pipefail

# 强制 UTF-8 locale：不然 bash 在解析 "$VAR，"（中文全角逗号）时，
# 会把逗号的第一个字节当成变量名的一部分，报 "unbound variable"。
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

cd "$(dirname "$0")/.."
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "找不到 xcodegen。macOS: brew install xcodegen" >&2
  exit 1
fi
xcodegen generate --spec project.yml
echo "已生成 WorkToolsIOS.xcodeproj"
