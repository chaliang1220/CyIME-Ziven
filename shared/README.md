# CyIME Multi-Platform Shared Layer

本目录承载 CyIME 跨平台（Android / macOS / 未来 Windows & Linux）共享的资产、配置基线与核心逻辑：

- `shared/rime/`：桌面端共享 Rime 配置基线（`desktop.default.custom.yaml`）与资产聚合脚本（`sync_rime_assets.sh`），直接以仓库内 `app/src/main/assets/rime_chinese` 为单一数据源，避免多端重复维护。
- `shared/core/`：二期演进目录，用于逐步承接从 `app/` 抽离的无 Android 依赖核心算法（整句模型推理、26 键纠错、跨端配置合并等）。

各平台原生客户端位于仓库根下的 `platforms/` 目录（例如 `platforms/macos/`）。
