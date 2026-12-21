<h1 align="center">CyIME-Ziven</h1>

<p align="center">
  <a href="README.md">简体中文</a> · <a href="README.en.md">English</a> · 繁體中文
</p>

個人維護的 [CyIME](https://github.com/Cyletix/CyIME) fork。在上游 Android Rime 輸入法的基礎上，新增 **macOS 原生用戶端** 與 **跨端共享層**。

> **關於本倉庫**：本倉庫不是 CyIME 的官方發佈管道。Android 安裝檔的下載、簽章校驗與問題回報請認準上游 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)。macOS 端目前僅以原始碼形式提供，請自行建置安裝。

## 本 fork 新增了什麼

| 模組 | 路徑 | 說明 |
| --- | --- | --- |
| macOS 原生輸入法 | [`platforms/macos/`](platforms/macos/README.md) | Swift + InputMethodKit + librime（含 lua / octagram / predict 外掛） |
| 跨端共享核心 | [`shared/core/`](shared/core/) | Rust crate `cyime-core`：跨端備份 v1、自訂片語、剪貼簿同步協定、常數時間驗證 FFI |
| 桌面 Rime 資產基線 | [`shared/rime/`](shared/rime/) | 桌面端共享設定與資產聚合腳本，以 Android 端 Rime 資產為單一資料來源 |

### macOS 端功能

- 原生輸入法服務（`IMKServer` / `IMKInputController`），設定目錄獨立於 `~/Library/CyIME`，不干擾鼠鬚管（`~/Library/Rime`）
- 霧凇拼音 + 7 種雙拼方案（小鶴、自然碼、微軟、智慧 ABC、拼音加加、搜狗、紫光）
- 游標跟隨懸浮候選窗：橫排 / 直排、毛玻璃 / 淺色 / 深色 / 跟隨系統主題、滑鼠點選與翻頁
- 單按 Shift 切換中 / 英文（帶狀態提示）、繁體輸出（OpenCC）、中文標點、行內預編輯
- **跨端備份 v1**：與 Android CyIME 相容的 JSON 備份（格式見 [`docs/portable-backup.schema.json`](docs/portable-backup.schema.json)）
- **自訂片語**：偏好設定內增刪，寫入 `~/Library/CyIME/custom_phrase.txt`
- **區域網路剪貼簿同步**（`protocol/clipboard-v1`）：預設埠 `18740`，Basic 驗證 + SHA-256 校驗 + ETag，對接 Android 端內建同步外掛
- **離線語音輸入 / 即時字幕浮窗 / 螢幕截圖識字（OCR）**：基於 Apple Speech 與 Vision 框架，全部本機執行

### 跨端互通

| 協定 | 方向 | 說明 |
| --- | --- | --- |
| Portable Backup v1 | macOS ↔ Android | 備份 JSON 單向匯出 / 合併匯入；檔案未加密 |
| `protocol/clipboard-v1` | macOS ⇄ Android | 區域網路 HTTP 明文，僅限可信網路；配對碼存於本機偏好設定 |

## 平台狀態

| 平台 | 狀態 | 說明 |
| --- | --- | --- |
| Android | 繼承自上游 | 功能與上游一致，見下方「Android 端」與上游說明 |
| macOS | 本 fork 新增 | 輸入核心與跨端能力已可用；持續迭代中 |

## Android 端（繼承自上游）

能力與上游 CyIME 一致，簡要概覽：

- **全離線**：詞庫、手寫、語音辨識、拍照識字、即時字幕皆在手機本機執行
- **多方案**：全拼 26 鍵 / 九鍵 / 14 鍵，六種雙拼及自建雙拼，五筆、筆畫、倉頡、注音，英 / 日 / 西 / 俄 / 法 / 德 / 義 / 越 / 馬來等外語
- **多模態**：中文 / 英文 / 日文手寫（含 LaTeX 公式）、離線語音、拍照識字
- **無障礙**：聽障即時字幕，自動區分說話人，通話時可用，有人叫名字時震動
- **外觀與輸入**：固定 / 懸浮 / 分體鍵盤，多種鍵盤排列與主題，實體鍵盤支援
- **擴充**：分類詞庫、外掛市集（AI 翻譯 / 幫寫 / 智慧回覆等）、Lua 外掛

