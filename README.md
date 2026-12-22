<h1 align="center">ZIME</h1>

<p align="center">
  <strong>多端协同 · 莱茵金属工业风 · 离线优先 + AI 增强输入法</strong>
</p>

<p align="center">
  简体中文 · <a href="README.en.md">English</a> · <a href="README.zh-TW.md">繁體中文</a>
</p>

ZIME 是基于 [CyIME](https://github.com/Cyletix/CyIME) 深度二开维护的多端协同输入法项目，覆盖 **macOS 原生客户端** 与 **Android 定制端**，并通过 **Rust 共享核心 (`zime-core`)** 与 **N 端独立快照同步协议 v2** 打通词频记忆、短语、词库、输入统计、剪贴板与 AI 模型配置。

> **开源声明**：本仓库基于 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)（GNU GPL-3.0）独立演进维护，保留完整上游开源协议与致谢。

---

## 核心亮点

### 1. 多端协同与 N 端同步协议 v2（根服务器 / 跟随节点）
- **节点角色体系**：每台设备拥有持久化唯一节点 ID（`mac-<8hex>` / `android-<8hex>`），可自由指定 **「根服务器（主节点）」** 与 **「跟随节点」**（默认 macOS 为主节点、Android 为跟随节点）。
- **权威配置单向发布**：仅根服务器发布全局权威配置（`sync/hub_config.json`），包含在线语音大模型（ASR）、AI 润色配置与细胞词库开关，跟随节点自动采纳，避免多端互相覆盖。
- **N 端独立快照无冲突合并**：
  - **局域网同步（优先）**：macOS 启动轻量 HTTP 服务（默认端口 `18740`，Basic 鉴权 + SHA-256 + ETag），Android 扫码即可一键配对，支持双向剪贴板同步、`librime userdb` 词频记忆合并、细胞词库/短语同步。
  - **WebDAV 跨网络云同步（兜底）**：兼容坚果云 / Nextcloud / 群晖 / Alist。各端仅写入自己的独立快照 `sync/devices/<device_id>.json`，拉取时自动枚举并合并所有其他设备的数据，为未来接入 Windows / 多台设备做好架构预留。
  - **N 端输入统计（G-Counter）**：按设备 ID 分文件持久化（`typing_stats_peers/<device_id>.txt`），总览自动累加所有关联端字数与 24 小时输入分布，绝不重复计数。

### 2. 混合在线语音大模型 + AI 实时润色
- **在线优先 → 弱网秒切本地 → 先实时出字 → 再集中润色**：
  - 优先调用在线语音大模型（兼容 OpenAI / 阿里云百炼 `qwen3.5-omni-flash` / 硅基流动 / Groq），弱网或断网时自动无缝回退本地离线语音引擎（macOS Apple Speech / Android sherpa-onnx）。
  - 录音期间先实时展示转写草稿，松手后自动通过 LLM 去口水词、加标点并按风格润色（口语润色 / 职场正式 / 精简要点 / 轻松聊天）。
- **个人词库热词注入**：自动从本机 Rime `userdb` 提取高频养成词注入云端转写提示，显著提升专有名词与个人高频词识别准确率。
- **任意阶段即时中断**：macOS 支持 `Esc` / 悬浮条关闭按钮随时终止，Android 语音音谱条点击 `✕` 立即中断录音并取消在途网络请求。
- **macOS 长按快捷键（Push-to-Talk）**：支持在任意输入框长按指定修饰键（如右 `⌥ Option`）即刻说话，松开自动识别润色并上屏。

### 3. 莱茵金属（Rheinmetall）双模工业 UI
- **统一精密视觉语言**：亮色拉丝钛银（Brushed Titanium）与暗色阳极枪灰（Anodized Gunmetal）双模自适应，搭配精密钢蓝（`#1E40AF` / `#3B82F6`）高亮、硬朗倒角与极细金属轮廓线。
- **macOS 端**：高对比度单行候选条（带自造词/学习词微标点）、细长底置音频频谱悬浮条、重排后的偏好设置界面与「关于 ZIME」页。
- **Android 端**：独立「莱茵金属」双色键盘主题（不污染原版 iOS 渐变、黑白、柔和蓝等主题）、全系设置页莱茵金属化、20 柱 LED 语音工具栏音谱条、重制的快捷菜单 LED 指示卡片与工具栏排序面板。

