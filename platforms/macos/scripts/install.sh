#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MACOS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_BUNDLE="$MACOS_DIR/build/ZIME.app"
DEST_DIR="$HOME/Library/Input Methods"
DEST_APP="$DEST_DIR/ZIME.app"
LEGACY_APP="$DEST_DIR/CyIME.app"

if [ ! -d "$APP_BUNDLE" ]; then
  echo "[ZIME macOS] build/ZIME.app not found, building first..."
  "$SCRIPT_DIR/build.sh" release
fi

mkdir -p "$DEST_DIR"

echo "[ZIME macOS] Stopping any running ZIME process..."
pkill -x ZIME 2>/dev/null || true
pkill -x CyIME 2>/dev/null || true
pkill -f "$DEST_APP/Contents/Helpers/ZIMEHub.app/Contents/MacOS/zime_control_center" 2>/dev/null || true

if [ -d "$LEGACY_APP" ]; then
  echo "[ZIME macOS] Removing legacy CyIME.app..."
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$LEGACY_APP" 2>/dev/null || true
  rm -rf "$LEGACY_APP"
fi

echo "[ZIME macOS] Installing to $DEST_APP..."
rm -rf "$DEST_APP"
cp -R "$APP_BUNDLE" "$DEST_APP"

# Clear quarantine flag if present
xattr -dr com.apple.quarantine "$DEST_APP" 2>/dev/null || true

# Refresh LaunchServices, Carbon TIS registration, auto-enable ZIME, and refresh menu/switcher caches
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST_APP" 2>/dev/null || true
swift -e "import Carbon; import Foundation; _ = TISRegisterInputSource(URL(fileURLWithPath: \"$DEST_APP\") as CFURL); let list = TISCreateInputSourceList(nil, true).takeRetainedValue() as! [TISInputSource]; for s in list { let id = Unmanaged<CFString>.fromOpaque(TISGetInputSourceProperty(s, kTISPropertyInputSourceID)).takeUnretainedValue() as String; if id == \"com.ziven.inputmethod.ZIME\" || id == \"com.ziven.inputmethod.ZIME.zh\" { _ = TISEnableInputSource(s) } }" 2>/dev/null || true
killall TextInputMenuAgent 2>/dev/null || true
killall TextInputSwitcher 2>/dev/null || true
sleep 1
open -g "$DEST_APP" 2>/dev/null || true

echo ""
echo "✅ ZIME 已安装到: $DEST_APP"
echo ""
echo "首次启用步骤："
echo "  1. 打开「系统设置」→「键盘」→「文字输入」→「输入法」→ 点击「编辑...」"
echo "  2. 点击左下角「+」，在「简体中文」下找到「ZIME」并添加"
echo "  3. 若列表里暂未显示，请注销并重新登录 macOS 后再添加"
echo "  4. 用户配置目录位于 ~/Library/ZIME（与鼠须管 ~/Library/Rime 互不干扰）"
