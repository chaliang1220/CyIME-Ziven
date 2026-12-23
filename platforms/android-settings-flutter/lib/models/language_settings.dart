class LanguageStatusInfo {
  const LanguageStatusInfo({
    required this.text,
    required this.error,
    required this.downloading,
    required this.canDownload,
    required this.buttonLabel,
    required this.needsPolling,
  });

  final String text;
  final bool error;
  final bool downloading;
  final bool canDownload;
  final String buttonLabel;
  final bool needsPolling;

  static LanguageStatusInfo? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final text = map['text'];
    if (text is! String) return null;
    return LanguageStatusInfo(
      text: text,
      error: map['error'] == true,
      downloading: map['downloading'] == true,
      canDownload: map['canDownload'] == true,
      buttonLabel: map['buttonLabel'] is String
          ? map['buttonLabel'] as String
          : '下载',
      needsPolling: map['needsPolling'] == true,
    );
  }
}

class LanguageLayoutChoice {
  const LanguageLayoutChoice({
    required this.id,
    required this.name,
    required this.selected,
    required this.unavailable,
    required this.unavailableNote,
  });

  final String id;
  final String name;
  final bool selected;
  final bool unavailable;
  final String unavailableNote;

  static LanguageLayoutChoice? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return LanguageLayoutChoice(
      id: id,
      name: map['name'] is String ? map['name'] as String : id,
      selected: map['selected'] == true,
      unavailable: map['unavailable'] == true,
      unavailableNote: map['unavailableNote'] is String
          ? map['unavailableNote'] as String
          : '',
    );
  }

  static List<LanguageLayoutChoice> listFrom(Object? raw) {
    final result = <LanguageLayoutChoice>[];
    if (raw is List) {
      for (final item in raw) {
        final choice = fromMap(item);
        if (choice != null) result.add(choice);
      }
    }
    return result;
  }
}

class LanguageSchemeChoice {
  const LanguageSchemeChoice({
    required this.id,
    required this.label,
    required this.preview,
    required this.selected,
  });

  final String id;
  final String label;
  final String preview;
  final bool selected;

  static LanguageSchemeChoice? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return LanguageSchemeChoice(
      id: id,
      label: map['label'] is String ? map['label'] as String : id,
      preview: map['preview'] is String ? map['preview'] as String : '',
      selected: map['selected'] == true,
    );
  }

  static List<LanguageSchemeChoice> listFrom(Object? raw) {
    final result = <LanguageSchemeChoice>[];
    if (raw is List) {
      for (final item in raw) {
        final choice = fromMap(item);
        if (choice != null) result.add(choice);
      }
    }
    return result;
  }
}

class LanguageRowData {
  const LanguageRowData({
    required this.id,
    required this.name,
    required this.enabled,
    required this.canToggle,
    required this.selectedLabel,
    required this.selectedSchemaId,
    required this.layouts,
    required this.schemes,
    required this.japanesePack,
    required this.wordList,
  });

  final String id;
  final String name;
  final bool enabled;
  final bool canToggle;
  final String selectedLabel;
  final String? selectedSchemaId;
  final List<LanguageLayoutChoice> layouts;
  final List<LanguageSchemeChoice> schemes;
  final LanguageStatusInfo? japanesePack;
  final LanguageStatusInfo? wordList;

  static LanguageRowData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    final selectedSchemaId = map['selectedSchemaId'];
    return LanguageRowData(
      id: id,
      name: map['name'] is String ? map['name'] as String : id,
      enabled: map['enabled'] == true,
      canToggle: map['canToggle'] == true,
      selectedLabel: map['selectedLabel'] is String
          ? map['selectedLabel'] as String
          : '',
      selectedSchemaId:
          selectedSchemaId is String && selectedSchemaId.isNotEmpty
          ? selectedSchemaId
          : null,
      layouts: LanguageLayoutChoice.listFrom(map['layouts']),
      schemes: LanguageSchemeChoice.listFrom(map['schemes']),
      japanesePack: LanguageStatusInfo.fromMap(map['japanesePack']),
      wordList: LanguageStatusInfo.fromMap(map['wordList']),
    );
  }

  static List<LanguageRowData> listFrom(Object? raw) {
    final result = <LanguageRowData>[];
    if (raw is List) {
      for (final item in raw) {
        final row = fromMap(item);
        if (row != null) result.add(row);
      }
    }
    return result;
  }
}

class UnlabeledSchemaData {
  const UnlabeledSchemaData({
    required this.schemaId,
    required this.name,
    required this.status,
    required this.languageId,
    required this.languageChosen,
  });

  final String schemaId;
  final String name;
  final String status;
  final String languageId;
  final bool languageChosen;

