import 'package:material_ui/material_ui.dart';

class SettingsOverview {
  const SettingsOverview({
    required this.imeEnabled,
    required this.imeSelected,
    required this.keyboardConnected,
    required this.themeName,
    required this.sttEnabled,
    required this.typingStatsEnabled,
    required this.darkMode,
    required this.syncBadge,
    this.syncHost,
    this.appLanguageSupported = false,
    this.appLanguage = 'SYSTEM',
  });

  final bool imeEnabled;
  final bool imeSelected;
  final bool keyboardConnected;
  final String themeName;
  final bool sttEnabled;
  final bool typingStatsEnabled;
  final String darkMode;
  final String syncBadge;
  final String? syncHost;
  final bool appLanguageSupported;
  final String appLanguage;

  bool get imeActive => imeEnabled && imeSelected;

  ThemeMode get themeMode => switch (darkMode) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  SettingsOverview copyWith({
    bool? imeEnabled,
    bool? imeSelected,
    bool? keyboardConnected,
    String? themeName,
    bool? sttEnabled,
    bool? typingStatsEnabled,
    String? darkMode,
    String? syncBadge,
    String? syncHost,
    bool? appLanguageSupported,
    String? appLanguage,
  }) {
    return SettingsOverview(
      imeEnabled: imeEnabled ?? this.imeEnabled,
      imeSelected: imeSelected ?? this.imeSelected,
      keyboardConnected: keyboardConnected ?? this.keyboardConnected,
      themeName: themeName ?? this.themeName,
      sttEnabled: sttEnabled ?? this.sttEnabled,
      typingStatsEnabled: typingStatsEnabled ?? this.typingStatsEnabled,
      darkMode: darkMode ?? this.darkMode,
      syncBadge: syncBadge ?? this.syncBadge,
      syncHost: syncHost ?? this.syncHost,
      appLanguageSupported:
          appLanguageSupported ?? this.appLanguageSupported,
      appLanguage: appLanguage ?? this.appLanguage,
    );
  }

  static SettingsOverview fromMap(Object? raw) {
    final map = Map<Object?, Object?>.from(raw as Map);
    String stringValue(String key, String fallback) {
      final value = map[key];
      return value is String ? value : fallback;
    }

    bool boolValue(String key, bool fallback) {
      final value = map[key];
      return value is bool ? value : fallback;
    }

    return SettingsOverview(
      imeEnabled: boolValue('imeEnabled', false),
      imeSelected: boolValue('imeSelected', false),
      keyboardConnected: boolValue('keyboardConnected', false),
      themeName: stringValue('themeName', ''),
      sttEnabled: boolValue('sttEnabled', true),
      typingStatsEnabled: boolValue('typingStatsEnabled', true),
      darkMode: stringValue('darkMode', 'system'),
      syncBadge: stringValue('syncBadge', '未连接'),
      syncHost: map['syncHost'] is String ? map['syncHost'] as String : null,
      appLanguageSupported: boolValue('appLanguageSupported', false),
      appLanguage: stringValue('appLanguage', 'SYSTEM'),
    );
  }
}
