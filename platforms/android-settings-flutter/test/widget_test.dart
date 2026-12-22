import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zime_android_settings/bridge/settings_host.dart';
import 'package:zime_android_settings/models/gesture_settings.dart';
import 'package:zime_android_settings/models/hardware_keyboard.dart';
import 'package:zime_android_settings/models/key_effect.dart';
import 'package:zime_android_settings/models/settings_overview.dart';
import 'package:zime_android_settings/models/smart_prediction.dart';
import 'package:zime_android_settings/settings_app.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

class _FakeSettingsHost implements SettingsHost {
  _FakeSettingsHost(this.overview);

  SettingsOverview overview;
  final List<bool> sttWrites = [];
  final List<bool> typingStatsWrites = [];
  final List<String> appLanguageWrites = [];
  double? handwritingPauseWrite;
  final List<(String, bool)> handwritingToggleWrites = [];
  final List<String> formulaDelimiterWrites = [];
  final List<(String, bool)> layoutToggleWrites = [];
  final List<bool> numberPadOrderWrites = [];
  final List<String> layoutTools = [];
  final List<(String, String, bool)> keySlideWrites = [];
  final List<(String, String)> cornerModeWrites = [];
  final List<(String, bool)> gestureToggleWrites = [];
  final List<(String, double)> gestureNumberWrites = [];
  final List<(String, String)> gestureChoiceWrites = [];
  final List<(String, bool)> englishLongPressWrites = [];
  GestureSettingsData gestureData = _gestureData();
  final List<bool> smartEnabledWrites = [];
  final List<(String, bool)> smartToggleWrites = [];
  final List<bool> singleModeWrites = [];
  final List<String> learnedStyleWrites = [];
  final List<bool> importDataWrites = [];
  int exportDataCalls = 0;
  bool importPickResult = true;
  SmartPredictionData smartData = const SmartPredictionData(
    isEnabled: true,
    isLoading: false,
    isSaving: false,
    learningStatus: '',
    cacheSize: 12,
    observations: 34,
    phrasePairs: 5,
    profileSize: 0,
    spaceCommitAssociation: false,
    singleAssociationMode: false,
    incognito: false,
    unlearnRejectedCommit: false,
    lockWordOrder: false,
    learnedMarkStyle: 'DOT',
    directWordCompletion: true,
    englishNextWord: true,
  );
  ValueChanged<SmartPredictionData>? smartListener;
  final List<(String, bool)> hardwareToggleWrites = [];
  final List<String> hardwareArrowWrites = [];
  final List<String> hardwareCandidateWrites = [];
  final List<String?> hardwareEdgeWrites = [];
  final List<List<String>> hardwareSymbolWrites = [];
  final List<(String, bool)> hardwarePassthroughWrites = [];
  HardwareKeyboardData hardwareData = _hardwareData();
  final List<(String, bool)> keyEffectToggleWrites = [];
  final List<String> keyEffectFaceLightWrites = [];
  final List<(String, double)> keyEffectNumberWrites = [];
  final List<(String, String)> keyEffectChoiceWrites = [];
  final List<(String, int)> keyEffectVibrationWrites = [];
  final List<bool> keyEffectHapticPreviews = [];
  KeyEffectData keyEffectData = _keyEffectData();
  final List<String> openedRoutes = [];
  final List<String> systemActions = [];
  int meteredModelDownloads = 0;
  int appUpdateStarts = 0;
  int updatePagesOpened = 0;
  int appUpdateSkips = 0;
  int releaseNotesDismissals = 0;
  int releaseNotesMarkedSeen = 0;
  final List<bool> releaseNotesPromptWrites = [];
  int releasePageOpens = 0;
  final List<String> externalUrls = [];
  ReleaseNotesData releaseNotes = const ReleaseNotesData(
    currentVersion: '1.17.0',
    supported: true,
    promptEnabled: true,
    seenVersion: '1.16.0',
    releasesPage: 'https://example.com/releases',
    notes: [
      ReleaseNoteEntry(version: '1.17.0', markdown: '# ZIME 1.17.0\n\n- 修复问题'),
    ],
  );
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
  Future<void> setTypingStatsEnabled(bool enabled) async {
    typingStatsWrites.add(enabled);
    overview = overview.copyWith(typingStatsEnabled: enabled);
    listener?.call(overview);
  }

  @override
  Future<void> setAppLanguage(String language) async {
    appLanguageWrites.add(language);
    overview = overview.copyWith(appLanguage: language);
    listener?.call(overview);
  }

  @override
  Future<void> setHandwritingPauseSeconds(double seconds) async {
    handwritingPauseWrite = seconds;
    overview = overview.copyWith(
      handwriting: overview.handwriting.copyWith(pauseSeconds: seconds),
    );
    listener?.call(overview);
  }

  @override
  Future<void> setHandwritingToggle(String name, bool enabled) async {
    handwritingToggleWrites.add((name, enabled));
    final h = overview.handwriting;
    overview = overview.copyWith(
      handwriting: switch (name) {
        'recognizeWhileWriting' => h.copyWith(recognizeWhileWriting: enabled),
        'penAutoHandwriting' => h.copyWith(penAutoHandwriting: enabled),
        'stylusFieldHandwriting' => h.copyWith(
          stylusFieldHandwriting: enabled,
        ),
        'penKeyboardInk' => h.copyWith(penKeyboardInk: enabled),
        _ => h,
      },
    );
    listener?.call(overview);
  }

  @override
  Future<void> setFormulaDelimiter(String delimiter) async {
    formulaDelimiterWrites.add(delimiter);
    overview = overview.copyWith(
      handwriting: overview.handwriting.copyWith(formulaDelimiter: delimiter),
    );
    listener?.call(overview);
  }

  @override
  Future<void> setKeyboardLayoutToggle(String name, bool enabled) async {
    layoutToggleWrites.add((name, enabled));
    overview = overview.copyWith(
      keyboardLayout: overview.keyboardLayout.withToggle(name, enabled),
    );
    listener?.call(overview);
  }

  @override
  Future<void> setNumberPadTop789(bool enabled) async {
    numberPadOrderWrites.add(enabled);
    overview = overview.copyWith(
      keyboardLayout: overview.keyboardLayout.copyWith(
        numberPadTop789: enabled,
      ),
    );
    listener?.call(overview);
  }

  @override
  Future<void> openLayoutTool(String tool) async {
    layoutTools.add(tool);
  }

  @override
  Future<GestureSettingsData> getGestureSettings() async => gestureData;