  static UnlabeledSchemaData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final schemaId = map['schemaId'];
    if (schemaId is! String || schemaId.isEmpty) return null;
    return UnlabeledSchemaData(
      schemaId: schemaId,
      name: map['name'] is String ? map['name'] as String : schemaId,
      status: map['status'] is String ? map['status'] as String : '',
      languageId: map['languageId'] is String
          ? map['languageId'] as String
          : 'und',
      languageChosen: map['languageChosen'] == true,
    );
  }
}

class LanguageChoiceData {
  const LanguageChoiceData({required this.id, required this.name});

  final String id;
  final String name;

  static LanguageChoiceData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return LanguageChoiceData(
      id: id,
      name: map['name'] is String ? map['name'] as String : id,
    );
  }

  static List<LanguageChoiceData> listFrom(Object? raw) {
    final result = <LanguageChoiceData>[];
    if (raw is List) {
      for (final item in raw) {
        final choice = fromMap(item);
        if (choice != null) result.add(choice);
      }
    }
    return result;
  }
}

class LanguageSwitchChoice {
  const LanguageSwitchChoice({
    required this.id,
    required this.name,
    required this.selected,
  });

  final String? id;
  final String name;
  final bool selected;

  static LanguageSwitchChoice? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final name = map['name'];
    if (name is! String) return null;
    final id = map['id'];
    return LanguageSwitchChoice(
      id: id is String && id.isNotEmpty ? id : null,
      name: name,
      selected: map['selected'] == true,
    );
  }

  static List<LanguageSwitchChoice> listFrom(Object? raw) {
    final result = <LanguageSwitchChoice>[];
    if (raw is List) {
      for (final item in raw) {
        final choice = fromMap(item);
        if (choice != null) result.add(choice);
      }
    }
    return result;
  }
}

class LanguageSwitchData {
  const LanguageSwitchData({
    required this.pairMode,
    required this.cycleMode,
    required this.summary,
    required this.hint,
    required this.pairFirstId,
    required this.pairPartnerId,
    required this.firstChoices,
    required this.partnerChoices,
    required this.noNativeLanguages,
  });

  final bool pairMode;
  final bool cycleMode;
  final String summary;
  final String hint;
  final String? pairFirstId;
  final String pairPartnerId;
  final List<LanguageSwitchChoice> firstChoices;
  final List<LanguageSwitchChoice> partnerChoices;
  final bool noNativeLanguages;

  static LanguageSwitchData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    final pairFirst = map['pairFirstId'];
    final partner = map['pairPartnerId'];
    return LanguageSwitchData(
      pairMode: map['pairMode'] == true,
      cycleMode: map['cycleMode'] == true,
      summary: map['summary'] is String ? map['summary'] as String : '',
      hint: map['hint'] is String ? map['hint'] as String : '',
      pairFirstId: pairFirst is String && pairFirst.isNotEmpty
          ? pairFirst
          : null,
      pairPartnerId: partner is String && partner.isNotEmpty ? partner : 'en',
      firstChoices: LanguageSwitchChoice.listFrom(map['firstChoices']),
      partnerChoices: LanguageSwitchChoice.listFrom(map['partnerChoices']),
      noNativeLanguages: map['noNativeLanguages'] == true,
    );
  }
}

class LanguageSettingsData {
  const LanguageSettingsData({
    required this.rows,
    required this.moreLanguages,
    required this.unlabeledSchemas,
    required this.languageChoices,
    required this.languageSwitch,
    required this.needsPolling,
  });

  final List<LanguageRowData> rows;
  final List<LanguageRowData> moreLanguages;
  final List<UnlabeledSchemaData> unlabeledSchemas;
  final List<LanguageChoiceData> languageChoices;
  final LanguageSwitchData languageSwitch;
  final bool needsPolling;

  static LanguageSettingsData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    final unlabeled = <UnlabeledSchemaData>[];
    final unlabeledRaw = map['unlabeledSchemas'];
    if (unlabeledRaw is List) {
      for (final item in unlabeledRaw) {
        final schema = UnlabeledSchemaData.fromMap(item);
        if (schema != null) unlabeled.add(schema);
      }
    }
    return LanguageSettingsData(
      rows: LanguageRowData.listFrom(map['rows']),
      moreLanguages: LanguageRowData.listFrom(map['moreLanguages']),
      unlabeledSchemas: unlabeled,
      languageChoices: LanguageChoiceData.listFrom(map['languageChoices']),
      languageSwitch: LanguageSwitchData.fromMap(map['languageSwitch']),
      needsPolling: map['needsPolling'] == true,
    );
  }
}

class LanguageSettingsResult {
  const LanguageSettingsResult({required this.data, required this.message});

  final LanguageSettingsData data;
  final String? message;

  static LanguageSettingsResult fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    final message = map['message'];
    return LanguageSettingsResult(
      data: LanguageSettingsData.fromMap(map['snapshot']),
      message: message is String && message.isNotEmpty ? message : null,
    );
  }
}
