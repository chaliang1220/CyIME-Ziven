# zime_android_settings

ZIME Android 设置首页的 Flutter add-to-app 模块，由宿主 `:app` 通过 `FlutterSettingsActivity` 承载；输入法服务、键盘渲染、候选与 `InputConnection` 仍全部保留在原生端。

## 接入方式

- 宿主入口：`app/src/main/java/com/kingzcheung/xime/ui/settings/SettingsScreen.kt` 顶栏按钮打开 `FlutterSettingsActivity`。
- 桥接通道：`com.ziven.zime/settings`，见 `FlutterSettingsBridge.kt` 和 `lib/bridge/settings_host.dart`。
- 共享主题与控件：`platforms/hub_ui`（`zime_hub_ui`）。

## 开发命令

首次克隆或修改依赖后，先运行 `flutter pub get` 生成本地 `.android/` 工程文件，再执行 Gradle 构建：

```sh
flutter pub get
flutter analyze
flutter test
```
