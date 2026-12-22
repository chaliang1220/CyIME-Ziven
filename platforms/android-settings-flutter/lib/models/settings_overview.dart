import 'package:material_ui/material_ui.dart';

class AppUpdateNote {
  const AppUpdateNote({required this.version, required this.markdown});

  final String version;
  final String markdown;

  static AppUpdateNote? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final version = map['version'];
    final markdown = map['markdown'];
    if (version is! String || markdown is! String) return null;
    return AppUpdateNote(version: version, markdown: markdown);
  }
}

class AppUpdateNotice {
  const AppUpdateNotice({
    required this.version,
    required this.subtitle,
    required this.action,
    required this.metered,
    required this.hasAsset,
    required this.assetBytes,
    required this.pageUrl,
    required this.notes,
  });

  final String version;
  final String subtitle;
  final String action;
  final bool metered;
  final bool hasAsset;
  final int assetBytes;
  final String pageUrl;
  final List<AppUpdateNote> notes;

  static AppUpdateNotice? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    String stringValue(String key, String fallback) {
      final value = map[key];
      return value is String ? value : fallback;
    }

    bool boolValue(String key) => map[key] == true;
    final assetBytes = map['assetBytes'];
    final rawNotes = map['notes'];
    final notes = rawNotes is List
        ? [for (final item in rawNotes) ?AppUpdateNote.fromMap(item)]
        : const <AppUpdateNote>[];
    final version = stringValue('version', '');
    if (version.isEmpty) return null;
    return AppUpdateNotice(
      version: version,
      subtitle: stringValue('subtitle', ''),
      action: stringValue('action', 'about'),
      metered: boolValue('metered'),
      hasAsset: boolValue('hasAsset'),
      assetBytes: assetBytes is num ? assetBytes.toInt() : 0,
      pageUrl: stringValue('pageUrl', ''),
      notes: notes,
    );
  }
}

class HandwritingSettings {
  const HandwritingSettings({
    this.pauseSeconds = 0.5,
    this.recognizeWhileWriting = false,
    this.penAutoHandwriting = true,
    this.stylusFieldHandwriting = true,
    this.penKeyboardInk = true,
    this.formulaDelimiter = 'DOLLAR',
    this.formulaReady = false,
    this.stylusFieldStatus = '',
    this.devTools = false,
  });

  final double pauseSeconds;
  final bool recognizeWhileWriting;
  final bool penAutoHandwriting;
  final bool stylusFieldHandwriting;
  final bool penKeyboardInk;
  final String formulaDelimiter;
  final bool formulaReady;
  final String stylusFieldStatus;
  final bool devTools;

  HandwritingSettings copyWith({
    double? pauseSeconds,
    bool? recognizeWhileWriting,
    bool? penAutoHandwriting,
    bool? stylusFieldHandwriting,
    bool? penKeyboardInk,
    String? formulaDelimiter,
  }) {
    return HandwritingSettings(
      pauseSeconds: pauseSeconds ?? this.pauseSeconds,
      recognizeWhileWriting:
          recognizeWhileWriting ?? this.recognizeWhileWriting,
      penAutoHandwriting: penAutoHandwriting ?? this.penAutoHandwriting,
      stylusFieldHandwriting:
          stylusFieldHandwriting ?? this.stylusFieldHandwriting,
      penKeyboardInk: penKeyboardInk ?? this.penKeyboardInk,
      formulaDelimiter: formulaDelimiter ?? this.formulaDelimiter,
      formulaReady: formulaReady,
      stylusFieldStatus: stylusFieldStatus,
      devTools: devTools,
    );
  }

  static HandwritingSettings fromMap(Object? raw) {
    if (raw is! Map) return const HandwritingSettings();
    final map = Map<Object?, Object?>.from(raw);
    bool boolValue(String key, bool fallback) {
      final value = map[key];
      return value is bool ? value : fallback;
    }

    final pause = map['pauseSeconds'];
    final delimiter = map['formulaDelimiter'];
    final status = map['stylusFieldStatus'];
    return HandwritingSettings(
      pauseSeconds: pause is num ? pause.toDouble() : 0.5,
      recognizeWhileWriting: boolValue('recognizeWhileWriting', false),
      penAutoHandwriting: boolValue('penAutoHandwriting', true),
      stylusFieldHandwriting: boolValue('stylusFieldHandwriting', true),
      penKeyboardInk: boolValue('penKeyboardInk', true),
      formulaDelimiter: delimiter is String ? delimiter : 'DOLLAR',
      formulaReady: boolValue('formulaReady', false),
      stylusFieldStatus: status is String ? status : '',
      devTools: boolValue('devTools', false),
    );
  }
}

