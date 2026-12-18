#!/usr/bin/env bash
# 在 Linux 机器上跑 WorkToolsCore 的 swift test。
#
# 本机（Windows）没有 Swift 工具链，所以可移植层的测试跑在那台装了
# Swift 6.3.3 的 Linux 机器上。脚本负责同步源码 → 跑测试 → 打回结果。
#
# 用法：
#   bash tools/test-core.sh              # 跑全部测试
#   bash tools/test-core.sh --filter NumberNormalizerTests
set -euo pipefail

# 强制 UTF-8 locale：不然 bash 在解析 "$VAR，"（中文全角逗号）时，
# 会把逗号的第一个字节当成变量名的一部分，报 "unbound variable"。
export LC_ALL="${LC_ALL:-en_US.UTF-8}"


REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SSH_HOST="${WORKTOOLS_TEST_HOST:-root@47.99.75.62}"
REMOTE_DIR="${WORKTOOLS_TEST_DIR:-/opt/worktools-core-test}"
SWIFT_BIN="/opt/swift-6.3.3-RELEASE-amazonlinux2/usr/bin"

echo "→ 同步 Packages/WorkToolsCore 到 $SSH_HOST"
ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$SSH_HOST" \
  "rm -rf '$REMOTE_DIR' && mkdir -p '$REMOTE_DIR'"

# 排除 .build（本地编译产物）以减小传输量
tar -C "$REPO_ROOT/Packages/WorkToolsCore" \
  --exclude=.build --exclude=.swiftpm \
  -cf - . | ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$SSH_HOST" \
  "tar -C '$REMOTE_DIR' -xf -"

echo "→ swift test"
# 注意：没有参数时不能传空串过去（swift test 会报 "Unexpected argument ''"），
# 所以先把参数拼好，空的时候就是空命令。
TEST_ARGS=""
if [ $# -gt 0 ]; then
  TEST_ARGS="$(printf '%q ' "$@")"
fi
ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$SSH_HOST" \
  "export PATH='$SWIFT_BIN':\$PATH && cd '$REMOTE_DIR' && swift test $TEST_ARGS"