安裝檔與完整功能說明見上游倉庫 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)。

## 倉庫結構

```
app/                  Android 主工程（Kotlin / Jetpack Compose + JNI）
  src/main/jni/       原生模組：librime 全家桶、boost、onnxruntime、手寫、T9 等
  src/main/assets/    Rime 方案與詞庫（跨端唯一資料來源）
platforms/macos/      macOS 原生用戶端（Swift Package）
  Sources/CyIME/      輸入法服務、候選窗、偏好設定、多模態 HUD
  Sources/CyIMECore/  Rime 引擎封裝、跨端備份、剪貼簿同步服務、OCR
  Sources/CLibrime/   librime C API shim
  Sources/CCyimeCore/ Rust 核心 FFI shim
  Sources/CyIMESmokeTest/  端到端冒煙測試
  scripts/            建置與安裝腳本
shared/
  core/               Rust 共享核心（cyime-core，含單元測試）
  rime/               桌面 Rime 設定基線與資產聚合腳本
plugins/              外掛（含 Android 剪貼簿同步外掛 cyime-windows-sync）
scripts/ tools/ docs/ 發版門禁、詞庫/模型工具、設計文件
```

## 建置與安裝

### macOS

前置相依：

- macOS 13+、Xcode 命令列工具（Swift 5.9+）
- Rust 工具鏈（`cargo`；首次建置前在 `shared/core/` 執行一次 `cargo fetch`，建置腳本以 `--offline` 方式編譯）
- `vendor/` 目錄不入庫，首次建置前手動準備：
  - `platforms/macos/vendor/librime/lib/`：`librime.1.dylib` 及 `rime-plugins/`（`librime-lua`、`librime-octagram`、`librime-predict`）
  - `platforms/macos/vendor/rime-ice/`：霧凇拼音方案與詞庫

```bash
cd platforms/macos
./scripts/build.sh release     # 編譯並打包 build/CyIME.app
./scripts/install.sh           # 安裝到 ~/Library/Input Methods/CyIME.app
```

安裝後在「系統設定 → 鍵盤 → 文字輸入 → 輸入方式」新增 CyIME。

### Android

```bash
git clone --recursive https://github.com/chaliang1220/CyIME-Ziven.git
git submodule update --init --recursive

./gradlew assembleDebug
./gradlew assembleRelease
./gradlew assembleOffline
```

需要 JDK 17 和 NDK `29.0.14206865`。日常出包用 `packager.cmd`，版本規則見 [打包與版本規則](docs/packaging.md)。技術堆疊：Kotlin · Jetpack Compose · Material 3 · librime（JNI / C++）· ONNX Runtime · sherpa-onnx · OpenCV。

## 與上游同步

| 遠端 | 位址 | 用途 |
| --- | --- | --- |
| `origin` | [Cyletix/CyIME](https://github.com/Cyletix/CyIME) | 上游，唯讀參考 |
| `ziven` | [chaliang1220/CyIME-Ziven](https://github.com/chaliang1220/CyIME-Ziven) | 本 fork，推送目標 |

```bash
git fetch origin
git merge origin/main
git push ziven main
```

## 文件

- [macOS 端說明](platforms/macos/README.md)
- [使用說明](docs/usage.md)（Android 端，源自上游）
- [跨端備份格式](docs/portable-backup.schema.json)
- [打包與版本規則](docs/packaging.md)
- [鳴謝與第三方授權](docs/CREDITS.md)

## 授權條款

[GPLv3](LICENSE)。本 fork 基於 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)（GPL-3.0，自 2026-09-21 起基於 [Xime](https://github.com/ximeiorg/Xime) 獨立開發），原始碼中原有的著作權聲明照常保留。第三方元件、資料與模型依各自授權分發，見 [鳴謝](docs/CREDITS.md) 與 `app/src/main/assets/NOTICE.txt`。注意公式手寫模型的訓練資料 MathWriting 為 CC BY-NC-SA 4.0，不得用於商業用途。