  @override
  Future<GestureSettingsData> setKeySlide(
    String keyboard,
    String slide,
    bool enabled,
  ) async {
    keySlideWrites.add((keyboard, slide, enabled));
    return gestureData;
  }

  @override
  Future<GestureSettingsData> setGestureCornerMode(
    String keyboard,
    String mode,
  ) async {
    cornerModeWrites.add((keyboard, mode));
    return gestureData;
  }

  @override
  Future<GestureSettingsData> setGestureToggle(String name, bool enabled) async {
    gestureToggleWrites.add((name, enabled));
    return gestureData;
  }

  @override
  Future<GestureSettingsData> setGestureNumber(String name, double value) async {
    gestureNumberWrites.add((name, value));
    return gestureData;
  }

  @override
  Future<GestureSettingsData> setGestureChoice(String name, String value) async {
    gestureChoiceWrites.add((name, value));
    return gestureData;
  }

  @override
  Future<GestureSettingsData> setEnglishLongPressGroup(
    String group,
    bool checked,
  ) async {
    englishLongPressWrites.add((group, checked));
    return gestureData;
  }

  @override
  Future<SmartPredictionData> getSmartPredictionSettings() async => smartData;

  @override
  Future<SmartPredictionData> setSmartPredictionEnabled(bool enabled) async {
    smartEnabledWrites.add(enabled);
    smartData = smartData.copyWith(isEnabled: enabled);
    smartListener?.call(smartData);
    return smartData;
  }

  @override
  Future<SmartPredictionData> setSmartPredictionToggle(
    String name,
    bool enabled,
  ) async {
    smartToggleWrites.add((name, enabled));
    smartData = switch (name) {
      'spaceCommitAssociation' => smartData.copyWith(
        spaceCommitAssociation: enabled,
      ),
      'directWordCompletion' => smartData.copyWith(
        directWordCompletion: enabled,
      ),
      'englishNextWord' => smartData.copyWith(englishNextWord: enabled),
      'incognito' => smartData.copyWith(incognito: enabled),
      'unlearnRejectedCommit' => smartData.copyWith(
        unlearnRejectedCommit: enabled,
      ),
      'lockWordOrder' => smartData.copyWith(lockWordOrder: enabled),
      _ => smartData,
    };
    smartListener?.call(smartData);
    return smartData;
  }

  @override
  Future<SmartPredictionData> setAssociationSingleMode(bool single) async {
    singleModeWrites.add(single);
    smartData = smartData.copyWith(singleAssociationMode: single);
    return smartData;
  }

  @override
  Future<SmartPredictionData> setLearnedMarkStyle(String style) async {
    learnedStyleWrites.add(style);
    smartData = smartData.copyWith(learnedMarkStyle: style);
    return smartData;
  }

  @override
  Future<bool> pickLearningImportFile() async => importPickResult;

  @override
  Future<SmartPredictionData> importLearningData(bool merge) async {
    importDataWrites.add(merge);
    smartData = smartData.copyWith(learningStatus: merge ? '已新增导入' : '已导入并替换');
    return smartData;
  }

  @override
  Future<SmartPredictionData> exportLearningData() async {
    exportDataCalls++;
    smartData = smartData.copyWith(learningStatus: '已导出学习文件');
    return smartData;
  }

  @override
  void setSmartPredictionListener(ValueChanged<SmartPredictionData>? listener) {
    smartListener = listener;
  }

  @override
  Future<HardwareKeyboardData> getHardwareKeyboardSettings() async =>
      hardwareData;

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardToggle(
    String name,
    bool enabled,
  ) async {
    hardwareToggleWrites.add((name, enabled));
    hardwareData = _hardwareCopy(
      showScreenKeyboard: name == 'show_screen_keyboard'
          ? enabled
          : hardwareData.showScreenKeyboard,
      showToolbar: name == 'show_toolbar' ? enabled : hardwareData.showToolbar,
      bottomBar: name == 'bottom_bar' ? enabled : hardwareData.bottomBar,
    );
    return hardwareData;
  }

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardArrowKeys(String value) async {
    hardwareArrowWrites.add(value);
    hardwareData = _hardwareCopy(arrowKeys: value);
    return hardwareData;
  }

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardCandidateMode(
    String value,
  ) async {
    hardwareCandidateWrites.add(value);
    hardwareData = _hardwareCopy(candidateMode: value);
    return hardwareData;
  }

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardFixedEdge(
    String? value,
  ) async {
    hardwareEdgeWrites.add(value);
    hardwareData = _hardwareCopy(fixedEdge: value, clearEdge: value == null);
    return hardwareData;
  }

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardSymbols(
    List<String> symbols,
  ) async {
    hardwareSymbolWrites.add(symbols);
    hardwareData = _hardwareCopy(toolbarSymbols: symbols);
    return hardwareData;
  }

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardPassthrough(
    String packageName,
    bool enabled,
  ) async {
    hardwarePassthroughWrites.add((packageName, enabled));
    hardwareData = _hardwareCopy(
      passthroughApps: hardwareData.passthroughApps
          .map(
            (app) => app.packageName == packageName
                ? HardwarePassthroughApp(
                    packageName: app.packageName,
                    label: app.label,
                    checked: enabled,
                  )
                : app,
          )
          .toList(),
    );
    return hardwareData;
  }

  @override
  Future<KeyEffectData> getKeyEffectSettings() async => keyEffectData;

  @override
  Future<KeyEffectData> setKeyEffectToggle(String name, bool enabled) async {
    keyEffectToggleWrites.add((name, enabled));
    keyEffectData = _keyEffectCopy(
      soundEnabled: name == 'soundEnabled' ? enabled : null,
      soundCapturable: name == 'keySoundCapturable' ? enabled : null,
      hapticOnKeyUp: name == 'hapticOnKeyUp' ? enabled : null,
      keyAnimationEnabled: name == 'keyAnimationEnabled' ? enabled : null,
      gapLightEnabled: name == 'gapLightEnabled' ? enabled : null,
      candidateMotionEnabled: name == 'candidateMotionEnabled' ? enabled : null,
      gapTyping: name == 'gapTyping' ? enabled : null,
      gapDelete: name == 'gapDelete' ? enabled : null,
      gapCommit: name == 'gapCommit' ? enabled : null,
      gapSwitch: name == 'gapSwitch' ? enabled : null,
      gapHold: name == 'gapHold' ? enabled : null,
      gapSpace: name == 'gapSpace' ? enabled : null,
      gapVoice: name == 'gapVoice' ? enabled : null,
    );
    return keyEffectData;
  }

