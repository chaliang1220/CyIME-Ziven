import 'package:flutter/services.dart' show SystemChannels;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zime_android_settings/bridge/settings_host.dart';
import 'package:zime_android_settings/models/about_settings.dart';
import 'package:zime_android_settings/models/candidate.dart';
import 'package:zime_android_settings/models/clipboard_sync.dart';
import 'package:zime_android_settings/models/dictionary_settings.dart';
import 'package:zime_android_settings/models/gesture_settings.dart';
import 'package:zime_android_settings/models/hardware_keyboard.dart';
import 'package:zime_android_settings/models/key_effect.dart';
import 'package:zime_android_settings/models/language_settings.dart';
import 'package:zime_android_settings/models/settings_overview.dart';
import 'package:zime_android_settings/models/smart_prediction.dart';
import 'package:zime_android_settings/models/speech_settings.dart';
import 'package:zime_android_settings/models/theme_settings.dart';
import 'package:zime_android_settings/models/typing_stats.dart';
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
  final List<String> heightPresetWrites = [];
  String keyboardHeightPreset = 'standard';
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
  LanguageSettingsData languageData = _languageData();
  SpeechSettingsData speechData = _speechData();
  Object? speechLoadError;
  int speechSettingsCalls = 0;
  final List<(String, bool)> speechToggleWrites = [];
  final List<String> speechOtherAudioWrites = [];
  final List<String> speechCorrectionsTextWrites = [];
  final List<(String, String?)> speechModelChoiceWrites = [];
  final List<(String, String?)> speechQwenChoiceWrites = [];
  final List<String> speechDownloads = [];
  int transcribeOpens = 0;
  final List<bool> speechOnlineCorrectionEnabledWrites = [];
  final List<int> speechOnlineCorrectionTimeoutWrites = [];
  final List<(String, String, String)> speechOnlineCorrectionConfigWrites =
      [];
  int speechOnlineCorrectionTests = 0;
  String speechOnlineCorrectionTestStatus = '可用，连接正常';
  final List<(String, String, String, String, String, String)>
  speechOnlineConfigWrites = [];
  int speechOnlineTests = 0;
  String speechOnlineTestStatus = '可用，连接正常';
  final List<String> speechOnlineRouteWrites = [];
  final List<bool> speechPreferOnlineWrites = [];
  final List<(bool, String, String, String, String?)> speechVoicePolishWrites =
      [];
  int speechVoicePolishTests = 0;
  String speechVoicePolishTestResult = '润色成功：我觉得咱们明天下午三点开个会吧，把方案再过一遍。';
  Object? languageLoadError;
  int languageSettingsCalls = 0;
  final List<(String, bool)> languageEnabledWrites = [];
  final List<(String, String)> languageLayoutWrites = [];
  final List<(String, String)> languageProfileWrites = [];
  final List<List<String>> languageOrderWrites = [];
  final List<(String, String?)> schemaLanguageWrites = [];
  final List<bool> languageSwitchModeWrites = [];
  final List<(String?, String)> languageSwitchPairWrites = [];
  int japanesePackDownloads = 0;
  final List<String> wordListDownloads = [];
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
  final List<(bool, bool)> keyEffectHapticPreviews = [];
  KeyEffectData keyEffectData = _keyEffectData();
  final List<(String, bool)> candidateToggleWrites = [];
  final List<(String, String)> candidateChoiceWrites = [];
  final List<String> candidateCommentContentWrites = [];
  final List<(String, double)> candidateNumberWrites = [];
  int glossDownloadCalls = 0;
  bool _swipeBeforeNonDefault = false;
  CandidateSettingsData candidateData = _candidateData();
  ValueChanged<CandidateSettingsData>? candidateListener;
  TypingStatsData typingStatsData = _typingStatsData();
  final List<int> themeDarkModeWrites = [];
  final List<String> themeIdWrites = [];
  ThemeSettingsData themeData = _themeSettingsData();
  AboutSettingsData aboutData = _aboutSettingsData();
  int checkAppUpdateCalls = 0;
  final List<bool> autoCheckWrites = [];
  int cancelAppUpdateCalls = 0;
  int installAppUpdateCalls = 0;
  int typingStatsTextShares = 0;
  final List<(int, int, int, int)> typingStatsCardShares = [];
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
  ClipboardSyncData clipboardSyncData = _clipboardSyncData();
  int clipboardEnterCalls = 0;
  int clipboardLeaveCalls = 0;
  final List<bool> clipboardHistoryEnabledWrites = [];
  final List<(int, int)> clipboardHistoryLimitWrites = [];
  final List<(int, int)> clipboardHistoryRemovedChecks = [];
  int clipboardHistoryRemovedResult = 0;
  final List<bool> lanHubWrites = [];
  int lanSyncNowCalls = 0;
  int lanProbeCalls = 0;
  int scanPairingCalls = 0;
  String? scanPairingResult;
  final List<String> handledPairingCodes = [];
  Map<String, Object?> pairingOutcome = {'kind': 'pairing'};
  final List<int> windowsConfirmWrites = [];
  final List<String> windowsUseWrites = [];
  final List<String> windowsForgetWrites = [];
  final List<String> windowsRequestNearbyWrites = [];
  int windowsCancelPairingCalls = 0;
  int windowsRetryDiscoveryCalls = 0;
  final List<bool> windowsSyncWrites = [];
  String? pushLanImageResult = '已发送到电脑剪贴板';
  String pullLanImageResult = '已拉取电脑图片';
  int localSendScanCalls = 0;
  final List<String> localSendTextPeers = [];
  final List<String> localSendFilePeers = [];
  final List<bool> deviceHostEnabledWrites = [];
  String? deviceHostOffer = 'zime://device-offer';
  int deviceHostOpenOfferCalls = 0;
  int deviceHostCloseOfferCalls = 0;
  final List<String> deviceHostRemoveWrites = [];
  final List<bool> relayEnabledWrites = [];
  final List<String> relayConfigureWrites = [];
  String? relayCode = 'zime://relay?g=test&k=test';
  final List<bool> clipboardSyncEnabledWrites = [];
  final List<String> selectedClipboardPlugins = [];
  final List<String> openedPluginConfigs = [];
  final List<int> pullIntervalWrites = [];
  final List<bool> keepPullingWrites = [];
  int qrMatrixCalls = 0;
  DictionaryPhrasesData phrasesData = _dictionaryPhrasesData();
  String? phraseImportMessage;
  String? phraseExportMessage;
  bool phraseLoadError = false;
  final List<(String, String, int?, int?)> phraseAdds = [];
  final List<(int, String, String, int?, int?)> phraseUpdates = [];
  final List<int> phraseDeletes = [];
  final List<List<DictionaryPin>> phraseUnpins = [];
  int phraseImportCalls = 0;
  int phraseExportCalls = 0;
  CellDictionaryData cellDictionaryData = _cellDictionaryData();
  bool cellDictionaryLoadError = false;
  String? cellImportMessage;
  String? cellExportMessage;
  final List<String> cellDownloads = [];
  int cellImports = 0;
  final List<(String, bool)> cellSelects = [];
  final List<bool> cellEnglishWrites = [];
  int cellApplies = 0;
  final List<String> cellRemoves = [];
  int cellCheckUpdates = 0;
  final List<bool> cellAutoUpdateWrites = [];
  final List<(String?, String, String)> cellExports = [];
  bool openExternalUrlFails = false;
  List<DeletedCandidate> deletedCandidates = const [
    DeletedCandidate(word: '旧词', t9: true),
    DeletedCandidate(word: '旧句', t9: false),
  ];
  bool deletedLoadError = false;
  bool restoreDeletedResult = true;
  final List<String> restoreDeletedWrites = [];
  LookupResponse lookupResponse = _lookupResponse();
  Object? lookupError;
  final List<(String, String?)> lookupCalls = [];
  bool lookupActionResult = true;
  final List<String> lookupDeletes = [];
  final List<String> lookupRestores = [];
  final List<(String, List<LookupKeyboard>)> lookupLearns = [];
  final List<(String, String)> lookupAdds = [];
  final List<(LookupKeyboard, String, bool)> lookupPins = [];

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
    typingStatsData = typingStatsData.copyWith(enabled: enabled);
    overview = overview.copyWith(typingStatsEnabled: enabled);
    listener?.call(overview);
  }

  @override
  Future<TypingStatsData> getTypingStats() async => typingStatsData;

  @override
  Future<ThemeSettingsData> getThemeSettings() async => themeData;

  @override
  Future<AboutSettingsData> getAboutSettings() async => aboutData;

  @override
  Future<void> checkAppUpdate() async {
    checkAppUpdateCalls++;
    final update = aboutData.update;
    if (update != null) {
      aboutData = aboutData.copyWith(
        update: update.copyWith(
          state: 'upToDate',
          latest: '1.18.1',
          downloaded: 0,
          total: 0,
        ),
      );
    }
  }

  @override
  Future<void> setAppUpdateAutoCheck(bool enabled) async {
    autoCheckWrites.add(enabled);
    final update = aboutData.update;
    if (update != null) {
      aboutData = aboutData.copyWith(
        update: update.copyWith(autoCheck: enabled),
      );
    }
  }

  @override
  Future<void> cancelAppUpdate() async {
    cancelAppUpdateCalls++;
  }

  @override
  Future<void> installAppUpdate() async {
    installAppUpdateCalls++;
  }

  @override
  Future<void> setThemeDarkMode(int mode) async {
    themeDarkModeWrites.add(mode);
    themeData = themeData.copyWith(darkMode: mode);
    overview = overview.copyWith(
      darkMode: switch (mode) {
        0 => 'light',
        1 => 'dark',
        _ => 'system',
      },
    );
    listener?.call(overview);
  }

  @override
  Future<void> setThemeColorTheme(String themeId) async {
    themeIdWrites.add(themeId);
    themeData = themeData.copyWith(currentThemeId: themeId);
    final name = themeData.themes
        .where((theme) => theme.id == themeId)
        .map((theme) => theme.name)
        .firstOrNull;
    if (name != null) {
      overview = overview.copyWith(themeName: name);
      listener?.call(overview);
    }
  }

  @override
  Future<void> shareTypingStatsText() async {
    typingStatsTextShares++;
  }

  @override
  Future<void> shareTypingStatsCard({
    required int background,
    required int onBackground,
    required int muted,
    required int accent,
  }) async {
    typingStatsCardShares.add((background, onBackground, muted, accent));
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
        'stylusFieldHandwriting' => h.copyWith(stylusFieldHandwriting: enabled),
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
  Future<String> getKeyboardHeightPreset() async => keyboardHeightPreset;

  @override
  Future<String> setKeyboardHeightPreset(String preset) async {
    heightPresetWrites.add(preset);
    keyboardHeightPreset = preset;
    return preset;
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
  Future<GestureSettingsData> setGestureToggle(
    String name,
    bool enabled,
  ) async {
    gestureToggleWrites.add((name, enabled));
    return gestureData;
  }

  @override
  Future<GestureSettingsData> setGestureNumber(
    String name,
    double value,
  ) async {
    gestureNumberWrites.add((name, value));
    return gestureData;
  }

  @override
  Future<GestureSettingsData> setGestureChoice(
    String name,
    String value,
  ) async {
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
      'smartCorrection' => smartData.copyWith(smartCorrection: enabled),
      _ => smartData,
    };
    smartListener?.call(smartData);
    return smartData;
  }

  @override
  Future<LanguageSettingsData> getLanguageSettings() async {
    if (languageLoadError != null) throw languageLoadError!;
    languageSettingsCalls++;
    return languageData;
  }

  @override
  Future<LanguageSettingsResult> setLanguageEnabled(
    String languageId,
    bool enabled,
  ) async {
    languageEnabledWrites.add((languageId, enabled));
    final rows = <LanguageRowData>[];
    LanguageRowData? enabledFolded;
    for (final row in languageData.rows) {
      if (row.id == languageId) {
        rows.add(_withLanguageEnabled(row, enabled));
      } else {
        rows.add(row);
      }
    }
    for (final row in languageData.moreLanguages) {
      if (row.id == languageId) {
        final updated = _withLanguageEnabled(row, enabled);
        if (enabled) {
          enabledFolded = updated;
        } else {
          rows.add(updated);
        }
      }
    }
    if (enabledFolded != null) rows.add(enabledFolded);
    languageData = _copyLanguageData(
      languageData,
      rows: rows,
      moreLanguages: enabledFolded != null
          ? languageData.moreLanguages
                .where((row) => row.id != languageId)
                .toList()
          : languageData.moreLanguages,
    );
    return LanguageSettingsResult(
      data: languageData,
      message: enabled ? '已开启' : '已关闭，已下载词库保留',
    );
  }

  @override
  Future<LanguageSettingsResult> selectLanguageLayout(
    String languageId,
    String layoutId,
  ) async {
    languageLayoutWrites.add((languageId, layoutId));
    var message = '已切换布局';
    LanguageRowData update(LanguageRowData row) {
      if (row.id != languageId) return row;
      final layouts = [
        for (final choice in row.layouts)
          LanguageLayoutChoice(
            id: choice.id,
            name: choice.name,
            selected: choice.id == layoutId,
            unavailable: choice.unavailable,
            unavailableNote: choice.unavailableNote,
          ),
      ];
      for (final choice in layouts) {
        if (choice.id == layoutId) message = '已切换到${choice.name}';
      }
      return _copyRow(row, layouts: layouts);
    }

    languageData = _copyLanguageData(
      languageData,
      rows: languageData.rows.map(update).toList(),
      moreLanguages: languageData.moreLanguages.map(update).toList(),
    );
    return LanguageSettingsResult(data: languageData, message: message);
  }

  @override
  Future<LanguageSettingsResult> selectLanguageProfile(
    String languageId,
    String schemaId,
  ) async {
    languageProfileWrites.add((languageId, schemaId));
    var message = '已切换方案';
    LanguageRowData update(LanguageRowData row) {
      if (row.id != languageId) return row;
      final schemes = [
        for (final choice in row.schemes)
          LanguageSchemeChoice(
            id: choice.id,
            label: choice.label,
            preview: choice.preview,
            selected: choice.id == schemaId,
          ),
      ];
      for (final choice in schemes) {
        if (choice.id == schemaId) {
          message = '已切换到${choice.label}';
          return _copyRow(
            row,
            schemes: schemes,
            selectedSchemaId: schemaId,
            selectedLabel: '${choice.preview} · ${choice.label}',
          );
        }
      }
      return _copyRow(row, schemes: schemes, selectedSchemaId: schemaId);
    }

    languageData = _copyLanguageData(
      languageData,
      rows: languageData.rows.map(update).toList(),
      moreLanguages: languageData.moreLanguages.map(update).toList(),
    );
    return LanguageSettingsResult(data: languageData, message: message);
  }

  @override
  Future<LanguageSettingsResult> reorderLanguages(List<String> ids) async {
    languageOrderWrites.add(List<String>.from(ids));
    final byId = {for (final row in languageData.rows) row.id: row};
    final ordered = [
      for (final id in ids)
        if (byId[id] != null && byId[id]!.enabled) byId[id]!,
    ];
    final orderedIds = ordered.map((row) => row.id).toSet();
    final rest = languageData.rows
        .where((row) => row.enabled && !orderedIds.contains(row.id))
        .toList();
    final disabled = languageData.rows.where((row) => !row.enabled).toList();
    languageData = _copyLanguageData(
      languageData,
      rows: [...ordered, ...rest, ...disabled],
    );
    return LanguageSettingsResult(data: languageData, message: null);
  }

  @override
  Future<LanguageSettingsResult> assignSchemaLanguage(
    String schemaId,
    String? languageId,
  ) async {
    schemaLanguageWrites.add((schemaId, languageId));
    final choices = {
      for (final choice in languageData.languageChoices) choice.id: choice.name,
    };
    final schemas = <UnlabeledSchemaData>[];
    for (final schema in languageData.unlabeledSchemas) {
      if (schema.schemaId != schemaId) {
        schemas.add(schema);
        continue;
      }
      if (languageId == null) {
        schemas.add(
          UnlabeledSchemaData(
            schemaId: schema.schemaId,
            name: schema.name,
            status: '未标注语言',
            languageId: 'und',
            languageChosen: true,
          ),
        );
      }
    }
    languageData = _copyLanguageData(languageData, unlabeledSchemas: schemas);
    return LanguageSettingsResult(
      data: languageData,
      message: languageId == null
          ? '已改回未标注语言'
          : '已设置为${choices[languageId] ?? languageId}，下次切换到此方案时生效',
    );
  }

  @override
  Future<LanguageSettingsResult> setLanguageSwitchMode(bool cycle) async {
    languageSwitchModeWrites.add(cycle);
    final current = languageData.languageSwitch;
    final names = <String, String>{
      for (final choice in [...current.firstChoices, ...current.partnerChoices])
        if (choice.id != null) choice.id!: choice.name,
    };
    final firstLabel = current.pairFirstId == null
        ? '当前语言'
        : (names[current.pairFirstId] ?? '中文');
    final partnerLabel = names[current.pairPartnerId] ?? '英文';
    languageData = _copyLanguageData(
      languageData,
      languageSwitch: LanguageSwitchData(
        pairMode: !cycle,
        cycleMode: cycle,
        summary: cycle ? '按已启用语言顺序循环切换' : '$firstLabel ↔ $partnerLabel',
        hint: current.hint,
        pairFirstId: current.pairFirstId,
        pairPartnerId: current.pairPartnerId,
        firstChoices: current.firstChoices,
        partnerChoices: current.partnerChoices,
        noNativeLanguages: current.noNativeLanguages,
      ),
    );
    return LanguageSettingsResult(data: languageData, message: null);
  }

  @override
  Future<LanguageSettingsResult> setLanguageSwitchPair(
    String? firstId,
    String partnerId,
  ) async {
    languageSwitchPairWrites.add((firstId, partnerId));
    final current = languageData.languageSwitch;
    final names = <String, String>{
      for (final choice in [...current.firstChoices, ...current.partnerChoices])
        if (choice.id != null) choice.id!: choice.name,
    };
    final firstLabel = firstId == null ? '当前语言' : (names[firstId] ?? '当前语言');
    languageData = _copyLanguageData(
      languageData,
      languageSwitch: LanguageSwitchData(
        pairMode: true,
        cycleMode: false,
        summary: '$firstLabel ↔ ${names[partnerId] ?? '英文'}',
        hint: firstId == null
            ? '点语言键切换，长按打开语言列表。从列表换到韩语这类字母语言后，点语言键回到排第一的语言'
            : '点语言键切换，长按打开语言列表',
        pairFirstId: firstId,
        pairPartnerId: partnerId,
        firstChoices: [
          for (final choice in current.firstChoices)
            LanguageSwitchChoice(
              id: choice.id,
              name: choice.name,
              selected: choice.id == firstId,
            ),
        ],
        partnerChoices: [
          for (final choice in current.partnerChoices)
            LanguageSwitchChoice(
              id: choice.id,
              name: choice.name,
              selected: choice.id == partnerId,
            ),
        ],
        noNativeLanguages: current.noNativeLanguages,
      ),
    );
    return LanguageSettingsResult(data: languageData, message: null);
  }

  @override
  Future<LanguageSettingsResult> downloadJapanesePack() async {
    japanesePackDownloads++;
    languageData = _copyLanguageData(
      languageData,
      rows: [
        for (final row in languageData.rows)
          if (row.id == 'ja')
            _copyRow(row, japanesePack: _japanesePackDownloading())
          else
            row,
      ],
      needsPolling: true,
    );
    return LanguageSettingsResult(data: languageData, message: null);
  }

  @override
  Future<LanguageSettingsResult> downloadWordList(String languageId) async {
    wordListDownloads.add(languageId);
    languageData = _copyLanguageData(
      languageData,
      rows: [
        for (final row in languageData.rows)
          if (row.id == languageId)
            _copyRow(row, wordList: _wordListDownloading())
          else
            row,
      ],
      needsPolling: true,
    );
    return LanguageSettingsResult(data: languageData, message: null);
  }

  @override
  Future<SpeechSettingsData> getSpeechToTextSettings() async {
    if (speechLoadError != null) throw speechLoadError!;
    speechSettingsCalls++;
    return speechData;
  }

  @override
  Future<SpeechSettingsData> setSpeechToggle(String name, bool enabled) async {
    speechToggleWrites.add((name, enabled));
    final data = speechData;
    Map<String, bool> punctuationWith(String key) => {
      ...data.punctuation,
      key: enabled,
    };
    speechData = switch (name) {
      'sttEnabled' => data.copyWith(sttEnabled: enabled),
      'pillResume' => data.copyWith(pillResume: enabled),
      'bluetoothMic' => data.copyWith(bluetoothMic: enabled),
      'remoteTyping' => data.copyWith(remoteTyping: enabled),
      'autoPunctuation' => data.copyWith(autoPunctuation: enabled),
      'punctuationComma' => data.copyWith(
        punctuation: punctuationWith('comma'),
      ),
      'punctuationPeriod' => data.copyWith(
        punctuation: punctuationWith('period'),
      ),
      'punctuationQuestion' => data.copyWith(
        punctuation: punctuationWith('question'),
      ),
      'punctuationTrailing' => data.copyWith(
        punctuation: punctuationWith('trailing'),
      ),
      'pauseSpace' => data.copyWith(pauseSpace: enabled),
      'arabicNumbers' => data.copyWith(arabicNumbers: enabled),
      'corrections' => data.copyWith(
        corrections: data.corrections.copyWith(enabled: enabled),
      ),
      'debugRecord' => data.copyWith(debugRecord: enabled),
      _ => data,
    };
    return speechData;
  }

  @override
  Future<SpeechSettingsData> setSpeechOtherAudio(String modeId) async {
    speechOtherAudioWrites.add(modeId);
    speechData = speechData.copyWith(otherAudio: modeId);
    return speechData;
  }

  @override
  Future<SpeechSettingsData> setSpeechCorrectionsText(String text) async {
    speechCorrectionsTextWrites.add(text);
    final count = text
        .split('\n')
        .where((line) => line.trim().split(RegExp(r'\s+')).length >= 2)
        .length;
    speechData = speechData.copyWith(
      corrections: speechData.corrections.copyWith(text: text, count: count),
    );
    return speechData;
  }

  @override
  Future<SpeechSettingsData> selectSpeechModelChoice(
    String languageId,
    String? choiceId,
  ) async {
    speechModelChoiceWrites.add((languageId, choiceId));
    final models = speechData.models;
    speechData = speechData.copyWith(
      models: models.copyWith(
        languages: [
          for (final row in models.languages)
            if (row.id == languageId)
              row.copyWith(manualChoice: choiceId, clearManual: choiceId == null)
            else
              row,
        ],
      ),
    );
    return speechData;
  }

  @override
  Future<SpeechSettingsData> selectSpeechQwenChoice(
    String scenarioId,
    String? value,
  ) async {
    speechQwenChoiceWrites.add((scenarioId, value));
    final models = speechData.models;
    speechData = speechData.copyWith(
      models: models.copyWith(
        qwenRows: [
          for (final row in models.qwenRows)
            if (row.scenarioId == scenarioId)
              row.copyWith(value: value, clearValue: value == null)
            else
              row,
        ],
      ),
    );
    return speechData;
  }

  @override
  Future<void> downloadSpeechModel(String modelId) async {
    speechDownloads.add(modelId);
    final models = speechData.models;
    if (modelId == 'qwen3-asr-0.6b-int8') {
      speechData = speechData.copyWith(
        models: models.copyWith(
          refineDownload: const SpeechDownloadState(
            state: 'downloading',
            progress: 0.25,
            message: '',
          ),
          needsPolling: true,
        ),
      );
      return;
    }
    const downloading = SpeechDownloadState(
      state: 'downloading',
      progress: 0.4,
      message: '',
    );
    speechData = speechData.copyWith(
      models: models.copyWith(
        languages: [
          for (final row in models.languages)
            SpeechLanguageModelRow(
              id: row.id,
              name: row.name,
              planSummary: row.planSummary,
              autoDetail: row.autoDetail,
              manualChoice: row.manualChoice,
              choices: row.choices,
              missingPacks: [
                for (final pack in row.missingPacks)
                  if (pack.id == modelId)
                    SpeechPackRow(
                      id: pack.id,
                      name: pack.name,
                      sizeLabel: pack.sizeLabel,
                      download: downloading,
                    )
                  else
                    pack,
              ],
            ),
        ],
        needsPolling: true,
      ),
    );
  }

  @override
  Future<void> openTranscribe() async {
    transcribeOpens++;
    speechData = speechData.copyWith(transcribeActive: true);
  }

  @override
  Future<SpeechSettingsData> setSpeechOnlineCorrectionEnabled(
    bool enabled,
  ) async {
    speechOnlineCorrectionEnabledWrites.add(enabled);
    final c = speechData.onlineCorrection;
    if (c.configured && c.useLocal) {
      speechData = speechData.copyWith(
        onlineCorrection: c.copyWith(enabled: enabled),
      );
    }
    return speechData;
  }

  @override
  Future<SpeechSettingsData> setSpeechOnlineCorrectionTimeout(
    int timeoutMs,
  ) async {
    speechOnlineCorrectionTimeoutWrites.add(timeoutMs);
    speechData = speechData.copyWith(
      onlineCorrection: speechData.onlineCorrection.copyWith(
        timeoutMs: timeoutMs,
      ),
    );
    return speechData;
  }

  @override
  Future<SpeechSettingsData> setSpeechOnlineCorrectionConfig({
    required String baseUrl,
    required String apiKey,
    required String model,
  }) async {
    speechOnlineCorrectionConfigWrites.add((baseUrl, apiKey, model));
    final c = speechData.onlineCorrection;
    final configured =
        baseUrl.trim().isNotEmpty &&
        apiKey.trim().isNotEmpty &&
        model.trim().isNotEmpty;
    final provider = c.presets
        .where((preset) => preset.url == baseUrl)
        .map((preset) => preset.name)
        .firstOrNull;
    speechData = speechData.copyWith(
      onlineCorrection: c.copyWith(
        configured: configured,
        enabled: configured ? c.enabled : false,
        providerLabel: provider ?? '自定义接口',
        status: configured ? '可用' : '未配置',
        baseUrl: baseUrl,
        apiKey: apiKey,
        model: model,
      ),
    );
    return speechData;
  }

  @override
  Future<String> testSpeechOnlineCorrection() async {
    speechOnlineCorrectionTests++;
    final status = speechOnlineCorrectionTestStatus;
    speechData = speechData.copyWith(
      onlineCorrection: speechData.onlineCorrection.copyWith(status: status),
    );
    return status;
  }

  @override
  Future<SpeechSettingsData> setSpeechOnlineConfig({
    required String baseUrl,
    required String apiKey,
    required String model,
    required String appId,
    required String bodyTemplate,
    required String textPath,
  }) async {
    speechOnlineConfigWrites.add((
      baseUrl,
      apiKey,
      model,
      appId,
      bodyTemplate,
      textPath,
    ));
    final o = speechData.onlineSpeech;
    final configured =
        baseUrl.trim().isNotEmpty &&
        apiKey.trim().isNotEmpty &&
        model.trim().isNotEmpty;
    var prefer = o.preferOnline;
    var useLocal = o.useLocal;
    if (o.route == 'builtin' && !configured && prefer) {
      prefer = false;
      useLocal = true;
    }
    speechData = speechData.copyWith(
      onlineSpeech: o.copyWith(
        configured: configured,
        volcengine:
            baseUrl.contains('volcengine') || baseUrl.contains('bytedance'),
        status: configured ? '可用' : '未配置',
        preferOnline: prefer,
        useLocal: useLocal,
        baseUrl: baseUrl,
        apiKey: apiKey,
        model: model,
        appId: appId,
        bodyTemplate: bodyTemplate,
        textPath: textPath,
      ),
      onlineCorrection: speechData.onlineCorrection.copyWith(
        useLocal: useLocal,
      ),
    );
    return speechData;
  }

  @override
  Future<String> testSpeechOnlineApi() async {
    speechOnlineTests++;
    final status = speechOnlineTestStatus;
    speechData = speechData.copyWith(
      onlineSpeech: speechData.onlineSpeech.copyWith(status: status),
    );
    return status;
  }

  @override
  Future<SpeechSettingsData> selectSpeechOnlineRoute(String routeId) async {
    speechOnlineRouteWrites.add(routeId);
    final o = speechData.onlineSpeech;
    final routes = [
      for (final route in o.routes)
        SpeechOnlineRoute(
          id: route.id,
          name: route.name,
          selected: route.id == routeId,
          ready: route.ready,
          plugin: route.plugin,
        ),
    ];
    final selected = routes.firstWhere(
      (route) => route.id == routeId,
      orElse: () => routes.first,
    );
    var prefer = o.preferOnline;
    var useLocal = o.useLocal;
    if (!selected.ready && prefer) {
      prefer = false;
      useLocal = true;
    }
    speechData = speechData.copyWith(
      onlineSpeech: o.copyWith(
        route: routeId,
        preferOnline: prefer,
        useLocal: useLocal,
      ),
      onlineCorrection: speechData.onlineCorrection.copyWith(
        useLocal: useLocal,
      ),
    );
    final updated = speechData.onlineSpeech;
    speechData = speechData.copyWith(
      onlineSpeech: SpeechOnlineSpeechData(
        configured: updated.configured,
        volcengine: updated.volcengine,
        status: updated.status,
        preferOnline: updated.preferOnline,
        useLocal: updated.useLocal,
        route: updated.route,
        hasPluginRoutes: updated.hasPluginRoutes,
        routes: routes,
        presets: updated.presets,
        baseUrl: updated.baseUrl,
        apiKey: updated.apiKey,
        model: updated.model,
        appId: updated.appId,
        bodyTemplate: updated.bodyTemplate,
        textPath: updated.textPath,
      ),
    );
    return speechData;
  }

  @override
  Future<SpeechSettingsData> setSpeechPreferOnline(bool enabled) async {
    speechPreferOnlineWrites.add(enabled);
    speechData = speechData.copyWith(
      onlineSpeech: speechData.onlineSpeech.copyWith(
        preferOnline: enabled,
        useLocal: !enabled,
      ),
      onlineCorrection: speechData.onlineCorrection.copyWith(
        useLocal: !enabled,
      ),
    );
    return speechData;
  }

  @override
  Future<SpeechSettingsData> setSpeechVoicePolishConfig({
    required bool enabled,
    required String baseUrl,
    required String apiKey,
    required String model,
    String? styleId,
  }) async {
    speechVoicePolishWrites.add((enabled, baseUrl, apiKey, model, styleId));
    final p = speechData.voicePolish;
    speechData = speechData.copyWith(
      voicePolish: p.copyWith(
        enabled: enabled,
        baseUrl: baseUrl,
        apiKey: apiKey,
        model: model,
        style: styleId,
      ),
    );
    return speechData;
  }

  @override
  Future<String> testSpeechVoicePolish() async {
    speechVoicePolishTests++;
    return speechVoicePolishTestResult;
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
  Future<HardwareKeyboardData> setHardwareKeyboardArrowKeys(
    String value,
  ) async {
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
      keyEffectData,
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
      showPressBubble: name == 'showPressBubble' ? enabled : null,
    );
    return keyEffectData;
  }

  @override
  Future<KeyEffectData> setKeyEffectFaceLight(String value) async {
    keyEffectFaceLightWrites.add(value);
    keyEffectData = _keyEffectCopy(keyEffectData, faceLight: value);
    return keyEffectData;
  }

  @override
  Future<KeyEffectData> setKeyEffectNumber(String name, double value) async {
    keyEffectNumberWrites.add((name, value));
    keyEffectData = _keyEffectCopy(
      keyEffectData,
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
      keyEffectData,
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
      keyEffectData,
      pressLevel: target == 'press' ? level : null,
      longPressLevel: target == 'longPress' ? level : null,
    );
    return keyEffectData;
  }

  @override
  Future<void> previewKeyEffectHaptic(
    bool longPress, {
    bool keyUp = false,
  }) async {
    keyEffectHapticPreviews.add((longPress, keyUp));
  }

  @override
  Future<CandidateSettingsData> getCandidateSettings() async => candidateData;

  @override
  Future<CandidateSettingsData> setCandidateToggle(
    String name,
    bool enabled,
  ) async {
    candidateToggleWrites.add((name, enabled));
    candidateData = candidateData.copyWith(
      showPreeditPreview: name == 'showPreeditPreview' ? enabled : null,
      preeditLineCorrected: name == 'preeditLineCorrected' ? enabled : null,
      preeditTones: name == 'preeditTones' ? enabled : null,
      doublePinyinExpand: name == 'doublePinyinExpand' ? enabled : null,
      showCorrectionMarks: name == 'showCorrectionMarks' ? enabled : null,
      emphasizeSelected: name == 'emphasizeSelected' ? enabled : null,
      wideCandidateSpacing: name == 'wideCandidateSpacing' ? enabled : null,
      sentenceDragEdit: name == 'sentenceDragEdit' ? enabled : null,
      showCandidateCancel: name == 'showCandidateCancel' ? enabled : null,
      associationCancelCross: name == 'associationCancelCross' ? enabled : null,
      handwritingWubiHints: name == 'handwritingWubiHints' ? enabled : null,
      swipeExpand: name == 'swipeExpand' ? enabled : null,
    );
    return candidateData;
  }

  @override
  Future<CandidateSettingsData> setCandidateChoice(
    String name,
    String value,
  ) async {
    candidateChoiceWrites.add((name, value));
    switch (name) {
      case 'inputTextLocation':
        candidateData = candidateData.copyWith(inputTextLocation: value);
      case 'preeditStyle':
        candidateData = candidateData.copyWith(preeditStyle: value);
      case 'preeditAlign':
        candidateData = candidateData.copyWith(preeditAlign: value);
      case 'rightKey':
        final leavingDefault = candidateData.rightKey == 'EXPAND';
        if (value != 'EXPAND') {
          if (leavingDefault) {
            _swipeBeforeNonDefault = candidateData.swipeExpand;
          }
          candidateData = candidateData.copyWith(
            rightKey: value,
            swipeExpand: true,
          );
        } else {
          candidateData = candidateData.copyWith(
            rightKey: value,
            swipeExpand: _swipeBeforeNonDefault,
          );
        }
      case 'commentMode':
        candidateData = candidateData.copyWith(commentMode: value);
    }
    return candidateData;
  }

  @override
  Future<CandidateSettingsData> setCandidateCommentContent(
    String content,
  ) async {
    candidateCommentContentWrites.add(content);
    final previous = candidateData.commentContent;
    var gloss = candidateData.gloss;
    if (content == 'GLOSS' && previous != 'GLOSS' && !gloss.installed) {
      glossDownloadCalls++;
      gloss = CandidateGlossState(
        installed: false,
        downloading: true,
        progress: 0,
        error: null,
        size: gloss.size,
      );
    }
    var commentMode = candidateData.commentMode;
    if ((content == 'GLOSS' || content == 'AUX_CODE') &&
        commentMode == 'AUTO') {
      commentMode = 'SHOW';
    }
    candidateData = candidateData.copyWith(
      commentContent: content,
      commentMode: commentMode,
      gloss: gloss,
    );
    return candidateData;
  }

  @override
  Future<CandidateSettingsData> setCandidateNumber(
    String name,
    double value,
  ) async {
    candidateNumberWrites.add((name, value));
    candidateData = switch (name) {
      'preeditBubbleOpacity' => candidateData.copyWith(
        preeditBubbleOpacity: (value * 20).round() / 20,
      ),
      'candidateTextSize' => candidateData.copyWith(
        candidateTextSize: value.round().clamp(12, 44),
      ),
      'pageSize' => candidateData.copyWith(
        pageSize: value.round().clamp(20, 50),
      ),
      'pullThresholdDp' => candidateData.copyWith(
        pullThresholdDp: ((value / 4).round() * 4).toDouble(),
      ),
      _ => candidateData,
    };
    return candidateData;
  }

  @override
  Future<CandidateSettingsData> downloadGlossDictionary() async {
    glossDownloadCalls++;
    candidateData = candidateData.copyWith(
      gloss: CandidateGlossState(
        installed: false,
        downloading: true,
        progress: 0,
        error: null,
        size: candidateData.gloss.size,
      ),
    );
    return candidateData;
  }

  @override
  void setCandidateListener(ValueChanged<CandidateSettingsData>? value) {
    candidateListener = value;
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
    if (openExternalUrlFails) {
      throw Exception('open failed');
    }
  }

  @override
  Future<ClipboardSyncData> getClipboardSyncSettings() async =>
      clipboardSyncData;

  @override
  Future<void> enterClipboardSyncPage() async {
    clipboardEnterCalls++;
  }

  @override
  Future<void> leaveClipboardSyncPage() async {
    clipboardLeaveCalls++;
  }

  @override
  Future<void> setClipboardHistoryEnabled(bool enabled) async {
    clipboardHistoryEnabledWrites.add(enabled);
  }

  @override
  Future<int> clipboardHistoryRemoved(int maxCount, int keepDays) async {
    clipboardHistoryRemovedChecks.add((maxCount, keepDays));
    return clipboardHistoryRemovedResult;
  }

  @override
  Future<void> setClipboardHistoryLimits(int maxCount, int keepDays) async {
    clipboardHistoryLimitWrites.add((maxCount, keepDays));
  }

  @override
  Future<void> setLanHub(bool isHub) async {
    lanHubWrites.add(isHub);
  }

  @override
  Future<void> syncLanNow() async {
    lanSyncNowCalls++;
  }

  @override
  Future<void> probeLanConnection() async {
    lanProbeCalls++;
  }

  @override
  Future<String?> scanPairingCode() async {
    scanPairingCalls++;
    return scanPairingResult;
  }

  @override
  Future<Map<String, Object?>> handlePairingCode(String code) async {
    handledPairingCodes.add(code);
    return pairingOutcome;
  }

  @override
  Future<void> windowsConfirmPairing(int requestId) async {
    windowsConfirmWrites.add(requestId);
  }

  @override
  Future<void> windowsCancelPairing() async {
    windowsCancelPairingCalls++;
  }

  @override
  Future<void> windowsRetryDiscovery() async {
    windowsRetryDiscoveryCalls++;
  }

  @override
  Future<void> windowsRequestNearby(String peerId) async {
    windowsRequestNearbyWrites.add(peerId);
  }

  @override
  Future<void> windowsUse(String peerId) async {
    windowsUseWrites.add(peerId);
  }

  @override
  Future<void> windowsForget(String peerId) async {
    windowsForgetWrites.add(peerId);
  }

  @override
  Future<void> windowsSetClipboardSync(bool enabled) async {
    windowsSyncWrites.add(enabled);
  }

  @override
  Future<String?> pushLanImage() async => pushLanImageResult;

  @override
  Future<String> pullLanImage() async => pullLanImageResult;

  @override
  Future<void> localSendScan() async {
    localSendScanCalls++;
  }

  @override
  Future<String> localSendSendText(LocalSendPeerData peer) async {
    localSendTextPeers.add(peer.alias);
    return '已发送到 ${peer.alias}';
  }

  @override
  Future<String> localSendSendFile(LocalSendPeerData peer) async {
    localSendFilePeers.add(peer.alias);
    return '已发送到 ${peer.alias}';
  }

  @override
  Future<void> setDeviceHostEnabled(bool enabled) async {
    deviceHostEnabledWrites.add(enabled);
  }

  @override
  Future<String?> deviceHostOpenOffer() async {
    deviceHostOpenOfferCalls++;
    return deviceHostOffer;
  }

  @override
  Future<void> deviceHostCloseOffer() async {
    deviceHostCloseOfferCalls++;
  }

  @override
  Future<void> deviceHostRemove(String deviceId) async {
    deviceHostRemoveWrites.add(deviceId);
  }

  @override
  Future<void> setRelayEnabled(bool enabled) async {
    relayEnabledWrites.add(enabled);
  }

  @override
  Future<void> relayConfigure(String code) async {
    relayConfigureWrites.add(code);
  }

  @override
  Future<String?> relayShowCode() async => relayCode;

  @override
  Future<void> setClipboardSyncEnabled(bool enabled) async {
    clipboardSyncEnabledWrites.add(enabled);
  }

  @override
  Future<void> selectClipboardSyncPlugin(String pluginId) async {
    selectedClipboardPlugins.add(pluginId);
  }

  @override
  Future<void> openPluginConfig(String pluginId) async {
    openedPluginConfigs.add(pluginId);
  }

  @override
  Future<void> setClipboardSyncPullInterval(int seconds) async {
    pullIntervalWrites.add(seconds);
  }

  @override
  Future<void> setClipboardSyncKeepPulling(bool keep) async {
    keepPullingWrites.add(keep);
  }

  @override
  Future<List<String>?> getQrMatrix(String text) async {
    qrMatrixCalls++;
    return const ['101', '010'];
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
  Future<DictionaryPhrasesData> getDictionaryPhrases() async {
    if (phraseLoadError) throw Exception('load failed');
    return phrasesData;
  }

  DictionaryPhrasesData _withPhrases(
    List<DictionaryPhraseEntry> entries, {
    String? importMessage,
  }) {
    return DictionaryPhrasesData(
      entries: entries,
      pinRows: phrasesData.pinRows,
      pinGroups: phrasesData.pinGroups,
      currentPinGroup: phrasesData.currentPinGroup,
      importMessage: importMessage,
    );
  }

  @override
  Future<DictionaryPhrasesData> addPhrase({
    required String word,
    required String code,
    int? weight,
    int? place,
  }) async {
    phraseAdds.add((word, code, weight, place));
    final entries = [
      ...phrasesData.entries,
      DictionaryPhraseEntry(
        word: word,
        shownWord: word,
        typedWord: word,
        code: code,
        weight: weight,
      ),
    ];
    phrasesData = _withPhrases(entries);
    return phrasesData;
  }

  @override
  Future<DictionaryPhrasesData> updatePhrase({
    required int index,
    required String word,
    required String code,
    int? weight,
    int? place,
  }) async {
    phraseUpdates.add((index, word, code, weight, place));
    final entries = [...phrasesData.entries];
    if (index >= 0 && index < entries.length) {
      entries[index] = DictionaryPhraseEntry(
        word: word,
        shownWord: word,
        typedWord: word,
        code: code,
        weight: weight,
      );
    }
    phrasesData = _withPhrases(entries);
    return phrasesData;
  }

  @override
  Future<DictionaryPhrasesData> deletePhrase(int index) async {
    phraseDeletes.add(index);
    final entries = [...phrasesData.entries];
    if (index >= 0 && index < entries.length) entries.removeAt(index);
    phrasesData = _withPhrases(entries);
    return phrasesData;
  }

  @override
  Future<DictionaryPhrasesData> unpinPins(List<DictionaryPin> pins) async {
    phraseUnpins.add(pins);
    final rows = <DictionaryPinRow>[];
    for (final row in phrasesData.pinRows) {
      final kept = row.pins.where((pin) {
        return !pins.any(
          (target) =>
              target.word == pin.word &&
              target.code == pin.code &&
              target.schema == pin.schema,
        );
      }).toList();
      if (kept.isEmpty) continue;
      rows.add(
        DictionaryPinRow(
          word: row.word,
          shownWord: row.shownWord,
          codes: row.codes,
          place: row.place,
          group: row.group,
          detail: row.detail,
          pins: kept,
        ),
      );
    }
    phrasesData = DictionaryPhrasesData(
      entries: phrasesData.entries,
      pinRows: rows,
      pinGroups: phrasesData.pinGroups,
      currentPinGroup: phrasesData.currentPinGroup,
      importMessage: phrasesData.importMessage,
    );
    return phrasesData;
  }

  @override
  Future<DictionaryPhrasesData> importPhrases() async {
    phraseImportCalls++;
    phrasesData = _withPhrases(
      phrasesData.entries,
      importMessage: phraseImportMessage,
    );
    return phrasesData;
  }

  @override
  Future<DictionaryPhrasesData> exportPhrases() async {
    phraseExportCalls++;
    phrasesData = _withPhrases(
      phrasesData.entries,
      importMessage: phraseExportMessage,
    );
    return phrasesData;
  }

  CellDictionaryData _withCellData({
    CellDictionaryStateData? dictionaries,
    bool? autoUpdate,
    String? message,
    bool error = false,
  }) {
    return CellDictionaryData(
      dictionaries: dictionaries ?? cellDictionaryData.dictionaries,
      autoUpdate: autoUpdate ?? cellDictionaryData.autoUpdate,
      builtins: cellDictionaryData.builtins,
      offers: cellDictionaryData.offers,
      exportFormats: cellDictionaryData.exportFormats,
      sourceUrl: cellDictionaryData.sourceUrl,
      costCurve: cellDictionaryData.costCurve,
      message: message,
      error: error,
    );
  }

  @override
  Future<CellDictionaryData> getCellDictionaries() async {
    if (cellDictionaryLoadError) throw Exception('load failed');
    return cellDictionaryData;
  }

  @override
  Future<CellDictionaryData> cellDictionaryDownload(String id) async {
    cellDownloads.add(id);
    final current = cellDictionaryData;
    final offer = current.offers.where((item) => item.id == id).firstOrNull;
    if (offer == null) return current;
    final pack = InstalledCellDictionary(
      id: offer.id,
      name: offer.name,
      category: offer.category,
      count: offer.entryCount,
      skipped: 0,
      sourceUrl: offer.sourceUrl,
      sha256: 'abc',
      english: 0,
      stroke: 0,
      annotated: 0,
      known: 0,
      readingsChecked: true,
      weightsKept: true,
      weightFormat: 1,
    );
    final state = current.dictionaries;
    final dictionaries = CellDictionaryStateData(
      installed: [...state.installed, pack],
      selected: {...state.selected, id},
      applied: state.applied,
      selectedEnglish: state.selectedEnglish,
      appliedEnglish: state.appliedEnglish,
      pending: true,
    );
    cellDictionaryData = _withCellData(
      dictionaries: dictionaries,
      message: '已导入「${offer.name}」',
    );
    return cellDictionaryData;
  }

  @override
  Future<CellDictionaryData> cellDictionaryImport() async {
    cellImports++;
    cellDictionaryData = _withCellData(message: cellImportMessage);
    return cellDictionaryData;
  }

  @override
  Future<CellDictionaryData> cellDictionarySelect(
    String id,
    bool selected,
  ) async {
    cellSelects.add((id, selected));
    final state = cellDictionaryData.dictionaries;
    final nextSelected = {...state.selected};
    if (selected) {
      nextSelected.add(id);
    } else {
      nextSelected.remove(id);
    }
    final pending =
        nextSelected.length != state.applied.length ||
        !nextSelected.containsAll(state.applied) ||
        state.selectedEnglish != state.appliedEnglish;
    cellDictionaryData = _withCellData(
      dictionaries: CellDictionaryStateData(
        installed: state.installed,
        selected: nextSelected,
        applied: state.applied,
        selectedEnglish: state.selectedEnglish,
        appliedEnglish: state.appliedEnglish,
        pending: pending,
      ),
    );
    return cellDictionaryData;
  }

  @override
  Future<CellDictionaryData> cellDictionarySelectEnglish(bool enabled) async {
    cellEnglishWrites.add(enabled);
    final state = cellDictionaryData.dictionaries;
    final pending =
        state.selected.length != state.applied.length ||
        !state.selected.containsAll(state.applied) ||
        enabled != state.appliedEnglish;
    cellDictionaryData = _withCellData(
      dictionaries: CellDictionaryStateData(
        installed: state.installed,
        selected: state.selected,
        applied: state.applied,
        selectedEnglish: enabled,
        appliedEnglish: state.appliedEnglish,
        pending: pending,
      ),
    );
    return cellDictionaryData;
  }

  @override
  Future<CellDictionaryData> cellDictionaryApply() async {
    cellApplies++;
    final state = cellDictionaryData.dictionaries;
    cellDictionaryData = _withCellData(
      dictionaries: CellDictionaryStateData(
        installed: state.installed,
        selected: state.selected,
        applied: {...state.selected},
        selectedEnglish: state.selectedEnglish,
        appliedEnglish: state.selectedEnglish,
        pending: false,
      ),
      message: '已应用词库',
    );
    return cellDictionaryData;
  }

  @override
  Future<CellDictionaryData> cellDictionaryRemove(String id) async {
    cellRemoves.add(id);
    final state = cellDictionaryData.dictionaries;
    cellDictionaryData = _withCellData(
      dictionaries: CellDictionaryStateData(
        installed: state.installed.where((pack) => pack.id != id).toList(),
        selected: state.selected.where((item) => item != id).toSet(),
        applied: state.applied.where((item) => item != id).toSet(),
        selectedEnglish: state.selectedEnglish,
        appliedEnglish: state.appliedEnglish,
        pending: state.pending,
      ),
      message: '已删除词库',
    );
    return cellDictionaryData;
  }

  @override
  Future<CellDictionaryData> cellDictionaryCheckUpdates() async {
    cellCheckUpdates++;
    cellDictionaryData = _withCellData(message: '词库已是最新版本');
    return cellDictionaryData;
  }

  @override
  Future<CellDictionaryData> cellDictionarySetAutoUpdate(bool enabled) async {
    cellAutoUpdateWrites.add(enabled);
    cellDictionaryData = _withCellData(autoUpdate: enabled);
    return cellDictionaryData;
  }

  @override
  Future<CellDictionaryData> cellDictionaryExport({
    required String? source,
    required String name,
    required String format,
  }) async {
    cellExports.add((source, name, format));
    cellDictionaryData = _withCellData(message: cellExportMessage);
    return cellDictionaryData;
  }

  @override
  Future<List<DeletedCandidate>> getDeletedCandidates() async {
    if (deletedLoadError) throw Exception('load failed');
    return deletedCandidates;
  }

  @override
  Future<bool> restoreDeletedCandidate(String word) async {
    restoreDeletedWrites.add(word);
    if (restoreDeletedResult) {
      deletedCandidates = deletedCandidates
          .where((item) => item.word != word)
          .toList();
    }
    return restoreDeletedResult;
  }

  @override
  Future<LookupResponse> lookupWord(String word, {String? reading}) async {
    lookupCalls.add((word, reading));
    if (lookupError != null) throw lookupError!;
    return lookupResponse;
  }

  @override
  Future<bool> lookupDelete(String word) async {
    lookupDeletes.add(word);
    return lookupActionResult;
  }

  @override
  Future<bool> lookupRestore(String word) async {
    lookupRestores.add(word);
    return lookupActionResult;
  }

  @override
  Future<bool> lookupLearn(String word, List<LookupKeyboard> keyboards) async {
    lookupLearns.add((word, keyboards));
    return lookupActionResult;
  }

  @override
  Future<bool> lookupAddPhrase(String word, String reading) async {
    lookupAdds.add((word, reading));
    return lookupActionResult;
  }

  @override
  Future<bool> lookupSetPinned(
    LookupKeyboard keyboard,
    String text,
    bool pinned,
  ) async {
    lookupPins.add((keyboard, text, pinned));
    return lookupActionResult;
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

SpeechSettingsData _speechData({
  bool sttEnabled = true,
  bool pillResume = false,
  bool bluetoothMic = false,
  bool remoteTyping = false,
  bool hasComputers = false,
  String otherAudio = 'off',
  bool transcribeActive = false,
  bool autoPunctuation = true,
  Map<String, bool>? punctuation,
  bool pauseSpace = false,
  bool arabicNumbers = false,
  bool corrections = false,
  String correctionsText = '',
  bool debugTools = false,
  bool debugRecord = false,
  bool xasrMissing = true,
  SpeechDownloadState? xasrDownload,
  bool refineReady = false,
  SpeechDownloadState? refineDownload,
  String? manualChoice,
  String? qwenValue,
  bool correctionSupported = true,
  bool correctionEnabled = false,
  bool correctionConfigured = true,
  bool correctionUseLocal = true,
  String correctionProvider = 'OpenAI',
  String correctionStatus = '可用',
  int correctionTimeoutMs = 600,
  String correctionBaseUrl = 'https://api.openai.com/v1',
  String correctionApiKey = 'sk-correction',
  String correctionModel = 'gpt-4o-mini',
  bool onlineConfigured = true,
  bool onlinePrefer = false,
  bool onlineUseLocal = true,
  bool onlineVolcengine = false,
  String onlineStatus = '可用',
  String onlineRoute = 'builtin',
  bool onlineHasPlugins = false,
  bool onlinePluginReady = true,
  String onlineBaseUrl = 'https://api.openai.com/v1',
  String onlineApiKey = 'sk-online',
  String onlineModel = 'whisper-1',
  String onlineAppId = '',
  String onlineBodyTemplate = '',
  String onlineTextPath = '',
  bool polishEnabled = false,
  String polishBaseUrl = 'https://api.openai.com/v1',
  String polishApiKey = 'sk-polish',
  String polishModel = 'gpt-4o-mini',
  String polishStyle = 'smooth',
}) {
  final correctionsCount = correctionsText
      .split('\n')
      .where((line) => line.trim().split(RegExp(r'\s+')).length >= 2)
      .length;
  final missingDownload = xasrDownload;
  final refineDownloadState = refineReady ? null : refineDownload;
  final needsPolling =
      missingDownload?.isDownloading == true ||
      refineDownloadState?.isDownloading == true;
  return SpeechSettingsData(
    sttEnabled: sttEnabled,
    pillResume: pillResume,
    bluetoothMic: bluetoothMic,
    remoteTyping: remoteTyping,
    hasComputers: hasComputers,
    otherAudio: otherAudio,
    otherAudioModes: const [
      SpeechOtherAudioMode(id: 'duck', label: '压低音量'),
      SpeechOtherAudioMode(id: 'pause', label: '暂停播放'),
      SpeechOtherAudioMode(id: 'off', label: '不屏蔽'),
    ],
    transcribeActive: transcribeActive,
    autoPunctuation: autoPunctuation,
    punctuation:
        punctuation ??
        const {
          'comma': true,
          'period': true,
          'question': true,
          'trailing': true,
        },
    pauseSpace: pauseSpace,
    arabicNumbers: arabicNumbers,
    corrections: SpeechCorrectionsData(
      enabled: corrections,
      text: correctionsText,
      count: correctionsCount,
    ),
    debugTools: debugTools,
    debugRecord: debugRecord,
    models: SpeechModelsData(
      languages: [
        SpeechLanguageModelRow(
          id: 'zh',
          name: '中文',
          planSummary: '边说边出字，每次停顿后再认一遍',
          autoDetail: '现在是 边说边出字',
          manualChoice: manualChoice,
          choices: const [
            SpeechModelChoice(
              id: 'paraformer:sensevoice',
              label: '边说边出字 → 停顿后校正',
              numbers: '错字率 2.1%',
              downloaded: true,
            ),
            SpeechModelChoice(
              id: 'sensevoice',
              label: '停顿后校正',
              numbers: '错字率 2.5%',
              downloaded: true,
            ),
          ],
          missingPacks: xasrMissing
              ? [
                  SpeechPackRow(
                    id: 'xasr',
                    name: '中文定稿更准',
                    sizeLabel: '136 MB',
                    download: missingDownload,
                  ),
                ]
              : const [],
        ),
      ],
      refineReady: refineReady,
      refineDownload: refineDownloadState,
      qwenRows: [
        SpeechQwenRow(
          scenarioId: 'file',
          title: '录音转文字的千问再听',
          value: qwenValue,
          offNumbers: '错字率 3.0%',
          onNumbers: '错字率 1.8%',
          ready: refineReady,
        ),
      ],
      needsPolling: needsPolling,
    ),
    onlineCorrection: SpeechOnlineCorrectionData(
      supported: correctionSupported,
      enabled: correctionEnabled,
      configured: correctionConfigured,
      useLocal: correctionUseLocal,
      providerLabel: correctionProvider,
      status: correctionConfigured ? correctionStatus : '未配置',
      timeoutMs: correctionTimeoutMs,
      timeouts: const [200, 600, 1000],
      presets: const [
        SpeechApiPreset(
          name: 'OpenAI',
          url: 'https://api.openai.com/v1',
          model: 'gpt-4o-mini',
        ),
        SpeechApiPreset(
          name: 'DeepSeek',
          url: 'https://api.deepseek.com/v1',
          model: 'deepseek-chat',
        ),
      ],
      baseUrl: correctionBaseUrl,
      apiKey: correctionApiKey,
      model: correctionModel,
    ),
    onlineSpeech: SpeechOnlineSpeechData(
      configured: onlineConfigured,
      volcengine: onlineVolcengine,
      status: onlineConfigured ? onlineStatus : '未配置',
      preferOnline: onlinePrefer,
      useLocal: onlineUseLocal,
      route: onlineRoute,
      hasPluginRoutes: onlineHasPlugins,
      routes: [
        SpeechOnlineRoute(
          id: 'builtin',
          name: '上面填的接口',
          selected: onlineRoute == 'builtin',
          ready: onlineConfigured,
          plugin: false,
        ),
        if (onlineHasPlugins)
          SpeechOnlineRoute(
            id: 'com.example.asr',
            name: '示例语音插件',
            selected: onlineRoute == 'com.example.asr',
            ready: onlinePluginReady,
            plugin: true,
          ),
      ],
      presets: const [
        SpeechApiPreset(
          name: 'OpenAI',
          url: 'https://api.openai.com/v1',
          model: 'whisper-1',
        ),
        SpeechApiPreset(
          name: '火山引擎',
          url: 'https://openspeech.bytedance.com/api/v3/auc/bigmodel',
          model: 'volc.bigasr.auc',
        ),
        SpeechApiPreset(
          name: 'Groq',
          url: 'https://api.groq.com/openai/v1',
          model: 'whisper-large-v3',
        ),
      ],
      baseUrl: onlineBaseUrl,
      apiKey: onlineApiKey,
      model: onlineModel,
      appId: onlineAppId,
      bodyTemplate: onlineBodyTemplate,
      textPath: onlineTextPath,
    ),
    voicePolish: SpeechVoicePolishData(
      enabled: polishEnabled,
      baseUrl: polishBaseUrl,
      apiKey: polishApiKey,
      model: polishModel,
      style: polishStyle,
      styles: const [
        SpeechPolishStyle(id: 'smooth', label: '自然'),
        SpeechPolishStyle(id: 'formal', label: '正式'),
        SpeechPolishStyle(id: 'concise', label: '精简'),
        SpeechPolishStyle(id: 'colloquial', label: '口语'),
      ],
      presets: const [
        SpeechPolishPreset(
          name: 'OpenAI',
          baseUrl: 'https://api.openai.com/v1',
          model: 'gpt-4o-mini',
        ),
        SpeechPolishPreset(
          name: 'DeepSeek',
          baseUrl: 'https://api.deepseek.com/v1',
          model: 'deepseek-chat',
        ),
        SpeechPolishPreset(
          name: '通义千问',
          baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
          model: 'qwen-plus',
        ),
        SpeechPolishPreset(
          name: '智谱',
          baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
          model: 'glm-4-flash',
        ),
      ],
    ),
  );
}

LanguageRowData _copyRow(
  LanguageRowData row, {
  bool? enabled,
  bool? canToggle,
  String? selectedLabel,
  String? selectedSchemaId,
  bool clearSchema = false,
  List<LanguageLayoutChoice>? layouts,
  List<LanguageSchemeChoice>? schemes,
  LanguageStatusInfo? japanesePack,
  bool clearJapanesePack = false,
  LanguageStatusInfo? wordList,
  bool clearWordList = false,
}) {
  return LanguageRowData(
    id: row.id,
    name: row.name,
    enabled: enabled ?? row.enabled,
    canToggle: canToggle ?? row.canToggle,
    selectedLabel: selectedLabel ?? row.selectedLabel,
    selectedSchemaId: clearSchema
        ? null
        : (selectedSchemaId ?? row.selectedSchemaId),
    layouts: layouts ?? row.layouts,
    schemes: schemes ?? row.schemes,
    japanesePack: clearJapanesePack ? null : (japanesePack ?? row.japanesePack),
    wordList: clearWordList ? null : (wordList ?? row.wordList),
  );
}

LanguageSettingsData _copyLanguageData(
  LanguageSettingsData data, {
  List<LanguageRowData>? rows,
  List<LanguageRowData>? moreLanguages,
  List<UnlabeledSchemaData>? unlabeledSchemas,
  List<LanguageChoiceData>? languageChoices,
  LanguageSwitchData? languageSwitch,
  bool? needsPolling,
}) {
  return LanguageSettingsData(
    rows: rows ?? data.rows,
    moreLanguages: moreLanguages ?? data.moreLanguages,
    unlabeledSchemas: unlabeledSchemas ?? data.unlabeledSchemas,
    languageChoices: languageChoices ?? data.languageChoices,
    languageSwitch: languageSwitch ?? data.languageSwitch,
    needsPolling: needsPolling ?? data.needsPolling,
  );
}

LanguageStatusInfo _wordListReady() {
  return const LanguageStatusInfo(
    text: '中文补全词表已就绪',
    error: false,
    downloading: false,
    canDownload: false,
    buttonLabel: '下载',
    needsPolling: false,
  );
}

LanguageStatusInfo _wordListMissing() {
  return const LanguageStatusInfo(
    text: '中文补全词表未下载',
    error: false,
    downloading: false,
    canDownload: true,
    buttonLabel: '下载',
    needsPolling: false,
  );
}

LanguageStatusInfo _wordListDownloading() {
  return const LanguageStatusInfo(
    text: '正在下载中文补全词表…',
    error: false,
    downloading: true,
    canDownload: false,
    buttonLabel: '下载',
    needsPolling: true,
  );
}

LanguageStatusInfo _japanesePackMissing() {
  return const LanguageStatusInfo(
    text: '日语要先下载词库（约 18 MB）。',
    error: false,
    downloading: false,
    canDownload: true,
    buttonLabel: '下载',
    needsPolling: false,
  );
}

LanguageStatusInfo _japanesePackDownloading() {
  return const LanguageStatusInfo(
    text: '正在下载日语词库 45%…',
    error: false,
    downloading: true,
    canDownload: false,
    buttonLabel: '下载',
    needsPolling: true,
  );
}

LanguageStatusInfo _japanesePackReady() {
  return const LanguageStatusInfo(
    text: '日语词库已就绪',
    error: false,
    downloading: false,
    canDownload: false,
    buttonLabel: '重试',
    needsPolling: false,
  );
}

LanguageRowData _disabledLanguageRow(String id, String name) {
  return LanguageRowData(
    id: id,
    name: name,
    enabled: false,
    canToggle: true,
    selectedLabel: '未启用',
    selectedSchemaId: null,
    layouts: const [],
    schemes: const [],
    japanesePack: null,
    wordList: null,
  );
}

LanguageRowData _withLanguageEnabled(LanguageRowData row, bool enabled) {
  if (!enabled) {
    return _copyRow(
      row,
      enabled: false,
      selectedLabel: '未启用',
      clearSchema: true,
      layouts: const [],
      schemes: const [],
      clearJapanesePack: true,
      clearWordList: true,
    );
  }
  switch (row.id) {
    case 'zh':
      return _copyRow(
        row,
        enabled: true,
        selectedLabel: '拼音 · 26 键',
        selectedSchemaId: 'luna_pinyin',
        layouts: const [
          LanguageLayoutChoice(
            id: '26',
            name: '26 键',
            selected: true,
            unavailable: false,
            unavailableNote: '',
          ),
          LanguageLayoutChoice(
            id: '9',
            name: '九键',
            selected: false,
            unavailable: false,
            unavailableNote: '',
          ),
        ],
        schemes: const [
          LanguageSchemeChoice(
            id: 'luna_pinyin',
            label: '全拼',
            preview: 'nihao',
            selected: true,
          ),
          LanguageSchemeChoice(
            id: 'double_pinyin',
            label: '双拼',
            preview: 'niho',
            selected: false,
          ),
        ],
        wordList: _wordListReady(),
      );
    case 'ja':
      return _copyRow(
        row,
        enabled: true,
        selectedLabel: '假名 · 26 键',
        selectedSchemaId: 'japanese',
        layouts: const [
          LanguageLayoutChoice(
            id: '26',
            name: '26 键',
            selected: true,
            unavailable: false,
            unavailableNote: '',
          ),
        ],
        schemes: const [
          LanguageSchemeChoice(
            id: 'japanese',
            label: '假名',
            preview: 'nihongo',
            selected: true,
          ),
        ],
        japanesePack: _japanesePackMissing(),
        wordList: _wordListReady(),
      );
    case 'ko':
      return _copyRow(
        row,
        enabled: true,
        selectedLabel: '直接输入 · 26 键',
        selectedSchemaId: 'korean',
        layouts: const [
          LanguageLayoutChoice(
            id: '26',
            name: '26 键',
            selected: true,
            unavailable: false,
            unavailableNote: '',
          ),
        ],
        schemes: const [
          LanguageSchemeChoice(
            id: 'korean',
            label: '韩语',
            preview: 'annyeong',
            selected: true,
          ),
        ],
        wordList: _wordListReady(),
      );
    default:
      return _copyRow(row, enabled: true);
  }
}

LanguageSettingsData _languageData({
  bool japaneseEnabled = false,
  bool koreanEnabled = false,
  bool needsPolling = false,
  bool cycle = false,
  String? pairFirstId = 'zh',
  String pairPartnerId = 'en',
  bool noNativeLanguages = false,
  LanguageStatusInfo? japanesePack,
  LanguageStatusInfo? chineseWordList,
  List<UnlabeledSchemaData>? unlabeledSchemas,
}) {
  final zh = _withLanguageEnabled(_disabledLanguageRow('zh', '中文'), true);
  final zhRow = _copyRow(zh, wordList: chineseWordList ?? _wordListReady());
  const en = LanguageRowData(
    id: 'en',
    name: '英文',
    enabled: true,
    canToggle: false,
    selectedLabel: '直接输入 · 26 键',
    selectedSchemaId: 'english',
    layouts: [
      LanguageLayoutChoice(
        id: '26',
        name: '26 键',
        selected: true,
        unavailable: false,
        unavailableNote: '',
      ),
    ],
    schemes: [
      LanguageSchemeChoice(
        id: 'english',
        label: '英文',
        preview: 'hello',
        selected: true,
      ),
    ],
    japanesePack: null,
    wordList: null,
  );
  var ja = _disabledLanguageRow('ja', '日语');
  if (japaneseEnabled) {
    ja = _withLanguageEnabled(ja, true);
    if (japanesePack != null) ja = _copyRow(ja, japanesePack: japanesePack);
  }
  final rows = <LanguageRowData>[zhRow, en, ja];
  final more = <LanguageRowData>[];
  if (koreanEnabled) {
    rows.add(_withLanguageEnabled(_disabledLanguageRow('ko', '韩语'), true));
  } else {
    more.add(_disabledLanguageRow('ko', '韩语'));
  }
  final switchData = LanguageSwitchData(
    pairMode: !cycle,
    cycleMode: cycle,
    summary: cycle
        ? '按已启用语言顺序循环切换'
        : '${pairFirstId == null
              ? '当前语言'
              : pairFirstId == 'zh'
              ? '中文'
              : pairFirstId == 'ja'
              ? '日语'
              : '当前语言'} ↔ ${pairPartnerId == 'zh'
              ? '中文'
              : pairPartnerId == 'ja'
              ? '日语'
              : '英文'}',
    hint: pairFirstId == null
        ? '点语言键切换，长按打开语言列表。从列表换到韩语这类字母语言后，点语言键回到排第一的语言'
        : '点语言键切换，长按打开语言列表',
    pairFirstId: pairFirstId,
    pairPartnerId: pairPartnerId,
    firstChoices: [
      LanguageSwitchChoice(
        id: null,
        name: '当前语言',
        selected: pairFirstId == null,
      ),
      LanguageSwitchChoice(id: 'zh', name: '中文', selected: pairFirstId == 'zh'),
      if (japaneseEnabled)
        LanguageSwitchChoice(
          id: 'ja',
          name: '日语',
          selected: pairFirstId == 'ja',
        ),
    ],
    partnerChoices: [
      LanguageSwitchChoice(
        id: 'en',
        name: '英文',
        selected: pairPartnerId == 'en',
      ),
      if (pairFirstId != null && pairFirstId != 'zh')
        LanguageSwitchChoice(
          id: 'zh',
          name: '中文',
          selected: pairPartnerId == 'zh',
        ),
    ],
    noNativeLanguages: noNativeLanguages,
  );
  return LanguageSettingsData(
    rows: rows,
    moreLanguages: more,
    unlabeledSchemas:
        unlabeledSchemas ??
        const [
          UnlabeledSchemaData(
            schemaId: 'custom_shuangpin',
            name: '自定义双拼',
            status: '中文(自动)',
            languageId: 'zh',
            languageChosen: false,
          ),
        ],
    languageChoices: const [
      LanguageChoiceData(id: 'zh', name: '中文'),
      LanguageChoiceData(id: 'ja', name: '日语'),
    ],
    languageSwitch: switchData,
    needsPolling: needsPolling,
  );
}

DictionaryPhrasesData _dictionaryPhrasesData() => const DictionaryPhrasesData(
  entries: [
    DictionaryPhraseEntry(
      word: '你好',
      shownWord: '你好',
      typedWord: '你好',
      code: 'nh',
      weight: 10,
    ),
    DictionaryPhraseEntry(
      word: '世界',
      shownWord: '世界',
      typedWord: '世界',
      code: 'sj',
      weight: 5,
    ),
  ],
  pinRows: [
    DictionaryPinRow(
      word: '你好',
      shownWord: '你好',
      codes: ['nh'],
      place: 1,
      group: '中文九键',
      detail: '中文九键 · 第 1 位',
      pins: [
        DictionaryPin(code: 'nh', word: '你好', place: 1, schema: 't9'),
      ],
    ),
    DictionaryPinRow(
      word: '世界',
      shownWord: '世界',
      codes: ['sj'],
      place: 2,
      group: '我的短语',
      detail: '我的短语 · 第 2 位',
      pins: [
        DictionaryPin(code: 'sj', word: '世界', place: 2, schema: 'luna'),
      ],
    ),
  ],
  pinGroups: ['我的短语', '中文九键', '中文14键'],
  currentPinGroup: '中文九键',
);

CellDictionaryData _cellDictionaryData() {
  return CellDictionaryData(
    dictionaries: const CellDictionaryStateData(
      installed: [
        InstalledCellDictionary(
          id: 'p1',
          name: '常用词',
          category: '中文',
          count: 10000,
          skipped: 0,
          sourceUrl: 'https://example.com/p1',
          sha256: 'sha1',
          english: 100,
          stroke: 50,
          annotated: 10,
          known: 9000,
          readingsChecked: true,
          weightsKept: true,
          weightFormat: 1,
        ),
        InstalledCellDictionary(
          id: 'b1',
          name: '内置词',
          category: '内置',
          count: 2000,
          skipped: 0,
          sourceUrl: 'https://example.com/b1',
          sha256: 'sha2',
          english: 0,
          stroke: 0,
          annotated: 0,
          known: 1900,
          readingsChecked: true,
          weightsKept: false,
          weightFormat: 2,
        ),
      ],
      selected: {'p1'},
      applied: {'p1'},
      selectedEnglish: false,
      appliedEnglish: false,
      pending: false,
    ),
    autoUpdate: false,
    builtins: const [
      BuiltinCellDictionary(
        id: 'b1',
        name: '内置词',
        category: '内置',
        sourceUrl: 'https://example.com/b1',
        defaultOn: true,
      ),
    ],
    offers: const [
      CellDictionaryOffer(
        id: 'o1',
        sourceId: 1,
        name: '成语词库',
        category: '中文',
        entryCount: 20000,
        downloadBytes: 1024000,
        sourceUrl: 'https://example.com/o1',
        aliases: 'idiom',
      ),
    ],
    exportFormats: const [
      DictionaryExportFormatOption(
        name: 'ZIME',
        label: 'ZIME 文本',
        note: '每行一个词和拼音',
        extension: 'txt',
      ),
      DictionaryExportFormatOption(
        name: 'Rime',
        label: 'Rime 词典',
        note: '每行词、拼音和权重',
        extension: 'dict.yaml',
      ),
    ],
    sourceUrl: 'https://example.com/dicts',
    costCurve: DictionaryCostCurve.desktop,
  );
}

CellDictionaryData _cellDictionaryDataWithCount(int count) {
  final base = _cellDictionaryData();
  final state = base.dictionaries;
  final pack = state.installed.first;
  return CellDictionaryData(
    dictionaries: CellDictionaryStateData(
      installed: [
        InstalledCellDictionary(
          id: pack.id,
          name: pack.name,
          category: pack.category,
          count: count,
          skipped: pack.skipped,
          sourceUrl: pack.sourceUrl,
          sha256: pack.sha256,
          english: pack.english,
          stroke: pack.stroke,
          annotated: pack.annotated,
          known: pack.known,
          readingsChecked: pack.readingsChecked,
          weightsKept: pack.weightsKept,
          weightFormat: pack.weightFormat,
        ),
        ...state.installed.skip(1),
      ],
      selected: state.selected,
      applied: state.applied,
      selectedEnglish: state.selectedEnglish,
      appliedEnglish: state.appliedEnglish,
      pending: state.pending,
    ),
    autoUpdate: base.autoUpdate,
    builtins: base.builtins,
    offers: base.offers,
    exportFormats: base.exportFormats,
    sourceUrl: base.sourceUrl,
    costCurve: base.costCurve,
  );
}

LookupResponse _lookupResponse() => const LookupResponse(
  word: WordLookupData(
    word: '你好',
    reading: 'ni hao',
    readingGuessed: false,
    sources: [LookupSource(name: '内置词库', detail: '权重 120')],
    builtInWeight: 120,
    inPhrases: false,
    learned: true,
    deleted: false,
    unlisted: false,
    ranks: '九键 第 1 · 全拼 第 2',
    keyboards: [
      LookupKeyboard(label: '九键', schemaId: 't9', code: 'nh'),
      LookupKeyboard(label: '全拼', schemaId: 'luna', code: 'ni hao'),
    ],
    candidates: [
      [
        LookupCandidate(
          text: '你好',
          rank: 1,
          weight: 120,
          single: false,
          builtIn: true,
          imported: false,
          phrase: false,
          learned: true,
          pinned: false,
          deleted: false,
        ),
        LookupCandidate(
          text: '你号',
          rank: 2,
          weight: 80,
          single: false,
          builtIn: false,
          imported: true,
          phrase: true,
          learned: false,
          pinned: false,
          deleted: true,
        ),
      ],
      [
        LookupCandidate(
          text: '你好',
          rank: 2,
          weight: 100,
          single: false,
          builtIn: true,
          imported: false,
          phrase: false,
          learned: false,
          pinned: true,
          deleted: false,
        ),
      ],
    ],
  ),
  japanese: null,
  error: false,
);

LookupResponse _japaneseLookupResponse() => const LookupResponse(
  word: null,
  japanese: JapaneseLookupData(
    query: '日本',
    exactReading: 'にほん/にっぽん',
    hasContent: true,
    readingMatches: [
      JapaneseRelatedWord(surface: '日本', reading: 'にほん'),
    ],
    prefixMatches: [
      JapaneseRelatedWord(surface: '日本語', reading: 'にほんご'),
    ],
    suffixMatches: [
      JapaneseRelatedWord(surface: '訪日', reading: 'ほうにち'),
    ],
    kanjiEntries: [
      JapaneseKanjiEntry(
        kanji: '日',
        onReadings: 'ニチ、ジツ',
        kunReadings: 'ひ、か',
        strokes: 4,
        jlpt: 'N5',
        meaning: '太阳、日子',
      ),
    ],
  ),
  error: false,
);

LookupResponse _unlistedLookupResponse() => const LookupResponse(
  word: WordLookupData(
    word: '测试',
    reading: 'ce shi',
    readingGuessed: true,
    sources: [],
    builtInWeight: null,
    inPhrases: false,
    learned: false,
    deleted: false,
    unlisted: true,
    ranks: '',
    keyboards: [
      LookupKeyboard(label: '九键', schemaId: 't9', code: 'cs'),
    ],
    candidates: [[]],
  ),
  japanese: null,
  error: false,
);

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

  testWidgets('renders eight primary entries with live status', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    expect(find.text('已启用 · 当前主题：莱茵金属'), findsOneWidget);
    for (final title in const [
      '跨端同步与快传',
      '输入与方案',
      '键盘与手感',
      '主题与外观',
      '语音与 AI 润色',
      '词库与短语',
      '输入统计与热力图',
      '关于 ZIME',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('局域网同步 · 192.168.1.8:18740'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
    for (final removed in const [
      '方案市场',
      '插件',
      '手写',
      '物理键盘',
      '性能与省电',
      '备份与恢复',
      '高级设置',
    ]) {
      expect(find.text(removed), findsNothing);
    }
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
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '打字统计',
    );
    expect(toggle, findsOneWidget);
    expect(tester.widget<RheinmetallSwitch>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(host.typingStatsWrites, [false]);
    expect(tester.widget<RheinmetallSwitch>(toggle).value, isFalse);
    expect(host.openedRoutes, isEmpty);

    await tester.tap(find.text('输入统计与热力图'));
    await tester.pumpAndSettle();
    expect(host.openedRoutes, isEmpty);
    expect(find.text('ZIME // TYPING STATS'), findsOneWidget);
  });

  testWidgets('typing stats page renders all cards and toggles recording', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('输入统计与热力图'));
    await tester.pumpAndSettle();

    expect(find.text('ZIME // TYPING STATS'), findsOneWidget);
    expect(find.text('1,234'), findsOneWidget);
    expect(find.text('📝 笔耕不辍'), findsOneWidget);
    expect(find.text('距「下笔千言」还差 8.8 万 字'), findsOneWidget);
    expect(find.text('500'), findsOneWidget);
    expect(find.text('速度 字/分'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('最快 字/分'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('连续天数'), findsOneWidget);
    expect(find.text('1.2 万'), findsOneWidget);
    expect(find.text('累计字数'), findsOneWidget);

    expect(find.text('单日最高 1,500 字'), findsOneWidget);
    await tester.tap(find.text('全年'));
    await tester.pump();
    expect(find.text('近一年活跃 4 天'), findsOneWidget);
    await tester.tap(find.text('近 30 天'));
    await tester.pump();
    expect(find.text('单日最高 1,500 字'), findsOneWidget);

    await _scrollTo(tester, find.text('高峰 21:00–22:00'));
    await _scrollTo(tester, find.text('九键 42%'));
    expect(find.text('1.1'), findsOneWidget);
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('800 字'), findsOneWidget);
    expect(find.text('500 字'), findsOneWidget);
    expect(find.text('整段上屏（不算字数）'), findsOneWidget);
    expect(find.text('1,600 字'), findsOneWidget);
    expect(find.text('全拼 28%'), findsOneWidget);
    expect(find.text('双拼 14%'), findsOneWidget);
    expect(find.text('英文 7%'), findsOneWidget);
    expect(find.text('语音 4%'), findsOneWidget);
    expect(find.text('手写 2%'), findsOneWidget);
    expect(find.text('其他 0%'), findsNothing);

    await _scrollTo(tester, find.text('中文 · 九键'));
    expect(find.text('55 字/分'), findsOneWidget);
    expect(find.text('9,000 字 · 使用 12 天'), findsOneWidget);
    expect(find.text('英文 · 全键盘'), findsOneWidget);
    expect(find.textContaining('速度：只算按键打出的字'), findsOneWidget);

    await _scrollTo(tester, find.text('分享文字'));
    await tester.tap(find.text('分享文字'));
    await tester.pump();
    expect(host.typingStatsTextShares, 1);
    await tester.tap(find.text('分享图片'));
    await tester.pump();
    expect(host.typingStatsCardShares, hasLength(1));
    final colors = host.typingStatsCardShares.single;
    expect(colors.$1, isNot(0));
    expect(colors.$1, isNot(colors.$2));

    await _scrollTo(tester, find.text('常见误触：w→q　a→s'));
    expect(find.text('错键 · 漏键 · 多键 · 颠倒'), findsOneWidget);
    expect(find.text('12 次'), findsOneWidget);
    expect(find.text('6 · 3 · 2 · 1'), findsOneWidget);
    expect(find.text('删除键占比'), findsOneWidget);
    expect(find.text('10%'), findsOneWidget);

    await _scrollTo(tester, find.text('1 小时 2 分钟'));
    expect(find.text('6,000'), findsOneWidget);
    expect(find.text('折合 800 字作文'), findsOneWidget);
    expect(find.text('15 篇'), findsOneWidget);

    await _scrollTo(tester, find.text('记录打字统计'));
    expect(find.text('关闭后停止计数，已有数据保留'), findsOneWidget);
    expect(find.text('每键一次轻量计数，开销可忽略。'), findsOneWidget);
    final toggle = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '记录打字统计',
    );
    expect(tester.widget<RheinmetallSwitch>(toggle).value, isTrue);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(host.typingStatsWrites, [false]);
    expect(tester.widget<RheinmetallSwitch>(toggle).value, isFalse);

    await _scrollTo(tester, find.textContaining('只在本机计数，不记录输入内容'));
    expect(
      find.text(
        '只在本机计数，不记录输入内容，不联网。密码框和无痕模式不计数。卸载重装前在「备份与恢复」导出备份，统计会一起带走，恢复时合并。',
      ),
      findsOneWidget,
    );
  });

  testWidgets('typing stats page handles empty stats', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.typingStatsData = _typingStatsEmpty();
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('输入统计与热力图'));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('暂无数据。按语言、方案、布局分别统计。'));
    expect(find.text('分享文字'), findsNothing);
    expect(find.text('分享图片'), findsNothing);

    await _scrollTo(tester, find.text('平均码长'));
    expect(find.text('整段上屏（不算字数）'), findsNothing);
    expect(find.text('—'), findsWidgets);

    await _scrollTo(tester, find.text('暂无误触记录。26 键、双拼选用纠错候选后显示。'));
    expect(find.textContaining('常见误触'), findsNothing);
  });

  testWidgets('search filters entries and opens native routes', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview(imeEnabled: false));
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '词库');
    await tester.pump();

    expect(find.text('搜索结果'), findsOneWidget);
    expect(find.text('词库与短语'), findsOneWidget);
    expect(find.text('高级设置'), findsNothing);

    await tester.tap(find.text('词库与短语').last);
    await tester.pumpAndSettle();
    expect(host.openedRoutes, isEmpty);
    expect(find.text('我的短语'), findsWidgets);
  });

  testWidgets('dictionary phrase tab edits, searches and manages pins', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openDictionaryPage(tester, host);

    expect(find.text('词库'), findsWidgets);
    expect(find.text('贡献'), findsOneWidget);
    expect(find.text('搜索短语或编码'), findsOneWidget);
    expect(find.text('你好'), findsWidgets);
    expect(find.text('世界'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('没有找到'), findsOneWidget);
    expect(find.text('这一组没有固定的词'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();

    await tester.tap(find.byTooltip('添加短语'));
    await tester.pumpAndSettle();
    expect(find.text('添加短语'), findsOneWidget);
    expect(find.text('编码，例如 dz'), findsOneWidget);
    expect(find.text('排序(可不填，数字大的在前)'), findsOneWidget);
    expect(find.text('固定在第几位(可不填，1–27)'), findsOneWidget);
    final sheetFields = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(TextField),
    );
    expect(sheetFields, findsNWidgets(4));
    final saveButton = find.widgetWithText(FilledButton, '保存');
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);
    await tester.enterText(sheetFields.at(0), '短语新');
    await tester.enterText(sheetFields.at(1), 'dx');
    await tester.enterText(sheetFields.at(2), '7');
    await tester.enterText(sheetFields.at(3), '3');
    await tester.pump();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(host.phraseAdds, [('短语新', 'dx', 7, 3)]);
    expect(find.text('短语新'), findsOneWidget);

    await tester.tap(find.text('你好').first);
    await tester.pumpAndSettle();
    expect(find.text('编辑短语'), findsOneWidget);
    final editFields = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(editFields.at(0)).controller!.text, '你好');
    expect(tester.widget<TextField>(editFields.at(1)).controller!.text, 'nh');
    expect(tester.widget<TextField>(editFields.at(2)).controller!.text, '10');
    expect(tester.widget<TextField>(editFields.at(3)).controller!.text, '1');
    await tester.enterText(editFields.at(0), '你好呀');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(host.phraseUpdates, [(0, '你好呀', 'nh', 10, 1)]);
    expect(find.text('你好呀'), findsWidgets);

    await tester.tap(find.byTooltip('删除世界'));
    await tester.pumpAndSettle();
    expect(host.phraseDeletes, [1]);
    expect(find.text('世界'), findsOneWidget);

    host.phraseImportMessage = '已导入 1 条短语';
    await tester.tap(find.byKey(const ValueKey('phrase-import')));
    await tester.pumpAndSettle();
    expect(host.phraseImportCalls, 1);
    expect(find.text('已导入 1 条短语'), findsOneWidget);
    host.phraseExportMessage = '已导出短语';
    await tester.tap(find.byKey(const ValueKey('phrase-export')));
    await tester.pumpAndSettle();
    expect(host.phraseExportCalls, 1);
    expect(find.text('已导出短语'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pin-filter-当前方案')));
    await tester.pump();
    expect(find.text('中文九键 · 第 1 位'), findsOneWidget);
    expect(find.text('我的短语 · 第 2 位'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('pin-filter-我的短语')));
    await tester.pump();
    expect(find.text('我的短语 · 第 2 位'), findsOneWidget);
    expect(find.text('中文九键 · 第 1 位'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('pin-filter-当前方案')));
    await tester.pump();
    await _scrollPageTo(tester, find.text('中文九键 · 第 1 位'));
    await tester.tap(find.text('取消固定'));
    await tester.pumpAndSettle();
    expect(host.phraseUnpins, hasLength(1));
    expect(host.phraseUnpins.single.single.word, '你好');
    expect(find.text('中文九键 · 第 1 位'), findsNothing);
    expect(find.text('这一组没有固定的词'), findsOneWidget);
  });

  testWidgets('dictionary phrase tab retries failed load', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.phraseLoadError = true;
    await _openDictionaryPage(tester, host);
    expect(find.text('加载短语失败'), findsOneWidget);
    host.phraseLoadError = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('短语新'), findsNothing);
    expect(find.text('你好'), findsWidgets);
  });

  testWidgets('cell dictionary tab toggles, applies, downloads and removes', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openDictionaryPage(tester, host);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-1')));
    await tester.pumpAndSettle();

    expect(find.text('常用词'), findsOneWidget);
    expect(find.text('内置词'), findsOneWidget);
    expect(find.text('成语词库'), findsOneWidget);
    expect(find.text('约 1 万词 · 最多慢 2.8%'), findsOneWidget);
    expect(
      _keyText(tester, 'cell-dictionary-total-cost'),
      '开着 1 个词库，约 1 万词，打字最多慢 2.8%',
    );
    expect(find.text('应用更改'), findsNothing);

    await tester.tap(find.byTooltip('常用词的更多操作'));
    await tester.pumpAndSettle();
    expect(find.text('删除前请关闭词库并应用更改'), findsOneWidget);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('内置词的更多操作'));
    await tester.pumpAndSettle();
    expect(find.text('内置词库，可关闭'), findsOneWidget);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    final p1Switch = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '启用常用词',
    );
    expect(tester.widget<RheinmetallSwitch>(p1Switch).value, isTrue);
    await tester.tap(p1Switch);
    await tester.pumpAndSettle();
    expect(host.cellSelects, [('p1', false)]);
    expect(find.text('约 1 万词 · 最多慢 2.8% · 应用后生效'), findsOneWidget);
    expect(find.text('应用更改'), findsOneWidget);

    await tester.tap(find.text('应用更改'));
    await tester.pumpAndSettle();
    expect(host.cellApplies, 1);
    expect(find.text('已应用词库'), findsOneWidget);
    expect(find.text('应用更改'), findsNothing);
    expect(find.text('约 1 万词 · 最多慢 2.8% · 应用后生效'), findsNothing);

    await tester.tap(find.text('下载'));
    await tester.pumpAndSettle();
    expect(host.cellDownloads, ['o1']);
    expect(find.text('已导入「成语词库」'), findsOneWidget);
    expect(
      _keyText(tester, 'cell-dictionary-total-cost'),
      '开着 1 个词库，约 2 万词，打字最多慢 5.6%，偏慢',
    );
    expect(find.text('应用更改'), findsOneWidget);

    await tester.tap(find.byTooltip('常用词的更多操作'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除词库'));
    await tester.pumpAndSettle();
    expect(host.cellRemoves, ['p1']);
    expect(find.text('常用词'), findsNothing);
    expect(find.text('已删除词库'), findsOneWidget);
  });

  testWidgets('cell dictionary confirms heavy apply selection', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.cellDictionaryData = _cellDictionaryDataWithCount(250000);
    await _openDictionaryPage(tester, host);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-1')));
    await tester.pumpAndSettle();

    final englishSwitch = find.descendant(
      of: find.ancestor(
        of: find.text('分类词库英文候选'),
        matching: find.byType(RheinmetallSettingRow),
      ),
      matching: find.byType(RheinmetallSwitch),
    );
    await _scrollPageTo(tester, find.text('分类词库英文候选'));
    await tester.tap(englishSwitch);
    await tester.pumpAndSettle();
    expect(host.cellEnglishWrites, [true]);
    expect(
      _keyText(tester, 'cell-dictionary-total-cost'),
      '开着 1 个词库，约 25 万词，打字最多慢 35%，会明显卡顿',
    );

    await tester.tap(find.text('应用更改'));
    await tester.pumpAndSettle();
    expect(find.text('词库较多'), findsOneWidget);
    expect(
      find.text('开启的词库共约 25 万词，打字最多慢 35%，候选里也会多一些不常用的词。仍要应用吗？'),
      findsOneWidget,
    );
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(host.cellApplies, 0);

    await tester.tap(find.text('应用更改'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('仍然应用'));
    await tester.pumpAndSettle();
    expect(host.cellApplies, 1);
    expect(find.text('应用更改'), findsNothing);
  });

  testWidgets('cell dictionary settings, guide, export and source failure', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openDictionaryPage(tester, host);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-1')));
    await tester.pumpAndSettle();

    await _scrollPageTo(tester, find.text('自动更新词库'));
    final autoSwitch = find.descendant(
      of: find.ancestor(
        of: find.text('自动更新词库'),
        matching: find.byType(RheinmetallSettingRow),
      ),
      matching: find.byType(RheinmetallSwitch),
    );
    await tester.tap(autoSwitch);
    await tester.pumpAndSettle();
    expect(host.cellAutoUpdateWrites, [true]);

    final englishSwitch = find.descendant(
      of: find.ancestor(
        of: find.text('分类词库英文候选'),
        matching: find.byType(RheinmetallSettingRow),
      ),
      matching: find.byType(RheinmetallSwitch),
    );
    await tester.tap(englishSwitch);
    await tester.pumpAndSettle();
    expect(host.cellEnglishWrites, [true]);

    await _scrollPageTo(tester, find.text('检查内置词库更新'));
    await tester.tap(find.text('检查内置词库更新'));
    await tester.pumpAndSettle();
    expect(host.cellCheckUpdates, 1);
    expect(find.text('词库已是最新版本'), findsOneWidget);

    await _scrollPageTo(tester, find.text('格式与示例'));
    await tester.tap(find.text('格式与示例'));
    await tester.pumpAndSettle();
    expect(find.text('怎么导入'), findsOneWidget);
    expect(find.text('支持的格式'), findsOneWidget);
    expect(find.text('限制'), findsOneWidget);
    await tester.tap(find.text('选择文件导入'));
    await tester.pumpAndSettle();
    expect(host.cellImports, 1);
    expect(find.text('词库已是最新版本'), findsOneWidget);

    await _scrollPageTo(
      tester,
      find.byKey(const ValueKey('cell-dictionary-export')),
    );
    await tester.tap(find.byKey(const ValueKey('cell-dictionary-export')));
    await tester.pumpAndSettle();
    expect(find.text('导出词库'), findsOneWidget);
    expect(find.text('导出哪些词'), findsOneWidget);
    expect(find.text('导出成'), findsOneWidget);
    expect(find.text('我学到的词'), findsOneWidget);
    expect(
      find.text('只导出两个字以上、带拼音的词；英文词只在「文本」和「Rime 词典」里。'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('dictionary-export-source:p1')));
    await tester.tap(find.byKey(const ValueKey('dictionary-export-format:Rime')));
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('导出'),
      ),
    );
    await tester.pumpAndSettle();
    expect(host.cellExports, [('p1', '常用词', 'Rime')]);
    expect(find.text('词库已是最新版本'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cell-dictionary-export')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('取消'),
      ),
    );
    await tester.pumpAndSettle();
    expect(host.cellExports, hasLength(1));

    host.openExternalUrlFails = true;
    await _scrollPageTo(tester, find.byTooltip('内置词的更多操作'));
    await tester.tap(find.byTooltip('内置词的更多操作'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('查看来源'));
    await tester.pumpAndSettle();
    expect(host.externalUrls, ['https://example.com/b1']);
    expect(find.text('无法打开浏览器'), findsOneWidget);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    expect(find.text('无法打开浏览器'), findsNothing);
  });

  testWidgets('cell dictionary tab search and load retry', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.cellDictionaryLoadError = true;
    await _openDictionaryPage(tester, host);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-1')));
    await tester.pumpAndSettle();
    expect(find.text('加载词库失败'), findsOneWidget);

    host.cellDictionaryLoadError = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('常用词'), findsOneWidget);

    final searchField = find.byType(TextField).first;
    await tester.enterText(searchField, 'idiom');
    await tester.pump();
    expect(find.text('成语词库'), findsOneWidget);
    expect(find.text('常用词'), findsNothing);
    await tester.enterText(searchField, 'zzz');
    await tester.pump();
    expect(find.text('没有找到词库'), findsOneWidget);
  });

  testWidgets('deleted candidates tab searches, restores and reports errors', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openDictionaryPage(tester, host);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-2')));
    await tester.pumpAndSettle();

    expect(find.text('搜索已删除的字词'), findsOneWidget);
    expect(find.text('旧词'), findsOneWidget);
    expect(find.text('旧句'), findsOneWidget);
    expect(find.text('九键'), findsOneWidget);
    expect(find.text('全部键盘'), findsOneWidget);

    final searchField = find.byType(TextField).first;
    await tester.enterText(searchField, '旧词');
    await tester.pump();
    expect(find.text('旧词'), findsWidgets);
    expect(find.text('旧句'), findsNothing);

    await tester.tap(find.text('放回'));
    await tester.pumpAndSettle();
    expect(host.restoreDeletedWrites, ['旧词']);
    expect(find.text('没有找到'), findsOneWidget);

    await tester.enterText(searchField, '');
    await tester.pump();
    expect(find.text('旧词'), findsNothing);
    expect(find.text('旧句'), findsOneWidget);

    host.restoreDeletedResult = false;
    await tester.tap(find.text('放回'));
    await tester.pumpAndSettle();
    expect(host.restoreDeletedWrites, ['旧词', '旧句']);
    expect(find.text('恢复失败，请重试'), findsOneWidget);
    expect(find.text('旧句'), findsOneWidget);
  });

  testWidgets('deleted candidates tab shows empty and load failure states', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final emptyHost = _FakeSettingsHost(_overview());
    emptyHost.deletedCandidates = const [];
    await _openDictionaryPage(tester, emptyHost);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-2')));
    await tester.pumpAndSettle();
    expect(find.text('没有删掉的候选'), findsOneWidget);

    final errorHost = _FakeSettingsHost(_overview());
    errorHost.deletedLoadError = true;
    await _openDictionaryPage(tester, errorHost);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-2')));
    await tester.pumpAndSettle();
    expect(find.text('暂时读不到，请稍后再试'), findsOneWidget);
  });

  testWidgets('lookup tab debounces search and runs word and candidate actions', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openDictionaryPage(tester, host);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-3')));
    await tester.pumpAndSettle();

    expect(find.text('已删除的字词'), findsOneWidget);
    expect(find.text('旧词'), findsOneWidget);
    final searchField = find.descendant(
      of: find.byKey(const ValueKey('lookup-search')),
      matching: find.byType(TextField),
    );
    await tester.enterText(searchField, '你好');
    await tester.pump(const Duration(milliseconds: 299));
    expect(host.lookupCalls, isEmpty);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pumpAndSettle();
    expect(host.lookupCalls, [('你好', null)]);

    final wordCard = find.byKey(const ValueKey('lookup-word-card'));
    expect(wordCard, findsOneWidget);
    expect(
      find.descendant(of: wordCard, matching: find.text('你好')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: wordCard, matching: find.text('ni hao')),
      findsOneWidget,
    );
    expect(find.text('内置词库'), findsOneWidget);
    expect(find.text('权重 120'), findsOneWidget);
    expect(find.text('学到的词'), findsOneWidget);
    expect(find.text('九键 第 1 · 全拼 第 2'), findsOneWidget);
    expect(
      find.text('删除会在所有键盘隐藏该字词；若只想换掉首选，可点下方目标字选「固定在第一」'),
      findsOneWidget,
    );

    expect(find.text('候选'), findsOneWidget);
    expect(find.text('nh'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lookup-candidate-你好')));
    await tester.pumpAndSettle();
    final actions = find.byKey(const ValueKey('lookup-actions'));
    expect(actions, findsOneWidget);
    expect(
      find.descendant(of: actions, matching: find.text('固定在第一')),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: actions, matching: find.text('固定在第一')),
    );
    await tester.pumpAndSettle();
    expect(host.lookupPins, hasLength(1));
    expect(host.lookupPins.single.$1.schemaId, 't9');
    expect(host.lookupPins.single.$2, '你好');
    expect(host.lookupPins.single.$3, isTrue);

    await tester.tap(find.byKey(const ValueKey('lookup-candidate-你号')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('lookup-actions')),
        matching: find.text('恢复'),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('lookup-actions')),
        matching: find.text('恢复'),
      ),
    );
    await tester.pumpAndSettle();
    expect(host.lookupRestores, ['你号']);
    expect(find.text('已恢复「你号」'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('lookup-word-card')),
        matching: find.text('加入短语'),
      ),
    );
    await tester.pumpAndSettle();
    expect(host.lookupAdds, [('你好', 'ni hao')]);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('lookup-word-card')),
        matching: find.widgetWithText(OutlinedButton, '删除'),
      ),
    );
    await tester.pumpAndSettle();
    expect(host.lookupDeletes, ['你好']);
    expect(find.text('已加入删除列表；清空搜索框或切到「删掉的候选」可随时恢复'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('lookup-keyboard-1')));
    await tester.pumpAndSettle();
    expect(find.text('ni hao'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('lookup-candidate-你好')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('lookup-actions')),
        matching: find.text('取消固定'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('lookup tab renders Japanese card, copies and filters words', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.lookupResponse = _japaneseLookupResponse();
    await _openDictionaryPage(tester, host);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-3')));
    await tester.pumpAndSettle();

    final searchField = find.descendant(
      of: find.byKey(const ValueKey('lookup-search')),
      matching: find.byType(TextField),
    );
    Map<Object?, Object?>? clipboard;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = Map<Object?, Object?>.from(call.arguments as Map);
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });
    await tester.enterText(searchField, '日本');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    final card = find.byKey(const ValueKey('lookup-japanese-card'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('日语词典')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('にほん/にっぽん')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('汉字信息')),
      findsOneWidget,
    );
    expect(find.descendant(of: card, matching: find.text('日')), findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('4画')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('N5')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('音读：ニチ、ジツ')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('训读：ひ、か')),
      findsOneWidget,
    );
    expect(find.text('日本語'), findsOneWidget);
    expect(find.text('訪日'), findsOneWidget);

    await tester.tap(
      find.descendant(of: card, matching: find.text('开头')),
    );
    await tester.pump();
    expect(find.text('日本語'), findsOneWidget);
    expect(find.text('訪日'), findsNothing);

    await tester.tap(
      find.descendant(of: card, matching: find.text('复制读音')),
    );
    await tester.pumpAndSettle();
    expect(clipboard?['text'], 'にほん');
    expect(find.text('已复制「にほん」'), findsOneWidget);
  });

  testWidgets('lookup tab edits unlisted reading and reports lookup errors', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.lookupResponse = _unlistedLookupResponse();
    await _openDictionaryPage(tester, host);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-3')));
    await tester.pumpAndSettle();

    final searchField = find.descendant(
      of: find.byKey(const ValueKey('lookup-search')),
      matching: find.byType(TextField),
    );
    await tester.enterText(searchField, '测试');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    final wordCard = find.byKey(const ValueKey('lookup-word-card'));
    expect(wordCard, findsOneWidget);
    expect(
      find.descendant(of: wordCard, matching: find.text('未收录')),
      findsOneWidget,
    );
    final readingField = find.byKey(const ValueKey('lookup-reading'));
    expect(tester.widget<TextField>(readingField).controller!.text, 'ce shi');
    final addButton = find.widgetWithText(FilledButton, '添加');
    expect(tester.widget<FilledButton>(addButton).onPressed, isNotNull);
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    expect(host.lookupLearns, hasLength(1));
    expect(host.lookupLearns.single.$1, '测试');
    expect(host.lookupLearns.single.$2.single.schemaId, 't9');

    await tester.enterText(readingField, 'ce shi x');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(host.lookupCalls.last, ('测试', 'ce shi x'));

    await tester.enterText(readingField, '');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(addButton).onPressed, isNull);

    host.lookupError = Exception('lookup failed');
    await tester.enterText(searchField, '坏词');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('暂时查不了，请稍后再试'), findsOneWidget);
  });

  testWidgets('hidden community and geek entries are not discoverable', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    for (final query in const [
      '高级设置',
      '方案市场',
      '插件',
      '手写',
      '物理键盘',
      '性能与省电',
      '备份与恢复',
      '按键与手势',
      '错词',
      '更新日志',
      '界面语言',
    ]) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pump();
      expect(find.text('没有找到匹配的设置项'), findsOneWidget, reason: query);
    }
  });

  testWidgets('opens slim keyboard and feel page and writes settings', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(
      _overview().copyWith(
        keyboardLayout: const KeyboardLayoutSettings(numberRow: true),
      ),
    );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('键盘与手感'));
    await tester.pumpAndSettle();
    expect(find.text('ZIME // KEYBOARD & FEEL'), findsOneWidget);

    expect(find.text('尺寸与候选'), findsOneWidget);
    await tester.tap(find.text('紧凑'));
    await tester.pumpAndSettle();
    expect(host.heightPresetWrites, ['compact']);

    final numberRow = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '数字行',
    );
    expect(tester.widget<RheinmetallSwitch>(numberRow).value, isTrue);
    await tester.tap(numberRow);
    await tester.pumpAndSettle();
    expect(host.layoutToggleWrites.last, ('numberRow', false));

    await tester.tap(find.text('大'));
    await tester.pumpAndSettle();
    expect(host.candidateNumberWrites.last, ('candidateTextSize', 23.0));

    await _scrollTo(tester, find.text('按键反馈'));
    await _scrollTo(tester, find.text('震动强度'));
    await tester.tap(find.text('强'));
    await tester.pumpAndSettle();
    expect(host.keyEffectVibrationWrites.last, ('press', 4));

    final vibration = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '按键震动',
    );
    await _scrollTo(tester, vibration);
    expect(tester.widget<RheinmetallSwitch>(vibration).value, isTrue);
    await tester.tap(vibration);
    await tester.pumpAndSettle();
    expect(host.keyEffectChoiceWrites.last, ('hapticMode', 'disabled'));

    final sound = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '按键音效',
    );
    await _scrollTo(tester, sound);
    expect(tester.widget<RheinmetallSwitch>(sound).value, isTrue);
    await tester.tap(sound);
    await tester.pumpAndSettle();
    expect(host.keyEffectToggleWrites.last, ('soundEnabled', false));

    final bubble = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '按键弹窗气泡',
    );
    await _scrollTo(tester, bubble);
    expect(tester.widget<RheinmetallSwitch>(bubble).value, isTrue);
    await tester.tap(bubble);
    await tester.pumpAndSettle();
    expect(host.keyEffectToggleWrites.last, ('showPressBubble', false));

    await _scrollTo(tester, find.text('核心手势'));
    final spaceCursor = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '空格左右滑移光标',
    );
    expect(tester.widget<RheinmetallSwitch>(spaceCursor).value, isTrue);
    await tester.tap(spaceCursor);
    await tester.pumpAndSettle();
    expect(host.gestureChoiceWrites.last, ('spaceHold', 'REPEAT'));

    final swipeDelete = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '退格左滑删除',
    );
    await _scrollTo(tester, swipeDelete);
    await tester.tap(swipeDelete);
    await tester.pumpAndSettle();
    expect(host.gestureToggleWrites.last, ('swipeDistanceDelete', false));

    final corner = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '上滑输数字/符号',
    );
    await _scrollTo(tester, corner);
    await tester.tap(corner);
    await tester.pumpAndSettle();
    expect(host.keySlideWrites.last, ('CHINESE_LETTERS', 'CORNER', false));

    final glide = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '滑行输入',
    );
    await _scrollTo(tester, glide);
    await tester.tap(glide);
    await tester.pumpAndSettle();
    expect(host.keySlideWrites.last, ('CHINESE_LETTERS', 'GLIDE', false));

    expect(find.text('按键弹窗气泡'), findsOneWidget);
    expect(find.text('长按延时'), findsNothing);
    expect(find.text('行距'), findsNothing);
    expect(find.text('圆角'), findsNothing);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('设置'), findsOneWidget);
  });

  testWidgets('prompts system actions for IME setup rows', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(
      _overview(imeEnabled: false, imeSelected: false),
    );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('启用 ZIME 输入法'));
    await tester.pump();
    expect(host.systemActions, ['input_method_settings']);
  });

  testWidgets('applies light/dark theme from overview', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });

  testWidgets('opens theme page from home and applies theme settings', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('主题与外观'));
    await tester.pumpAndSettle();

    expect(find.text('ZIME // THEME & APPEARANCE'), findsOneWidget);
    expect(find.text('莱茵金属'), findsWidgets);
    expect(find.text('黑白'), findsOneWidget);

    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    expect(host.themeDarkModeWrites, [0]);

    await tester.tap(find.text('黑白'));
    await tester.pumpAndSettle();
    expect(find.text('应用主题'), findsOneWidget);
    await tester.tap(find.text('应用主题'));
    await tester.pumpAndSettle();
    expect(host.themeIdWrites, ['pure_black']);
    expect(host.overview.themeName, '黑白');
    expect(find.text('ZIME // THEME & APPEARANCE'), findsOneWidget);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('ZIME // ANDROID SETTINGS'), findsOneWidget);
  });

  testWidgets('opens about page and runs update actions', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('关于 ZIME'));
    await tester.pumpAndSettle();

    expect(find.text('ZIME // ABOUT'), findsOneWidget);
    expect(find.textContaining('1.18.2-dev'), findsWidgets);
    expect(find.text('Android 17'), findsOneWidget);

    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(host.checkAppUpdateCalls, 1);
    expect(find.text('已是最新'), findsOneWidget);

    final autoCheck = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '自动检查更新',
    );
    await _scrollTo(tester, autoCheck);
    await tester.tap(autoCheck);
    await tester.pumpAndSettle();
    expect(host.autoCheckWrites, [false]);

    await tester.tap(find.text('存储空间'));
    await tester.pumpAndSettle();
    expect(host.openedRoutes.last, 'storage_space');
  });

  testWidgets('opens cross-device sync page and writes sync actions', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('跨端同步与快传'));
    await tester.pumpAndSettle();

    expect(host.clipboardEnterCalls, 1);
    expect(find.text('ZIME // CROSS-DEVICE SYNC'), findsOneWidget);
    expect(find.text('电脑连接状态'), findsOneWidget);
    expect(find.text('已连接到电脑同步服务'), findsOneWidget);
    expect(find.text('192.168.1.8:18740'), findsOneWidget);

    final historySwitch = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '剪贴板历史',
    );
    await _scrollTo(tester, historySwitch);
    await tester.tap(historySwitch);
    await tester.pumpAndSettle();
    expect(host.clipboardHistoryEnabledWrites, [false]);

    await _scrollTo(tester, find.text('立即同步词库与输入统计'));
    await tester.tap(find.text('立即同步词库与输入统计'));
    await tester.pumpAndSettle();
    expect(host.lanSyncNowCalls, 1);

    await _scrollTo(tester, find.text('发剪贴板'));
    await tester.tap(find.text('发剪贴板'));
    await tester.pumpAndSettle();
    expect(host.localSendTextPeers, ['Mac LocalSend']);
    expect(find.text('已发送到 Mac LocalSend'), findsOneWidget);

    await _scrollTo(tester, find.text('跨网络同步'));
    final relaySwitch = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '通过网盘同步',
    );
    await _scrollTo(tester, relaySwitch);
    await tester.tap(relaySwitch);
    await tester.pumpAndSettle();
    expect(host.relayEnabledWrites, [true]);

    await _scrollTo(tester, find.text('备用：手动连接与其他服务'));
    await tester.tap(find.text('备用：手动连接与其他服务'));
    await tester.pumpAndSettle();
    expect(find.text('同步服务'), findsOneWidget);
    expect(find.text('当前'), findsOneWidget);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(host.clipboardLeaveCalls, greaterThanOrEqualTo(1));
    expect(find.text('设置'), findsOneWidget);
  });

  testWidgets('language page renders language rows and opens scheme routes', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openLanguagesPage(tester, host);

    expect(find.text('ZIME // LANGUAGES & SCHEMES'), findsOneWidget);
    expect(find.text('语言与方案'), findsOneWidget);
    expect(find.text('输入语言'), findsOneWidget);
    expect(find.text('中文'), findsOneWidget);
    expect(find.text('英文'), findsOneWidget);
    expect(find.text('拼音 · 26 键'), findsOneWidget);
    expect(find.text('未启用'), findsOneWidget);
    expect(find.text('布局'), findsOneWidget);
    expect(find.text('方案'), findsWidgets);
    expect(find.text('26 键'), findsWidgets);
    expect(find.text('九键'), findsOneWidget);
    expect(find.text('全拼'), findsOneWidget);
    expect(find.text('双拼'), findsOneWidget);
    expect(find.text('上移'), findsOneWidget);
    expect(find.text('下移'), findsOneWidget);
    expect(find.text('日语输入'), findsNothing);

    await tester.tap(find.text('九键'));
    await tester.pumpAndSettle();
    expect(host.languageLayoutWrites, [('zh', '9')]);
    expect(find.text('已切换到九键'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('双拼'));
    await tester.pumpAndSettle();
    expect(host.languageProfileWrites, [('zh', 'double_pinyin')]);
    expect(find.text('已切换到双拼'), findsOneWidget);

    await _scrollPageTo(tester, find.text('导入方案'));
    await tester.tap(find.text('导入方案'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('已安装的方案'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('双拼方案'));
    await tester.pumpAndSettle();
    expect(host.openedRoutes, ['schema_import', 'schema', 'double_pinyin']);

    await _scrollPageTo(tester, find.text('中文输入'));
    await tester.tap(find.text('中文输入'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('英文输入'));
    await tester.pumpAndSettle();
    expect(host.openedRoutes.last, 'english_input');
  });

  testWidgets('language page toggles both smart prediction switches', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openLanguagesPage(tester, host);

    final correction = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '智能纠错',
    );
    await _scrollPageTo(tester, correction);
    expect(tester.widget<RheinmetallSwitch>(correction).value, isTrue);
    await tester.tap(correction);
    await tester.pumpAndSettle();
    expect(host.smartToggleWrites, [('smartCorrection', false)]);
    expect(tester.widget<RheinmetallSwitch>(correction).value, isFalse);

    final association = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '输入联想词',
    );
    expect(tester.widget<RheinmetallSwitch>(association).value, isTrue);
    await tester.tap(association);
    await tester.pumpAndSettle();
    expect(host.smartEnabledWrites, [false]);
    expect(tester.widget<RheinmetallSwitch>(association).value, isFalse);
  });

  testWidgets('language page toggles languages, blocks English and orders', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openLanguagesPage(tester, host);

    final englishSwitch = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '英文开关',
    );
    expect(tester.widget<RheinmetallSwitch>(englishSwitch).onChanged, isNull);

    final chineseSwitch = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '中文开关',
    );
    await tester.tap(chineseSwitch);
    await tester.pumpAndSettle();
    expect(host.languageEnabledWrites, [('zh', false)]);
    expect(find.text('已关闭，已下载词库保留'), findsOneWidget);
    expect(tester.widget<RheinmetallSwitch>(chineseSwitch).value, isFalse);
    expect(find.text('未启用'), findsNWidgets(2));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(chineseSwitch);
    await tester.pumpAndSettle();
    expect(host.languageEnabledWrites, [('zh', false), ('zh', true)]);
    expect(find.text('已开启'), findsOneWidget);
    expect(find.text('九键'), findsOneWidget);

    await tester.tap(find.text('下移'));
    await tester.pumpAndSettle();
    expect(host.languageOrderWrites, [
      ['en', 'zh'],
    ]);
    final englishY = tester.getTopLeft(find.text('英文')).dy;
    final chineseY = tester.getTopLeft(find.text('中文')).dy;
    expect(englishY, lessThan(chineseY));

    await _scrollPageTo(tester, find.text('更多语言'));
    await tester.tap(find.text('更多语言'));
    await tester.pump();
    final koreanSwitch = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '韩语开关',
    );
    expect(koreanSwitch, findsOneWidget);
    await tester.tap(koreanSwitch);
    await tester.pumpAndSettle();
    expect(host.languageEnabledWrites.last, ('ko', true));
    expect(tester.widget<RheinmetallSwitch>(koreanSwitch).value, isTrue);
  });

  testWidgets('language page shows Japanese pack and Japanese input route', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.languageData = _languageData(
      japaneseEnabled: true,
      japanesePack: _japanesePackMissing(),
    );
    await _openLanguagesPage(tester, host);

    expect(find.text('日语要先下载词库（约 18 MB）。'), findsOneWidget);
    await tester.tap(find.text('下载'));
    await tester.pump();
    expect(host.japanesePackDownloads, 1);
    expect(find.text('正在下载日语词库 45%…'), findsOneWidget);

    host.languageData = _languageData(
      japaneseEnabled: true,
      japanesePack: _japanesePackReady(),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('日语词库已就绪'), findsOneWidget);

    await _scrollPageTo(tester, find.text('日语输入'));
    await tester.tap(find.text('日语输入'));
    await tester.pumpAndSettle();
    expect(host.openedRoutes.last, 'japanese_input');
  });

  testWidgets('language page polls and downloads word list status', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.languageData = _languageData(chineseWordList: _wordListMissing());
    await _openLanguagesPage(tester, host);

    expect(find.text('中文补全词表未下载'), findsOneWidget);
    await tester.tap(find.text('下载'));
    await tester.pump();
    expect(host.wordListDownloads, ['zh']);
    expect(find.text('正在下载中文补全词表…'), findsOneWidget);

    host.languageData = _languageData(chineseWordList: _wordListReady());
    final callsBeforePoll = host.languageSettingsCalls;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(host.languageSettingsCalls, greaterThan(callsBeforePoll));
    expect(find.text('中文补全词表已就绪'), findsOneWidget);
  });

  testWidgets('language page reassigns imported schema language', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openLanguagesPage(tester, host);

    await _scrollPageTo(tester, find.text('自定义双拼'));
    expect(find.text('导入方案的语言'), findsOneWidget);
    expect(find.text('中文(自动)'), findsOneWidget);
    await tester.tap(find.text('自定义双拼'));
    await tester.pumpAndSettle();
    expect(find.text('「自定义双拼」的语言'), findsOneWidget);
    expect(find.textContaining('方案未指定语言，已根据名称识别为中文。'), findsOneWidget);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('日语')),
    );
    await tester.pumpAndSettle();
    expect(host.schemaLanguageWrites, [('custom_shuangpin', 'ja')]);
    expect(find.text('已设置为日语，下次切换到此方案时生效'), findsOneWidget);
    expect(find.text('导入方案的语言'), findsNothing);
  });

  testWidgets('language page can reset imported schema to unspecified', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.languageData = _copyLanguageData(
      _languageData(),
      unlabeledSchemas: const [
        UnlabeledSchemaData(
          schemaId: 'custom_shuangpin',
          name: '自定义双拼',
          status: '未标注语言',
          languageId: 'und',
          languageChosen: true,
        ),
      ],
    );
    await _openLanguagesPage(tester, host);

    await _scrollPageTo(tester, find.text('自定义双拼'));
    await tester.tap(find.text('自定义双拼'));
    await tester.pumpAndSettle();
    expect(find.textContaining('方案未指定语言。'), findsOneWidget);
    await tester.tap(find.text('不指定(未标注语言)'));
    await tester.pumpAndSettle();
    expect(host.schemaLanguageWrites.last, ('custom_shuangpin', null));
    expect(find.text('已改回未标注语言'), findsOneWidget);
  });

  testWidgets('language page switches pair and cycle language key modes', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.languageData = _languageData(japaneseEnabled: true);
    await _openLanguagesPage(tester, host);
    await _scrollPageTo(tester, find.text('语言键切换方式'));
    expect(find.text('中文 ↔ 英文'), findsOneWidget);
    expect(find.text('点语言键切换，长按打开语言列表'), findsNothing);
    await tester.tap(find.byTooltip('展开语言键切换方式'));
    await tester.pumpAndSettle();
    expect(find.text('点语言键切换，长按打开语言列表'), findsOneWidget);
    expect(find.text('两种语言互切(默认)'), findsOneWidget);
    expect(find.text('按已启用语言顺序循环切换'), findsOneWidget);
    expect(find.text('第一种'), findsOneWidget);
    expect(find.text('另一种'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('language-switch-first-ja')));
    await tester.pumpAndSettle();
    expect(host.languageSwitchPairWrites, [('ja', 'en')]);
    expect(find.text('日语 ↔ 英文'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('language-switch-first-current')),
    );
    await tester.pumpAndSettle();
    expect(host.languageSwitchPairWrites.last, (null, 'en'));
    expect(find.textContaining('从列表换到韩语这类字母语言后'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('language-switch-mode-cycle')));
    await tester.pumpAndSettle();
    expect(host.languageSwitchModeWrites, [true]);
    expect(find.text('按已启用语言顺序循环切换'), findsWidgets);
    expect(find.text('第一种'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('language-switch-mode-pair')));
    await tester.pumpAndSettle();
    expect(host.languageSwitchModeWrites, [true, false]);
    expect(find.text('第一种'), findsOneWidget);
  });

  testWidgets('language page retries failed load and refreshes on resume', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.languageLoadError = StateError('language load failed');
    await _openLanguagesPage(tester, host);

    expect(find.text('加载语言设置失败'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);

    host.languageLoadError = null;
    host.languageData = _languageData(cycle: true);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('输入语言'), findsOneWidget);
    expect(host.languageSettingsCalls, 1);

    host.languageData = _languageData();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(host.languageSettingsCalls, 2);

    await _scrollPageTo(tester, find.text('语言键切换方式'));
    expect(find.text('中文 ↔ 英文'), findsOneWidget);
  });

  testWidgets('speech page renders cards, toggles stt and switches other-audio mode', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openSpeechPage(tester, host);

    expect(find.text('ZIME // SPEECH TO TEXT'), findsOneWidget);
    expect(find.text('语音输入'), findsOneWidget);
    expect(find.text('录音和音视频'), findsOneWidget);
    expect(find.text('不知道怎么选'), findsOneWidget);
    expect(find.text('语音标点'), findsOneWidget);
    expect(find.text('数字'), findsOneWidget);
    expect(find.text('纠错'), findsOneWidget);
    expect(find.text('本地识别'), findsNothing);
    expect(find.text('在线文本校正'), findsOneWidget);

    await tester.tap(_speechSwitch('连续语音'));
    await tester.pumpAndSettle();
    expect(host.speechToggleWrites.last, ('pillResume', true));

    await tester.tap(find.text('屏蔽外放音'));
    await tester.pumpAndSettle();
    expect(find.text('暂停播放：有的应用说完后不会接着放，这时选「压低音量」。'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('voice-other-audio-duck')));
    await tester.pumpAndSettle();
    expect(host.speechOtherAudioWrites, ['duck']);
    expect(find.text('压低音量'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('speech-transcribe-entry')));
    await tester.pumpAndSettle();
    expect(host.transcribeOpens, 1);
    expect(find.text('会议、课堂边录边转，也能导入音频、视频文件，全部在本机完成'), findsOneWidget);

    await tester.tap(_speechSwitch('语音转文本'));
    await tester.pumpAndSettle();
    expect(host.speechToggleWrites.last, ('sttEnabled', false));
    expect(find.text('屏蔽外放音'), findsNothing);
    expect(find.text('隔空输入'), findsNothing);
  });

  testWidgets('speech page edits punctuation, numbers, corrections and debug toggle', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.speechData = _speechData(
      corrections: true,
      correctionsText: '南崩 难绷\n单行\n塞伯朋克 赛博朋克',
      debugTools: true,
    );
    await _openSpeechPage(tester, host);

    await _scrollPageTo(tester, _speechSwitch('逗号、顿号、分号'));
    await tester.tap(_speechSwitch('逗号、顿号、分号'));
    await tester.pumpAndSettle();
    expect(host.speechToggleWrites.last, ('punctuationComma', false));
    expect(find.text('不带逗号、顿号、分号。'), findsOneWidget);

    await _scrollPageTo(tester, _speechSwitch('自动加标点'), delta: -200);
    await tester.tap(_speechSwitch('自动加标点'));
    await tester.pumpAndSettle();
    expect(host.speechToggleWrites.last, ('autoPunctuation', false));
    expect(find.text('逗号、顿号、分号'), findsNothing);

    await _scrollPageTo(tester, _speechSwitch('数字转阿拉伯数字'));
    await tester.tap(_speechSwitch('数字转阿拉伯数字'));
    await tester.pumpAndSettle();
    expect(host.speechToggleWrites.last, ('arabicNumbers', true));

    await _scrollPageTo(
      tester,
      find.byKey(const ValueKey('speech-corrections-text')),
    );
    expect(find.text('2 条'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('speech-corrections-text')),
      '南崩 难绷\n塞伯朋克 赛博朋克\n火星 火星文\n只有一行',
    );
    await tester.pumpAndSettle();
    expect(
      host.speechCorrectionsTextWrites.last,
      '南崩 难绷\n塞伯朋克 赛博朋克\n火星 火星文\n只有一行',
    );
    expect(find.text('3 条'), findsOneWidget);

    await _scrollPageTo(tester, _speechSwitch('语音纠错'), delta: -200);
    await tester.tap(_speechSwitch('语音纠错'));
    await tester.pumpAndSettle();
    expect(host.speechToggleWrites.last, ('corrections', false));
    expect(
      find.byKey(const ValueKey('speech-corrections-text')),
      findsNothing,
    );

    await _scrollPageTo(tester, _speechSwitch('保存语音调优录音'));
    expect(find.text('本地识别'), findsOneWidget);
    await tester.tap(_speechSwitch('保存语音调优录音'));
    await tester.pumpAndSettle();
    expect(host.speechToggleWrites.last, ('debugRecord', true));
  });

  testWidgets('speech page selects models, qwen options and polls pack downloads', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openSpeechPage(tester, host);

    await _scrollPageTo(
      tester,
      find.byKey(const ValueKey('speech-choice-zh-sensevoice')),
    );
    expect(find.text('中文语音'), findsOneWidget);
    expect(find.text('边说边出字 → 停顿后校正'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('speech-choice-zh-sensevoice')),
    );
    await tester.pumpAndSettle();
    expect(host.speechModelChoiceWrites.last, ('zh', 'sensevoice'));
    await tester.tap(find.byKey(const ValueKey('speech-choice-zh-auto')));
    await tester.pumpAndSettle();
    expect(host.speechModelChoiceWrites.last, ('zh', null));

    await _scrollPageTo(
      tester,
      find.byKey(const ValueKey('speech-download-xasr')),
    );
    expect(find.text('下载「中文定稿更准」语音包 (136 MB)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('speech-download-xasr')));
    await tester.pump();
    await tester.pump();
    expect(host.speechDownloads, ['xasr']);
    expect(find.text('「中文定稿更准」语音包下载中 40%'), findsOneWidget);

    host.speechData = _speechData(xasrMissing: false, refineReady: false);
    final callsBefore = host.speechSettingsCalls;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(host.speechSettingsCalls, greaterThan(callsBefore));
    expect(find.text('「中文定稿更准」语音包下载中 40%'), findsNothing);

    await _scrollPageTo(
      tester,
      find.byKey(const ValueKey('speech-download-qwen3-asr-0.6b-int8')),
    );
    await tester.tap(
      find.byKey(const ValueKey('speech-download-qwen3-asr-0.6b-int8')),
    );
    await tester.pump();
    await tester.pump();
    expect(host.speechDownloads.last, 'qwen3-asr-0.6b-int8');
    expect(find.text('「精修」语音包下载中 25%'), findsOneWidget);

    host.speechData = _speechData(xasrMissing: false, refineReady: true);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('「精修」语音包下载中 25%'), findsNothing);
    expect(find.text('已下载：录音转文字会整段再听一遍、改掉错字。'), findsOneWidget);

    await _scrollPageTo(
      tester,
      find.byKey(const ValueKey('speech-qwen-file-off')),
    );
    expect(find.text('录音转文字的千问再听'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('speech-qwen-file-off')));
    await tester.pump();
    expect(host.speechQwenChoiceWrites.last, ('file', 'off'));
    await tester.tap(find.byKey(const ValueKey('speech-qwen-file-on')));
    await tester.pump();
    expect(host.speechQwenChoiceWrites.last, ('file', 'qwen3'));

    for (var i = 0; i < 62; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('千问再听一遍'), findsOneWidget);
  });

  testWidgets('speech page configures online text correction and tests connection', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openSpeechPage(tester, host);

    await _scrollPageTo(tester, _speechSwitch('本地识别后在线校正'));
    await tester.tap(_speechSwitch('本地识别后在线校正'));
    await tester.pumpAndSettle();
    expect(host.speechOnlineCorrectionEnabledWrites, [true]);
    expect(
      tester
          .widget<RheinmetallSwitch>(_speechSwitch('本地识别后在线校正'))
          .value,
      isTrue,
    );

    await _scrollPageTo(tester, find.text('1 秒'));
    await tester.tap(find.text('1 秒'));
    await tester.pumpAndSettle();
    expect(host.speechOnlineCorrectionTimeoutWrites, [1000]);
    expect(find.text('超过 1 秒 仍未返回时立即上屏本地结果，不阻塞打字'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('speech-correction-preset')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('speech-correction-preset-1')),
    );
    await tester.pumpAndSettle();
    expect(
      host.speechOnlineCorrectionConfigWrites.last,
      ('https://api.deepseek.com/v1', '', 'deepseek-chat'),
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('speech-correction-preset')),
        matching: find.text('DeepSeek'),
      ),
      findsOneWidget,
    );
    expect(_keyText(tester, 'speech-correction-api-status'), '状态：未配置');

    await tester.enterText(
      find.byKey(const ValueKey('speech-correction-api-key')),
      'sk-deepseek',
    );
    await tester.pumpAndSettle();
    expect(
      host.speechOnlineCorrectionConfigWrites.last,
      ('https://api.deepseek.com/v1', 'sk-deepseek', 'deepseek-chat'),
    );
    expect(_keyText(tester, 'speech-correction-api-status'), '状态：可用');

    await tester.tap(find.text('修改校正接口配置'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('speech-correction-api-url')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('speech-correction-api-model')),
      findsOneWidget,
    );
    await tester.tap(find.text('收起校正接口配置'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('speech-correction-api-url')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('speech-correction-api-test')));
    await tester.pumpAndSettle();
    expect(host.speechOnlineCorrectionTests, 1);
    expect(
      _keyText(tester, 'speech-correction-api-status'),
      '状态：可用，连接正常',
    );
  });

  testWidgets('speech page configures online speech routes and priority', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.speechData = _speechData(onlineHasPlugins: true, onlinePluginReady: true);
    await _openSpeechPage(tester, host);

    await _scrollPageTo(
      tester,
      find.byKey(const ValueKey('speech-online-preset')),
    );
    await tester.tap(find.byKey(const ValueKey('speech-online-preset')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('speech-online-preset-1')));
    await tester.pumpAndSettle();
    final presetWrite = host.speechOnlineConfigWrites.last;
    expect(presetWrite.$1, 'https://openspeech.bytedance.com/api/v3/auc/bigmodel');
    expect(presetWrite.$2, '');
    expect(presetWrite.$3, 'volc.bigasr.auc');
    expect(find.text('火山引擎'), findsOneWidget);
    expect(_keyText(tester, 'speech-api-status'), '状态：未配置');
    expect(
      find.text('新版填 API Key。旧版在接口配置里填写 App ID 和 Access Token。'),
      findsOneWidget,
    );

    await tester.tap(find.text('修改接口配置'));
    await tester.pumpAndSettle();
    expect(find.text('资源 ID'), findsOneWidget);
    expect(find.byKey(const ValueKey('speech-api-app-id')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('speech-api-app-id')),
      'app-123',
    );
    await tester.pumpAndSettle();
    expect(find.text('Access Token'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('speech-api-key')),
      'sk-volc',
    );
    await tester.pumpAndSettle();
    expect(_keyText(tester, 'speech-api-status'), '状态：可用');

    await _scrollPageTo(
      tester,
      find.byKey(const ValueKey('speech-route-com.example.asr')),
    );
    expect(find.text('上面填的接口'), findsOneWidget);
    expect(find.text('示例语音插件'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('speech-route-com.example.asr')),
    );
    await tester.pumpAndSettle();
    expect(host.speechOnlineRouteWrites, ['com.example.asr']);
    expect(find.text('当前在线语音插件'), findsOneWidget);
    expect(find.text('正在用'), findsOneWidget);

    await _scrollPageTo(tester, _speechSwitch('优先使用在线语音'));
    await tester.tap(_speechSwitch('优先使用在线语音'));
    await tester.pumpAndSettle();
    expect(host.speechPreferOnlineWrites, [true]);
    expect(
      tester.widget<RheinmetallSwitch>(_speechSwitch('优先使用在线语音')).value,
      isTrue,
    );

    await _scrollPageTo(tester, find.byKey(const ValueKey('speech-api-test')));
    await tester.tap(find.byKey(const ValueKey('speech-api-test')));
    await tester.pumpAndSettle();
    expect(host.speechOnlineTests, 1);
    expect(_keyText(tester, 'speech-api-status'), '状态：可用，连接正常');

    await _scrollPageTo(
      tester,
      _speechSwitch('本地识别后在线校正'),
      delta: -200,
    );
    expect(find.text('已被『优先使用在线语音』锁定：仅在本地识别启用时生效'), findsOneWidget);
    expect(
      tester
          .widget<RheinmetallSwitch>(_speechSwitch('本地识别后在线校正'))
          .onChanged,
      isNull,
    );
  });

  testWidgets('speech page edits AI polish style, preset and tests connection', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openSpeechPage(tester, host);

    await _scrollPageTo(tester, _speechSwitch('语音识别后自动 AI 润色'));
    await tester.tap(_speechSwitch('语音识别后自动 AI 润色'));
    await tester.pumpAndSettle();
    expect(
      host.speechVoicePolishWrites.last,
      (true, 'https://api.openai.com/v1', 'sk-polish', 'gpt-4o-mini', 'smooth'),
    );

    await _scrollPageTo(tester, find.text('正式'));
    await tester.tap(find.text('正式'));
    await tester.pumpAndSettle();
    expect(host.speechVoicePolishWrites.last.$5, 'formal');

    await _scrollPageTo(tester, find.text('DeepSeek'));
    await tester.tap(find.text('DeepSeek'));
    await tester.pumpAndSettle();
    expect(
      host.speechVoicePolishWrites.last.$2,
      'https://api.deepseek.com/v1',
    );
    expect(host.speechVoicePolishWrites.last.$4, 'deepseek-chat');

    await _scrollPageTo(tester, find.text('测试 AI 润色'));
    await tester.tap(find.text('测试 AI 润色'));
    await tester.pumpAndSettle();
    expect(host.speechVoicePolishTests, 1);
    expect(
      find.text('润色成功：我觉得咱们明天下午三点开个会吧，把方案再过一遍。'),
      findsOneWidget,
    );

    host.speechVoicePolishTestResult = '润色失败：接口返回 401';
    await tester.tap(find.text('测试 AI 润色'));
    await tester.pumpAndSettle();
    expect(host.speechVoicePolishTests, 2);
    expect(find.text('润色失败：接口返回 401'), findsOneWidget);
  });

  testWidgets('speech page hides unavailable sections and disables polish test without key', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.speechData = _speechData(correctionSupported: false, polishApiKey: '');
    await _openSpeechPage(tester, host);

    expect(find.text('在线文本校正'), findsNothing);
    expect(find.text('在线语音'), findsNothing);
    expect(find.text('AI 自动调整表述与润色'), findsOneWidget);

    await _scrollPageTo(tester, find.widgetWithText(FilledButton, '测试 AI 润色'));
    final testButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '测试 AI 润色'),
    );
    expect(testButton.onPressed, isNull);
  });

  testWidgets('speech page retries failed load and refreshes on resume', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.speechLoadError = StateError('speech load failed');
    await _openSpeechPage(tester, host);

    expect(find.text('加载语音设置失败'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);

    host.speechLoadError = null;
    host.speechData = _speechData(pillResume: true);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('语音输入'), findsOneWidget);
    expect(host.speechSettingsCalls, 1);
    expect(tester.widget<RheinmetallSwitch>(_speechSwitch('连续语音')).value, isTrue);

    host.speechData = _speechData(pillResume: false);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(host.speechSettingsCalls, 2);
    expect(tester.widget<RheinmetallSwitch>(_speechSwitch('连续语音')).value, isFalse);
  });
}

