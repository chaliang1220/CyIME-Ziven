import 'dart:convert';
import 'package:flutter/services.dart';

import '../models/about_settings.dart';
import '../models/backup_settings.dart';
import '../models/candidate.dart';
import '../models/clipboard_groups.dart';
import '../models/clipboard_sync.dart';
import '../models/dictionary_settings.dart';
import '../models/double_pinyin_settings.dart';
import '../models/gesture_settings.dart';
import '../models/hardware_keyboard.dart';
import '../models/key_effect.dart';
import '../models/language_input_settings.dart';
import '../models/language_settings.dart';
import '../models/log_viewer.dart';
import '../models/model_local_settings.dart';
import '../models/schema_settings.dart';
import '../models/settings_overview.dart';
import '../models/speech_settings.dart';
import '../models/smart_prediction.dart';
import '../models/storage_space.dart';
import '../models/theme_settings.dart';
import '../models/typing_stats.dart';
import '../models/webdav_settings.dart';

abstract class SettingsHost {
  Future<SettingsOverview> getSettingsOverview();

  Future<String?> getInitialRoute();

  Future<void> closeSettings();

  Future<void> setSttEnabled(bool enabled);

  Future<void> setTypingStatsEnabled(bool enabled);

  Future<TypingStatsData> getTypingStats();

  Future<AboutSettingsData> getAboutSettings();

  Future<StorageSpaceData> getStorageSpace();

  Future<StorageClearResult> clearStorageCategory(
    String categoryId,
    String title,
  );

  Future<StorageMemorySnapshot?> refreshStorageMemory();

  Future<StorageReleaseVoiceResult> releaseVoiceMemory();

  Future<LogViewerData> getLogFiles();

  Future<LogFileContent> readLogFile(String name);

  Future<void> deleteLogFile(String name);

  Future<void> clearAllLogs();

  Future<void> shareLogFile(String name);

  Future<String> saveLogFile(String name);

  Future<WebDavSettingsData> getWebDavSettings();

  Future<bool> saveWebDavConfig({
    required String url,
    required String user,
    required String password,
    required String folder,
    required String passphrase,
  });

  Future<String> testWebDavConnection();

  Future<void> setWebDavBackupOptions({
    required bool includePersonal,
    required bool includeClipboardHistory,
  });

  Future<String> webdavUploadBackup({
    required bool includePersonal,
    required bool includeClipboardHistory,
  });

  Future<List<WebDavBackupEntry>> webdavListBackups();

  Future<String> webdavUploadPortable({required bool includePersonal});

  Future<WebDavPortablePlan> webdavReadPortable(String name);

  Future<String> webdavMergePortable(
    String token, {
    required bool input,
    required bool display,
    required bool personal,
  });

  Future<void> webdavDiscardPortable(String token);

  Future<String> webdavRestoreBackup(String name);

  Future<void> webdavDeleteBackup(String name);

  Future<void> checkAppUpdate();

  Future<void> setAppUpdateAutoCheck(bool enabled);

  Future<void> cancelAppUpdate();

  Future<void> installAppUpdate();

  Future<ThemeSettingsData> getThemeSettings();
  Future<ClipboardSyncData> getClipboardSyncSettings();

  Future<ClipboardGroupsData> getClipboardGroups();

  Future<String?> takeClipboardGroupEntry();

  Future<ClipboardGroupsData> setClipboardGroupCategoryHidden(
    String filter,
    bool hidden,
  );

  Future<ClipboardGroupsData> setClipboardGroupOrder(List<String> keys);

  Future<ClipboardGroupMutationResult> addClipboardGroup(
    String name,
    String? recordKey,
  );

  Future<ClipboardGroupMutationResult> renameClipboardGroup(
    String id,
    String name,
  );

  Future<ClipboardGroupsData> deleteClipboardGroup(String id);

  Future<void> enterClipboardSyncPage();

  Future<void> leaveClipboardSyncPage();

  Future<void> setClipboardHistoryEnabled(bool enabled);

  Future<int> clipboardHistoryRemoved(int maxCount, int keepDays);

  Future<void> setClipboardHistoryLimits(int maxCount, int keepDays);

  Future<void> meshCommand(String action, String id);

  Future<void> setLanHub(bool isHub);

  Future<void> syncLanNow();

  Future<void> kickLanFollower(String id);

  Future<void> unkickLanFollower(String id);

  Future<void> clearLanKicked();

  Future<void> probeLanConnection();

  Future<String?> scanPairingCode();

  Future<Map<String, Object?>> handlePairingCode(String code);

  Future<void> windowsConfirmPairing(int requestId);

  Future<void> windowsCancelPairing();

  Future<void> windowsRetryDiscovery();

  Future<void> windowsRequestNearby(String peerId);

  Future<void> windowsUse(String peerId);

  Future<void> windowsForget(String peerId);

  Future<void> windowsSetClipboardSync(bool enabled);

  Future<String?> pushLanImage();

  Future<String> pullLanImage();

  Future<void> localSendScan();

  Future<void> localSendPairPeer(LocalSendPeerData peer) async {}

  Future<void> localSendDirectMeshConnect(LocalSendPeerData peer) async {}

  Future<void> localSendCancelPairing() async {}

  Future<String> localSendSendText(LocalSendPeerData peer);

  Future<String> localSendSendFile(LocalSendPeerData peer);

  Future<void> setDeviceHostEnabled(bool enabled);

  Future<String?> deviceHostOpenOffer();

  Future<void> deviceHostCloseOffer();

  Future<void> deviceHostRemove(String deviceId);

  Future<void> setRelayEnabled(bool enabled);

  Future<void> relayConfigure(String code);

  Future<String?> relayShowCode();

  Future<void> setClipboardSyncEnabled(bool enabled);

  Future<void> selectClipboardSyncPlugin(String pluginId);

  Future<void> openPluginConfig(String pluginId);

  Future<void> openNativeTool(String route);

  Future<void> setClipboardSyncPullInterval(int seconds);

  Future<void> setClipboardSyncKeepPulling(bool keep);

  Future<List<String>?> getQrMatrix(String text);

  Future<void> setThemeDarkMode(int mode);

  Future<void> setThemeColorTheme(String themeId);

  Future<void> shareTypingStatsText();

  Future<void> shareTypingStatsCard({
    required int background,
    required int onBackground,
    required int muted,
    required int accent,
  });

  Future<void> setAppLanguage(String language);

  Future<void> setHandwritingPauseSeconds(double seconds);

  Future<void> setHandwritingToggle(String name, bool enabled);

  Future<void> setFormulaDelimiter(String delimiter);

  Future<void> setKeyboardLayoutToggle(String name, bool enabled);

  Future<void> setNumberPadTop789(bool enabled);

  Future<String> getKeyboardHeightPreset();

  Future<String> setKeyboardHeightPreset(String preset);

  Future<void> openLayoutTool(String tool);

  Future<GestureSettingsData> getGestureSettings();

  Future<GestureSettingsData> setKeySlide(
    String keyboard,
    String slide,
    bool enabled,
  );

  Future<GestureSettingsData> setGestureCornerMode(
    String keyboard,
    String mode,
  );

  Future<GestureSettingsData> setGestureToggle(String name, bool enabled);

  Future<GestureSettingsData> setGestureNumber(String name, double value);

  Future<GestureSettingsData> setGestureChoice(String name, String value);

  Future<GestureSettingsData> setEnglishLongPressGroup(
    String group,
    bool checked,
  );

  Future<HardwareKeyboardData> getHardwareKeyboardSettings();

  Future<HardwareKeyboardData> setHardwareKeyboardToggle(
    String name,
    bool enabled,
  );

  Future<HardwareKeyboardData> setHardwareKeyboardArrowKeys(String value);

  Future<HardwareKeyboardData> setHardwareKeyboardCandidateMode(String value);

  Future<HardwareKeyboardData> setHardwareKeyboardFixedEdge(String? value);

  Future<HardwareKeyboardData> setHardwareKeyboardSymbols(List<String> symbols);

  Future<HardwareKeyboardData> setHardwareKeyboardPassthrough(
    String packageName,
    bool enabled,
  );

  Future<KeyEffectData> getKeyEffectSettings();

  Future<KeyEffectData> setKeyEffectToggle(String name, bool enabled);

  Future<KeyEffectData> setKeyEffectFaceLight(String value);

  Future<KeyEffectData> setKeyEffectNumber(String name, double value);