  @override
  Future<KeyEffectData> setKeyEffectFaceLight(String value) async {
    keyEffectFaceLightWrites.add(value);
    keyEffectData = _keyEffectCopy(faceLight: value);
    return keyEffectData;
  }

  @override
  Future<KeyEffectData> setKeyEffectNumber(String name, double value) async {
    keyEffectNumberWrites.add((name, value));
    keyEffectData = _keyEffectCopy(
      soundVolume: name == 'soundVolume' ? value.round() : null,
      gapSpeed: name == 'gapSpeed' ? value : null,
      gapReach: name == 'gapReach' ? value : null,
      gapWidth: name == 'gapWidth' ? value : null,
      gapBrightness: name == 'gapBrightness' ? value : null,
      gapTail: name == 'gapTail' ? value : null,
      gapLayers: name == 'gapLayers' ? value.round() : null,
    );
    return keyEffectData;
  }

  @override
  Future<KeyEffectData> setKeyEffectChoice(String name, String value) async {
    keyEffectChoiceWrites.add((name, value));
    keyEffectData = _keyEffectCopy(
      soundStyle: name == 'soundStyle' ? value : null,
      hapticMode: name == 'hapticMode' ? value : null,
      gapStyle: name == 'gapStyle' ? value : null,
    );
    return keyEffectData;
  }

  @override
  Future<KeyEffectData> setKeyEffectVibrationStrength(
    String target,
    int level,
  ) async {
    keyEffectVibrationWrites.add((target, level));
    keyEffectData = _keyEffectCopy(
      pressLevel: target == 'press' ? level : null,
      longPressLevel: target == 'longPress' ? level : null,
    );
    return keyEffectData;
  }

  @override
  Future<void> previewKeyEffectHaptic(bool longPress) async {
    keyEffectHapticPreviews.add(longPress);
  }

  @override
  Future<void> allowMeteredModelDownload() async {
    meteredModelDownloads++;
    overview = overview.copyWith(waitingModelBytes: 0);
    listener?.call(overview);
  }

  @override
  Future<void> startAppUpdate() async {
    appUpdateStarts++;
  }

  @override
  Future<void> openUpdatePage() async {
    updatePagesOpened++;
  }

  @override
  Future<void> skipAppUpdate() async {
    appUpdateSkips++;
  }

  @override
  Future<void> dismissReleaseNotesPrompt() async {
    releaseNotesDismissals++;
    overview = overview.copyWith(releaseNotesPrompt: false);
    listener?.call(overview);
  }

  @override
  Future<ReleaseNotesData> getReleaseNotes() async => releaseNotes;

  @override
  Future<void> setReleaseNotesPromptEnabled(bool enabled) async {
    releaseNotesPromptWrites.add(enabled);
    releaseNotes = releaseNotes.copyWith(promptEnabled: enabled);
  }

  @override
  Future<void> markReleaseNotesSeen() async {
    releaseNotesMarkedSeen++;
  }

  @override
  Future<void> openReleasePage() async {
    releasePageOpens++;
  }