---

## 平台能力一览

| 模块 / 能力 | macOS 端 | Android 端 |
| :--- | :--- | :--- |
| **输入核心与方案** | 原生 `IMKServer` + `librime`（雾凇拼音 + 7 种双拼），独立配置目录 `~/Library/ZIME` | Kotlin / Jetpack Compose + JNI `librime`（全拼 26 键 / 九键、双拼、五笔、仓颉等，已精简移除 14 键与拍照识字） |
| **细胞词库管理** | 内置分类细胞词库 + 自定义 `.dict.yaml` / `.txt` 导入 | 内置分类细胞词库 + 自定义词库导入 + 局域网同步下发 |
| **输入统计** | 实时字数、速度、首选率、24h 分布（支持合并 / 仅 Mac / 仅手机视角） | 实时打字统计 + N 端合并展示 |
| **跨端同步** | 局域网同步服务端（带二维码）+ WebDAV 自动合并 + 跨端 JSON 备份 v1 | 顶部快捷入口 + 扫码配对 + 局域网 / WebDAV 自动回落合并 + 节点角色切换 |
| **多模态与 AI** | 长按快捷键语音、在线 ASR + AI 润色、Apple Speech 本地兜底、Vision 离线截屏 OCR | 在线 ASR + AI 润色、sherpa-onnx 本地离线语音、20 柱 LED 音谱条与即时中断 |

---

## 仓库结构

```
app/                  Android 主工程（Kotlin / Jetpack Compose + JNI）
  src/main/jni/       原生模块：librime 全家桶、boost、onnxruntime、手写、T9 等
  src/main/assets/    Rime 方案与词库（跨端唯一数据源）
platforms/macos/      macOS 原生客户端（Swift Package）
  Sources/ZIME/       输入法服务、候选窗、莱茵金属偏好设置、多模态 HUD、WebDAV/LAN 同步
  Sources/ZIMECore/   Rime 引擎封装、跨端备份、剪贴板同步服务、OCR
  Sources/CLibrime/   librime C API shim
  Sources/CZimeCore/  Rust 核心 FFI shim
  Sources/ZIMESmokeTest/  端到端冒烟测试
  scripts/            构建与安装脚本
shared/
  core/               Rust 共享核心（zime-core，含单测）
  rime/               桌面 Rime 配置基线与资产聚合脚本
plugins/              内置插件（含跨端剪贴板同步插件）
scripts/ tools/ docs/ 发版脚本、词库/模型工具、协议与设计文档
```

---

## 构建与安装

### macOS

前置依赖：
- macOS 13+、Xcode 命令行工具（Swift 5.9+）
- Rust 工具链（`cargo`；首次构建前在 `shared/core/` 执行一次 `cargo fetch`，构建脚本以 `--offline` 方式编译）
- `vendor/` 目录不入库，首次构建前手动准备：
  - `platforms/macos/vendor/librime/lib/`：`librime.1.dylib` 及 `rime-plugins/`（`librime-lua`、`librime-octagram`、`librime-predict`）
  - `platforms/macos/vendor/rime-ice/`：雾凇拼音方案与词库

```bash
cd platforms/macos
./scripts/build.sh release     # 编译并打包 build/ZIME.app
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

# 完整调试包 / 发布包 / 离线包
./gradlew assembleDebug
./gradlew assembleRelease
./gradlew assembleOffline
```

需要 JDK 17 与 NDK `29.0.14206865`。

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
- [跨端备份格式 (Portable Backup v1)](docs/portable-backup.schema.json)
- [打包与版本规则](docs/packaging.md)
- [鸣谢与第三方许可](docs/CREDITS.md)

## 许可证

本项目遵循 [GNU GPLv3](LICENSE) 协议开源。基于 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)（GPL-3.0，源自 [Xime](https://github.com/ximeiorg/Xime)）开发，原文件版权声明均按协议保留。第三方引擎与词库（Rime / librime、雾凇拼音 rime-ice、OpenCC、sherpa-onnx 等）按各自许可证分发，详见 [鸣谢](docs/CREDITS.md) 与 `app/src/main/assets/NOTICE.txt`。
