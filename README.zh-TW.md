<h1 align="center">ZIME</h1>

<p align="center">
  <strong>多端協同 · 萊茵金屬工業風 · 離線優先 + AI 增強輸入法</strong>
</p>

<p align="center">
  <a href="README.md">简体中文</a> · <a href="README.en.md">English</a> · 繁體中文
</p>

ZIME 是基於 [CyIME](https://github.com/Cyletix/CyIME) 深度二次開發維護的多端協同輸入法專案，涵蓋 **macOS 原生用戶端**、**Android 定製端** 與 **Flutter 跨端控制中心（ZIME Hub）**，並透過 **Rust 共享核心 (`zime-core`)** 與 **N 端獨立快照同步協定 v2** 打通詞頻記憶、片語、詞庫、輸入統計、剪貼簿、檔案快傳與 AI 模型設定。

> **開源聲明**：本倉庫基於 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)（GNU GPL-3.0）獨立演進維護，保留完整上游開源授權與鳴謝。
>
> **下載**：Android APK、外掛包與 macOS 安裝包發佈於 [Releases](https://github.com/chaliang1220/CyIME-Ziven/releases)。

---

## 截圖

以下截圖來自 Flutter 跨端控制中心 **ZIME Hub**（暗色陽極槍灰主題，使用去識別化演示資料）：

<table align="center">
  <tr>
    <td><img alt="輸入統計與 108 鍵鍵盤熱力圖" src="docs/Screenshot/hub-stats.jpg" width="420"><br><p align="center">輸入統計 · 108 鍵鍵盤熱力圖與 24 小時分佈</p></td>
    <td><img alt="片語與詞庫管理" src="docs/Screenshot/hub-phrases.jpg" width="420"><br><p align="center">片語與詞庫 · 自訂片語、跨端備份與細胞詞庫</p></td>
  </tr>
  <tr>
    <td><img alt="跨端同步與 WebDAV 設定" src="docs/Screenshot/hub-sync.jpg" width="420"><br><p align="center">跨端同步 · WebDAV E2EE 與同步節點目錄</p></td>
    <td><img alt="控制台設定與輸入增強" src="docs/Screenshot/hub-settings.jpg" width="420"><br><p align="center">控制台設定 · macOS 原生偏好、模糊音與輸入增強</p></td>
  </tr>
</table>

---

## 核心亮點

### 1. 多端協同與 N 端同步協定 v2（根伺服器 / 跟隨節點）
- **節點角色體系**：每台裝置持有持久化唯一節點 ID（`mac-<8hex>` / `android-<8hex>`），可自由指定 **「根伺服器（主節點）」** 與 **「跟隨節點」**（預設 macOS 為主節點、Android 為跟隨節點）。
- **權威設定單向發佈**：僅根伺服器發佈全域權威設定（`sync/hub_config.json`），包含線上語音模型（ASR）、AI 潤色設定與細胞詞庫開關，跟隨節點自動採用，避免多端互相覆蓋。
- **N 端獨立快照無衝突合併**：
  - **區域網路同步（優先）**：macOS 啟動輕量 HTTP 服務（預設埠 `18740`，Basic 驗證 + SHA-256 + ETag），Android 掃碼即可一鍵配對，支援雙向剪貼簿（含圖片）同步、`librime userdb` 詞頻記憶合併、細胞詞庫與片語同步。
  - **WebDAV 跨網路雲端同步（備援）**：相容堅果雲 / Nextcloud / 群暉 / Alist。各端僅寫入自己的獨立快照 `sync/devices/<device_id>.json`，拉取時自動列舉並合併所有其他裝置的資料；快照與設定使用 Gzip 壓縮，支援可選 AES-256-GCM 端到端加密與 ETag 條件請求（304 跳過）。
  - **N 端輸入統計（G-Counter）**：依裝置 ID 分檔持久化（`typing_stats_peers/<device_id>.txt`），總覽自動累加所有關聯端字數、按鍵熱力與 24 小時輸入分佈，絕不重複計算。

### 2. ZIME Hub 跨端控制中心與鍵盤熱力圖
- **Flutter 跨端控制中心**：`platforms/control-center` 支援 macOS / Windows / Linux / Android，提供 **輸入統計、片語與詞庫、LocalSend 快傳、跨端同步、控制台設定、核心與關於** 六個模組；macOS 端由內嵌的 ZIME Hub 取代原生偏好設定，並透過本機控制端點與 ZIME.app 常駐能力協同。
- **鍵盤按鍵熱力圖**：支援 108 鍵全尺寸、97 鍵等鍵盤配置，提供每日 / 每週 / 每月 / 每年檢視，依按鍵頻率著色（頻率越高顏色越深），並展示高頻按鍵、鍵盤覆蓋率與 24 小時輸入分佈。
- **已學個人詞管理（macOS）**：可在「片語與詞庫」搜尋已學個人詞，支援置頂為自訂片語或刪除誤學詞，刪除同步寫入 userdb tombstone。
- **LocalSend v2.1 相容快傳**：Android 與 macOS 內建 LocalSend v2.1 協定發現與收發，可與官方 LocalSend 互傳文字、圖片和檔案；macOS 收到文字寫入剪貼簿，檔案儲存到 `~/Downloads/ZIME-LocalSend/`。
- **區域網路剪貼簿支援圖片**：macOS 提供剪貼簿圖片服務與 SSE 推送，Android 支援「傳圖到電腦」「拉取電腦截圖」，自動壓縮並寫入相簿與剪貼簿。

### 3. 輸入體驗增強（雙端共享 Lua 與原生設定）
- **中英自動加空格**：候選中的中文與英文、數字相接時自動留空格，如 `B站` → `B 站`、`用 AI 寫`；Android 與 macOS 均可開關。
- **行內計算機**：輸入 `cC` 後接算式直接給出結果，如 `cC1+2*3` → `7`，支援常用數學函式與表達式。
- **時間日期候選**：`rq`、`sj`、`xq`、`dt`、`ts` 等快捷碼統一由共享 Lua 提供日期、時間、農曆、UUID 等候選，可單獨關閉。
- **共享 Lua 資產生成**：輸入增強腳本收斂至 `shared/rime/lua`，Android 與 macOS 從同一份原始碼注入方案與濾鏡。
- **模糊音與括號配對**：macOS 支援 11 組模糊音開關（寫入方案補丁並自動重新部署，可選擇是否作用於雙拼），以及中英文括號自動配對和空括號整對刪除；Android 與 Flutter 控制中心同步補齊相關設定入口。
- **依應用程式自動切換中英文**：macOS 支援依前景應用程式自動切換中英文，可在 Hub 搜尋應用程式或填寫 Bundle ID，支援即時生效與手動 Shift 保持。

### 4. 混合線上語音大模型 + AI 即時潤色
- **線上優先 → 弱網瞬切本機 → 先即時出字 → 再集中潤色**：
  - 優先呼叫線上語音大模型（相容 OpenAI / 阿里雲百煉 `qwen3.5-omni-flash` / 矽基流動 / Groq），弱網或斷網時自動無縫回退本機離線語音引擎（macOS Apple Speech / Android sherpa-onnx）；線上語音優先時背景預熱跳過離線模型載入，降低常駐記憶體。
  - 錄音期間先即時展示轉寫草稿，鬆手後自動透過 LLM 去除口頭禪、加上標點並依風格潤色（口語潤色 / 職場正式 / 精簡要點 / 輕鬆聊天 / 中英互譯）。
- **跨端 AI 提示詞**：雙端潤色與 `translate` 風格提示詞由 Rust 共享核心統一生成。
- **個人詞庫熱詞注入**：自動從本機 Rime `userdb` 提取高頻養成詞注入雲端轉寫提示，顯著提升專有名詞與個人高頻詞辨識準確率。
- **任意階段即時中斷**：macOS 支援 `Esc` / 懸浮條關閉按鈕隨時終止，Android 語音音譜條點擊 `✕` 立即中斷錄音並取消在途網路請求。
- **macOS 長按快捷鍵（Push-to-Talk）與 AI 改寫**：支援在任意輸入框長按指定修飾鍵（如右 `⌥ Option`）即刻說話，鬆開自動辨識潤色並上屏；新增 TextRewriteHUD，可從輸入法選單讀取剪貼簿文字進行改寫或翻譯。

### 5. 萊茵金屬（Rheinmetall）雙模工業 UI 與 macOS 皮膚系統
- **統一精密視覺語言**：亮色拉絲鈦銀（Brushed Titanium）與暗色陽極槍灰（Anodized Gunmetal）雙模自適應，搭配精密鋼藍（`#1E40AF` / `#3B82F6`）高亮、硬朗倒角與極細金屬輪廓線。
- **macOS 端**：高對比單行候選條（帶自造詞/學習詞微標點）、切角金屬模式提示與語音懸浮條、Industrial 網格背景的 AI 改寫面板，以及統一的 ZIME Hub 設定中心。
- **macOS 皮膚系統（V1 / V2 / V3）**：ZIME Hub、原生候選窗與語音懸浮條共用 JSON / `.zimeskin` 皮膚包；內建 **「燼火聖殿」**（哥德魔角 + 呼吸光）與 **「方塊曠野」**（像素風 + 原創像素素材），支援魔角 / 圓角 / 六邊形 / 自訂多邊形 / 透明遮罩異形外框、懸浮拼音列、九宮格 PNG 貼圖及語音獨立配色，詳見 [macOS 皮膚開發指南](platforms/macos/SKINS.md)。
- **Android 端**：獨立「萊茵金屬」雙色鍵盤主題（不污染原版 iOS 漸層、黑白、柔和藍等主題）、全系設定頁萊茵金屬化、20 柱 LED 語音工具列音譜條、重製的快捷選單 LED 指示卡片與工具列排序面板。

---

## 平台能力一覽

| 模組 / 能力 | macOS 端 | Android 端 |
| :--- | :--- | :--- |
| **輸入核心與方案** | 原生 `IMKServer` + `librime`（霧凇拼音 + 7 種雙拼），獨立資料目錄 `~/Library/ZIME` | Kotlin / Jetpack Compose + JNI `librime`（全拼 26 鍵 / 九鍵、雙拼、五筆、倉頡等，已精簡移除 14 鍵與拍照識字） |
| **輸入增強** | 中英自動空格、行內計算機、日期候選、模糊音、括號配對、依應用程式自動切中英文 | 中英自動空格、行內計算機、日期候選、模糊音與括號配對設定入口（共享 Lua 與 Rust 核心） |
| **控制中心** | 內嵌 ZIME Hub（取代原生偏好設定），支援統計熱力圖、片語詞庫、跨端同步與參數設定 | 獨立 Flutter 控制中心工程（`platforms/control-center`），輸入法本體保持原生 |
| **輸入統計** | N 端合併統計 + 108/97 鍵鍵盤熱力圖 + 24h 分佈（支援合併 / 單節點檢視） | 即時打字統計 + 按鍵逐鍵記錄 + N 端合併展示 |
| **細胞詞庫管理** | 內建分類細胞詞庫 + 自訂 `.dict.yaml` / `.txt` 匯入 + 已學個人詞管理 | 內建分類細胞詞庫 + 自訂詞庫匯入 + 區域網路同步下發 |
| **跨端同步** | 區域網路同步伺服器（帶 QR Code）+ WebDAV Gzip/E2EE 自動合併 + 跨端 JSON 備份 v1 | 頂部快捷入口 + 掃碼配對 + 區域網路 / WebDAV Gzip/E2EE 自動回落合併 + 節點角色切換 |
| **區域網路快傳** | LocalSend v2.1 發現與收發 + 剪貼簿圖片服務 | LocalSend v2.1 發現與收發 + 傳圖到電腦 / 拉取電腦截圖 |
| **主題與皮膚** | 萊茵金屬雙模 + V1/V2/V3 自訂皮膚（內建「燼火聖殿」「方塊曠野」，支援異形候選窗、語音浮窗換膚與第三方 `.json`/`.zimeskin` 包） | 萊茵金屬雙色鍵盤主題 + 全系設定頁萊茵金屬化 + 原版多主題 |
| **多模態與 AI** | 長按快捷鍵語音、線上 ASR + AI 潤色、Apple Speech 本機備援、Vision 離線截圖 OCR、TextRewriteHUD | 線上 ASR + AI 潤色、sherpa-onnx 本機離線語音、20 柱 LED 音譜條與即時中斷 |

---

## 倉庫結構

```
app/                  Android 主工程（Kotlin / Jetpack Compose + JNI）
  src/main/jni/       原生模組：librime 全家桶、boost、onnxruntime、手寫、T9 等
  src/main/assets/    Rime 方案與詞庫（跨端唯一資料來源）
platforms/macos/      macOS 原生用戶端（Swift Package）
  Sources/ZIME/       輸入法服務、候選窗、萊茵金屬輔助窗、多模態 HUD、WebDAV/LAN 同步
  Sources/ZIMECore/   Rime 引擎封裝、跨端備份、剪貼簿同步服務、OCR
  Sources/CLibrime/   librime C API shim
  Sources/CZimeCore/  Rust 核心 FFI shim
  Sources/ZIMESmokeTest/  端到端冒煙測試
  scripts/            建置與安裝腳本
platforms/control-center/  Flutter 跨端控制中心 ZIME Hub
shared/
  core/               Rust 共享核心（zime-core，含單元測試與 C FFI）
  rime/               桌面 Rime 設定基線、共享 Lua 與資產聚合腳本
plugins/              內建外掛（含跨端剪貼簿同步外掛）
scripts/ tools/ docs/ 發版腳本、詞庫/模型工具、協定與設計文件、介面截圖
```

---

## 建置與安裝

### macOS

前置相依：
- macOS 13+、Xcode 命令列工具（Swift 5.9+）
- Rust 工具鏈（`cargo`；首次建置前在 `shared/core/` 執行一次 `cargo fetch`，建置腳本以 `--offline` 方式編譯）
- Flutter（用於建置內嵌的 ZIME Hub）
- `vendor/` 目錄不入庫，首次建置前手動準備：
  - `platforms/macos/vendor/librime/lib/`：`librime.1.dylib` 及 `rime-plugins/`（`librime-lua`、`librime-octagram`、`librime-predict`）
  - `platforms/macos/vendor/rime-ice/`：霧凇拼音方案與詞庫

```bash
cd platforms/macos
./scripts/build.sh release     # 編譯 Rust 核心、Swift 與 ZIME Hub，打包 build/ZIME.app
./scripts/install.sh           # 安裝到 ~/Library/Input Methods/ZIME.app
```

安裝後在「系統設定 → 鍵盤 → 文字輸入 → 輸入方式」新增 **ZIME**。

### Android

```bash
# 複製本專案（含子模組）
git clone --recursive https://github.com/chaliang1220/CyIME-Ziven.git

# 僅編譯真機常用 arm64-v8a Debug 包並安裝
./gradlew -I scripts/phone-release-abi.gradle :app:assembleDebug
adb install -r app/build/outputs/apk/debug/ZIME-*-debug-arm64-v8a.apk

# 完整除錯包 / 發佈包（需設定發佈簽章）/ 離線完整包
./gradlew assembleDebug
./gradlew -I scripts/phone-release-abi.gradle assembleRelease
./gradlew -I scripts/phone-release-abi.gradle assembleRelease -PbundleModels=true -PpythonExecutable=python3
```

需要 JDK 17+（CI 使用 JDK 17）、Android SDK 與 NDK `29.0.14206865`。正式發佈須沿用專案發佈簽章，並確認 `apksigner` 校驗 v1 + v2 簽章皆通過；詳見 [貢獻指南](CONTRIBUTING.md) 與 [打包與版本規則](docs/packaging.md)。

### Flutter 控制中心（ZIME Hub）

```bash
cd platforms/control-center
flutter pub get
flutter test                 # 單元測試與元件測試
flutter run -d macos         # 本機執行桌面控制中心；或 flutter build macos --release
```

控制中心預設讀取 `~/Library/ZIME`；可透過 `ZIME_USER_DIR`、`ZIME_DOWNLOAD_DIR`、`ZIME_CORE_LIB`、`ZIME_SHARED_SUPPORT` 覆寫資料目錄與核心庫路徑。

### Rust 共享核心

```bash
cd shared/core
cargo test --offline
# 或統一建置 macOS 宿主庫、Android arm64 靜態庫並同步 C 標頭檔：
../../scripts/build-rust-core.sh
```

---

## 與上游同步

| 遠端 | 位址 | 用途 |
| :--- | :--- | :--- |
| `origin` | [Cyletix/CyIME](https://github.com/Cyletix/CyIME) | 上游參考 |
| `ziven` | [chaliang1220/CyIME-Ziven](https://github.com/chaliang1220/CyIME-Ziven) | 本分支推送目標 |

```bash
git fetch origin
git merge origin/main
git push ziven main
```

## 文件

- [macOS 端說明](platforms/macos/README.md)
- [macOS 皮膚開發指南](platforms/macos/SKINS.md)
- [貢獻指南](CONTRIBUTING.md)
- [安全策略](SECURITY.md)
- [介面截圖說明](docs/Screenshot/README.md)
- [跨端備份格式 (Portable Backup v1)](docs/portable-backup.schema.json)
- [打包與版本規則](docs/packaging.md)
- [鳴謝與第三方授權](docs/CREDITS.md)
- [1.19.2 Android 更新說明](docs/1.19.2.md)
- [1.19.1 Android 更新說明](docs/1.19.1.md)
- [1.19.0 更新說明](docs/1.19.0.md)
- [1.18.3 更新說明](docs/1.18.3.md)

## 授權條款

本專案遵循 [GNU GPLv3](LICENSE) 授權條款開源。基於 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)（GPL-3.0，自 2026-09-21 起獨立於 [Xime](https://github.com/ximeiorg/Xime) 開發）修改並維護，原檔案的著作權聲明均依條款保留；修改後的作品同樣以 GPLv3 發佈，不附加額外限制，完整條款以 [`LICENSE`](LICENSE) 原文為準。第三方引擎與詞庫（Rime / librime、霧凇拼音 rime-ice、OpenCC、sherpa-onnx 等）依各自授權分發，詳見 [鳴謝](docs/CREDITS.md) 與 `app/src/main/assets/NOTICE.txt`。注意公式手寫模型訓練資料 MathWriting 採用 CC BY-NC-SA 4.0，不得用於商業用途。
