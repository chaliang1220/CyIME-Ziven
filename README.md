<h1 align="center">CyIME-Ziven</h1>

<p align="center">
  简体中文 · <a href="README.en.md">English</a> · <a href="README.zh-TW.md">繁體中文</a>
</p>

个人维护的 [CyIME](https://github.com/Cyletix/CyIME) fork。在上游 Android Rime 输入法的基础上，新增 **macOS 原生客户端** 与 **跨端共享层**。

> **关于本仓库**：本仓库不是 CyIME 的官方发布渠道。Android 安装包的下载、签名校验与问题反馈请认准上游 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)。macOS 端目前只以源码形式提供，自行构建安装。

## 本 fork 新增了什么

| 模块 | 路径 | 说明 |
| --- | --- | --- |
| macOS 原生输入法 | [`platforms/macos/`](platforms/macos/README.md) | Swift + InputMethodKit + librime（含 lua / octagram / predict 插件） |
| 跨端共享核心 | [`shared/core/`](shared/core/) | Rust crate `cyime-core`：跨端备份 v1、自定义短语、剪贴板同步协议、常数时间鉴权 FFI |
| 桌面 Rime 资产基线 | [`shared/rime/`](shared/rime/) | 桌面端共享配置与资产聚合脚本，以 Android 端 Rime 资产为单一数据源 |

### macOS 端功能

- 原生输入法服务（`IMKServer` / `IMKInputController`），配置目录独立在 `~/Library/CyIME`，不干扰鼠须管（`~/Library/Rime`）、互不干扰
- 雾凇拼音 + 7 种双拼方案（小鹤、自然码、微软、智能 ABC、拼音加加、搜狗、紫光）
- 光标跟随悬浮候选窗：横排 / 竖排、毛玻璃 / 浅色 / 深色 / 跟随系统主题、鼠标点选与翻页
- 单按 Shift 切换中 / 英文（带状态浮标）、繁体输出（OpenCC）、中文标点、内联预编辑
- **跨端备份 v1**：与 Android CyIME 兼容的 JSON 备份，可分别合并偏好、外观、自定义短语与词库（格式见 [`docs/portable-backup.schema.json`](docs/portable-backup.schema.json)）
- **自定义短语**：偏好设置内增删，直接写入 `~/Library/CyIME/custom_phrase.txt`
- **局域网剪贴板同步**（`protocol/clipboard-v1`）：默认端口 `18740`，Basic 认证 + SHA-256 校验 + ETag，对接 Android 端内置同步插件
- **离线语音输入 / 实时字幕浮窗 / 截屏识字（OCR）**：基于 Apple Speech 与 Vision 框架，全部本地运行

### 跨端互通

| 协议 | 方向 | 说明 |
| --- | --- | --- |
| Portable Backup v1 | macOS ↔ Android | 备份 JSON 单向导出 / 合并导入；文件未加密 |
| `protocol/clipboard-v1` | macOS ⇄ Android | 局域网 HTTP 明文，仅限可信网络；配对码保存在本机偏好设置 |

## 平台状态

| 平台 | 状态 | 说明 |
| --- | --- | --- |
| Android | 继承自上游 | 功能与上游一致，见下方「Android 端」与上游说明 |
| macOS | 本 fork 新增 | 输入核心与跨端能力已可用；持续迭代中 |

## Android 端（继承自上游）

能力与上游 CyIME 一致，简要概览：

- **全离线**：词库、手写、语音识别、拍照识字、实时字幕均在手机本地运行
- **多方案**：全拼 26 键 / 九键 / 14 键，六种双拼及自建双拼，五笔、笔画、仓颉、注音，英 / 日 / 西 / 俄 / 法 / 德 / 意 / 越 / 马来等外语
- **多模态**：中文 / 英文 / 日语手写（含 LaTeX 公式）、离线语音（SenseVoice / Paraformer 等）、拍照识字
- **无障碍**：听障实时字幕，自动区分说话人，通话时可用，有人叫名字时振动
- **外观与输入**：固定 / 悬浮 / 分体键盘，多种字母排列与主题，实体键盘支持
- **扩展**：分类词库、插件市场（AI 翻译 / 帮写 / 智能回复等）、Lua 插件

