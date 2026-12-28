<h1 align="center">ZIME</h1>

<p align="center">
  <strong>Multi-device sync · Rheinmetall industrial UI · offline-first + AI-enhanced input method</strong>
</p>

<p align="center">
  <a href="README.md">简体中文</a> · English · <a href="README.zh-TW.md">繁體中文</a>
</p>

ZIME is a multi-device input method project independently developed from [CyIME](https://github.com/Cyletix/CyIME). It ships a **native macOS client**, a **custom Android build**, and the **Flutter cross-platform control center (ZIME Hub)**, tied together by the shared **Rust core (`zime-core`)** and the **N-device snapshot sync protocol v2** for typing memory, phrases, dictionaries, typing statistics, clipboard, file transfer and AI model configuration.

> **License notice**: this repository is an independently maintained fork of [Cyletix/CyIME](https://github.com/Cyletix/CyIME) (GNU GPL-3.0); all upstream license notices and credits are preserved.
>
> **Downloads**: signed Android APKs, plugin packages and the macOS build are published under [Releases](https://github.com/chaliang1220/CyIME-Ziven/releases).

---

## Screenshots

Captured from the Flutter **ZIME Hub** control center (anodized gunmetal dark theme, with sanitized demo data):

<table align="center">
  <tr>
    <td><img alt="Typing statistics and 108-key keyboard heatmap" src="docs/Screenshot/hub-stats.jpg" width="420"><br><p align="center">Typing stats · 108-key heatmap and 24-hour distribution</p></td>
    <td><img alt="Phrases and dictionaries" src="docs/Screenshot/hub-phrases.jpg" width="420"><br><p align="center">Phrases &amp; dictionaries · custom phrases, backup, cell dictionaries</p></td>
  </tr>
  <tr>
    <td><img alt="Cross-device sync and WebDAV configuration" src="docs/Screenshot/hub-sync.jpg" width="420"><br><p align="center">Cross-device sync · WebDAV E2EE and sync node directory</p></td>
    <td><img alt="Control center settings and typing enhancements" src="docs/Screenshot/hub-settings.jpg" width="420"><br><p align="center">Settings · native macOS prefs, fuzzy pinyin and typing enhancements</p></td>
  </tr>
</table>

---

## Highlights

### 1. Multi-device sync with N-device snapshot protocol v2
- **Device roles**: every device keeps a persistent node ID (`mac-<8hex>` / `android-<8hex>`) and can act as the **root hub** or a **follower** (macOS defaults to hub, Android to follower).
- **One-way authoritative config**: only the hub publishes `sync/hub_config.json` (online ASR, AI polish settings, cell dictionary switches); followers adopt it automatically without overwriting each other.
- **Conflict-free per-device snapshots**:
  - **LAN sync (preferred)**: a lightweight HTTP service on macOS (default port `18740`, Basic auth + SHA-256 + ETag); Android pairs by QR code. Supports two-way clipboard sync (including images), `librime userdb` frequency merging, cell dictionaries and custom phrases.
  - **WebDAV cloud sync (fallback)**: works with Jianguoyun / Nextcloud / Synology / Alist. Each device writes only its own snapshot `sync/devices/<device_id>.json`, and pulls merge all peers. Snapshots and configs are Gzip-compressed with optional AES-256-GCM end-to-end encryption and ETag conditional requests (HTTP 304 skip).
  - **N-device typing stats (G-Counter)**: persisted per device (`typing_stats_peers/<device_id>.txt`) and summed across peers without double counting.

### 2. ZIME Hub control center and keyboard heatmap
- **Flutter cross-platform control center**: `platforms/control-center` targets macOS / Windows / Linux / Android with six modules — stats, phrases & dictionaries, LocalSend transfer, cross-device sync, settings, and core/about. On macOS, the embedded ZIME Hub replaces the native preferences window and talks to ZIME.app resident services through a local control endpoint.
- **Keyboard heatmap**: 108-key full-size and 97-key layouts, daily / weekly / monthly / yearly views, frequency-based coloring, top keys, coverage and 24-hour distribution.
- **Learned-word management (macOS)**: search learned personal words, pin them as custom phrases or delete mistakes (deletion writes userdb tombstones).
- **LocalSend v2.1 compatible transfer**: Android and macOS include LocalSend v2.1 discovery and send/receive, interoperable with the official LocalSend app for text, images and files. macOS copies received text to the clipboard and saves files under `~/Downloads/ZIME-LocalSend/`.
- **Clipboard images over LAN**: macOS provides a clipboard image service with SSE push; Android can send images to the computer or pull screenshots, compressing and saving them to the gallery/clipboard.

### 3. Typing enhancements (shared Lua and native settings)
- **Automatic CJK–Latin spacing**: inserts a space when Chinese meets English letters or digits, e.g. `B站` → `B 站`; toggleable on Android and macOS.
- **Inline calculator**: type `cC` followed by an expression, e.g. `cC1+2*3` → `7`.
- **Date/time candidates**: `rq`, `sj`, `xq`, `dt`, `ts` shortcuts are provided by shared Lua for date, time, lunar calendar and UUID candidates, each toggleable.
- **Shared Lua assets**: typing enhancement scripts live in `shared/rime/lua` and are injected into schemas and filters on both Android and macOS.
- **Fuzzy pinyin and paired symbols**: macOS offers 11 fuzzy pinyin groups (written as schema patches and redeployed automatically, optionally for Shuangpin too) plus auto-pairing of Chinese/English brackets and whole-pair deletion. Android and the Flutter control center expose the matching settings.
- **Per-app Chinese/English switch**: macOS can switch input mode based on the frontmost app, with app search or Bundle ID entry, live updates and manual Shift override.

### 4. Hybrid online speech model + AI polish
- **Online first → local fallback → live draft → LLM polish**: calls an online speech model (OpenAI / Alibaba Bailian `qwen3.5-omni-flash` / SiliconFlow / Groq compatible) and falls back seamlessly to local on-device speech (Apple Speech on macOS, sherpa-onnx on Android). When online ASR is preferred, prewarming skips loading local models to reduce memory.
- **Polish styles and translation**: spoken cleanup, formal, concise, casual and `translate` styles; prompts are generated by the shared Rust core.
- **Personal hotword injection**: high-frequency learned words from the local Rime `userdb` are injected into cloud transcription prompts to improve proper-noun accuracy.
- **Immediate cancellation**: `Esc` / close button on macOS, or the `✕` on Android's spectrum bar, cancels recording and in-flight requests.
- **Push-to-talk and AI rewrite HUD (macOS)**: hold a modifier key (e.g. right `⌥ Option`) to dictate and auto-commit polished text; TextRewriteHUD can rewrite or translate clipboard text from the input method menu.

### 5. Rheinmetall dual-mode industrial UI & macOS skin system
- **Unified visual language**: Brushed Titanium light and Anodized Gunmetal dark modes with steel-blue highlights (`#1E40AF` / `#3B82F6`), chamfered panels and fine metal outlines.
- **macOS**: high-contrast single-row candidate bar, chamfered mode toast and voice HUD, grid-backed AI rewrite panel, and the unified ZIME Hub settings center.
- **macOS skin system (V1 / V2 / V3)**: shared JSON / `.zimeskin` skin packages across ZIME Hub, the native candidate window and the voice HUD; ships with built-in **Ember Sanctum** (gothic horned crest & glow) and **Wildblocks** (pixel ornament & original pixel sprites), supporting sculpted shells (inferno, rounded, hexagon, custom polygon, alpha mask), floating preedit bar, 9-slice PNG assets and per-skin voice overrides — see [macOS skin guide](platforms/macos/SKINS.md).
- **Android**: dedicated Rheinmetall keyboard themes, Rheinmetall-styled settings, a 20-bar LED voice toolbar and redesigned quick-menu cards.

---

## Platform matrix

| Module / capability | macOS | Android |
| :--- | :--- | :--- |
| **Input core & schemas** | Native `IMKServer` + `librime` (rime-ice + 7 Shuangpin layouts), data dir `~/Library/ZIME` | Kotlin / Jetpack Compose + JNI `librime` (Pinyin 26-key / 9-key, Shuangpin, Wubi, Cangjie, etc.; 14-key and photo OCR removed) |
| **Typing enhancements** | Auto CJK spacing, calculator, date candidates, fuzzy pinyin, paired symbols, per-app language switch | Auto CJK spacing, calculator, date candidates, fuzzy pinyin and paired-symbol settings (shared Lua + Rust core) |
| **Control center** | Embedded ZIME Hub replacing native preferences: telemetry heatmap, phrases/dictionaries, sync, settings | Standalone Flutter control center project (`platforms/control-center`); the IME itself stays native |
| **Typing stats** | Merged N-device stats, 108/97-key heatmap and 24h distribution (all / single node) | Real-time typing stats, per-key counts and merged N-device view |
| **Cell dictionaries** | Built-in categorized dictionaries + `.dict.yaml` / `.txt` import + learned-word management | Built-in categorized dictionaries + custom import + LAN sync delivery |
| **Sync** | LAN sync server with QR pairing + WebDAV Gzip/E2EE merge + portable JSON backup v1 | Quick entry + QR pairing + LAN / WebDAV Gzip/E2EE fallback merge + role switching |
| **LAN transfer** | LocalSend v2.1 discovery and transfer + clipboard image service | LocalSend v2.1 discovery and transfer + send/pull clipboard images |
| **Themes & skins** | Rheinmetall dual-mode + V1/V2/V3 custom skins (built-in Ember Sanctum & Wildblocks, sculpted candidate & voice HUDs, third-party `.json`/`.zimeskin` packs) | Rheinmetall dual-tone keyboard themes, styled settings and classic themes |
| **Multimodal & AI** | Push-to-talk voice, online ASR + AI polish, Apple Speech fallback, Vision offline OCR, TextRewriteHUD | Online ASR + AI polish, local sherpa-onnx speech, 20-bar LED spectrum and cancellation |

---

## Repository layout

```
app/                  Android app (Kotlin / Jetpack Compose + JNI)
  src/main/jni/       Native modules: librime family, boost, onnxruntime, handwriting, T9 …
  src/main/assets/    Rime schemas and dictionaries (single source of truth)
platforms/macos/      macOS client (Swift Package)
  Sources/ZIME/       Input method service, candidate window, HUDs, WebDAV/LAN sync
  Sources/ZIMECore/   Rime engine wrapper, portable backup, clipboard sync, OCR
  Sources/CLibrime/   librime C API shim
  Sources/CZimeCore/  Rust core FFI shim
  Sources/ZIMESmokeTest/  End-to-end smoke tests
  scripts/            Build and install scripts
platforms/control-center/  Flutter cross-platform control center (ZIME Hub)
shared/
  core/               Rust shared core (zime-core, unit tests and C FFI)
  rime/               Desktop Rime baseline, shared Lua and asset assembly scripts
plugins/              Plugins (including the cross-device clipboard sync plugin)
scripts/ tools/ docs/ Release scripts, dictionary/model tooling, design docs, screenshots
```

---

## Build and install

### macOS

Prerequisites:
- macOS 13+, Xcode command line tools (Swift 5.9+)
- Rust toolchain (`cargo`; run `cargo fetch` once in `shared/core/` — the build script compiles with `--offline`)
- Flutter (to build the embedded ZIME Hub)
- `vendor/` is not tracked; prepare it manually before the first build:
  - `platforms/macos/vendor/librime/lib/`: `librime.1.dylib` and `rime-plugins/` (`librime-lua`, `librime-octagram`, `librime-predict`)
  - `platforms/macos/vendor/rime-ice/`: rime-ice schemas and dictionaries

```bash
cd platforms/macos
./scripts/build.sh release     # Rust core + Swift + ZIME Hub → build/ZIME.app
./scripts/install.sh           # install to ~/Library/Input Methods/ZIME.app
```

Then add **ZIME** under System Settings → Keyboard → Text Input → Input Sources.

### Android

```bash
git clone --recursive https://github.com/chaliang1220/CyIME-Ziven.git

# arm64-v8a debug build for physical devices
./gradlew -I scripts/phone-release-abi.gradle :app:assembleDebug
adb install -r app/build/outputs/apk/debug/ZIME-*-debug-arm64-v8a.apk

# Full debug / signed release / offline full build
./gradlew assembleDebug
./gradlew -I scripts/phone-release-abi.gradle assembleRelease
./gradlew -I scripts/phone-release-abi.gradle assembleRelease -PbundleModels=true -PpythonExecutable=python3
```

Requires JDK 17+ (CI uses 17), the Android SDK and NDK `29.0.14206865`. Official releases must use the project release keystore and pass `apksigner` v1 + v2 verification; see [CONTRIBUTING.md](CONTRIBUTING.md) and [packaging rules](docs/packaging.md) (Chinese).

### Flutter control center (ZIME Hub)

```bash
cd platforms/control-center
flutter pub get
flutter test                 # unit and widget tests
flutter run -d macos         # run the desktop control center; or flutter build macos --release
```

The Hub reads `~/Library/ZIME` by default. Override paths with `ZIME_USER_DIR`, `ZIME_DOWNLOAD_DIR`, `ZIME_CORE_LIB` and `ZIME_SHARED_SUPPORT`.

### Rust shared core

```bash
cd shared/core
cargo test --offline
# or build the host dylib, Android arm64 static library and sync the C header:
../../scripts/build-rust-core.sh
```

---

## Staying in sync with upstream

| Remote | URL | Purpose |
| --- | --- | --- |
| `origin` | [Cyletix/CyIME](https://github.com/Cyletix/CyIME) | Upstream reference |
| `ziven` | [chaliang1220/CyIME-Ziven](https://github.com/chaliang1220/CyIME-Ziven) | Push target for this fork |

```bash
git fetch origin
git merge origin/main
git push ziven main
```

## Docs

- [macOS client notes](platforms/macos/README.md)
- [macOS skin guide](platforms/macos/SKINS.md) (Chinese)
- [Contributing guide](CONTRIBUTING.md)
- [Security policy](SECURITY.md)
- [Screenshot notes](docs/Screenshot/README.md)
- [Portable backup schema](docs/portable-backup.schema.json)
- [Packaging and versioning](docs/packaging.md) (Chinese)
- [Credits and third-party licenses](docs/CREDITS.md)
- [1.19.2 Android release notes](docs/1.19.2.md) (Chinese)
- [1.19.1 Android release notes](docs/1.19.1.md) (Chinese)
- [1.19.0 release notes](docs/1.19.0.md) (Chinese)
- [1.18.3 release notes](docs/1.18.3.md) (Chinese)

## License

[GPLv3](LICENSE). This project is a modified fork of [Cyletix/CyIME](https://github.com/Cyletix/CyIME) (GPL-3.0, developed independently from [Xime](https://github.com/ximeiorg/Xime) since 2026-09-21). Original copyright notices are preserved, and modified works are distributed under GPLv3 with no additional restrictions; the canonical terms in [`LICENSE`](LICENSE) are kept verbatim. Third-party components, data and models are distributed under their own licenses — see [Credits](docs/CREDITS.md) and `app/src/main/assets/NOTICE.txt`. Note the math handwriting model was trained on MathWriting (CC BY-NC-SA 4.0) and must not be used commercially.