  Future<KeyEffectData> setKeyEffectChoice(String name, String value);

  Future<KeyEffectData> setKeyEffectVibrationStrength(String target, int level);

  Future<void> previewKeyEffectHaptic(bool longPress, {bool keyUp = false});

  Future<CandidateSettingsData> getCandidateSettings();

  Future<CandidateSettingsData> setCandidateToggle(String name, bool enabled);

  Future<CandidateSettingsData> setCandidateChoice(String name, String value);

  Future<CandidateSettingsData> setCandidateCommentContent(String content);

  Future<CandidateSettingsData> setCandidateNumber(String name, double value);

  Future<CandidateSettingsData> downloadGlossDictionary();

  void setCandidateListener(ValueChanged<CandidateSettingsData>? listener);

  Future<LanguageSettingsData> getLanguageSettings();

  Future<LanguageInputSettingsData> getLanguageInputSettings(String kind);

  Future<LanguageInputSettingsData> setLanguageInputSetting(
    String kind,
    String name,
    Object value,
  );

  Future<DoublePinyinSettingsData> getDoublePinyinSettings();

  Future<DoublePinyinSettingsData> setDoublePinyinFlag(String name, bool value);

  Future<DoublePinyinSchemeData> copyDoublePinyinScheme(String id);

  Future<DoublePinyinSettingsData> setDoublePinyinEnabled(
    String id,
    bool enabled,
  );

  Future<DoublePinyinSettingsData> saveDoublePinyinScheme(
    DoublePinyinSchemeData scheme,
  );

  Future<DoublePinyinSettingsData> deleteDoublePinyinScheme(String id);

  Future<SchemaSettingsData> getSchemaSettings();

  Future<SchemaSettingsData> setSchemaImportWarningDismissed(bool dismissed);

  Future<SchemaSettingsData> importSchemaFiles();

  Future<SchemaSettingsData> toggleSchema(String id);

  Future<SchemaSettingsData> selectSchema(String id);

  Future<SchemaSettingsData> setSchemaLanguage(
    String schemaId,
    String? languageId,
  );

  Future<SchemaSettingsData> reorderSchemas(List<String> ids);

  Future<SchemaSettingsData> deploySchema();

  Future<SchemaSettingsData> clearSchemaDeployReport();

  Future<SchemaSettingsData> clearSchemaImportReport();

  Future<SchemaSettingsData> installSchemaPackage(String packageId);

  Future<SchemaSettingsData> deleteSchemaPackage(String packageId);

  Future<SchemaSettingsData> uninstallSchemaPackage(String packageId);

  Future<SchemaSettingsData> dismissSchemaPunctuationHint(String packageId);

  Future<SchemaSettingsData> confirmSchemaConflict(bool keepUserConfig);

  Future<SchemaSettingsData> cancelSchemaConflict();

  Future<ModelLocalSettingsData> getModelLocalSettings();

  Future<ModelLocalSettingsData> refreshModelLocalSettings();

  Future<ModelLocalSettingsData> setModelAutoUpdate(bool enabled);

  Future<ModelLocalSettingsData> setModelDownloadRegion(String region);

  Future<ModelLocalSettingsData> deleteLocalModel(String modelId);

  Future<ModelLocalSettingsData> deleteModelUnknownFiles(String modelId);

  Future<ModelLocalSettingsData> importModelFiles();

  Future<ModelLocalSettingsData> importModelFolder();

  Future<BackupSettingsData> getBackupSettings();

  Future<BackupSettingsData> setBackupIncludePersonal(bool enabled);

  Future<BackupSettingsData> setBackupIncludeClipboardHistory(bool enabled);

  Future<String?> exportBackupZip();

  Future<BackupImportResult> importBackupFile();

  Future<String> applyBackupZip(String token);

  Future<String?> exportBackupKeys();

  Future<BackupImportResult> readBackupKeys();

  Future<String> applyBackupKeys(String token);

  Future<void> discardBackupPlan(String token);

  Future<String?> exportBackupPortable();

  Future<BackupImportResult> readBackupPortable();

  Future<String> mergeBackupPortable(
    String token, {
    required bool input,
    required bool display,
    required bool personal,
  });

  Future<LanguageSettingsResult> setLanguageEnabled(
    String languageId,
    bool enabled,
  );

  Future<LanguageSettingsResult> selectLanguageLayout(
    String languageId,
    String layoutId,
  );

  Future<LanguageSettingsResult> selectLanguageProfile(
    String languageId,
    String schemaId,
  );

  Future<LanguageSettingsResult> reorderLanguages(List<String> ids);

  Future<LanguageSettingsResult> assignSchemaLanguage(
    String schemaId,
    String? languageId,
  );

  Future<LanguageSettingsResult> setLanguageSwitchMode(bool cycle);

  Future<LanguageSettingsResult> setLanguageSwitchPair(
    String? firstId,
    String partnerId,
  );

  Future<LanguageSettingsResult> downloadJapanesePack();

  Future<LanguageSettingsResult> downloadWordList(String languageId);

  Future<SpeechSettingsData> getSpeechToTextSettings();

  Future<SpeechSettingsData> setSpeechToggle(String name, bool enabled);

  Future<SpeechSettingsData> setSpeechOtherAudio(String modeId);

  Future<Map<String,dynamic>> voiceMemory(Map<String,dynamic> command);
  Future<SpeechSettingsData> setSpeechCorrectionsText(String text);

  Future<SpeechSettingsData> selectSpeechModelChoice(
    String languageId,
    String? choiceId,
  );

  Future<SpeechSettingsData> selectSpeechQwenChoice(
    String scenarioId,
    String? value,
  );

  Future<void> downloadSpeechModel(String modelId);

  Future<void> openTranscribe();

  Future<SpeechSettingsData> setSpeechVoiceAiConfig({
    required bool enabled,
    required String baseUrl,
    required String apiKey,
    required String model,
    required String modeId,
  });

  Future<SpeechSettingsData> setSpeechVoiceAiTimeout(int timeoutMs);

  Future<String> testSpeechVoiceAi();

  Future<SpeechSettingsData> setSpeechOnlineConfig({
    required String baseUrl,
    required String apiKey,
    required String model,
    required String appId,
    required String bodyTemplate,
    required String textPath,
  });

  Future<String> testSpeechOnlineApi();

  Future<SpeechSettingsData> selectSpeechOnlineRoute(String routeId);

  Future<SpeechSettingsData> setSpeechPreferOnline(bool enabled);

  Future<DictionaryPhrasesData> getDictionaryPhrases();

  Future<DictionaryPhrasesData> addPhrase({
    required String word,
    required String code,
    int? weight,
    int? place,
  });

  Future<DictionaryPhrasesData> updatePhrase({
    required int index,
    required String word,
    required String code,
    int? weight,
    int? place,
  });

  Future<DictionaryPhrasesData> deletePhrase(int index);

  Future<DictionaryPhrasesData> unpinPins(List<DictionaryPin> pins);

  Future<DictionaryPhrasesData> importPhrases();

  Future<DictionaryPhrasesData> exportPhrases();

  Future<CellDictionaryData> getCellDictionaries();

  Future<CellDictionaryData> cellDictionaryDownload(String id);

  Future<CellDictionaryData> cellDictionaryImport();

  Future<CellDictionaryData> cellDictionarySelect(String id, bool selected);

  Future<CellDictionaryData> cellDictionarySelectEnglish(bool enabled);

  Future<CellDictionaryData> cellDictionaryApply();

  Future<CellDictionaryData> cellDictionaryRemove(String id);

  Future<CellDictionaryData> cellDictionaryCheckUpdates();

  Future<CellDictionaryData> cellDictionarySetAutoUpdate(bool enabled);

  Future<CellDictionaryData> cellDictionaryExport({
    required String? source,
    required String name,
    required String format,
  });

  Future<List<DeletedCandidate>> getDeletedCandidates();

  Future<bool> restoreDeletedCandidate(String word);

  Future<LookupResponse> lookupWord(String word, {String? reading});

  Future<bool> lookupDelete(String word);

  Future<bool> lookupRestore(String word);

  Future<bool> lookupLearn(String word, List<LookupKeyboard> keyboards);

  Future<bool> lookupAddPhrase(String word, String reading);

  Future<bool> lookupSetPinned(
    LookupKeyboard keyboard,
    String text,
    bool pinned,
  );