  @override
  Future<void> openExternalUrl(String url) async {
    externalUrls.add(url);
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

  test('parses conditional notice payload from bridge map', () {
    final overview = SettingsOverview.fromMap({
      'imeEnabled': true,
      'imeSelected': true,
      'themeName': '莱茵金属',
      'sentenceModelNotice': '正在下载整句模型 5%。',
      'sentenceModelDownloading': true,
      'waitingModelBytes': 1024,
      'appVersion': '1.17.0',
      'releaseNotesPrompt': true,
      'updateNotice': {
        'version': '1.18.0',
        'subtitle': '新内容：修复问题',
        'action': 'notes',
        'metered': true,
        'hasAsset': true,
        'assetBytes': 2048,
        'pageUrl': 'https://example.com/releases',
        'notes': [
          {'version': '1.18.0', 'markdown': '- 修复问题'},
        ],
      },
    });

    expect(overview.sentenceModelNotice, '正在下载整句模型 5%。');
    expect(overview.sentenceModelDownloading, isTrue);
    expect(overview.waitingModelBytes, 1024);
    expect(overview.releaseNotesPrompt, isTrue);
    expect(overview.updateNotice?.version, '1.18.0');
    expect(overview.updateNotice?.metered, isTrue);
    expect(overview.updateNotice?.notes.single.markdown, '- 修复问题');
  });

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

    final toggle = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '语音转文本',
    );
    expect(toggle, findsOneWidget);
    expect(tester.widget<RheinmetallSwitch>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(host.sttWrites, [false]);
    expect(tester.widget<RheinmetallSwitch>(toggle).value, isFalse);
  });

  testWidgets('typing stats switch writes back and row opens stats page', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    final toggle = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '打字统计',
    );
    expect(toggle, findsOneWidget);
    expect(tester.widget<RheinmetallSwitch>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(host.typingStatsWrites, [false]);
    expect(tester.widget<RheinmetallSwitch>(toggle).value, isFalse);
    expect(host.openedRoutes, isEmpty);

    await tester.tap(find.text('打字统计'));
    await tester.pump();
    expect(host.openedRoutes, ['typing_stats']);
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
      ('扩展', 'market'),
      ('备份与恢复', 'backup'),
      ('性能与省电', 'performance'),
    ]) {
      await tester.enterText(find.byType(TextField), item.$1);
      await tester.pump();
      await tester.tap(find.text(item.$1).last);
      await tester.pump();
    }

    expect(host.openedRoutes, ['market', 'backup', 'performance']);
  });

  testWidgets('opens Flutter layout page and writes settings', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(
      _overview().copyWith(
        keyboardLayout: const KeyboardLayoutSettings(
          japaneseEnabled: true,
          splitKeyboard: false,
          zhuyinEnabled: true,
          numberRow: true,
        ),
      ),
    );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '键盘布局');
    await tester.pump();
    await tester.tap(find.text('键盘布局').last);
    await tester.pumpAndSettle();
    expect(find.text('ZIME // LAYOUT'), findsOneWidget);

    expect(find.text('拂动选字母、双字母键、假名提示'), findsOneWidget);
    await tester.tap(find.text('26 键'));
    await tester.pump();
    expect(host.openedRoutes, ['layout_input_qwerty']);

    final orientation = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '横竖屏分开记布局',
    );
    await tester.tap(orientation);
    await tester.pumpAndSettle();
    expect(host.layoutToggleWrites, [('orientationLayouts', true)]);

    expect(find.text('打开上面的「分体键盘」后可用'), findsOneWidget);
    final evenMerged = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '合并键均匀排布',
    );
    expect(tester.widget<RheinmetallSwitch>(evenMerged).onChanged, isNotNull);

    final split = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '分体键盘',
    );
    await tester.tap(split);
    await tester.pumpAndSettle();
    expect(host.layoutToggleWrites.last, ('splitKeyboard', true));
    expect(find.text('关闭「分体键盘」后可用'), findsOneWidget);

    final zhuyin = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '注音键盘对齐排列',
    );
    await tester.scrollUntilVisible(
      zhuyin,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(zhuyin);
    await tester.pumpAndSettle();
    expect(host.layoutToggleWrites.last, ('zhuyinAligned', true));

    await tester.tap(find.text('布局管理'));
    await tester.pump();
    expect(host.layoutTools, ['custom_layout']);

    await tester.scrollUntilVisible(
      find.text('底部留白校准'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('底部留白校准'));
    await tester.pump();
    expect(host.openedRoutes.last, 'layout_display?page=bottom_gap');

    await tester.scrollUntilVisible(
      find.text('数字位置'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('7 8 9 在上'));
    await tester.pumpAndSettle();
    expect(host.numberPadOrderWrites, [true]);

    await tester.scrollUntilVisible(
      find.text('左栏符号'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('左栏符号'));
    await tester.pump();
    expect(host.layoutTools.last, 'number_side_symbols');

    await tester.scrollUntilVisible(
      find.text('数字行'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('数字行'));
    await tester.pump();
    expect(host.layoutTools.last, 'number_row_symbols');
    expect(find.text('数字行和字母一样高'), findsOneWidget);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('设置'), findsOneWidget);
  });

  testWidgets('opens Flutter gestures page and writes settings', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '按键与手势');
    await tester.pump();
    await tester.tap(find.text('按键与手势').last);
    await tester.pumpAndSettle();
    expect(find.text('ZIME // GESTURES'), findsOneWidget);
    expect(find.text('中文 26 键'), findsWidgets);

    final cursor = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '滑动移动光标',
    );
    await tester.scrollUntilVisible(
      cursor,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(cursor);
    await tester.pumpAndSettle();
    expect(host.keySlideWrites, [('CHINESE_LETTERS', 'CURSOR', true)]);

    final swipeDelete = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '左右滑动删除',
    );
    await tester.scrollUntilVisible(
      swipeDelete,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(swipeDelete);
    await tester.pumpAndSettle();
    expect(host.gestureToggleWrites, [('swipeDistanceDelete', false)]);

    final bottomLift = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '底部留白滑动移动光标',
    );
    await tester.scrollUntilVisible(
      bottomLift,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(bottomLift);
    await tester.pumpAndSettle();
    expect(host.gestureToggleWrites.last, ('bottomLiftCursor', true));

    final keyTips = find.text('按键技巧');
    await tester.scrollUntilVisible(
      keyTips,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(keyTips);
    await tester.pump();
    expect(host.openedRoutes, ['layout_display?page=key_tips']);
  });

  testWidgets('opens Flutter smart prediction page and writes settings', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '智能联想');
    await tester.pump();
    await tester.tap(find.text('智能联想').last);
    await tester.pumpAndSettle();
    expect(find.text('ZIME // PREDICTION'), findsOneWidget);
    expect(find.text('本机学习：12 种组合 · 累计 34 次'), findsOneWidget);

    final spaceCommit = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '空格上屏联想候选',
    );
    await tester.scrollUntilVisible(
      spaceCommit,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(spaceCommit);
    await tester.pumpAndSettle();
    expect(host.smartToggleWrites, [('spaceCommitAssociation', true)]);

    final incognito = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '无痕模式',
    );
    await tester.scrollUntilVisible(
      incognito,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(incognito);
    await tester.pumpAndSettle();
    expect(host.smartToggleWrites.last, ('incognito', true));
    expect(find.text('无痕模式开着时不需要'), findsNWidgets(2));

    final dotStyle = find.text('点');
    await tester.scrollUntilVisible(
      dotStyle,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('笔'));
    await tester.pumpAndSettle();
    expect(host.learnedStyleWrites, ['PEN']);

    final exportButton = find.text('导出文件');
    await tester.scrollUntilVisible(
      exportButton,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(exportButton);
    await tester.pumpAndSettle();
    expect(host.exportDataCalls, 1);
    expect(find.text('已导出学习文件'), findsOneWidget);

    await tester.tap(find.text('导入学习文件'));
    await tester.pumpAndSettle();
    expect(find.text('导入学习文件或文字'), findsOneWidget);
    await tester.tap(find.text('替换'));
    await tester.pumpAndSettle();
    expect(host.importDataWrites, [false]);
    expect(find.text('已导入并替换'), findsOneWidget);
  });

  testWidgets('opens Flutter hardware keyboard page and writes settings', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '物理键盘');
    await tester.pump();
    await tester.tap(find.text('物理键盘').last);
    await tester.pumpAndSettle();
    expect(find.text('ZIME // HARDWARE KEYBOARD'), findsOneWidget);

    final ctrlSpace = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == 'Ctrl + 空格',
    );
    await tester.tap(ctrlSpace);
    await tester.pumpAndSettle();
    expect(host.hardwareToggleWrites, [('ctrl_space', false)]);

    final spelling = find.text('改拼音');
    await tester.scrollUntilVisible(
      spelling,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(spelling);
    await tester.pumpAndSettle();
    expect(host.hardwareArrowWrites, ['spelling']);

    final bottomMode = find.text('固定底部');
    await tester.scrollUntilVisible(
      bottomMode,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(bottomMode);
    await tester.pumpAndSettle();
    expect(host.hardwareCandidateWrites, ['bottom']);
    expect(find.text('底部候选'), findsOneWidget);

    final freeEdge = find.text('自由拖动');
    await tester.scrollUntilVisible(
      freeEdge,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('左侧'));
    await tester.pumpAndSettle();
    expect(host.hardwareEdgeWrites, ['left']);

    final addSymbol = find.text('添加');
    await tester.scrollUntilVisible(
      addSymbol,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.enterText(find.byType(TextField).last, '★');
    await tester.pump();
    await tester.tap(addSymbol);
    await tester.pumpAndSettle();
    expect(host.hardwareSymbolWrites, [
      ['、', '·', '★'],
    ]);

    final passthrough = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '示例应用',
    );
    await tester.scrollUntilVisible(
      passthrough,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(passthrough);
    await tester.pumpAndSettle();
    expect(host.hardwarePassthroughWrites, [('com.example.game', true)]);

    final screenKeyboard = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '显示屏幕键盘',
    );
    await tester.scrollUntilVisible(
      screenKeyboard,
      -300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(screenKeyboard);
    await tester.pumpAndSettle();
    expect(host.hardwareToggleWrites.last, ('show_screen_keyboard', true));
    expect(
      find.text('已开启显示屏幕键盘，不显示独立候选窗与悬浮工具栏'),
      findsWidgets,
    );
  });

  testWidgets('opens Flutter key effect page and writes settings', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '按键效果');
    await tester.pump();
    await tester.tap(find.text('按键效果').last);
    await tester.pumpAndSettle();
    expect(find.text('ZIME // KEY EFFECTS'), findsOneWidget);
    expect(find.text('音量大小'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);

    await tester.tap(find.text('经典音色'));
    await tester.pumpAndSettle();
    expect(host.keyEffectChoiceWrites, [('soundStyle', 'default')]);

    final volumeSlider = find.byType(Slider).first;
    tester.widget<Slider>(volumeSlider).onChangeEnd!(80);
    await tester.pumpAndSettle();
    expect(host.keyEffectNumberWrites, [('soundVolume', 80)]);

    final captureSwitch = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '录屏时包含按键音',
    );
    await tester.scrollUntilVisible(
      captureSwitch,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(captureSwitch);
    await tester.pumpAndSettle();
    expect(host.keyEffectToggleWrites, [('keySoundCapturable', true)]);

    final pressTitle = find.text('点按振动');
    await tester.scrollUntilVisible(
      pressTitle,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    _changeSlider(tester, '点按振动', 3);
    await tester.pumpAndSettle();
    expect(host.keyEffectVibrationWrites, [('press', 3)]);
    expect(find.text('中'), findsWidgets);

    await tester.tap(find.text('跟随系统'));
    await tester.pumpAndSettle();
    expect(host.keyEffectChoiceWrites.last, ('hapticMode', 'following_system'));
    expect(find.text('点按振动'), findsNothing);
    expect(find.text('按键抬起振动'), findsOneWidget);

    final glowOption = find.text('炫光');
    await tester.scrollUntilVisible(
      glowOption,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(glowOption);
    await tester.pumpAndSettle();
    expect(host.keyEffectFaceLightWrites, ['GLOW']);
    expect(find.text('性能开销：键面炫光'), findsOneWidget);

    final keyBounce = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '键帽回弹',
    );
    await tester.scrollUntilVisible(
      keyBounce,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(keyBounce);
    await tester.pumpAndSettle();
    expect(host.keyEffectToggleWrites.last, ('keyAnimationEnabled', false));

    final frameStyle = find.text('方框');
    await tester.scrollUntilVisible(
      frameStyle,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(frameStyle);
    await tester.pumpAndSettle();
    expect(host.keyEffectChoiceWrites.last, ('gapStyle', 'frame'));

    _changeSlider(tester, '速度', 1.5);
    await tester.pumpAndSettle();
    expect(host.keyEffectNumberWrites.last, ('gapSpeed', 1.5));
    expect(find.text('1.50 倍'), findsOneWidget);

    final deleteGap = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '删除',
    );
    await tester.scrollUntilVisible(
      deleteGap,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(deleteGap);
    await tester.pumpAndSettle();
    expect(host.keyEffectToggleWrites.last, ('gapDelete', false));

    final candidateMotion = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '候选出现动效',
    );
    await tester.scrollUntilVisible(
      candidateMotion,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(candidateMotion);
    await tester.pumpAndSettle();
    expect(host.keyEffectToggleWrites.last, ('candidateMotionEnabled', true));

    final preview = find.text('点按下方按键预览。');
    await tester.scrollUntilVisible(
      preview,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('设置'), findsOneWidget);
  });

  testWidgets('opens Flutter handwriting page and writes settings', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(
      _overview().copyWith(
        handwriting: const HandwritingSettings(
          pauseSeconds: 0.5,
          formulaDelimiter: 'DOLLAR',
          formulaReady: false,
          stylusFieldStatus: '（系统设置里「在文本框中书写」现在是关的，要在系统里打开）',
        ),
      ),
    );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '手写');
    await tester.pump();
    await tester.tap(find.text('手写').last);
    await tester.pumpAndSettle();

    expect(find.text('识别与用笔'), findsOneWidget);
    expect(find.text('手写停顿识别：0.5 秒'), findsOneWidget);
    expect(find.text('下载公式手写模型后可用，见「手写 › 已安装的手写模型」。'), findsOneWidget);
    expect(
      find.textContaining('系统设置里「在文本框中书写」现在是关的'),
      findsOneWidget,
    );

    final recognizeToggle = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '手写边写边识别',
    );
    expect(tester.widget<RheinmetallSwitch>(recognizeToggle).value, isFalse);
    await tester.tap(recognizeToggle);
    await tester.pumpAndSettle();
    expect(host.handwritingToggleWrites, [('recognizeWhileWriting', true)]);
    expect(tester.widget<RheinmetallSwitch>(recognizeToggle).value, isTrue);

    await tester.tap(find.text('不加'));
    await tester.pumpAndSettle();
    expect(host.formulaDelimiterWrites, ['NONE']);

    await tester.tap(find.text('已安装的手写模型'));
    await tester.pump();
    expect(host.openedRoutes, ['model_local']);

    await tester.tap(find.text('贡献手写样本'));
    await tester.pump();
    expect(host.openedRoutes, ['model_local', 'handwriting_contribute']);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('设置'), findsOneWidget);
  });

  testWidgets('handwriting page shows training entry for dev tools', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(
      _overview().copyWith(
        handwriting: const HandwritingSettings(devTools: true, formulaReady: true),
      ),
    );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '手写');
    await tester.pump();
    await tester.tap(find.text('手写').last);
    await tester.pumpAndSettle();

    expect(find.text('手写训练'), findsOneWidget);
    expect(find.text('贡献手写样本'), findsNothing);
    expect(find.text('下载公式手写模型后可用，见「手写 › 已安装的手写模型」。'), findsNothing);
    await tester.tap(find.text('手写训练'));
    await tester.pump();
    expect(host.openedRoutes, ['handwriting_training']);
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

  testWidgets('shows model notices and handles their actions', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(
      _overview().copyWith(
        sentenceModelNotice: '正在下载整句模型 12%（共 20 MB）。',
        sentenceModelDownloading: true,
        waitingModelBytes: 20 * 1024 * 1024,
      ),
    );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    expect(find.text('整句模型还没装好'), findsOneWidget);
    expect(find.text('下载中'), findsOneWidget);
    expect(find.text('等连上 Wi-Fi 再下载模型'), findsOneWidget);
    expect(find.text('等 Wi-Fi'), findsOneWidget);

    await tester.tap(find.text('整句模型还没装好'));
    await tester.pump();
    expect(host.openedRoutes, ['model_local']);

    await tester.tap(find.text('等连上 Wi-Fi 再下载模型'));
    await tester.pumpAndSettle();
    expect(host.meteredModelDownloads, 1);
    expect(find.text('等连上 Wi-Fi 再下载模型'), findsNothing);
  });

  testWidgets('update notice opens notes dialog and drives update actions', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final notice = AppUpdateNotice(
      version: '1.17.0',
      subtitle: '新内容：修复若干问题',
      action: 'notes',
      metered: false,
      hasAsset: true,
      assetBytes: 20 * 1024 * 1024,
      pageUrl: 'https://example.com/releases',
      notes: const [
        AppUpdateNote(
          version: '1.17.0',
          markdown: '# ZIME 1.17.0\n\n- 修复问题\n- **新增**功能',
        ),
      ],
    );
    final host = _FakeSettingsHost(
      _overview().copyWith(updateNotice: notice, appVersion: '1.16.13'),
    );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    expect(find.text('ZIME 1.17.0 可以更新'), findsOneWidget);
    await tester.tap(find.text('ZIME 1.17.0 可以更新'));
    await tester.pumpAndSettle();
    expect(find.text('跳过此版本'), findsOneWidget);
    expect(find.text('稍后'), findsOneWidget);
    expect(find.text('更新'), findsOneWidget);
    expect(find.text('安装包约 20 MB'), findsOneWidget);

    await tester.tap(find.text('更新'));
    await tester.pumpAndSettle();
    expect(host.appUpdateStarts, 1);

    await tester.tap(find.text('ZIME 1.17.0 可以更新'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('跳过此版本'));
    await tester.pumpAndSettle();
    expect(host.appUpdateSkips, 1);
  });

  testWidgets('update notice confirms metered download', (tester) async {
    useTallPhoneViewport(tester);
    final notice = AppUpdateNotice(
      version: '1.17.0',
      subtitle: '新内容：修复若干问题',
      action: 'notes',
      metered: true,
      hasAsset: true,
      assetBytes: 3 * 1024 * 1024,
      pageUrl: 'https://example.com/releases',
      notes: const [AppUpdateNote(version: '1.17.0', markdown: '- 修复问题')],
    );
    final host = _FakeSettingsHost(_overview().copyWith(updateNotice: notice));
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ZIME 1.17.0 可以更新'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('更新'));
    await tester.pumpAndSettle();

    expect(find.text('用移动数据下载？'), findsOneWidget);
    expect(find.text('等 Wi-Fi'), findsOneWidget);
    expect(host.appUpdateStarts, 0);

    await tester.tap(find.text('下载'));
    await tester.pumpAndSettle();
    expect(host.appUpdateStarts, 1);
  });

  testWidgets('release notes notice opens Flutter page and can be dismissed', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(
      _overview().copyWith(releaseNotesPrompt: true, appVersion: '1.17.0'),
    );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    expect(find.text('已更新到 ZIME 1.17.0'), findsOneWidget);
    await tester.tap(find.text('已更新到 ZIME 1.17.0'));
    await tester.pumpAndSettle();
    expect(find.text('更新内容'), findsOneWidget);
    expect(find.text('ZIME 1.17.0'), findsOneWidget);
    expect(
      find.textContaining('修复问题', findRichText: true),
      findsOneWidget,
    );
    expect(host.releaseNotesMarkedSeen, 1);
    expect(host.openedRoutes, isEmpty);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('设置'), findsOneWidget);

    await tester.tap(find.byTooltip('不再提示这一版'));
    await tester.pumpAndSettle();
    expect(host.releaseNotesDismissals, 1);
    expect(find.text('已更新到 ZIME 1.17.0'), findsNothing);
  });

  testWidgets('release notes page expands unseen notes and drives actions', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(
      _overview().copyWith(releaseNotesPrompt: true, appVersion: '1.17.0'),
    );
    host.releaseNotes = const ReleaseNotesData(
      currentVersion: '1.17.0',
      supported: true,
      promptEnabled: true,
      seenVersion: '1.16.0',
      releasesPage: 'https://example.com/releases',
      notes: [
        ReleaseNoteEntry(
          version: '1.18.0',
          markdown: '# ZIME 1.18.0\n\n- 新版本内容\n- 新版本细节',
        ),
        ReleaseNoteEntry(
          version: '1.17.0',
          markdown:
              '# ZIME 1.17.0\n\n- 修复问题\n- [发布说明](https://example.com/notes)',
        ),
        ReleaseNoteEntry(
          version: '1.16.0',
          markdown: '# ZIME 1.16.0\n\n- 旧版本内容\n- 旧版本细节',
        ),
      ],
    );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('已更新到 ZIME 1.17.0'));
    await tester.pumpAndSettle();

    expect(host.releaseNotesMarkedSeen, 1);
    expect(find.text('比当前版本新'), findsOneWidget);
    expect(find.text('当前版本'), findsOneWidget);
    expect(find.text('新版本细节'), findsNothing);
    expect(
      find.textContaining('修复问题', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('旧版本细节'), findsNothing);
    expect(find.textContaining('旧版本内容'), findsOneWidget);

    final promptToggle = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '更新后提示更新内容',
    );
    expect(tester.widget<RheinmetallSwitch>(promptToggle).value, isTrue);
    await tester.tap(promptToggle);
    await tester.pumpAndSettle();
    expect(host.releaseNotesPromptWrites, [false]);
    expect(tester.widget<RheinmetallSwitch>(promptToggle).value, isFalse);

    await tester.tap(find.text('新版本内容'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('新版本细节', findRichText: true),
      findsOneWidget,
    );

    await tester.tap(find.text('旧版本内容'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('旧版本细节', findRichText: true),
      findsOneWidget,
    );

    await tester.tapOnText(find.textRange.ofSubstring('发布说明'));
    await tester.pump();
    expect(host.externalUrls, ['https://example.com/notes']);

    await tester.tap(find.text('发布页'));
    await tester.pump();
    expect(host.releasePageOpens, 1);
  });
}