安装包与完整功能说明见上游仓库 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)。

## 仓库结构

```
app/                  Android 主工程（Kotlin / Jetpack Compose + JNI）
  src/main/jni/       原生模块：librime 全家桶、boost、onnxruntime、手写、T9 等
  src/main/assets/    Rime 方案与词库（跨端唯一数据源）
platforms/macos/      macOS 原生客户端（Swift Package）
  Sources/CyIME/      输入法服务、候选窗、偏好设置、多模态 HUD
  Sources/CyIMECore/  Rime 引擎封装、跨端备份、剪贴板同步服务、OCR
  Sources/CLibrime/   librime C API shim
  Sources/CCyimeCore/ Rust 核心 FFI shim
  Sources/CyIMESmokeTest/  端到端冒烟测试
  scripts/            构建与安装脚本
shared/
  core/               Rust 共享核心（cyime-core，含单测）
  rime/               桌面 Rime 配置基线与资产聚合脚本
plugins/              插件（含 Android 剪贴板同步插件 cyime-windows-sync）
scripts/ tools/ docs/ 发版门禁、词库/模型工具、设计文档
```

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
./scripts/build.sh release     # 编译并打包 build/CyIME.app
./scripts/install.sh           # 安装到 ~/Library/Input Methods/CyIME.app
```

安装后在「系统设置 → 键盘 → 文字输入 → 输入法」中添加 CyIME。

端到端冒烟测试（Rime 引擎 / 跨端备份 / 剪贴板同步 / OCR）：

```bash
./shared/rime/sync_rime_assets.sh platforms/macos/vendor/rime-ice /tmp/cyime-shared
DYLD_LIBRARY_PATH=platforms/macos/vendor/librime/lib \
RIME_PLUGINS_DIR="$PWD/platforms/macos/vendor/librime/lib/rime-plugins" \
  platforms/macos/.build/out/Products/Release/CyIMESmokeTest /tmp/cyime-shared <全新临时用户目录>
```

### Android

```bash
# 克隆本项目（含子模块）
git clone --recursive https://github.com/chaliang1220/CyIME-Ziven.git

# 已克隆过则初始化子模块
git submodule update --init --recursive

# 调试包 / 发布包 / 离线包
./gradlew assembleDebug
./gradlew assembleRelease
./gradlew assembleOffline
```

需要 JDK 17 和 NDK `29.0.14206865`。日常出包用 `packager.cmd`，版本规则见 [打包与版本规则](docs/packaging.md)，构建细节与上游一致。技术栈：Kotlin · Jetpack Compose · Material 3 · librime（JNI / C++）· ONNX Runtime · sherpa-onnx · OpenCV。

## 与上游同步

本仓库远端约定：

| 远端 | 地址 | 用途 |
| --- | --- | --- |
| `origin` | [Cyletix/CyIME](https://github.com/Cyletix/CyIME) | 上游，只读参考 |
| `ziven` | [chaliang1220/CyIME-Ziven](https://github.com/chaliang1220/CyIME-Ziven) | 本 fork，推送目标 |

```bash
git fetch origin
git merge origin/main      # 合入上游更新
git push ziven main
```

`app/src/main/jni/` 下的子模块（librime、librime-lua 等）如有本地改动，属于子模块各自仓库，随 Android 端单独维护。

## 文档

- [macOS 端说明](platforms/macos/README.md)
- [使用说明](docs/usage.md)（Android 端，源自上游）
- [跨端备份格式](docs/portable-backup.schema.json)
- [打包与版本规则](docs/packaging.md)
- [鸣谢与第三方许可](docs/CREDITS.md)

## 许可证

[GPLv3](LICENSE)。本 fork 基于 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)（GPL-3.0，自 2026-09-21 起基于 [Xime](https://github.com/ximeiorg/Xime) 独立开发），源文件中原有的版权声明照常保留。第三方组件、数据和模型按各自的许可证分发，见 [鸣谢](docs/CREDITS.md) 与 `app/src/main/assets/NOTICE.txt`。注意公式手写模型的训练数据 MathWriting 为 CC BY-NC-SA 4.0，不能用于商业用途。
