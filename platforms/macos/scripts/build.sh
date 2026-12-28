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

echo "[ZIME macOS] 0/5 Building Rust shared core (zime-core)..."
"$REPO_ROOT/scripts/build-rust-core.sh" --skip-android

echo "[ZIME macOS] 1/5 Compiling Swift targets ($CONFIG)..."
cd "$MACOS_DIR"
swift build --disable-sandbox -c "$CONFIG"

BIN_DIR="$MACOS_DIR/.build/$CONFIG"
if [ ! -x "$BIN_DIR/ZIME" ]; then
  echo "Error: compiled binary not found at $BIN_DIR/ZIME" >&2
  exit 1
fi

echo "[ZIME macOS] 2/5 Building Flutter Hub (ZIME Hub)..."
FLUTTER_BIN="${FLUTTER_BIN:-}"
if [ -z "$FLUTTER_BIN" ]; then
  FLUTTER_BIN="$(command -v flutter || true)"
fi
if [ -z "$FLUTTER_BIN" ] && [ -x /opt/homebrew/bin/flutter ]; then
  FLUTTER_BIN=/opt/homebrew/bin/flutter
fi
if [ -z "$FLUTTER_BIN" ] || [ ! -x "$FLUTTER_BIN" ]; then
  echo "Error: flutter not found. ZIME.app requires the bundled ZIME Hub helper." >&2
  exit 1
fi
MAC_VERSION=$(plutil -extract CFBundleShortVersionString raw "$MACOS_DIR/Resources/Info.plist")
MAC_BUILD=$(plutil -extract CFBundleVersion raw "$MACOS_DIR/Resources/Info.plist")
(cd "$REPO_ROOT/platforms/control-center" && "$FLUTTER_BIN" build macos --release \
    --dart-define="ZIME_MAC_VERSION=$MAC_VERSION" --dart-define="ZIME_MAC_BUILD=$MAC_BUILD")
HUB_SOURCE_APP="$REPO_ROOT/platforms/control-center/build/macos/Build/Products/Release/zime_control_center.app"
if [ ! -d "$HUB_SOURCE_APP" ]; then
  echo "Error: Flutter Hub bundle not found at $HUB_SOURCE_APP" >&2
  exit 1
fi

echo "[ZIME macOS] 3/5 Assembling ZIME.app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" \
         "$APP_BUNDLE/Contents/Frameworks" \
         "$APP_BUNDLE/Contents/Resources" \
         "$APP_BUNDLE/Contents/Helpers"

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

echo "[ZIME macOS] 4/5 Syncing shared Rime schemas & dictionaries..."
"$SHARED_SYNC" "$RIME_ICE_DIR" "$APP_BUNDLE/Contents/Resources/SharedSupport"

echo "[ZIME macOS] 5/5 Embedding & signing ZIME Hub helper..."
HUB_DEST="$APP_BUNDLE/Contents/Helpers/ZIMEHub.app"
rm -rf "$HUB_DEST"
cp -R "$HUB_SOURCE_APP" "$HUB_DEST"
HUB_PLIST="$HUB_DEST/Contents/Info.plist"
for key in CFBundleName CFBundleDisplayName; do
  plutil -replace "$key" -string "ZIME Hub" "$HUB_PLIST" 2>/dev/null \
    || plutil -insert "$key" -string "ZIME Hub" "$HUB_PLIST"
done
codesign --force --deep --sign - "$HUB_DEST"

echo "[ZIME macOS] 5/5 Ad-hoc signing ZIME.app..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "[ZIME macOS] Done -> $APP_BUNDLE"
