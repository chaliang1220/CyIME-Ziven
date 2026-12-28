# ZIME 本地分发

Mac 构建原生输入法和内嵌 Hub，Windows x64 构建独立 Hub。两台机器可以分别执行构建，不需要 GitHub Actions、远程登录或 GitHub 令牌。首次准备依赖需要网络。打包命令不安装应用、不创建标签、不发布文件。

## 两台电脑分别构建

两端使用同一份源码，在仓库根目录执行 `git rev-parse HEAD` 和 `git status --short` 核对提交和本地改动。建议使用 CI 同版本的 Flutter 3.50.1、稳定版 Rust、Python 3.10 以上和 Git。运行 `flutter doctor -v` 检查对应平台的桌面工具链。

### Apple Silicon Mac

安装 Xcode 和命令行工具，使用原生 arm64 终端。

```sh
python3 scripts/build_desktop.py
```

脚本优先复用 `platforms/macos/vendor`。缺少雾凇拼音时拉取固定提交。缺少 librime 时，先匹配本机鼠须管的四个动态库，未匹配则下载指定的 Squirrel 1.1.2 安装包，校验 SHA256 后提取所需库，不运行安装程序。已有但不完整的依赖目录会报错，原文件保留。

输出 `build/distribution/<版本>/ZIME-<版本>-macos-arm64.zip`。当前使用本地临时签名，未做 Developer ID 签名或公证。

### Windows x64

安装 Visual Studio 的「使用 C++ 的桌面开发」工作负载和 Windows SDK，Rust 使用 x86_64 MSVC 工具链。在 PowerShell 执行以下命令。

```powershell
py -3 scripts/build_desktop.py
```

输出 `build/distribution/<版本>/ZIME-Hub-<版本>-windows-x64.zip`。这是未签名的便携版 Hub，解压整个目录后启动 `zime_control_center.exe`。保留同目录的 DLL 和 data 目录。包中不含 Windows 原生输入法。

## 汇总校验

两台电脑各自输出 ZIP 的 SHA256。把两个 ZIP 放入同一个版本目录，核对传输后的摘要。在任一电脑执行以下命令，Windows 可将 python3 替换为 py -3。

```sh
python3 scripts/distribution.py --assets build/distribution/1.20.1 --desktop-only
```

将示例版本替换为本次版本。脚本检查文件名、平台组合和非空文件，生成 `updates.json` 和 `SHA256SUMS`。在 Mac 上进入产物目录执行 `shasum -a 256 -c SHA256SUMS` 可复核。省略 `--desktop-only` 时还要求 Android arm64 轻量版和完整版，允许附带插件。清单目前仅用于分发校验，桌面客户端没有自动安装更新功能。

## 版本和云端备用流程

修改根目录 `release.json` 的统一版本和各自构建号，执行 `python3 scripts/distribution.py --sync`，同步 Android Gradle、macOS Info.plist 和 Hub pubspec。更新 `docs/<版本>.md` 和 `platforms/control-center/lib/widgets/mac_about.dart`，运行 `python3 scripts/distribution.py` 检查版本。正式版本使用新标签，保留既有标签与历史安装包。

- 本地构建直接运行上述命令，无需打标签。同版本再次成功构建会替换输出目录里的同名 ZIP。
- Actions 中手动运行 Build Windows Hub 或 Build macOS ZIME 可单独打包。手动运行 ZIME Multi-Platform Release 会构建三端和校验清单，仅上传工作流产物，仍需要仓库已有的 Android 签名配置。
- 推送新的正式版本标签会触发云端全量构建。仅在版本检查和全部任务成功后创建 GitHub Release 草稿，上传完成再公开。它不会自动读取本机产物。已存在的同名发布不会被覆盖。
