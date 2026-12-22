# 贡献指南

感谢你考虑为 ZIME 输入法贡献代码！请花一点时间阅读以下指南。

## 贡献流程

1. **先提 Issue，后提 PR**
   - 所有功能新增、修改或重构，**必须先创建一个 Issue**，详细说明你要做什么、为什么做以及实现思路
   - Bug 修复也建议先提 Issue 说明问题，避免重复工作
   - Issue 通过讨论达成共识后，再开始编码

2. **最小修改原则**
   - PR 应只包含实现该功能或修复该 Bug **所需的最小改动**
   - 不要在同一个 PR 中混合多个不相关的改动
   - 不要“顺便”重构无关代码或修改代码风格
   - 保留现有文件头与上游版权声明；不要修改 [`LICENSE`](LICENSE) 中的 GPLv3 条款原文（许可证正文必须逐字保留）

3. **提交与发布签名**
   - Git 提交使用已配置的作者身份，GPG 签名可选，不作为提交或合并的前置条件。
   - 正式 APK 必须沿用项目发布签名，并核对应用 ID（`com.ziven.zime`）、版本及覆盖升级兼容性；Git 签名与 APK 签名是两回事。
   - 不要提交密钥、密码、`app/keystore.properties`、keystore 文件、`vendor/`、构建产物、用户数据或本地 `keystore.properties`。

## 本地开发

仓库包含四个需要分别验证的部分：

| 部分 | 目录 | 技术栈 |
| :--- | :--- | :--- |
| Android 输入法 | `app/`、`plugins/` | Kotlin / Jetpack Compose / JNI / librime |
| Android Flutter 设置首页 | `platforms/android-settings-flutter/`、`platforms/hub_ui/` | Flutter / Dart add-to-app |
| macOS 输入法 | `platforms/macos/` | Swift 5.9 / InputMethodKit / librime |
| 跨端控制中心 ZIME Hub | `platforms/control-center/` | Flutter / Dart（桌面与 Android 工程） |
| 共享核心与资产 | `shared/core/`、`shared/rime/` | Rust / C FFI / 共享 Lua |

### Android

需要 JDK 17+（CI 使用 JDK 17）、Android SDK、NDK `29.0.14206865`、CMake 3.22.1，以及 Flutter 3.50+ / Dart 3.14+（设置首页由 Flutter add-to-app 模块承载）。首次构建前先同步 Flutter 模块生成 `.android/` 工程文件，再执行 Gradle；首次构建还会下载 ONNX Runtime、Boost 等原生依赖，网络受限时可配置 Gradle 代理。

```bash
# 首次克隆或更新 Flutter 依赖后
(cd platforms/android-settings-flutter && flutter pub get)
(cd platforms/android-settings-flutter && flutter test && flutter analyze)

# 真机常用 arm64-v8a Debug 包
./gradlew -I scripts/phone-release-abi.gradle :app:assembleDebug

# 单元测试与完整 Debug 构建
./gradlew test
./gradlew assembleDebug --quiet
```

发布包（需要先在 `app/keystore.properties` 配置发布签名，格式支持 `storeFile` 或 CI 使用的 `keyBase64`、`storePassword`、`keyAlias`、`keyPassword`）：

```bash
# 轻量版（不内置离线模型）
./gradlew -I scripts/phone-release-abi.gradle assembleRelease --no-daemon
mkdir -p app/build/outputs/apk/distribution
cp app/build/outputs/apk/release/ZIME-*-arm64-v8a.apk app/build/outputs/apk/distribution/

# 完整版（内置离线模型）；先复制轻量包，避免后一次构建清理 release 输出目录
./gradlew -I scripts/phone-release-abi.gradle assembleRelease \
  -PbundleModels=true -PpythonExecutable=python3 --no-daemon
cp app/build/outputs/apk/release/ZIME-*-full-arm64-v8a.apk app/build/outputs/apk/distribution/

# 插件包
bash scripts/build-plugins.sh

# 验证发布签名：v1（JAR）与 v2 都必须为 true（vivo 等机型强制要求 v1）
APKSIGNER=$(ls "$ANDROID_HOME"/build-tools/*/apksigner | tail -1)
for apk in app/build/outputs/apk/distribution/ZIME-*.apk; do
  "$APKSIGNER" verify --verbose --min-sdk-version 23 --print-certs "$apk"
done
```

