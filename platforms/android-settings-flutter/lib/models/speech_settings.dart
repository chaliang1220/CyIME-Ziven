class SpeechDownloadState {
  const SpeechDownloadState({
    required this.state,
    required this.progress,
    required this.message,
  });

  final String state;
  final double progress;
  final String message;

  bool get isDownloading => state == 'downloading';
  bool get isError => state == 'error';

  static SpeechDownloadState? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final state = map['state'];
    if (state is! String || state.isEmpty) return null;
    final progress = map['progress'];
    return SpeechDownloadState(
      state: state,
      progress: progress is num ? progress.toDouble() : 0,
      message: map['message'] is String ? map['message'] as String : '',
    );
  }
}

class SpeechPackRow {
  const SpeechPackRow({
    required this.id,
    required this.name,
    required this.sizeLabel,
    required this.download,
  });

  final String id;
  final String name;
  final String sizeLabel;
  final SpeechDownloadState? download;

  static SpeechPackRow? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return SpeechPackRow(
      id: id,
      name: map['name'] is String ? map['name'] as String : id,
      sizeLabel: map['sizeLabel'] is String ? map['sizeLabel'] as String : '',
      download: SpeechDownloadState.fromMap(map['download']),
    );
  }
}

class SpeechModelChoice {
  const SpeechModelChoice({
    required this.id,
    required this.label,
    required this.numbers,
    required this.downloaded,
  });

  final String id;
  final String label;
  final String numbers;
  final bool downloaded;

  static SpeechModelChoice? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return SpeechModelChoice(
      id: id,
      label: map['label'] is String ? map['label'] as String : id,
      numbers: map['numbers'] is String ? map['numbers'] as String : '',
      downloaded: map['downloaded'] == true,
    );
  }
}

class SpeechLanguageModelRow {
  const SpeechLanguageModelRow({
    required this.id,
    required this.name,
    required this.planSummary,
    required this.autoDetail,
    required this.manualChoice,
    required this.choices,
    required this.missingPacks,
  });

  final String id;
  final String name;
  final String planSummary;
  final String autoDetail;
  final String? manualChoice;
  final List<SpeechModelChoice> choices;
  final List<SpeechPackRow> missingPacks;

  SpeechLanguageModelRow copyWith({String? manualChoice, bool clearManual = false}) {
    return SpeechLanguageModelRow(
      id: id,
      name: name,
      planSummary: planSummary,
      autoDetail: autoDetail,
      manualChoice: clearManual ? null : (manualChoice ?? this.manualChoice),
      choices: choices,
      missingPacks: missingPacks,
    );
  }

  static SpeechLanguageModelRow? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    final choices = <SpeechModelChoice>[];
    final rawChoices = map['choices'];
    if (rawChoices is List) {
      for (final item in rawChoices) {
        final choice = SpeechModelChoice.fromMap(item);
        if (choice != null) choices.add(choice);
      }
    }
    final packs = <SpeechPackRow>[];
    final rawPacks = map['missingPacks'];
    if (rawPacks is List) {
      for (final item in rawPacks) {
        final pack = SpeechPackRow.fromMap(item);
        if (pack != null) packs.add(pack);
      }
    }
    final manual = map['manualChoice'];
    return SpeechLanguageModelRow(
      id: id,
      name: map['name'] is String ? map['name'] as String : id,
      planSummary: map['planSummary'] is String
          ? map['planSummary'] as String
          : '',
      autoDetail: map['autoDetail'] is String ? map['autoDetail'] as String : '',
      manualChoice: manual is String && manual.isNotEmpty ? manual : null,
      choices: choices,
      missingPacks: packs,
    );
  }
}

class SpeechQwenRow {
  const SpeechQwenRow({
    required this.scenarioId,
    required this.title,
    required this.value,
    required this.offNumbers,
    required this.onNumbers,
    required this.ready,
  });

  final String scenarioId;
  final String title;
  final String? value;
  final String offNumbers;
  final String onNumbers;
  final bool ready;

  SpeechQwenRow copyWith({String? value, bool clearValue = false}) {
    return SpeechQwenRow(
      scenarioId: scenarioId,
      title: title,
      value: clearValue ? null : (value ?? this.value),
      offNumbers: offNumbers,
      onNumbers: onNumbers,
      ready: ready,
    );
  }

