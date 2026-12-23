import 'package:material_ui/material_ui.dart';

class ThemePalette {
  const ThemePalette({
    required this.background,
    required this.key,
    required this.special,
    required this.enter,
    required this.accent,
    required this.keyText,
    required this.candidateBg,
    required this.candidateText,
    required this.selectedText,
    required this.divider,
  });

  final Color background;
  final Color key;
  final Color special;
  final Color enter;
  final Color accent;
  final Color keyText;
  final Color candidateBg;
  final Color candidateText;
  final Color selectedText;
  final Color divider;

  static ThemePalette fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    Color color(String key, int fallback) {
      final value = map[key];
      return Color(value is num ? value.toInt() & 0xFFFFFFFF : fallback);
    }

    return ThemePalette(
      background: color('background', 0xFF111418),
      key: color('key', 0xFF262D36),
      special: color('special', 0xFF1A1F26),
      enter: color('enter', 0xFF2563EB),
      accent: color('accent', 0xFF3B82F6),
      keyText: color('keyText', 0xFFE6EDF3),
      candidateBg: color('candidateBg', 0xFF111418),
      candidateText: color('candidateText', 0xFFC9D1D9),
      selectedText: color('selectedText', 0xFF60A5FA),
      divider: color('divider', 0xFF2D3540),
    );
  }
}

class ThemeOption {
  const ThemeOption({
    required this.id,
    required this.name,
    required this.isDynamic,
    required this.light,
    required this.dark,
  });

  final String id;
  final String name;
  final bool isDynamic;
  final ThemePalette light;
  final ThemePalette dark;

  static ThemeOption? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    final name = map['name'];
    if (id is! String || id.isEmpty || name is! String) return null;
    return ThemeOption(
      id: id,
      name: name,
      isDynamic: map['isDynamic'] == true,
      light: ThemePalette.fromMap(map['light']),
      dark: ThemePalette.fromMap(map['dark']),
    );
  }
}

class ThemeSettingsData {
  const ThemeSettingsData({
    required this.currentThemeId,
    required this.darkMode,
    required this.themes,
  });

  final String currentThemeId;
  final int darkMode;
  final List<ThemeOption> themes;

  ThemeSettingsData copyWith({String? currentThemeId, int? darkMode}) {
    return ThemeSettingsData(
      currentThemeId: currentThemeId ?? this.currentThemeId,
      darkMode: darkMode ?? this.darkMode,
      themes: themes,
    );
  }

  static ThemeSettingsData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    final rawThemes = map['themes'];
    final mode = map['darkMode'];
    final themes = <ThemeOption>[];
    if (rawThemes is List) {
      for (final item in rawThemes) {
        final option = ThemeOption.fromMap(item);
        if (option != null) themes.add(option);
      }
    }
    return ThemeSettingsData(
      currentThemeId: map['currentThemeId'] is String
          ? map['currentThemeId'] as String
          : '',
      darkMode: mode is num ? mode.toInt() : 2,
      themes: themes,
    );
  }
}
