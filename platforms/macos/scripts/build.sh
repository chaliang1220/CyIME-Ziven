#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MACOS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(cd "$MACOS_DIR/../.." && pwd)"

CONFIG="${1:-release}"
BUILD_OUT="$MACOS_DIR/build"
APP_BUNDLE="$BUILD_OUT/CyIME.app"
SHARED_SYNC="$REPO_ROOT/shared/rime/sync_rime_assets.sh"
RIME_ICE_DIR="$MACOS_DIR/vendor/rime-ice"
LIBRIME_LIB_DIR="$MACOS_DIR/vendor/librime/lib"

echo "[CyIME macOS] 0/4 Building Rust shared core (cyime-core)..."
(cd "$REPO_ROOT/shared/core" && cargo build --release --offline)
mkdir -p "$MACOS_DIR/Sources/CCyimeCore/include"
cp -f "$REPO_ROOT/shared/core/include/cyime_core.h" "$MACOS_DIR/Sources/CCyimeCore/include/cyime_core.h"

echo "[CyIME macOS] 1/4 Compiling Swift targets ($CONFIG)..."
cd "$MACOS_DIR"
swift build --disable-sandbox -c "$CONFIG"

BIN_DIR="$MACOS_DIR/.build/$CONFIG"
if [ ! -x "$BIN_DIR/CyIME" ]; then
  echo "Error: compiled binary not found at $BIN_DIR/CyIME" >&2
  exit 1
fi

echo "[CyIME macOS] 2/4 Assembling CyIME.app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" \
         "$APP_BUNDLE/Contents/Frameworks" \
         "$APP_BUNDLE/Contents/Resources"

cp "$BIN_DIR/CyIME" "$APP_BUNDLE/Contents/MacOS/CyIME"
cp "$MACOS_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"

# Copy librime + plugins
cp "$LIBRIME_LIB_DIR/librime.1.dylib" "$APP_BUNDLE/Contents/Frameworks/librime.1.dylib"
if [ -d "$LIBRIME_LIB_DIR/rime-plugins" ]; then
  cp -R "$LIBRIME_LIB_DIR/rime-plugins" "$APP_BUNDLE/Contents/Frameworks/rime-plugins"
fi

# Copy localization bundles (InfoPlist.strings for localized input mode names)
for lproj in "$MACOS_DIR/Resources"/*.lproj; do
  [ -d "$lproj" ] && cp -R "$lproj" "$APP_BUNDLE/Contents/Resources/"
done

# Generate monochrome template PDF menu bar icon (like native macOS ABC / Squirrel)
swift "$SCRIPT_DIR/gen_menu_icon.swift" "$APP_BUNDLE/Contents/Resources/cyime_menu.pdf"

echo "[CyIME macOS] 3/4 Syncing shared Rime schemas & dictionaries..."
"$SHARED_SYNC" "$RIME_ICE_DIR" "$APP_BUNDLE/Contents/Resources/SharedSupport"

echo "[CyIME macOS] 4/4 Ad-hoc signing CyIME.app..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "[CyIME macOS] Done -> $APP_BUNDLE"
