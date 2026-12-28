#!/usr/bin/env python3
"""Assemble the Rime SharedSupport directory for the Windows IME shell.

Python port of shared/rime/sync_rime_assets.sh that uses the pinned rime-ice
archive already cached by Gradle (.gradle/chinese-data/<rev>.zip), downloading
it only when missing.

Usage: sync_assets.py [--out <SharedSupportDir>] [--zip <rime-ice.zip>] [--rev <revision>]
"""

import argparse
import glob
import os
import re
import shutil
import sys
import urllib.request
import zipfile
from pathlib import Path

REVISION = "9e66b0729083b37d217312294f6d516c8d7234be"
ARCHIVE_URL = "https://codeload.github.com/iDvel/rime-ice/zip/{rev}"
REPO_ROOT = Path(__file__).resolve().parents[3]
SKIP_PREFIXES = (".git", ".github", "README", "LICENSE", "others")
SKIP_SCHEMA_RE = re.compile(r"^(t9_|zime_t9_|zime_k14_)|_14jian")


def overlay_dir(src: Path, dst: Path) -> None:
    if not src.is_dir():
        return
    dst.mkdir(parents=True, exist_ok=True)
    for item in src.iterdir():
        if item.is_file():
            shutil.copy2(item, dst / item.name)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default=str(REPO_ROOT / "platforms/windows/build/shared"))
    parser.add_argument("--zip", default=None)
    parser.add_argument("--rev", default=REVISION)
    args = parser.parse_args()

    out = Path(args.out).resolve()
    zip_path = Path(args.zip) if args.zip else REPO_ROOT / ".gradle/chinese-data" / f"{args.rev}.zip"
    if not zip_path.is_file():
        print(f"[assets] downloading rime-ice {args.rev} -> {zip_path}")
        zip_path.parent.mkdir(parents=True, exist_ok=True)
        with urllib.request.urlopen(ARCHIVE_URL.format(rev=args.rev), timeout=300) as resp:
            zip_path.write_bytes(resp.read())

    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)

    with zipfile.ZipFile(zip_path) as archive:
        for entry in archive.infolist():
            if entry.is_dir():
                continue
            relative = entry.filename.split("/", 1)[1] if "/" in entry.filename else entry.filename
            if not relative or relative.startswith(SKIP_PREFIXES) or "/others/" in f"/{relative}":
                continue
            target = out / relative
            if not target.resolve().is_relative_to(out):
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(entry) as src, open(target, "wb") as dst:
                shutil.copyfileobj(src, dst)

    rime_chinese = REPO_ROOT / "app/src/main/assets/rime_chinese"
    overlay_dir(rime_chinese / "opencc", out / "opencc")
    overlay_dir(rime_chinese / "lua", out / "lua")
    if rime_chinese.is_dir():
        for yaml_file in rime_chinese.glob("*.yaml"):
            if not SKIP_SCHEMA_RE.search(yaml_file.name):
                shutil.copy2(yaml_file, out / yaml_file.name)

    overlay_dir(REPO_ROOT / "shared/rime/lua", out / "lua")

    cell_dir = REPO_ROOT / "app/src/main/assets/cell_dictionaries"
    for cell_dict in glob.glob(str(cell_dir / "cell_builtin_*.dict.yaml")):
        shutil.copy2(cell_dict, out / Path(cell_dict).name)

    schemas = [out / "rime_ice.schema.yaml", *sorted(out.glob("double_pinyin*.schema.yaml"))]
    for schema in schemas:
        if not schema.is_file():
            continue
        text = schema.read_text(encoding="utf-8")
        if "lua_filter@*cn_en_spacer" not in text:
            text = text.replace("\n  filters:\n", "\n  filters:\n    - lua_filter@*cn_en_spacer\n", 1)
            schema.write_text(text, encoding="utf-8")

    shared_rime = REPO_ROOT / "shared/rime"
    shutil.copy2(shared_rime / "desktop.default.custom.yaml", out / "default.custom.yaml")
    if (shared_rime / "manifest.json").is_file():
        shutil.copy2(shared_rime / "manifest.json", out / "manifest.json")

    count = sum(1 for _ in out.rglob("*") if _.is_file())
    print(f"[assets] synced Rime SharedSupport -> {out} ({count} files)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
