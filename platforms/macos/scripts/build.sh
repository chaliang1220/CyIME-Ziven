#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MACOS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(cd "$MACOS_DIR/../.." && pwd)"

CONFIG="${1:-release}"
BUILD_OUT="$MACOS_DIR/build"
APP_BUNDLE="$BUILD_OUT/ZIME.app"
SHARED_SYNC="$REPO_ROOT/shared/rime/sync_rime_assets.sh"
RIME_ICE_DIR="$MACOS_DIR/vendor/rime-ice"
LIBRIME_LIB_DIR="$MACOS_DIR/vendor/librime/lib"

echo "[ZIME macOS] 0/4 Building Rust shared core (zime-core)..."
(cd "$REPO_ROOT/shared/core" && cargo build --release --offline)
mkdir -p "$MACOS_DIR/Sources/CZimeCore/include"
cp -f "$REPO_ROOT/shared/core/include/zime_core.h" "$MACOS_DIR/Sources/CZimeCore/include/zime_core.h"

echo "[ZIME macOS] 1/4 Compiling Swift targets ($CONFIG)..."
cd "$MACOS_DIR"
swift build --disable-sandbox -c "$CONFIG"

BIN_DIR="$MACOS_DIR/.build/$CONFIG"
if [ ! -x "$BIN_DIR/ZIME" ]; then
  echo "Error: compiled binary not found at $BIN_DIR/ZIME" >&2
  exit 1
fi

echo "[ZIME macOS] 2/4 Assembling ZIME.app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" \
         "$APP_BUNDLE/Contents/Frameworks" \
         "$APP_BUNDLE/Contents/Resources"

cp "$BIN_DIR/ZIME" "$APP_BUNDLE/Contents/MacOS/ZIME"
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
swift "$SCRIPT_DIR/gen_menu_icon.swift" "$APP_BUNDLE/Contents/Resources/zime_menu.pdf"

# Copy macOS AppIcon.icns for Finder / System Settings / Settings window
if [ -f "$MACOS_DIR/Resources/AppIcon.icns" ]; then
  cp "$MACOS_DIR/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi

echo "[ZIME macOS] 3/4 Syncing shared Rime schemas & dictionaries..."
"$SHARED_SYNC" "$RIME_ICE_DIR" "$APP_BUNDLE/Contents/Resources/SharedSupport"

echo "[ZIME macOS] 4/4 Ad-hoc signing ZIME.app..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "[ZIME macOS] Done -> $APP_BUNDLE"