  Future<SmartPredictionData> getSmartPredictionSettings();

  Future<SmartPredictionData> setSmartPredictionEnabled(bool enabled);

  Future<SmartPredictionData> setSmartPredictionToggle(
    String name,
    bool enabled,
  );

  Future<SmartPredictionData> setAssociationSingleMode(bool single);

  Future<SmartPredictionData> setLearnedMarkStyle(String style);

  Future<bool> pickLearningImportFile();

  Future<SmartPredictionData> importLearningData(bool merge);

  Future<SmartPredictionData> exportLearningData();

  void setSmartPredictionListener(ValueChanged<SmartPredictionData>? listener);

  Future<void> allowMeteredModelDownload();

  Future<void> startAppUpdate();

  Future<void> openUpdatePage();

  Future<void> skipAppUpdate();

  Future<void> dismissReleaseNotesPrompt();

  Future<ReleaseNotesData> getReleaseNotes();

  Future<void> setReleaseNotesPromptEnabled(bool enabled);

  Future<void> markReleaseNotesSeen();

  Future<void> openReleasePage();

  Future<void> openExternalUrl(String url);

  Future<void> openSystemAction(String action);

  void setOverviewListener(ValueChanged<SettingsOverview>? listener);
}

class MethodChannelSettingsHost implements SettingsHost {
  MethodChannelSettingsHost({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('com.ziven.zime/settings') {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  final MethodChannel _channel;
  ValueChanged<SettingsOverview>? _listener;
  ValueChanged<SmartPredictionData>? _smartListener;
  ValueChanged<CandidateSettingsData>? _candidateListener;

  Future<Object?> _handleMethodCall(MethodCall call) async {
    if (call.method == 'overviewChanged') {
      final listener = _listener;
      if (listener != null) {
        listener(SettingsOverview.fromMap(call.arguments));
      }
    } else if (call.method == 'smartPredictionChanged') {
      final listener = _smartListener;
      if (listener != null) {
        listener(SmartPredictionData.fromMap(call.arguments));
      }
    } else if (call.method == 'candidateSettingsChanged') {
      final listener = _candidateListener;
      if (listener != null) {
        listener(CandidateSettingsData.fromMap(call.arguments));
      }
    }
    return null;
  }

  @override
  void setSmartPredictionListener(ValueChanged<SmartPredictionData>? listener) {
    _smartListener = listener;
  }

  @override
  void setOverviewListener(ValueChanged<SettingsOverview>? listener) {
    _listener = listener;
  }

  @override
  void setCandidateListener(ValueChanged<CandidateSettingsData>? listener) {
    _candidateListener = listener;
  }

  @override
  Future<SettingsOverview> getSettingsOverview() async {
    final raw = await _channel.invokeMethod<Object?>('getSettingsOverview');
    return SettingsOverview.fromMap(raw);
  }

  @override
  Future<String?> getInitialRoute() {
    return _channel.invokeMethod<String?>('getInitialRoute');
  }

  @override
  Future<void> closeSettings() {
    return _channel.invokeMethod<void>('closeSettings');
  }

  @override
  Future<void> setSttEnabled(bool enabled) {
    return _channel.invokeMethod<void>('setSttEnabled', {'enabled': enabled});
  }

  @override
  Future<void> setTypingStatsEnabled(bool enabled) {
    return _channel.invokeMethod<void>('setTypingStatsEnabled', {
      'enabled': enabled,
    });
  }

  @override
  Future<TypingStatsData> getTypingStats() async {
    final raw = await _channel.invokeMethod<Object?>('getTypingStats');
    return TypingStatsData.fromMap(raw);
  }

  @override
  Future<AboutSettingsData> getAboutSettings() async {
    final raw = await _channel.invokeMethod<Object?>('getAboutSettings');
    return AboutSettingsData.fromMap(raw);
  }

  @override
  Future<StorageSpaceData> getStorageSpace() async {
    final raw = await _channel.invokeMethod<Object?>('getStorageSpace');
    return StorageSpaceData.fromMap(raw);
  }

  @override
  Future<StorageClearResult> clearStorageCategory(
    String categoryId,
    String title,
  ) async {
    final raw = await _channel.invokeMethod<Object?>('storageClear', {
      'categoryId': categoryId,
      'title': title,
    });
    return StorageClearResult.fromMap(raw);
  }

  @override
  Future<StorageMemorySnapshot?> refreshStorageMemory() async {
    final raw = await _channel.invokeMethod<Object?>('refreshStorageMemory');
    return StorageMemorySnapshot.fromMap(raw);
  }

  @override
  Future<StorageReleaseVoiceResult> releaseVoiceMemory() async {
    final raw = await _channel.invokeMethod<Object?>('releaseVoiceMemory');
    return StorageReleaseVoiceResult.fromMap(raw);
  }

  @override
  Future<LogViewerData> getLogFiles() async {
    final raw = await _channel.invokeMethod<Object?>('getLogFiles');
    return LogViewerData.fromMap(raw);
  }

  @override
  Future<LogFileContent> readLogFile(String name) async {
    final raw = await _channel.invokeMethod<Object?>('readLogFile', {
      'name': name,
    });
    return LogFileContent.fromMap(raw);
  }

  @override
  Future<void> deleteLogFile(String name) {
    return _channel.invokeMethod<void>('deleteLogFile', {'name': name});
  }

  @override
  Future<void> clearAllLogs() {
    return _channel.invokeMethod<void>('clearAllLogs');
  }

  @override
  Future<void> shareLogFile(String name) {
    return _channel.invokeMethod<void>('shareLogFile', {'name': name});
  }

  @override
  Future<String> saveLogFile(String name) async {
    final path = await _channel.invokeMethod<String>('saveLogFile', {
      'name': name,
    });
    return path ?? '';
  }

  @override
  Future<WebDavSettingsData> getWebDavSettings() async {
    final raw = await _channel.invokeMethod<Object?>('getWebDavSettings');
    return WebDavSettingsData.fromMap(raw);
  }

  @override
  Future<bool> saveWebDavConfig({
    required String url,
    required String user,
    required String password,
    required String folder,
    required String passphrase,
  }) async {
    final raw = await _channel.invokeMethod<Object?>('saveWebDavConfig', {
      'url': url,
      'user': user,
      'password': password,
      'folder': folder,
      'passphrase': passphrase,
    });
    if (raw is Map) {
      return raw['configured'] == true;
    }
    return raw == true;
  }

  @override
  Future<String> testWebDavConnection() async {
    final message = await _channel.invokeMethod<String>('testWebDavConnection');
    return message ?? '';
  }

  @override
  Future<void> setWebDavBackupOptions({
    required bool includePersonal,
    required bool includeClipboardHistory,
  }) {
    return _channel.invokeMethod<void>('setWebDavBackupOptions', {
      'includePersonal': includePersonal,
      'includeClipboardHistory': includeClipboardHistory,
    });
  }

  @override
  Future<String> webdavUploadBackup({
    required bool includePersonal,
    required bool includeClipboardHistory,
  }) async {
    final name = await _channel.invokeMethod<String>('webdavUploadBackup', {
      'includePersonal': includePersonal,
      'includeClipboardHistory': includeClipboardHistory,
    });
    return name ?? '';
  }

  @override
  Future<List<WebDavBackupEntry>> webdavListBackups() async {
    final raw = await _channel.invokeMethod<Object?>('webdavListBackups');
    return WebDavBackupEntry.listFrom(raw);
  }

  @override
  Future<String> webdavUploadPortable({required bool includePersonal}) async {
    final message = await _channel.invokeMethod<String>(
      'webdavUploadPortable',
      {'includePersonal': includePersonal},
    );
    return message ?? '';
  }

  @override
  Future<WebDavPortablePlan> webdavReadPortable(String name) async {
    final raw = await _channel.invokeMethod<Object?>('webdavReadPortable', {
      'name': name,
    });
    return WebDavPortablePlan.fromMap(raw);
  }

  @override
  Future<String> webdavMergePortable(
    String token, {
    required bool input,
    required bool display,
    required bool personal,
  }) async {
    final message = await _channel.invokeMethod<String>('webdavMergePortable', {
      'token': token,
      'input': input,
      'display': display,
      'personal': personal,
    });
    return message ?? '';
  }

  @override
  Future<void> webdavDiscardPortable(String token) {
    return _channel.invokeMethod<void>('webdavDiscardPortable', {
      'token': token,
    });
  }

  @override
  Future<String> webdavRestoreBackup(String name) async {
    final message = await _channel.invokeMethod<String>('webdavRestoreBackup', {
      'name': name,
    });
    return message ?? '';
  }

  @override
  Future<void> webdavDeleteBackup(String name) {
    return _channel.invokeMethod<void>('webdavDeleteBackup', {'name': name});
  }

  @override
  Future<void> checkAppUpdate() {
    return _channel.invokeMethod<void>('checkAppUpdate');
  }

  @override
  Future<void> setAppUpdateAutoCheck(bool enabled) {
    return _channel.invokeMethod<void>('setAppUpdateAutoCheck', {
      'enabled': enabled,
    });
  }

  @override
  Future<void> cancelAppUpdate() {
    return _channel.invokeMethod<void>('cancelAppUpdate');
  }

  @override
  Future<void> installAppUpdate() {
    return _channel.invokeMethod<void>('installAppUpdate');
  }

  @override
  Future<ThemeSettingsData> getThemeSettings() async {
    final raw = await _channel.invokeMethod<Object?>('getThemeSettings');
    return ThemeSettingsData.fromMap(raw);
  }

  @override
  Future<void> setThemeDarkMode(int mode) {
    return _channel.invokeMethod<void>('setThemeDarkMode', {'mode': mode});
  }

  @override
  Future<ClipboardSyncData> getClipboardSyncSettings() async {
    final raw = await _channel.invokeMethod<Object?>(
      'getClipboardSyncSettings',
    );
    return ClipboardSyncData.fromMap(raw);
  }

  @override
  Future<ClipboardGroupsData> getClipboardGroups() async {
    final raw = await _channel.invokeMethod<Object?>('getClipboardGroups');
    return ClipboardGroupsData.fromMap(raw);
  }

  @override
  Future<String?> takeClipboardGroupEntry() {
    return _channel.invokeMethod<String?>('takeClipboardGroupEntry');
  }

  @override
  Future<ClipboardGroupsData> setClipboardGroupCategoryHidden(
    String filter,
    bool hidden,
  ) async {
    final raw = await _channel.invokeMethod<Object?>(
      'setClipboardGroupCategoryHidden',
      {'filter': filter, 'hidden': hidden},
    );
    return ClipboardGroupsData.fromMap(raw);
  }

  @override
  Future<ClipboardGroupsData> setClipboardGroupOrder(List<String> keys) async {
    final raw = await _channel.invokeMethod<Object?>('setClipboardGroupOrder', {
      'keys': keys,
    });
    return ClipboardGroupsData.fromMap(raw);
  }

  @override
  Future<ClipboardGroupMutationResult> addClipboardGroup(
    String name,
    String? recordKey,
  ) async {
    final raw = await _channel.invokeMethod<Object?>('addClipboardGroup', {
      'name': name,
      'recordKey': recordKey,
    });
    return ClipboardGroupMutationResult.fromMap(raw);
  }

  @override
  Future<ClipboardGroupMutationResult> renameClipboardGroup(
    String id,
    String name,
  ) async {
    final raw = await _channel.invokeMethod<Object?>('renameClipboardGroup', {
      'id': id,
      'name': name,
    });
    return ClipboardGroupMutationResult.fromMap(raw);
  }

  @override
  Future<ClipboardGroupsData> deleteClipboardGroup(String id) async {
    final raw = await _channel.invokeMethod<Object?>('deleteClipboardGroup', {
      'id': id,
    });
    return ClipboardGroupsData.fromMap(raw);
  }

  @override
  Future<void> enterClipboardSyncPage() {
    return _channel.invokeMethod<void>('enterClipboardSyncPage');
  }

  @override
  Future<void> leaveClipboardSyncPage() {
    return _channel.invokeMethod<void>('leaveClipboardSyncPage');
  }

  @override
  Future<void> setClipboardHistoryEnabled(bool enabled) {
    return _channel.invokeMethod<void>('setClipboardHistoryEnabled', {
      'enabled': enabled,
    });
  }

  @override
  Future<int> clipboardHistoryRemoved(int maxCount, int keepDays) async {
    final raw = await _channel.invokeMethod<Object?>(
      'clipboardHistoryRemoved',
      {'maxCount': maxCount, 'keepDays': keepDays},
    );
    return raw is num ? raw.toInt() : 0;
  }

  @override
  Future<void> setClipboardHistoryLimits(int maxCount, int keepDays) {
    return _channel.invokeMethod<void>('setClipboardHistoryLimits', {
      'maxCount': maxCount,
      'keepDays': keepDays,
    });
  }

  @override
  Future<void> meshCommand(String action, String id) =>
      _channel.invokeMethod<void>('meshCommand', {'action': action, 'id': id});

  @override
  Future<void> setLanHub(bool isHub) {
    return _channel.invokeMethod<void>('setLanHub', {'isHub': isHub});
  }

  @override
  Future<void> syncLanNow() => _channel.invokeMethod<void>('syncLanNow');

  @override
  Future<void> kickLanFollower(String id) => _channel.invokeMethod<void>(
    'kickLanFollower',
    {'id': id},
  );

  @override
  Future<void> unkickLanFollower(String id) => _channel.invokeMethod<void>(
    'unkickLanFollower',
    {'id': id},
  );

  @override
  Future<void> clearLanKicked() => _channel.invokeMethod<void>('clearLanKicked');

  @override
  Future<void> probeLanConnection() =>
      _channel.invokeMethod<void>('probeLanConnection');

  @override
  Future<String?> scanPairingCode() {
    return _channel.invokeMethod<String?>('scanPairingCode');
  }

  @override
  Future<Map<String, Object?>> handlePairingCode(String code) async {
    final raw = await _channel.invokeMethod<Object?>('handlePairingCode', {
      'code': code,
    });
    if (raw is Map) return Map<String, Object?>.from(raw);
    return const {};
  }

  @override
  Future<void> windowsConfirmPairing(int requestId) {
    return _channel.invokeMethod<void>('windowsConfirmPairing', {
      'requestId': requestId,
    });
  }

  @override
  Future<void> windowsCancelPairing() =>
      _channel.invokeMethod<void>('windowsCancelPairing');

  @override
  Future<void> windowsRetryDiscovery() =>
      _channel.invokeMethod<void>('windowsRetryDiscovery');

  @override
  Future<void> windowsRequestNearby(String peerId) {
    return _channel.invokeMethod<void>('windowsRequestNearby', {
      'peerId': peerId,
    });
  }

  @override
  Future<void> windowsUse(String peerId) {
    return _channel.invokeMethod<void>('windowsUse', {'peerId': peerId});
  }

  @override
  Future<void> windowsForget(String peerId) {
    return _channel.invokeMethod<void>('windowsForget', {'peerId': peerId});
  }

  @override
  Future<void> windowsSetClipboardSync(bool enabled) {
    return _channel.invokeMethod<void>('windowsSetClipboardSync', {
      'enabled': enabled,
    });
  }

  @override
  Future<String?> pushLanImage() {
    return _channel.invokeMethod<String?>('pushLanImage');
  }

  @override
  Future<String> pullLanImage() async {
    final raw = await _channel.invokeMethod<Object?>('pullLanImage');
    return raw is String ? raw : '';
  }

  @override
  Future<void> localSendScan() => _channel.invokeMethod<void>('localSendScan');

  @override
  Future<void> localSendPairPeer(LocalSendPeerData peer) =>
      _channel.invokeMethod<void>('localSendPairPeer', _localSendPeerArg(peer));

  @override
  Future<void> localSendDirectMeshConnect(LocalSendPeerData peer) =>
      _channel.invokeMethod<void>('localSendDirectMeshConnect', {
        ..._localSendPeerArg(peer),
        'zimeSyncPort': peer.zimeSyncPort,
      });

  @override
  Future<void> localSendCancelPairing() =>
      _channel.invokeMethod<void>('localSendCancelPairing');

  @override
  Future<String> localSendSendText(LocalSendPeerData peer) async {
    final raw = await _channel.invokeMethod<Object?>(
      'localSendSendText',
      _localSendPeerArg(peer),
    );
    return raw is String ? raw : '';
  }

  @override
  Future<String> localSendSendFile(LocalSendPeerData peer) async {
    final raw = await _channel.invokeMethod<Object?>(
      'localSendSendFile',
      _localSendPeerArg(peer),
    );
    return raw is String ? raw : '';
  }

  Map<String, Object?> _localSendPeerArg(LocalSendPeerData peer) => {
    'fingerprint': peer.fingerprint,
    'alias': peer.alias,
    'ip': peer.ip,
    'port': peer.port,
    'protocolName': peer.protocolName,
    'deviceModel': peer.deviceModel,
    'deviceType': peer.deviceType,
  };

  @override
  Future<void> setDeviceHostEnabled(bool enabled) {
    return _channel.invokeMethod<void>('setDeviceHostEnabled', {
      'enabled': enabled,
    });
  }

  @override
  Future<String?> deviceHostOpenOffer() {
    return _channel.invokeMethod<String?>('deviceHostOpenOffer');
  }

  @override
  Future<void> deviceHostCloseOffer() =>
      _channel.invokeMethod<void>('deviceHostCloseOffer');

  @override
  Future<void> deviceHostRemove(String deviceId) {
    return _channel.invokeMethod<void>('deviceHostRemove', {
      'deviceId': deviceId,
    });
  }

  @override
  Future<void> setRelayEnabled(bool enabled) {
    return _channel.invokeMethod<void>('setRelayEnabled', {'enabled': enabled});
  }

  @override
  Future<void> relayConfigure(String code) {
    return _channel.invokeMethod<void>('relayConfigure', {'code': code});
  }

  @override
  Future<String?> relayShowCode() {
    return _channel.invokeMethod<String?>('relayShowCode');
  }

  @override
  Future<void> setClipboardSyncEnabled(bool enabled) {
    return _channel.invokeMethod<void>('setClipboardSyncEnabled', {
      'enabled': enabled,
    });
  }

  @override
  Future<void> selectClipboardSyncPlugin(String pluginId) {
    return _channel.invokeMethod<void>('selectClipboardSyncPlugin', {
      'pluginId': pluginId,
    });
  }

  @override
  Future<void> openPluginConfig(String pluginId) {
    return _channel.invokeMethod<void>('openPluginConfig', {
      'pluginId': pluginId,
    });
  }

  @override
  Future<void> openNativeTool(String route) {
    return _channel.invokeMethod<void>('openNativeTool', {'route': route});
  }

  @override
  Future<void> setClipboardSyncPullInterval(int seconds) {
    return _channel.invokeMethod<void>('setClipboardSyncPullInterval', {
      'seconds': seconds,
    });
  }

  @override
  Future<void> setClipboardSyncKeepPulling(bool keep) {
    return _channel.invokeMethod<void>('setClipboardSyncKeepPulling', {
      'keep': keep,
    });
  }

  @override
  Future<List<String>?> getQrMatrix(String text) async {
    final raw = await _channel.invokeMethod<Object?>('getQrMatrix', {
      'text': text,
    });
    if (raw is! List) return null;
    return raw.whereType<String>().toList();
  }

  @override
  Future<void> setThemeColorTheme(String themeId) {
    return _channel.invokeMethod<void>('setThemeColorTheme', {
      'themeId': themeId,
    });
  }

  @override
  Future<void> shareTypingStatsText() {
    return _channel.invokeMethod<void>('shareTypingStatsText');
  }

  @override
  Future<void> shareTypingStatsCard({
    required int background,
    required int onBackground,
    required int muted,
    required int accent,
  }) {
    return _channel.invokeMethod<void>('shareTypingStatsCard', {
      'background': background,
      'onBackground': onBackground,
      'muted': muted,
      'accent': accent,
    });
  }

  @override
  Future<void> setAppLanguage(String language) {
    return _channel.invokeMethod<void>('setAppLanguage', {
      'language': language,
    });
  }

  @override
  Future<void> setHandwritingPauseSeconds(double seconds) {
    return _channel.invokeMethod<void>('setHandwritingPauseSeconds', {
      'seconds': seconds,
    });
  }

  @override
  Future<void> setHandwritingToggle(String name, bool enabled) {
    return _channel.invokeMethod<void>('setHandwritingToggle', {
      'name': name,
      'enabled': enabled,
    });
  }

  @override
  Future<void> setFormulaDelimiter(String delimiter) {
    return _channel.invokeMethod<void>('setFormulaDelimiter', {
      'delimiter': delimiter,
    });
  }

  @override
  Future<void> setKeyboardLayoutToggle(String name, bool enabled) {
    return _channel.invokeMethod<void>('setKeyboardLayoutToggle', {
      'name': name,
      'enabled': enabled,
    });
  }

  @override
  Future<void> setNumberPadTop789(bool enabled) {
    return _channel.invokeMethod<void>('setNumberPadTop789', {
      'enabled': enabled,
    });
  }

  @override
  Future<void> openLayoutTool(String tool) {
    return _channel.invokeMethod<void>('openLayoutTool', {'tool': tool});
  }

  @override
  Future<String> getKeyboardHeightPreset() async {
    final raw = await _channel.invokeMethod<Object?>('getKeyboardHeightPreset');
    if (raw is Map && raw['preset'] is String) return raw['preset'] as String;
    return 'standard';
  }

  @override
  Future<String> setKeyboardHeightPreset(String preset) async {
    final raw = await _channel.invokeMethod<Object?>(
      'setKeyboardHeightPreset',
      {'preset': preset},
    );
    if (raw is Map && raw['preset'] is String) return raw['preset'] as String;
    return preset;
  }

  Future<GestureSettingsData> _gestureCall(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return GestureSettingsData.fromMap(raw);
  }

  @override
  Future<GestureSettingsData> getGestureSettings() =>
      _gestureCall('getGestureSettings');

  @override
  Future<GestureSettingsData> setKeySlide(
    String keyboard,
    String slide,
    bool enabled,
  ) => _gestureCall('setKeySlide', {
    'keyboard': keyboard,
    'slide': slide,
    'enabled': enabled,
  });

  @override
  Future<GestureSettingsData> setGestureCornerMode(
    String keyboard,
    String mode,
  ) => _gestureCall('setGestureCornerMode', {
    'keyboard': keyboard,
    'mode': mode,
  });

  @override
  Future<GestureSettingsData> setGestureToggle(String name, bool enabled) =>
      _gestureCall('setGestureToggle', {'name': name, 'enabled': enabled});

  @override
  Future<GestureSettingsData> setGestureNumber(String name, double value) =>
      _gestureCall('setGestureNumber', {'name': name, 'value': value});

  @override
  Future<GestureSettingsData> setGestureChoice(String name, String value) =>
      _gestureCall('setGestureChoice', {'name': name, 'value': value});

  @override
  Future<GestureSettingsData> setEnglishLongPressGroup(
    String group,
    bool checked,
  ) => _gestureCall('setEnglishLongPressGroup', {
    'group': group,
    'checked': checked,
  });

  Future<HardwareKeyboardData> _hardwareCall(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return HardwareKeyboardData.fromMap(raw);
  }

  @override
  Future<HardwareKeyboardData> getHardwareKeyboardSettings() =>
      _hardwareCall('getHardwareKeyboardSettings');

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardToggle(
    String name,
    bool enabled,
  ) => _hardwareCall('setHardwareKeyboardToggle', {
    'name': name,
    'enabled': enabled,
  });

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardArrowKeys(String value) =>
      _hardwareCall('setHardwareKeyboardArrowKeys', {'value': value});

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardCandidateMode(String value) =>
      _hardwareCall('setHardwareKeyboardCandidateMode', {'value': value});

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardFixedEdge(String? value) =>
      _hardwareCall('setHardwareKeyboardFixedEdge', {'value': value});

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardSymbols(
    List<String> symbols,
  ) => _hardwareCall('setHardwareKeyboardSymbols', {'symbols': symbols});

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardPassthrough(
    String packageName,
    bool enabled,
  ) => _hardwareCall('setHardwareKeyboardPassthrough', {
    'packageName': packageName,
    'enabled': enabled,
  });

  Future<KeyEffectData> _keyEffectCall(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return KeyEffectData.fromMap(raw);
  }

  @override
  Future<KeyEffectData> getKeyEffectSettings() =>
      _keyEffectCall('getKeyEffectSettings');

  @override
  Future<KeyEffectData> setKeyEffectToggle(String name, bool enabled) =>
      _keyEffectCall('setKeyEffectToggle', {'name': name, 'enabled': enabled});

  @override
  Future<KeyEffectData> setKeyEffectFaceLight(String value) =>
      _keyEffectCall('setKeyEffectFaceLight', {'value': value});

  @override
  Future<KeyEffectData> setKeyEffectNumber(String name, double value) =>
      _keyEffectCall('setKeyEffectNumber', {'name': name, 'value': value});

  @override
  Future<KeyEffectData> setKeyEffectChoice(String name, String value) =>
      _keyEffectCall('setKeyEffectChoice', {'name': name, 'value': value});

  @override
  Future<KeyEffectData> setKeyEffectVibrationStrength(
    String target,
    int level,
  ) => _keyEffectCall('setKeyEffectVibrationStrength', {
    'target': target,
    'level': level,
  });

  @override
  Future<void> previewKeyEffectHaptic(bool longPress, {bool keyUp = false}) {
    return _channel.invokeMethod<void>('previewKeyEffectHaptic', {
      'longPress': longPress,
      'keyUp': keyUp,
    });
  }

  Future<CandidateSettingsData> _candidateCall(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return CandidateSettingsData.fromMap(raw);
  }

  @override
  Future<CandidateSettingsData> getCandidateSettings() =>
      _candidateCall('getCandidateSettings');

  @override
  Future<CandidateSettingsData> setCandidateToggle(String name, bool enabled) =>
      _candidateCall('setCandidateToggle', {'name': name, 'enabled': enabled});

  @override
  Future<CandidateSettingsData> setCandidateChoice(String name, String value) =>
      _candidateCall('setCandidateChoice', {'name': name, 'value': value});

  @override
  Future<CandidateSettingsData> setCandidateCommentContent(String content) =>
      _candidateCall('setCandidateCommentContent', {'content': content});

  @override
  Future<CandidateSettingsData> setCandidateNumber(String name, double value) =>
      _candidateCall('setCandidateNumber', {'name': name, 'value': value});

  @override
  Future<CandidateSettingsData> downloadGlossDictionary() =>
      _candidateCall('downloadGlossDictionary');

  Future<LanguageSettingsResult> _languageMutation(
    String method,
    Map<String, Object?> args,
  ) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return LanguageSettingsResult.fromMap(raw);
  }

  @override
  Future<LanguageSettingsData> getLanguageSettings() async {
    final raw = await _channel.invokeMethod<Object?>('getLanguageSettings');
    return LanguageSettingsData.fromMap(raw);
  }

  @override
  Future<LanguageInputSettingsData> getLanguageInputSettings(
    String kind,
  ) async {
    final raw = await _channel.invokeMethod<Object?>(
      'getLanguageInputSettings',
      {'kind': kind},
    );
    return LanguageInputSettingsData.fromMap(raw);
  }

  @override
  Future<LanguageInputSettingsData> setLanguageInputSetting(
    String kind,
    String name,
    Object value,
  ) async {
    final raw = await _channel.invokeMethod<Object?>(
      'setLanguageInputSetting',
      {'kind': kind, 'name': name, 'value': value},
    );
    return LanguageInputSettingsData.fromMap(raw);
  }

  @override
  Future<DoublePinyinSettingsData> getDoublePinyinSettings() async {
    final raw = await _channel.invokeMethod<Object?>('getDoublePinyinSettings');
    return DoublePinyinSettingsData.fromMap(raw);
  }

  @override
  Future<DoublePinyinSettingsData> setDoublePinyinFlag(
    String name,
    bool value,
  ) async {
    final raw = await _channel.invokeMethod<Object?>('setDoublePinyinFlag', {
      'name': name,
      'value': value,
    });
    return DoublePinyinSettingsData.fromMap(raw);
  }

  @override
  Future<DoublePinyinSchemeData> copyDoublePinyinScheme(String id) async {
    final raw = await _channel.invokeMethod<Object?>('copyDoublePinyinScheme', {
      'id': id,
    });
    return DoublePinyinSchemeData.fromMap(raw) ??
        (throw StateError('Invalid copied double pinyin scheme'));
  }

  @override
  Future<DoublePinyinSettingsData> setDoublePinyinEnabled(
    String id,
    bool enabled,
  ) async {
    final raw = await _channel.invokeMethod<Object?>('setDoublePinyinEnabled', {
      'id': id,
      'enabled': enabled,
    });
    return DoublePinyinSettingsData.fromMap(raw);
  }

  @override
  Future<DoublePinyinSettingsData> saveDoublePinyinScheme(
    DoublePinyinSchemeData scheme,
  ) async {
    final raw = await _channel.invokeMethod<Object?>('saveDoublePinyinScheme', {
      'scheme': scheme.toMap(),
    });
    return DoublePinyinSettingsData.fromMap(raw);
  }

  @override
  Future<DoublePinyinSettingsData> deleteDoublePinyinScheme(String id) async {
    final raw = await _channel.invokeMethod<Object?>(
      'deleteDoublePinyinScheme',
      {'id': id},
    );
    return DoublePinyinSettingsData.fromMap(raw);
  }

  Future<SchemaSettingsData> _schemaCall(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, arguments);
    return SchemaSettingsData.fromMap(raw);
  }

  @override
  Future<SchemaSettingsData> getSchemaSettings() =>
      _schemaCall('getSchemaSettings');

  @override
  Future<SchemaSettingsData> setSchemaImportWarningDismissed(bool dismissed) =>
      _schemaCall('setSchemaImportWarningDismissed', {'dismissed': dismissed});

  @override
  Future<SchemaSettingsData> importSchemaFiles() =>
      _schemaCall('importSchemaFiles');

  @override
  Future<SchemaSettingsData> toggleSchema(String id) =>
      _schemaCall('toggleSchema', {'id': id});

  @override
  Future<SchemaSettingsData> selectSchema(String id) =>
      _schemaCall('selectSchema', {'id': id});

  @override
  Future<SchemaSettingsData> setSchemaLanguage(
    String schemaId,
    String? languageId,
  ) => _schemaCall('setSchemaLanguage', {
    'schemaId': schemaId,
    'languageId': languageId,
  });

  @override
  Future<SchemaSettingsData> reorderSchemas(List<String> ids) =>
      _schemaCall('reorderSchemas', {'ids': ids});

  @override
  Future<SchemaSettingsData> deploySchema() => _schemaCall('deploySchema');

  @override
  Future<SchemaSettingsData> clearSchemaDeployReport() =>
      _schemaCall('clearSchemaDeployReport');

  @override
  Future<SchemaSettingsData> clearSchemaImportReport() =>
      _schemaCall('clearSchemaImportReport');

  @override
  Future<SchemaSettingsData> installSchemaPackage(String packageId) =>
      _schemaCall('installSchemaPackage', {'id': packageId});

  @override
  Future<SchemaSettingsData> deleteSchemaPackage(String packageId) =>
      _schemaCall('deleteSchemaPackage', {'id': packageId});

  @override
  Future<SchemaSettingsData> uninstallSchemaPackage(String packageId) =>
      _schemaCall('uninstallSchemaPackage', {'id': packageId});

  @override
  Future<SchemaSettingsData> dismissSchemaPunctuationHint(String packageId) =>
      _schemaCall('dismissSchemaPunctuationHint', {'id': packageId});

  @override
  Future<SchemaSettingsData> confirmSchemaConflict(bool keepUserConfig) =>
      _schemaCall('confirmSchemaConflict', {'keepUserConfig': keepUserConfig});

  @override
  Future<SchemaSettingsData> cancelSchemaConflict() =>
      _schemaCall('cancelSchemaConflict');

  Future<ModelLocalSettingsData> _modelLocalCall(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, arguments);
    return ModelLocalSettingsData.fromMap(raw);
  }

