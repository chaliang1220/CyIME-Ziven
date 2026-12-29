import 'dart:async';

import 'package:flutter/services.dart' show SystemChannels;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zime_android_settings/bridge/settings_host.dart';
import 'package:zime_android_settings/models/about_settings.dart';
import 'package:zime_android_settings/models/backup_settings.dart';
import 'package:zime_android_settings/models/candidate.dart';
import 'package:zime_android_settings/models/clipboard_groups.dart';
import 'package:zime_android_settings/models/clipboard_sync.dart';
import 'package:zime_android_settings/models/dictionary_settings.dart';
import 'package:zime_android_settings/models/double_pinyin_settings.dart';
import 'package:zime_android_settings/models/gesture_settings.dart';
import 'package:zime_android_settings/models/hardware_keyboard.dart';
import 'package:zime_android_settings/models/key_effect.dart';
import 'package:zime_android_settings/models/language_input_settings.dart';
import 'package:zime_android_settings/models/language_settings.dart';
import 'package:zime_android_settings/models/log_viewer.dart';
import 'package:zime_android_settings/models/model_local_settings.dart';
import 'package:zime_android_settings/models/schema_settings.dart';
import 'package:zime_android_settings/models/settings_overview.dart';
import 'package:zime_android_settings/models/smart_prediction.dart';
import 'package:zime_android_settings/models/speech_settings.dart';
import 'package:zime_android_settings/models/storage_space.dart';
import 'package:zime_android_settings/models/theme_settings.dart';
import 'package:zime_android_settings/models/typing_stats.dart';
import 'package:zime_android_settings/models/webdav_settings.dart';
import 'package:zime_android_settings/about_settings_page.dart';
import 'package:zime_android_settings/about_document_pages.dart';
import 'package:zime_android_settings/backup_settings_page.dart';
import 'package:zime_android_settings/language_settings_page.dart';
import 'package:zime_android_settings/language_input_pages.dart';
import 'package:zime_android_settings/clipboard_sync_settings_page.dart';
import 'package:zime_android_settings/dictionary_settings_page.dart';
import 'package:zime_android_settings/layout_settings_page.dart';
import 'package:zime_android_settings/speech_settings_page.dart';
import 'package:zime_android_settings/theme_settings_page.dart';
import 'package:zime_android_settings/schema_settings_page.dart';
import 'package:zime_android_settings/webdav_settings_page.dart';
import 'package:zime_android_settings/hardware_keyboard_settings_page.dart';
import 'package:zime_android_settings/storage_space_page.dart';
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
  final List<(bool, String, String, String, String)> speechVoiceAiWrites = [];
  final List<int> speechVoiceAiTimeoutWrites = [];
  int speechVoiceAiTests = 0;
  String speechVoiceAiTestResult = '可用（12-23 10:00 测试）';
  final List<(String, String, String, String, String, String)>
  speechOnlineConfigWrites = [];
  int speechOnlineTests = 0;
  String speechOnlineTestStatus = '可用，连接正常';
  final List<String> speechOnlineRouteWrites = [];
  final List<bool> speechPreferOnlineWrites = [];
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
  Object? languageInputLoadError;
  int languageInputSettingsCalls = 0;
  final List<(String, String, Object)> languageInputWrites = [];
  final Map<String, LanguageInputSettingsData> languageInputData = {
    'chinese': _languageInputData('chinese'),
    'english': _languageInputData('english'),
    'japanese': _languageInputData('japanese'),
  };
  Object? doublePinyinLoadError;
  int doublePinyinSettingsCalls = 0;
  final List<(String, bool)> doublePinyinFlagWrites = [];
  final List<(String, bool)> doublePinyinEnabledWrites = [];
  final List<String> doublePinyinCopies = [];
  final List<DoublePinyinSchemeData> doublePinyinSaves = [];
  final List<String> doublePinyinDeletes = [];
  DoublePinyinSettingsData doublePinyinData = _doublePinyinSettingsData();
  Object? schemaLoadError;
  int schemaSettingsCalls = 0;
  final List<bool> schemaImportWarningWrites = [];
  int schemaImportCalls = 0;
  final List<String> schemaToggleWrites = [];
  final List<String> schemaSelectWrites = [];
  final List<(String, String?)> schemaLanguageAssignWrites = [];
  final List<List<String>> schemaReorderWrites = [];
  int schemaDeployCalls = 0;
  int schemaClearDeployReportCalls = 0;
  int schemaClearImportReportCalls = 0;
  final List<String> schemaPackageInstalls = [];
  final List<String> schemaPackageDeletes = [];
  final List<String> schemaPackageUninstalls = [];
  final List<String> schemaPunctuationDismissals = [];
  final List<bool> schemaConflictConfirms = [];
  int schemaConflictCancels = 0;
  String? schemaDeployFailureReport;
  String? schemaImportResultReport;
  SchemaSettingsData schemaData = _schemaData();
  Object? modelLocalLoadError;
  int modelLocalSettingsCalls = 0;
  int modelLocalRefreshCalls = 0;
  final List<bool> modelAutoUpdateWrites = [];
  final List<String> modelRegionWrites = [];
  final List<String> modelLocalDeletes = [];
  final List<String> modelUnknownDeletes = [];
  int modelImportFileCalls = 0;
  int modelImportFolderCalls = 0;
  String modelImportMessage = '已导入：整句模型';
  Completer<void>? modelImportGate;
  ModelLocalSettingsData modelLocalData = _modelLocalData();
  BackupSettingsData backupSettings = const BackupSettingsData(
    includePersonal: false,
    includeClipboardHistory: false,
    webdavConfigured: false,
  );
  bool backupLoadError = false;
  final List<bool> backupPersonalWrites = [];
  final List<bool> backupClipboardWrites = [];
  int backupExportZipCalls = 0;
  String? backupExportZipResult = '备份已导出';
  int backupImportCalls = 0;
  BackupImportResult backupImportResult = const BackupImportResult(
    kind: 'none',
    token: null,
    message: null,
    plan: null,
  );
  final List<String> backupAppliedZips = [];
  String backupApplyZipMessage = '恢复完成，设置已生效';
  int backupExportKeysCalls = 0;
  String? backupExportKeysResult = '自定义按键备份已导出';
  int backupReadKeysCalls = 0;
  BackupImportResult backupReadKeysResult = const BackupImportResult(
    kind: 'none',
    token: null,
    message: null,
    plan: null,
  );
  final List<String> backupAppliedKeys = [];
  String backupApplyKeysMessage = '自定义按键已恢复';
  int backupExportPortableCalls = 0;
  String? backupExportPortableResult = '已导出跨端备份';
  int backupReadPortableCalls = 0;
  BackupImportResult backupReadPortableResult = const BackupImportResult(
    kind: 'none',
    token: null,
    message: null,
    plan: null,
  );
  final List<(String, bool, bool, bool)> backupMerges = [];
  String backupMergeMessage = '合并完成：已合并 2 条短语';
  final List<String> backupDiscards = [];
  final List<(String, bool)> hardwareToggleWrites = [];
  final List<String> hardwareArrowWrites = [];
  final List<String> hardwareCandidateWrites = [];
  final List<String?> hardwareEdgeWrites = [];
  final List<List<String>> hardwareSymbolWrites = [];
  final List<(String, bool)> hardwarePassthroughWrites = [];
  Object? hardwareLoadError;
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
  StorageSpaceData storageData = _storageSpaceData();
  bool storageLoadError = false;
  Object? storageClearError;
  String? storageClearMessage;
  final List<(String, String)> storageClears = [];
  int storageMemoryRefreshes = 0;
  int releaseVoiceCalls = 0;
  Object? releaseVoiceError;
  String releaseVoiceMessage = '语音模型已释放，空出 90 MB';
  LogViewerData logViewerData = _logViewerData();
  LogFileContent logFileContent = _logFileContent();
  bool logLoadError = false;
  bool logReadError = false;
  bool logDeleteError = false;
  bool logShareError = false;
  bool logSaveError = false;
  final List<String> logReads = [];
  final List<String> logDeletes = [];
  int logClearAllCalls = 0;
  final List<String> logShares = [];
  final List<String> logSaves = [];
  WebDavSettingsData webDavData = _webDavSettingsData();
  bool webDavLoadError = false;
  final List<(String, String, String, String, String)> webDavSaves = [];
  String webDavTestResult = '已保存，连接正常';
  final List<(bool, bool)> webDavOptionWrites = [];
  String webDavUploadName = 'ZIME备份-2026-12-23-103005.zip';
  final List<(bool, bool)> webDavUploadBackupWrites = [];
  List<WebDavBackupEntry> webDavBackups = _webDavBackupEntries();
  int webDavListCalls = 0;
  String webDavUploadPortableResult =
      '已上传「ZIME-Android-2026-12-23-103005.json」';
  final List<bool> webDavUploadPortableWrites = [];
  WebDavPortablePlan webDavPortablePlan = _webDavPortablePlan();
  final List<String> webDavPortableReads = [];
  final List<(String, bool, bool, bool)> webDavMerges = [];
  final List<String> webDavDiscards = [];
  final List<String> webDavRestores = [];
  final List<String> webDavDeletes = [];
  int checkAppUpdateCalls = 0;
  final List<bool> autoCheckWrites = [];
  int cancelAppUpdateCalls = 0;
  int installAppUpdateCalls = 0;
  int typingStatsTextShares = 0;
  final List<(int, int, int, int)> typingStatsCardShares = [];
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
  String? initialRoute;
  int closeSettingsCalls = 0;
  ClipboardGroupsData clipboardGroups = _clipboardGroupsData();
  String? clipboardGroupEntry;
  int clipboardGroupEntryCalls = 0;
  int _clipboardGroupSeq = 1;
  String? clipboardGroupMutationError;
  final List<(String, bool)> clipboardCategoryHiddenWrites = [];
  final List<List<String>> clipboardGroupOrderWrites = [];
  final List<(String, String?)> clipboardGroupAdds = [];
  final List<(String, String)> clipboardGroupRenames = [];
  final List<String> clipboardGroupDeletes = [];
  int clipboardEnterCalls = 0;
  int clipboardLeaveCalls = 0;
  final List<bool> clipboardHistoryEnabledWrites = [];
  final List<(int, int)> clipboardHistoryLimitWrites = [];
  final List<(int, int)> clipboardHistoryRemovedChecks = [];
  int clipboardHistoryRemovedResult = 0;
  final List<bool> lanHubWrites = [];
  final List<String> lanKickWrites = [];
  final List<String> lanUnkickWrites = [];
  int lanClearKickedCalls = 0;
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
  final List<String> localSendPairPeers = [];
  int localSendCancelPairingCalls = 0;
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
  final List<String> openedNativeTools = [];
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
  Future<StorageSpaceData> getStorageSpace() async {
    if (storageLoadError) throw Exception('load failed');
    return storageData;
  }

  @override
  Future<StorageClearResult> clearStorageCategory(
    String categoryId,
    String title,
  ) async {
    storageClears.add((categoryId, title));
    if (storageClearError != null) throw storageClearError!;
    final categories = [
      for (final category in storageData.categories)
        if (category.id == categoryId)
          StorageCategory(
            id: category.id,
            title: category.title,
            description: category.description,
            sizeBytes: 0,
            clearable: category.clearable,
            navigable: category.navigable,
          )
        else
          category,
    ];
    storageData = StorageSpaceData(
      categories: categories,
      memory: storageData.memory,
    );
    return StorageClearResult(
      message: storageClearMessage ?? '$title 已清理',
      categories: categories,
      memory: storageData.memory,
    );
  }

  @override
  Future<StorageMemorySnapshot?> refreshStorageMemory() async {
    storageMemoryRefreshes++;
    return storageData.memory;
  }

  @override
  Future<StorageReleaseVoiceResult> releaseVoiceMemory() async {
    releaseVoiceCalls++;
    if (releaseVoiceError != null) throw releaseVoiceError!;
    final memory = storageData.memory;
    StorageMemorySnapshot? updated;
    if (memory != null) {
      updated = StorageMemorySnapshot(
        processes: [
          for (final process in memory.processes)
            if (process.isVoice)
              StorageProcessUse(
                processName: process.processName,
                title: process.title,
                pssBytes: 30 * 1024 * 1024,
                isVoice: true,
              )
            else
              process,
        ],
        availBytes: memory.availBytes,
        totalBytes: memory.totalBytes,
        lowMemory: memory.lowMemory,
        apkBytes: memory.apkBytes,
      );
      storageData = StorageSpaceData(
        categories: storageData.categories,
        memory: updated,
      );
    }
    return StorageReleaseVoiceResult(
      message: releaseVoiceMessage,
      memory: updated ?? memory,
    );
  }

  @override
  Future<LogViewerData> getLogFiles() async {
    if (logLoadError) throw Exception('load failed');
    return logViewerData;
  }

  @override
  Future<LogFileContent> readLogFile(String name) async {
    if (logReadError) throw Exception('read failed');
    logReads.add(name);
    return LogFileContent(
      name: name,
      lines: logFileContent.lines,
      truncated: logFileContent.truncated,
    );
  }

  @override
  Future<void> deleteLogFile(String name) async {
    if (logDeleteError) throw Exception('delete failed');
    logDeletes.add(name);
    logViewerData = LogViewerData(
      directory: logViewerData.directory,
      files: [
        for (final file in logViewerData.files)
          if (file.name != name) file,
      ],
    );
  }

  @override
  Future<void> clearAllLogs() async {
    logClearAllCalls++;
    logViewerData = LogViewerData(
      directory: logViewerData.directory,
      files: const [],
    );
  }

  @override
  Future<void> shareLogFile(String name) async {
    if (logShareError) throw Exception('share failed');
    logShares.add(name);
  }

  @override
  Future<String> saveLogFile(String name) async {
    if (logSaveError) throw Exception('save failed');
    logSaves.add(name);
    return 'Download/$name';
  }

  @override
  Future<WebDavSettingsData> getWebDavSettings() async {
    if (webDavLoadError) throw Exception('load failed');
    return webDavData;
  }

  @override
  Future<bool> saveWebDavConfig({
    required String url,
    required String user,
    required String password,
    required String folder,
    required String passphrase,
  }) async {
    webDavSaves.add((url, user, password, folder, passphrase));
    final trimmedUrl = url.trim();
    final configured =
        trimmedUrl.startsWith('http://') || trimmedUrl.startsWith('https://');
    webDavData = WebDavSettingsData(
      url: trimmedUrl,
      user: user.trim(),
      password: password,
      folder: folder.trim().isEmpty ? 'ZIME' : folder.trim(),
      passphrase: passphrase.trim(),
      configured: configured,
      includePersonal: webDavData.includePersonal,
      includeClipboardHistory: webDavData.includeClipboardHistory,
    );
    return configured;
  }

  @override
  Future<String> testWebDavConnection() async => webDavTestResult;

  @override
  Future<void> setWebDavBackupOptions({
    required bool includePersonal,
    required bool includeClipboardHistory,
  }) async {
    webDavOptionWrites.add((includePersonal, includeClipboardHistory));
    webDavData = WebDavSettingsData(
      url: webDavData.url,
      user: webDavData.user,
      password: webDavData.password,
      folder: webDavData.folder,
      passphrase: webDavData.passphrase,
      configured: webDavData.configured,
      includePersonal: includePersonal,
      includeClipboardHistory: includeClipboardHistory,
    );
  }

  @override
  Future<String> webdavUploadBackup({
    required bool includePersonal,
    required bool includeClipboardHistory,
  }) async {
    webDavUploadBackupWrites.add((includePersonal, includeClipboardHistory));
    return webDavUploadName;
  }

  @override
  Future<List<WebDavBackupEntry>> webdavListBackups() async {
    webDavListCalls++;
    return webDavBackups;
  }

  @override
  Future<String> webdavUploadPortable({required bool includePersonal}) async {
    webDavUploadPortableWrites.add(includePersonal);
    return webDavUploadPortableResult;
  }

  @override
  Future<WebDavPortablePlan> webdavReadPortable(String name) async {
    webDavPortableReads.add(name);
    return webDavPortablePlan;
  }

  @override
  Future<String> webdavMergePortable(
    String token, {
    required bool input,
    required bool display,
    required bool personal,
  }) async {
    webDavMerges.add((token, input, display, personal));
    return '合并完成，新增 1 个词库，请到词库管理应用更改';
  }

  @override
  Future<void> webdavDiscardPortable(String token) async {
    webDavDiscards.add(token);
  }

  @override
  Future<String> webdavRestoreBackup(String name) async {
    webDavRestores.add(name);
    return '恢复完成，设置已生效';
  }

  @override
  Future<void> webdavDeleteBackup(String name) async {
    webDavDeletes.add(name);
    webDavBackups = [
      for (final entry in webDavBackups)
        if (entry.name != name) entry,
    ];
  }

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
    if (name == 'chineseKeyLabelsUpper' || name == 'englishKeyLabelsUpper') {
      gestureData = _gestureData(
        spaceHold: gestureData.cursor.spaceHold,
        sttEnabled: gestureData.cursor.sttEnabled,
        chineseKeyLabelsUpper: name == 'chineseKeyLabelsUpper'
            ? enabled
            : gestureData.shared.chineseKeyLabelsUpper,
        englishKeyLabelsUpper: name == 'englishKeyLabelsUpper'
            ? enabled
            : gestureData.shared.englishKeyLabelsUpper,
      );
    }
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
    if (name == 'spaceHold') {
      gestureData = _gestureData(spaceHold: value, sttEnabled: false);
    }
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
  Future<LanguageInputSettingsData> getLanguageInputSettings(
    String kind,
  ) async {
    if (languageInputLoadError != null) throw languageInputLoadError!;
    languageInputSettingsCalls++;
    final data = languageInputData[kind];
    if (data == null) throw StateError('unknown kind $kind');
    return data;
  }

  @override
  Future<LanguageInputSettingsData> setLanguageInputSetting(
    String kind,
    String name,
    Object value,
  ) async {
    languageInputWrites.add((kind, name, value));
    final current = languageInputData[kind];
    if (current == null) throw StateError('unknown kind $kind');
    final toggles = {...current.toggles};
    var fuzzyItems = current.fuzzyItems;
    var longVowelKey = current.longVowelKey;
    var typoLead = current.typoLead;
    var typoDigit = current.typoDigit;
    if (value is bool) {
      if (name.startsWith('fuzzy:')) {
        final id = name.substring('fuzzy:'.length);
        fuzzyItems = [
          for (final item in current.fuzzyItems)
            if (item.id == id)
              LanguageInputFuzzyItem(
                id: item.id,
                title: item.title,
                example: item.example,
                enabled: value,
              )
            else
              item,
        ];
      } else {
        toggles[name] = value;
      }
    } else if (value is String) {
      switch (name) {
        case 'longVowelKey':
          longVowelKey = value;
        case 'typoLead':
          typoLead = value;
        case 'typoDigit':
          typoDigit = value;
      }
    }
    final updated = LanguageInputSettingsData(
      toggles: toggles,
      longVowelKey: longVowelKey,
      hasCylm: current.hasCylm,
      supportFullPinyin: current.supportFullPinyin,
      supportDoublePinyin: current.supportDoublePinyin,
      supportNineKey: current.supportNineKey,
      showDoublePinyinCorrection: current.showDoublePinyinCorrection,
      typoLead: typoLead,
      typoDigit: typoDigit,
      leadOptions: current.leadOptions,
      digitOptions: current.digitOptions,
      leadText: current.leadText,
      typoEffects: current.typoEffects,
      digitText: current.digitText,
      typoSummary: current.typoSummary,
      fuzzyItems: fuzzyItems,
      usingDoublePinyin: current.usingDoublePinyin,
      usingNineKey: current.usingNineKey,
    );
    languageInputData[kind] = updated;
    return updated;
  }

  @override
  Future<DoublePinyinSettingsData> getDoublePinyinSettings() async {
    if (doublePinyinLoadError != null) throw doublePinyinLoadError!;
    doublePinyinSettingsCalls++;
    return doublePinyinData;
  }

  @override
  Future<DoublePinyinSettingsData> setDoublePinyinFlag(
    String name,
    bool value,
  ) async {
    doublePinyinFlagWrites.add((name, value));
    doublePinyinData = _copyDoublePinyinSettings(
      doublePinyinData,
      abbreviation: name == 'abbreviation' ? value : null,
      showFullPinyin: name == 'showFullPinyin' ? value : null,
      semicolonOnShift: name == 'semicolonOnShift' ? value : null,
    );
    return doublePinyinData;
  }

  @override
  Future<DoublePinyinSchemeData> copyDoublePinyinScheme(String id) async {
    doublePinyinCopies.add(id);
    final source = doublePinyinData.schemes.firstWhere((s) => s.id == id);
    final serial = doublePinyinCopies.length.toRadixString(16).padLeft(32, '0');
    final names = doublePinyinData.schemes.map((s) => s.name).toSet();
    var name = '我的双拼';
    var suffix = 2;
    while (names.contains(name)) {
      name = '我的双拼 $suffix';
      suffix++;
    }
    return DoublePinyinSchemeData(
      id: 'custom_shuangpin_$serial',
      name: name,
      custom: true,
      ownLayout: null,
      usesSemicolon: source.usesSemicolon,
      preview: source.preview,
      collisionCount: 0,
      enabled: false,
      t9Id: 'custom_shuangpin_${serial}_t9',
      t9Enabled: false,
      copyAllowed: true,
      ownKeyRows: const [],
      initials: source.initials,
      finals: source.finals,
      zero: source.zero,
      plainInitials: const {},
    );
  }

  @override
  Future<DoublePinyinSettingsData> setDoublePinyinEnabled(
    String id,
    bool enabled,
  ) async {
    doublePinyinEnabledWrites.add((id, enabled));
    final schemes = [
      for (final scheme in doublePinyinData.schemes)
        if (scheme.id == id)
          _copyDoublePinyinScheme(scheme, enabled: enabled)
        else if (scheme.t9Id == id)
          _copyDoublePinyinScheme(scheme, t9Enabled: enabled)
        else
          scheme,
    ];
    doublePinyinData = _copyDoublePinyinSettings(
      doublePinyinData,
      schemes: schemes,
    );
    return doublePinyinData;
  }

  @override
  Future<DoublePinyinSettingsData> saveDoublePinyinScheme(
    DoublePinyinSchemeData scheme,
  ) async {
    final saving = scheme.copyWith(name: scheme.name.trim());
    doublePinyinSaves.add(saving);
    final saved = DoublePinyinSchemeData(
      id: saving.id,
      name: saving.name,
      custom: true,
      ownLayout: null,
      usesSemicolon: saving.finals.values.contains(';'),
      preview: saving.preview,
      collisionCount: doublePinyinData.collisionsFor(saving).length,
      enabled: true,
      t9Id: saving.t9Id,
      t9Enabled: saving.t9Enabled,
      copyAllowed: true,
      ownKeyRows: const [],
      initials: saving.initials,
      finals: saving.finals,
      zero: saving.zero,
      plainInitials: saving.plainInitials,
    );
    final exists = doublePinyinData.schemes.any((s) => s.id == saved.id);
    final schemes = exists
        ? [
            for (final scheme in doublePinyinData.schemes)
              if (scheme.id == saved.id) saved else scheme,
          ]
        : [...doublePinyinData.schemes, saved];
    doublePinyinData = _copyDoublePinyinSettings(
      doublePinyinData,
      schemes: schemes,
    );
    return doublePinyinData;
  }

  @override
  Future<DoublePinyinSettingsData> deleteDoublePinyinScheme(String id) async {
    doublePinyinDeletes.add(id);
    doublePinyinData = _copyDoublePinyinSettings(
      doublePinyinData,
      schemes: doublePinyinData.schemes
          .where((scheme) => scheme.id != id)
          .toList(),
    );
    return doublePinyinData;
  }

  @override
  Future<SchemaSettingsData> getSchemaSettings() async {
    if (schemaLoadError != null) throw schemaLoadError!;
    schemaSettingsCalls++;
    final result = schemaData;
    schemaData = _copySchemaSettings(schemaData, clearToast: true);
    return result;
  }

  @override
  Future<SchemaSettingsData> setSchemaImportWarningDismissed(
    bool dismissed,
  ) async {
    schemaImportWarningWrites.add(dismissed);
    schemaData = _copySchemaSettings(
      schemaData,
      importWarningDismissed: dismissed,
      clearToast: true,
    );
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> importSchemaFiles() async {
    schemaImportCalls++;
    final report = schemaImportResultReport;
    schemaData = _copySchemaSettings(
      schemaData,
      importReport: report,
      clearImportReport: report == null,
      clearToast: true,
    );
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> toggleSchema(String id) async {
    schemaToggleWrites.add(id);
    final rows = schemaData.enabledRows;
    final disabled = schemaData.disabledSchemas;
    final enabledRow = rows.where((row) => row.id == id).firstOrNull;
    if (enabledRow != null) {
      if (id != 'english' && rows.where((row) => !row.isBuiltIn).length <= 1) {
        schemaData = _copySchemaSettings(schemaData, toast: '至少启用一个方案');
        return schemaData;
      }
      final updated = _copySchemaEntry(
        enabledRow,
        enabled: false,
        isCurrent: false,
        clearStatus: true,
      );
      schemaData = _copySchemaSettings(
        schemaData,
        enabledRows: rows.where((row) => row.id != id).toList(),
        disabledSchemas: [...disabled, updated],
        enabledIds: schemaData.enabledIds.where((item) => item != id).toList(),
        clearToast: true,
      );
      return schemaData;
    }
    final offRow = disabled.where((row) => row.id == id).firstOrNull;
    if (offRow == null) {
      schemaData = _copySchemaSettings(schemaData, clearToast: true);
      return schemaData;
    }
    final updated = _copySchemaEntry(
      offRow,
      enabled: true,
      status: const SchemaApplyStatusData(text: '已生效', isError: false),
    );
    schemaData = _copySchemaSettings(
      schemaData,
      enabledRows: [...rows, updated],
      disabledSchemas: disabled.where((row) => row.id != id).toList(),
      enabledIds: [...schemaData.enabledIds, id],
      clearToast: true,
    );
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> selectSchema(String id) async {
    schemaSelectWrites.add(id);
    final target = schemaData.enabledRows
        .where((row) => row.id == id)
        .firstOrNull;
    if (schemaData.currentSchema == id || target == null) {
      schemaData = _copySchemaSettings(schemaData, clearToast: true);
      return schemaData;
    }
    schemaData = _copySchemaSettings(
      schemaData,
      currentSchema: id,
      enabledRows: [
        for (final row in schemaData.enabledRows)
          _copySchemaEntry(row, isCurrent: row.id == id),
      ],
      toast: '已切换到${target.name}',
    );
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> setSchemaLanguage(
    String schemaId,
    String? languageId,
  ) async {
    schemaLanguageAssignWrites.add((schemaId, languageId));
    final choice = schemaData.languageChoices
        .where((item) => item.id == languageId)
        .firstOrNull;
    final languageName = choice?.name ?? schemaData.unspecifiedLanguageName;
    SchemaEntryData update(SchemaEntryData row) {
      if (row.id != schemaId) return row;
      return _copySchemaEntry(
        row,
        languageId: languageId ?? schemaData.unspecifiedLanguageId,
        languageName: languageName,
        languageChosen: languageId != null,
        languageActionLabel: languageId != null ? '修改语言' : '选择语言',
      );
    }

    schemaData = _copySchemaSettings(
      schemaData,
      enabledRows: schemaData.enabledRows.map(update).toList(),
      disabledSchemas: schemaData.disabledSchemas.map(update).toList(),
      clearToast: true,
    );
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> reorderSchemas(List<String> ids) async {
    schemaReorderWrites.add(ids);
    final byId = {for (final row in schemaData.enabledRows) row.id: row};
    final ordered = [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
      for (final row in schemaData.enabledRows)
        if (!ids.contains(row.id)) row,
    ];
    schemaData = _copySchemaSettings(
      schemaData,
      enabledRows: ordered,
      clearToast: true,
    );
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> deploySchema() async {
    schemaDeployCalls++;
    final failure = schemaDeployFailureReport;
    schemaData = _copySchemaSettings(
      schemaData,
      isDeploying: false,
      deployReport: failure,
      clearDeployReport: failure == null,
      toast: failure == null ? '部署完成' : null,
      clearToast: failure != null,
    );
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> clearSchemaDeployReport() async {
    schemaClearDeployReportCalls++;
    schemaData = _copySchemaSettings(schemaData, clearDeployReport: true);
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> clearSchemaImportReport() async {
    schemaClearImportReportCalls++;
    schemaData = _copySchemaSettings(schemaData, clearImportReport: true);
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> installSchemaPackage(String packageId) async {
    schemaPackageInstalls.add(packageId);
    String? name;
    final packages = [
      for (final pkg in schemaData.packages)
        if (pkg.packageId == packageId)
          (() {
            name = pkg.displayName;
            return _copySchemaPackage(
              pkg,
              installed: true,
              missingPunctuation: false,
            );
          })()
        else
          pkg,
    ];
    schemaData = _copySchemaSettings(
      schemaData,
      packages: packages,
      toast: '已安装「${name ?? packageId}」，正在应用，稍等就能在键盘上用',
    );
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> deleteSchemaPackage(String packageId) async {
    schemaPackageDeletes.add(packageId);
    schemaData = _copySchemaSettings(
      schemaData,
      packages: schemaData.packages
          .where((pkg) => pkg.packageId != packageId)
          .toList(),
      toast: '已删除',
    );
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> uninstallSchemaPackage(String packageId) async {
    schemaPackageUninstalls.add(packageId);
    schemaData = _copySchemaSettings(
      schemaData,
      packages: [
        for (final pkg in schemaData.packages)
          if (pkg.packageId == packageId)
            _copySchemaPackage(pkg, installed: false)
          else
            pkg,
      ],
      toast: '已卸载',
    );
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> dismissSchemaPunctuationHint(
    String packageId,
  ) async {
    schemaPunctuationDismissals.add(packageId);
    schemaData = _copySchemaSettings(
      schemaData,
      packages: [
        for (final pkg in schemaData.packages)
          if (pkg.packageId == packageId)
            _copySchemaPackage(pkg, missingPunctuation: false)
          else
            pkg,
      ],
      clearToast: true,
    );
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> confirmSchemaConflict(bool keepUserConfig) async {
    schemaConflictConfirms.add(keepUserConfig);
    schemaData = _copySchemaSettings(
      schemaData,
      clearConflict: true,
      toast: keepUserConfig ? '已安装，保留了个人配置' : '已安装',
    );
    return schemaData;
  }

  @override
  Future<SchemaSettingsData> cancelSchemaConflict() async {
    schemaConflictCancels++;
    schemaData = _copySchemaSettings(schemaData, clearConflict: true);
    return schemaData;
  }

  @override
  Future<ModelLocalSettingsData> getModelLocalSettings() async {
    if (modelLocalLoadError != null) throw modelLocalLoadError!;
    modelLocalSettingsCalls++;
    final result = modelLocalData;
    modelLocalData = _copyModelLocalSettings(modelLocalData, clearToast: true);
    return result;
  }

  @override
  Future<ModelLocalSettingsData> refreshModelLocalSettings() async {
    modelLocalRefreshCalls++;
    modelLocalData = _copyModelLocalSettings(
      modelLocalData,
      refreshing: false,
      clearToast: true,
    );
    return modelLocalData;
  }

  @override
  Future<ModelLocalSettingsData> setModelAutoUpdate(bool enabled) async {
    modelAutoUpdateWrites.add(enabled);
    modelLocalData = _copyModelLocalSettings(
      modelLocalData,
      autoUpdate: enabled,
      clearToast: true,
    );
    return modelLocalData;
  }

  @override
  Future<ModelLocalSettingsData> setModelDownloadRegion(String region) async {
    modelRegionWrites.add(region);
    modelLocalData = _copyModelLocalSettings(
      modelLocalData,
      downloadRegion: region,
      downloadRegions: [
        for (final option in modelLocalData.downloadRegions)
          ModelDownloadRegionOptionData(
            name: option.name,
            label: option.label,
            description: option.description,
            selected: option.name == region,
          ),
      ],
      clearToast: true,
    );
    return modelLocalData;
  }

  @override
  Future<ModelLocalSettingsData> deleteLocalModel(String modelId) async {
    modelLocalDeletes.add(modelId);
    modelLocalData = _copyModelLocalSettings(
      modelLocalData,
      models: modelLocalData.models
          .where((model) => model.id != modelId)
          .toList(),
      toast: '模型已删除',
    );
    return modelLocalData;
  }

  @override
  Future<ModelLocalSettingsData> deleteModelUnknownFiles(String modelId) async {
    modelUnknownDeletes.add(modelId);
    modelLocalData = _copyModelLocalSettings(
      modelLocalData,
      unknownItems: modelLocalData.unknownItems
          .where((item) => item.modelId != modelId)
          .toList(),
      toast: '已删除',
    );
    return modelLocalData;
  }

  @override
  Future<ModelLocalSettingsData> importModelFiles() async {
    modelImportFileCalls++;
    final gate = modelImportGate;
    if (gate != null) await gate.future;
    modelLocalData = _copyModelLocalSettings(
      modelLocalData,
      toast: modelImportMessage,
    );
    return modelLocalData;
  }

  @override
  Future<ModelLocalSettingsData> importModelFolder() async {
    modelImportFolderCalls++;
    final gate = modelImportGate;
    if (gate != null) await gate.future;
    modelLocalData = _copyModelLocalSettings(
      modelLocalData,
      toast: modelImportMessage,
    );
    return modelLocalData;
  }

  @override
  Future<BackupSettingsData> getBackupSettings() async {
    if (backupLoadError) throw Exception('load failed');
    return backupSettings;
  }

  @override
  Future<BackupSettingsData> setBackupIncludePersonal(bool enabled) async {
    backupPersonalWrites.add(enabled);
    backupSettings = BackupSettingsData(
      includePersonal: enabled,
      includeClipboardHistory: backupSettings.includeClipboardHistory,
      webdavConfigured: backupSettings.webdavConfigured,
    );
    return backupSettings;
  }

  @override
  Future<BackupSettingsData> setBackupIncludeClipboardHistory(
    bool enabled,
  ) async {
    backupClipboardWrites.add(enabled);
    backupSettings = BackupSettingsData(
      includePersonal: backupSettings.includePersonal,
      includeClipboardHistory: enabled,
      webdavConfigured: backupSettings.webdavConfigured,
    );
    return backupSettings;
  }

  @override
  Future<String?> exportBackupZip() async {
    backupExportZipCalls++;
    return backupExportZipResult;
  }

  @override
  Future<BackupImportResult> importBackupFile() async {
    backupImportCalls++;
    return backupImportResult;
  }

  @override
  Future<String> applyBackupZip(String token) async {
    backupAppliedZips.add(token);
    return backupApplyZipMessage;
  }

  @override
  Future<String?> exportBackupKeys() async {
    backupExportKeysCalls++;
    return backupExportKeysResult;
  }

  @override
  Future<BackupImportResult> readBackupKeys() async {
    backupReadKeysCalls++;
    return backupReadKeysResult;
  }

  @override
  Future<String> applyBackupKeys(String token) async {
    backupAppliedKeys.add(token);
    return backupApplyKeysMessage;
  }

  @override
  Future<void> discardBackupPlan(String token) async {
    backupDiscards.add(token);
  }

  @override
  Future<String?> exportBackupPortable() async {
    backupExportPortableCalls++;
    return backupExportPortableResult;
  }

  @override
  Future<BackupImportResult> readBackupPortable() async {
    backupReadPortableCalls++;
    return backupReadPortableResult;
  }

  @override
  Future<String> mergeBackupPortable(
    String token, {
    required bool input,
    required bool display,
    required bool personal,
  }) async {
    backupMerges.add((token, input, display, personal));
    return backupMergeMessage;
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
  Future<Map<String,dynamic>> voiceMemory(Map<String,dynamic> command) async =>
      {'enabled':true,'total':0};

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
              row.copyWith(
                manualChoice: choiceId,
                clearManual: choiceId == null,
              )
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
  Future<SpeechSettingsData> setSpeechVoiceAiConfig({
    required bool enabled,
    required String baseUrl,
    required String apiKey,
    required String model,
    required String modeId,
  }) async {
    speechVoiceAiWrites.add((enabled, baseUrl, apiKey, model, modeId));
    final ai = speechData.voiceAi;
    final configured =
        baseUrl.trim().isNotEmpty &&
        apiKey.trim().isNotEmpty &&
        model.trim().isNotEmpty;
    final provider = ai.presets
        .where((preset) => preset.baseUrl == baseUrl)
        .map((preset) => preset.name)
        .firstOrNull;
    final mode = ai.modes.any((item) => item.id == modeId) ? modeId : ai.mode;
    speechData = speechData.copyWith(
      voiceAi: ai.copyWith(
        enabled: enabled,
        configured: configured,
        providerLabel: provider ?? '自定义接口',
        status: configured ? '未测试' : '未配置',
        baseUrl: baseUrl,
        apiKey: apiKey,
        model: model,
        mode: mode,
      ),
    );
    return speechData;
  }

  @override
  Future<SpeechSettingsData> setSpeechVoiceAiTimeout(int timeoutMs) async {
    speechVoiceAiTimeoutWrites.add(timeoutMs);
    speechData = speechData.copyWith(
      voiceAi: speechData.voiceAi.copyWith(timeoutMs: timeoutMs),
    );
    return speechData;
  }

  @override
  Future<String> testSpeechVoiceAi() async {
    speechVoiceAiTests++;
    final status = speechVoiceAiTestResult;
    speechData = speechData.copyWith(
      voiceAi: speechData.voiceAi.copyWith(status: status),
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
    );
    return speechData;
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
  Future<HardwareKeyboardData> getHardwareKeyboardSettings() async {
    final error = hardwareLoadError;
    if (error != null) throw error;
    return hardwareData;
  }

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardToggle(
    String name,
    bool enabled,
  ) async {
    hardwareToggleWrites.add((name, enabled));
    hardwareData = switch (name) {
      'ctrl_space' => _hardwareCopy(hardwareData, ctrlSpace: enabled),
      'shift_tap' => _hardwareCopy(hardwareData, shiftTap: enabled),
      'tool_shortcuts' => _hardwareCopy(hardwareData, toolShortcuts: enabled),
      'page_minus_equals' => _hardwareCopy(
        hardwareData,
        pageMinusEquals: enabled,
      ),
      'page_brackets' => _hardwareCopy(hardwareData, pageBrackets: enabled),
      'page_comma_period' => _hardwareCopy(
        hardwareData,
        pageCommaPeriod: enabled,
      ),
      'bottom_bar' => _hardwareCopy(hardwareData, bottomBar: enabled),
      'association_in_window' => _hardwareCopy(
        hardwareData,
        associationInWindow: enabled,
      ),
      'avoid_editor' => _hardwareCopy(hardwareData, avoidEditor: enabled),
      'show_screen_keyboard' => _hardwareCopy(
        hardwareData,
        showScreenKeyboard: enabled,
      ),
      'show_toolbar' => _hardwareCopy(hardwareData, showToolbar: enabled),
      'dock_edge' => _hardwareCopy(hardwareData, dockAtEdge: enabled),
      'lock_position' => _hardwareCopy(hardwareData, lockPosition: enabled),
      'toolbar_expanded' => _hardwareCopy(
        hardwareData,
        toolbarExpanded: enabled,
      ),
      'toolbar_punctuation' => _hardwareCopy(
        hardwareData,
        toolbarPunctuation: enabled,
      ),
      'toolbar_emoji' => _hardwareCopy(hardwareData, toolbarEmoji: enabled),
      'toolbar_clipboard' => _hardwareCopy(
        hardwareData,
        toolbarClipboard: enabled,
      ),
      'toolbar_voice' => _hardwareCopy(hardwareData, toolbarVoice: enabled),
      'toolbar_handwriting' => _hardwareCopy(
        hardwareData,
        toolbarHandwriting: enabled,
      ),
      'toolbar_settings' => _hardwareCopy(
        hardwareData,
        toolbarSettings: enabled,
      ),
      'toolbar_symbols_collapsed' => _hardwareCopy(
        hardwareData,
        toolbarSymbolsCollapsed: enabled,
      ),
      'mouse_side_buttons' => _hardwareCopy(
        hardwareData,
        mouseSideButtons: enabled,
      ),
      'gamepad' => _hardwareCopy(hardwareData, gamepad: enabled),
      'game_passthrough' => _hardwareCopy(
        hardwareData,
        gamePassthrough: enabled,
      ),
      'follow_cursor' => _hardwareCopy(
        hardwareData,
        candidateMode: enabled ? 'follow_cursor' : 'free',
      ),
      _ => hardwareData,
    };
    return hardwareData;
  }

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardArrowKeys(
    String value,
  ) async {
    hardwareArrowWrites.add(value);
    hardwareData = _hardwareCopy(hardwareData, arrowKeys: value);
    return hardwareData;
  }

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardCandidateMode(
    String value,
  ) async {
    hardwareCandidateWrites.add(value);
    hardwareData = _hardwareCopy(hardwareData, candidateMode: value);
    return hardwareData;
  }

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardFixedEdge(
    String? value,
  ) async {
    hardwareEdgeWrites.add(value);
    hardwareData = _hardwareCopy(
      hardwareData,
      fixedEdge: value,
      clearEdge: value == null,
    );
    return hardwareData;
  }

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardSymbols(
    List<String> symbols,
  ) async {
    hardwareSymbolWrites.add(symbols);
    hardwareData = _hardwareCopy(hardwareData, toolbarSymbols: symbols);
    return hardwareData;
  }

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardPassthrough(
    String packageName,
    bool enabled,
  ) async {
    hardwarePassthroughWrites.add((packageName, enabled));
    hardwareData = _hardwareCopy(
      hardwareData,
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
  Future<String?> getInitialRoute() async => initialRoute;

  @override
  Future<void> closeSettings() async {
    closeSettingsCalls++;
  }

  @override
  Future<ClipboardGroupsData> getClipboardGroups() async => clipboardGroups;

  @override
  Future<String?> takeClipboardGroupEntry() async {
    clipboardGroupEntryCalls++;
    final entry = clipboardGroupEntry;
    clipboardGroupEntry = null;
    return entry;
  }

  @override
  Future<ClipboardGroupsData> setClipboardGroupCategoryHidden(
    String filter,
    bool hidden,
  ) async {
    clipboardCategoryHiddenWrites.add((filter, hidden));
    clipboardGroups = ClipboardGroupsData(
      tabs: [
        for (final tab in clipboardGroups.tabs)
          if (!tab.isGroup && tab.filter == filter)
            ClipboardGroupTabData(
              key: tab.key,
              kind: tab.kind,
              label: tab.label,
              detail: tab.detail,
              hidden: hidden,
              filter: tab.filter,
            )
          else
            tab,
      ],
      builtInNames: clipboardGroups.builtInNames,
    );
    return clipboardGroups;
  }

  @override
  Future<ClipboardGroupsData> setClipboardGroupOrder(List<String> keys) async {
    clipboardGroupOrderWrites.add(keys);
    final byKey = {for (final tab in clipboardGroups.tabs) tab.key: tab};
    final ordered = [
      for (final key in keys)
        if (byKey[key] != null) byKey[key]!,
      for (final tab in clipboardGroups.tabs)
        if (!keys.contains(tab.key)) tab,
    ];
    clipboardGroups = clipboardGroups.copyWithTabs(ordered);
    return clipboardGroups;
  }

  @override
  Future<ClipboardGroupMutationResult> addClipboardGroup(
    String name,
    String? recordKey,
  ) async {
    clipboardGroupAdds.add((name, recordKey));
    final error = clipboardGroupMutationError;
    if (error != null) {
      return ClipboardGroupMutationResult(data: clipboardGroups, error: error);
    }
    final clean = name.trim();
    final id = 'group-${_clipboardGroupSeq++}';
    final count = recordKey == null ? 0 : 1;
    clipboardGroups = clipboardGroups.copyWithTabs([
      ...clipboardGroups.tabs,
      ClipboardGroupTabData(
        key: 'group:$id',
        kind: 'group',
        label: clean,
        detail: '$count 条',
        hidden: false,
        groupId: id,
        count: count,
      ),
    ]);
    return ClipboardGroupMutationResult(data: clipboardGroups);
  }

  @override
  Future<ClipboardGroupMutationResult> renameClipboardGroup(
    String id,
    String name,
  ) async {
    clipboardGroupRenames.add((id, name));
    final error = clipboardGroupMutationError;
    if (error != null) {
      return ClipboardGroupMutationResult(data: clipboardGroups, error: error);
    }
    final clean = name.trim();
    clipboardGroups = clipboardGroups.copyWithTabs([
      for (final tab in clipboardGroups.tabs)
        if (tab.isGroup && tab.groupId == id)
          ClipboardGroupTabData(
            key: tab.key,
            kind: tab.kind,
            label: clean,
            detail: tab.detail,
            hidden: tab.hidden,
            groupId: tab.groupId,
            count: tab.count,
          )
        else
          tab,
    ]);
    return ClipboardGroupMutationResult(data: clipboardGroups);
  }

  @override
  Future<ClipboardGroupsData> deleteClipboardGroup(String id) async {
    clipboardGroupDeletes.add(id);
    clipboardGroups = clipboardGroups.copyWithTabs([
      for (final tab in clipboardGroups.tabs)
        if (!(tab.isGroup && tab.groupId == id)) tab,
    ]);
    return clipboardGroups;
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
  Future<void> meshCommand(String action, String id) async {}

  @override
  Future<void> kickLanFollower(String id) async {
    lanKickWrites.add(id);
  }

  @override
  Future<void> unkickLanFollower(String id) async {
    lanUnkickWrites.add(id);
  }

  @override
  Future<void> clearLanKicked() async {
    lanClearKickedCalls++;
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
  Future<void> localSendPairPeer(LocalSendPeerData peer) async {
    localSendPairPeers.add(peer.alias);
  }

  @override
  Future<void> localSendDirectMeshConnect(LocalSendPeerData peer) async {
    localSendPairPeers.add('direct:${peer.alias}');
  }

  @override
  Future<void> localSendCancelPairing() async {
    localSendCancelPairingCalls++;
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
  Future<void> openNativeTool(String route) async {
    openedNativeTools.add(route);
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
  bool voiceAiSupported = true,
  bool voiceAiEnabled = false,
  bool voiceAiConfigured = true,
  String voiceAiProvider = 'DeepSeek',
  String voiceAiStatus = '可用',
  int voiceAiTimeoutMs = 600,
  String voiceAiBaseUrl = 'https://api.deepseek.com/v1',
  String voiceAiApiKey = 'sk-ai',
  String voiceAiModel = 'deepseek-chat',
  String voiceAiMode = 'correct',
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
    voiceAi: SpeechVoiceAiData(
      supported: voiceAiSupported,
      enabled: voiceAiEnabled,
      configured: voiceAiConfigured,
      providerLabel: voiceAiProvider,
      status: voiceAiConfigured ? voiceAiStatus : '未配置',
      timeoutMs: voiceAiTimeoutMs,
      timeouts: const [200, 600, 1000],
      baseUrl: voiceAiBaseUrl,
      apiKey: voiceAiApiKey,
      model: voiceAiModel,
      mode: voiceAiMode,
      modes: const [
        SpeechPolishStyle(id: 'correct', label: '仅纠错'),
        SpeechPolishStyle(id: 'smooth', label: '口语润色'),
        SpeechPolishStyle(id: 'formal', label: '职场正式'),
        SpeechPolishStyle(id: 'concise', label: '精简要点'),
        SpeechPolishStyle(id: 'casual', label: '轻松聊天'),
        SpeechPolishStyle(id: 'translate', label: '中英互译'),
      ],
      presets: const [
        SpeechPolishPreset(
          name: 'DeepSeek',
          baseUrl: 'https://api.deepseek.com/v1',
          model: 'deepseek-chat',
        ),
        SpeechPolishPreset(
          name: 'OpenAI',
          baseUrl: 'https://api.openai.com/v1',
          model: 'gpt-4o-mini',
        ),
        SpeechPolishPreset(
          name: '阿里百炼',
          baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
          model: 'qwen-turbo',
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

const List<String> _dpFinals = [
  'a',
  'o',
  'e',
  'i',
  'u',
  'v',
  'ai',
  'ei',
  'ui',
  'ao',
  'ou',
  'iu',
  'ie',
  'ue',
  've',
  'an',
  'en',
  'in',
  'un',
  'ang',
  'eng',
  'ing',
  'ong',
  'ia',
  'ua',
  'uo',
  'iao',
  'ian',
  'uan',
  'iang',
  'uang',
  'iong',
  'uai',
];

const List<String> _dpZero = [
  'a',
  'o',
  'e',
  'ai',
  'ei',
  'ao',
  'ou',
  'an',
  'en',
  'ang',
  'eng',
  'er',
];

const Map<String, String> _flypyFinals = {
  'a': 'a',
  'o': 'o',
  'e': 'e',
  'i': 'i',
  'u': 'u',
  'v': 'v',
  'ai': 'd',
  'ei': 'w',
  'ui': 'v',
  'ao': 'c',
  'ou': 'z',
  'iu': 'q',
  'ie': 'p',
  'ue': 't',
  've': 't',
  'an': 'j',
  'en': 'f',
  'in': 'b',
  'un': 'y',
  'ang': 'h',
  'eng': 'g',
  'ing': 'k',
  'ong': 's',
  'ia': 'x',
  'ua': 'x',
  'uo': 'o',
  'iao': 'n',
  'ian': 'm',
  'uan': 'r',
  'iang': 'l',
  'uang': 'l',
  'iong': 's',
  'uai': 'k',
};

const Map<String, String> _flypyZero = {
  'a': 'aa',
  'o': 'oo',
  'e': 'ee',
  'ai': 'ai',
  'ei': 'ei',
  'ao': 'ao',
  'ou': 'ou',
  'an': 'an',
  'en': 'en',
  'ang': 'ah',
  'eng': 'eg',
  'er': 'er',
};

DoublePinyinSettingsData _doublePinyinSettingsData() {
  const flypy = DoublePinyinSchemeData(
    id: 'double_pinyin_flypy',
    name: '小鹤双拼',
    custom: false,
    ownLayout: null,
    usesSemicolon: false,
    preview: 'ud\'pb',
    collisionCount: 0,
    enabled: true,
    t9Id: 'double_pinyin_flypy_t9',
    t9Enabled: false,
    copyAllowed: true,
    ownKeyRows: [],
    initials: {'zh': 'v', 'ch': 'i', 'sh': 'u'},
    finals: _flypyFinals,
    zero: _flypyZero,
    plainInitials: {},
  );
  const microsoft = DoublePinyinSchemeData(
    id: 'double_pinyin_microsoft',
    name: '微软双拼',
    custom: false,
    ownLayout: null,
    usesSemicolon: true,
    preview: 'ud\'pb',
    collisionCount: 1,
    enabled: false,
    t9Id: 'double_pinyin_microsoft_t9',
    t9Enabled: false,
    copyAllowed: true,
    ownKeyRows: [],
    initials: {'zh': 'v', 'ch': 'i', 'sh': 'u'},
    finals: {
      'a': 'a',
      'o': 'o',
      'e': 'e',
      'i': 'i',
      'u': 'u',
      'v': 'y',
      'ai': 'l',
      'ei': 'z',
      'ui': 'v',
      'ao': 'k',
      'ou': 'b',
      'iu': 'q',
      'ie': 'x',
      'ue': 't',
      've': 't',
      'an': 'j',
      'en': 'f',
      'in': 'n',
      'un': 'p',
      'ang': 'h',
      'eng': 'g',
      'ing': ';',
      'ong': 's',
      'ia': 'w',
      'ua': 'w',
      'uo': 'o',
      'iao': 'c',
      'ian': 'm',
      'uan': 'r',
      'iang': 'd',
      'uang': 'd',
      'iong': 's',
      'uai': 'y',
    },
    zero: {
      'a': 'oa',
      'o': 'oo',
      'e': 'oe',
      'ai': 'ol',
      'ei': 'oz',
      'ao': 'ok',
      'ou': 'ob',
      'an': 'oj',
      'en': 'of',
      'ang': 'oh',
      'eng': 'og',
      'er': 'or',
    },
    plainInitials: {},
  );
  const custom = DoublePinyinSchemeData(
    id: 'custom_shuangpin_0123456789abcdef0123456789abcdef',
    name: '我的双拼',
    custom: true,
    ownLayout: null,
    usesSemicolon: false,
    preview: 'ud\'pb',
    collisionCount: 0,
    enabled: true,
    t9Id: 'custom_shuangpin_0123456789abcdef0123456789abcdef_t9',
    t9Enabled: true,
    copyAllowed: true,
    ownKeyRows: [],
    initials: {'zh': 'v', 'ch': 'i', 'sh': 'u'},
    finals: _flypyFinals,
    zero: _flypyZero,
    plainInitials: {},
  );
  const lxsq17 = DoublePinyinSchemeData(
    id: 'double_pinyin_lxsq17',
    name: '乱序十七',
    custom: false,
    ownLayout: 'qwerty_lxsq17',
    usesSemicolon: false,
    preview: 'uz\'bn',
    collisionCount: 0,
    enabled: false,
    t9Id: 'double_pinyin_lxsq17_t9',
    t9Enabled: false,
    copyAllowed: false,
    ownKeyRows: ['hsxbzm', 'ldywjn', 'cqgft'],
    initials: {'zh': 'z', 'ch': 'c', 'sh': 's'},
    finals: _flypyFinals,
    zero: _flypyZero,
    plainInitials: {'p': 'h', 'k': 'j', 'r': 'n', 'z': 'w', 'c': 'f', 's': 'm'},
  );
  return const DoublePinyinSettingsData(
    schemes: [flypy, microsoft, custom, lxsq17],
    abbreviation: false,
    showFullPinyin: true,
    semicolonOnShift: false,
    semicolonLockMessage: null,
    specials: ['zh', 'ch', 'sh'],
    plainInitials: [
      'b',
      'p',
      'm',
      'f',
      'd',
      't',
      'n',
      'l',
      'g',
      'k',
      'h',
      'j',
      'q',
      'x',
      'r',
      'z',
      'c',
      's',
      'y',
      'w',
    ],
    finalList: _dpFinals,
    zeroSyllables: _dpZero,
    syllables: ['shuang', 'pin', 'de', 'di', 'shi', 'zhong'],
  );
}

DoublePinyinSettingsData _copyDoublePinyinSettings(
  DoublePinyinSettingsData data, {
  List<DoublePinyinSchemeData>? schemes,
  bool? abbreviation,
  bool? showFullPinyin,
  bool? semicolonOnShift,
  String? semicolonLockMessage,
}) {
  return DoublePinyinSettingsData(
    schemes: schemes ?? data.schemes,
    abbreviation: abbreviation ?? data.abbreviation,
    showFullPinyin: showFullPinyin ?? data.showFullPinyin,
    semicolonOnShift: semicolonOnShift ?? data.semicolonOnShift,
    semicolonLockMessage: semicolonLockMessage ?? data.semicolonLockMessage,
    specials: data.specials,
    plainInitials: data.plainInitials,
    finalList: data.finalList,
    zeroSyllables: data.zeroSyllables,
    syllables: data.syllables,
  );
}

DoublePinyinSchemeData _copyDoublePinyinScheme(
  DoublePinyinSchemeData scheme, {
  bool? enabled,
  bool? t9Enabled,
}) {
  return DoublePinyinSchemeData(
    id: scheme.id,
    name: scheme.name,
    custom: scheme.custom,
    ownLayout: scheme.ownLayout,
    usesSemicolon: scheme.usesSemicolon,
    preview: scheme.preview,
    collisionCount: scheme.collisionCount,
    enabled: enabled ?? scheme.enabled,
    t9Id: scheme.t9Id,
    t9Enabled: t9Enabled ?? scheme.t9Enabled,
    copyAllowed: scheme.copyAllowed,
    ownKeyRows: scheme.ownKeyRows,
    initials: scheme.initials,
    finals: scheme.finals,
    zero: scheme.zero,
    plainInitials: scheme.plainInitials,
  );
}

LanguageInputSettingsData _languageInputData(String kind) {
  if (kind == 'english') {
    return const LanguageInputSettingsData(
      toggles: {
        'addressFieldsEnglish': true,
        'leaveEnglishOnOpen': false,
        'englishAutoSpace': true,
        'directWordCompletion': true,
        'englishNextWord': true,
        'englishPunctuationSpace': true,
        'englishTypoCorrection': true,
        'englishCapitalI': true,
        'emailSuffixes': true,
      },
      longVowelKey: 'L_KEY',
      hasCylm: false,
      supportFullPinyin: false,
      supportDoublePinyin: false,
      supportNineKey: false,
      showDoublePinyinCorrection: false,
      typoLead: '',
      typoDigit: '',
      leadOptions: [],
      digitOptions: [],
      leadText: null,
      typoEffects: {},
      digitText: null,
      typoSummary: [],
      fuzzyItems: [],
      usingDoublePinyin: false,
      usingNineKey: false,
    );
  }
  if (kind == 'japanese') {
    return const LanguageInputSettingsData(
      toggles: {
        'directKana': true,
        'directKatakana': false,
        'kanaDirectionHints': true,
        'handwritingVisualAssist': true,
        'handwritingKeepInk': true,
        'handwritingReadings': true,
        'candidateReadings': true,
      },
      longVowelKey: 'L_KEY',
      hasCylm: false,
      supportFullPinyin: false,
      supportDoublePinyin: false,
      supportNineKey: false,
      showDoublePinyinCorrection: false,
      typoLead: '',
      typoDigit: '',
      leadOptions: [],
      digitOptions: [],
      leadText: null,
      typoEffects: {},
      digitText: null,
      typoSummary: [],
      fuzzyItems: [],
      usingDoublePinyin: false,
      usingNineKey: false,
    );
  }
  return const LanguageInputSettingsData(
    toggles: {
      'cylmLongAlternative': true,
      'traditionalOutput': true,
      'rareCharacters': false,
      'japaneseKanji': true,
      'koreanHanja': false,
      'cantoneseCharacters': false,
      'mixedAutoSpace': true,
      'calculator': false,
      'datetimeCandidates': true,
      'candidateEmoji': true,
      'symbolNames': false,
      'chemicalFormulas': false,
      'greekLetters': false,
      'neighborCorrection': true,
      'doublePinyinCorrection': true,
      'typoTransposition': true,
      'typoExtra': false,
      'typoOmission': true,
      't9TypingCorrection': false,
      'fuzzyT9Digits': false,
      'fuzzyDoublePinyin': false,
    },
    longVowelKey: 'L_KEY',
    hasCylm: true,
    supportFullPinyin: true,
    supportDoublePinyin: true,
    supportNineKey: true,
    showDoublePinyinCorrection: true,
    typoLead: 'BALANCED',
    typoDigit: 'MEDIUM',
    leadOptions: [
      LanguageInputOption(id: 'CONSERVATIVE', title: '保守'),
      LanguageInputOption(id: 'BALANCED', title: '均衡'),
      LanguageInputOption(id: 'AGGRESSIVE', title: '积极'),
    ],
    digitOptions: [
      LanguageInputOption(id: 'LOW', title: '少'),
      LanguageInputOption(id: 'MEDIUM', title: '中'),
      LanguageInputOption(id: 'HIGH', title: '多'),
    ],
    leadText: '只纠正把握大的词',
    typoEffects: {
      'transposition': '顺序打反也会给出候选',
      'extra': '多按一个键也会给出候选',
      'omission': '漏打一个字母也会给出候选',
    },
    digitText: '停顿后给出纠正候选',
    typoSummary: ['顺序纠错：打反也出候选', '漏键纠错：漏字母也出候选'],
    fuzzyItems: [
      LanguageInputFuzzyItem(
        id: 'n_l',
        title: 'n / l 不分',
        example: 'nan ↔ lan',
        enabled: true,
      ),
      LanguageInputFuzzyItem(
        id: 'f_h',
        title: 'f / h 不分',
        example: 'fei ↔ hei',
        enabled: false,
      ),
    ],
    usingDoublePinyin: true,
    usingNineKey: true,
  );
}

ModelLocalSettingsData _copyModelLocalSettings(
  ModelLocalSettingsData data, {
  List<ModelLocalModelData>? models,
  List<ModelLocalUnknownData>? unknownItems,
  bool? autoUpdate,
  String? downloadRegion,
  bool? detectedChina,
  List<ModelDownloadRegionOptionData>? downloadRegions,
  bool? refreshing,
  bool? isImporting,
  String? toast,
  bool clearToast = false,
}) => ModelLocalSettingsData(
  models: models ?? data.models,
  unknownItems: unknownItems ?? data.unknownItems,
  autoUpdate: autoUpdate ?? data.autoUpdate,
  downloadRegion: downloadRegion ?? data.downloadRegion,
  detectedChina: detectedChina ?? data.detectedChina,
  downloadRegions: downloadRegions ?? data.downloadRegions,
  refreshing: refreshing ?? data.refreshing,
  isImporting: isImporting ?? data.isImporting,
  toast: clearToast ? null : toast ?? data.toast,
);

ModelLocalSettingsData _modelLocalData() => const ModelLocalSettingsData(
  models: [
    ModelLocalModelData(
      id: 'sentence_model',
      name: '整句模型',
      categoryLabel: '候选增强',
      detail: '版本 2026.12 · 90.0 MB',
      canDelete: true,
      deleteNote: '中文还开着，打中文时会重新下载。',
    ),
    ModelLocalModelData(
      id: 'ngram_model',
      name: '九键词组',
      categoryLabel: '候选增强',
      detail:
          '版本 2026.11 · 20.0 MB · 有新版 2026.12，连上 Wi-Fi 后自动更新 · 必须留一档，可下载别的档替换',
      canDelete: false,
      deleteNote: null,
    ),
  ],
  unknownItems: [
    ModelLocalUnknownData(
      modelId: 'ngram_model',
      name: 'ngram_old.bin',
      tag: '认不出版本',
      detail: '和「九键词组」同名，挡着它安装',
      files: ['ngram_old.bin'],
    ),
  ],
  autoUpdate: true,
  downloadRegion: 'AUTO',
  detectedChina: true,
  downloadRegions: [
    ModelDownloadRegionOptionData(
      name: 'AUTO',
      label: '自动(当前：中国大陆)',
      description: '按 SIM 卡、网络运营商和时区判断是否在中国大陆',
      selected: true,
    ),
    ModelDownloadRegionOptionData(
      name: 'CHINA',
      label: '中国大陆优先',
      description: '先用魔搭、HuggingFace 国内镜像等国内线路，失败再用原站',
      selected: false,
    ),
    ModelDownloadRegionOptionData(
      name: 'GLOBAL',
      label: '海外优先',
      description: '先用 GitHub、HuggingFace 等原站，失败再用国内线路',
      selected: false,
    ),
  ],
  refreshing: false,
  isImporting: false,
  toast: null,
);

SchemaEntryData _schemaEntry({
  required String id,
  required String name,
  String? resourceLabel,
  String version = '',
  String author = '',
  String languageId = 'zh',
  String languageName = '中文',
  String profileSummary = '拼音 · 26 键',
  bool languageAssignable = false,
  bool languageChosen = false,
  String languageActionLabel = '选择语言',
  String? description,
  bool isCompiled = true,
  bool listedWhenOff = true,
  bool isBuiltIn = false,
  bool enabled = true,
  bool isCurrent = false,
  SchemaApplyStatusData? status,
}) => SchemaEntryData(
  id: id,
  name: name,
  version: version,
  author: author,
  resourceLabel: resourceLabel ?? name,
  languageId: languageId,
  languageName: languageName,
  profileSummary: profileSummary,
  languageAssignable: languageAssignable,
  languageChosen: languageChosen,
  languageActionLabel: languageActionLabel,
  description: description,
  isCompiled: isCompiled,
  listedWhenOff: listedWhenOff,
  isBuiltIn: isBuiltIn,
  enabled: enabled,
  isCurrent: isCurrent,
  status: status,
);

SchemaEntryData _copySchemaEntry(
  SchemaEntryData entry, {
  String? languageId,
  String? languageName,
  bool? languageChosen,
  String? languageActionLabel,
  bool? enabled,
  bool? isCurrent,
  SchemaApplyStatusData? status,
  bool clearStatus = false,
}) => SchemaEntryData(
  id: entry.id,
  name: entry.name,
  version: entry.version,
  author: entry.author,
  resourceLabel: entry.resourceLabel,
  languageId: languageId ?? entry.languageId,
  languageName: languageName ?? entry.languageName,
  profileSummary: entry.profileSummary,
  languageAssignable: entry.languageAssignable,
  languageChosen: languageChosen ?? entry.languageChosen,
  languageActionLabel: languageActionLabel ?? entry.languageActionLabel,
  description: entry.description,
  isCompiled: entry.isCompiled,
  listedWhenOff: entry.listedWhenOff,
  isBuiltIn: entry.isBuiltIn,
  enabled: enabled ?? entry.enabled,
  isCurrent: isCurrent ?? entry.isCurrent,
  status: clearStatus ? null : status ?? entry.status,
);

SchemaPackageData _copySchemaPackage(
  SchemaPackageData pkg, {
  bool? installed,
  bool? missingPunctuation,
}) => SchemaPackageData(
  packageId: pkg.packageId,
  displayName: pkg.displayName,
  version: pkg.version,
  installed: installed ?? pkg.installed,
  downloaded: pkg.downloaded,
  schemaCount: pkg.schemaCount,
  fileCount: pkg.fileCount,
  missingPunctuation: missingPunctuation ?? pkg.missingPunctuation,
);

SchemaSettingsData _copySchemaSettings(
  SchemaSettingsData data, {
  List<SchemaEntryData>? enabledRows,
  List<SchemaEntryData>? disabledSchemas,
  String? currentSchema,
  List<String>? enabledIds,
  List<String>? installedSchemaIds,
  Map<String, String>? problems,
  List<SchemaMissingProblemData>? missingProblems,
  String? deployReport,
  bool clearDeployReport = false,
  bool? isApplying,
  bool? isDeploying,
  List<SchemaPackageData>? packages,
  bool? packagesLoading,
  String? installingId,
  bool clearInstallingId = false,
  SchemaConflictData? conflict,
  bool clearConflict = false,
  String? importReport,
  bool clearImportReport = false,
  bool? importWarningDismissed,
  List<SchemaLanguageChoiceData>? languageChoices,
  String? toast,
  bool clearToast = false,
}) => SchemaSettingsData(
  enabledRows: enabledRows ?? data.enabledRows,
  disabledSchemas: disabledSchemas ?? data.disabledSchemas,
  currentSchema: currentSchema ?? data.currentSchema,
  enabledIds: enabledIds ?? data.enabledIds,
  installedSchemaIds: installedSchemaIds ?? data.installedSchemaIds,
  problems: problems ?? data.problems,
  missingProblems: missingProblems ?? data.missingProblems,
  deployReport: clearDeployReport ? null : deployReport ?? data.deployReport,
  isApplying: isApplying ?? data.isApplying,
  isDeploying: isDeploying ?? data.isDeploying,
  packages: packages ?? data.packages,
  packagesLoading: packagesLoading ?? data.packagesLoading,
  installingId: clearInstallingId ? null : installingId ?? data.installingId,
  conflict: clearConflict ? null : conflict ?? data.conflict,
  importReport: clearImportReport ? null : importReport ?? data.importReport,
  importWarningDismissed: importWarningDismissed ?? data.importWarningDismissed,
  languageChoices: languageChoices ?? data.languageChoices,
  unspecifiedLanguageId: data.unspecifiedLanguageId,
  unspecifiedLanguageName: data.unspecifiedLanguageName,
  toast: clearToast ? null : toast ?? data.toast,
);

SchemaSettingsData _schemaData() => SchemaSettingsData(
  enabledRows: [
    _schemaEntry(
      id: 'luna_pinyin',
      name: '朙月拼音',
      resourceLabel: '朙月拼音',
      version: '0.9',
      author: 'Rime',
      isCurrent: true,
      status: const SchemaApplyStatusData(text: '已生效', isError: false),
    ),
    _schemaEntry(
      id: 'custom_wubi',
      name: '我的五笔',
      resourceLabel: '我的五笔',
      version: '1.2',
      author: '作者甲',
      languageId: 'und',
      languageName: '未指定',
      profileSummary: '五笔 · 26 键',
      languageAssignable: true,
      description: '自建五笔方案',
    ),
    _schemaEntry(
      id: 'english',
      name: '英文',
      resourceLabel: '英文',
      languageId: 'en',
      languageName: '英文',
      profileSummary: '英文 · 26 键',
      isBuiltIn: true,
      listedWhenOff: false,
    ),
  ],
  disabledSchemas: [
    _schemaEntry(
      id: 'double_pinyin_flypy',
      name: '小鹤双拼',
      resourceLabel: '小鹤双拼',
      version: '1.0',
      author: 'Rime',
      profileSummary: '双拼 · 26 键',
      enabled: false,
    ),
    _schemaEntry(
      id: 'cangjie5',
      name: '仓颉五代',
      resourceLabel: '仓颉五代',
      version: '1.0',
      author: 'Rime',
      languageId: 'und',
      languageName: '未指定',
      profileSummary: '仓颉 · 26 键',
      languageAssignable: true,
      enabled: false,
      listedWhenOff: false,
    ),
  ],
  currentSchema: 'luna_pinyin',
  enabledIds: const ['luna_pinyin', 'custom_wubi'],
  installedSchemaIds: const [
    'luna_pinyin',
    'custom_wubi',
    'double_pinyin_flypy',
    'cangjie5',
  ],
  problems: const {},
  missingProblems: const [],
  deployReport: null,
  isApplying: false,
  isDeploying: false,
  packages: const [
    SchemaPackageData(
      packageId: 'import_wubi',
      displayName: '五笔86',
      version: '2026.12',
      installed: true,
      downloaded: true,
      schemaCount: 1,
      fileCount: 12,
      missingPunctuation: false,
    ),
    SchemaPackageData(
      packageId: 'import_flypy',
      displayName: '小鹤音形',
      version: '1.0',
      installed: false,
      downloaded: true,
      schemaCount: 0,
      fileCount: 5,
      missingPunctuation: false,
    ),
    SchemaPackageData(
      packageId: 'import_old',
      displayName: '老方案',
      version: '2025.1',
      installed: true,
      downloaded: true,
      schemaCount: 1,
      fileCount: 3,
      missingPunctuation: true,
    ),
  ],
  packagesLoading: false,
  installingId: null,
  conflict: null,
  importReport: null,
  importWarningDismissed: false,
  languageChoices: const [
    SchemaLanguageChoiceData(id: 'zh', name: '中文'),
    SchemaLanguageChoiceData(id: 'en', name: '英文'),
    SchemaLanguageChoiceData(id: 'ja', name: '日语'),
  ],
  unspecifiedLanguageId: 'und',
  unspecifiedLanguageName: '未指定',
  toast: null,
);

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
      pins: [DictionaryPin(code: 'nh', word: '你好', place: 1, schema: 't9')],
    ),
    DictionaryPinRow(
      word: '世界',
      shownWord: '世界',
      codes: ['sj'],
      place: 2,
      group: '我的短语',
      detail: '我的短语 · 第 2 位',
      pins: [DictionaryPin(code: 'sj', word: '世界', place: 2, schema: 'luna')],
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
    readingMatches: [JapaneseRelatedWord(surface: '日本', reading: 'にほん')],
    prefixMatches: [JapaneseRelatedWord(surface: '日本語', reading: 'にほんご')],
    suffixMatches: [JapaneseRelatedWord(surface: '訪日', reading: 'ほうにち')],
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
    keyboards: [LookupKeyboard(label: '九键', schemaId: 't9', code: 'cs')],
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

  for (final entry in <String, Type>{
    'theme': ThemeSettingsPage,
    'languages': LanguageSettingsPage,
    'chinese_input': ChineseInputSettingsPage,
    'japanese_input': JapaneseInputSettingsPage,
    'layout_display': LayoutSettingsPage,
    'key_effect': LayoutSettingsPage,
    'layout_input_nine': LayoutSettingsPage,
    'layout_input_glide': LayoutSettingsPage,
    'clipboard_sync': ClipboardSyncSettingsPage,
    'clipboard_panel': ClipboardSyncSettingsPage,
    'speech_to_text': SpeechSettingsPage,
    'cell_dictionaries': DictionarySettingsPage,
    'dictionary': DictionarySettingsPage,
    'hardware_keyboard': HardwareKeyboardSettingsPage,
    'schema': SchemaSettingsPage,
    'schema_import': SchemaSettingsPage,
    'backup': BackupSettingsPage,
    'webdav_sync': WebDavSettingsPage,
    'storage_space': StorageSpacePage,
    'about': AboutSettingsPage,
    'credits': CreditsSettingsPage,
  }.entries) {
    testWidgets('shortcut ${entry.key} opens its page and returns home', (
      tester,
    ) async {
      final host = _FakeSettingsHost(_overview())..initialRoute = entry.key;
      await tester.pumpWidget(AndroidSettingsApp(host: host));
      await tester.pumpAndSettle();
      expect(find.byType(entry.value), findsOneWidget);
      if (entry.key == 'schema_import') {
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(SchemaSettingsPage), findsOneWidget);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(entry.value), findsNothing);
      expect(find.text('跨端同步与快传'), findsOneWidget);
    });
  }

  testWidgets('setup opens schema without a settings home underneath', (
    tester,
  ) async {
    final host = _FakeSettingsHost(_overview())..initialRoute = 'wizard_schema';
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();
    expect(find.byType(SchemaSettingsPage), findsOneWidget);
    expect(find.text('跨端同步与快传', skipOffstage: false), findsNothing);
  });

  testWidgets('storage plugins row and speech setup guide open native tools', (
    tester,
  ) async {
    final storageHost = _FakeSettingsHost(_overview())
      ..initialRoute = 'storage_space';
    await tester.pumpWidget(
      AndroidSettingsApp(key: const ValueKey('storage'), host: storageHost),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('插件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('插件'));
    await tester.pumpAndSettle();
    expect(storageHost.openedNativeTools, ['plugins']);

    final speechHost = _FakeSettingsHost(_overview())
      ..initialRoute = 'speech_to_text';
    await tester.pumpWidget(
      AndroidSettingsApp(key: const ValueKey('speech'), host: speechHost),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('按设备推荐配置'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('按设备推荐配置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('按设备推荐配置'));
    await tester.pumpAndSettle();
    expect(speechHost.openedNativeTools, ['setup_guide']);
  });

  Future<_FakeSettingsHost> openClipboardGroups(
    WidgetTester tester, {
    String? entry,
  }) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview())
      ..initialRoute = 'clipboard_groups'
      ..clipboardGroupEntry = entry;
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();
    return host;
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

    await tester.tap(find.text('输入统计与热力图'));
    await tester.pumpAndSettle();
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

  testWidgets('search filters entries and opens Flutter settings', (
    tester,
  ) async {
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
    expect(find.text('只导出两个字以上、带拼音的词；英文词只在「文本」和「Rime 词典」里。'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dictionary-export-source:p1')));
    await tester.tap(
      find.byKey(const ValueKey('dictionary-export-format:Rime')),
    );
    await tester.pump();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('导出')),
    );
    await tester.pumpAndSettle();
    expect(host.cellExports, [('p1', '常用词', 'Rime')]);
    expect(find.text('词库已是最新版本'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cell-dictionary-export')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('取消')),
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

  testWidgets(
    'lookup tab debounces search and runs word and candidate actions',
    (tester) async {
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
    },
  );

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

    await tester.tap(find.descendant(of: card, matching: find.text('开头')));
    await tester.pump();
    expect(find.text('日本語'), findsOneWidget);
    expect(find.text('訪日'), findsNothing);

    await tester.tap(find.descendant(of: card, matching: find.text('复制读音')));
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
    await tester.enterText(find.byType(TextField), '手写');
    await tester.pump();
    expect(find.text('本地模型'), findsOneWidget);
    expect(find.text('手写设置'), findsNothing);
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

    final enterSends = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '回车发送',
    );
    await _scrollTo(tester, enterSends);
    expect(tester.widget<RheinmetallSwitch>(enterSends).value, isFalse);
    expect(find.text('回车换行，!@# + 回车发送'), findsOneWidget);
    await tester.tap(enterSends);
    await tester.pumpAndSettle();
    expect(host.layoutToggleWrites.last, ('enterSends', true));
    expect(find.text('应用支持时点按发送，长按换行'), findsOneWidget);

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
          widget is RheinmetallSwitch && widget.semanticLabel == '长按空格移动光标',
    );
    expect(tester.widget<RheinmetallSwitch>(spaceCursor).value, isTrue);
    await tester.tap(spaceCursor);
    await tester.pumpAndSettle();
    expect(host.gestureChoiceWrites.last, ('spaceHold', 'VOICE_TOGGLE'));
    expect(tester.widget<RheinmetallSwitch>(spaceCursor).value, isFalse);
    expect(find.text('打开「语音转文本」后可用'), findsOneWidget);

    final glide = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '滑行输入',
    );
    await _scrollTo(tester, glide);
    expect(tester.widget<RheinmetallSwitch>(glide).onChanged, isNull);
    expect(host.keySlideWrites, isEmpty);

    await _scrollTo(tester, spaceCursor);
    await tester.tap(spaceCursor);
    await tester.pumpAndSettle();
    expect(host.gestureChoiceWrites.last, ('spaceHold', 'CURSOR'));
    expect(tester.widget<RheinmetallSwitch>(spaceCursor).value, isTrue);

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

  testWidgets('Chinese and English keycap case can be set independently', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();
    await tester.tap(find.text('键盘与手感'));
    await tester.pumpAndSettle();
    final english = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '英文键帽显示大写',
    );
    final chinese = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '中文键帽显示大写',
    );
    await _scrollTo(tester, english);
    expect(tester.widget<RheinmetallSwitch>(english).value, isFalse);
    expect(tester.widget<RheinmetallSwitch>(chinese).value, isFalse);
    await tester.tap(english);
    await tester.pumpAndSettle();
    expect(tester.widget<RheinmetallSwitch>(chinese).value, isFalse);
    expect(tester.widget<RheinmetallSwitch>(english).value, isTrue);
    await tester.tap(chinese);
    await tester.pumpAndSettle();
    expect(tester.widget<RheinmetallSwitch>(chinese).value, isTrue);
    expect(tester.widget<RheinmetallSwitch>(english).value, isTrue);
    expect(host.gestureToggleWrites, [
      ('englishKeyLabelsUpper', true),
      ('chineseKeyLabelsUpper', true),
    ]);
  });

  testWidgets('restored pinyin display options write preedit settings', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('键盘与手感'));
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('拼音显示'));
    expect(find.text('MODULE // PREEDIT'), findsOneWidget);
    expect(find.text('显示在输入框'), findsOneWidget);
    expect(find.text('显示在候选栏'), findsOneWidget);
    expect(find.text('拼音气泡不透明度'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Slider && widget.min == 0.2 && widget.max == 1.0,
      ),
      findsOneWidget,
    );
    expect(find.text('拼音显示改正后的读音'), findsNothing);

    await _scrollTo(tester, find.text('拼音气泡不透明度'));
    await tester.drag(
      find.byWidgetPredicate(
        (widget) => widget is Slider && widget.min == 0.2 && widget.max == 1.0,
      ),
      const Offset(-80, 0),
    );
    await tester.pumpAndSettle();
    expect(host.candidateNumberWrites.last.$1, 'preeditBubbleOpacity');
    expect(host.candidateNumberWrites.last.$2, lessThanOrEqualTo(0.8));

    final preview = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '显示拼音编辑栏',
    );
    await tester.tap(preview);
    await tester.pumpAndSettle();
    expect(host.candidateToggleWrites.last, ('showPreeditPreview', false));
    expect(find.text('拼音位置'), findsNothing);
    expect(find.text('拼音靠哪边'), findsNothing);

    await tester.tap(preview);
    await tester.pumpAndSettle();
    expect(host.candidateToggleWrites.last, ('showPreeditPreview', true));

    await _scrollTo(tester, find.text('小标签'));
    await tester.tap(find.text('小标签'));
    await tester.pumpAndSettle();
    expect(host.candidateChoiceWrites.last, ('preeditStyle', 'line'));
    expect(find.text('贴着键盘上边，和拼音一样宽，不挡输入框'), findsOneWidget);
    expect(find.text('拼音气泡不透明度'), findsNothing);
    expect(find.text('拼音显示改正后的读音'), findsOneWidget);

    final lineCorrected = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '拼音显示改正后的读音',
    );
    await _scrollTo(tester, lineCorrected);
    await tester.tap(lineCorrected);
    await tester.pumpAndSettle();
    expect(host.candidateToggleWrites.last, ('preeditLineCorrected', false));

    await _scrollTo(tester, find.text('靠右'));
    await tester.tap(find.text('靠右'));
    await tester.pumpAndSettle();
    expect(host.candidateChoiceWrites.last, ('preeditAlign', 'right'));

    final tones = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '拼音显示声调',
    );
    await _scrollTo(tester, tones);
    await tester.tap(tones);
    await tester.pumpAndSettle();
    expect(host.candidateToggleWrites.last, ('preeditTones', true));

    final correctionMarks = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '显示纠错标记',
    );
    await _scrollTo(tester, correctionMarks);
    await tester.tap(correctionMarks);
    await tester.pumpAndSettle();
    expect(host.candidateToggleWrites.last, ('showCorrectionMarks', true));

    await _scrollTo(tester, find.text('显示在输入框'));
    await tester.tap(find.text('显示在输入框'));
    await tester.pumpAndSettle();
    expect(host.candidateChoiceWrites.last, ('inputTextLocation', 'input_box'));
    expect(find.text('显示拼音编辑栏'), findsNothing);
    expect(find.text('拼音位置'), findsNothing);
    expect(find.text('显示纠错标记'), findsOneWidget);
  });

  testWidgets('opens hardware keyboard page from layout and writes settings', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('键盘与手感'));
    await tester.pumpAndSettle();

    final entry = find.byKey(const ValueKey('layout-hardware-keyboard'));
    await _scrollTo(tester, entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('ZIME // HARDWARE KEYBOARD'), findsOneWidget);
    expect(find.text('语言切换'), findsOneWidget);

    final ctrlSpace = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == 'Ctrl + 空格',
    );
    expect(tester.widget<RheinmetallSwitch>(ctrlSpace).value, isTrue);
    await tester.tap(ctrlSpace);
    await tester.pumpAndSettle();
    expect(host.hardwareToggleWrites, [('ctrl_space', false)]);
    expect(tester.widget<RheinmetallSwitch>(ctrlSpace).value, isFalse);

    final spelling = find.text('改拼音');
    await _scrollTo(tester, spelling);
    await tester.tap(spelling);
    await tester.pumpAndSettle();
    expect(host.hardwareArrowWrites, ['spelling']);
    expect(find.text('← → 在拼音编码内逐字母移动光标，↑ ↓ 翻页'), findsOneWidget);

    await _scrollTo(tester, find.text('中括号'));
    await tester.tap(find.text('中括号'));
    await tester.pumpAndSettle();
    expect(host.hardwareToggleWrites.last, ('page_brackets', false));

    final bottomMode = find.text('固定底部');
    await _scrollTo(tester, bottomMode);
    await tester.tap(bottomMode);
    await tester.pumpAndSettle();
    expect(host.hardwareCandidateWrites, ['bottom']);
    expect(find.text('底部候选'), findsOneWidget);

    await _scrollTo(tester, find.text('底部候选'));
    await tester.tap(find.text('底部候选'));
    await tester.pumpAndSettle();
    expect(host.hardwareToggleWrites.last, ('bottom_bar', true));
    expect(find.text('在屏幕底部显示，按数字键选词'), findsOneWidget);

    final leftEdge = find.text('左侧');
    await _scrollTo(tester, leftEdge);
    await tester.tap(leftEdge);
    await tester.pumpAndSettle();
    expect(host.hardwareEdgeWrites, ['left']);
    final dockEdge = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '靠边停靠',
    );
    await _scrollTo(tester, dockEdge);
    expect(find.text('工具栏已固定在左侧，此选项不可用'), findsWidgets);
    expect(tester.widget<RheinmetallSwitch>(dockEdge).onChanged, isNull);

    final freeEdge = find.text('自由拖动');
    await _scrollTo(tester, freeEdge);
    await tester.tap(freeEdge);
    await tester.pumpAndSettle();
    expect(host.hardwareEdgeWrites.last, isNull);

    final addSymbol = find.byKey(const ValueKey('hardware-symbol-add'));
    await _scrollTo(tester, addSymbol);
    await tester.enterText(
      find.byKey(const ValueKey('hardware-symbol-input')),
      '★',
    );
    await tester.pump();
    await tester.tap(addSymbol);
    await tester.pumpAndSettle();
    expect(host.hardwareSymbolWrites, [
      ['、', '·', '★'],
    ]);

    final preset = find.byKey(const ValueKey('hardware-preset-symbol:「」'));
    await _scrollTo(tester, preset);
    await tester.tap(preset);
    await tester.pumpAndSettle();
    expect(host.hardwareSymbolWrites.last, ['、', '·', '★', '「」']);

    final starChip = find.byKey(const ValueKey('hardware-symbol-chip:★'));
    await _scrollTo(tester, starChip);
    await tester.tap(starChip);
    await tester.pumpAndSettle();
    expect(host.hardwareSymbolWrites.last, ['、', '·', '「」']);

    final clearSymbols = find.byKey(const ValueKey('hardware-symbol-clear'));
    await _scrollTo(tester, clearSymbols);
    await tester.tap(clearSymbols);
    await tester.pumpAndSettle();
    expect(host.hardwareSymbolWrites.last, isEmpty);

    await _scrollTo(tester, find.text('收起时保留自定义符号'));
    expect(find.text('请先添加自定义符号'), findsOneWidget);

    final passthrough = find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == '示例应用',
    );
    await _scrollTo(tester, passthrough);
    await tester.tap(passthrough);
    await tester.pumpAndSettle();
    expect(host.hardwarePassthroughWrites, [('com.example.game', true)]);

    final screenKeyboard = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '显示屏幕键盘',
    );
    await _scrollTo(tester, screenKeyboard, delta: -300);
    await tester.tap(screenKeyboard);
    await tester.pumpAndSettle();
    expect(host.hardwareToggleWrites.last, ('show_screen_keyboard', true));
    expect(find.text('已开启显示屏幕键盘，不显示独立候选窗与悬浮工具栏'), findsWidgets);

    final followCursor = find.byKey(
      const ValueKey('hardware-candidate:follow_cursor'),
    );
    await _scrollTo(tester, followCursor, delta: -300);
    await tester.tap(followCursor, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(host.hardwareCandidateWrites, ['bottom']);
  });

  testWidgets('hardware keyboard page shows load error and retries', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.hardwareLoadError = Exception('hardware load failed');
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('键盘与手感'));
    await tester.pumpAndSettle();
    final entry = find.byKey(const ValueKey('layout-hardware-keyboard'));
    await _scrollTo(tester, entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('加载物理键盘设置失败'), findsOneWidget);

    host.hardwareLoadError = null;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('语言切换'), findsOneWidget);
    expect(find.text('加载物理键盘设置失败'), findsNothing);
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
    final lightPreview = tester.getSize(
      find.byKey(const ValueKey('theme-preview-rheinmetall-light')),
    );
    final darkPreview = tester.getSize(
      find.byKey(const ValueKey('theme-preview-rheinmetall-dark')),
    );
    expect(lightPreview.height, greaterThan(60));
    expect(darkPreview.height, lightPreview.height);

    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    expect(host.themeDarkModeWrites, [0]);

    await tester.tap(find.text('黑白'));
    await tester.pumpAndSettle();
    expect(find.text('应用主题'), findsOneWidget);
    final dialogPreview = tester.getSize(
      find.byKey(const ValueKey('theme-preview-dialog-pure_black-light')),
    );
    expect(dialogPreview.height, greaterThan(100));
    expect(dialogPreview.width / dialogPreview.height, closeTo(1.5, 0.01));
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('深色')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('theme-preview-dialog-pure_black-dark')),
      findsOneWidget,
    );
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
    expect(find.text('ZIME // STORAGE'), findsOneWidget);
    expect(find.text('运行内存'), findsOneWidget);
    expect(find.text('本地存储'), findsOneWidget);
    expect(find.text('离线模型'), findsOneWidget);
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
    expect(find.textContaining('修复问题', findRichText: true), findsOneWidget);
    expect(host.releaseNotesMarkedSeen, 1);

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
    expect(find.textContaining('修复问题', findRichText: true), findsOneWidget);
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
    expect(find.textContaining('新版本细节', findRichText: true), findsOneWidget);

    await tester.tap(find.text('旧版本内容'));
    await tester.pumpAndSettle();
    expect(find.textContaining('旧版本细节', findRichText: true), findsOneWidget);

    await tester.tapOnText(find.textRange.ofSubstring('发布说明'));
    await tester.pump();
    expect(host.externalUrls, ['https://example.com/notes']);

    await tester.tap(find.text('发布页'));
    await tester.pump();
    expect(host.releasePageOpens, 1);
  });

  testWidgets('about entry opens release notes and missing current links out', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.releaseNotes = const ReleaseNotesData(
      currentVersion: '1.18.2-dev',
      supported: true,
      promptEnabled: false,
      seenVersion: null,
      releasesPage: 'https://example.com/releases',
      notes: [
        ReleaseNoteEntry(
          version: '1.17.0',
          markdown: '# ZIME 1.17.0\n\n- 修复问题',
        ),
      ],
    );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();

    await tester.tap(find.text('关于 ZIME'));
    await tester.pumpAndSettle();
    final entry = find.byKey(const ValueKey('about-release-notes'));
    await _scrollTo(tester, entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.text('ZIME // RELEASE NOTES'), findsOneWidget);
    expect(find.text('ZIME 1.18.2-dev'), findsOneWidget);
    expect(find.text('这一版的说明没有带在安装包里'), findsOneWidget);
    await tester.tap(find.text('前往发布页查看'));
    await tester.pump();
    expect(host.releasePageOpens, 1);
  });

  testWidgets(
    'storage space clears category, releases voice and opens models',
    (tester) async {
      useTallPhoneViewport(tester);
      final host = _FakeSettingsHost(_overview());
      await tester.pumpWidget(AndroidSettingsApp(host: host));
      await tester.pumpAndSettle();
      await tester.tap(find.text('关于 ZIME'));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('存储空间'));
      await tester.tap(find.text('存储空间'));
      await tester.pumpAndSettle();

      expect(find.text('200 MB'), findsOneWidget);
      expect(find.text('370 MB'), findsOneWidget);
      expect(find.text('本机可用 2.0 GB / 共 8.0 GB'), findsOneWidget);
      expect(find.text('键盘与设置'), findsOneWidget);
      expect(find.text('语音'), findsOneWidget);
      expect(find.text('语音模型没在内存里'), findsNothing);

      await tester.tap(find.text('释放'));
      await tester.pumpAndSettle();
      expect(host.releaseVoiceCalls, 1);
      expect(find.text('语音模型已释放，空出 90 MB'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      final clearModels = find.byKey(const ValueKey('storage-clear-models'));
      await _scrollTo(tester, clearModels);
      await tester.tap(clearModels);
      await tester.pumpAndSettle();
      expect(find.text('清理离线模型'), findsOneWidget);
      expect(find.text('删除已下载的整句、手写和语音模型？重新下载前对应离线功能不可用。'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('storage-clear-confirm')));
      await tester.pumpAndSettle();
      expect(host.storageClears, [('models', '离线模型')]);
      expect(find.text('离线模型 已清理'), findsOneWidget);

      await tester.tap(find.text('离线模型'));
      await tester.pumpAndSettle();
      expect(find.text('ZIME // MODEL MANAGEMENT'), findsOneWidget);
      expect(find.text('模型管理'), findsOneWidget);
      expect(find.text('整句模型'), findsOneWidget);
    },
  );

  testWidgets('log viewer reads, saves, shares, deletes and clears logs', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();
    await tester.tap(find.text('关于 ZIME'));
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('日志查看器'));
    await tester.tap(find.text('日志查看器'));
    await tester.pumpAndSettle();

    expect(find.text('ZIME // LOG VIEWER'), findsOneWidget);
    expect(find.text('日志文件 (2)'), findsOneWidget);
    expect(find.text('kime_2026-12-23.log'), findsOneWidget);
    expect(find.text('ERROR_2026-12-22.log'), findsOneWidget);
    expect(find.text('APP日志'), findsOneWidget);
    expect(find.text('ERROR'), findsOneWidget);
    expect(find.textContaining('2 KB'), findsOneWidget);
    expect(find.textContaining('2026-12-23 10:30:05'), findsOneWidget);

    await tester.tap(find.text('kime_2026-12-23.log'));
    await tester.pumpAndSettle();
    expect(host.logReads, ['kime_2026-12-23.log']);
    expect(find.text('日志较大，这里只显示最后 512 KB；完整内容请分享或保存'), findsOneWidget);
    expect(find.text('2026-12-23 10:32:00 [E] rime failed'), findsOneWidget);

    await tester.tap(find.text('返回列表'));
    await tester.pumpAndSettle();
    expect(find.text('日志文件 (2)'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('log-share-kime_2026-12-23.log')),
    );
    await tester.pumpAndSettle();
    expect(host.logShares, ['kime_2026-12-23.log']);

    await tester.tap(
      find.byKey(const ValueKey('log-save-kime_2026-12-23.log')),
    );
    await tester.pumpAndSettle();
    expect(host.logSaves, ['kime_2026-12-23.log']);
    expect(find.text('已保存到 Download/kime_2026-12-23.log'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('log-delete-kime_2026-12-23.log')),
    );
    await tester.pumpAndSettle();
    expect(host.logDeletes, ['kime_2026-12-23.log']);
    expect(find.text('kime_2026-12-23.log'), findsNothing);
    expect(find.text('日志文件 (1)'), findsOneWidget);

    await tester.tap(find.byTooltip('清空所有日志'));
    await tester.pumpAndSettle();
    expect(host.logClearAllCalls, 1);
    expect(find.text('暂无日志文件'), findsOneWidget);
    expect(find.text('应用运行正常，没有 WARNING 或 ERROR 日志'), findsOneWidget);
  });

  testWidgets('log viewer retries after load failure', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.logLoadError = true;
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();
    await tester.tap(find.text('关于 ZIME'));
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('日志查看器'));
    await tester.tap(find.text('日志查看器'));
    await tester.pumpAndSettle();
    expect(find.text('加载日志失败'), findsOneWidget);

    host.logLoadError = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('日志文件 (2)'), findsOneWidget);
  });

  testWidgets('about info pages render privacy licenses and credits', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();
    await tester.tap(find.text('关于 ZIME'));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('隐私说明'));
    await tester.tap(find.text('隐私说明'));
    await tester.pumpAndSettle();
    expect(find.text('ZIME // PRIVACY'), findsOneWidget);
    expect(find.text('ZIME 隐私策略'), findsOneWidget);
    expect(find.text('更新日期：2026年12月21日'), findsOneWidget);
    expect(find.text('本地处理与存储'), findsOneWidget);
    await _scrollTo(tester, find.text('开源可审计'));
    expect(find.text('开源可审计'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('开源许可证'));
    await tester.tap(find.text('开源许可证'));
    await tester.pumpAndSettle();
    expect(find.text('ZIME // LICENSES'), findsOneWidget);
    expect(find.text('开源许可'), findsOneWidget);
    expect(find.text('GNU GPLv3'), findsOneWidget);
    expect(find.text('应用与上游'), findsOneWidget);
    await _scrollTo(tester, find.text('ZIME（本 fork）'));
    await tester.tap(find.text('ZIME（本 fork）'));
    await tester.pumpAndSettle();
    expect(
      host.externalUrls.last,
      'https://github.com/chaliang1220/CyIME-Ziven',
    );
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('开源鸣谢'));
    await tester.tap(find.text('开源鸣谢'));
    await tester.pumpAndSettle();
    expect(find.text('ZIME // CREDITS'), findsOneWidget);
    expect(find.text('输入引擎'), findsOneWidget);
    expect(find.text('Rime(librime)'), findsOneWidget);
    await _scrollTo(tester, find.text('完整清单'));
    expect(find.text('完整清单'), findsOneWidget);
    await _scrollTo(tester, find.text('GitHub 上的完整鸣谢清单'));
    await tester.tap(find.text('GitHub 上的完整鸣谢清单'));
    await tester.pumpAndSettle();
    expect(
      host.externalUrls.last,
      'https://github.com/chaliang1220/CyIME-Ziven/blob/main/docs/CREDITS.md',
    );
  });

  testWidgets(
    'webdav page saves config, uploads, restores and merges backups',
    (tester) async {
      useTallPhoneViewport(tester);
      final host = _FakeSettingsHost(_overview());
      await _openWebDavPage(tester, host);

      expect(find.text('ZIME // WEBDAV'), findsOneWidget);
      expect(find.text('服务器'), findsOneWidget);
      expect(find.text('云端备份'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('webdav-url')))
            .controller!
            .text,
        'https://dav.jianguoyun.com/dav/',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('webdav-user')))
            .controller!
            .text,
        'me@example.com',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('webdav-passphrase')))
            .controller!
            .text,
        'secret',
      );

      await tester.enterText(
        find.byKey(const ValueKey('webdav-url')),
        'https://dav.example.com/dav/',
      );
      await tester.enterText(
        find.byKey(const ValueKey('webdav-folder')),
        'Backup',
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          '手机 ZIP 和跨端 JSON 保存在网盘「Backup/backups」。JSON 不含剪贴板和密码，文件未加密，请妥善保管。',
        ),
        findsOneWidget,
      );

      await _scrollTo(tester, find.byKey(const ValueKey('webdav-save')));
      await tester.tap(find.byKey(const ValueKey('webdav-save')));
      await tester.pumpAndSettle();
      expect(host.webDavSaves, [
        (
          'https://dav.example.com/dav/',
          'me@example.com',
          'app-password',
          'Backup',
          'secret',
        ),
      ]);
      expect(find.text('已保存，连接正常'), findsOneWidget);

      final personalSwitch = find.byWidgetPredicate(
        (widget) =>
            widget is RheinmetallSwitch && widget.semanticLabel == '包含词库和学习记录',
      );
      await _scrollTo(tester, personalSwitch);
      await tester.tap(personalSwitch);
      await tester.pumpAndSettle();
      final historySwitch = find.byWidgetPredicate(
        (widget) =>
            widget is RheinmetallSwitch && widget.semanticLabel == '包含剪贴板历史',
      );
      await _scrollTo(tester, historySwitch);
      await tester.tap(historySwitch);
      await tester.pumpAndSettle();
      expect(host.webDavOptionWrites, [(true, false), (true, true)]);

      await _scrollTo(tester, find.byKey(const ValueKey('webdav-upload')));
      await tester.tap(find.byKey(const ValueKey('webdav-upload')));
      await tester.pumpAndSettle();
      expect(host.webDavUploadBackupWrites, [(true, true)]);
      expect(find.text('已上传「ZIME备份-2026-12-23-103005.zip」'), findsOneWidget);

      await _scrollTo(tester, find.byKey(const ValueKey('webdav-list')));
      await tester.tap(find.byKey(const ValueKey('webdav-list')));
      await tester.pumpAndSettle();
      expect(host.webDavListCalls, 1);
      expect(find.text('云端有 2 份备份'), findsOneWidget);
      expect(find.text('ZIME备份-2026-12-23-103005.zip'), findsOneWidget);
      expect(find.text('ZIME-Android-2026-12-23-103005.json'), findsOneWidget);
      expect(find.textContaining('2026-12-23 10:30'), findsOneWidget);
      expect(find.textContaining('1.0 MB'), findsOneWidget);

      await _scrollTo(tester, find.byKey(const ValueKey('webdav-portable')));
      await tester.tap(find.byKey(const ValueKey('webdav-portable')));
      await tester.pumpAndSettle();
      expect(host.webDavUploadPortableWrites, [true]);
      expect(
        find.text('已上传「ZIME-Android-2026-12-23-103005.json」'),
        findsOneWidget,
      );
      expect(find.text('ZIME备份-2026-12-23-103005.zip'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('webdav-list')));
      await tester.pumpAndSettle();

      await _scrollTo(
        tester,
        find.byKey(
          const ValueKey('webdav-restore-ZIME备份-2026-12-23-103005.zip'),
        ),
      );
      await tester.tap(
        find.byKey(
          const ValueKey('webdav-restore-ZIME备份-2026-12-23-103005.zip'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('从云端恢复'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('「ZIME备份-2026-12-23-103005.zip」里的设置和词库会覆盖现在的，剪贴板记录会合并。'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('webdav-restore-confirm')));
      await tester.pumpAndSettle();
      expect(host.webDavRestores, ['ZIME备份-2026-12-23-103005.zip']);
      expect(find.text('恢复完成，设置已生效'), findsOneWidget);

      await _scrollTo(
        tester,
        find.byKey(
          const ValueKey('webdav-merge-ZIME-Android-2026-12-23-103005.json'),
        ),
      );
      await tester.tap(
        find.byKey(
          const ValueKey('webdav-merge-ZIME-Android-2026-12-23-103005.json'),
        ),
      );
      await tester.pumpAndSettle();
      expect(host.webDavPortableReads, ['ZIME-Android-2026-12-23-103005.json']);
      expect(find.text('合并跨端备份'), findsOneWidget);
      expect(find.text('拼音词库 2 个，短语 5 条，选词库 1 个。'), findsOneWidget);
      expect(find.text('重复的联想记录取较高次数。'), findsOneWidget);
      expect(find.text('将跳过 3 项不兼容或已停用的内容。'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(host.webDavDiscards, ['plan-token']);

      await tester.tap(
        find.byKey(
          const ValueKey('webdav-merge-ZIME-Android-2026-12-23-103005.json'),
        ),
      );
      await tester.pumpAndSettle();
      final displaySwitch = find.byWidgetPredicate(
        (widget) =>
            widget is RheinmetallSwitch && widget.semanticLabel == '合并外观与显示',
      );
      await tester.tap(displaySwitch);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('webdav-merge-confirm')));
      await tester.pumpAndSettle();
      expect(host.webDavMerges, [('plan-token', true, false, true)]);
      expect(find.text('合并完成，新增 1 个词库，请到词库管理应用更改'), findsOneWidget);

      await _scrollTo(
        tester,
        find.byKey(
          const ValueKey('webdav-delete-ZIME-Android-2026-12-23-103005.json'),
        ),
      );
      await tester.tap(
        find.byKey(
          const ValueKey('webdav-delete-ZIME-Android-2026-12-23-103005.json'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('删除云端备份'), findsOneWidget);
      expect(
        find.text('从网盘上删掉「ZIME-Android-2026-12-23-103005.json」，删了找不回来。'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('webdav-delete-confirm')));
      await tester.pumpAndSettle();
      expect(host.webDavDeletes, ['ZIME-Android-2026-12-23-103005.json']);
      expect(find.text('ZIME-Android-2026-12-23-103005.json'), findsNothing);
      expect(find.text('已删除'), findsOneWidget);

      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(find.text('ZIME // CROSS-DEVICE SYNC'), findsOneWidget);
    },
  );

  testWidgets('webdav page retries after load failure', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.webDavLoadError = true;
    await _openWebDavPage(tester, host);
    expect(find.text('加载 WebDAV 设置失败'), findsOneWidget);

    host.webDavLoadError = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('ZIME // WEBDAV'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('webdav-url')))
          .controller!
          .text,
      'https://dav.jianguoyun.com/dav/',
    );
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

  test(
    'ClipboardSyncData parses followers, kicked devices and kicked flag',
    () {
      final data = ClipboardSyncData.fromMap({
        'lan': {
          'isHub': true,
          'lastHubName': 'MacBook',
          'roleChangedAt': 123456,
          'followers': [
            {
              'id': 'android-old',
              'name': '旧手机',
              'platform': 'android',
              'lastSeen': 1700000000000,
            },
          ],
          'kickedDevices': ['android-old-2'],
          'kicked': true,
        },
      });
      expect(data.isHub, isTrue);
      expect(data.lastHubName, 'MacBook');
      expect(data.roleChangedAt, 123456);
      expect(data.followers.single.id, 'android-old');
      expect(data.followers.single.name, '旧手机');
      expect(data.followers.single.lastSeen, 1700000000000);
      expect(data.kickedDevices, ['android-old-2']);
      expect(data.kicked, isTrue);
    },
  );

  testWidgets('sync node role card kicks and restores followers', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview())
      ..clipboardSyncData = _clipboardNodeSyncData(
        isHub: true,
        followers: [
          {
            'id': 'android-old',
            'name': '旧手机',
            'platform': 'android',
            'lastSeen': 1700000000000,
          },
        ],
        kickedDevices: ['android-old-2'],
      );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();
    await tester.tap(find.text('跨端同步与快传'));
    await tester.pumpAndSettle();

    await _scrollTo(
      tester,
      find.byKey(const ValueKey('follower-row-android-old')),
    );
    expect(find.text('根服务器'), findsWidgets);
    expect(find.text('从节点（1）'), findsOneWidget);
    expect(find.text('已移出同步的设备（1）'), findsOneWidget);
    await _scrollTo(
      tester,
      find.byKey(const ValueKey('kick-follower-android-old')),
    );
    await tester.tap(find.byKey(const ValueKey('kick-follower-android-old')));
    await tester.pumpAndSettle();
    expect(host.lanKickWrites, ['android-old']);

    await _scrollTo(
      tester,
      find.byKey(const ValueKey('unkick-follower-android-old-2')),
    );
    await tester.tap(
      find.byKey(const ValueKey('unkick-follower-android-old-2')),
    );
    await tester.pumpAndSettle();
    expect(host.lanUnkickWrites, ['android-old-2']);
  });

  testWidgets('kicked follower sees banner and can recheck sync', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview())
      ..clipboardSyncData = _clipboardNodeSyncData(
        isHub: false,
        lastHubName: 'MacBook',
        kicked: true,
      );
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();
    await tester.tap(find.text('跨端同步与快传'));
    await tester.pumpAndSettle();

    await _scrollTo(
      tester,
      find.byKey(const ValueKey('node-role-kicked-banner')),
    );
    expect(find.text('被移出同步'), findsWidgets);
    expect(find.textContaining('本机已被主节点「MacBook」移出同步'), findsOneWidget);
    await _scrollTo(tester, find.byKey(const ValueKey('node-role-recheck')));
    await tester.tap(find.byKey(const ValueKey('node-role-recheck')));
    await tester.pumpAndSettle();
    expect(host.lanSyncNowCalls, 1);
  });

  testWidgets('clipboard groups page toggles, renames, reorders and deletes', (
    tester,
  ) async {
    final host = await openClipboardGroups(tester, entry: 'record-1');

    expect(host.clipboardGroupEntryCalls, 1);
    expect(find.text('剪贴板分组'), findsOneWidget);
    expect(find.text('ZIME // CLIPBOARD GROUPS'), findsOneWidget);
    expect(find.text('工作'), findsOneWidget);
    expect(find.text('2 条'), findsOneWidget);
    expect(find.text('长按拖动调整顺序。关掉的分类不显示，记录仍在「全部」里。'), findsOneWidget);

    Finder switchFor(String label) => find.byWidgetPredicate(
      (widget) => widget is RheinmetallSwitch && widget.semanticLabel == label,
    );
    final imageSwitch = switchFor('图片');
    expect(tester.widget<RheinmetallSwitch>(imageSwitch).value, isFalse);
    await tester.tap(imageSwitch);
    await tester.pumpAndSettle();
    expect(host.clipboardCategoryHiddenWrites, [('IMAGE', false)]);
    expect(tester.widget<RheinmetallSwitch>(switchFor('图片')).value, isTrue);

    await tester.tap(find.byKey(const ValueKey('clipboard-group-add')));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('clipboard-group-name'));
    final save = find.byKey(const ValueKey('clipboard-group-name-save'));
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('新建分组'),
      ),
      findsOneWidget,
    );

    await tester.enterText(field, '工作');
    await tester.pump();
    expect(find.text('已经有「工作」分组'), findsOneWidget);
    expect(tester.widget<TextButton>(save).onPressed, isNull);

    await tester.enterText(field, '文字');
    await tester.pump();
    expect(find.text('「文字」是自带分类'), findsOneWidget);

    await tester.enterText(field, '一二三四五六七八九十十一');
    await tester.pump();
    expect(find.text('分组名称最多 10 个字'), findsOneWidget);

    await tester.enterText(field, '常用语');
    await tester.pump();
    expect(find.text('已经有「工作」分组'), findsNothing);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(host.clipboardGroupAdds, [('常用语', 'record-1')]);
    expect(find.text('常用语'), findsOneWidget);
    expect(find.text('1 条'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('clipboard-group-row:g1')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, '工作');
    await tester.enterText(field, '个人');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(host.clipboardGroupRenames, [('g1', '个人')]);
    expect(find.text('个人'), findsOneWidget);

    final list = tester.widget<ReorderableListView>(
      find.byType(ReorderableListView),
    );
    list.onReorderItem!(0, 2);
    await tester.pumpAndSettle();
    expect(host.clipboardGroupOrderWrites, [
      ['LINK', 'IMAGE', 'TEXT', 'group:g1', 'group:group-1'],
    ]);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('clipboard-group-row:g1')),
        matching: find.byTooltip('删除'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('删除分组「个人」？'), findsOneWidget);
    expect(find.text('里面的 2 条记录不会删除，仍在「全部」里。'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('clipboard-group-delete-confirm')),
    );
    await tester.pumpAndSettle();
    expect(host.clipboardGroupDeletes, ['g1']);
    expect(find.byKey(const ValueKey('clipboard-group-row:g1')), findsNothing);
  });

  testWidgets('clipboard groups shows server error and root back closes', (
    tester,
  ) async {
    final host = await openClipboardGroups(tester);
    host.clipboardGroupMutationError = '保存失败，请重试';

    await tester.tap(find.byKey(const ValueKey('clipboard-group-row:g1')));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('clipboard-group-name'));
    final save = find.byKey(const ValueKey('clipboard-group-name-save'));
    await tester.enterText(field, '个人');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('保存失败，请重试'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(field, '个人空间');
    await tester.pump();
    expect(find.text('保存失败，请重试'), findsNothing);
    host.clipboardGroupMutationError = null;
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(host.clipboardGroupRenames.last, ('g1', '个人空间'));
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(find.byKey(const ValueKey('clipboard-group-add')));
    await tester.pumpAndSettle();
    await tester.enterText(field, '家人');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(host.clipboardGroupAdds.last, ('家人', null));
    expect(find.text('0 条'), findsOneWidget);

    final newGroup = host.clipboardGroups.tabs.last;
    await tester.tap(
      find.descendant(
        of: find.byKey(ValueKey('clipboard-group-row:${newGroup.groupId}')),
        matching: find.byTooltip('删除'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('分组里没有记录。'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(host.clipboardGroupDeletes, isEmpty);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(host.closeSettingsCalls, 1);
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
    expect(find.text('ZIME // SCHEMA SETTINGS'), findsOneWidget);
    expect(find.text('已安装的方案'), findsOneWidget);
    expect(find.text('导入方案'), findsWidgets);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await _scrollPageTo(tester, find.text('已安装的方案'));
    await tester.tap(find.text('已安装的方案'));
    await tester.pumpAndSettle();
    expect(find.text('ZIME // SCHEMA SETTINGS'), findsOneWidget);
    expect(find.text('朙月拼音'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('双拼方案'));
    await tester.pumpAndSettle();
    expect(find.text('ZIME // DOUBLE PINYIN'), findsOneWidget);
    expect(find.text('小鹤双拼'), findsOneWidget);
    expect(host.doublePinyinSettingsCalls, 1);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    await _scrollPageTo(tester, find.text('中文输入'));
    await tester.tap(find.text('中文输入'));
    await tester.pumpAndSettle();
    expect(find.text('中文输出'), findsOneWidget);
    expect(host.languageInputSettingsCalls, 1);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await _scrollPageTo(tester, find.text('英文输入'));
    await tester.tap(find.text('英文输入'));
    await tester.pumpAndSettle();
    expect(find.text('MODULE // ENGLISH INPUT'), findsOneWidget);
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
    expect(find.text('假名输入'), findsOneWidget);
  });

  testWidgets(
    'chinese input page toggles options, typo strength and fuzzy items',
    (tester) async {
      useTallPhoneViewport(tester);
      final host = _FakeSettingsHost(_overview());
      await _openLanguagesPage(tester, host);
      await _scrollPageTo(tester, find.text('中文输入'));
      await tester.tap(find.text('中文输入'));
      await tester.pumpAndSettle();

      expect(find.text('ZIME // CHINESE INPUT'), findsOneWidget);
      expect(find.text('全拼长句备选'), findsOneWidget);

      final traditional = find.byKey(
        const ValueKey('lang-toggle-traditionalOutput'),
      );
      await _scrollPageTo(tester, traditional);
      final traditionalSwitch = find.descendant(
        of: traditional,
        matching: find.byType(RheinmetallSwitch),
      );
      expect(tester.widget<RheinmetallSwitch>(traditionalSwitch).value, isTrue);
      await tester.tap(traditional);
      await tester.pumpAndSettle();
      expect(host.languageInputWrites, [
        ('chinese', 'traditionalOutput', false),
      ]);
      expect(
        tester.widget<RheinmetallSwitch>(traditionalSwitch).value,
        isFalse,
      );

      final leadSlider = find.descendant(
        of: find.byKey(const ValueKey('typo-lead-strength')),
        matching: find.byType(Slider),
      );
      await _scrollPageTo(tester, leadSlider);
      final sliderRect = tester.getRect(leadSlider);
      await tester.tapAt(Offset(sliderRect.right - 2, sliderRect.center.dy));
      await tester.pumpAndSettle();
      expect(host.languageInputWrites.last, (
        'chinese',
        'typoLead',
        'AGGRESSIVE',
      ));

      await _scrollPageTo(
        tester,
        find.byKey(const ValueKey('typo-effect-summary')),
      );
      expect(find.text('当前设置的效果'), findsOneWidget);
      expect(find.text('顺序纠错：打反也出候选'), findsOneWidget);
      expect(find.text('漏键纠错：漏字母也出候选'), findsOneWidget);

      await _scrollPageTo(
        tester,
        find.byKey(const ValueKey('fuzzy-double-pinyin-hint')),
      );
      expect(find.text('打开上面的开关后，双拼才用模糊音'), findsOneWidget);
      final fuzzyDouble = find.byKey(
        const ValueKey('lang-toggle-fuzzyDoublePinyin'),
      );
      await tester.ensureVisible(fuzzyDouble);
      await tester.pumpAndSettle();
      await tester.tap(fuzzyDouble);
      await tester.pumpAndSettle();
      expect(host.languageInputWrites.last, (
        'chinese',
        'fuzzyDoublePinyin',
        true,
      ));
      expect(find.text('打开上面的开关后，双拼才用模糊音'), findsNothing);
      expect(find.text('现在点左栏才会合并近音。打开后，直接按数字也会列出近音词。'), findsOneWidget);

      final fuzzy = find.byKey(const ValueKey('lang-toggle-fuzzy:n_l'));
      await _scrollPageTo(tester, fuzzy);
      expect(find.text('n / l 不分'), findsOneWidget);
      expect(find.text('nan ↔ lan'), findsOneWidget);
      final fuzzySwitch = find.descendant(
        of: fuzzy,
        matching: find.byType(RheinmetallSwitch),
      );
      expect(tester.widget<RheinmetallSwitch>(fuzzySwitch).value, isTrue);
      await tester.tap(fuzzy);
      await tester.pumpAndSettle();
      expect(host.languageInputWrites.last, ('chinese', 'fuzzy:n_l', false));
      expect(tester.widget<RheinmetallSwitch>(fuzzySwitch).value, isFalse);
    },
  );

  testWidgets('chinese input page locks fuzzy t9 when no fuzzy group is on', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    final base = host.languageInputData['chinese']!;
    host.languageInputData['chinese'] = LanguageInputSettingsData(
      toggles: base.toggles,
      longVowelKey: base.longVowelKey,
      hasCylm: base.hasCylm,
      supportFullPinyin: base.supportFullPinyin,
      supportDoublePinyin: base.supportDoublePinyin,
      supportNineKey: base.supportNineKey,
      showDoublePinyinCorrection: base.showDoublePinyinCorrection,
      typoLead: base.typoLead,
      typoDigit: base.typoDigit,
      leadOptions: base.leadOptions,
      digitOptions: base.digitOptions,
      leadText: base.leadText,
      typoEffects: base.typoEffects,
      digitText: base.digitText,
      typoSummary: base.typoSummary,
      fuzzyItems: const [
        LanguageInputFuzzyItem(
          id: 'n_l',
          title: 'n / l 不分',
          example: 'nan ↔ lan',
          enabled: false,
        ),
      ],
      usingDoublePinyin: base.usingDoublePinyin,
      usingNineKey: base.usingNineKey,
    );
    await _openLanguagesPage(tester, host);
    await _scrollPageTo(tester, find.text('中文输入'));
    await tester.tap(find.text('中文输入'));
    await tester.pumpAndSettle();

    final t9 = find.byKey(const ValueKey('lang-toggle-fuzzyT9Digits'));
    await _scrollPageTo(tester, t9);
    final t9Switch = find.descendant(
      of: t9,
      matching: find.byType(RheinmetallSwitch),
    );
    expect(tester.widget<RheinmetallSwitch>(t9Switch).onChanged, isNull);
    expect(find.text('下面至少开一组才起作用'), findsOneWidget);
  });

  testWidgets('english input page toggles email suffixes and legends', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openLanguagesPage(tester, host);
    await _scrollPageTo(tester, find.text('英文输入'));
    await tester.tap(find.text('英文输入'));
    await tester.pumpAndSettle();

    expect(find.text('MODULE // ENGLISH INPUT'), findsOneWidget);
    expect(find.text('网址、邮箱框自动切英文'), findsOneWidget);

    final email = find.byKey(const ValueKey('lang-toggle-emailSuffixes'));
    await _scrollPageTo(tester, email);
    expect(find.text('qq.com'), findsOneWidget);
    expect(find.text('163.com'), findsOneWidget);
    await tester.tap(email);
    await tester.pumpAndSettle();
    expect(host.languageInputWrites, [('english', 'emailSuffixes', false)]);
    expect(find.text('qq.com'), findsNothing);
    expect(find.text('候选栏不给后缀'), findsOneWidget);

    final leave = find.byKey(const ValueKey('lang-toggle-leaveEnglishOnOpen'));
    await tester.scrollUntilVisible(
      leave,
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(leave);
    await tester.pumpAndSettle();
    await tester.tap(leave);
    await tester.pumpAndSettle();
    expect(host.languageInputWrites.last, (
      'english',
      'leaveEnglishOnOpen',
      true,
    ));
  });

  testWidgets('japanese input page switches long vowel key and opens lookup', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.languageData = _languageData(
      japaneseEnabled: true,
      japanesePack: _japanesePackReady(),
    );
    await _openLanguagesPage(tester, host);
    await _scrollPageTo(tester, find.text('日语输入'));
    await tester.tap(find.text('日语输入'));
    await tester.pumpAndSettle();

    expect(find.text('ZIME // JAPANESE INPUT'), findsOneWidget);
    final directKana = find.byKey(const ValueKey('lang-toggle-directKana'));
    await _scrollPageTo(tester, directKana);
    await tester.tap(directKana);
    await tester.pumpAndSettle();
    expect(host.languageInputWrites.last, ('japanese', 'directKana', false));
    expect(find.text('需先打开「假名输入直出」'), findsOneWidget);

    final separate = find.byKey(const ValueKey('long-vowel-key:SEPARATE'));
    await _scrollPageTo(tester, separate);
    await tester.tap(separate);
    await tester.pumpAndSettle();
    expect(host.languageInputWrites.last, (
      'japanese',
      'longVowelKey',
      'SEPARATE',
    ));

    final lookup = find.byKey(const ValueKey('japanese-open-lookup'));
    await _scrollPageTo(tester, lookup);
    await tester.tap(lookup);
    await tester.pumpAndSettle();
    expect(find.text('ZIME // DICTIONARY'), findsOneWidget);
  });

  testWidgets('language input page retries after load failure', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.languageInputLoadError = Exception('load failed');
    await _openLanguagesPage(tester, host);
    await _scrollPageTo(tester, find.text('中文输入'));
    await tester.tap(find.text('中文输入'));
    await tester.pumpAndSettle();
    expect(find.text('加载中文输入设置失败'), findsOneWidget);

    host.languageInputLoadError = null;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('中文输出'), findsOneWidget);
    expect(host.languageInputSettingsCalls, 1);
  });

  testWidgets('double pinyin page toggles flags, schemes and semicolon mode', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openDoublePinyinPage(tester, host);

    expect(find.text('ZIME // DOUBLE PINYIN'), findsOneWidget);
    expect(find.text('在「语言与方案」里切换双拼。内置方案可以复制后改键位。'), findsOneWidget);
    expect(find.text('只打声母不出词'), findsOneWidget);

    final abbreviation = find.byKey(
      const ValueKey('double-pinyin-abbreviation'),
    );
    final abbreviationSwitch = find.descendant(
      of: abbreviation,
      matching: find.byType(RheinmetallSwitch),
    );
    expect(tester.widget<RheinmetallSwitch>(abbreviationSwitch).value, isFalse);
    await tester.tap(abbreviation);
    await tester.pumpAndSettle();
    expect(host.doublePinyinFlagWrites, [('abbreviation', true)]);
    expect(find.text('微信支付'), findsOneWidget);

    final fullPinyin = find.byKey(
      const ValueKey('double-pinyin-show-full-pinyin'),
    );
    final fullPinyinSwitch = find.descendant(
      of: fullPinyin,
      matching: find.byType(RheinmetallSwitch),
    );
    expect(tester.widget<RheinmetallSwitch>(fullPinyinSwitch).value, isTrue);
    await tester.tap(fullPinyin);
    await tester.pumpAndSettle();
    expect(host.doublePinyinFlagWrites.last, ('showFullPinyin', false));
    expect(tester.widget<RheinmetallSwitch>(fullPinyinSwitch).value, isFalse);

    await _scrollPageTo(
      tester,
      find.byKey(const ValueKey('double-pinyin:double_pinyin_microsoft')),
    );
    expect(find.text('内置 · “双拼”打作 ud\'pb · 1 组同码'), findsOneWidget);

    final t9 = find.byKey(
      const ValueKey('double-pinyin-enabled:double_pinyin_flypy_t9'),
    );
    await _scrollPageTo(tester, t9);
    await tester.tap(t9);
    await tester.pumpAndSettle();
    expect(host.doublePinyinEnabledWrites, [('double_pinyin_flypy_t9', true)]);
    expect(find.text('已打开，正在应用'), findsOneWidget);

    final microsoftEnabled = find.byKey(
      const ValueKey('double-pinyin-enabled:double_pinyin_microsoft'),
    );
    await _scrollPageTo(tester, microsoftEnabled);
    await tester.tap(microsoftEnabled);
    await tester.pumpAndSettle();
    expect(host.doublePinyinEnabledWrites.last, (
      'double_pinyin_microsoft',
      true,
    ));

    final semicolon = find.byKey(
      const ValueKey(
        'double-pinyin-semicolon-on-shift:double_pinyin_microsoft',
      ),
    );
    await _scrollPageTo(tester, semicolon);
    await tester.tap(semicolon);
    await tester.pumpAndSettle();
    expect(host.doublePinyinFlagWrites.last, ('semicolonOnShift', true));
    final semicolonSwitch = find.descendant(
      of: semicolon,
      matching: find.byType(RheinmetallSwitch),
    );
    expect(tester.widget<RheinmetallSwitch>(semicolonSwitch).value, isTrue);
  });

  testWidgets('double pinyin editor validates keys, collisions and saves', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openDoublePinyinPage(tester, host);

    const customId = 'custom_shuangpin_0123456789abcdef0123456789abcdef';
    final edit = find.byKey(const ValueKey('double-pinyin-edit:$customId'));
    await _scrollPageTo(tester, edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.text('ZIME // DOUBLE PINYIN EDITOR'), findsOneWidget);

    final nameField = find.byKey(const ValueKey('double-pinyin-name'));
    final save = find.byKey(const ValueKey('double-pinyin-save'));
    await tester.enterText(nameField, '');
    await tester.pumpAndSettle();
    expect(find.text('方案名称需要 1 至 32 个字'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tester.enterText(nameField, '测试方案');
    await tester.pumpAndSettle();
    expect(find.text('方案名称需要 1 至 32 个字'), findsNothing);

    final zhChip = find.byKey(const ValueKey('double-pinyin-item:zh'));
    await tester.ensureVisible(zhChip);
    await tester.pumpAndSettle();
    await tester.tap(zhChip);
    await tester.pumpAndSettle();
    final badKey = find.byKey(const ValueKey('double-pinyin-key:b'));
    await tester.ensureVisible(badKey);
    await tester.pumpAndSettle();
    await tester.tap(badKey);
    await tester.pumpAndSettle();
    expect(find.text('zh 不能用 B 键：B 本身是声母'), findsOneWidget);
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    final goodKey = find.byKey(const ValueKey('double-pinyin-key:a'));
    await tester.ensureVisible(goodKey);
    await tester.pumpAndSettle();
    await tester.tap(goodKey);
    await tester.pumpAndSettle();

    final iChip = find.byKey(const ValueKey('double-pinyin-item:i'));
    await tester.ensureVisible(iChip);
    await tester.pumpAndSettle();
    await tester.tap(iChip);
    await tester.pumpAndSettle();
    final eKey = find.byKey(const ValueKey('double-pinyin-key:e'));
    await tester.ensureVisible(eKey);
    await tester.pumpAndSettle();
    await tester.tap(eKey);
    await tester.pumpAndSettle();

    final collision = find.text('同码音节：DE = de / di');
    await tester.ensureVisible(collision);
    await tester.pumpAndSettle();
    expect(collision, findsOneWidget);

    final zeroField = find.byKey(const ValueKey('double-pinyin-zero:a'));
    await tester.ensureVisible(zeroField);
    await tester.pumpAndSettle();
    await tester.enterText(zeroField, 'A1b2');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(zeroField).controller!.text, 'ab');

    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('ZIME // DOUBLE PINYIN'), findsOneWidget);
    expect(find.text('已保存，正在应用'), findsOneWidget);
    expect(host.doublePinyinSaves, hasLength(1));
    final saved = host.doublePinyinSaves.single;
    expect(saved.name, '测试方案');
    expect(saved.initials['zh'], 'a');
    expect(saved.finals['i'], 'e');
    expect(saved.zero['a'], 'ab');
    expect(find.text('测试方案'), findsOneWidget);
  });

  testWidgets('double pinyin editor discards changes and delete confirms', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openDoublePinyinPage(tester, host);

    const customId = 'custom_shuangpin_0123456789abcdef0123456789abcdef';
    final edit = find.byKey(const ValueKey('double-pinyin-edit:$customId'));
    await _scrollPageTo(tester, edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();

    final nameField = find.byKey(const ValueKey('double-pinyin-name'));
    await tester.enterText(nameField, '改名方案');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('放弃未保存的修改？'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('double-pinyin-discard-continue')),
    );
    await tester.pumpAndSettle();
    expect(find.text('ZIME // DOUBLE PINYIN EDITOR'), findsOneWidget);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('double-pinyin-discard')));
    await tester.pumpAndSettle();
    expect(find.text('ZIME // DOUBLE PINYIN'), findsOneWidget);
    expect(host.doublePinyinSaves, isEmpty);

    final delete = find.byKey(const ValueKey('double-pinyin-delete:$customId'));
    await _scrollPageTo(tester, delete);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.text('删除此双拼方案？'), findsOneWidget);
    expect(find.text('只删除键位，不删词库。正在用的话会换回小鹤双拼。'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(host.doublePinyinDeletes, isEmpty);

    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('double-pinyin-delete-confirm')),
    );
    await tester.pumpAndSettle();
    expect(host.doublePinyinDeletes, [customId]);
    expect(find.text('已删除'), findsOneWidget);
    expect(find.byKey(const ValueKey('double-pinyin:$customId')), findsNothing);
  });

  testWidgets('double pinyin page shows lock message and retries failure', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.doublePinyinLoadError = Exception('load failed');
    await _openDoublePinyinPage(tester, host);
    expect(find.text('加载双拼方案失败'), findsOneWidget);

    host.doublePinyinLoadError = null;
    host.doublePinyinData = _copyDoublePinyinSettings(
      host.doublePinyinData,
      semicolonLockMessage: '已被「搜狗输入法」锁定',
    );
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('小鹤双拼'), findsOneWidget);
    expect(host.doublePinyinSettingsCalls, 1);

    final semicolon = find.byKey(
      const ValueKey(
        'double-pinyin-semicolon-on-shift:double_pinyin_microsoft',
      ),
    );
    await _scrollPageTo(tester, semicolon);
    expect(find.text('已被「搜狗输入法」锁定'), findsOneWidget);
    await tester.tap(semicolon);
    await tester.pumpAndSettle();
    expect(host.doublePinyinFlagWrites, isEmpty);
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

  testWidgets(
    'speech page renders cards, toggles stt and switches other-audio mode',
    (tester) async {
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
      expect(find.text('AI 文本处理'), findsOneWidget);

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
    },
  );

  testWidgets(
    'speech page edits punctuation, numbers, corrections and debug toggle',
    (tester) async {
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
    },
  );

  testWidgets(
    'speech page selects models, qwen options and polls pack downloads',
    (tester) async {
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
    },
  );

  testWidgets(
    'speech page configures unified AI text processing modes timeout preset and connection',
    (tester) async {
      useTallPhoneViewport(tester);
      final host = _FakeSettingsHost(_overview());
      await _openSpeechPage(tester, host);

      expect(find.text('在线文本校正'), findsNothing);
      expect(find.text('AI 自动调整表述与润色'), findsNothing);
      await _scrollPageTo(tester, find.text('AI 文本处理'));
      expect(find.text('AI 文本处理'), findsOneWidget);
      for (final label in ['仅纠错', '口语润色', '职场正式', '精简要点', '轻松聊天', '中英互译']) {
        await _scrollPageTo(tester, find.text(label));
        expect(find.text(label), findsOneWidget);
      }

      await _scrollPageTo(tester, _speechSwitch('语音识别后自动 AI 文本处理'));
      await tester.tap(_speechSwitch('语音识别后自动 AI 文本处理'));
      await tester.pumpAndSettle();
      expect(host.speechVoiceAiWrites.last, (
        true,
        'https://api.deepseek.com/v1',
        'sk-ai',
        'deepseek-chat',
        'correct',
      ));

      await _scrollPageTo(tester, find.text('1 秒'));
      expect(find.text('校正等待上限'), findsOneWidget);
      await tester.tap(find.text('1 秒'));
      await tester.pumpAndSettle();
      expect(host.speechVoiceAiTimeoutWrites, [1000]);
      expect(find.text('超过 1 秒 仍未返回时立即上屏本地结果，不阻塞打字'), findsOneWidget);

      await _scrollPageTo(
        tester,
        find.byKey(const ValueKey('speech-ai-mode-smooth')),
      );
      await tester.tap(find.byKey(const ValueKey('speech-ai-mode-smooth')));
      await tester.pumpAndSettle();
      expect(host.speechVoiceAiWrites.last.$5, 'smooth');
      expect(find.text('校正等待上限'), findsNothing);

      await _scrollPageTo(
        tester,
        find.byKey(const ValueKey('speech-ai-mode-correct')),
      );
      await tester.tap(find.byKey(const ValueKey('speech-ai-mode-correct')));
      await tester.pumpAndSettle();
      expect(host.speechVoiceAiWrites.last.$5, 'correct');
      expect(find.text('校正等待上限'), findsOneWidget);

      await _scrollPageTo(
        tester,
        find.byKey(const ValueKey('speech-ai-preset-OpenAI')),
      );
      await tester.tap(find.byKey(const ValueKey('speech-ai-preset-OpenAI')));
      await tester.pumpAndSettle();
      expect(host.speechVoiceAiWrites.last, (
        true,
        'https://api.openai.com/v1',
        '',
        'gpt-4o-mini',
        'correct',
      ));
      expect(_keyText(tester, 'speech-ai-status'), '状态：未配置');

      await _scrollPageTo(tester, find.byKey(const ValueKey('speech-ai-key')));
      await tester.enterText(
        find.byKey(const ValueKey('speech-ai-key')),
        'sk-openai',
      );
      await tester.pumpAndSettle();
      expect(host.speechVoiceAiWrites.last.$3, 'sk-openai');
      expect(host.speechVoiceAiWrites.last.$2, 'https://api.openai.com/v1');
      expect(host.speechVoiceAiWrites.last.$4, 'gpt-4o-mini');
      expect(_keyText(tester, 'speech-ai-status'), '状态：未测试');
      expect(find.byKey(const ValueKey('speech-ai-url')), findsOneWidget);
      expect(find.byKey(const ValueKey('speech-ai-model')), findsOneWidget);

      await _scrollPageTo(tester, find.byKey(const ValueKey('speech-ai-test')));
      await tester.tap(find.byKey(const ValueKey('speech-ai-test')));
      await tester.pumpAndSettle();
      expect(host.speechVoiceAiTests, 1);
      expect(_keyText(tester, 'speech-ai-status'), '状态：可用（12-23 10:00 测试）');

      host.speechVoiceAiTestResult = '不可用：接口返回 401';
      await tester.tap(find.byKey(const ValueKey('speech-ai-test')));
      await tester.pumpAndSettle();
      expect(host.speechVoiceAiTests, 2);
      expect(_keyText(tester, 'speech-ai-status'), '状态：不可用：接口返回 401');
    },
  );

  testWidgets('speech page configures online speech routes and priority', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.speechData = _speechData(
      onlineHasPlugins: true,
      onlinePluginReady: true,
    );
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
    expect(
      presetWrite.$1,
      'https://openspeech.bytedance.com/api/v3/auc/bigmodel',
    );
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

    expect(find.text('本地识别后在线校正'), findsNothing);
    expect(find.text('已被『优先使用在线语音』锁定：仅在本地识别启用时生效'), findsNothing);
  });

  testWidgets('speech page switches AI polish styles without a second config', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.speechData = _speechData(
      voiceAiEnabled: false,
      voiceAiMode: 'smooth',
      voiceAiProvider: 'OpenAI',
      voiceAiBaseUrl: 'https://api.openai.com/v1',
      voiceAiApiKey: 'sk-openai',
      voiceAiModel: 'gpt-4o-mini',
    );
    await _openSpeechPage(tester, host);

    expect(find.text('AI 自动调整表述与润色'), findsNothing);
    expect(find.text('校正等待上限'), findsNothing);
    await _scrollPageTo(tester, find.text('口语润色'));
    expect(find.text('口语润色'), findsOneWidget);

    await _scrollPageTo(
      tester,
      find.byKey(const ValueKey('speech-ai-mode-formal')),
    );
    await tester.tap(find.byKey(const ValueKey('speech-ai-mode-formal')));
    await tester.pumpAndSettle();
    expect(host.speechVoiceAiWrites.last, (
      false,
      'https://api.openai.com/v1',
      'sk-openai',
      'gpt-4o-mini',
      'formal',
    ));
    expect(find.text('校正等待上限'), findsNothing);

    await _scrollPageTo(tester, _speechSwitch('语音识别后自动 AI 文本处理'));
    await tester.tap(_speechSwitch('语音识别后自动 AI 文本处理'));
    await tester.pumpAndSettle();
    expect(host.speechVoiceAiWrites.last.$1, isTrue);
    expect(host.speechVoiceAiWrites.last.$5, 'formal');
  });

  testWidgets('speech page hides AI processing when unsupported', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.speechData = _speechData(voiceAiSupported: false);
    await _openSpeechPage(tester, host);

    expect(find.text('AI 文本处理'), findsNothing);
    expect(find.text('在线语音'), findsNothing);
  });

  testWidgets('speech page disables AI connection test without key', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.speechData = _speechData(voiceAiConfigured: false, voiceAiApiKey: '');
    await _openSpeechPage(tester, host);

    expect(find.text('AI 文本处理'), findsOneWidget);
    await _scrollPageTo(tester, find.byKey(const ValueKey('speech-ai-test')));
    final testButton = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey('speech-ai-test')),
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
    expect(
      tester.widget<RheinmetallSwitch>(_speechSwitch('连续语音')).value,
      isTrue,
    );

    host.speechData = _speechData(pillResume: false);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(host.speechSettingsCalls, 2);
    expect(
      tester.widget<RheinmetallSwitch>(_speechSwitch('连续语音')).value,
      isFalse,
    );
  });

  testWidgets('schema page renders enabled, disabled and package rows', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openSchemaPage(tester, host);

    expect(find.text('ZIME // SCHEMA SETTINGS'), findsOneWidget);
    expect(find.text('已安装的方案'), findsOneWidget);
    expect(find.text('导入方案'), findsOneWidget);
    expect(find.text('已启用的输入组合'), findsOneWidget);
    expect(find.text('朙月拼音'), findsOneWidget);
    expect(find.text('中文 · 拼音 · 26 键'), findsOneWidget);
    expect(find.text('0.9'), findsOneWidget);
    expect(find.text('Rime'), findsWidgets);
    expect(find.text('已生效'), findsOneWidget);
    expect(find.byTooltip('当前方案'), findsOneWidget);
    expect(find.text('我的五笔'), findsOneWidget);
    expect(find.text('未指定 · 五笔 · 26 键'), findsOneWidget);
    expect(find.text('自建五笔方案'), findsOneWidget);
    expect(find.text('英文'), findsWidgets);
    expect(find.text('内置英文模式 · 始终开启'), findsOneWidget);
    expect(
      tester
          .widget<RheinmetallSwitch>(
            find.byKey(const ValueKey('schema-toggle:english')),
          )
          .onChanged,
      isNull,
    );

    await _scrollPageTo(tester, find.text('小鹤双拼'));
    expect(find.text('小鹤双拼'), findsOneWidget);
    expect(find.text('长按可在同一语言里排序；语言的先后和默认组合在「语言与方案」里改。'), findsOneWidget);
    expect(find.text('安装或启停方案后自动生效。'), findsOneWidget);
    expect(find.text('仓颉五代'), findsOneWidget);

    await _scrollPageTo(tester, find.text('导入和下载的方案包'));
    expect(find.text('五笔86'), findsOneWidget);
    expect(find.text('已安装 · 2026.12 · 12 个文件'), findsOneWidget);
    expect(find.text('小鹤音形'), findsOneWidget);
    expect(find.text('未安装 · 1.0 · 5 个文件'), findsOneWidget);

    await _scrollPageTo(tester, find.text('「老方案」可以用上自带的标点'));
    expect(find.text('「老方案」可以用上自带的标点'), findsOneWidget);
    expect(find.text('重新安装'), findsOneWidget);
    expect(find.text('不再提示'), findsOneWidget);

    await _scrollPageTo(tester, find.text('重新部署(修复)'));
    expect(find.text('Rime 配置文件(高级)'), findsOneWidget);
    expect(find.text('重新部署(修复)'), findsOneWidget);
  });

  testWidgets('schema page toggles, selects and assigns language', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openSchemaPage(tester, host);

    final flypySwitch = find.byKey(
      const ValueKey('schema-toggle:double_pinyin_flypy'),
    );
    await _scrollPageTo(tester, flypySwitch);
    await tester.tap(flypySwitch);
    await tester.pumpAndSettle();
    expect(host.schemaToggleWrites, ['double_pinyin_flypy']);
    await _scrollPageTo(tester, flypySwitch);
    expect(tester.widget<RheinmetallSwitch>(flypySwitch).value, isTrue);

    await _scrollPageTo(
      tester,
      find.byKey(const ValueKey('schema-card:custom_wubi')),
    );
    await tester.tap(find.text('我的五笔'));
    await tester.pumpAndSettle();
    expect(host.schemaSelectWrites, ['custom_wubi']);
    expect(find.text('已切换到我的五笔'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('schema-card:custom_wubi')),
        matching: find.byTooltip('当前方案'),
      ),
      findsOneWidget,
    );

    final languageButton = find.byKey(
      const ValueKey('schema-language:custom_wubi'),
    );
    await _scrollPageTo(tester, languageButton);
    await tester.tap(languageButton);
    await tester.pumpAndSettle();
    expect(find.text('「我的五笔」的语言'), findsOneWidget);
    expect(find.text('方案未指定语言。键盘布局、语音和手写识别将使用所选语言。'), findsOneWidget);
    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.text('中文')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('英文')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('日语')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('不指定(未指定)')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('schema-language-choice:custom_wubi:ja')),
    );
    await tester.pumpAndSettle();
    expect(host.schemaLanguageAssignWrites, [('custom_wubi', 'ja')]);
    expect(find.text('修改语言'), findsOneWidget);
    expect(find.text('日语 · 五笔 · 26 键'), findsOneWidget);
  });

  testWidgets('schema page blocks disabling last schema and reorders', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.schemaData = _copySchemaSettings(
      host.schemaData,
      enabledRows: [host.schemaData.enabledRows.first],
      enabledIds: const ['luna_pinyin'],
    );
    await _openSchemaPage(tester, host);

    await tester.tap(find.byKey(const ValueKey('schema-toggle:luna_pinyin')));
    await tester.pumpAndSettle();
    expect(host.schemaToggleWrites, ['luna_pinyin']);
    expect(find.text('至少启用一个方案'), findsOneWidget);

    final orderedHost = _FakeSettingsHost(_overview());
    await tester.pumpWidget(
      AndroidSettingsApp(key: UniqueKey(), host: orderedHost),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('输入与方案'));
    await tester.pumpAndSettle();
    await _scrollPageTo(tester, find.text('已安装的方案'));
    await tester.tap(find.text('已安装的方案'));
    await tester.pumpAndSettle();
    final list = tester.widget<ReorderableListView>(
      find.byType(ReorderableListView),
    );
    list.onReorderItem!(0, 2);
    await tester.pumpAndSettle();
    expect(orderedHost.schemaReorderWrites, [
      ['custom_wubi', 'english', 'luna_pinyin'],
    ]);
  });

  testWidgets('schema import warning, dismissal and report dialog', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openSchemaPage(tester, host);

    await tester.tap(find.byKey(const ValueKey('schema-import')));
    await tester.pumpAndSettle();
    expect(find.text('导入方案'), findsNWidgets(2));
    expect(find.text('可以导入：'), findsOneWidget);
    expect(
      find.text(
        '· Rime 方案压缩包(.zip、.tar.gz)\n· 单个方案或词库文件(.schema.yaml、.dict.yaml)',
      ),
      findsOneWidget,
    );
    expect(find.text('导入后自动安装启用，同名文件会先问你。'), findsOneWidget);
    expect(find.text('五笔等常用方案在「扩展 › 方案」里获取。'), findsOneWidget);
    expect(find.text('推荐自带拼音，装上整句模型后更准。'), findsOneWidget);
    expect(find.text('不再显示'), findsOneWidget);

    host.schemaImportResultReport = '导入失败：压缩包损坏';
    await tester.tap(find.byKey(const ValueKey('schema-import-dont-show')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('schema-import-choose')));
    await tester.pumpAndSettle();
    expect(host.schemaImportWarningWrites, [true]);
    expect(host.schemaImportCalls, 1);
    expect(find.text('方案导入结果'), findsOneWidget);
    expect(find.text('导入失败：压缩包损坏'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('schema-import-report-ok')));
    await tester.pumpAndSettle();
    expect(host.schemaClearImportReportCalls, 1);
    expect(find.text('方案导入结果'), findsNothing);

    final dismissedHost = _FakeSettingsHost(_overview());
    dismissedHost.schemaData = _copySchemaSettings(
      dismissedHost.schemaData,
      importWarningDismissed: true,
    );
    await tester.pumpWidget(
      AndroidSettingsApp(key: UniqueKey(), host: dismissedHost),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('输入与方案'));
    await tester.pumpAndSettle();
    await _scrollPageTo(tester, find.text('已安装的方案'));
    await tester.tap(find.text('已安装的方案'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('schema-import')));
    await tester.pumpAndSettle();
    expect(dismissedHost.schemaImportCalls, 1);
    expect(find.text('可以导入：'), findsNothing);
  });

  testWidgets('schema conflict dialog keeps user config and can cancel', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.schemaData = _copySchemaSettings(
      host.schemaData,
      conflict: const SchemaConflictData(
        packageId: 'import_flypy',
        files: [
          SchemaConflictFileData(fileName: 'default.yaml', userConfig: false),
          SchemaConflictFileData(fileName: 'custom.yaml', userConfig: true),
        ],
        schemeIds: ['flypy'],
        canKeepUserConfig: true,
      ),
    );
    await _openSchemaPage(tester, host);

    expect(find.text('更新共用文件与个人配置'), findsOneWidget);
    expect(
      find.textContaining('以下个人配置会被整份替换（可能影响键盘布局绑定、键帽、手势或主题）：'),
      findsOneWidget,
    );
    expect(find.textContaining('custom.yaml'), findsOneWidget);
    expect(find.textContaining('以下 1 个同名文件会先备份再更新：'), findsOneWidget);
    expect(find.text('保留已有个人配置，仅安装其余文件'), findsOneWidget);
    expect(find.text('保留并安装'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('schema-conflict-confirm')));
    await tester.pumpAndSettle();
    expect(host.schemaConflictConfirms, [true]);
    expect(find.text('更新共用文件与个人配置'), findsNothing);

    final cancelHost = _FakeSettingsHost(_overview());
    cancelHost.schemaData = _copySchemaSettings(
      cancelHost.schemaData,
      conflict: const SchemaConflictData(
        packageId: 'import_wubi',
        files: [
          SchemaConflictFileData(fileName: 'wubi.dict.yaml', userConfig: false),
        ],
        schemeIds: ['wubi'],
        canKeepUserConfig: false,
      ),
    );
    await tester.pumpWidget(
      AndroidSettingsApp(key: UniqueKey(), host: cancelHost),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('输入与方案'));
    await tester.pumpAndSettle();
    await _scrollPageTo(tester, find.text('已安装的方案'));
    await tester.tap(find.text('已安装的方案'));
    await tester.pumpAndSettle();
    expect(find.text('更新共用文件'), findsOneWidget);
    expect(find.text('备份并更新'), findsOneWidget);
    expect(find.text('保留已有个人配置，仅安装其余文件'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('schema-conflict-cancel')));
    await tester.pumpAndSettle();
    expect(cancelHost.schemaConflictCancels, 1);
  });

  testWidgets(
    'schema packages install, uninstall, delete and punctuation hints',
    (tester) async {
      useTallPhoneViewport(tester);
      final host = _FakeSettingsHost(_overview());
      host.schemaData = _copySchemaSettings(
        host.schemaData,
        packages: [
          ...host.schemaData.packages,
          const SchemaPackageData(
            packageId: 'import_missing',
            displayName: '旧标点包',
            version: '2024.1',
            installed: true,
            downloaded: true,
            schemaCount: 1,
            fileCount: 2,
            missingPunctuation: true,
          ),
        ],
      );
      await _openSchemaPage(tester, host);

      final flypyRow = find.byKey(
        const ValueKey('schema-package:import_flypy'),
      );
      await _scrollPageTo(tester, flypyRow);
      await tester.tap(
        find.descendant(of: flypyRow, matching: find.text('安装')),
      );
      await tester.pumpAndSettle();
      expect(host.schemaPackageInstalls, ['import_flypy']);

      final wubiRow = find.byKey(const ValueKey('schema-package:import_wubi'));
      await _scrollPageTo(tester, wubiRow);
      await tester.tap(find.descendant(of: wubiRow, matching: find.text('卸载')));
      await tester.pumpAndSettle();
      expect(host.schemaPackageUninstalls, ['import_wubi']);

      final wubiRowAfter = find.byKey(
        const ValueKey('schema-package:import_wubi'),
      );
      await _scrollPageTo(tester, wubiRowAfter);
      await tester.tap(
        find.descendant(of: wubiRowAfter, matching: find.byTooltip('删除下载文件')),
      );
      await tester.pumpAndSettle();
      expect(host.schemaPackageDeletes, ['import_wubi']);
      expect(wubiRowAfter, findsNothing);

      await _scrollPageTo(tester, find.text('「老方案」可以用上自带的标点'));
      await tester.tap(
        find.byKey(const ValueKey('package-reinstall:import_old')),
      );
      await tester.pumpAndSettle();
      expect(host.schemaPackageInstalls, ['import_flypy', 'import_old']);
      expect(find.text('「老方案」可以用上自带的标点'), findsNothing);

      await _scrollPageTo(tester, find.text('「旧标点包」可以用上自带的标点'));
      await tester.tap(
        find.byKey(const ValueKey('package-dismiss-hint:import_missing')),
      );
      await tester.pumpAndSettle();
      expect(host.schemaPunctuationDismissals, ['import_missing']);
      expect(find.text('「旧标点包」可以用上自带的标点'), findsNothing);
    },
  );

  testWidgets('schema reports, missing problems and deploy', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.schemaData = _copySchemaSettings(
      host.schemaData,
      deployReport: '上次部署失败',
      missingProblems: const [
        SchemaMissingProblemData(id: 'missing_schema', reason: '没有方案文件'),
      ],
    );
    await _openSchemaPage(tester, host);

    expect(find.text('上次部署失败'), findsOneWidget);
    expect(find.text('missing_schema：没有方案文件'), findsOneWidget);

    await tester.tap(find.text('停用'));
    await tester.pumpAndSettle();
    expect(host.schemaToggleWrites, ['missing_schema']);

    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    expect(host.schemaClearDeployReportCalls, 1);
    expect(find.text('上次部署失败'), findsNothing);

    host.schemaDeployFailureReport = '部署失败，原因见「关于 › 日志查看器」。';
    await _scrollPageTo(tester, find.byKey(const ValueKey('schema-deploy')));
    await tester.tap(find.byKey(const ValueKey('schema-deploy')));
    await tester.pumpAndSettle();
    expect(host.schemaDeployCalls, 1);
    expect(find.byKey(const ValueKey('schema-deploy-report')), findsOneWidget);
    expect(find.text('部署失败，原因见「关于 › 日志查看器」。'), findsOneWidget);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    expect(host.schemaClearDeployReportCalls, 2);
  });

  testWidgets('schema applying footer shows progress and polls', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.schemaData = _copySchemaSettings(host.schemaData, isApplying: true);
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();
    await tester.tap(find.text('输入与方案'));
    await tester.pumpAndSettle();
    await _scrollPageTo(tester, find.text('已安装的方案'));
    await tester.tap(find.text('已安装的方案'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('正在应用方案更改…'), findsOneWidget);
    final calls = host.schemaSettingsCalls;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(host.schemaSettingsCalls, greaterThan(calls));

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('schema page retries after load failure', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.schemaLoadError = Exception('load failed');
    await _openSchemaPage(tester, host);
    expect(find.text('加载方案设置失败'), findsOneWidget);

    host.schemaLoadError = null;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('朙月拼音'), findsOneWidget);
    expect(find.text('加载方案设置失败'), findsNothing);
  });

  testWidgets('home opens the local model inventory', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await tester.pumpWidget(AndroidSettingsApp(host: host));
    await tester.pumpAndSettle();
    await tester.tap(find.text('本地模型'));
    await tester.pumpAndSettle();
    expect(find.text('已安装模型(2)'), findsOneWidget);
  });

  test('missing models cannot be deleted and have no inferred usage', () {
    final model = ModelLocalModelData.fromMap({
      'id': 'missing',
      'installed': false,
      'canDelete': true,
      'role': '本地方案',
      'purpose': '语音识别',
    })!;
    expect(model.canDelete, isFalse);
    expect(model.lastResult, 0);
    expect(model.installed, isFalse);
  });

  testWidgets('model local page renders models, unknown files and options', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openModelPage(tester, host);

    expect(find.text('ZIME // MODEL MANAGEMENT'), findsOneWidget);
    expect(find.text('模型管理'), findsOneWidget);
    expect(find.text('已安装模型(2)'), findsOneWidget);
    expect(find.text('整句模型'), findsOneWidget);
    expect(find.text('候选增强'), findsNWidgets(2));
    expect(find.text('版本 2026.12 · 90.0 MB'), findsOneWidget);
    expect(find.text('九键词组'), findsOneWidget);
    expect(find.textContaining('必须留一档，可下载别的档替换'), findsOneWidget);
    expect(find.text('ngram_old.bin'), findsOneWidget);
    expect(find.text('认不出版本'), findsOneWidget);
    expect(find.text('和「九键词组」同名，挡着它安装'), findsOneWidget);
    expect(find.text('模型在手机上运行，会耗电、发热。'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('model-delete:sentence_model')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('model-delete:ngram_model')),
      findsNothing,
    );

    await _scrollTo(tester, find.byKey(const ValueKey('model-auto-update')));
    expect(find.text('自动更新模型'), findsOneWidget);
    expect(find.text('有新版本时连着 Wi-Fi 自动更新'), findsOneWidget);
    final autoSwitch = tester.widget<RheinmetallSwitch>(
      find.descendant(
        of: find.byKey(const ValueKey('model-auto-update')),
        matching: find.byType(RheinmetallSwitch),
      ),
    );
    expect(autoSwitch.value, isTrue);

    await _scrollTo(tester, find.byKey(const ValueKey('model-source:CHINA')));
    expect(find.text('自动(当前：中国大陆)'), findsOneWidget);
    expect(find.text('中国大陆优先'), findsOneWidget);
    expect(find.text('海外优先'), findsOneWidget);
    expect(find.text('下载失败会自动换线路。'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('model-source:AUTO')),
        matching: find.byIcon(Icons.radio_button_checked),
      ),
      findsOneWidget,
    );

    await _scrollTo(tester, find.byKey(const ValueKey('model-import-files')));
    expect(find.text('选模型文件、压缩包或文件夹，自动识别是哪个模型。'), findsOneWidget);
    expect(find.byKey(const ValueKey('model-import-folder')), findsOneWidget);
  });

  testWidgets('model local toggles auto update, region and refreshes', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openModelPage(tester, host);

    await _scrollTo(tester, find.byKey(const ValueKey('model-auto-update')));
    await tester.tap(find.byKey(const ValueKey('model-auto-update')));
    await tester.pumpAndSettle();
    expect(host.modelAutoUpdateWrites, [false]);
    final autoSwitch = tester.widget<RheinmetallSwitch>(
      find.descendant(
        of: find.byKey(const ValueKey('model-auto-update')),
        matching: find.byType(RheinmetallSwitch),
      ),
    );
    expect(autoSwitch.value, isFalse);

    await _scrollTo(tester, find.byKey(const ValueKey('model-source:CHINA')));
    await tester.tap(find.byKey(const ValueKey('model-source:CHINA')));
    await tester.pumpAndSettle();
    expect(host.modelRegionWrites, ['CHINA']);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('model-source:CHINA')),
        matching: find.byIcon(Icons.radio_button_checked),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('model-source:AUTO')),
        matching: find.byIcon(Icons.radio_button_unchecked),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('model-refresh')));
    await tester.pumpAndSettle();
    expect(host.modelLocalRefreshCalls, 1);
  });

  testWidgets('model local deletes model and unknown files', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openModelPage(tester, host);

    await tester.tap(find.byKey(const ValueKey('model-delete:sentence_model')));
    await tester.pumpAndSettle();
    expect(find.text('删除模型'), findsOneWidget);
    expect(find.text('删除「整句模型」？删除后不能恢复。\n中文还开着，打中文时会重新下载。'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(host.modelLocalDeletes, isEmpty);

    await tester.tap(find.byKey(const ValueKey('model-delete:sentence_model')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('model-delete-confirm')));
    await tester.pumpAndSettle();
    expect(host.modelLocalDeletes, ['sentence_model']);
    expect(find.text('模型已删除'), findsOneWidget);
    expect(find.text('整句模型'), findsNothing);
    expect(find.text('已安装模型(1)'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('model-unknown-delete:ngram_model')),
    );
    await tester.pumpAndSettle();
    expect(find.text('删除文件'), findsOneWidget);
    expect(
      find.text('删除 ngram_old.bin？它不是 ZIME 认得的版本，删除后不能恢复。'),
      findsOneWidget,
    );
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(host.modelUnknownDeletes, isEmpty);

    await tester.tap(
      find.byKey(const ValueKey('model-unknown-delete:ngram_model')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('model-unknown-delete-confirm')),
    );
    await tester.pumpAndSettle();
    expect(host.modelUnknownDeletes, ['ngram_model']);
    expect(find.text('已删除'), findsOneWidget);
    expect(find.text('ngram_old.bin'), findsNothing);
  });

  testWidgets('model local imports files and folder with busy state', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openModelPage(tester, host);
    await _scrollTo(tester, find.byKey(const ValueKey('model-import-files')));

    final gate = Completer<void>();
    host.modelImportGate = gate;
    await tester.tap(find.byKey(const ValueKey('model-import-files')));
    await tester.pump();
    expect(find.text('正在导入…'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const ValueKey('model-import-files')),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const ValueKey('model-import-folder')),
          )
          .onPressed,
      isNull,
    );
    gate.complete();
    await tester.pumpAndSettle();
    expect(host.modelImportFileCalls, 1);
    expect(find.text('已导入：整句模型'), findsOneWidget);
    expect(find.text('正在导入…'), findsNothing);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    host.modelImportGate = null;
    host.modelImportMessage = '没有找到可导入的文件';
    await tester.tap(find.byKey(const ValueKey('model-import-folder')));
    await tester.pumpAndSettle();
    expect(host.modelImportFolderCalls, 1);
    expect(find.text('没有找到可导入的文件'), findsOneWidget);
  });

  testWidgets('model local shows refreshing state and polls', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    final original = host.modelLocalData;
    host.modelLocalData = _copyModelLocalSettings(
      host.modelLocalData,
      models: const [],
      unknownItems: const [],
      refreshing: true,
    );
    await _openModelPage(tester, host);
    expect(find.text('已安装模型(0)'), findsOneWidget);
    expect(find.text('正在检查已下载的模型…'), findsOneWidget);
    expect(host.modelLocalSettingsCalls, 1);
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('model-refresh')))
          .onPressed,
      isNull,
    );

    host.modelLocalData = original;
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(host.modelLocalSettingsCalls, greaterThanOrEqualTo(2));
    expect(find.text('整句模型'), findsOneWidget);
    expect(find.text('正在检查已下载的模型…'), findsNothing);
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('model-refresh')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('model local page retries after load failure', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.modelLocalLoadError = Exception('load failed');
    await _openModelPage(tester, host);
    expect(find.text('加载模型管理失败'), findsOneWidget);

    host.modelLocalLoadError = null;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('整句模型'), findsOneWidget);
    expect(find.text('加载模型管理失败'), findsNothing);
  });

  testWidgets('backup page renders cards and saves backup choices', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.backupSettings = const BackupSettingsData(
      includePersonal: true,
      includeClipboardHistory: false,
      webdavConfigured: true,
    );
    await _openBackupPage(tester, host);

    expect(find.text('备份与恢复'), findsOneWidget);
    expect(find.text('ZIME // BACKUP & RESTORE'), findsOneWidget);
    expect(find.text('备份内容'), findsOneWidget);
    expect(find.text('手机备份（ZIP）'), findsOneWidget);
    expect(find.text('自定义按键备份'), findsOneWidget);
    expect(find.text('跨端备份（JSON）'), findsOneWidget);
    expect(find.text('云端'), findsOneWidget);
    expect(
      find.text('手机 ZIP 备份总会包含设置、主题、布局、打字统计和固定的剪贴板记录。不含插件、模型、图片和密码。'),
      findsOneWidget,
    );
    expect(find.text('导出备份'), findsOneWidget);
    expect(find.text('从备份恢复'), findsOneWidget);
    expect(find.text('管理符号预设'), findsOneWidget);
    expect(find.text('已设置'), findsOneWidget);

    final personalSwitch = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '包含词库和学习记录',
    );
    await _scrollTo(tester, personalSwitch);
    expect(tester.widget<RheinmetallSwitch>(personalSwitch).value, isTrue);
    await tester.tap(personalSwitch);
    await tester.pumpAndSettle();
    expect(host.backupPersonalWrites, [false]);

    final clipboardSwitch = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '包含剪贴板历史',
    );
    await _scrollTo(tester, clipboardSwitch);
    expect(tester.widget<RheinmetallSwitch>(clipboardSwitch).value, isFalse);
    await tester.tap(clipboardSwitch);
    await tester.pumpAndSettle();
    expect(host.backupClipboardWrites, [true]);

    await _scrollTo(
      tester,
      find.byKey(const ValueKey('backup-key-editor-jump')),
    );
    await tester.tap(find.byKey(const ValueKey('backup-key-editor-jump')));
    await tester.pumpAndSettle();
    expect(host.layoutTools, ['key_editor']);

    await _scrollTo(tester, find.text('WebDAV 云端备份'));
    await tester.tap(find.text('WebDAV 云端备份'));
    await tester.pumpAndSettle();
    expect(find.text('ZIME // WEBDAV'), findsOneWidget);
  });

  testWidgets('backup page exports and restores local zip backup', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openBackupPage(tester, host);

    await tester.tap(find.byKey(const ValueKey('backup-export-zip')));
    await tester.pumpAndSettle();
    expect(host.backupExportZipCalls, 1);
    expect(find.text('备份已导出'), findsOneWidget);

    host.backupImportResult = const BackupImportResult(
      kind: 'zip',
      token: 'zip-1',
      message: null,
      plan: null,
    );
    await tester.tap(find.byKey(const ValueKey('backup-import-zip')));
    await tester.pumpAndSettle();
    expect(find.text('从备份恢复'), findsWidgets);
    expect(find.text('备份里的设置和词库会覆盖现在的，剪贴板记录和打字统计会合并。'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(host.backupDiscards, ['zip-1']);
    expect(host.backupAppliedZips, isEmpty);

    host.backupImportResult = const BackupImportResult(
      kind: 'zip',
      token: 'zip-2',
      message: null,
      plan: null,
    );
    await tester.tap(find.byKey(const ValueKey('backup-import-zip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('backup-zip-confirm')));
    await tester.pumpAndSettle();
    expect(host.backupAppliedZips, ['zip-2']);
    expect(find.text('恢复完成，设置已生效'), findsOneWidget);

    host.backupImportResult = const BackupImportResult(
      kind: 'keys',
      token: 'auto-key',
      message: '已识别为「自定义按键备份」，确认后将仅恢复按键配置',
      plan: null,
    );
    await tester.tap(find.byKey(const ValueKey('backup-import-zip')));
    await tester.pumpAndSettle();
    expect(find.text('恢复自定义按键'), findsOneWidget);
    expect(find.text('已识别为「自定义按键备份」，确认后将仅恢复按键配置'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(host.backupDiscards, ['zip-1', 'auto-key']);

    host.backupImportResult = const BackupImportResult(
      kind: 'none',
      token: null,
      message: '无法导入：不是有效的 ZIME 备份',
      plan: null,
    );
    await tester.tap(find.byKey(const ValueKey('backup-import-zip')));
    await tester.pumpAndSettle();
    expect(find.text('无法导入：不是有效的 ZIME 备份'), findsOneWidget);
  });

  testWidgets('backup page exports and restores key settings backup', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openBackupPage(tester, host);

    final exportKeys = find.byKey(const ValueKey('backup-keys-export'));
    await _scrollTo(tester, exportKeys);
    await tester.tap(exportKeys);
    await tester.pumpAndSettle();
    expect(host.backupExportKeysCalls, 1);
    expect(find.text('自定义按键备份已导出'), findsOneWidget);

    host.backupReadKeysResult = const BackupImportResult(
      kind: 'keys',
      token: 'key-1',
      message: null,
      plan: null,
    );
    await tester.tap(find.byKey(const ValueKey('backup-keys-import')));
    await tester.pumpAndSettle();
    expect(find.text('恢复自定义按键'), findsOneWidget);
    expect(
      find.text('将覆盖当前的自定义按键符号、滑动动作、符号栏及符号预设。词库、主题和其他设置不会改变。'),
      findsOneWidget,
    );
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(host.backupDiscards, ['key-1']);
    expect(host.backupAppliedKeys, isEmpty);

    host.backupReadKeysResult = const BackupImportResult(
      kind: 'keys',
      token: 'key-2',
      message: null,
      plan: null,
    );
    await tester.tap(find.byKey(const ValueKey('backup-keys-import')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('backup-keys-confirm')));
    await tester.pumpAndSettle();
    expect(host.backupAppliedKeys, ['key-2']);
    expect(find.text('自定义按键已恢复'), findsOneWidget);
  });

  testWidgets('backup page exports, reads and merges portable JSON', (
    tester,
  ) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    await _openBackupPage(tester, host);

    final exportPortable = find.byKey(const ValueKey('backup-portable-export'));
    await _scrollTo(tester, exportPortable);
    await tester.tap(exportPortable);
    await tester.pumpAndSettle();
    expect(host.backupExportPortableCalls, 1);
    expect(find.text('已导出跨端备份'), findsOneWidget);

    const plan = BackupPortablePlan(
      token: 'p-1',
      hasInput: true,
      hasDisplay: true,
      hasPersonal: true,
      cellCount: 2,
      phraseCount: 3,
      databaseCount: 1,
      hasLearning: true,
      skipped: 4,
    );
    host.backupReadPortableResult = const BackupImportResult(
      kind: 'portable',
      token: 'p-1',
      message: null,
      plan: plan,
    );
    await tester.tap(find.byKey(const ValueKey('backup-portable-import')));
    await tester.pumpAndSettle();
    expect(find.text('合并跨端备份'), findsOneWidget);
    expect(find.text('只更新选中的项目。本机布局、账号和剪贴板保持不变。'), findsOneWidget);
    expect(find.text('拼音词库 2 个，短语 3 条，选词库 1 个。'), findsOneWidget);
    expect(find.text('重复的联想记录取较高次数。'), findsOneWidget);
    expect(find.text('将跳过 4 项不兼容或已停用的内容。'), findsOneWidget);

    final input = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '备份输入偏好',
    );
    final personal = find.byWidgetPredicate(
      (widget) =>
          widget is RheinmetallSwitch && widget.semanticLabel == '备份个人数据',
    );
    await tester.tap(input);
    await tester.pumpAndSettle();
    await tester.tap(personal);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('backup-merge-confirm')));
    await tester.pumpAndSettle();
    expect(host.backupMerges, [('p-1', false, true, false)]);
    expect(find.text('合并完成：已合并 2 条短语'), findsOneWidget);

    const plan2 = BackupPortablePlan(
      token: 'p-2',
      hasInput: true,
      hasDisplay: true,
      hasPersonal: true,
      cellCount: 2,
      phraseCount: 3,
      databaseCount: 1,
      hasLearning: true,
      skipped: 4,
    );
    host.backupReadPortableResult = const BackupImportResult(
      kind: 'portable',
      token: 'p-2',
      message: null,
      plan: plan2,
    );
    await tester.tap(find.byKey(const ValueKey('backup-portable-import')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(host.backupDiscards, ['p-2']);
  });

  testWidgets('backup page retries after load failure', (tester) async {
    useTallPhoneViewport(tester);
    final host = _FakeSettingsHost(_overview());
    host.backupLoadError = true;
    await _openBackupPage(tester, host);
    expect(find.text('加载备份设置失败'), findsOneWidget);

    host.backupLoadError = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('手机备份（ZIP）'), findsOneWidget);
    expect(find.text('加载备份设置失败'), findsNothing);
  });
}

ClipboardGroupsData _clipboardGroupsData() => const ClipboardGroupsData(
  tabs: [
    ClipboardGroupTabData(
      key: 'TEXT',
      kind: 'category',
      label: '文字',
      detail: '所有文字记录',
      hidden: false,
      filter: 'TEXT',
    ),
    ClipboardGroupTabData(
      key: 'LINK',
      kind: 'category',
      label: '链接',
      detail: '含网址的记录',
      hidden: false,
      filter: 'LINK',
    ),
    ClipboardGroupTabData(
      key: 'IMAGE',
      kind: 'category',
      label: '图片',
      detail: '复制的图片和最近截图',
      hidden: true,
      filter: 'IMAGE',
    ),
    ClipboardGroupTabData(
      key: 'group:g1',
      kind: 'group',
      label: '工作',
      detail: '2 条',
      hidden: false,
      groupId: 'g1',
      count: 2,
    ),
  ],
  builtInNames: ['全部', '文字', '链接', '图片'],
);

ClipboardSyncData _clipboardNodeSyncData({
  required bool isHub,
  String lastHubName = '',
  List<Map<String, Object?>> followers = const [],
  List<String> kickedDevices = const [],
  bool kicked = false,
}) => ClipboardSyncData.fromMap({
  'history': {
    'enabled': true,
    'maxCount': 300,
    'keepDays': 30,
    'unpinnedTextCount': 0,
  },
  'lan': {
    'connectionState': 'ONLINE',
    'endpoint': 'http://192.168.1.8:18740',
    'syncing': false,
    'status': '已同步词库与统计',
    'lastSyncOk': true,
    'isHub': isHub,
    'lastHubName': lastHubName,
    'roleChangedAt': 1700000000000,
    'followers': followers,
    'kickedDevices': kickedDevices,
    'kicked': kicked,
    'peerCount': 2,
    'deviceId': 'android-abc123',
    'windowsEnabled': true,
    'windowsStatus': '已连接',
  },
  'advanced': {'syncEnabled': true, 'webdavConfigured': true},
});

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
  roleChangedAt: 0,
  followers: [],
  kickedDevices: [],
  kicked: false,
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

GestureSettingsData _gestureData({
  String spaceHold = 'CURSOR',
  bool sttEnabled = true,
  bool chineseKeyLabelsUpper = false,
  bool englishKeyLabelsUpper = false,
}) {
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
  return GestureSettingsData(
    keyboards: const [keyboard],
    shared: SharedGesture(
      reverseSymbolSwipe: false,
      symbolLongPressSeconds: 0.4,
      symbolLongPressLabel: '0.4',
      symbolSwipeDp: 40,
      fourteenLetterSwipeDp: 32,
      chineseKeyLabelsUpper: chineseKeyLabelsUpper,
      englishKeyLabelsUpper: englishKeyLabelsUpper,
    ),
    englishLongPress: const EnglishLongPressData(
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
    delete: const DeleteGesture(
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
      spaceHold: spaceHold,
      spaceHoldOptions: const [
        CursorSpaceHoldOption(name: 'CURSOR', label: '移动光标', hint: '按住左右拖'),
        CursorSpaceHoldOption(name: 'REPEAT', label: '连续空格', hint: '按住一直出空格'),
        CursorSpaceHoldOption(
          name: 'VOICE_TOGGLE',
          label: '语音开关',
          hint: '按住说，松手上屏',
        ),
      ],
      sttEnabled: sttEnabled,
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
    edge: const EdgeGesture(
      edgeGestureExclusion: false,
      supported: true,
      subtitle: '打开后在键盘两边不能侧滑返回',
    ),
  );
}

Future<void> _openWebDavPage(
  WidgetTester tester,
  _FakeSettingsHost host,
) async {
  await tester.pumpWidget(AndroidSettingsApp(host: host));
  await tester.pumpAndSettle();
  await tester.tap(find.text('跨端同步与快传'));
  await tester.pumpAndSettle();
  await _scrollTo(tester, find.text('备用：手动连接与其他服务'));
  await tester.tap(find.text('备用：手动连接与其他服务'));
  await tester.pumpAndSettle();
  await _scrollTo(tester, find.text('WebDAV 同步与备份'));
  await tester.tap(find.text('WebDAV 同步与备份'));
  await tester.pumpAndSettle();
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

Future<void> _openDoublePinyinPage(
  WidgetTester tester,
  _FakeSettingsHost host,
) async {
  await _openLanguagesPage(tester, host);
  await _scrollPageTo(tester, find.text('双拼方案'));
  await tester.tap(find.text('双拼方案'));
  await tester.pumpAndSettle();
}

Future<void> _openSchemaPage(
  WidgetTester tester,
  _FakeSettingsHost host,
) async {
  await _openLanguagesPage(tester, host);
  await _scrollPageTo(tester, find.text('已安装的方案'));
  await tester.tap(find.text('已安装的方案'));
  await tester.pumpAndSettle();
}

Future<void> _openModelPage(WidgetTester tester, _FakeSettingsHost host) async {
  await tester.pumpWidget(AndroidSettingsApp(host: host));
  await tester.pumpAndSettle();
  await tester.tap(find.text('关于 ZIME'));
  await tester.pumpAndSettle();
  await _scrollTo(tester, find.text('存储空间'));
  await tester.tap(find.text('存储空间'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('离线模型'));
  await tester.pumpAndSettle();
}

Future<void> _openBackupPage(
  WidgetTester tester,
  _FakeSettingsHost host,
) async {
  await tester.pumpWidget(AndroidSettingsApp(host: host));
  await tester.pumpAndSettle();
  await tester.tap(find.text('关于 ZIME'));
  await tester.pumpAndSettle();
  await _scrollTo(tester, find.text('备份与恢复'));
  await tester.tap(find.text('备份与恢复'));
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

HardwareKeyboardData _hardwareCopy(
  HardwareKeyboardData base, {
  bool? ctrlSpace,
  bool? shiftTap,
  bool? toolShortcuts,
  String? arrowKeys,
  bool? pageMinusEquals,
  bool? pageBrackets,
  bool? pageCommaPeriod,
  String? candidateMode,
  bool? bottomBar,
  bool? associationInWindow,
  bool? avoidEditor,
  bool? showScreenKeyboard,
  bool? showToolbar,
  String? fixedEdge,
  bool clearEdge = false,
  bool? dockAtEdge,
  bool? lockPosition,
  bool? toolbarExpanded,
  bool? toolbarPunctuation,
  bool? toolbarEmoji,
  bool? toolbarClipboard,
  bool? toolbarVoice,
  bool? toolbarHandwriting,
  bool? toolbarSettings,
  List<String>? toolbarSymbols,
  bool? toolbarSymbolsCollapsed,
  bool? mouseSideButtons,
  bool? gamepad,
  bool? gamePassthrough,
  List<HardwarePassthroughApp>? passthroughApps,
}) {
  return HardwareKeyboardData(
    ctrlSpace: ctrlSpace ?? base.ctrlSpace,
    shiftTap: shiftTap ?? base.shiftTap,
    toolShortcuts: toolShortcuts ?? base.toolShortcuts,
    arrowKeys: arrowKeys ?? base.arrowKeys,
    pageMinusEquals: pageMinusEquals ?? base.pageMinusEquals,
    pageBrackets: pageBrackets ?? base.pageBrackets,
    pageCommaPeriod: pageCommaPeriod ?? base.pageCommaPeriod,
    candidateMode: candidateMode ?? base.candidateMode,
    bottomBar: bottomBar ?? base.bottomBar,
    associationInWindow: associationInWindow ?? base.associationInWindow,
    avoidEditor: avoidEditor ?? base.avoidEditor,
    showScreenKeyboard: showScreenKeyboard ?? base.showScreenKeyboard,
    showToolbar: showToolbar ?? base.showToolbar,
    fixedEdge: clearEdge ? null : (fixedEdge ?? base.fixedEdge),
    dockAtEdge: dockAtEdge ?? base.dockAtEdge,
    lockPosition: lockPosition ?? base.lockPosition,
    toolbarExpanded: toolbarExpanded ?? base.toolbarExpanded,
    toolbarPunctuation: toolbarPunctuation ?? base.toolbarPunctuation,
    toolbarEmoji: toolbarEmoji ?? base.toolbarEmoji,
    toolbarClipboard: toolbarClipboard ?? base.toolbarClipboard,
    toolbarVoice: toolbarVoice ?? base.toolbarVoice,
    toolbarHandwriting: toolbarHandwriting ?? base.toolbarHandwriting,
    toolbarSettings: toolbarSettings ?? base.toolbarSettings,
    toolbarSymbols: toolbarSymbols ?? base.toolbarSymbols,
    toolbarSymbolsCollapsed:
        toolbarSymbolsCollapsed ?? base.toolbarSymbolsCollapsed,
    mouseSideButtons: mouseSideButtons ?? base.mouseSideButtons,
    gamepad: gamepad ?? base.gamepad,
    gamePassthrough: gamePassthrough ?? base.gamePassthrough,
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

StorageSpaceData _storageSpaceData() => StorageSpaceData(
  categories: const [
    StorageCategory(
      id: 'models',
      title: '离线模型',
      description: '整句、手写和语音模型，清除后可重新下载',
      sizeBytes: 300 * 1024 * 1024,
      clearable: true,
      navigable: true,
    ),
    StorageCategory(
      id: 'schemas',
      title: '输入方案与词库',
      description: '已安装的方案、词库与内置市场包',
      sizeBytes: 50 * 1024 * 1024,
      clearable: false,
      navigable: false,
    ),
    StorageCategory(
      id: 'plugins',
      title: '插件',
      description: '扩展插件与图标缓存',
      sizeBytes: 5 * 1024 * 1024,
      clearable: false,
      navigable: true,
    ),
    StorageCategory(
      id: 'logs',
      title: '运行日志',
      description: '历史运行日志与反馈录音',
      sizeBytes: 2 * 1024 * 1024,
      clearable: true,
      navigable: false,
    ),
    StorageCategory(
      id: 'cache',
      title: '缓存',
      description: '图片与临时文件缓存',
      sizeBytes: 12 * 1024 * 1024,
      clearable: true,
      navigable: false,
    ),
    StorageCategory(
      id: 'clipboard',
      title: '剪贴板',
      description: '未固定的剪贴板历史与图片',
      sizeBytes: 1024 * 1024,
      clearable: true,
      navigable: false,
    ),
  ],
  memory: const StorageMemorySnapshot(
    processes: [
      StorageProcessUse(
        processName: 'com.ziven.zime',
        title: '键盘与设置',
        pssBytes: 80 * 1024 * 1024,
        isVoice: false,
      ),
      StorageProcessUse(
        processName: 'com.ziven.zime:asr',
        title: '语音',
        pssBytes: 120 * 1024 * 1024,
        isVoice: true,
      ),
    ],
    availBytes: 2 * 1024 * 1024 * 1024,
    totalBytes: 8 * 1024 * 1024 * 1024,
    lowMemory: false,
    apkBytes: 45 * 1024 * 1024,
  ),
);

LogViewerData _logViewerData() => LogViewerData(
  directory: '/data/user/0/com.ziven.zime/files/logs/',
  files: [
    LogFileInfo(
      name: 'kime_2026-12-23.log',
      sizeBytes: 2048,
      modifiedAt: DateTime(2026, 12, 23, 10, 30, 5).millisecondsSinceEpoch,
    ),
    LogFileInfo(
      name: 'ERROR_2026-12-22.log',
      sizeBytes: 4096,
      modifiedAt: DateTime(2026, 12, 22, 9, 5, 3).millisecondsSinceEpoch,
    ),
  ],
);

LogFileContent _logFileContent() => const LogFileContent(
  name: 'kime_2026-12-23.log',
  lines: [
    '2026-12-23 10:30:00 [I] service started',
    '2026-12-23 10:31:00 [W] slow frame',
    '2026-12-23 10:32:00 [E] rime failed',
  ],
  truncated: true,
);

WebDavSettingsData _webDavSettingsData() => const WebDavSettingsData(
  url: 'https://dav.jianguoyun.com/dav/',
  user: 'me@example.com',
  password: 'app-password',
  folder: 'ZIME',
  passphrase: 'secret',
  configured: true,
  includePersonal: false,
  includeClipboardHistory: false,
);

List<WebDavBackupEntry> _webDavBackupEntries() => [
  WebDavBackupEntry(
    name: 'ZIME备份-2026-12-23-103005.zip',
    size: 1024 * 1024,
    modifiedAt: DateTime(2026, 12, 23, 10, 30, 5).millisecondsSinceEpoch,
  ),
  WebDavBackupEntry(
    name: 'ZIME-Android-2026-12-23-103005.json',
    size: 2048,
    modifiedAt: DateTime(2026, 12, 23, 10, 31, 5).millisecondsSinceEpoch,
  ),
];

WebDavPortablePlan _webDavPortablePlan() => const WebDavPortablePlan(
  token: 'plan-token',
  hasInput: true,
  hasDisplay: true,
  hasPersonal: true,
  cellCount: 2,
  phraseCount: 5,
  databaseCount: 1,
  hasLearning: true,
  skipped: 3,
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
