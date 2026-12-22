import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zime_android_settings/bridge/settings_host.dart';
import 'package:zime_android_settings/models/settings_overview.dart';
import 'package:zime_android_settings/settings_app.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

class _FakeSettingsHost implements SettingsHost {
  _FakeSettingsHost(this.overview);

  SettingsOverview overview;
  final List<bool> sttWrites = [];
  final List<String> appLanguageWrites = [];
  final List<String> openedRoutes = [];
  final List<String> systemActions = [];
  ValueChanged<SettingsOverview>? listener;

  @override
  Future<SettingsOverview> getSettingsOverview() async => overview;

  @override
  Future<void> setSttEnabled(bool enabled) async {
    sttWrites.add(enabled);
    overview = overview.copyWith(sttEnabled: enabled);
    listener?.call(overview);
  }

  @override
  Future<void> setAppLanguage(String language) async {
    appLanguageWrites.add(language);
    overview = overview.copyWith(appLanguage: language);
    listener?.call(overview);
  }

  @override
  Future<void> openNativeRoute(String route) async {
    openedRoutes.add(route);
  }

  @override
  Future<void> openSystemAction(String action) async {
    systemActions.add(action);
  }

  @override
  void setOverviewListener(ValueChanged<SettingsOverview>? value) {
    listener = value;
  }
}

SettingsOverview _overview({
  bool imeEnabled = true,
  bool imeSelected = true,
  bool sttEnabled = true,
  bool appLanguageSupported = true,
}) {
  return SettingsOverview(
    imeEnabled: imeEnabled,
    imeSelected: imeSelected,
    keyboardConnected: false,
    themeName: '莱茵金属',
    sttEnabled: sttEnabled,
    typingStatsEnabled: true,
    darkMode: 'dark',
    syncBadge: '已连接',
    syncHost: '192.168.1.8:18740',
    appLanguageSupported: appLanguageSupported,
  );
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  void useTallPhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('renders native settings home with live status', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    expect(find.text('已启用 · 当前主题：莱茵金属'), findsOneWidget);
    expect(find.text('跨端互联'), findsOneWidget);
    expect(find.text('语言与方案'), findsOneWidget);
    expect(find.text('语音转文本'), findsOneWidget);
    expect(find.text('关于 ZIME'), findsOneWidget);
    expect(
      find.text('局域网同步 · 192.168.1.8:18740（剪贴板 / 词库 / 统计）'),
      findsOneWidget,
    );
  });

  testWidgets('speech switch writes back through host and updates UI', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview(sttEnabled: true));
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    final toggle = find.byType(RheinmetallSwitch);
    expect(toggle, findsOneWidget);
    expect(tester.widget<RheinmetallSwitch>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(host.sttWrites, [false]);
    expect(tester.widget<RheinmetallSwitch>(toggle).value, isFalse);
  });

  testWidgets('search filters entries and opens native routes', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview(imeEnabled: false));
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    expect(find.text('配置选择'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '词库');
    await tester.pump();

    expect(find.text('搜索结果'), findsOneWidget);
    expect(find.text('词库'), findsWidgets);
    expect(find.text('高级设置'), findsNothing);

    await tester.tap(find.text('词库').last);
    await tester.pump();
    expect(host.openedRoutes, ['dictionary']);
  });

  testWidgets('flattens advanced entries into primary sections', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '高级设置');
    await tester.pump();
    expect(find.text('没有找到匹配的设置项'), findsOneWidget);

    for (final item in const [
      ('手写', 'handwriting_settings'),
      ('扩展', 'market'),
      ('备份与恢复', 'backup'),
      ('性能与省电', 'performance'),
      ('物理键盘', 'hardware_keyboard'),
      ('智能联想', 'smart_prediction'),
    ]) {
      await tester.enterText(find.byType(TextField), item.$1);
      await tester.pump();
      await tester.tap(find.text(item.$1).last);
      await tester.pump();
    }

    expect(host.openedRoutes, [
      'handwriting_settings',
      'market',
      'backup',
      'performance',
      'hardware_keyboard',
      'smart_prediction',
    ]);
  });

  testWidgets('prompts system actions for IME setup rows', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(
      _overview(imeEnabled: false, imeSelected: false),
    );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('启用输入法'));
    await tester.pump();
    expect(host.systemActions, ['input_method_settings']);
  });

  testWidgets('picks interface language and writes through bridge', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '界面语言');
    await tester.pump();
    await tester.tap(find.text('界面语言 · Language').last);
    await tester.pumpAndSettle();
    expect(find.text('English'), findsOneWidget);
    expect(find.text('日本語'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(host.appLanguageWrites, ['ENGLISH']);
    expect(find.text('English'), findsWidgets);
  });

  testWidgets('old Android opens system locale settings', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview(appLanguageSupported: false));
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '界面语言');
    await tester.pump();
    await tester.tap(find.text('界面语言 · Language').last);
    await tester.pumpAndSettle();
    expect(host.systemActions, ['locale_settings']);
    expect(host.appLanguageWrites, isEmpty);
  });

  testWidgets('applies light/dark theme from overview', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