  @override
  Future<ModelLocalSettingsData> getModelLocalSettings() =>
      _modelLocalCall('getModelLocalSettings');

  @override
  Future<ModelLocalSettingsData> refreshModelLocalSettings() =>
      _modelLocalCall('refreshModelLocalSettings');

  @override
  Future<ModelLocalSettingsData> setModelAutoUpdate(bool enabled) =>
      _modelLocalCall('setModelAutoUpdate', {'enabled': enabled});

  @override
  Future<ModelLocalSettingsData> setModelDownloadRegion(String region) =>
      _modelLocalCall('setModelDownloadRegion', {'region': region});

  @override
  Future<ModelLocalSettingsData> deleteLocalModel(String modelId) =>
      _modelLocalCall('deleteLocalModel', {'modelId': modelId});

  @override
  Future<ModelLocalSettingsData> deleteModelUnknownFiles(String modelId) =>
      _modelLocalCall('deleteModelUnknownFiles', {'modelId': modelId});

  @override
  Future<ModelLocalSettingsData> importModelFiles() =>
      _modelLocalCall('importModelFiles');

  @override
  Future<ModelLocalSettingsData> importModelFolder() =>
      _modelLocalCall('importModelFolder');

  @override
  Future<BackupSettingsData> getBackupSettings() async {
    final raw = await _channel.invokeMethod<Object?>('getBackupSettings');
    return BackupSettingsData.fromMap(raw);
  }