  static SpeechQwenRow? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final scenarioId = map['scenarioId'];
    if (scenarioId is! String || scenarioId.isEmpty) return null;
    final value = map['value'];
    return SpeechQwenRow(
      scenarioId: scenarioId,
      title: map['title'] is String ? map['title'] as String : '',
      value: value is String && value.isNotEmpty ? value : null,
      offNumbers: map['offNumbers'] is String
          ? map['offNumbers'] as String
          : '',
      onNumbers: map['onNumbers'] is String ? map['onNumbers'] as String : '',
      ready: map['ready'] == true,
    );
  }
}

class SpeechModelsData {
  const SpeechModelsData({
    required this.languages,
    required this.refineReady,
    required this.refineDownload,
    required this.qwenRows,
    required this.needsPolling,
  });

  final List<SpeechLanguageModelRow> languages;
  final bool refineReady;
  final SpeechDownloadState? refineDownload;
  final List<SpeechQwenRow> qwenRows;
  final bool needsPolling;

  SpeechModelsData copyWith({
    List<SpeechLanguageModelRow>? languages,
    SpeechDownloadState? refineDownload,
    bool clearRefineDownload = false,
    List<SpeechQwenRow>? qwenRows,
    bool? needsPolling,
  }) {
    return SpeechModelsData(
      languages: languages ?? this.languages,
      refineReady: refineReady,
      refineDownload: clearRefineDownload
          ? null
          : (refineDownload ?? this.refineDownload),
      qwenRows: qwenRows ?? this.qwenRows,
      needsPolling: needsPolling ?? this.needsPolling,
    );
  }

  static SpeechModelsData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    final languages = <SpeechLanguageModelRow>[];
    final rawLanguages = map['languages'];
    if (rawLanguages is List) {
      for (final item in rawLanguages) {
        final row = SpeechLanguageModelRow.fromMap(item);
        if (row != null) languages.add(row);
      }
    }
    final qwenRows = <SpeechQwenRow>[];
    final rawQwen = map['qwenRows'];
    if (rawQwen is List) {
      for (final item in rawQwen) {
        final row = SpeechQwenRow.fromMap(item);
        if (row != null) qwenRows.add(row);
      }
    }
    return SpeechModelsData(
      languages: languages,
      refineReady: map['refineReady'] == true,
      refineDownload: SpeechDownloadState.fromMap(map['refineDownload']),
      qwenRows: qwenRows,
      needsPolling: map['needsPolling'] == true,
    );
  }
}

class SpeechOtherAudioMode {
  const SpeechOtherAudioMode({required this.id, required this.label});

  final String id;
  final String label;

  static SpeechOtherAudioMode? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return SpeechOtherAudioMode(
      id: id,
      label: map['label'] is String ? map['label'] as String : id,
    );
  }
}

class SpeechCorrectionsData {
  const SpeechCorrectionsData({
    required this.enabled,
    required this.text,
    required this.count,
  });

  final bool enabled;
  final String text;
  final int count;

  SpeechCorrectionsData copyWith({bool? enabled, String? text, int? count}) {
    return SpeechCorrectionsData(
      enabled: enabled ?? this.enabled,
      text: text ?? this.text,
      count: count ?? this.count,
    );
  }

  static SpeechCorrectionsData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    final count = map['count'];
    return SpeechCorrectionsData(
      enabled: map['enabled'] == true,
      text: map['text'] is String ? map['text'] as String : '',
      count: count is num ? count.toInt() : 0,
    );
  }
}

class SpeechApiPreset {
  const SpeechApiPreset({
    required this.name,
    required this.url,
    required this.model,
  });

  final String name;
  final String url;
  final String model;

  static SpeechApiPreset? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final name = map['name'];
    if (name is! String || name.isEmpty) return null;
    return SpeechApiPreset(
      name: name,
      url: map['url'] is String ? map['url'] as String : '',
      model: map['model'] is String ? map['model'] as String : '',
    );
  }

  static List<SpeechApiPreset> listFrom(Object? raw) {
    final result = <SpeechApiPreset>[];
    if (raw is List) {
      for (final item in raw) {
        final preset = fromMap(item);
        if (preset != null) result.add(preset);
      }
    }
    return result;
  }
}

class SpeechOnlineCorrectionData {
  const SpeechOnlineCorrectionData({
    required this.supported,
    required this.enabled,
    required this.configured,
    required this.useLocal,
    required this.providerLabel,
    required this.status,
    required this.timeoutMs,
    required this.timeouts,
    required this.presets,
    required this.baseUrl,
    required this.apiKey,
    required this.model,
  });

