"""Build this computer's ZIME desktop package without installing or publishing."""
import hashlib
import os
import platform
import plistlib
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
import zipfile

from distribution import ROOT, sync

HUB = ROOT / "platforms/control-center"
MAC = ROOT / "platforms/macos"
CORE = ROOT / "shared/core"
ICE = "a324536f15d62f0f46315c4ee93f58d01d294342"
SQUIRREL = "614746013212937623d5bbab9901e9c43d1ec937aa32307d6b6092a05e308287"


def run(*cmd, cwd=ROOT):
    tool = shutil.which(cmd[0])
    if not tool:
        raise SystemExit(f"Missing executable: {cmd[0]}")
    subprocess.run([tool, *cmd[1:]], cwd=cwd, check=True)


def prepare_mac(temp):
    ice = MAC / "vendor/rime-ice"
    ice.parent.mkdir(parents=True, exist_ok=True)
    if not ice.exists():
        checkout = temp / "rime-ice"
        run("git", "init", "-q", checkout)
        run("git", "fetch", "--depth=1", "https://github.com/iDvel/rime-ice.git", ICE, cwd=checkout)
        run("git", "checkout", "--detach", "FETCH_HEAD", cwd=checkout)
        shutil.move(checkout, ice)
    if not (ice / "rime_ice.schema.yaml").is_file():
        raise SystemExit(f"Incomplete rime-ice checkout: {ice}")
    dest = MAC / "vendor/librime/lib"
    libraries = ["librime.1.dylib"] + [
        f"rime-plugins/librime-{name}.dylib" for name in ("lua", "octagram", "predict")
    ]
    if all((dest / name).is_file() for name in libraries):
        return
    if dest.exists():
        raise SystemExit(f"Incomplete librime installation: {dest}. Existing files left intact.")
    # Use a local Squirrel installation only when all four binaries match 1.1.2.
    local = Path("/Library/Input Methods/Squirrel.app/Contents/Frameworks")
    hashes = [
        "abb06aa5b3f53de375bc401512b49a7a31b7ed5ee62b2ef7a438512abee5958f",
        "a0862901b4d36d35aba7012f05c132dd087890cca564609c5d1ea3ba9de7c12b",
        "70f587ca908e1b857f4180dc50584b8843ec0852dbc2013248badc5fb0571525",
        "78ba33a2e1d6fd6b7ee456ebfe8d57e3b16f7185d80fd1181600d6cc5fb7ad3f",
    ]
    if all((local / name).is_file() and hashlib.sha256((local / name).read_bytes()).hexdigest() == digest
           for name, digest in zip(libraries, hashes)):
        lib = local / "librime.1.dylib"
    else:
        pkg = temp / "Squirrel.pkg"
        run("curl", "-fLsS", "--retry", "3", "-o", pkg,
            "https://github.com/rime/squirrel/releases/download/1.1.2/Squirrel-1.1.2.pkg")
        if hashlib.sha256(pkg.read_bytes()).hexdigest() != SQUIRREL:
            raise SystemExit("Squirrel package checksum mismatch")
        # Extract only the libraries. Never launch the installer or its scripts.
        run("pkgutil", "--expand-full", pkg, temp / "unpack")
        lib, = (temp / "unpack").glob("**/Squirrel.app/Contents/Frameworks/librime.1.dylib")
    for name in libraries:
        target = temp / "lib" / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(lib.parent / name, target)
    dest.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(temp / "lib", dest)


def verify_archive(path, required):
    with zipfile.ZipFile(path) as archive:
        missing = set(required) - set(archive.namelist())
        if missing or archive.testzip() is not None:
            raise ValueError(f"Invalid package {path}, missing: {sorted(missing)}")


def macos(temp, version):
    prepare_mac(temp)
    run("cargo", "fetch", "--locked", cwd=CORE)
    run("bash", "scripts/build.sh", "release", cwd=MAC)
    app = MAC / "build/ZIME.app"
    run("codesign", "--verify", "--deep", "--strict", app)
    info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
    if info["CFBundleShortVersionString"] != version:
        raise ValueError("Wrong macOS version")
    archive = temp / f"ZIME-{version}-macos-arm64.zip"
    run("ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", app, archive)
    verify_archive(archive, ["ZIME.app/Contents/MacOS/ZIME",
        "ZIME.app/Contents/Helpers/ZIMEHub.app/Contents/MacOS/zime_control_center",
        "ZIME.app/Contents/Frameworks/librime.1.dylib"])
    return archive


def windows(temp, version):
    run("cargo", "build", "--release", "--locked", cwd=CORE)
    run("flutter", "build", "windows", "--release", cwd=HUB)
    release = HUB / "build/windows/x64/runner/Release"
    archive = temp / f"ZIME-Hub-{version}-windows-x64.zip"
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as package:
        for item in sorted(release.rglob("*")):
            if item.is_file() and item.suffix.lower() != ".pdb" and item.name != "zime_core.dll":
                package.write(item, item.relative_to(release))
        package.write(CORE / "target/release/zime_core.dll", "zime_core.dll")
    verify_archive(archive, ["zime_control_center.exe", "flutter_windows.dll",
        "zime_core.dll", "data/icudtl.dat", "data/app.so",
        "data/flutter_assets/assets/skins/ember.json",
        "data/flutter_assets/assets/skins/wildblocks.json"])
    return archive


def main():
    version = sync(ROOT)
    host = (platform.system(), platform.machine().lower())
    build = {("Darwin", "arm64"): macos, ("Windows", "amd64"): windows}.get(host)
    if not build:
        raise SystemExit(f"Supported build hosts: Apple Silicon Mac or Windows x64. Found {host}")
    run("flutter", "pub", "get", cwd=HUB)
    run("flutter", "analyze", "--no-pub", cwd=HUB)
    run("flutter", "test", "--no-pub", "test/zime_skin_test.dart", "test/mac_about_test.dart", cwd=HUB)
    output = ROOT / "build/distribution" / version
    output.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=output) as tmp:
        package = build(Path(tmp), version)
        result = output / package.name
        os.replace(package, result)
        print(f"Package: {result}")
        print(f"SHA256: {hashlib.sha256(result.read_bytes()).hexdigest()}")


if __name__ == "__main__":
    main()