  @override
  Future<BackupSettingsData> setBackupIncludePersonal(bool enabled) async {
    final raw = await _channel.invokeMethod<Object?>(
      'setBackupIncludePersonal',
      {'enabled': enabled},
    );
    return BackupSettingsData.fromMap(raw);
  }

  @override
  Future<BackupSettingsData> setBackupIncludeClipboardHistory(
    bool enabled,
  ) async {
    final raw = await _channel.invokeMethod<Object?>(
      'setBackupIncludeClipboardHistory',
      {'enabled': enabled},
    );
    return BackupSettingsData.fromMap(raw);
  }

  @override
  Future<String?> exportBackupZip() {
    return _channel.invokeMethod<String>('exportBackupZip');
  }

  @override
  Future<BackupImportResult> importBackupFile() async {
    final raw = await _channel.invokeMethod<Object?>('importBackupFile');
    return BackupImportResult.fromMap(raw);
  }

  @override
  Future<String> applyBackupZip(String token) async {
    final message = await _channel.invokeMethod<String>('applyBackupZip', {
      'token': token,
    });
    return message ?? '';
  }

  @override
  Future<String?> exportBackupKeys() {
    return _channel.invokeMethod<String>('exportBackupKeys');
  }

  @override
  Future<BackupImportResult> readBackupKeys() async {
    final raw = await _channel.invokeMethod<Object?>('readBackupKeys');
    return BackupImportResult.fromMap(raw);
  }