  final bool supported;
  final bool enabled;
  final bool configured;
  final bool useLocal;
  final String providerLabel;
  final String status;
  final int timeoutMs;
  final List<int> timeouts;
  final List<SpeechApiPreset> presets;
  final String baseUrl;
  final String apiKey;
  final String model;

  SpeechOnlineCorrectionData copyWith({
    bool? enabled,
    bool? configured,
    bool? useLocal,
    String? providerLabel,
    String? status,
    int? timeoutMs,
    String? baseUrl,
    String? apiKey,
    String? model,
  }) {
    return SpeechOnlineCorrectionData(
      supported: supported,
      enabled: enabled ?? this.enabled,
      configured: configured ?? this.configured,
      useLocal: useLocal ?? this.useLocal,
      providerLabel: providerLabel ?? this.providerLabel,
      status: status ?? this.status,
      timeoutMs: timeoutMs ?? this.timeoutMs,
      timeouts: timeouts,
      presets: presets,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
    );
  }

  static SpeechOnlineCorrectionData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    final config = map['config'] is Map
        ? Map<Object?, Object?>.from(map['config'] as Map)
        : const <Object?, Object?>{};
    final timeouts = <int>[];
    final rawTimeouts = map['timeouts'];
    if (rawTimeouts is List) {
      for (final item in rawTimeouts) {
        if (item is num) timeouts.add(item.toInt());
      }
    }
    final timeout = map['timeoutMs'];
    return SpeechOnlineCorrectionData(
      supported: map['supported'] == true,
      enabled: map['enabled'] == true,
      configured: map['configured'] == true,
      useLocal: map['useLocal'] == true,
      providerLabel: map['providerLabel'] is String
          ? map['providerLabel'] as String
          : '',
      status: map['status'] is String ? map['status'] as String : '',
      timeoutMs: timeout is num ? timeout.toInt() : 600,
      timeouts: timeouts.isEmpty ? const [200, 600, 1000] : timeouts,
      presets: SpeechApiPreset.listFrom(map['presets']),
      baseUrl: config['baseUrl'] is String ? config['baseUrl'] as String : '',
      apiKey: config['apiKey'] is String ? config['apiKey'] as String : '',
      model: config['model'] is String ? config['model'] as String : '',
    );
  }
}

class SpeechOnlineRoute {
  const SpeechOnlineRoute({
    required this.id,
    required this.name,
    required this.selected,
    required this.ready,
    required this.plugin,
  });

  final String id;
  final String name;
  final bool selected;
  final bool ready;
  final bool plugin;

  static SpeechOnlineRoute? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return SpeechOnlineRoute(
      id: id,
      name: map['name'] is String ? map['name'] as String : id,
      selected: map['selected'] == true,
      ready: map['ready'] == true,
      plugin: map['plugin'] == true,
    );
  }
}

class SpeechOnlineSpeechData {
  const SpeechOnlineSpeechData({
    required this.configured,
    required this.volcengine,
    required this.status,
    required this.preferOnline,
    required this.useLocal,
    required this.route,
    required this.hasPluginRoutes,
    required this.routes,
    required this.presets,
    required this.baseUrl,
    required this.apiKey,
    required this.model,
    required this.appId,
    required this.bodyTemplate,
    required this.textPath,
  });

  final bool configured;
  final bool volcengine;
  final String status;
  final bool preferOnline;
  final bool useLocal;
  final String route;
  final bool hasPluginRoutes;
  final List<SpeechOnlineRoute> routes;
  final List<SpeechApiPreset> presets;
  final String baseUrl;
  final String apiKey;
  final String model;
  final String appId;
  final String bodyTemplate;
  final String textPath;

  SpeechOnlineSpeechData copyWith({
    bool? configured,
    bool? volcengine,
    String? status,
    bool? preferOnline,
    bool? useLocal,
    String? route,
    String? baseUrl,
    String? apiKey,
    String? model,
    String? appId,
    String? bodyTemplate,
    String? textPath,
  }) {
    return SpeechOnlineSpeechData(
      configured: configured ?? this.configured,
      volcengine: volcengine ?? this.volcengine,
      status: status ?? this.status,
      preferOnline: preferOnline ?? this.preferOnline,
      useLocal: useLocal ?? this.useLocal,
      route: route ?? this.route,
      hasPluginRoutes: hasPluginRoutes,
      routes: routes,
      presets: presets,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      appId: appId ?? this.appId,
      bodyTemplate: bodyTemplate ?? this.bodyTemplate,
      textPath: textPath ?? this.textPath,
    );
  }

