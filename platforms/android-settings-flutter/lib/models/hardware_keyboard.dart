Map<Object?, Object?> _asMap(Object? raw) =>
    raw is Map ? Map<Object?, Object?>.from(raw) : const {};

String _string(Object? raw, [String fallback = '']) =>
    raw is String ? raw : fallback;

bool _bool(Object? raw, [bool fallback = false]) =>
    raw is bool ? raw : fallback;

int _int(Object? raw, [int fallback = 0]) =>
    raw is num ? raw.toInt() : fallback;

List<String> _strings(Object? raw) => raw is List
    ? raw.whereType<Object?>().map((item) => item.toString()).toList()
    : const <String>[];

List<HardwareChoice> _choices(Object? raw) => raw is List
    ? raw.map(HardwareChoice.fromMap).toList()
    : const <HardwareChoice>[];

class HardwareChoice {
  const HardwareChoice({required this.key, required this.label});

  final String key;
  final String label;

  static HardwareChoice fromMap(Object? raw) {
    final map = _asMap(raw);
    return HardwareChoice(
      key: _string(map['key']),
      label: _string(map['label']),
    );
  }
}

class HardwarePassthroughApp {
  const HardwarePassthroughApp({
    required this.packageName,
    required this.label,
    required this.checked,
  });

  final String packageName;
  final String label;
  final bool checked;

  static HardwarePassthroughApp fromMap(Object? raw) {
    final map = _asMap(raw);
    return HardwarePassthroughApp(
      packageName: _string(map['packageName']),
      label: _string(map['label']),
      checked: _bool(map['checked']),
    );
  }
}

class HardwareKeyboardData {
  const HardwareKeyboardData({
    required this.ctrlSpace,
    required this.shiftTap,
    required this.toolShortcuts,
    required this.arrowKeys,
    required this.pageMinusEquals,
    required this.pageBrackets,
    required this.pageCommaPeriod,
    required this.candidateMode,
    required this.bottomBar,
    required this.associationInWindow,
    required this.avoidEditor,
    required this.showScreenKeyboard,
    required this.showToolbar,
    required this.fixedEdge,
    required this.dockAtEdge,
    required this.lockPosition,
    required this.toolbarExpanded,
    required this.toolbarPunctuation,
    required this.toolbarEmoji,
    required this.toolbarClipboard,
    required this.toolbarVoice,
    required this.toolbarHandwriting,
    required this.toolbarSettings,
    required this.toolbarSymbols,
    required this.toolbarSymbolsCollapsed,
    required this.mouseSideButtons,
    required this.gamepad,
    required this.gamePassthrough,
    required this.passthroughApps,
    required this.presetToolbarSymbols,
    required this.maxToolbarSymbols,
    required this.maxToolbarSymbolLength,
    required this.arrowKeyOptions,
    required this.candidateModeOptions,
    required this.fixedEdgeOptions,
  });

  final bool ctrlSpace;
  final bool shiftTap;
  final bool toolShortcuts;
  final String arrowKeys;
  final bool pageMinusEquals;
  final bool pageBrackets;
  final bool pageCommaPeriod;
  final String candidateMode;
  final bool bottomBar;
  final bool associationInWindow;
  final bool avoidEditor;
  final bool showScreenKeyboard;
  final bool showToolbar;
  final String? fixedEdge;
  final bool dockAtEdge;
  final bool lockPosition;
  final bool toolbarExpanded;
  final bool toolbarPunctuation;
  final bool toolbarEmoji;
  final bool toolbarClipboard;
  final bool toolbarVoice;
  final bool toolbarHandwriting;
  final bool toolbarSettings;
  final List<String> toolbarSymbols;
  final bool toolbarSymbolsCollapsed;
  final bool mouseSideButtons;
  final bool gamepad;
  final bool gamePassthrough;
  final List<HardwarePassthroughApp> passthroughApps;
  final List<String> presetToolbarSymbols;
  final int maxToolbarSymbols;
  final int maxToolbarSymbolLength;
  final List<HardwareChoice> arrowKeyOptions;
  final List<HardwareChoice> candidateModeOptions;
  final List<HardwareChoice> fixedEdgeOptions;

  String get fixedEdgeLabel {
    final edge = fixedEdge;
    if (edge == null) return '自由拖动';
    return fixedEdgeOptions
        .firstWhere(
          (option) => option.key == edge,
          orElse: () => HardwareChoice(key: edge, label: edge),
        )
        .label;
  }

  static HardwareKeyboardData fromMap(Object? raw) {
    final map = _asMap(raw);
    final apps = map['passthroughApps'];
    return HardwareKeyboardData(
      ctrlSpace: _bool(map['ctrlSpace'], true),
      shiftTap: _bool(map['shiftTap'], true),
      toolShortcuts: _bool(map['toolShortcuts'], true),
      arrowKeys: _string(map['arrowKeys'], 'composition'),
      pageMinusEquals: _bool(map['pageMinusEquals'], true),
      pageBrackets: _bool(map['pageBrackets'], true),
      pageCommaPeriod: _bool(map['pageCommaPeriod'], true),
      candidateMode: _string(map['candidateMode'], 'follow_cursor'),
      bottomBar: _bool(map['bottomBar']),
      associationInWindow: _bool(map['associationInWindow'], true),
      avoidEditor: _bool(map['avoidEditor'], true),
      showScreenKeyboard: _bool(map['showScreenKeyboard']),
      showToolbar: _bool(map['showToolbar'], true),
      fixedEdge: map['fixedEdge'] is String ? map['fixedEdge'] as String : null,
      dockAtEdge: _bool(map['dockAtEdge'], true),
      lockPosition: _bool(map['lockPosition']),
      toolbarExpanded: _bool(map['toolbarExpanded']),
      toolbarPunctuation: _bool(map['toolbarPunctuation'], true),
      toolbarEmoji: _bool(map['toolbarEmoji'], true),
      toolbarClipboard: _bool(map['toolbarClipboard'], true),
      toolbarVoice: _bool(map['toolbarVoice'], true),
      toolbarHandwriting: _bool(map['toolbarHandwriting'], true),
      toolbarSettings: _bool(map['toolbarSettings']),
      toolbarSymbols: _strings(map['toolbarSymbols']),
      toolbarSymbolsCollapsed: _bool(map['toolbarSymbolsCollapsed']),
      mouseSideButtons: _bool(map['mouseSideButtons']),
      gamepad: _bool(map['gamepad'], true),
      gamePassthrough: _bool(map['gamePassthrough']),
      passthroughApps: apps is List
          ? apps.map(HardwarePassthroughApp.fromMap).toList()
          : const <HardwarePassthroughApp>[],
      presetToolbarSymbols: _strings(map['presetToolbarSymbols']),
      maxToolbarSymbols: _int(map['maxToolbarSymbols'], 12),
      maxToolbarSymbolLength: _int(map['maxToolbarSymbolLength'], 8),
      arrowKeyOptions: _choices(map['arrowKeyOptions']),
      candidateModeOptions: _choices(map['candidateModeOptions']),
      fixedEdgeOptions: _choices(map['fixedEdgeOptions']),
    );
  }
}