  @override
  Future<String> applyBackupKeys(String token) async {
    final message = await _channel.invokeMethod<String>('applyBackupKeys', {
      'token': token,
    });
    return message ?? '';
  }

  @override
  Future<void> discardBackupPlan(String token) {
    return _channel.invokeMethod<void>('discardBackupPlan', {'token': token});
  }

  @override
  Future<String?> exportBackupPortable() {
    return _channel.invokeMethod<String>('exportBackupPortable');
  }

  @override
  Future<BackupImportResult> readBackupPortable() async {
    final raw = await _channel.invokeMethod<Object?>('readBackupPortable');
    return BackupImportResult.fromMap(raw);
  }

  @override
  Future<String> mergeBackupPortable(
    String token, {
    required bool input,
    required bool display,
    required bool personal,
  }) async {
    final message = await _channel.invokeMethod<String>('mergeBackupPortable', {
      'token': token,
      'input': input,
      'display': display,
      'personal': personal,
    });
    return message ?? '';
  }

  @override
  Future<LanguageSettingsResult> setLanguageEnabled(
    String languageId,
    bool enabled,
  ) => _languageMutation('setLanguageEnabled', {
    'languageId': languageId,
    'enabled': enabled,
  });

  @override
  Future<LanguageSettingsResult> selectLanguageLayout(
    String languageId,
    String layoutId,
  ) => _languageMutation('selectLanguageLayout', {
    'languageId': languageId,
    'layoutId': layoutId,
  });