GestureSettingsData _gestureData() {
  const plan = GesturePlan(
    tap: 'A',
    up: '1',
    down: '@',
    longPress: 'A',
    left: '无',
    right: '无',
  );
  const keyboard = GestureKeyboard(
    name: 'CHINESE_LETTERS',
    title: '中文 26 键',
    sampleLabel: 'A',
    sampleUpper: '1',
    sampleLower: '@',
    slides: [
      GestureSlide(
        name: 'CORNER',
        title: '输入角标',
        subtitle: '关掉后键上不画角标，滑动、长按都不出角标',
        enabled: true,
      ),
      GestureSlide(
        name: 'CURSOR',
        title: '滑动移动光标',
        subtitle: '在键盘上左右横扫移动光标',
        enabled: false,
      ),
    ],
    corner: GestureCorner(
      cornerOn: true,
      stored: 'SWIPE',
      effective: 'SWIPE',
      occupierLabel: null,
      modes: [
        GestureCornerMode(
          name: 'SWIPE',
          label: '滑动输入',
          temporary: false,
          badge: null,
          plan: plan,
        ),
        GestureCornerMode(
          name: 'LONG_ONLY',
          label: '仅长按',
          temporary: false,
          badge: null,
          plan: plan,
        ),
      ],
    ),
    tryKey: GestureTryKey(label: 'A', plan: plan, side: '无'),
  );
  return const GestureSettingsData(
    keyboards: [keyboard],
    shared: SharedGesture(
      reverseSymbolSwipe: false,
      symbolLongPressSeconds: 0.4,
      symbolLongPressLabel: '0.4',
      symbolSwipeDp: 40,
      fourteenLetterSwipeDp: 32,
    ),
    englishLongPress: EnglishLongPressData(
      groups: [
        EnglishLongPressGroup(
          name: 'DIGITS',
          title: '数字',
          sample: 'a → 1',
          checked: true,
        ),
      ],
      previewA: '长按 A：A a',
      previewQ: '长按 Q：Q q',
    ),
    delete: DeleteGesture(
      swipeDistanceDelete: true,
      deleteRepeatSpeedIndex: 2,
      deleteRepeatSpeedLabels: ['慢', '较慢', '标准', '较快', '快'],
      reverseDeleteSwipe: false,
      clearSwipePercent: 100,
      clearAllWhileComposing: true,
      clearBeforeCursorOnly: false,
      deleteSkipsAssociation: false,
      deleteRecovery: true,
      predictionOn: true,
    ),
    cursor: CursorGesture(
      spaceHold: 'CURSOR',
      spaceHoldOptions: [
        CursorSpaceHoldOption(name: 'CURSOR', label: '移动光标', hint: '按住左右拖'),
        CursorSpaceHoldOption(name: 'REPEAT', label: '连续空格', hint: '按住一直出空格'),
        CursorSpaceHoldOption(name: 'VOICE_TOGGLE', label: '语音开关', hint: '按住说，松手上屏'),
      ],
      sttEnabled: true,
      voiceSwipeCancel: false,
      keyboardSwipeOn: false,
      bottomLiftCursor: false,
      showStepHaptics: true,
      cursorStepHaptic: true,
      showStepSound: false,
      cursorStepSound: true,
      showCursorDistance: true,
      cursorHoldSeconds: 0.3,
      spaceHoldActionText: '移动光标',
      cursorSwipeLines: 1,
      cursorStepDp: 12,
      cursorStepMm: 2,
      languageKeyImePicker: false,
      languageMenuHoldSeconds: 0.35,
      symbolKeyHoldSeconds: 0.5,
    ),
    edge: EdgeGesture(
      edgeGestureExclusion: false,
      supported: true,
      subtitle: '打开后在键盘两边不能侧滑返回',
    ),
  );
}

