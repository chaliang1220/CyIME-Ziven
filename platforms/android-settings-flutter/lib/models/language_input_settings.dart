class LanguageInputOption {
  const LanguageInputOption({required this.id, required this.title});

  final String id;
  final String title;

  static LanguageInputOption? fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return LanguageInputOption(
      id: id,
      title: map['title'] is String ? map['title'] as String : id,
    );
  }

  static List<LanguageInputOption> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final result = <LanguageInputOption>[];
    for (final item in raw) {
      final option = fromMap(item);
      if (option != null) result.add(option);
    }
    return result;
  }
}

class LanguageInputFuzzyItem {
  const LanguageInputFuzzyItem({
    required this.id,
    required this.title,
    required this.example,
    required this.enabled,
  });

  final String id;
  final String title;
  final String example;
  final bool enabled;

  static LanguageInputFuzzyItem? fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return LanguageInputFuzzyItem(
      id: id,
      title: map['title'] is String ? map['title'] as String : id,
      example: map['example'] is String ? map['example'] as String : '',
      enabled: map['enabled'] == true,
    );
  }
}

class LanguageInputSettingsData {
  const LanguageInputSettingsData({
    required this.toggles,
    required this.longVowelKey,
    required this.hasCylm,
    required this.supportFullPinyin,
    required this.supportDoublePinyin,
    required this.supportNineKey,
    required this.showDoublePinyinCorrection,
    required this.typoLead,
    required this.typoDigit,
    required this.leadOptions,
    required this.digitOptions,
    required this.leadText,
    required this.typoEffects,
    required this.digitText,
    required this.typoSummary,
    required this.fuzzyItems,
    required this.usingDoublePinyin,
    required this.usingNineKey,
  });

  final Map<String, bool> toggles;
  final String longVowelKey;
  final bool hasCylm;
  final bool supportFullPinyin;
  final bool supportDoublePinyin;
  final bool supportNineKey;
  final bool showDoublePinyinCorrection;
  final String typoLead;
  final String typoDigit;
  final List<LanguageInputOption> leadOptions;
  final List<LanguageInputOption> digitOptions;
  final String? leadText;
  final Map<String, String> typoEffects;
  final String? digitText;
  final List<String> typoSummary;
  final List<LanguageInputFuzzyItem> fuzzyItems;
  final bool usingDoublePinyin;
  final bool usingNineKey;

  bool enabled(String name) => toggles[name] ?? false;

  factory LanguageInputSettingsData.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    final toggles = <String, bool>{};
    final rawToggles = map['toggles'];
    if (rawToggles is Map) {
      for (final entry in rawToggles.entries) {
        if (entry.key is String && entry.value is bool) {
          toggles[entry.key as String] = entry.value as bool;
        }
      }
    }
    final effects = <String, String>{};
    final rawEffects = map['typoEffects'];
    if (rawEffects is Map) {
      for (final entry in rawEffects.entries) {
        if (entry.key is String && entry.value is String) {
          effects[entry.key as String] = entry.value as String;
        }
      }
    }
    final summary = map['typoSummary'];
    final rawFuzzy = map['fuzzyItems'];
    final fuzzy = <LanguageInputFuzzyItem>[];
    if (rawFuzzy is List) {
      for (final item in rawFuzzy) {
        final parsed = LanguageInputFuzzyItem.fromMap(item);
        if (parsed != null) fuzzy.add(parsed);
      }
    }
    String? text(Object? value) =>
        value is String && value.isNotEmpty ? value : null;
    return LanguageInputSettingsData(
      toggles: toggles,
      longVowelKey: map['longVowelKey'] is String
          ? map['longVowelKey'] as String
          : 'L_KEY',
      hasCylm: map['hasCylm'] == true,
      supportFullPinyin: map['supportFullPinyin'] == true,
      supportDoublePinyin: map['supportDoublePinyin'] == true,
      supportNineKey: map['supportNineKey'] == true,
      showDoublePinyinCorrection: map['showDoublePinyinCorrection'] == true,
      typoLead: map['typoLead'] is String ? map['typoLead'] as String : '',
      typoDigit: map['typoDigit'] is String ? map['typoDigit'] as String : '',
      leadOptions: LanguageInputOption.listFrom(map['leadOptions']),
      digitOptions: LanguageInputOption.listFrom(map['digitOptions']),
      leadText: text(map['leadText']),
      typoEffects: effects,
      digitText: text(map['digitText']),
      typoSummary: summary is List
          ? summary.whereType<String>().toList()
          : const [],
      fuzzyItems: fuzzy,
      usingDoublePinyin: map['usingDoublePinyin'] == true,
      usingNineKey: map['usingNineKey'] == true,
    );
  }

  LanguageInputSettingsData copyWithToggle(String name, bool value) {
    return LanguageInputSettingsData(
      toggles: {...toggles, name: value},
      longVowelKey: longVowelKey,
      hasCylm: hasCylm,
      supportFullPinyin: supportFullPinyin,
      supportDoublePinyin: supportDoublePinyin,
      supportNineKey: supportNineKey,
      showDoublePinyinCorrection: showDoublePinyinCorrection,
      typoLead: typoLead,
      typoDigit: typoDigit,
      leadOptions: leadOptions,
      digitOptions: digitOptions,
      leadText: leadText,
      typoEffects: typoEffects,
      digitText: digitText,
      typoSummary: typoSummary,
      fuzzyItems: fuzzyItems,
      usingDoublePinyin: usingDoublePinyin,
      usingNineKey: usingNineKey,
    );
  }
}