  @override
  Future<LanguageSettingsResult> selectLanguageProfile(
    String languageId,
    String schemaId,
  ) => _languageMutation('selectLanguageProfile', {
    'languageId': languageId,
    'schemaId': schemaId,
  });

  @override
  Future<LanguageSettingsResult> reorderLanguages(List<String> ids) =>
      _languageMutation('reorderLanguages', {'ids': ids});

  @override
  Future<LanguageSettingsResult> assignSchemaLanguage(
    String schemaId,
    String? languageId,
  ) => _languageMutation('assignSchemaLanguage', {
    'schemaId': schemaId,
    'languageId': languageId,
  });

  @override
  Future<LanguageSettingsResult> setLanguageSwitchMode(bool cycle) =>
      _languageMutation('setLanguageSwitchMode', {'cycle': cycle});

  @override
  Future<LanguageSettingsResult> setLanguageSwitchPair(
    String? firstId,
    String partnerId,
  ) => _languageMutation('setLanguageSwitchPair', {
    'firstId': firstId,
    'partnerId': partnerId,
  });

  @override
  Future<LanguageSettingsResult> downloadJapanesePack() =>
      _languageMutation('downloadJapanesePack', const {});

  @override
  Future<LanguageSettingsResult> downloadWordList(String languageId) =>
      _languageMutation('downloadWordList', {'languageId': languageId});

  Future<SmartPredictionData> _smartCall(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return SmartPredictionData.fromMap(raw);
  }

  Future<SpeechSettingsData> _speechMutation(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return SpeechSettingsData.fromMap(raw);
  }

  @override
  Future<SpeechSettingsData> getSpeechToTextSettings() async {
    final raw = await _channel.invokeMethod<Object?>('getSpeechToTextSettings');
    return SpeechSettingsData.fromMap(raw);
  }

  @override
  Future<SpeechSettingsData> setSpeechToggle(String name, bool enabled) =>
      _speechMutation('setSpeechToggle', {'name': name, 'enabled': enabled});

  @override
  Future<SpeechSettingsData> setSpeechOtherAudio(String modeId) =>
      _speechMutation('setSpeechOtherAudio', {'modeId': modeId});

  @override
  Future<Map<String,dynamic>> voiceMemory(Map<String,dynamic> command) async {
    final raw = await _channel.invokeMethod<String>('voiceMemory',command);
    return jsonDecode(raw!) as Map<String,dynamic>;
  }

  @override
  Future<SpeechSettingsData> setSpeechCorrectionsText(String text) =>
      _speechMutation('setSpeechCorrectionsText', {'text': text});

  @override
  Future<SpeechSettingsData> selectSpeechModelChoice(
    String languageId,
    String? choiceId,
  ) => _speechMutation('selectSpeechModelChoice', {
    'languageId': languageId,
    'choiceId': choiceId,
  });

  @override
  Future<SpeechSettingsData> selectSpeechQwenChoice(
    String scenarioId,
    String? value,
  ) => _speechMutation('selectSpeechQwenChoice', {
    'scenarioId': scenarioId,
    'value': value,
  });

  @override
  Future<void> downloadSpeechModel(String modelId) {
    return _channel.invokeMethod<void>('downloadSpeechModel', {
      'modelId': modelId,
    });
  }

  @override
  Future<void> openTranscribe() {
    return _channel.invokeMethod<void>('openTranscribe');
  }

  @override
  Future<SpeechSettingsData> setSpeechVoiceAiConfig({
    required bool enabled,
    required String baseUrl,
    required String apiKey,
    required String model,
    required String modeId,
  }) => _speechMutation('setSpeechVoiceAiConfig', {
    'enabled': enabled,
    'baseUrl': baseUrl,
    'apiKey': apiKey,
    'model': model,
    'modeId': modeId,
  });

  @override
  Future<SpeechSettingsData> setSpeechVoiceAiTimeout(int timeoutMs) =>
      _speechMutation('setSpeechVoiceAiTimeout', {'timeoutMs': timeoutMs});

  @override
  Future<String> testSpeechVoiceAi() async {
    final raw = await _channel.invokeMethod<Object?>('testSpeechVoiceAi');
    return raw is String ? raw : '';
  }

  @override
  Future<SpeechSettingsData> setSpeechOnlineConfig({
    required String baseUrl,
    required String apiKey,
    required String model,
    required String appId,
    required String bodyTemplate,
    required String textPath,
  }) => _speechMutation('setSpeechOnlineConfig', {
    'baseUrl': baseUrl,
    'apiKey': apiKey,
    'model': model,
    'appId': appId,
    'bodyTemplate': bodyTemplate,
    'textPath': textPath,
  });

  @override
  Future<String> testSpeechOnlineApi() async {
    final raw = await _channel.invokeMethod<Object?>('testSpeechOnlineApi');
    return raw is String ? raw : '';
  }

  @override
  Future<SpeechSettingsData> selectSpeechOnlineRoute(String routeId) =>
      _speechMutation('selectSpeechOnlineRoute', {'routeId': routeId});