class ReleaseNoteEntry {
  const ReleaseNoteEntry({required this.version, required this.markdown});

  final String version;
  final String markdown;

  static ReleaseNoteEntry? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final version = map['version'];
    final markdown = map['markdown'];
    if (version is! String || markdown is! String) return null;
    return ReleaseNoteEntry(version: version, markdown: markdown);
  }
}

class ReleaseNotesData {
  const ReleaseNotesData({
    required this.currentVersion,
    required this.supported,
    required this.promptEnabled,
    required this.seenVersion,
    required this.releasesPage,
    required this.notes,
  });

  final String currentVersion;
  final bool supported;
  final bool promptEnabled;
  final String? seenVersion;
  final String releasesPage;
  final List<ReleaseNoteEntry> notes;

  ReleaseNotesData copyWith({bool? promptEnabled}) {
    return ReleaseNotesData(
      currentVersion: currentVersion,
      supported: supported,
      promptEnabled: promptEnabled ?? this.promptEnabled,
      seenVersion: seenVersion,
      releasesPage: releasesPage,
      notes: notes,
    );
  }

  static ReleaseNotesData fromMap(Object? raw) {
    final map = Map<Object?, Object?>.from(raw as Map);
    String stringValue(String key, String fallback) {
      final value = map[key];
      return value is String ? value : fallback;
    }

    final rawNotes = map['notes'];
    return ReleaseNotesData(
      currentVersion: stringValue('currentVersion', ''),
      supported: map['supported'] == true,
      promptEnabled: map['promptEnabled'] == true,
      seenVersion: map['seenVersion'] is String
          ? map['seenVersion'] as String
          : null,
      releasesPage: stringValue('releasesPage', ''),
      notes: rawNotes is List
          ? [for (final item in rawNotes) ?ReleaseNoteEntry.fromMap(item)]
          : const <ReleaseNoteEntry>[],
    );
  }
}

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
    this.sentenceModelNotice,
    this.sentenceModelDownloading = false,
    this.waitingModelBytes = 0,
    this.appVersion = '',
    this.updateNotice,
    this.releaseNotesPrompt = false,
    this.handwriting = const HandwritingSettings(),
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
  final String? sentenceModelNotice;
  final bool sentenceModelDownloading;
  final int waitingModelBytes;
  final String appVersion;
  final AppUpdateNotice? updateNotice;
  final bool releaseNotesPrompt;
  final HandwritingSettings handwriting;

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
    String? sentenceModelNotice,
    bool? sentenceModelDownloading,
    int? waitingModelBytes,
    String? appVersion,
    AppUpdateNotice? updateNotice,
    bool? releaseNotesPrompt,
    HandwritingSettings? handwriting,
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
      sentenceModelNotice: sentenceModelNotice ?? this.sentenceModelNotice,
      sentenceModelDownloading:
          sentenceModelDownloading ?? this.sentenceModelDownloading,
      waitingModelBytes: waitingModelBytes ?? this.waitingModelBytes,
      appVersion: appVersion ?? this.appVersion,
      updateNotice: updateNotice ?? this.updateNotice,
      releaseNotesPrompt: releaseNotesPrompt ?? this.releaseNotesPrompt,
      handwriting: handwriting ?? this.handwriting,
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

    int intValue(String key, int fallback) {
      final value = map[key];
      return value is num ? value.toInt() : fallback;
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
      sentenceModelNotice: map['sentenceModelNotice'] is String
          ? map['sentenceModelNotice'] as String
          : null,
      sentenceModelDownloading: boolValue(
        'sentenceModelDownloading',
        false,
      ),
      waitingModelBytes: intValue('waitingModelBytes', 0),
      appVersion: stringValue('appVersion', ''),
      updateNotice: AppUpdateNotice.fromMap(map['updateNotice']),
      releaseNotesPrompt: boolValue('releaseNotesPrompt', false),
      handwriting: HandwritingSettings.fromMap(map['handwriting']),
    );
  }
}