ClipboardSyncData _clipboardSyncData() => const ClipboardSyncData(
  history: ClipboardHistoryInfo(
    enabled: true,
    maxCount: 300,
    keepDays: 30,
    countOptions: [300],
    dayOptions: [30],
    unpinnedTextCount: 12,
  ),
  connectionState: 'ONLINE',
  endpoint: 'http://192.168.1.8:18740',
  syncing: false,
  status: '已同步词库与统计',
  lastSyncOk: true,
  isHub: false,
  lastHubName: 'MacBook',
  peerCount: 2,
  deviceId: 'android-abc123',
  syncEnabled: true,
  windowsEnabled: true,
  windowsStatus: '已连接',
  nearbyDevices: [],
  paired: SyncPeer(
    id: 'pc1',
    name: 'MacBook',
    origin: 'https://192.168.1.8:18740',
  ),
  saved: [
    SyncPeer(id: 'pc1', name: 'MacBook', origin: 'https://192.168.1.8:18740'),
  ],
  reachable: {'pc1': true},
  failureHint: null,
  confirmation: null,
  localSendRunning: true,
  localSendStatus: '已启动',
  localSendPeers: [
    LocalSendPeerData(
      fingerprint: 'fp1',
      alias: 'Mac LocalSend',
      ip: '192.168.1.8',
      port: 53317,
      protocolName: 'http',
      deviceModel: 'MacBook',
      deviceType: 'desktop',
    ),
  ],
  localSendEvent: null,
  localSendAlias: 'ZIME · Test Phone',
  hostEnabled: true,
  hostDevices: [DeviceHostDeviceData(deviceId: 'dev1', name: 'Pixel 9')],
  hostOffer: null,
  hostStatus: '等待其他设备连接',
  deviceName: 'Test Phone',
  relayEnabled: false,
  relayConfigured: true,
  relayStatus: '未开启',
  relayFailed: false,
  accountReady: true,
  accountUser: 'user@example.com',
  accountHost: 'dav.example.com',
  plugins: [
    ClipboardSyncPluginInfo(
      id: 'com.zime.plugin.windows_clipboard',
      name: 'Windows 剪贴板',
      description: '局域网同步',
    ),
  ],
  selectedPluginId: 'com.zime.plugin.windows_clipboard',
  activePluginId: 'com.zime.plugin.windows_clipboard',
  pullIntervalSeconds: 30,
  pullIntervalChoices: [5, 10, 30, 60],
  keepPulling: false,
  webdavConfigured: true,
);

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
      GestureSlide(
        name: 'GLIDE',
        title: '滑行输入',
        subtitle: '一笔划过多个按键输入整词',
        enabled: true,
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
        CursorSpaceHoldOption(
          name: 'VOICE_TOGGLE',
          label: '语音开关',
          hint: '按住说，松手上屏',
        ),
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

Future<void> _scrollTo(
  WidgetTester tester,
  Finder finder, {
  double delta = 200,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _openLanguagesPage(
  WidgetTester tester,
  _FakeSettingsHost host,
) async {
  await tester.pumpWidget(AndroidSettingsApp(host: host));
  await tester.pumpAndSettle();
  await tester.tap(find.text('输入与方案'));
  await tester.pumpAndSettle();
}

Future<void> _openDictionaryPage(
  WidgetTester tester,
  _FakeSettingsHost host,
) async {
  await tester.pumpWidget(AndroidSettingsApp(key: UniqueKey(), host: host));
  await tester.pumpAndSettle();
  await _scrollTo(tester, find.text('词库与短语'));
  await tester.tap(find.text('词库与短语'));
  await tester.pumpAndSettle();
}

Future<void> _openSpeechPage(
  WidgetTester tester,
  _FakeSettingsHost host,
) async {
  await tester.pumpWidget(AndroidSettingsApp(host: host));
  await tester.pumpAndSettle();
  await _scrollTo(tester, find.text('语音与 AI 润色'));
  await tester.tap(find.text('语音与 AI 润色'));
  await tester.pumpAndSettle();
}

Finder _speechSwitch(String label) => find.byWidgetPredicate(
  (widget) => widget is RheinmetallSwitch && widget.semanticLabel == label,
);

String _keyText(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

Future<void> _scrollPageTo(
  WidgetTester tester,
  Finder finder, {
  double delta = 200,
}) async {
  final vertical = find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable &&
        (widget.axisDirection == AxisDirection.down ||
            widget.axisDirection == AxisDirection.up),
  );
  await tester.scrollUntilVisible(finder, delta, scrollable: vertical.first);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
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

KeyEffectData _keyEffectCopy(
  KeyEffectData current, {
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
  bool? showPressBubble,
}) {
  final base = current;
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
    candidateMotionEnabled:
        candidateMotionEnabled ?? base.candidateMotionEnabled,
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
    showPressBubble: showPressBubble ?? base.showPressBubble,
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

CandidateSettingsData _candidateData() => const CandidateSettingsData(
  inputTextLocation: 'candidate_bar',
  showPreeditPreview: true,
  preeditStyle: 'bubble',
  preeditAlign: 'left',
  preeditLineCorrected: true,
  preeditBubbleOpacity: 0.8,
  preeditTones: false,
  doublePinyinExpand: true,
  showCorrectionMarks: false,
  candidateTextSize: 19,
  emphasizeSelected: true,
  wideCandidateSpacing: false,
  pageSize: 20,
  swipeExpand: false,
  rightKey: 'EXPAND',
  pullThresholdDp: 48,
  sentenceDragEdit: true,
  showCandidateCancel: true,
  associationCancelCross: false,
  commentMode: 'AUTO',
  handwritingWubiHints: false,
  commentContent: 'PINYIN',
  shapeCodeTitle: null,
  gloss: CandidateGlossState(
    installed: false,
    downloading: false,
    progress: 0,
    error: null,
    size: '18 MB',
  ),
);

AboutSettingsData _aboutSettingsData() => const AboutSettingsData(
  versionName: '1.18.2-dev',
  versionCode: 20261643,
  gitHash: 'abc1234',
  deviceId: 'device-test-id',
  androidVersion: 'Android 17',
  deviceModel: 'Xiaomi 2512BPNDAC',
  update: AppUpdateInfo(
    state: 'idle',
    autoCheck: true,
    currentVersion: '1.18.2-dev',
  ),
);

ThemeSettingsData _themeSettingsData() => ThemeSettingsData(
  currentThemeId: 'rheinmetall',
  darkMode: 1,
  themes: [
    ThemeOption(
      id: 'rheinmetall',
      name: '莱茵金属',
      isDynamic: false,
      light: ThemePalette.fromMap({
        'background': 0xFFE3E7ED,
        'key': 0xFFF8FAFC,
        'special': 0xFFCFD6E0,
        'enter': 0xFFBFDBFE,
        'accent': 0xFF1E40AF,
        'keyText': 0xFF14181D,
        'candidateBg': 0xFFE3E7ED,
        'candidateText': 0xFF3B434E,
        'selectedText': 0xFF1E40AF,
        'divider': 0xFFC4CCD6,
      }),
      dark: ThemePalette.fromMap({
        'background': 0xFF111418,
        'key': 0xFF262D36,
        'special': 0xFF1A1F26,
        'enter': 0xFF2563EB,
        'accent': 0xFF3B82F6,
        'keyText': 0xFFE6EDF3,
        'candidateBg': 0xFF111418,
        'candidateText': 0xFFC9D1D9,
        'selectedText': 0xFF60A5FA,
        'divider': 0xFF2D3540,
      }),
    ),
    ThemeOption(
      id: 'pure_black',
      name: '黑白',
      isDynamic: false,
      light: ThemePalette.fromMap({
        'background': 0xFFFFFFFF,
        'key': 0xFFF5F5F5,
        'special': 0xFFE0E0E0,
        'enter': 0xFF212121,
        'accent': 0xFF212121,
        'keyText': 0xFF111111,
        'candidateBg': 0xFFFFFFFF,
        'candidateText': 0xFF333333,
        'selectedText': 0xFF000000,
        'divider': 0xFFDDDDDD,
      }),
      dark: ThemePalette.fromMap({
        'background': 0xFF000000,
        'key': 0xFF171717,
        'special': 0xFF0A0A0A,
        'enter': 0xFFE5E5E5,
        'accent': 0xFFE5E5E5,
        'keyText': 0xFFF5F5F5,
        'candidateBg': 0xFF000000,
        'candidateText': 0xFFCCCCCC,
        'selectedText': 0xFFFFFFFF,
        'divider': 0xFF2A2A2A,
      }),
    ),
  ],
);

TypingStatsData _typingStatsData() => TypingStatsData(
  enabled: true,
  todayIndex: 100,
  todayCounts: const [
    1234,
    50,
    200,
    30,
    40,
    20,
    100,
    5,
    60000,
    0,
    900,
    120000,
    1000,
    100,
  ],
  dayChars: const {100: 1234, 99: 500, 98: 100, 95: 50},
  total: const [
    12345,
    500,
    6000,
    600,
    200,
    150,
    800,
    12,
    3600000,
    0,
    5000,
    120000,
    1000,
    1600,
  ],
  bestSpeed: 120,
  bestDayChars: 1500,
  hours: const [
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    300,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    500,
    0,
    0,
  ],
  sources: const [3000, 2000, 1000, 500, 300, 200, 0],
  fixes: const [6, 3, 2, 1],
  wrongKeyCounts: const [
    4,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    10,
    0,
    0,
    0,
  ],
  topWrongPairs: const [
    TypingStatsWrongPair(typed: 'q', intended: 'w', count: 3),
    TypingStatsWrongPair(typed: 's', intended: 'a', count: 2),
  ],
  combos: const [
    TypingStatsCombo(
      id: '9key',
      label: '中文 · 九键',
      chars: 9000,
      speedText: '55 字/分',
      detail: '9,000 字 · 使用 12 天',
    ),
    TypingStatsCombo(
      id: 'pinyin',
      label: '中文 · 全拼',
      chars: 3000,
      speedText: '48 字/分',
      detail: '3,000 字 · 使用 5 天',
    ),
    TypingStatsCombo(
      id: 'english',
      label: '英文 · 全键盘',
      chars: 345,
      speedText: null,
      detail: '345 字 · 使用 2 天',
    ),
  ],
  version: '1.18.0',
  perfNote: '每键一次轻量计数，开销可忽略。',
);

TypingStatsData _typingStatsEmpty() => const TypingStatsData(
  enabled: true,
  todayIndex: 10,
  todayCounts: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  dayChars: {},
  total: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  bestSpeed: 0,
  bestDayChars: 0,
  hours: [
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
  ],
  sources: [0, 0, 0, 0, 0, 0, 0],
  fixes: [0, 0, 0, 0],
  wrongKeyCounts: [
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
  ],
  topWrongPairs: [],
  combos: [],
  version: '1.18.0',
);