  static SpeechOnlineSpeechData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    final config = map['config'] is Map
        ? Map<Object?, Object?>.from(map['config'] as Map)
        : const <Object?, Object?>{};
    final routes = <SpeechOnlineRoute>[];
    final rawRoutes = map['routes'];
    if (rawRoutes is List) {
      for (final item in rawRoutes) {
        final route = SpeechOnlineRoute.fromMap(item);
        if (route != null) routes.add(route);
      }
    }
    return SpeechOnlineSpeechData(
      configured: map['configured'] == true,
      volcengine: map['volcengine'] == true,
      status: map['status'] is String ? map['status'] as String : '',
      preferOnline: map['preferOnline'] == true,
      useLocal: map['useLocal'] == true,
      route: map['route'] is String ? map['route'] as String : '',
      hasPluginRoutes: map['hasPluginRoutes'] == true,
      routes: routes,
      presets: SpeechApiPreset.listFrom(map['presets']),
      baseUrl: config['baseUrl'] is String ? config['baseUrl'] as String : '',
      apiKey: config['apiKey'] is String ? config['apiKey'] as String : '',
      model: config['model'] is String ? config['model'] as String : '',
      appId: config['appId'] is String ? config['appId'] as String : '',
      bodyTemplate: config['bodyTemplate'] is String
          ? config['bodyTemplate'] as String
          : '',
      textPath: config['textPath'] is String ? config['textPath'] as String : '',
    );
  }
}

class SpeechPolishStyle {
  const SpeechPolishStyle({required this.id, required this.label});

  final String id;
  final String label;

  static SpeechPolishStyle? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return SpeechPolishStyle(
      id: id,
      label: map['label'] is String ? map['label'] as String : id,
    );
  }
}

class SpeechPolishPreset {
  const SpeechPolishPreset({
    required this.name,
    required this.baseUrl,
    required this.model,
  });

  final String name;
  final String baseUrl;
  final String model;

  static SpeechPolishPreset? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final name = map['name'];
    if (name is! String || name.isEmpty) return null;
    return SpeechPolishPreset(
      name: name,
      baseUrl: map['baseUrl'] is String ? map['baseUrl'] as String : '',
      model: map['model'] is String ? map['model'] as String : '',
    );
  }
}

class SpeechVoicePolishData {
  const SpeechVoicePolishData({
    required this.enabled,
    required this.baseUrl,
    required this.apiKey,
    required this.model,
    required this.style,
    required this.styles,
    required this.presets,
  });

  final bool enabled;
  final String baseUrl;
  final String apiKey;
  final String model;
  final String style;
  final List<SpeechPolishStyle> styles;
  final List<SpeechPolishPreset> presets;

  SpeechVoicePolishData copyWith({
    bool? enabled,
    String? baseUrl,
    String? apiKey,
    String? model,
    String? style,
  }) {
    return SpeechVoicePolishData(
      enabled: enabled ?? this.enabled,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      style: style ?? this.style,
      styles: styles,
      presets: presets,
    );
  }

  static SpeechVoicePolishData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    final styles = <SpeechPolishStyle>[];
    final rawStyles = map['styles'];
    if (rawStyles is List) {
      for (final item in rawStyles) {
        final style = SpeechPolishStyle.fromMap(item);
        if (style != null) styles.add(style);
      }
    }
    final presets = <SpeechPolishPreset>[];
    final rawPresets = map['presets'];
    if (rawPresets is List) {
      for (final item in rawPresets) {
        final preset = SpeechPolishPreset.fromMap(item);
        if (preset != null) presets.add(preset);
      }
    }
    return SpeechVoicePolishData(
      enabled: map['enabled'] == true,
      baseUrl: map['baseUrl'] is String ? map['baseUrl'] as String : '',
      apiKey: map['apiKey'] is String ? map['apiKey'] as String : '',
      model: map['model'] is String ? map['model'] as String : '',
      style: map['style'] is String ? map['style'] as String : 'smooth',
      styles: styles,
      presets: presets,
    );
  }
}

class SpeechSettingsData {
  const SpeechSettingsData({
    required this.sttEnabled,
    required this.pillResume,
    required this.bluetoothMic,
    required this.remoteTyping,
    required this.hasComputers,
    required this.otherAudio,
    required this.otherAudioModes,
    required this.transcribeActive,
    required this.autoPunctuation,
    required this.punctuation,
    required this.pauseSpace,
    required this.arabicNumbers,
    required this.corrections,
    required this.debugTools,
    required this.debugRecord,
    required this.models,
    required this.onlineCorrection,
    required this.onlineSpeech,
    required this.voicePolish,
  });

