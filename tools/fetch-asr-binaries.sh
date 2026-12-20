#!/usr/bin/env bash
# 把 ASR 用到的两个预编译二进制抓下来，解压到 Packages/SherpaOnnxIOS/Vendor/。
#
# 为什么需要这个脚本：
#   正常情况下 SwiftPM 会自己从 GitHub Releases 下载这两个 xcframework。
#   但本机（和国内网络）经常连不上 github.com，
#   这时先用本脚本（支持代理）把文件放到 Vendor/ 下，
#   Packages/SherpaOnnxIOS/Package.swift 会自动改用本地路径，不再走网络。
#
# 用法：
#   bash tools/fetch-asr-binaries.sh              # 直连
#   PROXY=https://gh-proxy.com bash tools/fetch-asr-binaries.sh   # 走代理
#
# 幂等：已经下好且校验通过的会跳过。

set -uo pipefail
export LC_ALL="${LC_ALL:-en_US.UTF_8:-en_US.UTF-8}"

cd "$(dirname "$0")/.."

PROXY="${PROXY:-}"
VENDOR="Packages/SherpaOnnxIOS/Vendor"

SHERPA_NAME="sherpa-onnx-v2.0.4-ios-static.xcframework"
SHERPA_URL="https://github.com/k2-fsa/sherpa-onnx/releases/download/xcframework/${SHERPA_NAME}.zip"
SHERPA_SHA="4a4e58ea56acfb240003cb2fcf15c88117b3afbc75e779ab7fa12c7a005c8979"

ORT_NAME="onnxruntime-ios-static-xcframework-1.28.2.xcframework"
ORT_URL="https://github.com/csukuangfj/onnxruntime-libs/releases/download/v1.28.2/${ORT_NAME}.zip"
ORT_SHA="2c2299acbb461d26d4bac4bc85985d40e7c7177ed6072703ae0846d88b0b4599"

ok()  { printf '  [OK]   %s\n' "$1"; }
bad() { printf '  [失败] %s\n' "$1"; exit 1; }
info(){ printf '         %s\n' "$1"; }

mkdir -p "$VENDOR"

# 拼出实际下载 URL：走代理时把原始 URL 整个拼在代理后面。
target_url() {
    if [ -n "$PROXY" ]; then
        printf '%s/%s' "${PROXY%/}" "$1"
    else
        printf '%s' "$1"
    fi
}

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    else
        printf ''
    fi
}

fetch_one() {
    local name="$1" url="$2" want="$3"
    local dest="${VENDOR}/${name}"
    local zip="${VENDOR}/${name}.zip"

    if [ -d "$dest" ]; then
        ok "${name} 已经在了，跳过"
        return 0
    fi

    info "下载 ${name}.zip"
    local real_url
    real_url="$(target_url "$url")"
    if command -v curl >/dev/null 2>&1; then
        curl -fL --retry 3 --connect-timeout 20 -o "$zip" "$real_url" \
            || bad "下载失败：${real_url}"
    elif command -v wget >/dev/null 2>&1; then
        wget -O "$zip" "$real_url" || bad "下载失败：${real_url}"
    else
        bad "既没有 curl 也没有 wget"
    fi

    local got
    got="$(sha256_of "$zip")"
    if [ -n "$got" ] && [ "$got" != "$want" ]; then
        rm -f "$zip"
        bad "校验和不符（期望 ${want}，实际 ${got}）"
    fi
    [ -n "$got" ] && ok "校验和一致"

    info "解压"
    rm -rf "$dest"
    unzip -q "$zip" -d "$VENDOR" || bad "解压失败：${zip}"
    rm -f "$zip"

    [ -d "$dest" ] || bad "解压后没找到 ${dest}"
    ok "${name} 就绪"
}

echo "==> 抓 ASR 二进制"
info "目标目录：${VENDOR}"
[ -n "$PROXY" ] && info "走代理：${PROXY}"

fetch_one "$SHERPA_NAME" "$SHERPA_URL" "$SHERPA_SHA"
fetch_one "$ORT_NAME"    "$ORT_URL"    "$ORT_SHA"

echo
ok "全部就绪。接下来直接开 Xcode 就行（Package.swift 会自动用本地路径）"