`.github/workflows/release.yml` 会在推送 `v*.*.*` 标签时自动构建、校验并上传 Android APK 与插件包；网络较慢时也可以在本地完成上述构建与校验后手动上传到对应 GitHub Release（macOS zip 与 Release 正文目前需手动补充，正文放在 `docs/<version>.md`）。版本号需同步 Android（`app/build.gradle.kts` 的 `versionName` / `versionCode`）与 macOS（`platforms/macos/Resources/Info.plist`），规则见 [打包与版本规则](docs/packaging.md)。

### macOS

前置依赖：macOS 13+、Xcode 命令行工具（Swift 5.9+）、Rust 工具链、Flutter（用于内嵌 ZIME Hub），以及不入库的 `platforms/macos/vendor/`（`librime` 与 `rime-ice`，详见根 README）。

```bash
# 首次构建前
cd shared/core && cargo fetch

cd ../../platforms/macos
./scripts/build.sh release     # 编译 Rust 核心、Swift 与 ZIME Hub，打包 build/ZIME.app
./scripts/install.sh           # 安装到 ~/Library/Input Methods/ZIME.app

# 端到端冒烟测试（需要传入共享数据目录与临时用户数据目录）
swift run ZIMESmokeTest \
  "$HOME/Library/Input Methods/ZIME.app/Contents/Resources/SharedSupport" \
  /tmp/zime-smoke-user
```

本地预览 UI 时不要覆盖正在使用的输入法，可先运行 `build/ZIME.app` 或使用测试目标验证。

### Flutter 控制中心（ZIME Hub）

```bash
cd platforms/control-center
flutter pub get
flutter test
flutter analyze
flutter run -d macos          # 本地预览；或 flutter build macos --release
```

控制中心默认读取 `~/Library/ZIME`，可通过 `ZIME_USER_DIR`、`ZIME_DOWNLOAD_DIR`、`ZIME_CORE_LIB`、`ZIME_SHARED_SUPPORT` 指向测试数据与核心库。涉及 Rust FFI 的改动需先构建 `shared/core` 的宿主动态库。

### Rust 共享核心与共享 Rime 资产

```bash
cd shared/core
cargo fmt --check
cargo test --offline

# 同时检查 C 头文件同步、运行测试并构建 macOS 宿主库与 Android arm64 静态库
../../scripts/build-rust-core.sh
```

- 共享核心修改后需保持 `shared/core/include/zime_core.h` 与 `ffi.rs` 导出符号一致（`build-rust-core.sh` 会检查并同步到 macOS）。
- 输入增强 Lua 统一维护在 `shared/rime/lua/`，不要只在单个平台内修改；Rime 方案与词库以 `app/src/main/assets/rime/` 为跨端唯一数据源。

## 编码规范

- 遵循项目现有代码风格，只改与任务相关的代码
- Kotlin 代码遵循 [Kotlin 官方编码规范](https://kotlinlang.org/docs/coding-conventions.html)，Jetpack Compose 遵循 Compose 最佳实践
- Swift / Dart / Rust 沿用各自目录的现有格式与 lint 配置
- 当觉得有必要时，为改动添加单元测试或组件测试（`shared/core`、`platforms/control-center/test` 等）

## PR 提交检查清单

- [ ] 关联的 Issue 已创建并讨论通过
- [ ] 改动符合最小修改原则，未提交密钥、keystore、`vendor/` 或构建产物
- [ ] 提交身份正确
- [ ] 涉及 Android：`./gradlew assembleDebug --quiet` 与 `./gradlew test` 通过
- [ ] 涉及 macOS：`./scripts/build.sh release` 与 `ZIMESmokeTest` 通过
- [ ] 涉及 ZIME Hub：`flutter test` 通过（界面改动请附截图或说明预览方式）
- [ ] 涉及共享核心 / Lua：`cargo test --offline`（或 `scripts/build-rust-core.sh`）通过
- [ ] 若构建正式 APK：已用 `apksigner` 验证 v1 + v2 发布签名
- [ ] 已更新相关文档（如有需要）

## 提交信息格式

```
<类型>(<范围>): <描述>

[可选的详细说明]
```

类型参考：
- `feat` — 新功能
- `fix` — Bug 修复
- `refactor` — 重构
- `docs` — 文档
- `test` — 测试
- `chore` — 构建/工具链

---

再次感谢你的贡献！