void _changeSlider(WidgetTester tester, String title, double value) {
  final row = find.ancestor(
    of: find.text(title),
    matching: find.byType(Column),
  );
  final slider = find.descendant(
    of: row.first,
    matching: find.byType(Slider),
  );
  tester.widget<Slider>(slider).onChangeEnd!(value);
}

KeyEffectData _keyEffectData() => const KeyEffectData(
  soundEnabled: true,
  soundStyle: 'mahjong',
  soundVolume: 50,
  soundCapturable: false,
  hapticMode: 'enabled',
  hapticOnKeyUp: false,
  pressLevel: 0,
  longPressLevel: 0,
  vibrationLabels: ['默认', '很轻', '轻', '中', '强', '很强'],
  faceLight: 'HIGHLIGHT',
  keyAnimationEnabled: true,
  candidateMotionEnabled: false,
  gapLightEnabled: true,
  gapStyle: 'trace',
  gapSpeed: 1,
  gapReach: 2,
  gapWidth: 2,
  gapBrightness: 0.9,
  gapTail: 0.6,
  gapLayers: 2,
  gapTyping: true,
  gapDelete: true,
  gapCommit: true,
  gapSwitch: true,
  gapHold: true,
  gapSpace: true,
  gapVoice: true,
  gapStyleOptions: [
    KeyGapStyleOption(id: 'trace', title: '线路'),
    KeyGapStyleOption(id: 'frame', title: '方框'),
    KeyGapStyleOption(id: 'diamond', title: '菱形'),
  ],
  perfKeyGlow: '性能开销：键面炫光',
  perfKeyAnimation: null,
  perfKeyGapLight: null,
  perfGapTyping: null,
  perfGapDelete: null,
  perfGapCommit: null,
  perfGapSwitch: null,
  perfGapHold: null,
  perfGapSpace: null,
  perfGapVoice: null,
);