  @override
  Future<SpeechSettingsData> setSpeechPreferOnline(bool enabled) =>
      _speechMutation('setSpeechPreferOnline', {'enabled': enabled});

  Future<DictionaryPhrasesData> _phraseCall(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, arguments);
    return DictionaryPhrasesData.fromMap(raw);
  }

  Future<CellDictionaryData> _cellDictionaryCall(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, arguments);
    return CellDictionaryData.fromMap(raw);
  }

  @override
  Future<DictionaryPhrasesData> getDictionaryPhrases() =>
      _phraseCall('getDictionaryPhrases');

  @override
  Future<DictionaryPhrasesData> addPhrase({
    required String word,
    required String code,
    int? weight,
    int? place,
  }) => _phraseCall('addPhrase', {
    'word': word,
    'code': code,
    'weight': ?weight,
    'place': ?place,
  });

  @override
  Future<DictionaryPhrasesData> updatePhrase({
    required int index,
    required String word,
    required String code,
    int? weight,
    int? place,
  }) => _phraseCall('updatePhrase', {
    'index': index,
    'word': word,
    'code': code,
    'weight': ?weight,
    'place': ?place,
  });

  @override
  Future<DictionaryPhrasesData> deletePhrase(int index) =>
      _phraseCall('deletePhrase', {'index': index});

  @override
  Future<DictionaryPhrasesData> unpinPins(List<DictionaryPin> pins) =>
      _phraseCall('unpinPins', {
        'pins': pins.map((pin) => pin.toMap()).toList(),
      });

  @override
  Future<DictionaryPhrasesData> importPhrases() => _phraseCall('importPhrases');

  @override
  Future<DictionaryPhrasesData> exportPhrases() => _phraseCall('exportPhrases');

  @override
  Future<CellDictionaryData> getCellDictionaries() =>
      _cellDictionaryCall('getCellDictionaries');

  @override
  Future<CellDictionaryData> cellDictionaryDownload(String id) =>
      _cellDictionaryCall('cellDictionaryDownload', {'id': id});

  @override
  Future<CellDictionaryData> cellDictionaryImport() =>
      _cellDictionaryCall('cellDictionaryImport');

  @override
  Future<CellDictionaryData> cellDictionarySelect(String id, bool selected) =>
      _cellDictionaryCall('cellDictionarySelect', {
        'id': id,
        'selected': selected,
      });

  @override
  Future<CellDictionaryData> cellDictionarySelectEnglish(bool enabled) =>
      _cellDictionaryCall('cellDictionarySelectEnglish', {'enabled': enabled});

  @override
  Future<CellDictionaryData> cellDictionaryApply() =>
      _cellDictionaryCall('cellDictionaryApply');

  @override
  Future<CellDictionaryData> cellDictionaryRemove(String id) =>
      _cellDictionaryCall('cellDictionaryRemove', {'id': id});

  @override
  Future<CellDictionaryData> cellDictionaryCheckUpdates() =>
      _cellDictionaryCall('cellDictionaryCheckUpdates');

  @override
  Future<CellDictionaryData> cellDictionarySetAutoUpdate(bool enabled) =>
      _cellDictionaryCall('cellDictionarySetAutoUpdate', {'enabled': enabled});

  @override
  Future<CellDictionaryData> cellDictionaryExport({
    required String? source,
    required String name,
    required String format,
  }) => _cellDictionaryCall('cellDictionaryExport', {
    'source': source,
    'name': name,
    'format': format,
  });

  @override
  Future<List<DeletedCandidate>> getDeletedCandidates() async {
    final raw = await _channel.invokeMethod<Object?>('getDeletedCandidates');
    final map = raw is Map ? raw['words'] : null;
    final list = map is List ? map : const <Object?>[];
    return list.map(DeletedCandidate.fromMap).toList();
  }

  @override
  Future<bool> restoreDeletedCandidate(String word) async {
    final ok = await _channel.invokeMethod<bool>('restoreDeletedCandidate', {
      'word': word,
    });
    return ok ?? false;
  }

  @override
  Future<LookupResponse> lookupWord(String word, {String? reading}) async {
    final raw = await _channel.invokeMethod<Object?>('lookupWord', {
      'word': word,
      'reading': ?reading,
    });
    return LookupResponse.fromMap(raw);
  }

  @override
  Future<bool> lookupDelete(String word) async {
    final ok = await _channel.invokeMethod<bool>('lookupDelete', {
      'word': word,
    });
    return ok ?? false;
  }

  @override
  Future<bool> lookupRestore(String word) async {
    final ok = await _channel.invokeMethod<bool>('lookupRestore', {
      'word': word,
    });
    return ok ?? false;
  }

  @override
  Future<bool> lookupLearn(String word, List<LookupKeyboard> keyboards) async {
    final ok = await _channel.invokeMethod<bool>('lookupLearn', {
      'word': word,
      'keyboards': keyboards.map((keyboard) => keyboard.toMap()).toList(),
    });
    return ok ?? false;
  }

  @override
  Future<bool> lookupAddPhrase(String word, String reading) async {
    final ok = await _channel.invokeMethod<bool>('lookupAddPhrase', {
      'word': word,
      'reading': reading,
    });
    return ok ?? false;
  }

  @override
  Future<bool> lookupSetPinned(
    LookupKeyboard keyboard,
    String text,
    bool pinned,
  ) async {
    final ok = await _channel.invokeMethod<bool>('lookupSetPinned', {
      'keyboard': keyboard.toMap(),
      'text': text,
      'pinned': pinned,
    });
    return ok ?? false;
  }

  @override
  Future<SmartPredictionData> getSmartPredictionSettings() =>
      _smartCall('getSmartPredictionSettings');

  @override
  Future<SmartPredictionData> setSmartPredictionEnabled(bool enabled) =>
      _smartCall('setSmartPredictionEnabled', {'enabled': enabled});

  @override
  Future<SmartPredictionData> setSmartPredictionToggle(
    String name,
    bool enabled,
  ) => _smartCall('setSmartPredictionToggle', {
    'name': name,
    'enabled': enabled,
  });

  @override
  Future<SmartPredictionData> setAssociationSingleMode(bool single) =>
      _smartCall('setAssociationSingleMode', {'single': single});

  @override
  Future<SmartPredictionData> setLearnedMarkStyle(String style) =>
      _smartCall('setLearnedMarkStyle', {'style': style});

  @override
  Future<bool> pickLearningImportFile() async {
    final picked = await _channel.invokeMethod<bool>('pickLearningImportFile');
    return picked ?? false;
  }

  @override
  Future<SmartPredictionData> importLearningData(bool merge) =>
      _smartCall('importLearningData', {'merge': merge});

  @override
  Future<SmartPredictionData> exportLearningData() =>
      _smartCall('exportLearningData');

  @override
  Future<void> allowMeteredModelDownload() {
    return _channel.invokeMethod<void>('allowMeteredModelDownload');
  }

  @override
  Future<void> startAppUpdate() {
    return _channel.invokeMethod<void>('startAppUpdate');
  }

  @override
  Future<void> openUpdatePage() {
    return _channel.invokeMethod<void>('openUpdatePage');
  }

  @override
  Future<void> skipAppUpdate() {
    return _channel.invokeMethod<void>('skipAppUpdate');
  }

  @override
  Future<void> dismissReleaseNotesPrompt() {
    return _channel.invokeMethod<void>('dismissReleaseNotesPrompt');
  }

  @override
  Future<ReleaseNotesData> getReleaseNotes() async {
    final raw = await _channel.invokeMethod<Object?>('getReleaseNotes');
    return ReleaseNotesData.fromMap(raw);
  }

  @override
  Future<void> setReleaseNotesPromptEnabled(bool enabled) {
    return _channel.invokeMethod<void>('setReleaseNotesPromptEnabled', {
      'enabled': enabled,
    });
  }

  @override
  Future<void> markReleaseNotesSeen() {
    return _channel.invokeMethod<void>('markReleaseNotesSeen');
  }

  @override
  Future<void> openReleasePage() {
    return _channel.invokeMethod<void>('openReleasePage');
  }

  @override
  Future<void> openExternalUrl(String url) {
    return _channel.invokeMethod<void>('openExternalUrl', {'url': url});
  }

  @override
  Future<void> openSystemAction(String action) {
    return _channel.invokeMethod<void>('openSystemAction', {'action': action});
  }
}
