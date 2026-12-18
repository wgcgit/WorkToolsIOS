#!/usr/bin/env bash
# 下载本地识别模型（离线可用，之后不再联网）。
# 与 WorkToolsMac/scripts/fetch-models.mjs 同一批文件。
#
#   - SenseVoice-Small int8 ONNX + tokens.txt  → 语音识别
#   - Silero VAD v5 ONNX                       → 语音分段
#
# 用法：
#   bash tools/fetch-models.sh                 # 下载到 App/Resources/models
#   WORKTOOLS_MODELS_DIR=/somewhere bash tools/fetch-models.sh
set -euo pipefail

# 强制 UTF-8 locale：不然 bash 在解析 "$VAR，"（中文全角逗号）时，
# 会把逗号的第一个字节当成变量名的一部分，报 "unbound variable"。
export LC_ALL="${LC_ALL:-en_US.UTF-8}"


REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENDPOINT="${HF_ENDPOINT:-https://hf-mirror.com}"
DEST="${WORKTOOLS_MODELS_DIR:-$REPO_ROOT/App/Resources/models}"

SENSE_VOICE_REPO="csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17"
VAD_REPO="csukuangfj/vad"

download() {
  local repo="$1" file="$2" dest="$3"
  local url="${ENDPOINT}/${repo}/resolve/main/${file}"
  local target="$DEST/$dest"
  if [ -s "$target" ]; then
    echo "✓ 已存在，跳过：$dest"
    return
  fi
  echo "↓ 下载 $file"
  mkdir -p "$(dirname "$target")"
  curl -fL --retry 3 --connect-timeout 30 -o "$target.part" "$url"
  mv "$target.part" "$target"
  echo "✓ 完成：$dest"
}

download "$SENSE_VOICE_REPO" "model.int8.onnx" "sense-voice/model.onnx"
download "$SENSE_VOICE_REPO" "tokens.txt"      "sense-voice/tokens.txt"
download "$VAD_REPO"       "silero_vad_v5.onnx" "silero_vad.onnx"

echo "全部模型就绪。"
