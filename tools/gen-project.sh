#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "找不到 xcodegen。macOS: brew install xcodegen" >&2
  exit 1
fi
xcodegen generate --spec project.yml
echo "已生成 WorkToolsIOS.xcodeproj"
