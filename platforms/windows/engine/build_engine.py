"""Build zime_rime.dll (ZIME's patched Rime engine, Windows x64) for the Windows TSF prototype.

Reuses the production Android CMake graph (app/src/main/jni) in an isolated source copy, with the
same toolchain trick as tools/ime_lab/host_replay/build_host_windows.py: the Android NDK's clang
compiles for x86_64-pc-windows-msvc, Visual Studio Build Tools provide the MSVC headers, libraries
and linker, and ONNX Runtime comes from its official PyPI wheel.

Usage:
    python platforms/windows/engine/build_engine.py [--fresh] [--parallel 2]
Outputs:
    platforms/windows/build/engine/zime_rime.dll
    platforms/windows/build/engine/onnxruntime.dll
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import glob
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tarfile
import time
import urllib.request
import uuid
import zipfile

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
HOST_REPLAY = REPO / "tools/ime_lab/host_replay"
sys.path.insert(0, str(HOST_REPLAY))
import build_host as hostlib  # noqa: E402  (sha, download, save, run)

ORT_VERSION = "1.28.0"
BOOST_VERSION = "1.89.0"
BOOST_SHA256 = "67acec02d0d118b5de9eb441f5fb707b3a1cdd884be00ca24b9a73c995511f74"
BOOST_URL = f"https://github.com/boostorg/boost/releases/download/boost-{BOOST_VERSION}/boost-{BOOST_VERSION}-cmake.tar.xz"
CODE_SUFFIXES = {".h", ".hpp", ".c", ".cc", ".cpp", ".inc", ".cmake", ".patch", ".in", ".txt"}


def log(message):
    print("[engine] " + message, file=sys.stderr, flush=True)


def find_vcvars():
    candidates = [
        Path(r"C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat"),
        Path(r"C:\Program Files\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat"),
        Path(r"C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvars64.bat"),
        Path(r"C:\Program Files (x86)\Microsoft Visual Studio\2019\BuildTools\VC\Auxiliary\Build\vcvars64.bat"),
    ]
    for candidate in candidates:
        if candidate.is_file():
            return candidate
    vswhere = Path(r"C:\Program Files (x86)\Microsoft Visual Studio\Installer\vswhere.exe")
    if vswhere.is_file():
        output = subprocess.check_output(
            [str(vswhere), "-latest", "-products", "*",
             "-requires", "Microsoft.VisualStudio.Component.VC.Tools.x86.x64",
             "-property", "installationPath"], text=True).strip()
        if output:
            vcvars = Path(output) / "VC/Auxiliary/Build/vcvars64.bat"
            if vcvars.is_file():
                return vcvars
    raise ValueError("Visual Studio Build Tools (vcvars64.bat) not found")


def msvc_environment(vcvars):
    output = subprocess.check_output(f'cmd /d /s /c ""{vcvars}" >nul && set"', text=True, shell=False)
    env = {}
    for line in output.splitlines():
        key, sep, value = line.partition("=")
        if sep:
            env[key] = value
    if "INCLUDE" not in env or "LIB" not in env:
        raise ValueError("vcvars64.bat did not set INCLUDE/LIB")
    return env


def find_cmake_and_ninja(vcvars):
    root = vcvars.parents[3]  # ...\BuildTools
    cmake_dir = root / "Common7/IDE/CommonExtensions/Microsoft/CMake"
    cmake = cmake_dir / "CMake/bin/cmake.exe"
    ninja = cmake_dir / "Ninja/ninja.exe"
    if not cmake.is_file():
        sdk = Path(os.environ.get("ANDROID_HOME") or Path(os.environ["LOCALAPPDATA"]) / "Android/Sdk")
        found = sorted((sdk / "cmake").glob("*/bin/cmake.exe"), key=lambda p: [int(x) for x in p.parts[-3].split(".")])
        if not found:
            raise ValueError("cmake.exe not found (Visual Studio CMake and Android SDK cmake both missing)")
        cmake = found[-1]
        ninja = found[-1].parent / "ninja.exe"
    if not ninja.is_file():
        raise ValueError("ninja.exe not found next to cmake: " + str(ninja))
    return cmake, ninja


def ndk_bin():
    sdk = Path(os.environ.get("ANDROID_HOME") or Path(os.environ["LOCALAPPDATA"]) / "Android/Sdk")
    versions = sorted((sdk / "ndk").glob("*/toolchains/llvm/prebuilt/windows-x86_64/bin"),
                      key=lambda p: [int(x) for x in p.parts[-6].split(".")])
    if not versions:
        raise ValueError("Android NDK (clang) not found under " + str(sdk / "ndk"))
    return versions[-1]


def find_jdk():
    candidates = []
    if os.environ.get("JAVA_HOME"):
        candidates.append(Path(os.environ["JAVA_HOME"]))
    candidates += sorted(glob.glob(r"C:\Program Files\Eclipse Adoptium\jdk-*"), reverse=True)
    for candidate in candidates:
        if (candidate / "bin/java.exe").is_file() and (candidate / "include/jni.h").is_file():
            return Path(candidate)
    raise ValueError("JDK (java.exe + include/jni.h) not found; set JAVA_HOME")


def vs_tool(name, env):
    found = shutil.which(name, path=env.get("PATH") or env.get("Path"))
    if not found:
        raise ValueError(name + " not found in the Visual Studio environment")
    return found


def onnxruntime(cache, env):
    meta = cache / f"onnxruntime-{ORT_VERSION}.pypi.json"
    hostlib.download(f"https://pypi.org/pypi/onnxruntime/{ORT_VERSION}/json", meta)
    entries = [e for e in json.loads(meta.read_text(encoding="utf-8"))["urls"]
               if e["filename"].endswith("win_amd64.whl")]
    if not entries:
        raise ValueError("No onnxruntime win_amd64 wheel for " + ORT_VERSION)
    entry = sorted(entries, key=lambda e: e["filename"])[-1]
    archive = cache / entry["filename"]
    hostlib.download(entry["url"], archive, entry["digests"]["sha256"])
    destination = cache / f"onnxruntime-{ORT_VERSION}-win"
    dll = destination / "onnxruntime.dll"
    implib = destination / "onnxruntime.lib"
    if not implib.is_file():
        destination.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(archive) as zipped:
            member = next(n for n in zipped.namelist() if n.endswith("/capi/onnxruntime.dll"))
            with zipped.open(member) as source, dll.open("wb") as output:
                shutil.copyfileobj(source, output)
        exports = subprocess.check_output([vs_tool("dumpbin", env), "/exports", str(dll)], text=True, env=env)
        names = re.findall(r"^\s+\d+\s+[0-9A-F]+\s+[0-9A-F]{8}\s+(\S+)", exports, re.M)
        if "OrtGetApiBase" not in names:
            raise ValueError("onnxruntime.dll does not export OrtGetApiBase")
        definition = destination / "onnxruntime.def"
        definition.write_text("LIBRARY onnxruntime\nEXPORTS\n" + "".join(f"  {n}\n" for n in names), encoding="ascii")
        subprocess.check_call([vs_tool("lib", env), "/nologo", "/machine:x64", f"/def:{definition}", f"/out:{implib}"], env=env)
    return dll, implib


def extract_boost(cache, source):
    boost = source / "boost"
    if (boost / "libs").is_dir():
        return
    archive = cache / f"boost-{BOOST_VERSION}-cmake.tar.xz"
    hostlib.download(BOOST_URL, archive, BOOST_SHA256)
    log("Extracting Boost " + BOOST_VERSION + " ...")
    staging = cache / ("boost-extract-" + uuid.uuid4().hex)
    staging.mkdir(parents=True)
    try:
        with tarfile.open(archive, "r:xz") as tar:
            tar.extractall(staging, filter="data")
        inner = staging / f"boost-{BOOST_VERSION}"
        if not inner.is_dir():
            inner = next(p for p in staging.iterdir() if p.is_dir())
        if boost.exists():
            shutil.rmtree(boost)
        inner.rename(boost)
    finally:
        if staging.exists():
            shutil.rmtree(staging, ignore_errors=True)
    log("Boost extracted -> " + str(boost))


def snapshot(repo, cache):
    source = cache / "source"
    if (source / ".snapshot-complete").is_file():
        return source
    if source.exists():
        shutil.rmtree(source)
    jni = repo / "app/src/main/jni"
    ignore_names = {".git"}

    def ignore(directory, names):
        ignored = set(n for n in names if n in ignore_names)
        path = Path(directory)
        for name in names:
            if path == jni / "onnxruntime" and name == "lib":
                ignored.add(name)
            if path == jni / "librime" and name == "plugins":
                ignored.add(name)
            if path == jni and name.startswith("boost"):
                ignored.add(name)
        return ignored

    log("Snapshotting " + str(jni) + " -> " + str(source))
    started = time.time()

    def copy_file(src, dst):
        dst.parent.mkdir(parents=True, exist_ok=True)
        if src.suffix in CODE_SUFFIXES:
            data = src.read_bytes().replace(b"\r\n", b"\n")
            dst.write_bytes(data)
        else:
            shutil.copyfile(src, dst)

    for root, dirs, files in os.walk(jni):
        root_path = Path(root)
        rel_dir = root_path.relative_to(jni)
        skip = ignore(root, dirs + files)
        dirs[:] = [d for d in dirs if d not in skip]
        for name in files:
            if name in skip:
                continue
            src = root_path / name
            if src.is_symlink():
                continue
            copy_file(src, source / rel_dir / name)
    plugin_cmake = jni / "librime/plugins/CMakeLists.txt"
    (source / "librime/plugins").mkdir(parents=True, exist_ok=True)
    shutil.copyfile(plugin_cmake, source / "librime/plugins/CMakeLists.txt")
    (source / ".snapshot-complete").write_text("ok\n", encoding="ascii")
    log(f"Snapshot done in {time.time() - started:.1f}s")
    return source


def prepare_source(repo, cache, adapters_src):
    source = snapshot(repo, cache)
    extract_boost(cache, source)
    merged = source / "host-boost-include"
    if not (merged / ".complete").exists():
        log("Merging Boost headers ...")
        for library in sorted((source / "boost/libs").iterdir()):
            headers = library / "include"
            if headers.is_dir():
                shutil.copytree(headers, merged, dirs_exist_ok=True)
        (merged / ".complete").write_text("merged from boost/libs/*/include\n", encoding="utf-8")
    production = (source / "CMakeLists.txt").read_text(encoding="utf-8")
    original = source / "CMakeLists.production.txt"
    if original.exists():
        production = original.read_text(encoding="utf-8")
    else:
        original.write_text(production, encoding="utf-8")
    anchor = "include(Rime)"
    if production.count(anchor) != 1:
        raise ValueError("Production CMake layout changed; review engine adaptation")
    boost_includes = 'include_directories(SYSTEM "${CMAKE_SOURCE_DIR}/host-boost-include")\n'
    windows_block = (boost_includes +
                     'include_directories(SYSTEM "${HOST_ADAPTER_DIR}/win")\n' +
                     'add_compile_definitions(_CRT_SECURE_NO_WARNINGS _CRT_NONSTDC_NO_DEPRECATE)\n')
    head = production[:production.index(anchor)]
    project = re.search(r"^project\([^)]*\)\s*\n", head, re.M)
    if not project:
        raise ValueError("Production CMake has no project() line; review engine adaptation")
    prefix = (head[:project.end()] + windows_block + head[project.end():] +
              'list(PREPEND CMAKE_MODULE_PATH "${HOST_ADAPTER_DIR}")\n' + anchor)
    tail = (HERE / "engine_tail_windows.cmake").read_text(encoding="utf-8")
    (source / "CMakeLists.txt").write_text(prefix + "\n" + tail, encoding="utf-8")
    (source / "cmake/AddRCInfo.cmake").write_text("# windows engine build: no version resource\n", encoding="utf-8")
    return source


def build(args):
    if os.name != "nt":
        raise ValueError("This backend requires Windows x64")
    repo = REPO
    cache = (args.cache or repo / "platforms/windows/build/cache").resolve()
    out = (args.out or repo / "platforms/windows/build/engine").resolve()
    cache.mkdir(parents=True, exist_ok=True)
    out.mkdir(parents=True, exist_ok=True)
    vcvars = find_vcvars()
    env = msvc_environment(vcvars)
    cmake, ninja = find_cmake_and_ninja(vcvars)
    bin_dir = ndk_bin()
    jdk = find_jdk()
    for tool in (cmake, ninja, jdk / "bin/java.exe", jdk / "bin/javac.exe",
                 bin_dir / "clang.exe", bin_dir / "clang++.exe", bin_dir / "llvm-ar.exe", bin_dir / "llvm-rc.exe"):
        if not tool.is_file():
            raise ValueError("Missing tool: " + str(tool))
    log(f"vcvars={vcvars}")
    log(f"cmake={cmake}")
    log(f"ninja={ninja}")
    log(f"ndk={bin_dir.parents[3].name} jdk={jdk.name}")
    dll, implib = onnxruntime(cache / "dependencies", env)
    source = prepare_source(repo, cache, HERE)
    adapters = cache / "adapters"
    if adapters.exists():
        shutil.rmtree(adapters)
    adapters.mkdir(parents=True)
    for src in (HERE / "engine_tail_windows.cmake", HERE / "rime_win.def", HERE / "rime_win_stub.cc"):
        shutil.copyfile(src, adapters / src.name)
    for src in (HOST_REPLAY / "FindBoost.cmake", HOST_REPLAY / "android/log.h",
                HOST_REPLAY / "win/dlfcn.h", HOST_REPLAY / "win/posix_compat.h", HOST_REPLAY / "win/unistd.h",
                HOST_REPLAY / "win/sys/mman.h", HOST_REPLAY / "win/unwind_stub.c"):
        target = adapters / src.relative_to(HOST_REPLAY)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, target)

    directory = cache / "build"
    if args.fresh and directory.exists():
        shutil.rmtree(directory)
    directory.mkdir(parents=True, exist_ok=True)
    posix = lambda p: str(p).replace("\\", "/")
    configure = [cmake, "-S", source, "-B", directory, "-G", "Ninja", "-DCMAKE_BUILD_TYPE=Release",
                 "-DCMAKE_MAKE_PROGRAM=" + posix(ninja),
                 "-DCMAKE_C_COMPILER=" + posix(bin_dir / "clang.exe"), "-DCMAKE_CXX_COMPILER=" + posix(bin_dir / "clang++.exe"),
                 "-DCMAKE_C_COMPILER_TARGET=x86_64-pc-windows-msvc", "-DCMAKE_CXX_COMPILER_TARGET=x86_64-pc-windows-msvc",
                 "-DCMAKE_AR=" + posix(bin_dir / "llvm-ar.exe"), "-DCMAKE_RC_COMPILER=" + posix(bin_dir / "llvm-rc.exe"),
                 "-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded",
                 "-DCMAKE_LINKER_TYPE=MSVC", "-DCMAKE_NINJA_FORCE_RESPONSE_FILE=ON",
                 "-DHOST_ADAPTER_DIR=" + posix(adapters), "-DHOST_JNI_INCLUDE=" + posix(jdk / "include"),
                 "-DHOST_ORT_DIR=" + posix(dll.parent), "-DHOST_ORT_LIBRARY=" + posix(implib),
                 "-DBUILD_TESTING=OFF", "-DBUILD_TEST=OFF"]
    compile_args = [cmake, "--build", directory, "--target", "rime_win", "--parallel", str(args.parallel)]
    log("Configuring ...")
    with (directory / "build.log").open("w", encoding="utf-8") as logfile:
        logfile.write("CONFIGURE " + " ".join(map(str, configure)) + "\n")
        logfile.flush()
        result = subprocess.run(list(map(str, configure)), stdout=logfile, stderr=subprocess.STDOUT, env=env)
        if result.returncode != 0:
            raise RuntimeError(f"CMake configure failed (exit {result.returncode}); see {directory / 'build.log'}")
        log("Building rime_win ...")
        logfile.write("BUILD " + " ".join(map(str, compile_args)) + "\n")
        logfile.flush()
        result = subprocess.run(list(map(str, compile_args)), stdout=logfile, stderr=subprocess.STDOUT, env=env)
        if result.returncode != 0:
            raise RuntimeError(f"CMake build failed (exit {result.returncode}); see {directory / 'build.log'}")
    built = directory / "lib/zime_rime.dll"
    if not built.is_file():
        raise RuntimeError("zime_rime.dll was not produced at " + str(built))
    shutil.copyfile(built, out / "zime_rime.dll")
    shutil.copyfile(dll, out / "onnxruntime.dll")
    manifest = {"built_utc": datetime.now(timezone.utc).isoformat(), "dll": str(out / "zime_rime.dll"),
                "dll_sha256": hostlib.sha(out / "zime_rime.dll"), "dll_size": (out / "zime_rime.dll").stat().st_size,
                "ort_sha256": hostlib.sha(out / "onnxruntime.dll")}
    hostlib.save(out / "manifest.json", manifest)
    return manifest


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", type=Path)
    parser.add_argument("--out", type=Path)
    parser.add_argument("--fresh", action="store_true", help="discard previous build directory")
    parser.add_argument("--parallel", type=int, default=2)
    args = parser.parse_args(argv)
    try:
        manifest = build(args)
        print(json.dumps(manifest, indent=2))
        return 0
    except Exception as error:
        print("ENGINE BUILD FAILED: " + str(error), file=sys.stderr, flush=True)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