KeyEffectData _keyEffectCopy({
  bool? soundEnabled,
  String? soundStyle,
  int? soundVolume,
  bool? soundCapturable,
  String? hapticMode,
  bool? hapticOnKeyUp,
  int? pressLevel,
  int? longPressLevel,
  String? faceLight,
  bool? keyAnimationEnabled,
  bool? candidateMotionEnabled,
  bool? gapLightEnabled,
  String? gapStyle,
  double? gapSpeed,
  double? gapReach,
  double? gapWidth,
  double? gapBrightness,
  double? gapTail,
  int? gapLayers,
  bool? gapTyping,
  bool? gapDelete,
  bool? gapCommit,
  bool? gapSwitch,
  bool? gapHold,
  bool? gapSpace,
  bool? gapVoice,
}) {
  final base = _keyEffectData();
  return KeyEffectData(
    soundEnabled: soundEnabled ?? base.soundEnabled,
    soundStyle: soundStyle ?? base.soundStyle,
    soundVolume: soundVolume ?? base.soundVolume,
    soundCapturable: soundCapturable ?? base.soundCapturable,
    hapticMode: hapticMode ?? base.hapticMode,
    hapticOnKeyUp: hapticOnKeyUp ?? base.hapticOnKeyUp,
    pressLevel: pressLevel ?? base.pressLevel,
    longPressLevel: longPressLevel ?? base.longPressLevel,
    vibrationLabels: base.vibrationLabels,
    faceLight: faceLight ?? base.faceLight,
    keyAnimationEnabled: keyAnimationEnabled ?? base.keyAnimationEnabled,
    candidateMotionEnabled: candidateMotionEnabled ?? base.candidateMotionEnabled,
    gapLightEnabled: gapLightEnabled ?? base.gapLightEnabled,
    gapStyle: gapStyle ?? base.gapStyle,
    gapSpeed: gapSpeed ?? base.gapSpeed,
    gapReach: gapReach ?? base.gapReach,
    gapWidth: gapWidth ?? base.gapWidth,
    gapBrightness: gapBrightness ?? base.gapBrightness,
    gapTail: gapTail ?? base.gapTail,
    gapLayers: gapLayers ?? base.gapLayers,
    gapTyping: gapTyping ?? base.gapTyping,
    gapDelete: gapDelete ?? base.gapDelete,
    gapCommit: gapCommit ?? base.gapCommit,
    gapSwitch: gapSwitch ?? base.gapSwitch,
    gapHold: gapHold ?? base.gapHold,
    gapSpace: gapSpace ?? base.gapSpace,
    gapVoice: gapVoice ?? base.gapVoice,
    gapStyleOptions: base.gapStyleOptions,
    perfKeyGlow: base.perfKeyGlow,
    perfKeyAnimation: base.perfKeyAnimation,
    perfKeyGapLight: base.perfKeyGapLight,
    perfGapTyping: base.perfGapTyping,
    perfGapDelete: base.perfGapDelete,
    perfGapCommit: base.perfGapCommit,
    perfGapSwitch: base.perfGapSwitch,
    perfGapHold: base.perfGapHold,
    perfGapSpace: base.perfGapSpace,
    perfGapVoice: base.perfGapVoice,
  );
}

