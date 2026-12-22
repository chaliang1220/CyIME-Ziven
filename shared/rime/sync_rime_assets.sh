#!/usr/bin/env bash
set -euo pipefail

# Assemble a complete Rime SharedSupport directory from ZIME's single-source assets
# + rime-ice base lexicon for any desktop platform (macOS / Linux / Windows).
#
# Usage: sync_rime_assets.sh <rime_ice_dir> <output_shared_support_dir>

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 <rime_ice_dir> <output_shared_support_dir>" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
RIME_ICE_DIR="$1"
OUT_DIR="$2"
ZIME_RIME_CHINESE="$REPO_ROOT/app/src/main/assets/rime_chinese"

if [ ! -d "$RIME_ICE_DIR" ]; then
  echo "Error: rime-ice directory not found at $RIME_ICE_DIR" >&2
  exit 1
fi

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

# 1. Copy rime-ice base schemas, dictionaries, lua, opencc, default.yaml
rsync -a \
  --exclude='.git' \
  --exclude='.github' \
  --exclude='README*' \
  --exclude='LICENSE*' \
  --exclude='others' \
  "$RIME_ICE_DIR/" "$OUT_DIR/"

# 2. Overlay ZIME shared Chinese assets (OpenCC tables, Lua scripts, aux/extra schemas)
if [ -d "$ZIME_RIME_CHINESE" ]; then
  if [ -d "$ZIME_RIME_CHINESE/opencc" ]; then
    mkdir -p "$OUT_DIR/opencc"
    cp -f "$ZIME_RIME_CHINESE/opencc/"* "$OUT_DIR/opencc/"
  fi
  if [ -d "$ZIME_RIME_CHINESE/lua" ]; then
    mkdir -p "$OUT_DIR/lua"
    cp -f "$ZIME_RIME_CHINESE/lua/"* "$OUT_DIR/lua/"
  fi
  for f in "$ZIME_RIME_CHINESE"/*.yaml; do
    [ -e "$f" ] || continue
    base="$(basename "$f")"
    # Keep desktop-friendly schemas & punctuators, skip touch-only T9/14-key layouts by default
    case "$base" in
      t9_*|*_14jian*|zime_t9_*|zime_k14_*) continue ;;
      *) cp -f "$f" "$OUT_DIR/$base" ;;
    esac
  done
fi

# 2.4. Overlay canonical cross-platform Lua (spacing, calculator, date/lunar)
ZIME_SHARED_LUA="$SCRIPT_DIR/lua"
if [ -d "$ZIME_SHARED_LUA" ]; then
  mkdir -p "$OUT_DIR/lua"
  cp -f "$ZIME_SHARED_LUA/"*.lua "$OUT_DIR/lua/"
fi

# 2.5. Copy ZIME built-in topic / cell dictionaries (*.dict.yaml) shared with Android
ZIME_CELL_DICTS="$REPO_ROOT/app/src/main/assets/cell_dictionaries"
if [ -d "$ZIME_CELL_DICTS" ]; then
  for f in "$ZIME_CELL_DICTS"/cell_builtin_*.dict.yaml; do
    [ -e "$f" ] || continue
    cp -f "$f" "$OUT_DIR/$(basename "$f")"
  done
fi

# 2.6. Enable mixed Chinese/English spacing filter in desktop Chinese schemas.
# The Lua filter stays a no-op when the `_zime_cn_en_spacer_off` option is set.
for schema in "$OUT_DIR/rime_ice.schema.yaml" "$OUT_DIR"/double_pinyin*.schema.yaml; do
  [ -f "$schema" ] || continue
  if ! grep -q 'lua_filter@\*cn_en_spacer' "$schema"; then
    perl -0pi -e 's/(\n  filters:\n)/$1    - lua_filter@*cn_en_spacer\n/' "$schema"
  fi
done

# 3. Install ZIME desktop default.custom.yaml baseline & SSOT manifest.json
cp -f "$SCRIPT_DIR/desktop.default.custom.yaml" "$OUT_DIR/default.custom.yaml"
if [ -f "$SCRIPT_DIR/manifest.json" ]; then
  cp -f "$SCRIPT_DIR/manifest.json" "$OUT_DIR/manifest.json"
fi

echo "[ZIME shared] Synced Rime assets -> $OUT_DIR"
