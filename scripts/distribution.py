"""Sync release metadata and verify the exact files before publishing ZIME."""
import argparse
import hashlib
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]


def sync(root, write=False, tag=None):
    meta = json.loads((root / "release.json").read_text(encoding="utf-8"))
    version = meta["version"]
    if not re.fullmatch(r"(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*)){2}", version):
        raise ValueError("Expected a stable x.y.z version")
    if tag is not None and tag != "v" + version:
        raise ValueError(f"Tag {tag} does not match v{version}")
    for key, limit in [("androidCode", 2100000000), ("macBuild", 999999999), ("hubBuild", 65535)]:
        if type(meta[key]) is not int or not 1 <= meta[key] <= limit:
            raise ValueError(f"Invalid {key}")
    edits = {
        "app/build.gradle.kts": [
            (r'^(\s*versionName = ")[^"]+(")$', version),
            (r'^(\s*versionCode = )\d+()$', meta["androidCode"]),
        ],
        "platforms/macos/Resources/Info.plist": [
            (r'(<key>CFBundleShortVersionString</key>\s*<string>)[^<]+(</string>)', version),
            (r'(<key>CFBundleVersion</key>\s*<string>)\d+(</string>)', meta["macBuild"]),
        ],
        "platforms/control-center/pubspec.yaml": [
            (r'^(version: )\S+()$', f"{version}+{meta['hubBuild']}"),
        ],
    }
    changes = {}
    for name, replacements in edits.items():
        path = root / name
        old = text = path.read_text(encoding="utf-8")
        for pattern, value in replacements:
            text, count = re.subn(pattern, lambda m: m[1] + str(value) + m[2], text, flags=re.M)
            if count != 1:
                raise ValueError(f"Expected one version field in {name}: {pattern}")
        if text != old:
            changes[path] = text
    if changes and not write:
        raise ValueError("Run python3 scripts/distribution.py --sync for " + ", ".join(map(str, changes)))
    for path, text in changes.items():
        path.write_text(text, encoding="utf-8")
    if not write:
        notes = root / f"docs/{version}.md"
        if not notes.is_file() or not notes.read_text(encoding="utf-8").strip():
            raise ValueError(f"Missing release notes: {notes}")
    return version


def inventory(folder, version, desktop_only=False):
    required = {
        f"ZIME-{version}-macos-arm64.zip", f"ZIME-Hub-{version}-windows-x64.zip",
    }
    if not desktop_only:
        required.update([f"ZIME-{version}-arm64-v8a.apk", f"ZIME-{version}-full-arm64-v8a.apk"])
    files = {p.name: p for p in folder.iterdir() if p.name not in {"SHA256SUMS", "updates.json"}}
    if required - files.keys():
        raise ValueError(f"Missing packages: {sorted(required - files.keys())}")
    entries = []
    for name, path in sorted(files.items()):
        if name not in required and not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]*\.xipk", name):
            raise ValueError(f"Unexpected release asset: {name}")
        if path.is_symlink() or not path.is_file() or not path.stat().st_size:
            raise ValueError(f"Invalid release asset: {name}")
        digest = hashlib.sha256()
        with path.open("rb") as stream:
            for block in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(block)
        entries.append(dict(name=name, size=path.stat().st_size, sha256=digest.hexdigest()))
    manifest = folder / "updates.json"
    manifest.write_text(json.dumps(dict(version=version, tag="v"+version, assets=entries), indent=2)+"\n")
    lines = [f"{e['sha256']}  {e['name']}\n" for e in entries]
    lines.append(f"{hashlib.sha256(manifest.read_bytes()).hexdigest()}  updates.json\n")
    (folder / "SHA256SUMS").write_text("".join(lines), encoding="ascii")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--sync", action="store_true")
    mode.add_argument("--assets", type=Path)
    parser.add_argument("--tag")
    parser.add_argument("--desktop-only", action="store_true")
    args = parser.parse_args()
    version = sync(ROOT, args.sync, args.tag)
    if args.assets:
        inventory(args.assets, version, args.desktop_only)
    print(version)
