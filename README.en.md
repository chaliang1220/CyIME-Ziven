<h1 align="center">CyIME-Ziven</h1>

<p align="center">
  <a href="README.md">简体中文</a> · English · <a href="README.zh-TW.md">繁體中文</a>
</p>

A personal fork of [CyIME](https://github.com/Cyletix/CyIME). On top of the upstream Android Rime input method, this fork adds a **native macOS client** and a **shared cross-platform layer**.

> **About this repository**: this is not the official CyIME release channel. For Android packages, signature verification and issue reports, use upstream [Cyletix/CyIME](https://github.com/Cyletix/CyIME). The macOS client is source-only for now — build and install it yourself.

## What this fork adds

| Module | Path | Description |
| --- | --- | --- |
| macOS native input method | [`platforms/macos/`](platforms/macos/README.md) | Swift + InputMethodKit + librime (with lua / octagram / predict plugins) |
| Shared core | [`shared/core/`](shared/core/) | Rust crate `cyime-core`: Portable Backup v1, custom phrases, clipboard sync protocol, constant-time auth FFI |
| Desktop Rime asset baseline | [`shared/rime/`](shared/rime/) | Shared desktop Rime config and asset assembly script; Android Rime assets are the single source of truth |

### macOS features

- Native input method service (`IMKServer` / `IMKInputController`) with its own data directory `~/Library/CyIME` (does not touch Squirrel's `~/Library/Rime`)
- rime-ice plus 7 Shuangpin schemas (Xiaohe, Ziranma, Microsoft, ABC, Jiajia, Sogou, Ziguang)
- Caret-following floating candidate window: horizontal / vertical, glass / light / dark / system theme, mouse click and paging
- Single-press Shift toggles Chinese / English (with a small mode toast); traditional output (OpenCC), Chinese punctuation, inline preedit
- **Portable Backup v1**: JSON backup compatible with the Android CyIME (see [`docs/portable-backup.schema.json`](docs/portable-backup.schema.json))
- **Custom phrases**: managed in Preferences, stored in `~/Library/CyIME/custom_phrase.txt`
- **LAN clipboard sync** (`protocol/clipboard-v1`): default port `18740`, Basic auth + SHA-256 + ETag, talks to the Android built-in sync plugin
- **Offline voice input / live caption floating window / screen OCR**: Apple Speech and Vision frameworks, fully on-device

### Cross-platform interop

| Protocol | Direction | Notes |
| --- | --- | --- |
| Portable Backup v1 | macOS ↔ Android | One-way export / merge-import of the backup JSON; unencrypted |
| `protocol/clipboard-v1` | macOS ⇄ Android | Plain HTTP on the LAN, trusted networks only; pairing code stored in local preferences |

## Platform status

| Platform | Status | Notes |
| --- | --- | --- |
| Android | Inherited from upstream | Same features as upstream; see below and upstream docs |
| macOS | New in this fork | Core typing and cross-platform features work; under active iteration |

## Android (inherited from upstream)

Feature parity with upstream CyIME. Highlights:

- **Fully offline**: dictionaries, handwriting, speech, photo OCR and live captions all run on-device
- **Many schemas**: Pinyin 26-key / 9-key / 14-key, six Shuangpin layouts plus custom ones, Wubi, stroke, Cangjie, Zhuyin; English, Japanese, Spanish, Russian, French, German, Italian, Vietnamese, Malay and more
- **Multimodal**: Chinese / English / Japanese handwriting (including LaTeX formulas), offline speech (SenseVoice / Paraformer etc.), photo OCR
- **Accessibility**: live captions for hard-of-hearing users, speaker diarization, works during calls, vibrates when your name is called
- **Look and feel**: fixed / floating / split keyboards, layouts and themes, physical keyboard support
- **Extensions**: categorized dictionaries, plugin market (AI translation / writing / smart reply), Lua plugins

Packages and the full feature list live in upstream [Cyletix/CyIME](https://github.com/Cyletix/CyIME).

## Repository layout

```
app/                  Android app (Kotlin / Jetpack Compose + JNI)
  src/main/jni/       Native modules: librime family, boost, onnxruntime, handwriting, T9 …
  src/main/assets/    Rime schemas and dictionaries (single source of truth)
platforms/macos/      macOS client (Swift Package)
  Sources/CyIME/      Input method service, candidate window, preferences, multimodal HUDs
  Sources/CyIMECore/  Rime engine wrapper, portable backup, clipboard sync server, OCR
  Sources/CLibrime/   librime C API shim
  Sources/CCyimeCore/ Rust core FFI shim
  Sources/CyIMESmokeTest/  End-to-end smoke tests
  scripts/            Build and install scripts
shared/
  core/               Rust shared core (cyime-core, with unit tests)
  rime/               Desktop Rime config baseline and asset assembly script
plugins/              Plugins (including the Android clipboard sync plugin cyime-windows-sync)
scripts/ tools/ docs/ Release gates, dictionary/model tooling, design docs
```

## Build and install

### macOS

Prerequisites:

- macOS 13+, Xcode command line tools (Swift 5.9+)
- Rust toolchain (`cargo`; run `cargo fetch` once in `shared/core/` — the build script compiles with `--offline`)
- `vendor/` is not tracked; prepare it manually before the first build:
  - `platforms/macos/vendor/librime/lib/`: `librime.1.dylib` and `rime-plugins/` (`librime-lua`, `librime-octagram`, `librime-predict`)
  - `platforms/macos/vendor/rime-ice/`: rime-ice schemas and dictionaries

```bash
cd platforms/macos
./scripts/build.sh release     # build and assemble build/CyIME.app
./scripts/install.sh           # install to ~/Library/Input Methods/CyIME.app
```

Then add CyIME under System Settings → Keyboard → Text Input → Input Sources.

### Android

```bash
git clone --recursive https://github.com/chaliang1220/CyIME-Ziven.git
git submodule update --init --recursive

./gradlew assembleDebug
./gradlew assembleRelease
./gradlew assembleOffline
```

Requires JDK 17 and NDK `29.0.14206865`. Release packaging uses `packager.cmd`; see [packaging rules](docs/packaging.md) (Chinese). Stack: Kotlin · Jetpack Compose · Material 3 · librime (JNI / C++) · ONNX Runtime · sherpa-onnx · OpenCV.

## Staying in sync with upstream

| Remote | URL | Purpose |
| --- | --- | --- |
| `origin` | [Cyletix/CyIME](https://github.com/Cyletix/CyIME) | Upstream, read-only reference |
| `ziven` | [chaliang1220/CyIME-Ziven](https://github.com/chaliang1220/CyIME-Ziven) | This fork, push target |

```bash
git fetch origin
git merge origin/main
git push ziven main
```

## Docs

- [macOS client notes](platforms/macos/README.md)
- [Usage guide](docs/usage.md) (Android, from upstream, Chinese)
- [Portable backup schema](docs/portable-backup.schema.json)
- [Packaging and versioning](docs/packaging.md) (Chinese)
- [Credits and third-party licenses](docs/CREDITS.md)

## License

[GPLv3](LICENSE). This fork is based on [Cyletix/CyIME](https://github.com/Cyletix/CyIME) (GPL-3.0, developed independently from [Xime](https://github.com/ximeiorg/Xime) since 2026-09-21); original copyright notices are kept. Third-party components, data and models are distributed under their own licenses — see [Credits](docs/CREDITS.md) and `app/src/main/assets/NOTICE.txt`. Note the math handwriting model was trained on MathWriting (CC BY-NC-SA 4.0) and must not be used commercially.
