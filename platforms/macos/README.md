# ZIME for macOS

ZIME 的 macOS 原生客户端（Swift + InputMethodKit + `librime`），直接复用仓库内 `shared/rime/` 与 `app/src/main/assets/rime_chinese/` 的 Rime 方案、OpenCC 与 Lua 资产。

## 已实现功能

- [macOS 皮肤与第三方开发指南](SKINS.md) · HUB 和候选窗共用 JSON 皮肤，内置「烬火圣殿」与「方块旷野」。

### 第一阶段（MVP 核心输入法）
- 原生 macOS 输入法服务（`IMKServer` / `IMKInputController`），独立配置目录 `~/Library/ZIME`（不干扰鼠须管 `~/Library/Rime`）
- 接入 `librime`（含 `librime-lua`、`librime-octagram`、`librime-predict` 插件）+ 雾凇拼音 + 7 种双拼 + ZIME 共享资产
- 光标跟随悬浮候选窗（支持横排/竖排、毛玻璃/浅色/深色/跟随系统主题、鼠标点击选词与翻页）
- 单按 Shift 切换中/英文（带轻量状态浮标）

### 第二阶段（ZIME 特色能力与跨端互通）
- **ZIME 跨端备份 v1（`docs/portable-backup.schema.json`）**：支持一键导入/导出与 Android ZIME 兼容的跨端 JSON 备份（合并主题/字号/繁简/标点/纠错偏好、自定义短语与词库）
- **自定义短语管理**：偏好设置内可视化增删短语，直接写入 `~/Library/ZIME/custom_phrase.txt`
- **局域网剪贴板同步（`protocol/clipboard-v1`）**：内置 HTTP 同步服务（默认端口 `18740`，Basic 认证 + SHA-256 + ETag），直接对接 Android ZIME 的内置同步插件 `zime-windows-sync`
- **输入增强与多标签偏好设置**：菜单栏与设置页即时切换繁体输出（OpenCC）、中文标点、预编辑位置、候选注释显示模式

## 构建与安装

### 前置依赖

- macOS 13+、Xcode 命令行工具（Swift 5.9+）
- Rust 工具链；首次构建前在仓库 `shared/core/` 下执行一次 `cargo fetch`（`build.sh` 以 `--offline` 方式编译）
- `vendor/` 不入库，需手动准备：
  - `vendor/librime/lib/`：`librime.1.dylib` 与 `rime-plugins/`（`librime-lua.dylib`、`librime-octagram.dylib`、`librime-predict.dylib`）
  - `vendor/rime-ice/`：雾凇拼音方案与词库

### 构建步骤

```bash
cd platforms/macos

# 1. 编译并打包 build/ZIME.app
./scripts/build.sh release

# 2. 安装到 ~/Library/Input Methods/ZIME.app
./scripts/install.sh
```
