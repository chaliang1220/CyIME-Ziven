#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CORE_DIR="$REPO_ROOT/shared/core"
HEADER_SRC="$CORE_DIR/include/zime_core.h"
HEADER_DST="$REPO_ROOT/platforms/macos/Sources/CZimeCore/include/zime_core.h"
ANDROID_TARGET="aarch64-linux-android"
ANDROID_LIB="$CORE_DIR/target/$ANDROID_TARGET/release/libzime_core.a"

SKIP_TESTS=0
SKIP_MACOS=0
SKIP_ANDROID=0

for arg in "$@"; do
  case "$arg" in
    --skip-tests) SKIP_TESTS=1 ;;
    --skip-macos) SKIP_MACOS=1 ;;
    --skip-android) SKIP_ANDROID=1 ;;
    -h|--help)
      cat <<'USAGE'
Usage: scripts/build-rust-core.sh [options]

Builds the shared Rust core (zime-core):
  1. cargo test
  2. macOS host release static/dynamic library + sync C header into CZimeCore
  3. Android arm64-v8a (aarch64-linux-android) release static library

Options:
  --skip-tests     Skip cargo test
  --skip-macos     Skip host release build
  --skip-android   Skip Android arm64-v8a build (useful when NDK is unavailable)
USAGE
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 2
      ;;
  esac
done

export PATH="$HOME/.cargo/bin:$PATH"
if ! command -v cargo >/dev/null 2>&1; then
  echo "Error: cargo not found. Install Rust toolchain first." >&2
  exit 1
fi

# Keep the exported FFI functions in ffi.rs and the C header in lockstep.
verify_header_sync() {
  local missing=0
  while IFS= read -r symbol; do
    [ -z "$symbol" ] && continue
    if ! grep -Eq "^[[:space:]]*[a-zA-Z_][a-zA-Z0-9_[:space:]*]*[[:space:]*]+${symbol}[[:space:]]*\(" "$HEADER_SRC"; then
      echo "Error: $symbol is exported from ffi.rs but missing in zime_core.h" >&2
      missing=1
    fi
  done < <(sed -nE 's/.*pub (unsafe )?extern "C" fn (zime_[a-z0-9_]+).*/\2/p' "$CORE_DIR/src/ffi.rs")
  if [ "$missing" -ne 0 ]; then
    echo "Hint: add the missing declarations to shared/core/include/zime_core.h" >&2
    exit 1
  fi
}

echo "[zime-core] Syncing C header..."
verify_header_sync
mkdir -p "$(dirname "$HEADER_DST")"
cp -f "$HEADER_SRC" "$HEADER_DST"

if [ "$SKIP_TESTS" -eq 0 ]; then
  echo "[zime-core] Running cargo test..."
  (cd "$CORE_DIR" && cargo test --offline)
fi

if [ "$SKIP_MACOS" -eq 0 ]; then
  HOST_TRIPLE="$(rustc -vV | sed -n 's/^host: //p')"
  echo "[zime-core] Building host release ($HOST_TRIPLE)..."
  (cd "$CORE_DIR" && cargo build --release --offline)
fi

if [ "$SKIP_ANDROID" -eq 0 ]; then
  if ! rustup target list --installed 2>/dev/null | grep -qx "$ANDROID_TARGET"; then
    echo "Error: Rust target $ANDROID_TARGET is not installed." >&2
    echo "Run: rustup target add $ANDROID_TARGET" >&2
    exit 1
  fi

  NDK_ROOT="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}"
  if [ -z "$NDK_ROOT" ] || [ ! -d "$NDK_ROOT" ]; then
    for base in "${ANDROID_HOME:-$HOME/Library/Android/sdk}" "$HOME/Android/Sdk"; do
      if [ -d "$base/ndk" ]; then
        NDK_ROOT="$(find "$base/ndk" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -n 1)"
        [ -n "$NDK_ROOT" ] && break
      fi
    done
  fi
  if [ -z "$NDK_ROOT" ] || [ ! -d "$NDK_ROOT" ]; then
    echo "Error: Android NDK not found. Set ANDROID_NDK_HOME or install NDK via Android Studio." >&2
    exit 1
  fi

  HOST_TAG="darwin-x86_64"
  if [ "$(uname -s)" != "Darwin" ]; then
    HOST_TAG="linux-x86_64"
  fi
  TOOLCHAIN_BIN="$NDK_ROOT/toolchains/llvm/prebuilt/$HOST_TAG/bin"
  CLANG="$TOOLCHAIN_BIN/aarch64-linux-android24-clang"
  if [ ! -x "$CLANG" ]; then
    CLANG="$(ls "$TOOLCHAIN_BIN"/aarch64-linux-android*-clang 2>/dev/null | sort -V | tail -n 1 || true)"
  fi
  if [ -z "$CLANG" ] || [ ! -x "$CLANG" ]; then
    echo "Error: aarch64-linux-android clang wrapper not found in $TOOLCHAIN_BIN" >&2
    exit 1
  fi

  export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$CLANG"
  export CC_aarch64_linux_android="$CLANG"
  export AR_aarch64_linux_android="$TOOLCHAIN_BIN/llvm-ar"
  echo "[zime-core] Building Android release ($ANDROID_TARGET) with NDK $(basename "$NDK_ROOT")..."
  (cd "$CORE_DIR" && cargo build --release --offline --target "$ANDROID_TARGET")
  if [ ! -f "$ANDROID_LIB" ]; then
    echo "Error: Android static library not found at $ANDROID_LIB" >&2
    exit 1
  fi
  echo "[zime-core] Android library ready: $ANDROID_LIB"
fi

echo "[zime-core] Done."
