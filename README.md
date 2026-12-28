<h1 align="center">ZIME</h1>

<p align="center">
  <strong>多端协同 · 莱茵金属工业风 · 离线优先 + AI 增强输入法</strong>
</p>

<p align="center">
  简体中文 · <a href="README.en.md">English</a> · <a href="README.zh-TW.md">繁體中文</a>
</p>

ZIME 是基于 [CyIME](https://github.com/Cyletix/CyIME) 深度二开维护的多端协同输入法项目，覆盖 **macOS 原生客户端**、**Android 定制端** 与 **Flutter 跨端控制中心（ZIME Hub）**，并通过 **Rust 共享核心 (`zime-core`)** 与 **N 端独立快照同步协议 v2** 打通词频记忆、短语、词库、输入统计、剪贴板、文件快传与 AI 模型配置。

> **开源声明**：本仓库基于 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)（GNU GPL-3.0）独立演进维护，保留完整上游开源协议与致谢。
>
> **下载**：Android APK、插件包与 macOS 安装包发布在 [Releases](https://github.com/chaliang1220/CyIME-Ziven/releases)。
> **桌面端本地构建**：[Mac 与 Windows 分机打包、版本同步及校验](docs/desktop-distribution.md)

---

## 截图

以下截图来自 Flutter 跨端控制中心 **ZIME Hub**（暗色阳极枪灰主题，使用脱敏演示数据）：

<table align="center">
  <tr>
    <td><img alt="输入统计与 108 键键盘热力图" src="docs/Screenshot/hub-stats.jpg" width="420"><br><p align="center">输入统计 · 108 键键盘热力图与 24 小时分布</p></td>
    <td><img alt="短语与词库管理" src="docs/Screenshot/hub-phrases.jpg" width="420"><br><p align="center">短语与词库 · 自定义短语、跨端备份与细胞词库</p></td>
  </tr>
  <tr>
    <td><img alt="跨端同步与 WebDAV 配置" src="docs/Screenshot/hub-sync.jpg" width="420"><br><p align="center">跨端同步 · WebDAV E2EE 与同步节点目录</p></td>
    <td><img alt="控制台设置与输入增强" src="docs/Screenshot/hub-settings.jpg" width="420"><br><p align="center">控制台设置 · macOS 原生偏好、模糊音与输入增强</p></td>
  </tr>
</table>

---

## 核心亮点

### 1. 多端协同与 N 端同步协议 v2（根服务器 / 跟随节点）
- **节点角色体系**：每台设备拥有持久化唯一节点 ID（`mac-<8hex>` / `android-<8hex>`），可自由指定 **「根服务器（主节点）」** 与 **「跟随节点」**（默认 macOS 为主节点、Android 为跟随节点）。
- **权威配置单向发布**：仅根服务器发布全局权威配置（`sync/hub_config.json`），包含在线语音大模型（ASR）、AI 润色配置与细胞词库开关，跟随节点自动采纳，避免多端互相覆盖。
- **N 端独立快照无冲突合并**：
  - **局域网同步（优先）**：macOS 启动轻量 HTTP 服务（默认端口 `18740`，Basic 鉴权 + SHA-256 + ETag），Android 扫码即可一键配对，支持双向剪贴板（含图片）同步、`librime userdb` 词频记忆合并、细胞词库/短语同步。
  - **WebDAV 跨网络云同步（兜底）**：兼容坚果云 / Nextcloud / 群晖 / Alist。各端仅写入自己的独立快照 `sync/devices/<device_id>.json`，拉取时自动枚举并合并所有其他设备的数据；快照与配置使用 Gzip 压缩，支持可选 AES-256-GCM 端到端加密与 ETag 条件请求（304 跳过）。
  - **N 端输入统计（G-Counter）**：按设备 ID 分文件持久化（`typing_stats_peers/<device_id>.txt`），总览自动累加所有关联端字数、按键热力与 24 小时输入分布，绝不重复计数。

### 2. ZIME Hub 跨端控制中心与键盘热力图
- **Flutter 跨端控制中心**：`platforms/control-center` 支持 macOS / Windows / Linux / Android，提供 **输入统计、短语与词库、LocalSend 快传、跨端同步、控制台设置、核心与关于** 六个模块；macOS 端由内嵌的 ZIME Hub 替代原生偏好设置，并通过本机控制端点与 ZIME.app 常驻能力协同。
- **键盘按键热力图**：支持 108 键全尺寸、97 键等键盘布局，提供每日 / 每周 / 每月 / 每年视图，按按键频率着色（频率越高颜色越深），并展示高频按键、键盘覆盖率与 24 小时输入分布。
- **已学个人词管理（macOS）**：可在「短语与词库」中搜索已学个人词，支持置顶为自定义短语或删除误学词，删除同步写入 userdb tombstone。
- **LocalSend v2.1 兼容快传**：Android 与 macOS 内置 LocalSend v2.1 协议发现与收发，可与官方 LocalSend 互传文本、图片和文件；macOS 收到文本写入剪贴板，文件保存到 `~/Downloads/ZIME-LocalSend/`。
- **局域网剪贴板支持图片**：macOS 提供剪贴板图片服务与 SSE 推送，Android 支持「发图到电脑」「拉取电脑截图」，自动压缩并写入相册与剪贴板。

### 3. 输入体验增强（双端共享 Lua 与原生设置）
- **中英自动加空格**：候选中的中文与英文、数字相接时自动留空格，如 `B站` → `B 站`、`用 AI 写`；Android 与 macOS 均可开关。
- **行内计算器**：输入 `cC` 后接算式直接给出结果，如 `cC1+2*3` → `7`，支持常用数学函数与表达式。
- **时间日期候选**：`rq`、`sj`、`xq`、`dt`、`ts` 等快捷码统一由共享 Lua 提供日期、时间、农历、UUID 等候选，可单独关闭。
- **共享 Lua 资产生成**：输入增强脚本收敛到 `shared/rime/lua`，Android 与 macOS 从同一份源码注入方案与过滤器。
- **模糊音与括号配对**：macOS 支持 11 组模糊音开关（写入方案补丁并自动重新部署，可选择是否作用于双拼），以及中英文括号自动配对和空括号整对删除；Android 与 Flutter 控制中心同步补齐相关设置入口。
- **按应用自动切换中英文**：macOS 支持按前台应用自动切换中英文，可在 Hub 中搜索应用或填写 Bundle ID，支持实时生效与手动 Shift 保持。

### 4. 混合在线语音大模型 + AI 实时润色
- **在线优先 → 弱网秒切本地 → 先实时出字 → 再集中润色**：
  - 优先调用在线语音大模型（兼容 OpenAI / 阿里云百炼 `qwen3.5-omni-flash` / 硅基流动 / Groq），弱网或断网时自动无缝回退本地离线语音引擎（macOS Apple Speech / Android sherpa-onnx）；在线语音优先时后台预热跳过离线模型加载，降低常驻内存。
  - 录音期间先实时展示转写草稿，松手后自动通过 LLM 去口水词、加标点并按风格润色（口语润色 / 职场正式 / 精简要点 / 轻松聊天 / 中英互译）。
- **跨端 AI 提示词**：双端润色与 `translate` 风格提示词由 Rust 共享核心统一生成。
- **个人词库热词注入**：自动从本机 Rime `userdb` 提取高频养成词注入云端转写提示，显著提升专有名词与个人高频词识别准确率。
- **任意阶段即时中断**：macOS 支持 `Esc` / 悬浮条关闭按钮随时终止，Android 语音音谱条点击 `✕` 立即中断录音并取消在途网络请求。
- **macOS 长按快捷键（Push-to-Talk）与 AI 改写**：支持在任意输入框长按指定修饰键（如右 `⌥ Option`）即刻说话，松开自动识别润色并上屏；新增 TextRewriteHUD，可从输入法菜单读取剪贴板文本进行改写或翻译。

### 5. 莱茵金属（Rheinmetall）双模工业 UI 与 macOS 皮肤系统
- **统一精密视觉语言**：亮色拉丝钛银（Brushed Titanium）与暗色阳极枪灰（Anodized Gunmetal）双模自适应，搭配精密钢蓝（`#1E40AF` / `#3B82F6`）高亮、硬朗倒角与极细金属轮廓线。
- **macOS 端**：高对比度单行候选条（带自造词/学习词微标点）、切角金属模式提示与语音悬浮条、Industrial 网格背景的 AI 改写面板，以及统一的 ZIME Hub 设置中心。
- **macOS 皮肤系统（V1 / V2 / V3）**：ZIME Hub、原生候选窗与语音浮窗共用 JSON / `.zimeskin` 皮肤包；内置 **「烬火圣殿」**（哥特魔角 + 呼吸光）与 **「方块旷野」**（像素风 + 原创像素素材），支持魔角 / 圆角 / 六边形 / 自定义多边形 / 透明遮罩异形外框、悬浮拼音栏、九宫格 PNG 贴图及语音独立配色，详见 [macOS 皮肤开发指南](platforms/macos/SKINS.md)。
- **Android 端**：独立「莱茵金属」双色键盘主题（不污染原版 iOS 渐变、黑白、柔和蓝等主题）、全系设置页莱茵金属化、20 柱 LED 语音工具栏音谱条、重制的快捷菜单 LED 指示卡片与工具栏排序面板。

---

## 平台能力一览

| 模块 / 能力 | macOS 端 | Android 端 |
| :--- | :--- | :--- |
| **输入核心与方案** | 原生 `IMKServer` + `librime`（雾凇拼音 + 7 种双拼），独立配置目录 `~/Library/ZIME` | Kotlin / Jetpack Compose + JNI `librime`（全拼 26 键 / 九键、双拼、五笔、仓颉等，已精简移除 14 键与拍照识字） |
| **输入增强** | 中英自动空格、行内计算器、日期候选、模糊音、括号配对、按应用自动切中英文 | 中英自动空格、行内计算器、日期候选、模糊音与括号配对设置入口（共享 Lua 与 Rust 核心） |
| **控制中心** | 内嵌 ZIME Hub（替代原生偏好设置），支持统计热力图、短语词库、跨端同步与参数配置 | 独立 Flutter 控制中心工程（`platforms/control-center`），输入法本体保持原生 |
| **输入统计** | N 端合并统计 + 108/97 键键盘热力图 + 24h 分布（支持合并 / 单节点视角） | 实时打字统计 + 按键逐键记录 + N 端合并展示 |
| **细胞词库管理** | 内置分类细胞词库 + 自定义 `.dict.yaml` / `.txt` 导入 + 已学个人词管理 | 内置分类细胞词库 + 自定义词库导入 + 局域网同步下发 |
| **跨端同步** | 局域网同步服务端（带二维码）+ WebDAV Gzip/E2EE 自动合并 + 跨端 JSON 备份 v1 | 顶部快捷入口 + 扫码配对 + 局域网 / WebDAV Gzip/E2EE 自动回落合并 + 节点角色切换 |
| **局域网快传** | LocalSend v2.1 发现与收发 + 剪贴板图片服务 | LocalSend v2.1 发现与收发 + 发图到电脑 / 拉取电脑截图 |
| **主题与皮肤** | 莱茵金属双模 + V1/V2/V3 自定义皮肤（内置「烬火圣殿」「方块旷野」，支持异形候选窗、语音浮窗换肤与第三方 `.json`/`.zimeskin` 包） | 莱茵金属双色键盘主题 + 全系设置页莱茵金属化 + 原版多主题 |
| **多模态与 AI** | 长按快捷键语音、在线 ASR + AI 润色、Apple Speech 本地兜底、Vision 离线截屏 OCR、TextRewriteHUD | 在线 ASR + AI 润色、sherpa-onnx 本地离线语音、20 柱 LED 音谱条与即时中断 |

---

## 仓库结构

```
app/                  Android 主工程（Kotlin / Jetpack Compose + JNI）
  src/main/jni/       原生模块：librime 全家桶、boost、onnxruntime、手写、T9 等
  src/main/assets/    Rime 方案与词库（跨端唯一数据源）
platforms/macos/      macOS 原生客户端（Swift Package）
  Sources/ZIME/       输入法服务、候选窗、莱茵金属辅助窗、多模态 HUD、WebDAV/LAN 同步
  Sources/ZIMECore/   Rime 引擎封装、跨端备份、剪贴板同步服务、OCR
  Sources/CLibrime/   librime C API shim
  Sources/CZimeCore/  Rust 核心 FFI shim
  Sources/ZIMESmokeTest/  端到端冒烟测试
  scripts/            构建与安装脚本
platforms/control-center/  Flutter 跨端控制中心 ZIME Hub
shared/
  core/               Rust 共享核心（zime-core，含单测与 C FFI）
  rime/               桌面 Rime 配置基线、共享 Lua 与资产聚合脚本
plugins/              内置插件（含跨端剪贴板同步插件）
scripts/ tools/ docs/ 发版脚本、词库/模型工具、协议与设计文档、界面截图
```

---

## 构建与安装

### macOS

前置依赖：
- macOS 13+、Xcode 命令行工具（Swift 5.9+）
- Rust 工具链（`cargo`；首次构建前在 `shared/core/` 执行一次 `cargo fetch`，构建脚本以 `--offline` 方式编译）
- Flutter（用于构建内嵌的 ZIME Hub）
- `vendor/` 目录不入库，首次构建前手动准备：
  - `platforms/macos/vendor/librime/lib/`：`librime.1.dylib` 及 `rime-plugins/`（`librime-lua`、`librime-octagram`、`librime-predict`）
  - `platforms/macos/vendor/rime-ice/`：雾凇拼音方案与词库

```bash
cd platforms/macos
./scripts/build.sh release     # 编译 Rust 核心、Swift 与 ZIME Hub，打包 build/ZIME.app
./scripts/install.sh           # 安装到 ~/Library/Input Methods/ZIME.app
```

安装后在「系统设置 → 键盘 → 文字输入 → 输入法」中添加 **ZIME**。

### Android

```bash
# 克隆本项目（含子模块）
git clone --recursive https://github.com/chaliang1220/CyIME-Ziven.git

# 仅编译真机常用 arm64-v8a Debug 包并安装
./gradlew -I scripts/phone-release-abi.gradle :app:assembleDebug
adb install -r app/build/outputs/apk/debug/ZIME-*-debug-arm64-v8a.apk

# 完整调试包 / 发布包（需配置发布签名）/ 离线完整包
./gradlew assembleDebug
./gradlew -I scripts/phone-release-abi.gradle assembleRelease
./gradlew -I scripts/phone-release-abi.gradle assembleRelease -PbundleModels=true -PpythonExecutable=python3
```

需要 JDK 17+（CI 使用 JDK 17）、Android SDK 与 NDK `29.0.14206865`。正式发布须沿用项目发布签名，并确认 `apksigner` 校验 v1 + v2 签名均通过；详见 [贡献指南](CONTRIBUTING.md) 与 [打包与版本规则](docs/packaging.md)。

### Flutter 控制中心（ZIME Hub）

```bash
cd platforms/control-center
flutter pub get
flutter test                 # 单元测试与组件测试
flutter run -d macos         # 本地运行桌面控制中心；或 flutter build macos --release
```

控制中心默认读取 `~/Library/ZIME`；可通过 `ZIME_USER_DIR`、`ZIME_DOWNLOAD_DIR`、`ZIME_CORE_LIB`、`ZIME_SHARED_SUPPORT` 覆盖数据目录与核心库路径。

### Rust 共享核心

```bash
cd shared/core
cargo test --offline
# 或统一构建 macOS 宿主库、Android arm64 静态库并同步 C 头文件：
../../scripts/build-rust-core.sh
```

---

## 与上游同步

| 远端 | 地址 | 用途 |
| :--- | :--- | :--- |
| `origin` | [Cyletix/CyIME](https://github.com/Cyletix/CyIME) | 上游参考 |
| `ziven` | [chaliang1220/CyIME-Ziven](https://github.com/chaliang1220/CyIME-Ziven) | 本分支推送目标 |

```bash
git fetch origin
git merge origin/main
git push ziven main
```

---

## 文档

- [macOS 端说明](platforms/macos/README.md)
- [macOS 皮肤开发指南](platforms/macos/SKINS.md)
- [贡献指南](CONTRIBUTING.md)
- [安全策略](SECURITY.md)
- [界面截图说明](docs/Screenshot/README.md)
- [跨端备份格式 (Portable Backup v1)](docs/portable-backup.schema.json)
- [打包与版本规则](docs/packaging.md)
- [鸣谢与第三方许可](docs/CREDITS.md)
- [1.19.2 Android 更新说明](docs/1.19.2.md)
- [1.19.1 Android 更新说明](docs/1.19.1.md)
- [1.19.0 更新说明](docs/1.19.0.md)
- [1.18.3 更新说明](docs/1.18.3.md)

## 许可证

本项目遵循 [GNU GPLv3](LICENSE) 协议开源。基于 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)（GPL-3.0，自 2026-09-21 起独立于 [Xime](https://github.com/ximeiorg/Xime) 开发）修改并维护，原文件的版权声明均按协议保留；修改后的作品同样以 GPLv3 发布，不附加额外限制，完整条款以 [`LICENSE`](LICENSE) 原文为准。第三方引擎与词库（Rime / librime、雾凇拼音 rime-ice、OpenCC、sherpa-onnx 等）按各自许可证分发，详见 [鸣谢](docs/CREDITS.md) 与 `app/src/main/assets/NOTICE.txt`。注意公式手写模型训练数据 MathWriting 采用 CC BY-NC-SA 4.0，不得用于商业用途。