  final bool sttEnabled;
  final bool pillResume;
  final bool bluetoothMic;
  final bool remoteTyping;
  final bool hasComputers;
  final String otherAudio;
  final List<SpeechOtherAudioMode> otherAudioModes;
  final bool transcribeActive;
  final bool autoPunctuation;
  final Map<String, bool> punctuation;
  final bool pauseSpace;
  final bool arabicNumbers;
  final SpeechCorrectionsData corrections;
  final bool debugTools;
  final bool debugRecord;
  final SpeechModelsData models;
  final SpeechOnlineCorrectionData onlineCorrection;
  final SpeechOnlineSpeechData onlineSpeech;
  final SpeechVoicePolishData voicePolish;

  bool get needsPolling => models.needsPolling;

  SpeechSettingsData copyWith({
    bool? sttEnabled,
    bool? pillResume,
    bool? bluetoothMic,
    bool? remoteTyping,
    bool? hasComputers,
    String? otherAudio,
    bool? transcribeActive,
    bool? autoPunctuation,
    Map<String, bool>? punctuation,
    bool? pauseSpace,
    bool? arabicNumbers,
    SpeechCorrectionsData? corrections,
    bool? debugRecord,
    SpeechModelsData? models,
    SpeechOnlineCorrectionData? onlineCorrection,
    SpeechOnlineSpeechData? onlineSpeech,
    SpeechVoicePolishData? voicePolish,
  }) {
    return SpeechSettingsData(
      sttEnabled: sttEnabled ?? this.sttEnabled,
      pillResume: pillResume ?? this.pillResume,
      bluetoothMic: bluetoothMic ?? this.bluetoothMic,
      remoteTyping: remoteTyping ?? this.remoteTyping,
      hasComputers: hasComputers ?? this.hasComputers,
      otherAudio: otherAudio ?? this.otherAudio,
      otherAudioModes: otherAudioModes,
      transcribeActive: transcribeActive ?? this.transcribeActive,
      autoPunctuation: autoPunctuation ?? this.autoPunctuation,
      punctuation: punctuation ?? this.punctuation,
      pauseSpace: pauseSpace ?? this.pauseSpace,
      arabicNumbers: arabicNumbers ?? this.arabicNumbers,
      corrections: corrections ?? this.corrections,
      debugTools: debugTools,
      debugRecord: debugRecord ?? this.debugRecord,
      models: models ?? this.models,
      onlineCorrection: onlineCorrection ?? this.onlineCorrection,
      onlineSpeech: onlineSpeech ?? this.onlineSpeech,
      voicePolish: voicePolish ?? this.voicePolish,
    );
  }

  static SpeechSettingsData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    final punctuationRaw = map['punctuation'];
    final punctuation = <String, bool>{};
    if (punctuationRaw is Map) {
      punctuationRaw.forEach((key, value) {
        if (key is String) punctuation[key] = value == true;
      });
    }
    final modes = <SpeechOtherAudioMode>[];
    final rawModes = map['otherAudioModes'];
    if (rawModes is List) {
      for (final item in rawModes) {
        final mode = SpeechOtherAudioMode.fromMap(item);
        if (mode != null) modes.add(mode);
      }
    }
    return SpeechSettingsData(
      sttEnabled: map['sttEnabled'] == true,
      pillResume: map['pillResume'] == true,
      bluetoothMic: map['bluetoothMic'] == true,
      remoteTyping: map['remoteTyping'] == true,
      hasComputers: map['hasComputers'] == true,
      otherAudio: map['otherAudio'] is String ? map['otherAudio'] as String : 'off',
      otherAudioModes: modes,
      transcribeActive: map['transcribeActive'] == true,
      autoPunctuation: map['autoPunctuation'] == true,
      punctuation: punctuation,
      pauseSpace: map['pauseSpace'] == true,
      arabicNumbers: map['arabicNumbers'] == true,
      corrections: SpeechCorrectionsData.fromMap(map['corrections']),
      debugTools: map['debugTools'] == true,
      debugRecord: map['debugRecord'] == true,
      models: SpeechModelsData.fromMap(map['models']),
      onlineCorrection: SpeechOnlineCorrectionData.fromMap(
        map['onlineCorrection'],
      ),
      onlineSpeech: SpeechOnlineSpeechData.fromMap(map['onlineSpeech']),
      voicePolish: SpeechVoicePolishData.fromMap(map['voicePolish']),
    );
  }
}