HardwareKeyboardData _hardwareData() => const HardwareKeyboardData(
  ctrlSpace: true,
  shiftTap: true,
  toolShortcuts: true,
  arrowKeys: 'composition',
  pageMinusEquals: true,
  pageBrackets: true,
  pageCommaPeriod: true,
  candidateMode: 'follow_cursor',
  bottomBar: false,
  associationInWindow: true,
  avoidEditor: true,
  showScreenKeyboard: false,
  showToolbar: true,
  fixedEdge: null,
  dockAtEdge: true,
  lockPosition: false,
  toolbarExpanded: false,
  toolbarPunctuation: true,
  toolbarEmoji: true,
  toolbarClipboard: true,
  toolbarVoice: true,
  toolbarHandwriting: true,
  toolbarSettings: false,
  toolbarSymbols: ['、', '·'],
  toolbarSymbolsCollapsed: false,
  mouseSideButtons: false,
  gamepad: true,
  gamePassthrough: false,
  passthroughApps: [
    HardwarePassthroughApp(
      packageName: 'com.example.game',
      label: '示例应用',
      checked: false,
    ),
  ],
  presetToolbarSymbols: ['、', '·', '「」', '『』'],
  maxToolbarSymbols: 12,
  maxToolbarSymbolLength: 8,
  arrowKeyOptions: [
    HardwareChoice(key: 'composition', label: '换候选'),
    HardwareChoice(key: 'spelling', label: '改拼音'),
    HardwareChoice(key: 'editor', label: '移动光标'),
  ],
  candidateModeOptions: [
    HardwareChoice(key: 'follow_cursor', label: '跟随光标'),
    HardwareChoice(key: 'bottom', label: '固定底部'),
    HardwareChoice(key: 'free', label: '自由浮窗'),
    HardwareChoice(key: 'top', label: '固定顶部'),
  ],
  fixedEdgeOptions: [
    HardwareChoice(key: 'top', label: '顶部'),
    HardwareChoice(key: 'bottom', label: '底部'),
    HardwareChoice(key: 'left', label: '左侧'),
    HardwareChoice(key: 'right', label: '右侧'),
  ],
);

HardwareKeyboardData _hardwareCopy({
  String? arrowKeys,
  String? candidateMode,
  String? fixedEdge,
  bool clearEdge = false,
  bool? bottomBar,
  bool? showScreenKeyboard,
  bool? showToolbar,
  List<String>? toolbarSymbols,
  List<HardwarePassthroughApp>? passthroughApps,
}) {
  final base = _hardwareData();
  return HardwareKeyboardData(
    ctrlSpace: base.ctrlSpace,
    shiftTap: base.shiftTap,
    toolShortcuts: base.toolShortcuts,
    arrowKeys: arrowKeys ?? base.arrowKeys,
    pageMinusEquals: base.pageMinusEquals,
    pageBrackets: base.pageBrackets,
    pageCommaPeriod: base.pageCommaPeriod,
    candidateMode: candidateMode ?? base.candidateMode,
    bottomBar: bottomBar ?? base.bottomBar,
    associationInWindow: base.associationInWindow,
    avoidEditor: base.avoidEditor,
    showScreenKeyboard: showScreenKeyboard ?? base.showScreenKeyboard,
    showToolbar: showToolbar ?? base.showToolbar,
    fixedEdge: clearEdge ? null : (fixedEdge ?? base.fixedEdge),
    dockAtEdge: base.dockAtEdge,
    lockPosition: base.lockPosition,
    toolbarExpanded: base.toolbarExpanded,
    toolbarPunctuation: base.toolbarPunctuation,
    toolbarEmoji: base.toolbarEmoji,
    toolbarClipboard: base.toolbarClipboard,
    toolbarVoice: base.toolbarVoice,
    toolbarHandwriting: base.toolbarHandwriting,
    toolbarSettings: base.toolbarSettings,
    toolbarSymbols: toolbarSymbols ?? base.toolbarSymbols,
    toolbarSymbolsCollapsed: base.toolbarSymbolsCollapsed,
    mouseSideButtons: base.mouseSideButtons,
    gamepad: base.gamepad,
    gamePassthrough: base.gamePassthrough,
    passthroughApps: passthroughApps ?? base.passthroughApps,
    presetToolbarSymbols: base.presetToolbarSymbols,
    maxToolbarSymbols: base.maxToolbarSymbols,
    maxToolbarSymbolLength: base.maxToolbarSymbolLength,
    arrowKeyOptions: base.arrowKeyOptions,
    candidateModeOptions: base.candidateModeOptions,
    fixedEdgeOptions: base.fixedEdgeOptions,
  );
}
