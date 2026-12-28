import hashlib
import json
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import patch
import zipfile

from distribution import ROOT, inventory, sync
from build_desktop import windows


class DistributionTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)
        self.version = sync(ROOT)

    def test_tag_and_sync(self):
        with self.assertRaises(ValueError):
            sync(ROOT, tag="v0.0.0-wrong")
        for name in ["app/build.gradle.kts", "platforms/macos/Resources/Info.plist",
                     "platforms/control-center/pubspec.yaml", f"docs/{self.version}.md"]:
            target = self.folder / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / name, target)
        meta = json.loads((ROOT / "release.json").read_text())
        meta["hubBuild"] += 1
        (self.folder / "release.json").write_text(json.dumps(meta))
        with self.assertRaises(ValueError):
            sync(self.folder)
        sync(self.folder, write=True)
        self.assertEqual(sync(self.folder, tag="v" + self.version), self.version)

    def test_partial_or_unexpected_artifacts_fail(self):
        for name in ["ZIME-1.2.3-macos-arm64.zip", "ZIME-Hub-1.2.3-windows-x64.zip"]:
            (self.folder / name).write_bytes(b"test")
        inventory(self.folder, "1.2.3", desktop_only=True)
        with self.assertRaises(ValueError):
            inventory(self.folder, "1.2.3")
        for suffix in ["arm64-v8a.apk", "full-arm64-v8a.apk"]:
            (self.folder / ("ZIME-1.2.3-" + suffix)).write_bytes(b"test")
        inventory(self.folder, "1.2.3")
        for line in (self.folder / "SHA256SUMS").read_text().splitlines():
            checksum, name = line.split("  ")
            self.assertEqual(checksum, hashlib.sha256((self.folder / name).read_bytes()).hexdigest())
        (self.folder / "old.apk").write_bytes(b"test")
        with self.assertRaises(ValueError):
            inventory(self.folder, "1.2.3")

    def test_windows_zip_layout(self):
        out = self.folder / "build/windows/x64/runner/Release"
        for name in ["zime_control_center.exe", "flutter_windows.dll", "data/icudtl.dat",
                     "data/app.so", "data/flutter_assets/assets/skins/ember.json",
                     "data/flutter_assets/assets/skins/wildblocks.json", "app.pdb"]:
            path = out / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"test")
        dll = self.folder / "target/release/zime_core.dll"
        dll.parent.mkdir(parents=True)
        dll.write_bytes(b"rust")
        with patch("build_desktop.run"), patch("build_desktop.HUB", self.folder), patch("build_desktop.CORE", self.folder):
            with zipfile.ZipFile(windows(self.folder, "1.2.3")) as archive:
                self.assertNotIn("app.pdb", archive.namelist())
                self.assertEqual(archive.read("zime_core.dll"), b"rust")
