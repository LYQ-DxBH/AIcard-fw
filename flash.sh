#!/bin/bash
# AIcard 刷机脚本（自包含：只依赖 GitHub）
# 用法: curl -fsSL https://raw.githubusercontent.com/LYQ-DxBH/AIcard-fw/main/flash.sh | bash
set -uo pipefail

ASSET="${AICARD_ASSET:-custom_app.bin}"
FW_URL="https://github.com/LYQ-DxBH/AIcard-fw/releases/download/v1/${ASSET}"
echo "firmware asset: ${ASSET}"
ESP_VER="5.7.0"
WORK="$HOME/aicard-flash"
mkdir -p "$WORK" && cd "$WORK" || exit 1

echo "=== AIcard flash $(date) ==="
echo "arch=$(uname -m) macos=$(sw_vers -productVersion 2>/dev/null) host=$(hostname)"

ARCH="$(uname -m)"
if [ "$ARCH" = "arm64" ]; then
  T="esptool-v${ESP_VER}-macos-arm64.tar.gz"
else
  T="esptool-v${ESP_VER}-macos-amd64.tar.gz"
fi
echo "--- esptool: $T ---"
if [ ! -f "$T" ]; then
  curl -fL --retry 3 -o "$T" "https://github.com/espressif/esptool/releases/download/v${ESP_VER}/${T}" || echo "ESPTOOL_DOWNLOAD_FAILED"
fi
ls -l "$T" 2>/dev/null

rm -rf bin && mkdir -p bin
tar xzf "$T" -C bin 2>/dev/null || echo "EXTRACT_FAILED"
ES="$(find bin -type f -name 'esptool*' ! -name '*.tar.gz' | head -1)"
[ -n "$ES" ] && chmod +x "$ES"
echo "esptool=$ES"
"$ES" version 2>&1 | head -3

echo "--- firmware ---"
curl -fL --retry 3 -o "$ASSET" "$FW_URL" || echo "FW_DOWNLOAD_FAILED"
ls -l "$ASSET" 2>/dev/null
shasum -a 256 "$ASSET" 2>/dev/null
"$ES" image-info "$ASSET" 2>&1 | head -20

echo "--- device ---"
ls /dev/cu.usbmodem* 2>/dev/null
PORT="$(ls /dev/cu.usbmodem* 2>/dev/null | head -1)"
echo "port=${PORT:-NONE}"

if [ -z "$PORT" ]; then
  echo "NO_DEVICE: 请把设备用 USB-C 数据线插到这台 Mac（要能传数据的线）"
  exit 2
fi

echo "--- flashing 0x10000 ---"
"$ES" --port "$PORT" --chip esp32c3 --baud 921600 write-flash 0x10000 "$ASSET"
echo "flash_exit=$?"

echo "--- verify ---"
"$ES" --port "$PORT" --chip esp32c3 verify-flash 0x10000 "$ASSET" 2>&1 | tail -6 || true

echo "--- reset ---"
"$ES" --port "$PORT" --chip esp32c3 --after hard-reset flash-id 2>&1 | tail -3

echo "=== done $(date) ==="