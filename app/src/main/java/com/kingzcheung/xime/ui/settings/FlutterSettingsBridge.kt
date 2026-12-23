package com.kingzcheung.xime.ui.settings

import android.app.Activity
import android.app.Application
import android.content.ClipboardManager as AndroidClipboardManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.provider.Settings
import android.view.inputmethod.InputMethodManager
import com.kingzcheung.xime.BuildConfig
import com.kingzcheung.xime.MainActivity
import com.kingzcheung.xime.model.DefaultModelInstaller
import com.kingzcheung.xime.model.SentenceModelGuarantee
import com.kingzcheung.xime.gloss.CandidateGlossary
import com.kingzcheung.xime.gloss.JapaneseDictionary
import com.kingzcheung.xime.model.ModelDownloadState
import com.kingzcheung.xime.model.ModelManager
import com.kingzcheung.xime.rime.AuxCodeComments
import com.kingzcheung.xime.settings.AppLanguage
import com.kingzcheung.xime.settings.CandidateCommentContent
import com.kingzcheung.xime.settings.CandidateCommentMode
import com.kingzcheung.xime.settings.CellDictionaryCatalog
import com.kingzcheung.xime.settings.CellDictionaryCost
import com.kingzcheung.xime.settings.CellDictionaryManager
import com.kingzcheung.xime.settings.CellWordAutoUpdate
import com.kingzcheung.xime.settings.ChineseSchemas
import com.kingzcheung.xime.settings.DictEntry
import com.kingzcheung.xime.settings.DictionaryExport
import com.kingzcheung.xime.settings.DictionaryExportSources
import com.kingzcheung.xime.settings.DoublePinyinScheme
import com.kingzcheung.xime.settings.LookupKeyboard
import com.kingzcheung.xime.settings.PersonalDictManager
import com.kingzcheung.xime.settings.PhraseImport
import com.kingzcheung.xime.settings.PhraseLineBreaks
import com.kingzcheung.xime.settings.PinGroups
import com.kingzcheung.xime.settings.PinyinAnnotation
import com.kingzcheung.xime.settings.WordLookup
import com.kingzcheung.xime.settings.WordLookupResult
import com.kingzcheung.xime.settings.CandidateRightKey
import com.kingzcheung.xime.settings.SpellingPatches
import com.kingzcheung.xime.settings.AppLanguages
import com.kingzcheung.xime.settings.EnglishLongPress
import com.kingzcheung.xime.settings.EnglishLongPressGroup
import com.kingzcheung.xime.settings.FrostedGlassPreferences
import com.kingzcheung.xime.settings.HardwareArrowKeys
import com.kingzcheung.xime.settings.HardwareCandidateMode
import com.kingzcheung.xime.settings.HardwareKeyboardPreferences
import com.kingzcheung.xime.settings.HardwareToolbarEdge
import com.kingzcheung.xime.settings.KeyEffectPreferences
import com.kingzcheung.xime.settings.KeyFaceLight
import com.kingzcheung.xime.settings.KeyGapLightConfig
import com.kingzcheung.xime.settings.KeyGapLightPreferences
import com.kingzcheung.xime.settings.KeyGapLightStyle
import com.kingzcheung.xime.settings.PerformanceCosts
import com.kingzcheung.xime.settings.VibrationStrength
import com.kingzcheung.xime.settings.KeysConfigHelper
import com.kingzcheung.xime.settings.LanUserDbSync
import com.kingzcheung.xime.settings.LanClipboardImageSync
import com.kingzcheung.xime.clipboard.ClipboardHistoryLimits
import com.kingzcheung.xime.clipboard.ClipboardManager as HistoryClipboardManager
import com.kingzcheung.xime.clipboard.ClipboardRetention
import com.kingzcheung.xime.clipboard.sync.ClipboardRelayChannel
import com.kingzcheung.xime.clipboard.sync.DeviceHost
import com.kingzcheung.xime.clipboard.sync.PULL_INTERVAL_CHOICES_S
import com.kingzcheung.xime.clipboard.sync.PairingQrDecoder
import com.kingzcheung.xime.clipboard.sync.RelayFailure
import com.kingzcheung.xime.clipboard.sync.WindowsDevices
import com.kingzcheung.xime.clipboard.sync.WindowsPeer
import com.kingzcheung.xime.localsend.LocalSendPeer
import com.kingzcheung.xime.localsend.LocalSendService
import com.kingzcheung.xime.plugin.ExtensionManager
import com.kingzcheung.xime.plugin.PluginConfigStoreImpl
import com.kingzcheung.xime.plugin.core.model.PluginCategory
import com.kingzcheung.xime.plugin.core.runtime.PluginManager
import com.kingzcheung.xime.plugin.core.lua.ws.NetworkPolicy
import com.kingzcheung.xime.webdav.WebDav
import com.google.zxing.BarcodeFormat
import com.google.zxing.EncodeHintType
import com.google.zxing.qrcode.QRCodeWriter
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel
import com.kingzcheung.xime.settings.LearnedMarkStyle
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.CustomLayoutActivity
import com.kingzcheung.xime.association.AssociationManager
import com.kingzcheung.xime.service.EnglishNextWords
import com.kingzcheung.xime.speech.AsrModelManager
import com.kingzcheung.xime.speech.OnlineSpeechApi
import com.kingzcheung.xime.speech.SpeechModelCatalog
import com.kingzcheung.xime.speech.SpeechModelSelection
import com.kingzcheung.xime.speech.SpeechPlanner
import com.kingzcheung.xime.speech.SpeechScenario
import com.kingzcheung.xime.speech.VoiceAiPolisher
import com.kingzcheung.xime.speech.VoiceOtherAudio
import com.kingzcheung.xime.speech.VoiceTextCorrectionApi
import com.kingzcheung.xime.speech.VolcengineSpeechApi
import com.kingzcheung.xime.service.VoiceCorrections
import com.kingzcheung.xime.transcribe.TranscribeActivity
import com.kingzcheung.xime.transcribe.TranscribePlugin
import com.kingzcheung.xime.service.FeedbackManager
import com.kingzcheung.xime.handwriting.FormulaRecognizer
import com.kingzcheung.xime.keyboard.DeleteRepeatSpeed
import com.kingzcheung.xime.platform.AndroidPlatform
import com.kingzcheung.xime.service.DigitPhrases
import com.kingzcheung.xime.service.EnglishPhrases
import com.kingzcheung.xime.service.NumberHistory
import com.kingzcheung.xime.service.ZhuyinKeys
import com.kingzcheung.xime.settings.LanguagePreferences
import com.kingzcheung.xime.settings.InputLanguage
import com.kingzcheung.xime.settings.InputModes
import com.kingzcheung.xime.settings.InputMode
import com.kingzcheung.xime.settings.InputProfiles
import com.kingzcheung.xime.settings.InputProfileSelection
import com.kingzcheung.xime.settings.LetterLanguage
import com.kingzcheung.xime.settings.LetterLayouts
import com.kingzcheung.xime.settings.LanguageSwitchMode
import com.kingzcheung.xime.settings.LanguageSwitchPreferences
import com.kingzcheung.xime.settings.JapanesePack
import com.kingzcheung.xime.settings.SchemaInfo
import com.kingzcheung.xime.settings.SchemaLanguageChoice
import com.kingzcheung.xime.settings.SchemaPicking
import com.kingzcheung.xime.settings.ImeSchemaRequests
import com.kingzcheung.xime.association.WordCompletion
import com.kingzcheung.xime.rime.RimeConfigHelper
import com.kingzcheung.xime.rime.RimeEngine
import com.kingzcheung.xime.util.FileLogger
import com.kingzcheung.xime.ui.keyboard.isHandwritingSchema
import com.kingzcheung.xime.model.BuiltinModelCatalog
import com.kingzcheung.xime.settings.OrientationLayouts
import com.kingzcheung.xime.settings.SchemaManager
import com.kingzcheung.xime.stats.TypingStats
import com.kingzcheung.xime.stats.TypingStatsData
import com.kingzcheung.xime.ui.theme.KeyboardThemes
import com.kingzcheung.xime.ui.theme.RheinmetallTheme
import com.kingzcheung.xime.ui.theme.resolveKeyboardPalette
import com.kingzcheung.xime.viewmodel.OFFERED_THEMES
import androidx.compose.ui.graphics.toArgb
import com.kingzcheung.xime.stats.TypingStatsText
import com.kingzcheung.xime.update.AppUpdateCatalog
import com.kingzcheung.xime.update.AppUpdateState
import com.kingzcheung.xime.update.AppUpdater
import com.kingzcheung.xime.update.ReleaseNoteMarkdown
import com.kingzcheung.xime.update.ReleaseNotes
import com.kingzcheung.xime.model.DownloadMirrors
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import com.kingzcheung.xime.ui.keyboard.CornerMode
import com.kingzcheung.xime.ui.keyboard.CursorChoices
import com.kingzcheung.xime.ui.keyboard.CursorGestureMode
import com.kingzcheung.xime.ui.keyboard.FormulaDelimiter
import com.kingzcheung.xime.ui.keyboard.InputGestureLock
import com.kingzcheung.xime.ui.keyboard.InputGestureLocks
import com.kingzcheung.xime.ui.keyboard.KeyGesturePlan
import com.kingzcheung.xime.ui.keyboard.KeyOutcome
import com.kingzcheung.xime.ui.keyboard.KeySlide
import com.kingzcheung.xime.ui.keyboard.KeyboardInputPreferences
import com.kingzcheung.xime.ui.keyboard.SideSymbolTarget
import com.kingzcheung.xime.ui.keyboard.SlideKeyboard
import com.kingzcheung.xime.ui.keyboard.SpaceHoldAction
import com.kingzcheung.xime.ui.keyboard.cursorDistanceMillimeters
import com.kingzcheung.xime.ui.keyboard.effectiveCornerMode
import com.kingzcheung.xime.ui.keyboard.keyGestureSample
import com.kingzcheung.xime.ui.keyboard.label
import com.kingzcheung.xime.ui.keyboard.limitedTo
import com.kingzcheung.xime.ui.keyboard.normalizeClearSwipePercent
import com.kingzcheung.xime.ui.keyboard.normalizeCursorHoldSeconds
import com.kingzcheung.xime.ui.keyboard.normalizeCursorSwipeLines
import com.kingzcheung.xime.ui.keyboard.normalizeLanguageMenuHoldSeconds
import com.kingzcheung.xime.ui.keyboard.normalizeLetterSwipeDistance
import com.kingzcheung.xime.ui.keyboard.normalizeSymbolKeyHoldSeconds
import com.kingzcheung.xime.ui.keyboard.normalizeSymbolLongPressSeconds
import com.kingzcheung.xime.ui.keyboard.normalizeSymbolSwipeDistance
import com.kingzcheung.xime.ui.keyboard.planKeyGestures
import com.kingzcheung.xime.ui.keyboard.shownLayout
import com.kingzcheung.xime.ui.keyboard.toggleKeySlide
import com.kingzcheung.xime.ui.keyboard.withCornerMode
import com.kingzcheung.xime.ui.keyboard.normalizeHandwritingPause
import com.kingzcheung.xime.ui.keyboard.openSideSymbolEditor
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancel
import kotlinx.coroutines.withContext
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/** Flutter 设置首页与现有原生设置状态/页面的桥接，不把原始偏好键暴露给 Dart。 */
internal class FlutterSettingsBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, CHANNEL)
    private val prefs = SettingsPreferences.getPrefsPublic(activity)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    @Volatile
    private var cachedPerfSource: PerformanceCosts.Source? = null
    private var previewFeedback: FeedbackManager? = null
    @Volatile
    private var disposed = false
    @Volatile
    private var releaseNotesPrompt = false
    private var smartLoading = false
    private var smartSaving = false
    private var smartStatus = ""
    private var smartCacheSize = 0
    private var smartObservations = 0L
    private var smartPhrasePairs = 0
    private var smartProfileSize = 0
    private var smartToast: String? = null
    private var smartModelJob: Job? = null
    private var pendingImportUri: Uri? = null
    private var speechRemoteLoaded = false
    private val phraseMutex = Mutex()
    private val cellDictionaryMutex = Mutex()
    @Volatile
    private var phraseImportMessage: String? = null
    @Volatile
    private var clipboardSyncPageActive = false
    @Volatile
    private var operationNote: String? = null
    private val listener = SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
        if (key == null || key in OBSERVED_KEYS) {
            activity.runOnUiThread { notifyOverviewChanged() }
        }
    }

    init {
        channel.setMethodCallHandler(this)
        prefs.registerOnSharedPreferenceChangeListener(listener)
        releaseNotesPrompt = ReleaseNotes.shouldPromptNow(activity)
        scope.launch { SentenceModelGuarantee.status.collect { notifyOverviewChanged() } }
        scope.launch { DefaultModelInstaller.waitingForWifiBytes.collect { notifyOverviewChanged() } }
        scope.launch { AppUpdater.state.collect { notifyOverviewChanged() } }
        scope.launch { AppUpdater.skipped.collect { notifyOverviewChanged() } }
        scope.launch { LanUserDbSync.connectionState.collect { notifyOverviewChanged() } }
        scope.launch { LanUserDbSync.syncing.collect { notifyOverviewChanged() } }
        scope.launch {
            var glossComplete = false
            ModelManager.downloadStates.collect { states ->
                val complete = states[CandidateGlossary.MODEL_ID] is ModelDownloadState.Complete
                if (complete && !glossComplete) {
                    runCatching { CandidateGlossary.prepare(activity) }
                }
                glossComplete = complete
                notifyCandidateChanged()
            }
        }
        SentenceModelGuarantee.ensure(activity)
        AppUpdater.checkIfDue(activity)
        scope.launch { LanUserDbSync.syncIfDue(activity) }
    }

    fun notifyOverviewChanged() {
        if (disposed) return
        channel.invokeMethod("overviewChanged", buildOverview())
    }

    fun notifyCandidateChanged() {
        if (disposed) return
        channel.invokeMethod("candidateSettingsChanged", buildCandidateSettings())
    }

    fun onResume() {
        if (disposed) return
        releaseNotesPrompt = ReleaseNotes.shouldPromptNow(activity)
        notifyOverviewChanged()
    }

    fun dispose() {
        disposed = true
        runCatching { previewFeedback?.release() }
        previewFeedback = null
        smartModelJob?.cancel()
        if (clipboardSyncPageActive) {
            clipboardSyncPageActive = false
            runCatching { WindowsDevices.leaveSettings() }
            runCatching { DeviceHost.closeOffer() }
        }
        scope.cancel()
        prefs.unregisterOnSharedPreferenceChangeListener(listener)
        channel.setMethodCallHandler(null)
    }

    private fun handleDictionaryCall(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "getDictionaryPhrases" -> runDictionary(result) {
                phraseMutex.withLock { buildDictionaryPhrases() }
            }
            "addPhrase", "updatePhrase" -> {
                val word = call.argument<String>("word")?.trim().orEmpty()
                val code = call.argument<String>("code")?.trim().orEmpty()
                if (word.isEmpty() || code.isEmpty()) {
                    result.error("INVALID_ARGUMENT", "word and code are required", null)
                    return true
                }
                val weight = call.argument<Number>("weight")?.toInt()
                val place = call.argument<Number>("place")?.toInt()?.takeIf { it in 1..PhraseImport.MAX_PLACE }
                val index = call.argument<Number>("index")?.toInt()
                if (call.method == "updatePhrase" && (index == null || index < 0)) {
                    result.error("INVALID_ARGUMENT", "index is required", null)
                    return true
                }
                runDictionary(result) {
                    phraseMutex.withLock {
                        withContext(Dispatchers.IO) {
                            val current = PersonalDictManager.loadCustomPhrases(activity, null)
                            val entry = DictEntry(PhraseLineBreaks.stored(word), code, weight)
                            if (call.method == "addPhrase") {
                                PersonalDictManager.saveCustomPhrases(activity, null, current + entry)
                            } else {
                                if (index!! >= current.size) {
                                    throw IllegalArgumentException("短语不存在")
                                }
                                val old = current[index]
                                val updated = current.toMutableList().also { it[index] = entry }
                                PersonalDictManager.saveCustomPhrases(activity, null, updated)
                                PersonalDictManager.applyCustomPhrases(activity, null)
                                applyPhrasePlace(old, entry, place)
                                return@withContext buildDictionaryPhrases()
                            }
                            PersonalDictManager.applyCustomPhrases(activity, null)
                            applyPhrasePlace(null, entry, place)
                            buildDictionaryPhrases()
                        }
                    }
                }
            }
            "deletePhrase" -> {
                val index = call.argument<Number>("index")?.toInt()
                if (index == null || index < 0) {
                    result.error("INVALID_ARGUMENT", "index is required", null)
                    return true
                }
                runDictionary(result) {
                    phraseMutex.withLock {
                        withContext(Dispatchers.IO) {
                            val current = PersonalDictManager.loadCustomPhrases(activity, null)
                            if (index >= current.size) throw IllegalArgumentException("短语不存在")
                            val old = current[index]
                            val updated = current.toMutableList().also { it.removeAt(index) }
                            PersonalDictManager.saveCustomPhrases(activity, null, updated)
                            PersonalDictManager.applyCustomPhrases(activity, null)
                            applyPhrasePlace(old, null, null)
                            buildDictionaryPhrases()
                        }
                    }
                }
            }
            "unpinPins" -> {
                val rawPins = call.argument<List<*>>("pins").orEmpty()
                val pins = rawPins.mapNotNull { raw ->
                    val map = raw as? Map<*, *> ?: return@mapNotNull null
                    val code = map["code"] as? String ?: return@mapNotNull null
                    val word = map["word"] as? String ?: return@mapNotNull null
                    code to word
                }
                runDictionary(result) {
                    phraseMutex.withLock {
                        withContext(Dispatchers.IO) {
                            try {
                                if (RimeConfigHelper.prepareEngine(activity)) {
                                    val engine = RimeEngine.getInstance()
                                    pins.forEach { (code, word) -> engine.unpinCode(code, word) }
                                }
                            } catch (cancelled: CancellationException) {
                                throw cancelled
                            } catch (_: Exception) {}
                            buildDictionaryPhrases()
                        }
                    }
                }
            }
            "importPhrases" -> {
                val flutterActivity = activity as? FlutterSettingsActivity
                if (flutterActivity == null) {
                    result.error("UNAVAILABLE", "无法选择文件", null)
                    return true
                }
                flutterActivity.pickOpenDocument("text/*") { uri ->
                    if (uri == null) {
                        runDictionary(result) { buildDictionaryPhrases() }
                        return@pickOpenDocument
                    }
                    runDictionary(result) {
                        phraseMutex.withLock {
                            withContext(Dispatchers.IO) {
                                val bytes = try {
                                    activity.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                                } catch (cancelled: CancellationException) {
                                    throw cancelled
                                } catch (_: Exception) {
                                    null
                                }
                                if (bytes == null) {
                                    phraseImportMessage = "无法打开文件"
                                    buildDictionaryPhrases()
                                } else {
                                    val parsed = PhraseImport.parse(PhraseImport.decode(bytes))
                                    val current = PersonalDictManager.loadCustomPhrases(activity, null)
                                    val plan = PhraseImport.plan(current, parsed.lines)
                                    if (plan.added.isNotEmpty() || plan.updated.isNotEmpty()) {
                                        val updated = current.mapIndexed { i, entry -> plan.updated[i] ?: entry } + plan.added
                                        PersonalDictManager.saveCustomPhrases(activity, null, updated)
                                        PersonalDictManager.applyCustomPhrases(activity, null)
                                    }
                                    val pinned = pinAllPhrases(plan.pins)
                                    phraseImportMessage = PhraseImport.message(
                                        plan.added.size,
                                        plan.existing,
                                        parsed.skipped,
                                        plan.updated.size,
                                        pinned,
                                        parsed.badPlaces,
                                    )
                                    buildDictionaryPhrases()
                                }
                            }
                        }
                    }
                }
            }
            "exportPhrases" -> {
                val flutterActivity = activity as? FlutterSettingsActivity
                if (flutterActivity == null) {
                    result.error("UNAVAILABLE", "无法选择文件", null)
                    return true
                }
                flutterActivity.pickCreateDocument("我的短语.txt", "text/plain") { uri ->
                    if (uri == null) {
                        runDictionary(result) { buildDictionaryPhrases() }
                        return@pickCreateDocument
                    }
                    runDictionary(result) {
                        phraseMutex.withLock {
                            withContext(Dispatchers.IO) {
                                val entries = PersonalDictManager.loadCustomPhrases(activity, null)
                                val pins = loadPhrasePins()
                                fun placeOf(entry: DictEntry): Int? {
                                    val key = phrasePinKey(entry.code)
                                    return pins.firstOrNull { it.word == entry.word && it.code == key }?.place?.takeIf { it > 0 }
                                }
                                val pinned = entries.count { placeOf(it) != null }
                                val text = PhraseImport.export(entries, ::placeOf)
                                val ok = try {
                                    activity.contentResolver.openOutputStream(uri, "wt")
                                        ?.use { it.write(text.toByteArray(Charsets.UTF_8)) } != null
                                } catch (cancelled: CancellationException) {
                                    throw cancelled
                                } catch (_: Exception) {
                                    false
                                }
                                phraseImportMessage = if (!ok) "无法写入文件"
                                else "已导出 ${entries.size} 条短语" + if (pinned > 0) "，其中 $pinned 条固定了位置" else ""
                                buildDictionaryPhrases()
                            }
                        }
                    }
                }
            }
            "getCellDictionaries" -> runDictionary(result) { buildCellDictionarySnapshot() }
            "cellDictionaryDownload" -> {
                val id = call.argument<String>("id")
                val offer = CellDictionaryCatalog.offers.firstOrNull { it.id == id }
                if (offer == null) {
                    result.error("INVALID_ARGUMENT", "Unknown dictionary id", null)
                    return true
                }
                runCellDictionary(result) {
                    val store = CellDictionaryManager.store(activity)
                    val installed = store.install(CellDictionaryManager.download(activity, offer), offer)
                    store.select(installed.id, true)
                    "已下载，点「应用更改」后生效"
                }
            }
            "cellDictionaryImport" -> {
                val flutterActivity = activity as? FlutterSettingsActivity
                if (flutterActivity == null) {
                    result.error("UNAVAILABLE", "无法选择文件", null)
                    return true
                }
                flutterActivity.pickOpenDocument("*/*") { uri ->
                    if (uri == null) {
                        runDictionary(result) { buildCellDictionarySnapshot() }
                        return@pickOpenDocument
                    }
                    runCellDictionary(result) {
                        val store = CellDictionaryManager.store(activity)
                        val annotator = PinyinAnnotation.fromRimeDir(SchemaManager.getRimeDir(activity))
                        val entry = requireNotNull(activity.contentResolver.openInputStream(uri)) { "无法打开文件" }
                            .use { store.installFile(it, annotator) }
                        store.select(entry.id, true)
                        val skipped = buildString {
                            if (entry.annotated > 0) append("，其中 ${entry.annotated} 个没写拼音，按内置词库注上")
                            if (entry.known > 0) append("，${entry.known} 个单字内置词库里已有")
                            if (entry.skipped > 0) append("，跳过 ${entry.skipped} 行（读不出拼音）")
                        }
                        val total = entry.count + entry.english + entry.stroke
                        if (entry.stroke > 0) "已导入「${entry.name}」$total 个词$skipped，其中 ${entry.stroke} 个笔画编码的词只给笔画输入用，点「应用更改」后生效"
                        else "已导入「${entry.name}」$total 个词$skipped，点「应用更改」后生效"
                    }
                }
            }
            "cellDictionarySelect" -> {
                val id = call.argument<String>("id")
                val selected = call.argument<Boolean>("selected")
                if (id == null || selected == null) {
                    result.error("INVALID_ARGUMENT", "id and selected are required", null)
                    return true
                }
                runCellDictionary(result) {
                    CellDictionaryManager.store(activity).select(id, selected)
                    null
                }
            }
            "cellDictionarySelectEnglish" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return true
                }
                runCellDictionary(result) {
                    CellDictionaryManager.store(activity).selectEnglish(enabled)
                    null
                }
            }
            "cellDictionaryApply" -> runCellDictionary(result) {
                RimeConfigHelper.applyCellDictionaries(activity)
                "词库更改已生效"
            }
            "cellDictionaryRemove" -> {
                val id = call.argument<String>("id")
                if (id == null) {
                    result.error("INVALID_ARGUMENT", "id is required", null)
                    return true
                }
                runCellDictionary(result) {
                    CellDictionaryManager.store(activity).remove(id)
                    "已删除"
                }
            }
            "cellDictionaryCheckUpdates" -> runCellDictionary(result) {
                val store = CellDictionaryManager.store(activity)
                if (CellDictionaryManager.checkWordUpdates(activity)) "词库更新已下载，点「应用更改」后生效"
                else if (store.read().pending) "没有更新的词表，已有更改尚未应用"
                else "词库已是最新"
            }
            "cellDictionarySetAutoUpdate" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return true
                }
                if (enabled && !CellDictionaryManager.canDownload(activity)) {
                    scope.launch {
                        try {
                            val snapshot = buildCellDictionarySnapshot(
                                message = CellDictionaryManager.NETWORK_UNAVAILABLE,
                                error = true,
                                autoUpdateOverride = false,
                            )
                            result.success(snapshot)
                        } catch (cancelled: CancellationException) {
                            throw cancelled
                        } catch (error: Exception) {
                            result.error("DICTIONARY_ERROR", error.message ?: "操作失败，请重试", null)
                        }
                    }
                } else {
                    CellWordAutoUpdate.setEnabled(activity, enabled)
                    runDictionary(result) { buildCellDictionarySnapshot() }
                }
            }
            "cellDictionaryExport" -> {
                val flutterActivity = activity as? FlutterSettingsActivity
                if (flutterActivity == null) {
                    result.error("UNAVAILABLE", "无法选择文件", null)
                    return true
                }
                val source = call.argument<String?>("source")
                val formatName = call.argument<String>("format")
                val format = DictionaryExport.Format.entries.firstOrNull { it.name == formatName }
                if (format == null) {
                    result.error("INVALID_ARGUMENT", "Unknown export format", null)
                    return true
                }
                val displayName = if (source == null) "我学到的词"
                else call.argument<String>("name")?.takeIf { it.isNotBlank() } ?: "词库"
                val fileName = exportCellDictionaryFileName(displayName, format)
                flutterActivity.pickCreateDocument(fileName, "application/octet-stream") { uri ->
                    if (uri == null) {
                        runDictionary(result) { buildCellDictionarySnapshot() }
                        return@pickCreateDocument
                    }
                    runCellDictionary(result) {
                        val store = CellDictionaryManager.store(activity)
                        val (name, words) = if (source == null) "我学到的词" to DictionaryExportSources.userWords(activity)
                        else (store.read().installed.firstOrNull { it.id == source }?.name ?: "导入的词库") to
                            DictionaryExportSources.packWords(store, source)
                        require(words.isNotEmpty()) { "没有可导出的词" }
                        val exportResult = DictionaryExport.write(format, name, words)
                        require(exportResult.written > 0) {
                            if (words.any { it.code.isBlank() } && !DictionaryExport.keepsEnglish(format))
                                "没有能导出的词：英文词请导出成「文本」或「Rime 词典」"
                            else "没有能导出的词：只导出两个字以上、带拼音的词"
                        }
                        val out = requireNotNull(activity.contentResolver.openOutputStream(uri, "wt")) { "无法写入文件" }
                        out.use { it.write(exportResult.bytes) }
                        val skipped = if (exportResult.skipped > 0) "，跳过 ${exportResult.skipped} 条（单字、整句或拼音对不上）" else ""
                        "已导出 ${exportResult.written} 个词$skipped"
                    }
                }
            }
            "getDeletedCandidates" -> runDictionary(result) {
                withContext(Dispatchers.IO) {
                    mapOf(
                        "words" to WordLookup.deletedEntries(activity).map {
                            mapOf("word" to it.first, "t9" to it.second)
                        },
                    )
                }
            }
            "restoreDeletedCandidate" -> {
                val word = call.argument<String>("word")
                if (word.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "word is required", null)
                    return true
                }
                runDictionaryBool(result) { WordLookup.restore(activity, word) }
            }
            "lookupWord" -> {
                val word = call.argument<String>("word")?.trim().orEmpty()
                val reading = call.argument<String?>("reading")?.takeIf { it.isNotBlank() }
                if (word.isEmpty()) {
                    result.success(mapOf("word" to null, "japanese" to null, "error" to false))
                    return true
                }
                runDictionary(result) {
                    withContext(Dispatchers.IO) {
                        val japanese = try {
                            JapaneseDictionary.search(activity, word)
                        } catch (cancelled: CancellationException) {
                            throw cancelled
                        } catch (_: Exception) {
                            null
                        }
                        var lookup: WordLookupResult? = null
                        var failed = false
                        try {
                            lookup = WordLookup.load(activity, word, reading)
                        } catch (cancelled: CancellationException) {
                            throw cancelled
                        } catch (_: Exception) {
                            failed = true
                        }
                        val shown = lookup?.takeIf { it.word == word }
                        val japaneseShown = japanese?.takeIf {
                            it.query == word && it.hasContent && (
                                LanguagePreferences.japaneseOn(activity) ||
                                    JapaneseDictionary.containsKana(word) ||
                                    shown == null || shown.unlisted
                                )
                        }
                        mapOf(
                            "word" to shown?.let { lookupResultMap(it) },
                            "japanese" to japaneseShown?.let { japaneseResultMap(it) },
                            "error" to (failed && japanese?.hasContent != true),
                        )
                    }
                }
            }
            "lookupDelete" -> {
                val word = call.argument<String>("word")
                if (word.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "word is required", null)
                    return true
                }
                runDictionaryBool(result) { WordLookup.delete(activity, word) }
            }
            "lookupRestore" -> {
                val word = call.argument<String>("word")
                if (word.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "word is required", null)
                    return true
                }
                runDictionaryBool(result) { WordLookup.restore(activity, word) }
            }
            "lookupLearn" -> {
                val word = call.argument<String>("word")
                if (word.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "word is required", null)
                    return true
                }
                val keyboards = parseLookupKeyboards(call.argument<List<*>>("keyboards").orEmpty())
                runDictionaryBool(result) { WordLookup.learn(activity, word, keyboards) }
            }
            "lookupAddPhrase" -> {
                val word = call.argument<String>("word")
                val reading = call.argument<String>("reading")
                if (word.isNullOrBlank() || reading == null) {
                    result.error("INVALID_ARGUMENT", "word and reading are required", null)
                    return true
                }
                runDictionaryBool(result) { WordLookup.addPhrase(activity, word, reading) }
            }
            "lookupSetPinned" -> {
                val keyboard = parseLookupKeyboard(call.argument<Any>("keyboard") as? Map<*, *>)
                val text = call.argument<String>("text")
                val pinned = call.argument<Boolean>("pinned")
                if (keyboard == null || text.isNullOrBlank() || pinned == null) {
                    result.error("INVALID_ARGUMENT", "keyboard, text and pinned are required", null)
                    return true
                }
                runDictionaryBool(result) { WordLookup.setPinned(activity, keyboard, text, pinned) }
            }
            else -> return false
        }
        return true
    }

    private fun runDictionary(result: MethodChannel.Result, block: suspend () -> Map<String, Any?>) {
        scope.launch {
            try {
                result.success(block())
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (error: Exception) {
                result.error("DICTIONARY_ERROR", error.message ?: "操作失败，请重试", null)
            }
        }
    }

    private fun runDictionaryBool(result: MethodChannel.Result, block: suspend () -> Boolean) {
        scope.launch {
            try {
                val ok = withContext(Dispatchers.IO) {
                    try {
                        block()
                    } catch (cancelled: CancellationException) {
                        throw cancelled
                    } catch (_: Exception) {
                        false
                    }
                }
                result.success(ok)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                result.success(false)
            }
        }
    }

    private fun runCellDictionary(result: MethodChannel.Result, block: suspend () -> String?) {
        scope.launch {
            try {
                val snapshot = withContext(Dispatchers.IO) {
                    cellDictionaryMutex.withLock {
                        try {
                            val message = block()
                            buildCellDictionarySnapshot(message = message)
                        } catch (cancelled: CancellationException) {
                            throw cancelled
                        } catch (error: Exception) {
                            buildCellDictionarySnapshot(message = error.message ?: "操作失败，请重试", error = true)
                        }
                    }
                }
                result.success(snapshot)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (error: Exception) {
                result.error("DICTIONARY_ERROR", error.message ?: "操作失败，请重试", null)
            }
        }
    }

    private fun phrasePinKey(code: String) = code.trim().filterNot { it == ' ' || it == '\'' }

    private suspend fun loadPhrasePins(): List<PinGroups.Pin> {
        if (!RimeConfigHelper.prepareEngine(activity)) return emptyList()
        return RimeEngine.getInstance().listPins()
            .map { PinGroups.Pin(it.code, it.text, it.place, it.schema) }
            .sortedWith(compareBy({ it.code }, { it.place }))
    }

    private suspend fun applyPhrasePlace(old: DictEntry?, new: DictEntry?, place: Int?) {
        val oldPinned = if (old == null) false else try {
            val key = phrasePinKey(old.code)
            loadPhrasePins().any { it.word == old.word && it.code == key && it.place > 0 }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            false
        }
        if (!oldPinned && (new == null || place == null)) return
        withContext(Dispatchers.IO) {
            try {
                if (!RimeConfigHelper.prepareEngine(activity)) return@withContext
                val engine = RimeEngine.getInstance()
                if (old != null && oldPinned) {
                    PersonalDictManager.phraseTypedCodes(activity, old.code)
                        .forEach { engine.unpinCode(it, old.word) }
                }
                if (new != null && place != null) {
                    PersonalDictManager.phraseTypedCodes(activity, new.code)
                        .forEach { engine.pinCode(it, new.word, place) }
                }
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {}
        }
    }

    private suspend fun pinAllPhrases(pins: List<Pair<DictEntry, Int>>): Int {
        if (pins.isEmpty()) return 0
        return try {
            if (!RimeConfigHelper.prepareEngine(activity)) return 0
            val engine = RimeEngine.getInstance()
            pins.count { (entry, place) ->
                PersonalDictManager.phraseTypedCodes(activity, entry.code)
                    .map { engine.pinCode(it, entry.word, place) }
                    .any { it }
            }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            0
        }
    }

    private suspend fun buildDictionaryPhrases(): Map<String, Any?> = withContext(Dispatchers.IO) {
        val entries = PersonalDictManager.loadCustomPhrases(activity, null)
        val loaded = try {
            if (!RimeConfigHelper.prepareEngine(activity)) null
            else {
                val pins = loadPhrasePins()
                val fileNames = runCatching {
                    SchemaManager.discoverSchemas(activity).associate { it.schemaId to it.name }
                }.getOrDefault(emptyMap())
                val name: (String) -> String = { id ->
                    ChineseSchemas.displayName(
                        id,
                        fileNames[id] ?: DoublePinyinScheme.BUILTINS.firstOrNull { it.id == id }?.name ?: id,
                    )
                }
                val pinnedWords = pins.mapTo(HashSet()) { it.word }
                val phraseCodes = entries.filter { it.word in pinnedWords }.groupBy { it.word }
                    .mapValues { (_, same) ->
                        same.flatMapTo(HashSet()) { PersonalDictManager.phraseTypedCodes(activity, it.code) }
                    }
                val rows = PinGroups.rows(pins, phraseCodes, name)
                Triple(pins, rows, name(SettingsPreferences.getCurrentSchema(activity)))
            }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            null
        }
        val rows = loaded?.second ?: emptyList()
        mapOf(
            "entries" to entries.map {
                mapOf(
                    "word" to it.word,
                    "shown" to PhraseLineBreaks.shown(it.word),
                    "typed" to PhraseLineBreaks.typed(it.word),
                    "code" to it.code,
                    "weight" to it.weight,
                )
            },
            "pinRows" to rows.map { row ->
                mapOf(
                    "word" to row.word,
                    "shown" to PhraseLineBreaks.shown(row.word),
                    "codes" to row.codes,
                    "place" to row.place,
                    "group" to row.group,
                    "detail" to PinGroups.detail(row),
                    "pins" to row.pins.map {
                        mapOf(
                            "code" to it.code,
                            "word" to it.word,
                            "place" to it.place,
                            "schema" to it.schema,
                        )
                    },
                )
            },
            "pinGroups" to PinGroups.groups(rows),
            "currentPinGroup" to (loaded?.third ?: ""),
            "importMessage" to phraseImportMessage,
        )
    }

    private suspend fun buildCellDictionarySnapshot(
        message: String? = null,
        error: Boolean = false,
        autoUpdateOverride: Boolean? = null,
    ): Map<String, Any?> = withContext(Dispatchers.IO) {
        val state = CellDictionaryManager.store(activity).read()
        val source = cachedPerfSource ?: runCatching { PerformanceCosts.source(activity) }.getOrNull()
            ?.also { cachedPerfSource = it }
        val curve = source?.takeIf { it.sameModel }
            ?.let { CellDictionaryCost.Curve.fromDevice(it.device) }
            ?: CellDictionaryCost.Curve.DESKTOP
        mapOf(
            "dictionaries" to mapOf(
                "installed" to state.installed.map { pack ->
                    mapOf(
                        "id" to pack.id,
                        "name" to pack.name,
                        "category" to pack.category,
                        "count" to pack.count,
                        "skipped" to pack.skipped,
                        "sourceUrl" to pack.sourceUrl,
                        "sha256" to pack.sha256,
                        "english" to pack.english,
                        "stroke" to pack.stroke,
                        "annotated" to pack.annotated,
                        "known" to pack.known,
                        "readingsChecked" to pack.readingsChecked,
                        "weightsKept" to pack.weightsKept,
                        "weightFormat" to pack.weightFormat,
                    )
                },
                "selected" to state.selected.toList(),
                "applied" to state.applied.toList(),
                "selectedEnglish" to state.selectedEnglish,
                "appliedEnglish" to state.appliedEnglish,
                "pending" to state.pending,
            ),
            "autoUpdate" to (autoUpdateOverride ?: CellWordAutoUpdate.isEnabled(activity)),
            "catalog" to mapOf(
                "builtins" to CellDictionaryCatalog.builtins.map {
                    mapOf(
                        "id" to it.id,
                        "name" to it.name,
                        "category" to it.category,
                        "sourceUrl" to it.sourceUrl,
                        "defaultOn" to it.defaultOn,
                    )
                },
                "offers" to CellDictionaryCatalog.offers.map {
                    mapOf(
                        "id" to it.id,
                        "sourceId" to it.sourceId,
                        "name" to it.name,
                        "category" to it.category,
                        "entryCount" to it.entryCount,
                        "downloadBytes" to it.downloadBytes,
                        "sourceUrl" to it.sourceUrl,
                        "aliases" to it.aliases,
                    )
                },
                "exportFormats" to DictionaryExport.Format.entries.map {
                    mapOf(
                        "name" to it.name,
                        "label" to it.label,
                        "note" to it.note,
                        "extension" to it.extension,
                    )
                },
                "sourceUrl" to CellDictionaryCatalog.SOURCE_URL,
            ),
            "costCurve" to mapOf(
                "points" to curve.exportPoints().map { listOf(it.first, it.second) },
                "measuredOnDevice" to curve.measuredOnDevice,
            ),
            "message" to message,
            "error" to error,
            "busy" to false,
        )
    }

    private fun exportCellDictionaryFileName(name: String, format: DictionaryExport.Format): String {
        val day = java.text.SimpleDateFormat("yyyyMMdd", java.util.Locale.ROOT).format(java.util.Date())
        val safe = name.replace(Regex("[\\\\/:*?\"<>|\\s]+"), "_").trim('_').take(40).ifBlank { "词库" }
        return "ZIME词库-$safe-$day.${format.extension}"
    }

    private fun parseLookupKeyboard(raw: Map<*, *>?): LookupKeyboard? {
        if (raw == null) return null
        val label = raw["label"] as? String ?: return null
        val schemaId = raw["schemaId"] as? String ?: return null
        val code = raw["code"] as? String ?: return null
        if (schemaId.isEmpty() || code.isEmpty()) return null
        return LookupKeyboard(label, schemaId, code)
    }

    private fun parseLookupKeyboards(raw: List<*>): List<LookupKeyboard> =
        raw.mapNotNull { parseLookupKeyboard(it as? Map<*, *>) }

    private fun lookupResultMap(result: WordLookupResult): Map<String, Any?> = mapOf(
        "word" to result.word,
        "reading" to result.reading,
        "readingGuessed" to result.readingGuessed,
        "sources" to result.sources.map { mapOf("name" to it.name, "detail" to it.detail) },
        "builtInWeight" to result.builtInWeight,
        "inPhrases" to result.inPhrases,
        "learned" to result.learned,
        "deleted" to result.deleted,
        "unlisted" to result.unlisted,
        "ranks" to result.ranks,
        "keyboards" to result.keyboards.map {
            mapOf("label" to it.label, "schemaId" to it.schemaId, "code" to it.code)
        },
        "candidates" to result.candidates.map { list ->
            list.map { candidate ->
                mapOf(
                    "text" to candidate.text,
                    "rank" to candidate.rank,
                    "weight" to candidate.weight,
                    "single" to candidate.single,
                    "builtIn" to candidate.builtIn,
                    "imported" to candidate.imported,
                    "phrase" to candidate.phrase,
                    "learned" to candidate.learned,
                    "pinned" to candidate.pinned,
                    "deleted" to candidate.deleted,
                )
            }
        },
    )

    private fun japaneseResultMap(result: JapaneseDictionary.LookupResult): Map<String, Any?> = mapOf(
        "query" to result.query,
        "exactReading" to result.exactReading,
        "hasContent" to result.hasContent,
        "readingMatches" to result.readingMatches.map { mapOf("surface" to it.surface, "reading" to it.reading) },
        "prefixMatches" to result.prefixMatches.map { mapOf("surface" to it.surface, "reading" to it.reading) },
        "suffixMatches" to result.suffixMatches.map { mapOf("surface" to it.surface, "reading" to it.reading) },
        "kanjiEntries" to result.kanjiEntries.map {
            mapOf(
                "kanji" to it.kanji,
                "onReadings" to it.onReadings,
                "kunReadings" to it.kunReadings,
                "strokes" to it.strokes,
                "jlpt" to it.jlpt,
                "meaning" to it.meaning,
            )
        },
    )

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (handleDictionaryCall(call, result)) return
        when (call.method) {
            "getSettingsOverview" -> result.success(buildOverview())
            "setSttEnabled" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                SettingsPreferences.setSttEnabled(activity, enabled)
                result.success(null)
            }
            "setTypingStatsEnabled" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                TypingStats.setEnabled(activity, enabled)
                result.success(null)
            }
            "getSpeechToTextSettings" -> {
                if (!speechRemoteLoaded) {
                    speechRemoteLoaded = true
                    scope.launch(Dispatchers.IO) { runCatching { ModelManager.loadFromRemote(activity) } }
                }
                scope.launch {
                    try {
                        val snapshot = withContext(Dispatchers.IO) { buildSpeechToTextSettings() }
                        result.success(snapshot)
                    } catch (cancelled: CancellationException) {
                        throw cancelled
                    } catch (error: Exception) {
                        result.error("SPEECH_ERROR", error.message ?: "读取语音设置失败", null)
                    }
                }
            }
            "setSpeechToggle" -> {
                val name = call.argument<String>("name")
                val enabled = call.argument<Boolean>("enabled")
                if (name == null || enabled == null) {
                    result.error("INVALID_ARGUMENT", "name and enabled are required", null)
                    return
                }
                runSpeechMutation(result) { applySpeechToggle(name, enabled) }
            }
            "setSpeechOtherAudio" -> {
                val modeId = call.argument<String>("modeId")
                if (modeId == null) {
                    result.error("INVALID_ARGUMENT", "modeId is required", null)
                    return
                }
                runSpeechMutation(result) {
                    SettingsPreferences.setSttOtherAudio(activity, VoiceOtherAudio.fromId(modeId))
                }
            }
            "setSpeechCorrectionsText" -> {
                val text = call.argument<String>("text")
                if (text == null) {
                    result.error("INVALID_ARGUMENT", "text is required", null)
                    return
                }
                runSpeechMutation(result) { SettingsPreferences.setSttCorrectionsText(activity, text) }
            }
            "selectSpeechModelChoice" -> {
                val languageId = call.argument<String>("languageId")
                val language = languageId?.let(InputLanguage::fromId)
                if (language == null) {
                    result.error("INVALID_ARGUMENT", "Unknown languageId", null)
                    return
                }
                val choice = call.argument<String?>("choiceId")?.takeIf { it.isNotBlank() }
                runSpeechMutation(result) {
                    AsrModelManager(activity).setManualDictation(language, choice)
                }
            }
            "selectSpeechQwenChoice" -> {
                val scenarioId = call.argument<String>("scenarioId")
                val scenario = SpeechScenario.entries.firstOrNull { it.id == scenarioId }
                if (scenario == null) {
                    result.error("INVALID_ARGUMENT", "Unknown scenarioId", null)
                    return
                }
                val value = call.argument<String?>("value")?.takeIf { it.isNotBlank() }
                runSpeechMutation(result) {
                    AsrModelManager(activity).setManualQwen(scenario, value)
                }
            }
            "downloadSpeechModel" -> {
                val modelId = call.argument<String>("modelId")
                if (modelId == null) {
                    result.error("INVALID_ARGUMENT", "modelId is required", null)
                    return
                }
                ModelManager.getModel(modelId)?.let { ModelManager.downloadModelInBackground(activity, it) }
                result.success(null)
            }
            "openTranscribe" -> {
                scope.launch {
                    try {
                        if (!TranscribePlugin.isActive(activity)) {
                            withContext(Dispatchers.IO) { TranscribePlugin.install(activity) }
                        }
                        if (TranscribePlugin.isActive(activity)) TranscribeActivity.open(activity)
                        result.success(null)
                    } catch (cancelled: CancellationException) {
                        throw cancelled
                    } catch (error: Exception) {
                        result.error("TRANSCRIBE_ERROR", error.message ?: "无法打开录音转文字", null)
                    }
                }
            }
            "setSpeechOnlineCorrectionEnabled" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                runSpeechMutation(result) {
                    if (VoiceTextCorrectionApi.isConfigured(activity) && SettingsPreferences.isSttUseLocal(activity)) {
                        SettingsPreferences.setSttOnlineCorrection(activity, enabled)
                    }
                }
            }
            "setSpeechOnlineCorrectionTimeout" -> {
                val timeoutMs = call.argument<Number>("timeoutMs")?.toInt()
                if (timeoutMs == null) {
                    result.error("INVALID_ARGUMENT", "timeoutMs is required", null)
                    return
                }
                runSpeechMutation(result) { SettingsPreferences.setSttOnlineCorrectionTimeoutMs(activity, timeoutMs) }
            }
            "setSpeechOnlineCorrectionConfig" -> {
                val baseUrl = call.argument<String>("baseUrl")
                val apiKey = call.argument<String>("apiKey")
                val model = call.argument<String>("model")
                if (baseUrl == null || apiKey == null || model == null) {
                    result.error("INVALID_ARGUMENT", "baseUrl, apiKey and model are required", null)
                    return
                }
                runSpeechMutation(result) {
                    VoiceTextCorrectionApi.save(activity, VoiceTextCorrectionApi.Config(baseUrl, apiKey, model))
                    if (!VoiceTextCorrectionApi.isConfigured(activity) && SettingsPreferences.isSttOnlineCorrection(activity)) {
                        SettingsPreferences.setSttOnlineCorrection(activity, false)
                    }
                }
            }
            "testSpeechOnlineCorrection" -> {
                scope.launch {
                    try {
                        val status = withContext(Dispatchers.IO) { VoiceTextCorrectionApi.test(activity) }
                        result.success(status)
                    } catch (cancelled: CancellationException) {
                        throw cancelled
                    } catch (error: Exception) {
                        result.error("SPEECH_ERROR", error.message ?: "检测失败", null)
                    }
                }
            }
            "setSpeechOnlineConfig" -> {
                val baseUrl = call.argument<String>("baseUrl")
                val apiKey = call.argument<String>("apiKey")
                val model = call.argument<String>("model")
                val appId = call.argument<String>("appId").orEmpty()
                val bodyTemplate = call.argument<String>("bodyTemplate").orEmpty()
                val textPath = call.argument<String>("textPath").orEmpty()
                if (baseUrl == null || apiKey == null || model == null) {
                    result.error("INVALID_ARGUMENT", "baseUrl, apiKey and model are required", null)
                    return
                }
                runSpeechMutation(result) {
                    val routeBefore = speechOnlineRoute(activity)
                    val preferBefore = speechPreferOnline(activity, routeBefore)
                    OnlineSpeechApi.save(activity, OnlineSpeechApi.Config(baseUrl, apiKey, model, appId, bodyTemplate, textPath))
                    if (routeBefore == OnlineSpeechApi.BUILTIN_ID && !OnlineSpeechApi.isConfigured(activity) && preferBefore) {
                        SettingsPreferences.setSttUseLocal(activity, true)
                    }
                }
            }
            "testSpeechOnlineApi" -> {
                scope.launch {
                    try {
                        val status = withContext(Dispatchers.IO) { OnlineSpeechApi.test(activity) }
                        result.success(status)
                    } catch (cancelled: CancellationException) {
                        throw cancelled
                    } catch (error: Exception) {
                        result.error("SPEECH_ERROR", error.message ?: "检测失败", null)
                    }
                }
            }
            "selectSpeechOnlineRoute" -> {
                val routeId = call.argument<String>("routeId")
                if (routeId == null) {
                    result.error("INVALID_ARGUMENT", "routeId is required", null)
                    return
                }
                runSpeechMutation(result) {
                    val routeBefore = speechOnlineRoute(activity)
                    val preferBefore = speechPreferOnline(activity, routeBefore)
                    SettingsPreferences.setSttOnlinePluginId(activity, routeId)
                    if (!speechRouteReady(activity, routeId) && preferBefore) {
                        SettingsPreferences.setSttUseLocal(activity, true)
                    }
                }
            }
            "setSpeechPreferOnline" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                runSpeechMutation(result) {
                    val route = speechOnlineRoute(activity)
                    if (enabled) SettingsPreferences.setSttOnlinePluginId(activity, route)
                    SettingsPreferences.setSttUseLocal(activity, !enabled)
                }
            }
            "setSpeechVoicePolishConfig" -> {
                val enabled = call.argument<Boolean>("enabled")
                val baseUrl = call.argument<String>("baseUrl")
                val apiKey = call.argument<String>("apiKey")
                val model = call.argument<String>("model")
                val styleId = call.argument<String?>("styleId")
                if (enabled == null || baseUrl == null || apiKey == null || model == null) {
                    result.error("INVALID_ARGUMENT", "enabled, baseUrl, apiKey and model are required", null)
                    return
                }
                runSpeechMutation(result) {
                    VoiceAiPolisher.save(
                        activity,
                        VoiceAiPolisher.Config(
                            enabled = enabled,
                            baseUrl = baseUrl,
                            apiKey = apiKey,
                            model = model,
                            style = VoiceAiPolisher.Style.fromId(styleId),
                        ),
                    )
                }
            }
            "testSpeechVoicePolish" -> {
                scope.launch {
                    try {
                        val message = withContext(Dispatchers.IO) {
                            VoiceAiPolisher.polish(
                                activity,
                                "嗯那个就是说我觉得咱们明天下午三点开个会吧，呃把那个方案再过一遍",
                            ).fold(
                                onSuccess = { "润色成功：$it" },
                                onFailure = { "测试失败：${it.message}" },
                            )
                        }
                        result.success(message)
                    } catch (cancelled: CancellationException) {
                        throw cancelled
                    } catch (error: Exception) {
                        result.success("测试失败：${error.message}")
                    }
                }
            }
            "getThemeSettings" -> result.success(buildThemeSettings())
            "getAboutSettings" -> result.success(buildAboutSettings())
            "checkAppUpdate" -> {
                AppUpdater.check(activity)
                result.success(null)
            }
            "setAppUpdateAutoCheck" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                AppUpdater.setAutoCheckEnabled(activity, enabled)
                result.success(null)
            }
            "cancelAppUpdate" -> {
                AppUpdater.cancelDownload()
                result.success(null)
            }
            "installAppUpdate" -> {
                val state = AppUpdater.state.value
                if (state is AppUpdateState.ReadyToInstall) {
                    if (!AppUpdater.install(activity, state.file)) {
                        showToast("请允许 ZIME 安装应用，然后重新点击「检查更新」")
                    }
                }
                result.success(null)
            }
            "setThemeDarkMode" -> {
                val mode = call.argument<Number>("mode")?.toInt()
                if (mode == null || mode !in 0..2) {
                    result.error("INVALID_ARGUMENT", "mode must be 0, 1 or 2", null)
                    return
                }
                SettingsPreferences.setDarkMode(activity, mode)
                result.success(null)
            }
            "setThemeColorTheme" -> {
                val themeId = call.argument<String>("themeId")
                if (themeId == null) {
                    result.error("INVALID_ARGUMENT", "themeId is required", null)
                    return
                }
                val safeId = if (themeId in OFFERED_THEMES) themeId else RheinmetallTheme.ID
                SettingsPreferences.setKeyboardTheme(activity, safeId)
                result.success(null)
            }
            "getClipboardSyncSettings" -> scope.launch {
                try {
                    result.success(buildClipboardSyncSettings())
                } catch (e: Exception) {
                    result.error("UNAVAILABLE", e.message ?: "加载同步设置失败", null)
                }
            }
            "enterClipboardSyncPage" -> {
                ensureClipboardSyncServices()
                if (!clipboardSyncPageActive) {
                    clipboardSyncPageActive = true
                    runCatching { WindowsDevices.enterSettings() }
                    runCatching { LocalSendService.start(activity) }
                    scope.launch {
                        withContext(Dispatchers.IO) {
                            runCatching { LanUserDbSync.probeConnection(activity) }
                        }
                    }
                }
                result.success(null)
            }
            "leaveClipboardSyncPage" -> {
                if (clipboardSyncPageActive) {
                    clipboardSyncPageActive = false
                    runCatching { WindowsDevices.leaveSettings() }
                    runCatching { DeviceHost.closeOffer() }
                }
                result.success(null)
            }
            "setClipboardHistoryEnabled" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                SettingsPreferences.setClipboardHistoryEnabled(activity, enabled)
                result.success(null)
            }
            "clipboardHistoryRemoved" -> {
                val maxCount = call.argument<Number>("maxCount")?.toInt()
                val keepDays = call.argument<Number>("keepDays")?.toInt()
                if (maxCount == null || keepDays == null) {
                    result.error("INVALID_ARGUMENT", "maxCount and keepDays are required", null)
                    return
                }
                scope.launch {
                    val removed = withContext(Dispatchers.IO) {
                        runCatching {
                            HistoryClipboardManager.getInstance(activity)
                                .removedBy(ClipboardHistoryLimits(maxCount, keepDays))
                        }.getOrDefault(0)
                    }
                    result.success(removed)
                }
            }
            "setClipboardHistoryLimits" -> {
                val maxCount = call.argument<Number>("maxCount")?.toInt()
                val keepDays = call.argument<Number>("keepDays")?.toInt()
                if (maxCount == null || keepDays == null) {
                    result.error("INVALID_ARGUMENT", "maxCount and keepDays are required", null)
                    return
                }
                HistoryClipboardManager.getInstance(activity)
                    .setHistoryLimits(ClipboardHistoryLimits(maxCount, keepDays))
                result.success(null)
            }
            "setLanHub" -> {
                val isHub = call.argument<Boolean>("isHub")
                if (isHub == null) {
                    result.error("INVALID_ARGUMENT", "isHub is required", null)
                    return
                }
                LanUserDbSync.setIsHub(activity, isHub)
                result.success(null)
            }
            "syncLanNow" -> {
                scope.launch {
                    withContext(Dispatchers.IO) {
                        runCatching { LanUserDbSync.syncNow(activity) }
                    }
                    result.success(null)
                }
            }
            "probeLanConnection" -> {
                scope.launch {
                    withContext(Dispatchers.IO) {
                        runCatching { LanUserDbSync.probeConnection(activity) }
                    }
                    result.success(null)
                }
            }
            "scanPairingCode" -> {
                val flutterActivity = activity as? FlutterSettingsActivity
                if (flutterActivity == null) {
                    result.error("UNAVAILABLE", "扫码不可用", null)
                    return
                }
                flutterActivity.scanPairingCode { code -> result.success(code) }
            }
            "handlePairingCode" -> {
                val code = call.argument<String>("code")
                if (code.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "code is required", null)
                    return
                }
                ensureClipboardSyncServices()
                val lan = PairingQrDecoder.parseLanSync(code)
                when {
                    lan != null -> scope.launch {
                        val outcome = withContext(Dispatchers.IO) {
                            runCatching {
                                val pluginId = "com.zime.plugin.windows_clipboard"
                                val app = activity.applicationContext as Application
                                val configStore = PluginConfigStoreImpl(app, pluginId)
                                configStore.set("serverUrl", lan.serverUrl)
                                configStore.set("pairingCode", lan.pairingCode)
                                NetworkPolicy.extractHttpHost(lan.serverUrl)?.let { host ->
                                    SettingsPreferences.authorizePluginHost(activity, pluginId, host)
                                }
                                SettingsPreferences.setClipboardSyncPluginId(activity, pluginId)
                                SettingsPreferences.setPluginEnabled(activity, pluginId, true)
                                PluginManager.launchPlugin(pluginId)
                                SettingsPreferences.setClipboardSyncEnabled(activity, true)
                            }
                        }
                        outcome.fold(
                            onSuccess = {
                                result.success(mapOf("kind" to "lan"))
                                scope.launch {
                                    withContext(Dispatchers.IO) {
                                        runCatching { LanUserDbSync.syncNow(activity) }
                                    }
                                }
                            },
                            onFailure = { error ->
                                result.success(
                                    mapOf(
                                        "kind" to "lan_error",
                                        "message" to "扫码配对失败：${error.message ?: "未知错误"}",
                                    ),
                                )
                            },
                        )
                    }
                    code.startsWith("zime://relay?") ->
                        result.success(mapOf("kind" to "relay", "code" to code))
                    else -> {
                        val paired = runCatching { WindowsDevices.pairQr(code) }
                        paired.fold(
                            onSuccess = { result.success(mapOf("kind" to "pairing")) },
                            onFailure = {
                                result.error("PAIRING", it.message ?: "二维码无效", null)
                            },
                        )
                    }
                }
            }
            "windowsConfirmPairing" -> {
                val requestId = call.argument<Number>("requestId")?.toLong()
                if (requestId == null) {
                    result.error("INVALID_ARGUMENT", "requestId is required", null)
                    return
                }
                val confirmed = runCatching { WindowsDevices.confirmConnection(requestId) }
                confirmed.fold(
                    onSuccess = { result.success(null) },
                    onFailure = {
                        result.error("PAIRING", it.message ?: "连接保存失败，请重试", null)
                    },
                )
            }
            "windowsCancelPairing" -> {
                ensureClipboardSyncServices()
                runCatching { WindowsDevices.cancelPairing() }
                result.success(null)
            }
            "windowsRetryDiscovery" -> {
                ensureClipboardSyncServices()
                val retried = runCatching { WindowsDevices.retryDiscovery() }
                retried.fold(
                    onSuccess = { result.success(null) },
                    onFailure = { result.error("UNAVAILABLE", it.message ?: "重新查找失败", null) },
                )
            }
            "windowsRequestNearby" -> {
                ensureClipboardSyncServices()
                val peerId = call.argument<String>("peerId")
                val peer = WindowsDevices.nearby.value.firstOrNull { it.id == peerId }
                if (peer == null) {
                    result.error("NOT_FOUND", "找不到这台设备", null)
                    return
                }
                runCatching { WindowsDevices.requestNearby(peer) }.fold(
                    onSuccess = { result.success(null) },
                    onFailure = { result.error("UNAVAILABLE", it.message ?: "连接失败", null) },
                )
            }
            "windowsUse" -> {
                ensureClipboardSyncServices()
                val peerId = call.argument<String>("peerId")
                val peer = WindowsDevices.saved.value.firstOrNull { it.id == peerId }
                if (peer == null) {
                    result.error("NOT_FOUND", "找不到这台设备", null)
                    return
                }
                runCatching { WindowsDevices.use(peer) }.fold(
                    onSuccess = { result.success(null) },
                    onFailure = { result.error("UNAVAILABLE", it.message ?: "切换设备失败", null) },
                )
            }
            "windowsForget" -> {
                ensureClipboardSyncServices()
                val peerId = call.argument<String>("peerId")
                val peer = WindowsDevices.saved.value.firstOrNull { it.id == peerId }
                    ?: WindowsDevices.nearby.value.firstOrNull { it.id == peerId }
                if (peer == null) {
                    result.error("NOT_FOUND", "找不到这台设备", null)
                    return
                }
                runCatching { WindowsDevices.forget(peer) }.fold(
                    onSuccess = { result.success(null) },
                    onFailure = { result.error("UNAVAILABLE", it.message ?: "取消配对失败", null) },
                )
            }
            "windowsSetClipboardSync" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                if (enabled) SettingsPreferences.setClipboardSyncPluginId(activity, WindowsDevices.ID)
                SettingsPreferences.setClipboardSyncEnabled(activity, enabled)
                result.success(null)
            }
            "pushLanImage" -> {
                val flutterActivity = activity as? FlutterSettingsActivity
                if (flutterActivity == null) {
                    result.error("UNAVAILABLE", "无法选择图片", null)
                    return
                }
                flutterActivity.pickImage { uri ->
                    if (uri == null) {
                        result.success(null)
                        return@pickImage
                    }
                    scope.launch {
                        val message = withContext(Dispatchers.IO) {
                            LanClipboardImageSync.pushImageToMac(activity, uri)
                                .fold({ it }, { "发图失败：${it.message ?: "未知错误"}" })
                        }
                        result.success(message)
                    }
                }
            }
            "pullLanImage" -> scope.launch {
                val message = withContext(Dispatchers.IO) {
                    LanClipboardImageSync.pullImageFromMac(activity)
                        .fold({ it }, { "拉取失败：${it.message ?: "未知错误"}" })
                }
                result.success(message)
            }
            "localSendScan" -> {
                runCatching { LocalSendService.start(activity) }
                runCatching { LocalSendService.scanNearby(activity) }.fold(
                    onSuccess = { result.success(null) },
                    onFailure = { result.error("UNAVAILABLE", it.message ?: "扫描失败", null) },
                )
            }
            "localSendSendText" -> {
                val peer = localSendPeerFrom(call)
                if (peer == null) {
                    result.error("INVALID_ARGUMENT", "无效的 LocalSend 设备", null)
                    return
                }
                scope.launch {
                    val cm = activity.getSystemService(Context.CLIPBOARD_SERVICE) as? AndroidClipboardManager
                    val text = cm?.primaryClip?.takeIf { it.itemCount > 0 }
                        ?.getItemAt(0)?.coerceToText(activity)?.toString()?.trim().orEmpty()
                    if (text.isBlank()) {
                        result.success("")
                        return@launch
                    }
                    val message = withContext(Dispatchers.IO) {
                        runCatching { LocalSendService.sendText(activity, peer, text) }
                            .fold(
                                { it.fold({ sent -> sent }, { "发送失败：${it.message ?: "未知错误"}" }) },
                                { "发送失败：${it.message ?: "未知错误"}" },
                            )
                    }
                    result.success(message)
                }
            }
            "localSendSendFile" -> {
                val peer = localSendPeerFrom(call)
                if (peer == null) {
                    result.error("INVALID_ARGUMENT", "无效的 LocalSend 设备", null)
                    return
                }
                val flutterActivity = activity as? FlutterSettingsActivity
                if (flutterActivity == null) {
                    result.error("UNAVAILABLE", "无法选择文件", null)
                    return
                }
                flutterActivity.pickOpenDocument { uri ->
                    if (uri == null) {
                        result.success("")
                        return@pickOpenDocument
                    }
                    scope.launch {
                        val message = withContext(Dispatchers.IO) {
                            runCatching { LocalSendService.sendUri(activity, peer, uri) }
                                .fold(
                                    { it.fold({ sent -> sent }, { "发送失败：${it.message ?: "未知错误"}" }) },
                                    { "发送失败：${it.message ?: "未知错误"}" },
                                )
                        }
                        result.success(message)
                    }
                }
            }
            "setDeviceHostEnabled" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                ensureClipboardSyncServices()
                runCatching { DeviceHost.setEnabled(enabled) }.fold(
                    onSuccess = { result.success(null) },
                    onFailure = { result.error("UNAVAILABLE", it.message ?: "保存失败", null) },
                )
            }
            "deviceHostOpenOffer" -> {
                ensureClipboardSyncServices()
                result.success(runCatching { DeviceHost.openOffer() }.getOrNull())
            }
            "deviceHostCloseOffer" -> {
                ensureClipboardSyncServices()
                runCatching { DeviceHost.closeOffer() }
                result.success(null)
            }
            "deviceHostRemove" -> {
                ensureClipboardSyncServices()
                val deviceId = call.argument<String>("deviceId")
                val device = DeviceHost.devices.value.firstOrNull { it.deviceId == deviceId }
                if (device == null) {
                    result.error("NOT_FOUND", "找不到这台设备", null)
                    return
                }
                runCatching { DeviceHost.remove(device) }.fold(
                    onSuccess = { result.success(null) },
                    onFailure = { result.error("UNAVAILABLE", it.message ?: "移除失败", null) },
                )
            }
            "setRelayEnabled" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                ensureClipboardSyncServices()
                runCatching {
                    ClipboardRelayChannel.setEnabled(activity, enabled)
                    if (enabled) {
                        SettingsPreferences.setClipboardSyncPluginId(activity, WindowsDevices.ID)
                        SettingsPreferences.setClipboardSyncEnabled(activity, true)
                    }
                }.fold(
                    onSuccess = { result.success(null) },
                    onFailure = { result.error("UNAVAILABLE", it.message ?: "保存失败", null) },
                )
            }
            "relayConfigure" -> {
                val code = call.argument<String>("code").orEmpty().trim()
                ensureClipboardSyncServices()
                scope.launch {
                    val outcome = withContext(Dispatchers.IO) {
                        runCatching { ClipboardRelayChannel.configure(activity, code) }
                    }
                    outcome.fold(
                        onSuccess = {
                            SettingsPreferences.setClipboardSyncPluginId(activity, WindowsDevices.ID)
                            SettingsPreferences.setClipboardSyncEnabled(activity, true)
                            result.success(null)
                        },
                        onFailure = {
                            result.error("RELAY_ERROR", it.message ?: "连接网盘失败", null)
                        },
                    )
                }
            }
            "relayShowCode" -> {
                ensureClipboardSyncServices()
                result.success(runCatching { ClipboardRelayChannel.code() }.getOrNull())
            }
            "setClipboardSyncEnabled" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                SettingsPreferences.setClipboardSyncEnabled(activity, enabled)
                result.success(null)
            }
            "selectClipboardSyncPlugin" -> {
                val pluginId = call.argument<String>("pluginId")
                if (pluginId.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "pluginId is required", null)
                    return
                }
                scope.launch {
                    val outcome = withContext(Dispatchers.IO) {
                        runCatching {
                            val installed = ExtensionManager.getAllInstalledPlugins()
                            val clipboardPlugins = installed.filter { it.category == PluginCategory.CLIPBOARD_SYNC }
                            clipboardPlugins.filter { it.id != pluginId }.forEach {
                                SettingsPreferences.setPluginEnabled(activity, it.id, false)
                                PluginManager.unloadPlugin(it.id)
                            }
                            SettingsPreferences.setClipboardSyncPluginId(activity, pluginId)
                            SettingsPreferences.setPluginEnabled(activity, pluginId, true)
                            PluginManager.launchPlugin(pluginId)
                            val available = ExtensionManager.getEnabledClipboardSyncPlugins(activity)
                            available.firstOrNull { it.first == pluginId }
                                ?: error("插件没有启动，到已安装的插件里查看。")
                        }
                    }
                    outcome.fold(
                        onSuccess = { result.success(null) },
                        onFailure = { result.error("PLUGIN", it.message ?: "无法启用服务", null) },
                    )
                }
            }
            "openPluginConfig" -> {
                val pluginId = call.argument<String>("pluginId")
                if (pluginId.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "pluginId is required", null)
                    return
                }
                activity.startActivity(
                    Intent(activity, PluginConfigActivity::class.java)
                        .putExtra(PluginConfigActivity.EXTRA_PLUGIN_ID, pluginId),
                )
                result.success(null)
            }
            "setClipboardSyncPullInterval" -> {
                val seconds = call.argument<Number>("seconds")?.toInt()
                if (seconds == null) {
                    result.error("INVALID_ARGUMENT", "seconds is required", null)
                    return
                }
                SettingsPreferences.setClipboardSyncPullIntervalS(activity, seconds)
                result.success(null)
            }
            "setClipboardSyncKeepPulling" -> {
                val keep = call.argument<Boolean>("keep")
                if (keep == null) {
                    result.error("INVALID_ARGUMENT", "keep is required", null)
                    return
                }
                SettingsPreferences.setClipboardSyncKeepPulling(activity, keep)
                result.success(null)
            }
            "getQrMatrix" -> {
                val text = call.argument<String>("text")
                if (text.isNullOrEmpty()) {
                    result.success(null)
                    return
                }
                runCatching {
                    val matrix = QRCodeWriter().encode(
                        text,
                        BarcodeFormat.QR_CODE,
                        0,
                        0,
                        mapOf(
                            EncodeHintType.ERROR_CORRECTION to ErrorCorrectionLevel.M,
                            EncodeHintType.MARGIN to 2,
                        ),
                    )
                    (0 until matrix.height).map { y ->
                        buildString(matrix.width) {
                            for (x in 0 until matrix.width) append(if (matrix[x, y]) '1' else '0')
                        }
                    }
                }.fold(
                    onSuccess = { result.success(it) },
                    onFailure = { result.error("QR_ERROR", it.message ?: "无法生成二维码", null) },
                )
            }
            "getTypingStats" -> scope.launch {
                cachedPerfSource = withContext(Dispatchers.IO) {
                    runCatching { PerformanceCosts.source(activity) }.getOrNull()
                }
                val stats = withContext(Dispatchers.IO) { TypingStats.snapshot(activity) }
                result.success(buildTypingStats(stats))
            }
            "shareTypingStatsText" -> scope.launch {
                try {
                    val stats = withContext(Dispatchers.IO) { TypingStats.snapshot(activity) }
                    TypingStatsShare.shareText(activity, stats, BuildConfig.VERSION_NAME)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("UNAVAILABLE", e.message ?: "Unable to share typing stats", null)
                }
            }
            "shareTypingStatsCard" -> scope.launch {
                val background = call.argument<Number>("background")?.toInt()
                val onBackground = call.argument<Number>("onBackground")?.toInt()
                val muted = call.argument<Number>("muted")?.toInt()
                val accent = call.argument<Number>("accent")?.toInt()
                if (background == null || onBackground == null || muted == null || accent == null) {
                    result.error("INVALID_ARGUMENT", "Card colors are required", null)
                    return@launch
                }
                try {
                    val stats = withContext(Dispatchers.IO) { TypingStats.snapshot(activity) }
                    val colors = TypingStatsShare.CardColors(
                        background = background,
                        onBackground = onBackground,
                        muted = muted,
                        accent = accent,
                    )
                    val uri = withContext(Dispatchers.IO) {
                        runCatching {
                            TypingStatsShare.writeCard(activity, stats, BuildConfig.VERSION_NAME, colors)
                        }.getOrNull()
                    }
                    if (uri != null) {
                        TypingStatsShare.shareCard(activity, uri, stats, BuildConfig.VERSION_NAME)
                    } else {
                        TypingStatsShare.shareText(activity, stats, BuildConfig.VERSION_NAME)
                    }
                    result.success(null)
                } catch (e: Exception) {
                    result.error("UNAVAILABLE", e.message ?: "Unable to share typing stats", null)
                }
            }
            "setAppLanguage" -> {
                val name = call.argument<String>("language")
                val language = AppLanguage.entries.firstOrNull { it.name == name }
                if (language == null || !AppLanguages.supported) {
                    result.error("INVALID_ARGUMENT", "Unsupported app language: $name", null)
                    return
                }
                AppLanguages.set(activity, language)
                result.success(null)
            }
            "setHandwritingPauseSeconds" -> {
                val seconds = call.argument<Number>("seconds")?.toFloat()
                if (seconds == null) {
                    result.error("INVALID_ARGUMENT", "seconds is required", null)
                    return
                }
                val normalized = normalizeHandwritingPause(seconds)
                prefs.edit()
                    .putFloat("handwriting_pause_seconds_v2", normalized)
                    .putFloat("handwriting_pause_seconds", normalized)
                    .apply()
                result.success(null)
            }
            "setHandwritingToggle" -> {
                val name = call.argument<String>("name")
                val enabled = call.argument<Boolean>("enabled")
                val key = when (name) {
                    "recognizeWhileWriting" -> KeyboardInputPreferences.HANDWRITING_RECOGNIZE_EARLY_KEY
                    "penAutoHandwriting" -> KeyboardInputPreferences.PEN_AUTO_HANDWRITING_KEY
                    "stylusFieldHandwriting" -> KeyboardInputPreferences.STYLUS_FIELD_HANDWRITING_KEY
                    "penKeyboardInk" -> KeyboardInputPreferences.PEN_KEYBOARD_INK_KEY
                    else -> null
                }
                if (key == null || enabled == null) {
                    result.error("INVALID_ARGUMENT", "Unknown handwriting toggle: $name", null)
                    return
                }
                prefs.edit().putBoolean(key, enabled).apply()
                result.success(null)
            }
            "setFormulaDelimiter" -> {
                val name = call.argument<String>("delimiter")
                val delimiter = FormulaDelimiter.entries.firstOrNull { it.name == name }
                if (delimiter == null) {
                    result.error("INVALID_ARGUMENT", "Unknown formula delimiter: $name", null)
                    return
                }
                prefs.edit().putString("handwriting_formula_delimiter", delimiter.name).apply()
                result.success(null)
            }
            "getGestureSettings" -> result.success(buildGestureSettings())
            "setKeySlide" -> {
                val keyboardName = call.argument<String>("keyboard")
                val slideName = call.argument<String>("slide")
                val enabled = call.argument<Boolean>("enabled")
                val keyboard = SlideKeyboard.entries.firstOrNull { it.name == keyboardName }
                val slide = KeySlide.entries.firstOrNull { it.name == slideName }
                if (keyboard == null || slide == null || enabled == null) {
                    result.error("INVALID_ARGUMENT", "keyboard, slide and enabled are required", null)
                    return
                }
                val settings = KeyboardInputPreferences.read(activity)
                val layout = keyboard.shownLayout(
                    SettingsPreferences.getCurrentSchema(activity),
                    runCatching { SchemaManager.getEnabledSchemas(activity) }.getOrDefault(emptyList()),
                )
                val current = settings.keySlides[keyboard]
                val closed = if (enabled) keyboard.conflicts(current, slide).filter { it in layout.offered } else emptyList()
                val note = if (closed.isEmpty()) null else
                    "已关掉" + closed.joinToString("、") { "「${it.labelOn(keyboard)}」" } +
                        "：和「${slide.labelOn(keyboard)}」不能同时开"
                settings.toggleKeySlide(keyboard, slide, enabled).save(activity)
                result.success(buildGestureSettings(note))
            }
            "setGestureCornerMode" -> {
                val keyboard = SlideKeyboard.entries.firstOrNull { it.name == call.argument<String>("keyboard") }
                val mode = CornerMode.entries.firstOrNull { it.name == call.argument<String>("mode") }
                if (keyboard == null || mode == null) {
                    result.error("INVALID_ARGUMENT", "keyboard and mode are required", null)
                    return
                }
                KeyboardInputPreferences.read(activity).withCornerMode(keyboard, mode).save(activity)
                result.success(buildGestureSettings())
            }
            "setGestureToggle" -> {
                val name = call.argument<String>("name")
                val enabled = call.argument<Boolean>("enabled")
                if (name == null || enabled == null) {
                    result.error("INVALID_ARGUMENT", "name and enabled are required", null)
                    return
                }
                val before = KeyboardInputPreferences.read(activity)
                var handled = true
                when (name) {
                    "swipeDistanceDelete", "reverseDeleteSwipe", "clearAllWhileComposing",
                    "clearBeforeCursorOnly", "edgeGestureExclusion", "cursorStepHaptic",
                    "cursorStepSound", "bottomLiftCursor", "voiceSwipeCancel", "languageKeyImePicker" -> {
                        val next = when (name) {
                            "swipeDistanceDelete" -> before.copy(swipeDistanceDelete = enabled)
                            "reverseDeleteSwipe" -> before.copy(reverseDeleteSwipe = enabled)
                            "clearAllWhileComposing" -> before.copy(clearAllWhileComposing = enabled)
                            "clearBeforeCursorOnly" -> before.copy(clearBeforeCursorOnly = enabled)
                            "edgeGestureExclusion" -> before.copy(edgeGestureExclusion = enabled)
                            "cursorStepHaptic" -> before.copy(cursorStepHaptic = enabled)
                            "cursorStepSound" -> before.copy(cursorStepSound = enabled)
                            "bottomLiftCursor" -> before.copy(bottomLiftCursor = enabled)
                            "voiceSwipeCancel" -> before.copy(voiceSwipeCancel = enabled)
                            else -> before.copy(languageKeyImePicker = enabled)
                        }
                        next.save(activity)
                    }
                    "deleteSkipsAssociation" -> SettingsPreferences.setDeleteSkipsAssociation(activity, enabled)
                    "deleteRecovery" -> SettingsPreferences.setDeleteRecovery(activity, enabled)
                    else -> handled = false
                }
                if (!handled) {
                    result.error("INVALID_ARGUMENT", "Unknown gesture toggle: $name", null)
                    return
                }
                result.success(buildGestureSettings())
            }
            "setGestureNumber" -> {
                val name = call.argument<String>("name")
                val value = call.argument<Number>("value")?.toFloat()
                if (name == null || value == null) {
                    result.error("INVALID_ARGUMENT", "name and value are required", null)
                    return
                }
                val before = KeyboardInputPreferences.read(activity)
                val next = when (name) {
                    "symbolLongPressSeconds" ->
                        before.copy(symbolLongPressSeconds = normalizeSymbolLongPressSeconds(value), longPressScalesAll = true)
                    "symbolSwipeDp" -> before.copy(symbolSwipeDp = normalizeSymbolSwipeDistance(value))
                    "fourteenLetterSwipeDp" -> before.copy(fourteenLetterSwipeDp = normalizeLetterSwipeDistance(value))
                    "deleteRepeatSpeed" -> before.copy(deleteRepeatSpeed =
                        DeleteRepeatSpeed.fromIndex(kotlin.math.round(value).toInt()))
                    "clearSwipePercent" -> before.copy(clearSwipePercent = normalizeClearSwipePercent(value))
                    "cursorHoldSeconds" -> before.copy(cursorHoldSeconds = normalizeCursorHoldSeconds(value))
                    "cursorSwipeLines" -> before.copy(cursorSwipeLines = normalizeCursorSwipeLines(value))
                    "cursorStepDp" -> before.copy(cursorStepDp = value.coerceIn(6f, 24f))
                    "languageMenuHoldSeconds" -> before.copy(languageMenuHoldSeconds = normalizeLanguageMenuHoldSeconds(value))
                    "symbolKeyHoldSeconds" -> before.copy(symbolKeyHoldSeconds = normalizeSymbolKeyHoldSeconds(value))
                    else -> null
                }
                if (next == null) {
                    result.error("INVALID_ARGUMENT", "Unknown gesture number: $name", null)
                    return
                }
                next.save(activity)
                result.success(buildGestureSettings())
            }
            "getLanguageSettings" -> scope.launch {
                try {
                    val snapshot = withContext(Dispatchers.IO) { buildLanguageSettings() }
                    result.success(snapshot)
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (error: Exception) {
                    result.error("LANGUAGE_ERROR", error.message ?: "读取语言设置失败", null)
                }
            }
            "setLanguageEnabled" -> {
                val language = InputLanguage.fromId(call.argument<String>("languageId").orEmpty())
                val enabled = call.argument<Boolean>("enabled")
                if (language == null || enabled == null) {
                    result.error("INVALID_ARGUMENT", "languageId and enabled are required", null)
                    return
                }
                if (language == InputLanguage.ENGLISH || language == InputLanguage.UNSPECIFIED) {
                    result.error("INVALID_ARGUMENT", "Language cannot be toggled", null)
                    return
                }
                runLanguageMutation(result) {
                    withContext(Dispatchers.IO) { LanguagePreferences.save(activity, language, enabled) }
                    if (enabled) "已开启" else "已关闭，已下载词库保留"
                }
            }
            "selectLanguageLayout" -> {
                val language = InputLanguage.fromId(call.argument<String>("languageId").orEmpty())
                val layoutId = call.argument<String>("layoutId")
                if (language == null || layoutId.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "languageId and layoutId are required", null)
                    return
                }
                runLanguageMutation(result) {
                    applyLanguageProfileSelection(language, schemaId = null, layoutId = layoutId)
                }
            }
            "selectLanguageProfile" -> {
                val language = InputLanguage.fromId(call.argument<String>("languageId").orEmpty())
                val schemaId = call.argument<String>("schemaId")
                if (language == null || schemaId.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "languageId and schemaId are required", null)
                    return
                }
                runLanguageMutation(result) {
                    applyLanguageProfileSelection(language, schemaId = schemaId, layoutId = null)
                }
            }
            "reorderLanguages" -> {
                val ids = call.argument<List<String>>("ids")
                if (ids == null) {
                    result.error("INVALID_ARGUMENT", "ids is required", null)
                    return
                }
                runLanguageMutation(result) {
                    withContext(Dispatchers.IO) { InputModes.saveLanguageOrder(activity, ids) }
                    null
                }
            }
            "assignSchemaLanguage" -> {
                val schemaId = call.argument<String>("schemaId")
                if (schemaId.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "schemaId is required", null)
                    return
                }
                val languageId = call.argument<String?>("languageId")
                val language = if (languageId.isNullOrBlank()) null else InputLanguage.fromId(languageId)
                if (!languageId.isNullOrBlank() && language == null) {
                    result.error("INVALID_ARGUMENT", "Unknown languageId", null)
                    return
                }
                if (language != null && language != InputLanguage.UNSPECIFIED && language !in SchemaLanguageChoice.choices) {
                    result.error("INVALID_ARGUMENT", "Language cannot be assigned to schema", null)
                    return
                }
                runLanguageMutation(result) {
                    withContext(Dispatchers.IO) { SchemaLanguageChoice.choose(activity, schemaId, language) }
                    if (language == null) "已改回未标注语言" else "已设置为${language.displayName}，下次切换到此方案时生效"
                }
            }
            "setLanguageSwitchMode" -> {
                val cycle = call.argument<Boolean>("cycle")
                if (cycle == null) {
                    result.error("INVALID_ARGUMENT", "cycle is required", null)
                    return
                }
                runLanguageMutation(result) {
                    withContext(Dispatchers.IO) {
                        val ordered = InputModes.languageOrder(activity)
                        val allInfos = SchemaManager.discoverSchemas(activity).map { it.toSchemaInfo() }
                        val enabledIds = SchemaManager.getEnabledSchemas(activity).toSet()
                        val availableProfiles = InputModes.ordered(activity, allInfos.filter { it.schemaId in enabledIds })
                        val nativeLanguages = languageSwitchNativeLanguages(ordered, availableProfiles)
                        val options = LanguageSwitchPreferences.read(activity)
                        if (cycle) {
                            LanguageSwitchPreferences.save(activity, options.copy(mode = LanguageSwitchMode.CYCLE))
                        } else {
                            val first = languageSwitchPairFirst(options, nativeLanguages)
                            val partner = languageSwitchPairPartner(options, nativeLanguages, first)
                            LanguageSwitchPreferences.save(activity, LanguageSwitchPreferences.pair(first, partner))
                        }
                    }
                    null
                }
            }
            "setLanguageSwitchPair" -> {
                val firstId = call.argument<String?>("firstId")
                val partnerId = call.argument<String?>("partnerId")
                val first = if (firstId.isNullOrBlank()) null else InputLanguage.fromId(firstId)
                val partner = if (partnerId.isNullOrBlank()) InputLanguage.ENGLISH else InputLanguage.fromId(partnerId)
                if (!firstId.isNullOrBlank() && first == null) {
                    result.error("INVALID_ARGUMENT", "Unknown firstId", null)
                    return
                }
                if (!partnerId.isNullOrBlank() && partner == null) {
                    result.error("INVALID_ARGUMENT", "Unknown partnerId", null)
                    return
                }
                runLanguageMutation(result) {
                    withContext(Dispatchers.IO) {
                        LanguageSwitchPreferences.save(activity, LanguageSwitchPreferences.pair(first, partner))
                    }
                    null
                }
            }
            "downloadJapanesePack" -> runLanguageMutation(result) {
                withContext(Dispatchers.IO) { JapanesePack.request(activity) }
                null
            }
            "downloadWordList" -> {
                val language = InputLanguage.fromId(call.argument<String>("languageId").orEmpty())
                val letterLanguage = language?.let { LetterLanguage.of(it) }
                if (letterLanguage == null) {
                    result.error("INVALID_ARGUMENT", "languageId has no word list", null)
                    return
                }
                runLanguageMutation(result) {
                    withContext(Dispatchers.IO) { WordCompletion.download(activity, letterLanguage) }
                    null
                }
            }
            "getSmartPredictionSettings" -> scope.launch {
                try {
                    refreshLearningCounts()
                } catch (error: CancellationException) {
                    throw error
                } catch (error: Exception) {
                    smartStatus = "读取失败：${error.message}"
                }
                result.success(buildSmartPrediction())
            }
            "setSmartPredictionEnabled" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                SettingsPreferences.setSmartPredictionEnabled(activity, enabled)
                if (enabled && !AssociationManager.isInitialized()) {
                    loadSmartModel()
                } else if (!enabled) {
                    releaseSmartModel()
                }
                result.success(buildSmartPrediction())
            }
            "setSmartPredictionToggle" -> {
                val name = call.argument<String>("name")
                val enabled = call.argument<Boolean>("enabled")
                if (name == null || enabled == null) {
                    result.error("INVALID_ARGUMENT", "name and enabled are required", null)
                    return
                }
                val handled = when (name) {
                    "spaceCommitAssociation" -> {
                        SettingsPreferences.setSpaceCommitAssociationEnabled(activity, enabled)
                        true
                    }
                    "directWordCompletion" -> {
                        SettingsPreferences.setDirectWordCompletionEnabled(activity, enabled)
                        true
                    }
                    "englishNextWord" -> {
                        prefs.edit().putBoolean(EnglishNextWords.PREF_KEY, enabled).apply()
                        true
                    }
                    "incognito" -> {
                        SettingsPreferences.setIncognito(activity, enabled)
                        true
                    }
                    "unlearnRejectedCommit" -> {
                        SettingsPreferences.setUnlearnRejectedCommit(activity, enabled)
                        true
                    }
                    "lockWordOrder" -> {
                        SettingsPreferences.setLockWordOrder(activity, enabled)
                        true
                    }
                    "smartCorrection" -> {
                        KeyboardInputPreferences.read(activity).copy(neighborCorrection = enabled).save(activity)
                        true
                    }
                    else -> false
                }
                if (!handled) {
                    result.error("INVALID_ARGUMENT", "Unknown prediction toggle: $name", null)
                    return
                }
                result.success(buildSmartPrediction())
            }
            "setAssociationSingleMode" -> {
                val single = call.argument<Boolean>("single")
                if (single == null) {
                    result.error("INVALID_ARGUMENT", "single is required", null)
                    return
                }
                SettingsPreferences.setAssociationSingleMode(activity, single)
                result.success(buildSmartPrediction())
            }
            "setLearnedMarkStyle" -> {
                val style = LearnedMarkStyle.entries.firstOrNull {
                    it.name == call.argument<String>("style") || it.id == call.argument<String>("style")
                }
                if (style == null) {
                    result.error("INVALID_ARGUMENT", "Unknown learned mark style", null)
                    return
                }
                SettingsPreferences.setLearnedMarkStyle(activity, style)
                result.success(buildSmartPrediction())
            }
            "pickLearningImportFile" -> {
                val flutterActivity = activity as? FlutterSettingsActivity
                if (flutterActivity == null) {
                    result.error("UNAVAILABLE", "File picker is unavailable", null)
                    return
                }
                flutterActivity.pickOpenDocument { uri ->
                    pendingImportUri = uri
                    result.success(uri != null)
                }
            }
            "exportLearningData" -> {
                val flutterActivity = activity as? FlutterSettingsActivity
                if (flutterActivity == null) {
                    result.error("UNAVAILABLE", "File picker is unavailable", null)
                    return
                }
                flutterActivity.pickCreateDocument("ZIME-personal-learning.json") { uri ->
                    if (uri == null) return@pickCreateDocument
                    runLearningOperation("已导出学习文件") {
                        val data = AssociationManager.learningData(activity).boundedForStorage()
                        AssociationManager.saveUserData()
                        val output = checkNotNull(activity.contentResolver.openOutputStream(uri)) { "无法写入所选位置" }
                        output.bufferedWriter().use { it.write(data.encodeForEditing()) }
                    }
                }
                result.success(buildSmartPrediction())
            }
            "importLearningData" -> {
                val uri = pendingImportUri
                pendingImportUri = null
                if (uri == null) {
                    result.error("NO_FILE", "没有选择文件", null)
                    return
                }
                val merge = call.argument<Boolean>("merge") ?: false
                runLearningOperation(if (merge) "已新增导入" else "已导入并替换") {
                    val input = checkNotNull(activity.contentResolver.openInputStream(uri)) { "无法读取所选文件" }
                    val bytes = input.use { stream ->
                        val output = java.io.ByteArrayOutputStream()
                        val buffer = ByteArray(8192)
                        while (true) {
                            val count = stream.read(buffer)
                            if (count < 0) break
                            require(output.size() + count <= com.kingzcheung.xime.association.PersonalLearningData.MAX_BYTES) { "学习文件超过 32 MB" }
                            output.write(buffer, 0, count)
                        }
                        output.toByteArray()
                    }
                    require(bytes.size <= com.kingzcheung.xime.association.PersonalLearningData.MAX_BYTES) { "学习文件超过 32 MB" }
                    val learning = try {
                        com.kingzcheung.xime.association.PersonalLearningData.decode(bytes.toString(Charsets.UTF_8))
                    } catch (_: org.json.JSONException) {
                        null
                    } catch (_: com.kingzcheung.xime.association.NotLearningFileException) {
                        null
                    }
                    if (learning != null) {
                        AssociationManager.importLearningData(activity, learning, merge)
                        return@runLearningOperation
                    }
                    val text = com.kingzcheung.xime.association.PersonalLearningData.textOf(bytes)
                        ?: throw IllegalArgumentException("这不是学习文件，也不是文字文件。词库请在「词库」页的「导入词库」导入")
                    val corpus = com.kingzcheung.xime.association.PersonalLearningData.fromText(
                        text,
                        AssociationManager.importLexicon(activity),
                    )
                    val learned = corpus.uniqueSequences + corpus.continuations.size
                    require(learned > 0) { "文件里没有能学的文字" }
                    AssociationManager.importLearningData(activity, corpus, merge = true)
                    operationNote = "已从文字学到 $learned 组搭配" + if (merge) "" else "（文字文件只新增，没有替换）"
                }
                result.success(buildSmartPrediction())
            }
            "setGestureChoice" -> {
                val name = call.argument<String>("name")
                val value = call.argument<String>("value")
                if (name == null || value == null) {
                    result.error("INVALID_ARGUMENT", "name and value are required", null)
                    return
                }
                val before = KeyboardInputPreferences.read(activity)
                val next = when (name) {
                    "reverseSymbolSwipe" -> before.copy(reverseSymbolSwipe = value == "same")
                    "spaceHold" -> SpaceHoldAction.entries.firstOrNull { it.name == value }
                        ?.let { CursorChoices.withSpaceHold(before, it) }
                    "keyboardSwipe" -> CursorChoices.withKeyboardSwipe(before, value == "on")
                    else -> null
                }
                if (next == null) {
                    result.error("INVALID_ARGUMENT", "Unknown gesture choice: $name=$value", null)
                    return
                }
                next.save(activity)
                result.success(buildGestureSettings())
            }
            "getKeyboardHeightPreset" -> {
                val preset = keyboardHeightPresetName(activity)
                result.success(mapOf("preset" to preset))
            }
            "setKeyboardHeightPreset" -> {
                val preset = call.argument<String>("preset")
                val ratio = when (preset) {
                    "compact" -> 0.88f
                    "comfortable" -> 1.12f
                    else -> 1.0f
                }
                val defaultHeight = com.kingzcheung.xime.settings.KeyboardHeightProfiles.defaultFixed(activity, false)
                val height = (defaultHeight * ratio).let { kotlin.math.round(it).toInt() }.coerceIn(
                    com.kingzcheung.xime.settings.KeyboardHeightProfiles.fixedBounds(activity, false))
                com.kingzcheung.xime.settings.KeyboardHeightProfiles.save(
                    activity, floating = false, landscape = false,
                    heightDp = height, hostHeightDp = activity.resources.configuration.screenHeightDp)
                result.success(mapOf("preset" to (preset ?: "standard")))
            }
            "getKeyEffectSettings" -> scope.launch {
                cachedPerfSource = withContext(Dispatchers.IO) {
                    runCatching { PerformanceCosts.source(activity) }.getOrNull()
                }
                result.success(buildKeyEffectSettings())
            }
            "setKeyEffectToggle" -> {
                val name = call.argument<String>("name")
                val enabled = call.argument<Boolean>("enabled")
                if (name == null || enabled == null) {
                    result.error("INVALID_ARGUMENT", "name and enabled are required", null)
                    return
                }
                when (name) {
                    "soundEnabled" -> SettingsPreferences.setSoundEnabled(activity, enabled)
                    "hapticOnKeyUp" -> SettingsPreferences.setHapticOnKeyUp(activity, enabled)
                    "showPressBubble" -> SettingsPreferences.setShowPressBubble(activity, enabled)
                    "keyAnimationEnabled" -> KeyEffectPreferences.setAnimationEnabled(prefs, enabled)
                    "gapLightEnabled" -> KeyGapLightPreferences.setEnabled(prefs, enabled)
                    "candidateMotionEnabled" -> KeyEffectPreferences.setCandidateMotionEnabled(prefs, enabled)
                    "keySoundCapturable" -> prefs.edit().putBoolean(FeedbackManager.KEY_SOUND_CAPTURABLE, enabled).apply()
                    "gapTyping" -> KeyGapLightPreferences.setEvent(prefs, KeyGapLightPreferences.TYPING, enabled)
                    "gapDelete" -> KeyGapLightPreferences.setEvent(prefs, KeyGapLightPreferences.DELETE, enabled)
                    "gapCommit" -> KeyGapLightPreferences.setEvent(prefs, KeyGapLightPreferences.COMMIT, enabled)
                    "gapSwitch" -> KeyGapLightPreferences.setEvent(prefs, KeyGapLightPreferences.SWITCH, enabled)
                    "gapHold" -> KeyGapLightPreferences.setEvent(prefs, KeyGapLightPreferences.HOLD, enabled)
                    "gapSpace" -> KeyGapLightPreferences.setEvent(prefs, KeyGapLightPreferences.SPACE, enabled)
                    "gapVoice" -> KeyGapLightPreferences.setEvent(prefs, KeyGapLightPreferences.VOICE, enabled)
                    else -> {
                        result.error("INVALID_ARGUMENT", "Unknown key effect toggle: $name", null)
                        return
                    }
                }
                result.success(buildKeyEffectSettings())
            }
            "setKeyEffectFaceLight" -> {
                val raw = call.argument<String>("value")
                val light = KeyFaceLight.entries.firstOrNull { it.name == raw }
                if (light == null) {
                    result.error("INVALID_ARGUMENT", "Unknown face light: $raw", null)
                    return
                }
                KeyEffectPreferences.setFaceLight(prefs, light)
                result.success(buildKeyEffectSettings())
            }
            "setKeyEffectNumber" -> {
                val name = call.argument<String>("name")
                val value = call.argument<Number>("value")?.toFloat()
                if (name == null || value == null) {
                    result.error("INVALID_ARGUMENT", "name and value are required", null)
                    return
                }
                if (name == "soundVolume") {
                    SettingsPreferences.setSoundVolume(activity, kotlin.math.round(value).toInt().coerceIn(0, 100))
                } else {
                    val before = KeyGapLightPreferences.read(prefs)
                    val next = when (name) {
                        "gapSpeed" -> before.copy(speed = value)
                        "gapReach" -> before.copy(reach = value)
                        "gapWidth" -> before.copy(widthDp = value)
                        "gapBrightness" -> before.copy(brightness = value)
                        "gapTail" -> before.copy(tail = value)
                        "gapLayers" -> before.copy(layers = kotlin.math.round(value).toInt())
                        else -> null
                    }
                    if (next == null) {
                        result.error("INVALID_ARGUMENT", "Unknown key effect number: $name", null)
                        return
                    }
                    KeyGapLightPreferences.save(prefs, next)
                }
                result.success(buildKeyEffectSettings())
            }
            "setKeyEffectChoice" -> {
                val name = call.argument<String>("name")
                val value = call.argument<String>("value")
                if (name == null || value == null) {
                    result.error("INVALID_ARGUMENT", "name and value are required", null)
                    return
                }
                when (name) {
                    "soundStyle" -> {
                        if (value != "mahjong" && value != "default") {
                            result.error("INVALID_ARGUMENT", "Unknown sound style: $value", null)
                            return
                        }
                        prefs.edit().putString(FeedbackManager.KEY_SOUND_STYLE, value).apply()
                    }
                    "gapStyle" -> {
                        val style = KeyGapLightStyle.entries.firstOrNull { it.id == value }
                        if (style == null) {
                            result.error("INVALID_ARGUMENT", "Unknown gap light style: $value", null)
                            return
                        }
                        KeyGapLightPreferences.save(prefs, KeyGapLightPreferences.read(prefs).copy(style = style))
                    }
                    "hapticMode" -> {
                        if (value !in setOf("following_system", "enabled", "disabled")) {
                            result.error("INVALID_ARGUMENT", "Unknown haptic mode: $value", null)
                            return
                        }
                        SettingsPreferences.setHapticMode(activity, value)
                    }
                    else -> {
                        result.error("INVALID_ARGUMENT", "Unknown key effect choice: $name", null)
                        return
                    }
                }
                result.success(buildKeyEffectSettings())
            }
            "setKeyEffectVibrationStrength" -> {
                val target = call.argument<String>("target")
                val level = call.argument<Number>("level")?.toInt()
                if ((target != "press" && target != "longPress") || level == null) {
                    result.error("INVALID_ARGUMENT", "target and level are required", null)
                    return
                }
                val (hasAmplitude, primitives) = keyEffectVibrationCapabilities()
                val (duration, amplitude) = VibrationStrength.values(
                    level.coerceIn(0, VibrationStrength.LEVELS.last),
                    primitives,
                    hasAmplitude,
                )
                if (target == "press") {
                    SettingsPreferences.setVibrationPressDuration(activity, duration)
                    SettingsPreferences.setVibrationPressAmplitude(activity, amplitude)
                } else {
                    SettingsPreferences.setVibrationLongPressDuration(activity, duration)
                    SettingsPreferences.setVibrationLongPressAmplitude(activity, amplitude)
                }
                result.success(buildKeyEffectSettings())
                previewKeyEffectHaptic(longPress = target == "longPress")
            }
            "previewKeyEffectHaptic" -> {
                val longPress = call.argument<Boolean>("longPress") ?: false
                val keyUp = call.argument<Boolean>("keyUp") ?: false
                previewKeyEffectHaptic(longPress, keyUp)
                result.success(null)
            }
            "getCandidateSettings" -> result.success(buildCandidateSettings())
            "setCandidateToggle" -> {
                val name = call.argument<String>("name")
                val enabled = call.argument<Boolean>("enabled")
                if (name == null || enabled == null) {
                    result.error("INVALID_ARGUMENT", "name and enabled are required", null)
                    return
                }
                when (name) {
                    "showPreeditPreview" -> SettingsPreferences.setShowPreeditPreview(activity, enabled)
                    "preeditLineCorrected" -> SettingsPreferences.setPreeditLineCorrected(activity, enabled)
                    "preeditTones" -> SettingsPreferences.setPreeditTones(activity, enabled)
                    "doublePinyinExpand" -> {
                        SpellingPatches.setDoublePinyinRawPreedit(activity, !enabled)
                        scope.launch(Dispatchers.IO) { runCatching { SpellingPatches.apply(activity) } }
                    }
                    "showCorrectionMarks" -> SettingsPreferences.setShowCorrectionMarks(activity, enabled)
                    "emphasizeSelected" -> SettingsPreferences.setEmphasizeSelectedCandidate(activity, enabled)
                    "wideCandidateSpacing" -> SettingsPreferences.setWideCandidateSpacing(activity, enabled)
                    "sentenceDragEdit" -> SettingsPreferences.setSentenceDragEdit(activity, enabled)
                    "showCandidateCancel" -> SettingsPreferences.setShowCandidateCancelButton(activity, enabled)
                    "associationCancelCross" -> SettingsPreferences.setAssociationCancelCross(activity, enabled)
                    "handwritingWubiHints" -> prefs.edit()
                        .putBoolean(SettingsPreferences.KEY_HANDWRITING_WUBI_HINTS, enabled).apply()
                    "swipeExpand" -> {
                        if (!enabled && SettingsPreferences.candidateRightKey(activity) != CandidateRightKey.EXPAND) {
                            result.error("LOCKED", "swipe expand is locked by right key", null)
                            return
                        }
                        SettingsPreferences.setCandidateSwipeExpand(activity, enabled)
                    }
                    else -> {
                        result.error("INVALID_ARGUMENT", "Unknown candidate toggle: $name", null)
                        return
                    }
                }
                result.success(buildCandidateSettings())
            }
            "setCandidateChoice" -> {
                val name = call.argument<String>("name")
                val value = call.argument<String>("value")
                if (name == null || value == null) {
                    result.error("INVALID_ARGUMENT", "name and value are required", null)
                    return
                }
                when (name) {
                    "inputTextLocation" -> {
                        if (value != SettingsPreferences.INPUT_TEXT_INPUT_BOX &&
                            value != SettingsPreferences.INPUT_TEXT_CANDIDATE_BAR
                        ) {
                            result.error("INVALID_ARGUMENT", "Unknown input text location: $value", null)
                            return
                        }
                        SettingsPreferences.setInputTextLocation(activity, value)
                    }
                    "preeditStyle" -> {
                        if (value !in SettingsPreferences.PREEDIT_STYLES) {
                            result.error("INVALID_ARGUMENT", "Unknown preedit style: $value", null)
                            return
                        }
                        SettingsPreferences.setPreeditStyle(activity, value)
                    }
                    "preeditAlign" -> {
                        if (value !in SettingsPreferences.PREEDIT_ALIGNS) {
                            result.error("INVALID_ARGUMENT", "Unknown preedit align: $value", null)
                            return
                        }
                        SettingsPreferences.setPreeditAlign(activity, value)
                    }
                    "rightKey" -> {
                        val mode = CandidateRightKey.entries.firstOrNull { it.name == value }
                        if (mode == null) {
                            result.error("INVALID_ARGUMENT", "Unknown candidate right key: $value", null)
                            return
                        }
                        SettingsPreferences.setCandidateRightKey(activity, mode)
                    }
                    "commentMode" -> {
                        val mode = CandidateCommentMode.entries.firstOrNull { it.name == value }
                        if (mode == null) {
                            result.error("INVALID_ARGUMENT", "Unknown candidate comment mode: $value", null)
                            return
                        }
                        SettingsPreferences.setCandidateCommentMode(activity, mode)
                        CandidateGlossary.prepare(activity)
                        AuxCodeComments.prepare(activity)
                    }
                    else -> {
                        result.error("INVALID_ARGUMENT", "Unknown candidate choice: $name", null)
                        return
                    }
                }
                result.success(buildCandidateSettings())
            }
            "setCandidateCommentContent" -> {
                val raw = call.argument<String>("content")
                val content = CandidateCommentContent.entries.firstOrNull { it.name == raw }
                if (content == null) {
                    result.error("INVALID_ARGUMENT", "Unknown candidate comment content: $raw", null)
                    return
                }
                val previous = SettingsPreferences.candidateCommentContent(activity)
                if (content == CandidateCommentContent.GLOSS && previous != content) {
                    startGlossDictionaryDownload()
                }
                if ((content == CandidateCommentContent.GLOSS || content == CandidateCommentContent.AUX_CODE) &&
                    SettingsPreferences.candidateCommentMode(activity) == CandidateCommentMode.AUTO
                ) {
                    SettingsPreferences.setCandidateCommentMode(activity, CandidateCommentMode.SHOW)
                }
                SettingsPreferences.setCandidateCommentContent(activity, content)
                CandidateGlossary.prepare(activity)
                AuxCodeComments.prepare(activity)
                result.success(buildCandidateSettings())
            }
            "setCandidateNumber" -> {
                val name = call.argument<String>("name")
                val value = call.argument<Number>("value")?.toFloat()
                if (name == null || value == null) {
                    result.error("INVALID_ARGUMENT", "name and value are required", null)
                    return
                }
                when (name) {
                    "preeditBubbleOpacity" -> SettingsPreferences.setPreeditBubbleOpacity(activity, value)
                    "candidateTextSize" -> SettingsPreferences.setCandidateTextSize(
                        activity, kotlin.math.round(value).toInt().coerceIn(12, 44))
                    "pageSize" -> SettingsPreferences.setPageSize(
                        activity, kotlin.math.round(value).toInt().coerceIn(20, 50))
                    "pullThresholdDp" -> SettingsPreferences.setCandidatePullThresholdDp(activity, value)
                    else -> {
                        result.error("INVALID_ARGUMENT", "Unknown candidate number: $name", null)
                        return
                    }
                }
                result.success(buildCandidateSettings())
            }
            "downloadGlossDictionary" -> {
                startGlossDictionaryDownload()
                result.success(buildCandidateSettings())
            }
            "getHardwareKeyboardSettings" -> result.success(buildHardwareKeyboardSettings())
            "setHardwareKeyboardToggle" -> {
                val name = call.argument<String>("name")
                val enabled = call.argument<Boolean>("enabled")
                if (name == null || enabled == null) {
                    result.error("INVALID_ARGUMENT", "name and enabled are required", null)
                    return
                }
                try {
                    HardwareKeyboardPreferences.set(activity, name, enabled)
                } catch (error: IllegalArgumentException) {
                    result.error("INVALID_ARGUMENT", "Unknown hardware keyboard toggle: $name", null)
                    return
                }
                result.success(buildHardwareKeyboardSettings())
            }
            "setHardwareKeyboardArrowKeys" -> {
                val raw = call.argument<String>("value")
                val mode = HardwareArrowKeys.entries.firstOrNull { it.key == raw || it.name == raw }
                if (mode == null) {
                    result.error("INVALID_ARGUMENT", "Unknown arrow keys mode: $raw", null)
                    return
                }
                HardwareKeyboardPreferences.setArrowKeys(activity, mode)
                result.success(buildHardwareKeyboardSettings())
            }
            "setHardwareKeyboardCandidateMode" -> {
                val raw = call.argument<String>("value")
                val mode = HardwareCandidateMode.entries.firstOrNull { it.key == raw || it.name == raw }
                if (mode == null) {
                    result.error("INVALID_ARGUMENT", "Unknown candidate mode: $raw", null)
                    return
                }
                HardwareKeyboardPreferences.setCandidateMode(activity, mode)
                result.success(buildHardwareKeyboardSettings())
            }
            "setHardwareKeyboardFixedEdge" -> {
                val raw = call.argument<String>("value")
                val edge = if (raw == null || raw == "free") null else HardwareToolbarEdge.fromKey(raw)
                if (raw != null && raw != "free" && edge == null) {
                    result.error("INVALID_ARGUMENT", "Unknown toolbar edge: $raw", null)
                    return
                }
                HardwareKeyboardPreferences.setFixedEdge(activity, edge)
                result.success(buildHardwareKeyboardSettings())
            }
            "setHardwareKeyboardSymbols" -> {
                val symbols = call.argument<List<String>>("symbols")
                if (symbols == null) {
                    result.error("INVALID_ARGUMENT", "symbols is required", null)
                    return
                }
                HardwareKeyboardPreferences.setToolbarSymbols(activity, symbols)
                result.success(buildHardwareKeyboardSettings())
            }
            "setHardwareKeyboardPassthrough" -> {
                val packageName = call.argument<String>("packageName")
                val enabled = call.argument<Boolean>("enabled")
                if (packageName.isNullOrBlank() || enabled == null) {
                    result.error("INVALID_ARGUMENT", "packageName and enabled are required", null)
                    return
                }
                HardwareKeyboardPreferences.setPassthroughApp(activity, packageName, enabled)
                result.success(buildHardwareKeyboardSettings())
            }
            "setEnglishLongPressGroup" -> {
                val group = EnglishLongPressGroup.entries.firstOrNull { it.name == call.argument<String>("group") }
                val checked = call.argument<Boolean>("checked")
                if (group == null || checked == null) {
                    result.error("INVALID_ARGUMENT", "group and checked are required", null)
                    return
                }
                val before = KeyboardInputPreferences.read(activity)
                val groups = if (checked) before.englishLongPress + group else before.englishLongPress - group
                before.copy(englishLongPress = groups).save(activity)
                KeysConfigHelper.setEnglishLongPress(groups)
                result.success(buildGestureSettings())
            }
            "setKeyboardLayoutToggle" -> {
                val name = call.argument<String>("name")
                val enabled = call.argument<Boolean>("enabled")
                if (name == null || enabled == null) {
                    result.error("INVALID_ARGUMENT", "name and enabled are required", null)
                    return
                }
                val handled = when (name) {
                    "orientationLayouts" -> { OrientationLayouts.setEnabled(activity, enabled); true }
                    "punctuationCandidate" -> { SettingsPreferences.setPunctuationCommitsCandidateEnabled(activity, enabled); true }
                    "pairedSymbols" -> { SettingsPreferences.setPairedSymbolsEnabled(activity, enabled); true }
                    "digitSmartPunctuation" -> { SettingsPreferences.setDigitSmartPunctuationEnabled(activity, enabled); true }
                    "emojiReturn" -> { SettingsPreferences.setEmojiReturnAfterPickEnabled(activity, enabled); true }
                    "enterSends" -> { SettingsPreferences.setEnterSendsEnabled(activity, enabled); true }
                    "splitKeyboard" -> { SettingsPreferences.setSplitKeyboardEnabled(activity, enabled); true }
                    "splitRightG" -> { SettingsPreferences.setSplitRightGEnabled(activity, enabled); true }
                    "fillBlankAreas" -> { SettingsPreferences.setKeyboardBlankFilled(activity, enabled); true }
                    "wideKeys" -> { SettingsPreferences.setWideKeysEnabled(activity, enabled); true }
                    "evenMergedKeys" -> { SettingsPreferences.setEvenMergedKeysEnabled(activity, enabled); true }
                    "zhuyinAligned" -> {
                        prefs.edit().putBoolean(ZhuyinKeys.ALIGNED_LAYOUT_KEY, enabled).apply(); true
                    }
                    "autoNumberKeyboard" -> { SettingsPreferences.setAutoNumberKeyboardEnabled(activity, enabled); true }
                    "keyboardPageMemory" -> { SettingsPreferences.setKeyboardPageMemoryEnabled(activity, enabled); true }
                    "numberRow" -> { SettingsPreferences.setNumberRowEnabled(activity, enabled); true }
                    "numberRowFullHeight" -> { SettingsPreferences.setNumberRowFullHeight(activity, enabled); true }
                    "digitPhrases" -> { DigitPhrases.setEnabled(activity, enabled); true }
                    "englishPhrases" -> { EnglishPhrases.setEnabled(activity, enabled); true }
                    "numberHistory" -> { NumberHistory.setEnabled(activity, enabled); true }
                    else -> false
                }
                if (!handled) {
                    result.error("INVALID_ARGUMENT", "Unknown keyboard layout toggle: $name", null)
                    return
                }
                result.success(null)
            }
            "setNumberPadTop789" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                SettingsPreferences.setNumberPadTop789(activity, enabled)
                result.success(null)
            }
            "openLayoutTool" -> {
                when (val tool = call.argument<String>("tool")) {
                    "custom_layout" ->
                        activity.startActivity(Intent(activity, CustomLayoutActivity::class.java))
                    "key_editor" -> openKeyEditor(activity)
                    "number_side_symbols" -> openSideSymbolEditor(activity, SideSymbolTarget.NUMBER)
                    "number_row_symbols" -> openSideSymbolEditor(activity, SideSymbolTarget.NUMBER_ROW)
                    else -> {
                        result.error("INVALID_ARGUMENT", "Unknown layout tool: $tool", null)
                        return
                    }
                }
                result.success(null)
            }
            "allowMeteredModelDownload" -> {
                DefaultModelInstaller.allowMeteredDownload(activity)
                result.success(null)
            }
            "startAppUpdate" -> {
                val state = AppUpdater.state.value
                val release = when (state) {
                    is AppUpdateState.Available -> state.release
                    is AppUpdateState.Failed -> state.release
                    else -> null
                }
                if (release == null) {
                    result.error("UNAVAILABLE", "No pending update available", null)
                    return
                }
                if (release.asset == null) {
                    openUri(release.pageUrl)
                } else {
                    AppUpdater.clearSkip(activity)
                    AppUpdater.download(activity, release)
                }
                result.success(null)
            }
            "openUpdatePage" -> {
                val release = pendingUpdate(AppUpdater.state.value)
                if (release == null) {
                    result.error("UNAVAILABLE", "No pending update available", null)
                    return
                }
                openUri(release.pageUrl)
                result.success(null)
            }
            "skipAppUpdate" -> {
                val release = pendingUpdate(AppUpdater.state.value)
                if (release == null) {
                    result.error("UNAVAILABLE", "No pending update available", null)
                    return
                }
                AppUpdater.skip(activity, release.version)
                result.success(null)
            }
            "dismissReleaseNotesPrompt" -> {
                ReleaseNotes.markSeen(activity)
                releaseNotesPrompt = false
                notifyOverviewChanged()
                result.success(null)
            }
            "getReleaseNotes" -> result.success(buildReleaseNotes())
            "setReleaseNotesPromptEnabled" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("INVALID_ARGUMENT", "enabled is required", null)
                    return
                }
                ReleaseNotes.setPromptEnabled(activity, enabled)
                releaseNotesPrompt = ReleaseNotes.shouldPromptNow(activity)
                notifyOverviewChanged()
                result.success(null)
            }
            "markReleaseNotesSeen" -> {
                ReleaseNotes.markSeen(activity)
                releaseNotesPrompt = false
                notifyOverviewChanged()
                result.success(null)
            }
            "openReleasePage" -> {
                openUri(AppUpdateCatalog.releasesPage(DownloadMirrors.prefersDomestic(activity)))
                result.success(null)
            }
            "openExternalUrl" -> {
                val url = call.argument<String>("url")
                val uri = url?.let { runCatching { Uri.parse(it) }.getOrNull() }
                if (uri == null || uri.scheme !in setOf("http", "https") || uri.host.isNullOrEmpty()) {
                    result.error("INVALID_ARGUMENT", "Invalid external url", null)
                    return
                }
                val opened = try {
                    activity.startActivity(Intent(Intent.ACTION_VIEW, uri))
                    true
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (_: Exception) {
                    false
                }
                if (opened) result.success(null)
                else result.error("OPEN_FAILED", "无法打开链接", null)
            }
            "openNativeRoute" -> {
                val route = call.argument<String>("route")
                if (route == null || route !in ALLOWED_ROUTES) {
                    result.error("INVALID_ROUTE", "Unknown settings route: $route", null)
                    return
                }
                activity.startActivity(
                    Intent(activity, MainActivity::class.java)
                        .putExtra("open_fragment", route)
                        .putExtra(MainActivity.EXTRA_FROM_FLUTTER_SETTINGS, true)
                        .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
                )
                result.success(null)
            }
            "openSystemAction" -> {
                when (call.argument<String>("action")) {
                    "input_method_settings" ->
                        activity.startActivity(Intent(Settings.ACTION_INPUT_METHOD_SETTINGS))
                    "input_method_picker" -> {
                        val imm = activity.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
                        if (imm == null) {
                            result.error("UNAVAILABLE", "InputMethodManager unavailable", null)
                            return
                        }
                        imm.showInputMethodPicker()
                    }
                    "locale_settings" ->
                        activity.startActivity(Intent(Settings.ACTION_LOCALE_SETTINGS))
                    else -> {
                        result.error("INVALID_ACTION", "Unknown system action", null)
                        return
                    }
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun ensureClipboardSyncServices() {
        runCatching { WindowsDevices.initialize(activity) }
        runCatching { DeviceHost.initialize(activity) }
        runCatching { ClipboardRelayChannel.initialize(activity) }
    }

    private fun localSendPeerFrom(call: MethodCall): LocalSendPeer? {
        val fingerprint = call.argument<String>("fingerprint").orEmpty()
        val ip = call.argument<String>("ip").orEmpty()
        val port = call.argument<Number>("port")?.toInt() ?: 0
        if (fingerprint.isEmpty() || ip.isEmpty() || port <= 0) return null
        return LocalSendPeer(
            fingerprint = fingerprint,
            alias = call.argument<String>("alias")?.takeIf { it.isNotBlank() } ?: ip,
            ip = ip,
            port = port,
            protocolName = call.argument<String>("protocolName") ?: "http",
            deviceModel = call.argument<String>("deviceModel").orEmpty(),
            deviceType = call.argument<String>("deviceType").orEmpty(),
            lastSeenMs = System.currentTimeMillis(),
        )
    }

    private suspend fun buildClipboardSyncSettings(): Map<String, Any?> = withContext(Dispatchers.IO) {
        ensureClipboardSyncServices()
        val historyManager = HistoryClipboardManager.getInstance(activity)
        val limits = runCatching { historyManager.historyLimits() }.getOrNull()
            ?: ClipboardHistoryLimits(
                ClipboardRetention.DEFAULT_COUNT,
                ClipboardRetention.DEFAULT_DAYS,
            )
        fun windowsPeer(peer: WindowsPeer): Map<String, Any?> = mapOf(
            "id" to peer.id,
            "name" to peer.name,
            "origin" to peer.origin,
        )

        val endpoint = runCatching { LanUserDbSync.configuredEndpoint(activity) }.getOrNull()
        val deviceId = LanUserDbSync.deviceId(activity)
        val peerCount = runCatching { TypingStats.syncedPeerCount(activity) }.getOrDefault(0)
        val syncPluginId = SettingsPreferences.getClipboardSyncPluginId(activity)
        val syncEnabled = SettingsPreferences.isClipboardSyncEnabled(activity)
        val windowsEnabled = syncEnabled && syncPluginId == WindowsDevices.ID
        val account = runCatching { WebDav.config(activity) }.getOrNull()
        val accountReady = account != null &&
            account.configured &&
            account.user.isNotBlank() &&
            account.password.isNotEmpty()
        val accountHost = account?.url.orEmpty().let { url ->
            runCatching { Uri.parse(url).host }.getOrNull()?.takeIf { it.isNotBlank() } ?: url
        }
        val installedPlugins = runCatching { ExtensionManager.getAllInstalledPlugins() }
            .getOrDefault(emptyList())
        val clipboardPlugins = installedPlugins.filter { it.category == PluginCategory.CLIPBOARD_SYNC }
        val availablePlugins = runCatching { ExtensionManager.getEnabledClipboardSyncPlugins(activity) }
            .getOrDefault(emptyList())
        val activePluginId = availablePlugins.firstOrNull { it.first == syncPluginId }?.first
            ?: availablePlugins.firstOrNull()?.first.orEmpty()
        val confirmation = WindowsDevices.confirmation.value

        mapOf(
            "history" to mapOf(
                "enabled" to SettingsPreferences.isClipboardHistoryEnabled(activity),
                "maxCount" to limits.maxCount,
                "keepDays" to limits.keepDays,
                "countOptions" to ClipboardRetention.COUNT_OPTIONS,
                "dayOptions" to ClipboardRetention.DAY_OPTIONS,
                "unpinnedTextCount" to historyManager.unpinnedCount.value.coerceAtLeast(0),
            ),
            "lan" to mapOf(
                "connectionState" to LanUserDbSync.connectionState.value.name,
                "endpoint" to endpoint?.first,
                "syncing" to LanUserDbSync.syncing.value,
                "status" to LanUserDbSync.status.value,
                "lastSyncOk" to LanUserDbSync.lastSyncOk.value,
                "isHub" to LanUserDbSync.isHub(activity),
                "lastHubName" to LanUserDbSync.lastHubName(activity),
                "peerCount" to peerCount,
                "deviceId" to deviceId,
                "windowsEnabled" to windowsEnabled,
                "windowsStatus" to WindowsDevices.status.value,
                "nearbyDevices" to WindowsDevices.nearby.value.map(::windowsPeer),
                "paired" to WindowsDevices.paired.value?.let(::windowsPeer),
                "saved" to WindowsDevices.saved.value.map(::windowsPeer),
                "reachable" to WindowsDevices.reachable.value,
                "failureHint" to WindowsDevices.failureHint.value,
                "confirmation" to confirmation?.let {
                    mapOf(
                        "requestId" to it.requestId,
                        "computerName" to it.computerName,
                        "code" to it.code,
                        "ready" to it.ready,
                    )
                },
            ),
            "localSend" to mapOf(
                "running" to LocalSendService.isRunning.value,
                "status" to LocalSendService.status.value,
                "peers" to LocalSendService.peers.value.map { peer ->
                    mapOf(
                        "fingerprint" to peer.fingerprint,
                        "alias" to peer.alias,
                        "ip" to peer.ip,
                        "port" to peer.port,
                        "protocolName" to peer.protocolName,
                        "deviceModel" to peer.deviceModel,
                        "deviceType" to peer.deviceType,
                    )
                },
                "lastEvent" to LocalSendService.lastEvent.value,
                "alias" to LocalSendService.alias(),
            ),
            "deviceHost" to mapOf(
                "enabled" to DeviceHost.enabled.value,
                "devices" to DeviceHost.devices.value.map { device ->
                    mapOf("deviceId" to device.deviceId, "name" to device.name)
                },
                "offer" to DeviceHost.offer.value,
                "status" to DeviceHost.status.value,
                "deviceName" to runCatching { DeviceHost.deviceName() }.getOrDefault("Android"),
            ),
            "relay" to mapOf(
                "enabled" to ClipboardRelayChannel.enabled.value,
                "configured" to ClipboardRelayChannel.configured.value,
                "status" to ClipboardRelayChannel.status.value,
                "failed" to ClipboardRelayChannel.failed.value,
                "accountReady" to accountReady,
                "accountUser" to account?.user.orEmpty(),
                "accountHost" to accountHost,
            ),
            "advanced" to mapOf(
                "syncEnabled" to syncEnabled,
                "plugins" to clipboardPlugins.map {
                    mapOf(
                        "id" to it.id,
                        "name" to it.name,
                        "description" to it.description,
                    )
                },
                "selectedPluginId" to syncPluginId,
                "activePluginId" to activePluginId,
                "pullIntervalSeconds" to SettingsPreferences.getClipboardSyncPullIntervalS(activity),
                "pullIntervalChoices" to PULL_INTERVAL_CHOICES_S.toList(),
                "keepPulling" to SettingsPreferences.isClipboardSyncKeepPulling(activity),
                "webdavConfigured" to runCatching { WebDav.isConfigured(activity) }.getOrDefault(false),
            ),
        )
    }

    private fun buildOverview(): Map<String, Any?> {
        val status = readMainEntryStatus(activity)
        val lanEndpoint = LanUserDbSync.configuredEndpoint(activity)
        val lanConnState = LanUserDbSync.connectionState.value
        val lanSyncing = LanUserDbSync.syncing.value
        val syncBadge = when {
            lanSyncing -> "同步中"
            lanConnState == LanUserDbSync.ConnectionState.ONLINE -> "已连接"
            lanEndpoint != null -> "已配对"
            else -> "未连接"
        }
        val syncHost = lanEndpoint?.first
            ?.removePrefix("http://")
            ?.removePrefix("https://")
            ?.trimEnd('/')
        val darkMode = when (SettingsPreferences.getDarkMode(activity)) {
            0 -> "light"
            1 -> "dark"
            else -> "system"
        }
        val sentenceModel = SentenceModelGuarantee.status.value
        return mapOf(
            "imeEnabled" to status.imeEnabled,
            "imeSelected" to status.imeSelected,
            "keyboardConnected" to status.keyboardConnected,
            "themeName" to status.themeName,
            "sttEnabled" to status.sttEnabled,
            "typingStatsEnabled" to TypingStats.isEnabled(activity),
            "darkMode" to darkMode,
            "syncBadge" to syncBadge,
            "syncHost" to syncHost,
            "appLanguageSupported" to AppLanguages.supported,
            "appLanguage" to AppLanguages.current(activity).name,
            "sentenceModelNotice" to SentenceModelGuarantee.noticeText(sentenceModel),
            "sentenceModelDownloading" to (sentenceModel is SentenceModelGuarantee.Status.Downloading),
            "waitingModelBytes" to DefaultModelInstaller.waitingForWifiBytes.value,
            "appVersion" to BuildConfig.VERSION_NAME,
            "updateNotice" to buildUpdateNotice(),
            "releaseNotesPrompt" to releaseNotesPrompt,
            "handwriting" to buildHandwriting(),
            "keyboardLayout" to buildKeyboardLayout(),
        )
    }

    private fun buildAboutSettings(): Map<String, Any?> = mapOf(
        "versionName" to BuildConfig.VERSION_NAME,
        "versionCode" to BuildConfig.VERSION_CODE,
        "gitHash" to BuildConfig.GIT_HASH,
        "deviceId" to LanUserDbSync.deviceId(activity),
        "androidVersion" to AndroidPlatform.versionLabel,
        "deviceModel" to AndroidPlatform.deviceLabel,
        "update" to buildAppUpdateInfo(),
    )

    private fun buildAppUpdateInfo(): Map<String, Any?>? {
        if (!AppUpdater.supported) return null
        val state = AppUpdater.state.value
        val release = when (state) {
            is AppUpdateState.Available -> state.release
            is AppUpdateState.Downloading -> state.release
            is AppUpdateState.ReadyToInstall -> state.release
            is AppUpdateState.Failed -> state.release
            else -> null
        }
        val stateName = when (state) {
            AppUpdateState.Idle -> "idle"
            AppUpdateState.Checking -> "checking"
            is AppUpdateState.UpToDate -> "upToDate"
            is AppUpdateState.Available -> "available"
            is AppUpdateState.Downloading -> "downloading"
            is AppUpdateState.ReadyToInstall -> "ready"
            is AppUpdateState.Failed -> "failed"
        }
        return mapOf(
            "state" to stateName,
            "autoCheck" to AppUpdater.isAutoCheckEnabled(activity),
            "currentVersion" to BuildConfig.VERSION_NAME,
            "latest" to (state as? AppUpdateState.UpToDate)?.latest,
            "releaseVersion" to release?.version,
            "downloaded" to ((state as? AppUpdateState.Downloading)?.downloaded ?: 0L),
            "total" to ((state as? AppUpdateState.Downloading)?.total ?: 0L),
            "hasAsset" to (release?.asset != null),
            "pageUrl" to release?.pageUrl,
            "message" to (state as? AppUpdateState.Failed)?.message,
        )
    }

    private fun buildThemeSettings(): Map<String, Any?> {
        val offered = KeyboardThemes.themes.filter { it.id in OFFERED_THEMES }
        val savedId = SettingsPreferences.getKeyboardTheme(activity)
        val currentId = offered.firstOrNull { it.id == savedId }?.id
            ?: offered.firstOrNull()?.id
            ?: RheinmetallTheme.ID
        return mapOf(
            "currentThemeId" to currentId,
            "darkMode" to SettingsPreferences.getDarkMode(activity),
            "themes" to offered.map { scheme ->
                mapOf(
                    "id" to scheme.id,
                    "name" to scheme.name,
                    "isDynamic" to scheme.isDynamic,
                    "light" to buildThemePalette(scheme.id, false),
                    "dark" to buildThemePalette(scheme.id, true),
                )
            },
        )
    }

    private fun buildThemePalette(themeId: String, dark: Boolean): Map<String, Long> {
        val palette = resolveKeyboardPalette(themeId, dark)
        fun color(c: androidx.compose.ui.graphics.Color): Long =
            c.toArgb().toLong() and 0xFFFFFFFFL
        return mapOf(
            "background" to color(palette.background),
            "key" to color(palette.key),
            "special" to color(palette.function),
            "enter" to color(palette.enter),
            "accent" to color(palette.accent),
            "keyText" to color(palette.text),
            "candidateBg" to color(KeyboardThemes.getCandidateBarBackgroundColor(themeId, dark)),
            "candidateText" to color(palette.candidateText),
            "selectedText" to color(palette.selectedText),
            "divider" to color(KeyboardThemes.getDividerColor(themeId, dark)),
        )
    }

    private fun buildHandwriting(): Map<String, Any?> {
        val legacyPause = prefs.getFloat("handwriting_pause_seconds", 0.5f)
        val pause = prefs.getFloat(
            "handwriting_pause_seconds_v2",
            if (legacyPause == 1f) 0.5f else legacyPause,
        )
        val delimiter = FormulaDelimiter.entries.firstOrNull {
            it.name == prefs.getString("handwriting_formula_delimiter", null)
        } ?: FormulaDelimiter.DOLLAR
        val formulaReady = runCatching { FormulaRecognizer.isAvailable(activity) }.getOrDefault(false)
        return mapOf(
            "pauseSeconds" to normalizeHandwritingPause(pause).toDouble(),
            "recognizeWhileWriting" to prefs.getBoolean(
                KeyboardInputPreferences.HANDWRITING_RECOGNIZE_EARLY_KEY, false),
            "penAutoHandwriting" to prefs.getBoolean(
                KeyboardInputPreferences.PEN_AUTO_HANDWRITING_KEY, true),
            "stylusFieldHandwriting" to prefs.getBoolean(
                KeyboardInputPreferences.STYLUS_FIELD_HANDWRITING_KEY, true),
            "penKeyboardInk" to prefs.getBoolean(
                KeyboardInputPreferences.PEN_KEYBOARD_INK_KEY, true),
            "formulaDelimiter" to delimiter.name,
            "formulaReady" to formulaReady,
            "stylusFieldStatus" to stylusFieldStatus(activity),
            "devTools" to (BuildConfig.DEV_TOOLS || BuildConfig.DEBUG),
        )
    }

    private fun planMap(plan: KeyGesturePlan): Map<String, Any?> = mapOf(
        "tap" to plan.tap.label(),
        "up" to plan.up.label(),
        "down" to plan.down.label(),
        "longPress" to plan.longPress.label(),
        "left" to plan.left?.label(),
        "right" to plan.right?.label(),
        "drawnUpper" to plan.drawnUpper,
        "drawnLower" to plan.drawnLower,
    )

    private fun takeSmartToast(): String? {
        val toast = smartToast
        smartToast = null
        return toast
    }

    private fun applySpeechToggle(name: String, enabled: Boolean) {
        when (name) {
            "sttEnabled" -> SettingsPreferences.setSttEnabled(activity, enabled)
            "pillResume" -> SettingsPreferences.setSttPillResume(activity, enabled)
            "bluetoothMic" -> SettingsPreferences.setSttBluetoothMic(activity, enabled)
            "remoteTyping" -> SettingsPreferences.setSttRemoteTyping(activity, enabled)
            "autoPunctuation" -> SettingsPreferences.setSttAutoPunctuation(activity, enabled)
            "punctuationComma" -> SettingsPreferences.setSttPunctuationComma(activity, enabled)
            "punctuationPeriod" -> SettingsPreferences.setSttPunctuationPeriod(activity, enabled)
            "punctuationQuestion" -> SettingsPreferences.setSttPunctuationQuestion(activity, enabled)
            "punctuationTrailing" -> SettingsPreferences.setSttPunctuationTrailing(activity, enabled)
            "pauseSpace" -> SettingsPreferences.setSttPauseSpace(activity, enabled)
            "arabicNumbers" -> SettingsPreferences.setSttArabicNumbers(activity, enabled)
            "corrections" -> SettingsPreferences.setSttCorrections(activity, enabled)
            "debugRecord" -> SettingsPreferences.setSttDebugRecord(activity, enabled)
            else -> error("未知语音开关：$name")
        }
    }

    private fun speechOnlineRoute(context: Context): String {
        val plugins = runCatching { ExtensionManager.getEnabledAsrPlugins(context) }.getOrDefault(emptyList())
        return SettingsPreferences.getSttOnlinePluginId(context)
            .takeIf { id -> plugins.any { it.first == id } }
            ?: OnlineSpeechApi.BUILTIN_ID
    }

    private fun speechRouteReady(context: Context, routeId: String): Boolean {
        val plugin = runCatching { ExtensionManager.getEnabledAsrPlugins(context) }
            .getOrDefault(emptyList())
            .firstOrNull { it.first == routeId }
            ?.second
        return plugin?.let { runCatching { it.isConfigured() }.getOrDefault(false) }
            ?: OnlineSpeechApi.isConfigured(context)
    }

    private fun speechPreferOnline(context: Context, routeId: String): Boolean {
        return if (routeId == OnlineSpeechApi.BUILTIN_ID) {
            OnlineSpeechApi.isActive(context)
        } else {
            !SettingsPreferences.isSttUseLocal(context) && speechRouteReady(context, routeId)
        }
    }

    private fun speechDownloadInfo(state: ModelDownloadState?): Map<String, Any?>? = when (state) {
        is ModelDownloadState.Downloading -> mapOf(
            "state" to "downloading",
            "progress" to state.progress.coerceIn(0f, 1f),
        )
        is ModelDownloadState.Error -> mapOf("state" to "error", "message" to state.message)
        is ModelDownloadState.Complete -> mapOf("state" to "complete", "progress" to 1f)
        else -> null
    }

    private fun runSpeechMutation(result: MethodChannel.Result, block: () -> Unit) {
        scope.launch {
            try {
                block()
                val snapshot = withContext(Dispatchers.IO) { buildSpeechToTextSettings() }
                result.success(snapshot)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (error: Exception) {
                result.error("SPEECH_ERROR", error.message ?: "操作失败，请稍后再试", null)
            }
        }
    }

    private fun buildSpeechToTextSettings(): Map<String, Any?> {
        runCatching { OnlineSpeechApi.migrateFromPlugin(activity) }
        val modelManager = AsrModelManager(activity)
        val downloads = ModelManager.downloadStates.value
        var needsPolling = false
        fun downloadStateFor(id: String): Map<String, Any?>? {
            val info = speechDownloadInfo(downloads[id])
            if (info?.get("state") == "downloading") needsPolling = true
            return info
        }

        val ready = buildSet {
            SpeechModelSelection.primaryIds.forEach { id ->
                if (runCatching { modelManager.selection(id).ready }.getOrDefault(false)) add(id)
            }
            if (runCatching { modelManager.isXasrReady() }.getOrDefault(false)) add(SpeechModelCatalog.XASR)
        }
        val planLanguages = listOf(InputLanguage.CHINESE, InputLanguage.JAPANESE)
        val plans = planLanguages.associateWith { language ->
            runCatching { modelManager.plannedDictation(language) }.getOrNull()
        }
        val refineReady = runCatching { modelManager.isQwen3Ready() }.getOrDefault(false)
        val shownLanguages = InputLanguage.speech.filter { language ->
            when (language) {
                InputLanguage.JAPANESE -> LanguagePreferences.japaneseOn(activity)
                in InputLanguage.senseVoiceOnly -> language in LanguagePreferences.enabled(activity)
                else -> true
            }
        }
        val languageRows = shownLanguages.map { language ->
            val choices = runCatching { modelManager.dictationChoices(language) }.getOrDefault(emptyList())
                .filter { id ->
                    !id.startsWith("zipformer:") ||
                        runCatching { modelManager.choiceDownloaded(id) }.getOrDefault(false)
                }
            val code = when (language) {
                InputLanguage.CHINESE -> "zh"
                InputLanguage.JAPANESE -> "ja"
                InputLanguage.ENGLISH -> "en"
                else -> language.id
            }
            val auto = runCatching { modelManager.autoDictation(language) }.getOrNull()
            val autoDetail = auto?.let { plan ->
                "现在是 " + SpeechPlanner.label(SpeechPlanner.idOf(plan.draft, plan.steps.map { it.model }))
            } ?: "表里没有这种语言的对比，按原来的默认"
            val missing = speechPacks(language).filter { it !in ready }
            mapOf(
                "id" to language.id,
                "name" to language.displayName,
                "planSummary" to speechPlanSummary(language, plans[language], ready),
                "autoDetail" to autoDetail,
                "manualChoice" to runCatching { modelManager.manualDictation(language) }.getOrNull(),
                "choices" to choices.map { id ->
                    mapOf(
                        "id" to id,
                        "label" to SpeechPlanner.label(id),
                        "numbers" to runCatching { modelManager.choiceNumbers(id, code) }.getOrDefault(""),
                        "downloaded" to runCatching { modelManager.choiceDownloaded(id) }.getOrDefault(false),
                    )
                },
                "missingPacks" to missing.map { id ->
                    mapOf(
                        "id" to id,
                        "name" to speechPackName(id),
                        "sizeLabel" to speechModelFacts(id).substringAfterLast(" · "),
                        "download" to downloadStateFor(id),
                    )
                },
            )
        }
        val qwenDownload = if (refineReady) null else downloadStateFor(SpeechModelCatalog.QWEN3_ASR_06B)
        val qwenRows = QWEN_ROWS.map { row ->
            mapOf(
                "scenarioId" to row.scenario.id,
                "title" to row.title,
                "value" to runCatching { modelManager.manualQwen(row.scenario) }.getOrNull(),
                "offNumbers" to runCatching {
                    modelManager.pathNumbers(row.scenario, row.off, row.offFused)
                }.getOrDefault(""),
                "onNumbers" to runCatching {
                    modelManager.pathNumbers(row.scenario, row.on, false)
                }.getOrDefault(""),
                "ready" to refineReady,
            )
        }

        val correctionsEnabled = SettingsPreferences.isSttCorrections(activity)
        val correctionsText = SettingsPreferences.getSttCorrectionsText(activity)
        val sttEnabled = SettingsPreferences.isSttEnabled(activity)
        val otherAudio = SettingsPreferences.getSttOtherAudio(activity)
        val debugTools = BuildConfig.DEV_TOOLS || BuildConfig.DEBUG

        val correctionConfig = VoiceTextCorrectionApi.config(activity)
        val correctionSupported = VoiceTextCorrectionApi.isSupported()
        val correctionConfigured = VoiceTextCorrectionApi.isConfigured(activity)
        val timeoutMs = SettingsPreferences.getSttOnlineCorrectionTimeoutMs(activity)

        val onlineConfig = OnlineSpeechApi.config(activity)
        val onlineConfigured = OnlineSpeechApi.isConfigured(activity)
        val pluginList = runCatching { ExtensionManager.getEnabledAsrPlugins(activity) }.getOrDefault(emptyList())
        val pluginNames = runCatching {
            ExtensionManager.getAllInstalledPlugins().associate { it.id to it.name }
        }.getOrDefault(emptyMap())
        val selectedRoute = speechOnlineRoute(activity)
        fun routeReady(id: String): Boolean = pluginList.firstOrNull { it.first == id }?.second
            ?.let { plugin -> runCatching { plugin.isConfigured() }.getOrDefault(false) } ?: onlineConfigured
        val useLocal = SettingsPreferences.isSttUseLocal(activity)
        val preferOnline = if (selectedRoute == OnlineSpeechApi.BUILTIN_ID) {
            OnlineSpeechApi.isActive(activity)
        } else {
            !useLocal && routeReady(selectedRoute)
        }
        val routes = buildList {
            add(
                mapOf(
                    "id" to OnlineSpeechApi.BUILTIN_ID,
                    "name" to "上面填的接口",
                    "selected" to (selectedRoute == OnlineSpeechApi.BUILTIN_ID),
                    "ready" to onlineConfigured,
                    "plugin" to false,
                ),
            )
            pluginList.forEach { (id, _) ->
                add(
                    mapOf(
                        "id" to id,
                        "name" to (pluginNames[id] ?: id),
                        "selected" to (id == selectedRoute),
                        "ready" to routeReady(id),
                        "plugin" to true,
                    ),
                )
            }
        }

        val polishConfig = VoiceAiPolisher.config(activity)

        return mapOf(
            "sttEnabled" to sttEnabled,
            "pillResume" to SettingsPreferences.isSttPillResume(activity),
            "bluetoothMic" to SettingsPreferences.isSttBluetoothMic(activity),
            "remoteTyping" to SettingsPreferences.isSttRemoteTyping(activity),
            "hasComputers" to WindowsDevices.saved.value.isNotEmpty(),
            "otherAudio" to otherAudio.id,
            "otherAudioModes" to VoiceOtherAudio.entries.map {
                mapOf("id" to it.id, "label" to it.label)
            },
            "transcribeActive" to runCatching { TranscribePlugin.isActive(activity) }.getOrDefault(false),
            "autoPunctuation" to SettingsPreferences.isSttAutoPunctuation(activity),
            "punctuation" to mapOf(
                "comma" to SettingsPreferences.isSttPunctuationComma(activity),
                "period" to SettingsPreferences.isSttPunctuationPeriod(activity),
                "question" to SettingsPreferences.isSttPunctuationQuestion(activity),
                "trailing" to SettingsPreferences.isSttPunctuationTrailing(activity),
            ),
            "pauseSpace" to SettingsPreferences.isSttPauseSpace(activity),
            "arabicNumbers" to SettingsPreferences.isSttArabicNumbers(activity),
            "corrections" to mapOf(
                "enabled" to correctionsEnabled,
                "text" to correctionsText,
                "count" to runCatching { VoiceCorrections.of(correctionsText).size }.getOrDefault(0),
            ),
            "debugTools" to debugTools,
            "debugRecord" to SettingsPreferences.isSttDebugRecord(activity),
            "models" to mapOf(
                "languages" to languageRows,
                "refineReady" to refineReady,
                "refineDownload" to qwenDownload,
                "qwenRows" to qwenRows,
                "needsPolling" to needsPolling,
            ),
            "onlineCorrection" to mapOf(
                "supported" to correctionSupported,
                "enabled" to SettingsPreferences.isSttOnlineCorrection(activity),
                "configured" to correctionConfigured,
                "useLocal" to useLocal,
                "providerLabel" to VoiceTextCorrectionApi.providerLabel(activity),
                "status" to VoiceTextCorrectionApi.status(activity),
                "timeoutMs" to timeoutMs,
                "timeouts" to VoiceTextCorrectionApi.TIMEOUT_OPTIONS_MS,
                "presets" to VoiceTextCorrectionApi.presets.map {
                    mapOf("name" to it.name, "url" to it.url, "model" to it.model)
                },
                "config" to mapOf(
                    "baseUrl" to correctionConfig.baseUrl,
                    "apiKey" to correctionConfig.apiKey,
                    "model" to correctionConfig.model,
                ),
            ),
            "onlineSpeech" to mapOf(
                "configured" to onlineConfigured,
                "volcengine" to VolcengineSpeechApi.isVolcengine(onlineConfig.baseUrl),
                "status" to OnlineSpeechApi.status(activity),
                "preferOnline" to preferOnline,
                "useLocal" to useLocal,
                "route" to selectedRoute,
                "hasPluginRoutes" to pluginList.isNotEmpty(),
                "routes" to routes,
                "presets" to OnlineSpeechApi.presets.map {
                    mapOf("name" to it.name, "url" to it.url, "model" to it.model)
                },
                "config" to mapOf(
                    "baseUrl" to onlineConfig.baseUrl,
                    "apiKey" to onlineConfig.apiKey,
                    "model" to onlineConfig.model,
                    "appId" to onlineConfig.appId,
                    "bodyTemplate" to onlineConfig.bodyTemplate,
                    "textPath" to onlineConfig.textPath,
                ),
            ),
            "voicePolish" to mapOf(
                "enabled" to polishConfig.enabled,
                "baseUrl" to polishConfig.baseUrl,
                "apiKey" to polishConfig.apiKey,
                "model" to polishConfig.model,
                "style" to polishConfig.style.id,
                "styles" to VoiceAiPolisher.Style.entries.map {
                    mapOf("id" to it.id, "label" to it.label)
                },
                "presets" to VoiceAiPolisher.presets.take(4).map {
                    mapOf("name" to it.name, "baseUrl" to it.baseUrl, "model" to it.model)
                },
            ),
        )
    }

    private fun runLanguageMutation(result: MethodChannel.Result, block: suspend () -> String?) {
        scope.launch {
            try {
                val message = block()
                val snapshot = withContext(Dispatchers.IO) { buildLanguageSettings() }
                result.success(mapOf("snapshot" to snapshot, "message" to message))
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (error: Exception) {
                result.error("LANGUAGE_ERROR", error.message ?: "操作失败，请稍后再试", null)
            }
        }
    }

    private fun buildLanguageSettings(): Map<String, Any?> {
        if (!KeysConfigHelper.hasLoadedLayoutBindings) KeysConfigHelper.loadConfig(activity)
        LetterLayouts.load(activity)
        val enabled = LanguagePreferences.enabled(activity)
        val orderedLanguages = InputModes.languageOrder(activity)
        val remembered = InputModes.rememberedModes(activity)
        val allSchemas = SchemaManager.discoverSchemas(activity)
        val enabledSchemas = SchemaManager.getEnabledSchemas(activity).toSet()
        val currentSchema = SettingsPreferences.getCurrentSchema(activity)
        val allInfos = allSchemas.map { it.toSchemaInfo() }
        val availableProfiles = InputModes.ordered(activity, allInfos.filter { it.schemaId in enabledSchemas })
        val pickableProfiles = InputModes.ordered(activity, SchemaPicking.offered(allInfos, enabledSchemas))

        var needsPolling = false
        fun buildRow(language: InputLanguage): Map<String, Any?> {
            val checked = language in enabled
            val selected = if (checked) {
                InputProfileSelection.preferred(availableProfiles, language, remembered[language], currentSchema)
            } else null
            val layouts = mutableListOf<Map<String, Any?>>()
            val schemes = mutableListOf<Map<String, Any?>>()
            if (selected != null) {
                val layoutEntries = InputProfileSelection.languageLayouts(pickableProfiles, selected)
                val switches = layoutEntries.associate { it.id to InputProfileSelection.switchLayout(pickableProfiles, selected, it.id) }
                val notes = InputProfileSelection.unavailableNotes(selected, switches)
                layoutEntries.forEach { layout ->
                    val switch = switches[layout.id]
                    layouts += mapOf(
                        "id" to layout.id,
                        "name" to layout.displayName,
                        "selected" to (layout.id == selected.profile.layout.id),
                        "unavailable" to (switch?.keepsScheme == false),
                        "unavailableNote" to notes[layout.id].orEmpty(),
                    )
                }
                SchemaPicking.schemeRow(pickableProfiles, selected).forEach { entry ->
                    schemes += mapOf(
                        "id" to entry.schemaId,
                        "label" to entry.schemeLabel,
                        "preview" to InputProfiles.schemePreview(entry.profile),
                        "selected" to (entry.schemaId == selected.schemaId),
                    )
                }
            }
            val japanesePack = if (checked && language == InputLanguage.JAPANESE) japanesePackStatus() else null
            val wordList = if (checked) LetterLanguage.of(language)?.let { wordListStatus(it) } else null
            if (japanesePack?.get("needsPolling") == true || wordList?.get("needsPolling") == true) {
                needsPolling = true
            }
            if (checked && selected == null) needsPolling = true
            return mapOf(
                "id" to language.id,
                "name" to language.displayName,
                "enabled" to checked,
                "canToggle" to (language != InputLanguage.ENGLISH),
                "selectedLabel" to when {
                    !checked -> "未启用"
                    selected != null -> selected.selectionLabel
                    else -> "正在准备可用组合"
                },
                "selectedSchemaId" to selected?.schemaId,
                "layouts" to layouts,
                "schemes" to schemes,
                "japanesePack" to japanesePack,
                "wordList" to wordList,
            )
        }

        val visibleLanguages = orderedLanguages.filter { it in InputLanguage.supported } +
            InputLanguage.supported.filter { it !in enabled && (it == InputLanguage.CHINESE || it == InputLanguage.JAPANESE) }
        val foldedLanguages = InputLanguage.supported.filter { it !in enabled && LetterLanguage.of(it) != null }

        val unlabeled = allSchemas.filter { it.languageAssignable }.map { schema ->
            mapOf(
                "schemaId" to schema.schemaId,
                "name" to schema.name,
                "status" to if (schema.languageChosen || schema.language == InputLanguage.UNSPECIFIED) {
                    schema.language.displayName
                } else {
                    "${schema.language.displayName}(自动)"
                },
                "languageId" to schema.language.id,
                "languageChosen" to schema.languageChosen,
            )
        }

        val switchChoices = LanguageSwitchPreferences.specificChoices(orderedLanguages)
        val nativeLanguages = languageSwitchNativeLanguages(orderedLanguages, availableProfiles)
        val options = LanguageSwitchPreferences.read(activity)
        val pairMode = options.mode != LanguageSwitchMode.CYCLE
        val pairFirst = languageSwitchPairFirst(options, nativeLanguages)
        val pairPartner = languageSwitchPairPartner(options, nativeLanguages, pairFirst)
        val pairSummary = if (!pairMode) "按已启用语言顺序循环切换"
            else "${pairFirst?.displayName ?: "当前语言"} ↔ ${pairPartner.displayName}"
        val pairHint = if (pairMode && pairFirst == null) {
            "点语言键切换，长按打开语言列表。从列表换到韩语这类字母语言后，点语言键回到排第一的语言"
        } else {
            "点语言键切换，长按打开语言列表"
        }
        val firstChoices = listOf<InputLanguage?>(null) + nativeLanguages
        val partnerChoices = listOf(InputLanguage.ENGLISH) +
            (if (pairFirst == null) emptyList() else nativeLanguages.filter { it != pairFirst })
        val switchMap = mapOf(
            "pairMode" to pairMode,
            "cycleMode" to !pairMode,
            "summary" to pairSummary,
            "hint" to pairHint,
            "pairFirstId" to pairFirst?.id,
            "pairPartnerId" to pairPartner.id,
            "firstChoices" to firstChoices.map { language ->
                mapOf(
                    "id" to language?.id,
                    "name" to (language?.displayName ?: "当前语言"),
                    "selected" to (language == pairFirst),
                )
            },
            "partnerChoices" to partnerChoices.map { language ->
                mapOf(
                    "id" to language.id,
                    "name" to language.displayName,
                    "selected" to (language == pairPartner),
                )
            },
            "noNativeLanguages" to nativeLanguages.isEmpty(),
        )

        return mapOf(
            "rows" to visibleLanguages.map(::buildRow),
            "moreLanguages" to foldedLanguages.map(::buildRow),
            "unlabeledSchemas" to unlabeled,
            "languageChoices" to SchemaLanguageChoice.choices.map { language ->
                mapOf("id" to language.id, "name" to language.displayName)
            },
            "languageSwitch" to switchMap,
            "needsPolling" to needsPolling,
        )
    }

    private fun japanesePackStatus(): Map<String, Any?>? {
        if (JapanesePack.ready(activity)) return null
        val missing = JapanesePack.missing(activity)
        val states = ModelManager.downloadStates.value
        val downloading = missing.firstNotNullOfOrNull { states[it.id] as? ModelDownloadState.Downloading }
        val failed = missing.firstNotNullOfOrNull { states[it.id] as? ModelDownloadState.Error }
        val text = when {
            downloading != null -> if (downloading.progress > 0f) {
                "正在下载日语词库 ${(downloading.progress * 100).toInt()}%…"
            } else {
                "正在下载日语词库…"
            }
            failed != null -> "日语词库下载失败：${failed.message}"
            missing.isEmpty() -> "正在准备日语词库…"
            missing.all { it.id == BuiltinModelCatalog.JAPANESE_HANDWRITING } ->
                "日语手写要先下载假名模板（约 ${formatModelMegabytes(JapanesePack.downloadBytes(missing))}）。"
            else -> "日语要先下载词库（约 ${formatModelMegabytes(JapanesePack.downloadBytes(missing))}）。"
        }
        return mapOf(
            "text" to text,
            "error" to (failed != null && downloading == null),
            "downloading" to (downloading != null),
            "canDownload" to (downloading == null && missing.isNotEmpty()),
            "buttonLabel" to if (failed != null) "重试" else "下载",
            "needsPolling" to (downloading != null || missing.isEmpty()),
        )
    }

    private fun wordListStatus(language: LetterLanguage): Map<String, Any?>? {
        val model = language.wordsModel ?: return null
        if (WordCompletion.isInstalled(activity, language)) return null
        val state = ModelManager.downloadStates.value[model]
        val size = ModelManager.getModel(model)?.resolvedVersion()?.size.orEmpty()
        val text = when (state) {
            is ModelDownloadState.Downloading ->
                if (state.progress > 0f) "正在下载补全词表 ${(state.progress * 100).toInt()}%…" else "正在下载补全词表…"
            is ModelDownloadState.Error -> "补全词表下载失败：${state.message}"
            else -> "补全词表还没下载(约 $size)，暂时没有单词补全。"
        }
        return mapOf(
            "text" to text,
            "error" to (state !is ModelDownloadState.Downloading),
            "downloading" to (state is ModelDownloadState.Downloading),
            "canDownload" to (state !is ModelDownloadState.Downloading),
            "buttonLabel" to if (state is ModelDownloadState.Error) "重试" else "下载",
            "needsPolling" to (state is ModelDownloadState.Downloading),
        )
    }

    private fun languageSwitchNativeLanguages(
        orderedLanguages: List<InputLanguage>,
        availableProfiles: List<SchemaInfo>,
    ): List<InputLanguage> {
        val choices = LanguageSwitchPreferences.specificChoices(orderedLanguages)
        val available = availableProfiles.filter {
            it.profile.mode == InputMode.KEYBOARD && SchemaManager.isSchemaCompiled(activity, it.schemaId)
        }.map { it.profile.language }.toSet()
        return choices.filter { it in available && it in orderedLanguages }
    }

    private fun languageSwitchPairFirst(
        options: com.kingzcheung.xime.settings.LanguageSwitchOptions,
        nativeLanguages: List<InputLanguage>,
    ): InputLanguage? = options.language?.takeIf {
        options.mode != LanguageSwitchMode.CURRENT_ENGLISH && it in nativeLanguages
    }

    private fun languageSwitchPairPartner(
        options: com.kingzcheung.xime.settings.LanguageSwitchOptions,
        nativeLanguages: List<InputLanguage>,
        pairFirst: InputLanguage?,
    ): InputLanguage = options.partner?.takeIf {
        options.mode == LanguageSwitchMode.SPECIFIC_PAIR && pairFirst != null &&
            it != pairFirst && it in nativeLanguages
    } ?: InputLanguage.ENGLISH

    private suspend fun applyLanguageProfileSelection(
        language: InputLanguage,
        schemaId: String?,
        layoutId: String?,
    ): String = withContext(Dispatchers.IO) {
        if (!KeysConfigHelper.hasLoadedLayoutBindings) KeysConfigHelper.loadConfig(activity)
        LetterLayouts.load(activity)
        val allSchemas = SchemaManager.discoverSchemas(activity)
        val enabledSchemas = SchemaManager.getEnabledSchemas(activity).toSet()
        val allInfos = allSchemas.map { it.toSchemaInfo() }
        val availableProfiles = InputModes.ordered(activity, allInfos.filter { it.schemaId in enabledSchemas })
        val pickableProfiles = InputModes.ordered(activity, SchemaPicking.offered(allInfos, enabledSchemas))
        val remembered = InputModes.rememberedModes(activity)
        val current = SettingsPreferences.getCurrentSchema(activity)
        val selected = InputProfileSelection.preferred(availableProfiles, language, remembered[language], current)
            ?: error("未找到可用的输入方案")
        val entry: SchemaInfo
        var hint: String? = null
        if (layoutId != null) {
            val layout = InputProfileSelection.languageLayouts(pickableProfiles, selected)
                .firstOrNull { it.id == layoutId } ?: error("未知布局：$layoutId")
            val switch = InputProfileSelection.switchLayout(pickableProfiles, selected, layoutId)
                ?: error("布局不可用：$layoutId")
            if (!switch.keepsScheme) hint = InputProfileSelection.switchHint(layout, selected, switch.entry)
            LetterLayouts.selectFor(activity, switch.entry, layoutId)
            entry = switch.entry
        } else {
            entry = pickableProfiles.firstOrNull {
                it.schemaId == schemaId && it.profile.language == language
            } ?: pickableProfiles.firstOrNull { it.schemaId == schemaId }
                ?: error("未知方案：$schemaId")
        }
        InputModes.selectProfile(activity, entry)
        val active = current.isNotBlank() && !isHandwritingSchema(current) &&
            InputModes.languageOf(current, availableProfiles) == language
        val resultMessage = if (entry.schemaId == InputModes.ENGLISH) {
            "已保存：${language.displayName} · ${entry.selectionLabel}，下次切换到该语言时使用"
        } else if (entry.schemaId in enabledSchemas) {
            if (active) {
                SettingsPreferences.setCurrentSchema(activity, entry.schemaId, language)
                ImeSchemaRequests.pick(entry.schemaId)
            }
            "已保存：${language.displayName} · ${entry.selectionLabel}，" +
                if (active) "键盘跟着换" else "下次切换到该语言时使用"
        } else {
            SchemaPicking.enable(activity, entry.schemaId)
            try {
                KeysConfigHelper.loadConfig(activity)
                KeyboardThemes.reload(activity)
                RimeConfigHelper.redeploy(activity)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (error: Exception) {
                FileLogger.e("FlutterSettingsBridge", "Deploy ${entry.schemaId} failed", error)
                RimeConfigHelper.recordFailure(activity, error)
            }
            if (active) {
                SettingsPreferences.setCurrentSchema(activity, entry.schemaId, language)
                ImeSchemaRequests.pick(entry.schemaId)
            }
            "已打开：${language.displayName} · ${entry.selectionLabel}，" +
                if (active) "预计几秒后生效" else "下次切换到该语言时使用"
        }
        if (hint != null) "$hint\n$resultMessage" else resultMessage
    }

    private fun buildSmartPrediction(): Map<String, Any?> = mapOf(
        "isEnabled" to SettingsPreferences.isSmartPredictionEnabled(activity),
        "isLoading" to smartLoading,
        "isSaving" to smartSaving,
        "learningStatus" to smartStatus,
        "toastMessage" to takeSmartToast(),
        "cacheSize" to smartCacheSize,
        "observations" to smartObservations,
        "phrasePairs" to smartPhrasePairs,
        "profileSize" to smartProfileSize,
        "spaceCommitAssociation" to SettingsPreferences.isSpaceCommitAssociationEnabled(activity),
        "singleAssociationMode" to SettingsPreferences.isSingleAssociationMode(activity),
        "incognito" to SettingsPreferences.isIncognito(activity),
        "unlearnRejectedCommit" to SettingsPreferences.isUnlearnRejectedCommit(activity),
        "lockWordOrder" to SettingsPreferences.isLockWordOrder(activity),
        "learnedMarkStyle" to SettingsPreferences.learnedMarkStyle(activity).name,
        "directWordCompletion" to SettingsPreferences.isDirectWordCompletionEnabled(activity),
        "englishNextWord" to EnglishNextWords.isEnabled(activity),
        "smartCorrection" to KeyboardInputPreferences.read(activity).neighborCorrection,
    )

    private fun notifySmartChanged() {
        if (disposed) return
        channel.invokeMethod("smartPredictionChanged", buildSmartPrediction())
    }

    private suspend fun refreshLearningCounts() {
        val data = withContext(Dispatchers.IO) { AssociationManager.learningData(activity) }
        smartCacheSize = data.uniqueSequences
        smartObservations = data.observations
        smartPhrasePairs = data.phrases.size
        smartProfileSize = data.continuations.size
    }

    private fun loadSmartModel() {
        smartModelJob?.cancel()
        smartModelJob = scope.launch {
            smartLoading = true
            notifySmartChanged()
            val success = withContext(Dispatchers.IO) { AssociationManager.initialize(activity) }
            smartLoading = false
            if (!success) smartToast = "联想加载失败"
            notifySmartChanged()
        }
    }

    private fun releaseSmartModel() {
        smartModelJob?.cancel()
        AssociationManager.release()
        smartLoading = false
        notifySmartChanged()
    }

    private fun runLearningOperation(success: String, block: suspend () -> Unit) {
        if (smartSaving) return
        scope.launch {
            smartSaving = true
            smartStatus = "处理中…"
            notifySmartChanged()
            try {
                operationNote = null
                withContext(Dispatchers.IO) { block() }
                refreshLearningCounts()
                val message = operationNote ?: success
                smartStatus = message
                smartToast = message
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                val message = "操作失败：${error.message}"
                smartStatus = message
                smartToast = message
            } finally {
                smartSaving = false
                notifySmartChanged()
            }
        }
    }

    private fun keyEffectVibrationCapabilities(): Pair<Boolean, Boolean> {
        val vibrator = if (AndroidPlatform.vibratorManager) {
            val manager = activity.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as android.os.VibratorManager
            manager.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            activity.getSystemService(Context.VIBRATOR_SERVICE) as android.os.Vibrator
        }
        val hasAmplitude = vibrator.hasAmplitudeControl()
        val primitives = !FeedbackManager.bypassesHapticPrimitives(AndroidPlatform.vendor) &&
            AndroidPlatform.hapticQuery &&
            vibrator.areAllPrimitivesSupported(
                android.os.VibrationEffect.Composition.PRIMITIVE_CLICK,
                android.os.VibrationEffect.Composition.PRIMITIVE_TICK,
            )
        return hasAmplitude to primitives
    }

    private fun previewKeyEffectHaptic(longPress: Boolean, keyUp: Boolean = false) {
        val feedback = previewFeedback ?: FeedbackManager(activity.applicationContext)
            .also { it.initialize() }
            .also { previewFeedback = it }
        val view = activity.window?.decorView
        if (view != null) {
            view.post { feedback.hapticFeedback(view, longPress = longPress, keyUp = keyUp) }
        }
    }

    private fun keyboardHeightPresetName(context: Context): String {
        val defaultHeight = com.kingzcheung.xime.settings.KeyboardHeightProfiles.defaultFixed(context, false)
        val current = com.kingzcheung.xime.settings.KeyboardHeightProfiles.fixed(context, false)
        val options = listOf("compact" to 0.88f, "standard" to 1.0f, "comfortable" to 1.12f)
        return options.minBy { (_, ratio) -> kotlin.math.abs(current - kotlin.math.round(defaultHeight * ratio).toInt()) }.first
    }

    private fun buildKeyEffectSettings(): Map<String, Any?> {
        val (hasAmplitude, primitives) = keyEffectVibrationCapabilities()
        val gap = KeyGapLightPreferences.read(prefs)
        val faceLight = KeyFaceLight.from(
            KeyEffectPreferences.highlightEnabled(prefs),
            KeyEffectPreferences.glowEnabled(prefs),
        )
        val storedSoundStyle = prefs.getString(FeedbackManager.KEY_SOUND_STYLE, null)
        val source = cachedPerfSource
        fun perfNote(item: PerformanceCosts.Item): String? =
            source?.let { runCatching { PerformanceCosts.note(it, item.id) }.getOrNull() }
        val soundStyle = FeedbackManager.resolveKeySoundStyle(storedSoundStyle, hardware = false)
        return mapOf(
            "soundEnabled" to SettingsPreferences.isSoundEnabled(activity),
            "soundStyle" to soundStyle,
            "soundVolume" to SettingsPreferences.getSoundVolume(activity),
            "soundCapturable" to prefs.getBoolean(FeedbackManager.KEY_SOUND_CAPTURABLE, false),
            "hapticMode" to SettingsPreferences.getHapticMode(activity),
            "hapticOnKeyUp" to SettingsPreferences.isHapticOnKeyUp(activity),
            "showPressBubble" to SettingsPreferences.shouldShowPressBubble(activity),
            "pressLevel" to VibrationStrength.levelOf(
                SettingsPreferences.getVibrationPressDuration(activity),
                SettingsPreferences.getVibrationPressAmplitude(activity),
                primitives,
            ),
            "longPressLevel" to VibrationStrength.levelOf(
                SettingsPreferences.getVibrationLongPressDuration(activity),
                SettingsPreferences.getVibrationLongPressAmplitude(activity),
                primitives,
            ),
            "vibrationLabels" to VibrationStrength.LEVELS.map { VibrationStrength.label(it) },
            "faceLight" to faceLight.name,
            "keyAnimationEnabled" to KeyEffectPreferences.animationEnabled(prefs),
            "candidateMotionEnabled" to KeyEffectPreferences.candidateMotionEnabled(prefs),
            "gapLightEnabled" to gap.enabled,
            "gapStyle" to gap.style.id,
            "gapSpeed" to gap.speed,
            "gapReach" to gap.reach,
            "gapWidth" to gap.widthDp,
            "gapBrightness" to gap.brightness,
            "gapTail" to gap.tail,
            "gapLayers" to gap.layers,
            "gapTyping" to gap.typing,
            "gapDelete" to gap.delete,
            "gapCommit" to gap.commit,
            "gapSwitch" to gap.switch,
            "gapHold" to gap.hold,
            "gapSpace" to gap.space,
            "gapVoice" to gap.voice,
            "gapStyleOptions" to KeyGapLightStyle.entries.map { mapOf("id" to it.id, "title" to it.title) },
            "perfKeyGlow" to perfNote(PerformanceCosts.Item.KEY_GLOW),
            "perfKeyAnimation" to perfNote(PerformanceCosts.Item.KEY_ANIMATION),
            "perfKeyGapLight" to perfNote(PerformanceCosts.Item.KEY_GAP_LIGHT),
            "perfGapTyping" to perfNote(PerformanceCosts.Item.KEY_GAP_LIGHT_TYPING),
            "perfGapDelete" to perfNote(PerformanceCosts.Item.KEY_GAP_LIGHT_DELETE),
            "perfGapCommit" to perfNote(PerformanceCosts.Item.KEY_GAP_LIGHT_COMMIT),
            "perfGapSwitch" to perfNote(PerformanceCosts.Item.KEY_GAP_LIGHT_SWITCH),
            "perfGapHold" to perfNote(PerformanceCosts.Item.KEY_GAP_LIGHT_HOLD),
            "perfGapSpace" to perfNote(PerformanceCosts.Item.KEY_GAP_LIGHT_SPACE),
            "perfGapVoice" to perfNote(PerformanceCosts.Item.KEY_GAP_LIGHT_VOICE),
        )
    }

    private fun buildTypingStats(stats: TypingStatsData): Map<String, Any?> {
        val today = TypingStats.today()
        val todayCounts = stats.days[today] ?: LongArray(TypingStatsData.Day.SIZE)
        val dayChars = stats.days.entries.associate {
            it.key.toString() to it.value[TypingStatsData.Day.CHARS]
        }
        val source = cachedPerfSource
        val combos = stats.comboList().map { combo ->
            mapOf(
                "id" to combo.id,
                "label" to combo.label,
                "chars" to combo.chars,
                "speedText" to TypingStatsText.speedText(combo),
                "detail" to TypingStatsText.comboDetail(combo),
            )
        }
        val wrongPairs = stats.topWrongPairs(3)
            .filter { it.first != it.second }
            .map { pair ->
                mapOf(
                    "typed" to pair.first.toString(),
                    "intended" to pair.second.toString(),
                    "count" to pair.third,
                )
            }
        return mapOf(
            "enabled" to TypingStats.isEnabled(activity),
            "todayIndex" to today,
            "todayCounts" to todayCounts.toList(),
            "dayChars" to dayChars,
            "total" to stats.total.toList(),
            "bestSpeed" to stats.bestSpeed,
            "bestDayChars" to stats.bestDayChars,
            "hours" to stats.hours.toList(),
            "sources" to stats.sources.toList(),
            "fixes" to stats.fixes.toList(),
            "wrongKeyCounts" to stats.wrongKeyCounts().toList(),
            "topWrongPairs" to wrongPairs,
            "combos" to combos,
            "version" to BuildConfig.VERSION_NAME,
            "perfNote" to source?.let {
                runCatching { PerformanceCosts.note(it, PerformanceCosts.Item.TYPING_STATS.id) }.getOrNull()
            },
        )
    }

    private fun startGlossDictionaryDownload() {
        if (CandidateGlossary.isInstalled(activity)) return
        val state = ModelManager.downloadStates.value[CandidateGlossary.MODEL_ID]
        if (state is ModelDownloadState.Downloading) return
        ModelManager.getModel(CandidateGlossary.MODEL_ID)?.let {
            ModelManager.downloadModelInBackground(activity, it)
        }
    }

    private fun buildCandidateSettings(): Map<String, Any?> {
        val model = ModelManager.getModel(CandidateGlossary.MODEL_ID)
        val state = ModelManager.downloadStates.value[CandidateGlossary.MODEL_ID]
        val gloss = mapOf(
            "installed" to CandidateGlossary.isInstalled(activity),
            "downloading" to (state is ModelDownloadState.Downloading),
            "progress" to ((state as? ModelDownloadState.Downloading)?.progress ?: 0f),
            "error" to (state as? ModelDownloadState.Error)?.message,
            "size" to (model?.resolvedVersion()?.size ?: ""),
        )
        val rightKey = SettingsPreferences.candidateRightKey(activity)
        return mapOf(
            "inputTextLocation" to SettingsPreferences.getInputTextLocation(activity),
            "showPreeditPreview" to SettingsPreferences.showPreeditPreview(activity),
            "preeditStyle" to SettingsPreferences.preeditStyle(activity),
            "preeditAlign" to SettingsPreferences.preeditAlign(activity),
            "preeditLineCorrected" to SettingsPreferences.preeditLineCorrected(activity),
            "preeditBubbleOpacity" to SettingsPreferences.preeditBubbleOpacity(activity).toDouble(),
            "preeditTones" to SettingsPreferences.preeditTones(activity),
            "doublePinyinExpand" to !SpellingPatches.doublePinyinRawPreedit(activity),
            "showCorrectionMarks" to SettingsPreferences.showCorrectionMarks(activity),
            "candidateTextSize" to SettingsPreferences.getCandidateTextSize(activity),
            "emphasizeSelected" to SettingsPreferences.emphasizeSelectedCandidate(activity),
            "wideCandidateSpacing" to SettingsPreferences.isWideCandidateSpacing(activity),
            "pageSize" to SettingsPreferences.getPageSize(activity),
            "swipeExpand" to SettingsPreferences.isCandidateSwipeExpand(activity),
            "rightKey" to rightKey.name,
            "pullThresholdDp" to SettingsPreferences.candidatePullThresholdDp(activity).toDouble(),
            "sentenceDragEdit" to SettingsPreferences.isSentenceDragEdit(activity),
            "showCandidateCancel" to SettingsPreferences.shouldShowCandidateCancelButton(activity),
            "associationCancelCross" to SettingsPreferences.isAssociationCancelCross(activity),
            "commentMode" to SettingsPreferences.candidateCommentMode(activity).name,
            "handwritingWubiHints" to prefs.getBoolean(SettingsPreferences.KEY_HANDWRITING_WUBI_HINTS, false),
            "commentContent" to SettingsPreferences.candidateCommentContent(activity).name,
            "shapeCodeTitle" to SpellingPatches.auxCode(activity)?.title,
            "gloss" to gloss,
        )
    }

    private fun hardwareAppLabel(packageName: String): String = runCatching {
        val pm = activity.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(packageName, 0)).toString()
    }.getOrDefault(packageName)

    private fun buildHardwareKeyboardSettings(): Map<String, Any?> {
        val options = HardwareKeyboardPreferences.read(activity)
        val lastApp = HardwareKeyboardPreferences.lastApp(activity)
        val passthroughApps = (listOfNotNull(lastApp) + options.passthroughApps.sorted()).distinct().map { app ->
            mapOf(
                "packageName" to app,
                "label" to hardwareAppLabel(app),
                "checked" to (app in options.passthroughApps),
            )
        }
        return mapOf(
            "ctrlSpace" to options.ctrlSpace,
            "shiftTap" to options.shiftTap,
            "toolShortcuts" to options.toolShortcuts,
            "arrowKeys" to options.arrowKeys.key,
            "pageMinusEquals" to options.pageMinusEquals,
            "pageBrackets" to options.pageBrackets,
            "pageCommaPeriod" to options.pageCommaPeriod,
            "candidateMode" to options.candidateMode.key,
            "bottomBar" to options.bottomBar,
            "associationInWindow" to options.associationInWindow,
            "avoidEditor" to options.avoidEditor,
            "showScreenKeyboard" to options.showScreenKeyboard,
            "showToolbar" to options.showToolbar,
            "fixedEdge" to options.fixedEdge?.key,
            "dockAtEdge" to options.dockAtEdge,
            "lockPosition" to options.lockPosition,
            "toolbarExpanded" to options.toolbarExpanded,
            "toolbarPunctuation" to options.toolbarPunctuation,
            "toolbarEmoji" to options.toolbarEmoji,
            "toolbarClipboard" to options.toolbarClipboard,
            "toolbarVoice" to options.toolbarVoice,
            "toolbarHandwriting" to options.toolbarHandwriting,
            "toolbarSettings" to options.toolbarSettings,
            "toolbarSymbols" to options.toolbarSymbols,
            "toolbarSymbolsCollapsed" to options.toolbarSymbolsCollapsed,
            "mouseSideButtons" to options.mouseSideButtons,
            "gamepad" to options.gamepad,
            "gamePassthrough" to options.gamePassthrough,
            "passthroughApps" to passthroughApps,
            "presetToolbarSymbols" to HardwareKeyboardPreferences.PRESET_TOOLBAR_SYMBOLS,
            "maxToolbarSymbols" to HardwareKeyboardPreferences.MAX_TOOLBAR_SYMBOLS,
            "maxToolbarSymbolLength" to HardwareKeyboardPreferences.MAX_TOOLBAR_SYMBOL_LENGTH,
            "arrowKeyOptions" to HardwareArrowKeys.entries.map { mapOf("key" to it.key, "label" to it.label) },
            "candidateModeOptions" to HardwareCandidateMode.entries.map { mapOf("key" to it.key, "label" to it.label) },
            "fixedEdgeOptions" to HardwareToolbarEdge.entries.map { mapOf("key" to it.key, "label" to it.label) },
        )
    }

    private fun buildGestureSettings(note: String? = null): Map<String, Any?> {
        val settings = KeyboardInputPreferences.read(activity)
        val currentSchema = SettingsPreferences.getCurrentSchema(activity)
        val enabledSchemas = runCatching { SchemaManager.getEnabledSchemas(activity) }.getOrDefault(emptyList())
        val keyboards = SlideKeyboard.entries.map { keyboard ->
            val layout = keyboard.shownLayout(currentSchema, enabledSchemas)
            val sample = keyGestureSample(keyboard, layout.schemaId)
            val shown = settings.limitedTo(keyboard, layout.features)
            val on = settings.keySlides[keyboard]
            val slides = layout.offered.map { slide ->
                val conflicts = if (slide in on) emptyList() else keyboard.conflicts(on, slide).filter { it in layout.offered }
                mapOf(
                    "name" to slide.name,
                    "title" to slide.labelOn(keyboard),
                    "subtitle" to slideSubtitle(slide, keyboard),
                    "enabled" to (slide in on),
                    "conflicts" to conflicts.map { it.name },
                )
            }
            val cornerOn = KeySlide.CORNER in on
            val occupier = settings.cornerOccupier(keyboard)
            val stored = settings.cornerModes[keyboard]
            val effective = settings.effectiveCornerMode(keyboard)
            val free = settings.copy(
                keySlides = settings.keySlides.set(
                    keyboard,
                    (on + KeySlide.CORNER).filter { occupier == null || it != occupier }.toSet(),
                ),
            )
            val modes = CornerMode.entries.map { mode ->
                val temporary = cornerOn && occupier != null && mode == effective && mode != stored
                val plan = if (temporary) settings.planKeyGestures(keyboard, sample)
                else free.withCornerMode(keyboard, mode).planKeyGestures(keyboard, sample)
                mapOf(
                    "name" to mode.name,
                    "label" to mode.label,
                    "temporary" to temporary,
                    "badge" to when {
                        temporary -> "现在临时用"
                        occupier != null && mode == stored -> "你选的"
                        else -> null
                    },
                    "plan" to planMap(plan),
                )
            }
            val tryPlan = shown.planKeyGestures(keyboard, sample)
            val sideOutcome = if (KeySlide.CURSOR in shown.keySlides[keyboard]) KeySlide.CURSOR.label else KeyOutcome.None.label()
            val cornerPlanComposing = if (cornerOn && KeySlide.STROKE in on)
                settings.planKeyGestures(keyboard, sample, composing = true) else null
            mapOf(
                "name" to keyboard.name,
                "title" to keyboard.rowTitle(),
                "sample" to mapOf(
                    "label" to sample.label,
                    "upper" to sample.upper,
                    "lower" to sample.lower,
                ),
                "slides" to slides,
                "corner" to mapOf(
                    "cornerOn" to cornerOn,
                    "stored" to stored.name,
                    "effective" to effective.name,
                    "occupier" to occupier?.name,
                    "occupierLabel" to occupier?.labelOn(keyboard),
                    "modes" to modes,
                    "temporaryNote" to if (cornerOn && occupier != null) {
                        "上下滑现在给了「${occupier.labelOn(keyboard)}」，这个键盘临时按「${CornerMode.LONG_ONLY.label}」出角标；" +
                            "关掉「${occupier.labelOn(keyboard)}」自动回到「${stored.label}」"
                    } else null,
                    "strokeNote" to cornerPlanComposing?.let {
                        "开着「${KeySlide.STROKE.label}」：打拼音时滑动都归笔画，长按 ${it.longPress.label()}"
                    },
                ),
                "tryKey" to mapOf(
                    "label" to sample.label,
                    "plan" to planMap(tryPlan),
                    "side" to sideOutcome,
                    "strokeLongPress" to if (KeySlide.STROKE in shown.keySlides[keyboard]) {
                        shown.planKeyGestures(keyboard, sample, composing = true).longPress.label()
                    } else null,
                ),
            )
        }
        val cornerLongPress = SlideKeyboard.entries.any { settings.effectiveCornerMode(it) == CornerMode.SWIPE_LONG }
        val englishHint = if (!settings.letterLongPressMenu && !settings.glideTyping) {
            "现在长按字母出的是角标。在上面「按键角标的符号和数字」选「滑动＋字母气泡」，长按才弹出这一排。"
        } else null
        val spaceHold = CursorChoices.spaceHold(settings)
        val voiceSwipeCancelLock = InputGestureLocks.lockFor(settings, InputGestureLock.Option.VOICE_SWIPE_CANCEL, true)
            ?.takeIf { !settings.voiceSwipeCancel }?.message
        val showCursorSteps = settings.cursorGesture != CursorGestureMode.NONE || settings.bottomLiftCursor
        return mapOf(
            "note" to note,
            "keyboards" to keyboards,
            "shared" to mapOf(
                "reverseSymbolSwipe" to settings.reverseSymbolSwipe,
                "symbolLongPressSeconds" to settings.symbolLongPressSeconds,
                "symbolLongPressLabel" to symbolLongPressLabel(settings.symbolLongPressSeconds),
                "longPressNote" to longPressDurationNote(settings, cornerLongPress),
                "symbolSwipeDp" to settings.symbolSwipeDp,
                "fourteenLetterSwipeDp" to settings.fourteenLetterSwipeDp,
            ),
            "englishLongPress" to mapOf(
                "hint" to englishHint,
                "groups" to EnglishLongPressGroup.entries.map { group ->
                    mapOf(
                        "name" to group.name,
                        "title" to group.title,
                        "sample" to group.sample,
                        "checked" to (group in settings.englishLongPress),
                    )
                },
                "previewA" to "长按 A：" + englishLongPressPreview('a', settings.englishLongPress).joinToString(" "),
                "previewQ" to "长按 Q：" + englishLongPressPreview('q', settings.englishLongPress).joinToString(" "),
            ),
            "delete" to mapOf(
                "swipeDistanceDelete" to settings.swipeDistanceDelete,
                "deleteRepeatSpeedIndex" to settings.deleteRepeatSpeed.ordinal,
                "deleteRepeatSpeedLabels" to DeleteRepeatSpeed.entries.map { it.label },
                "reverseDeleteSwipe" to settings.reverseDeleteSwipe,
                "clearSwipePercent" to normalizeClearSwipePercent(settings.clearSwipePercent).toInt(),
                "clearAllWhileComposing" to settings.clearAllWhileComposing,
                "clearBeforeCursorOnly" to settings.clearBeforeCursorOnly,
                "deleteSkipsAssociation" to SettingsPreferences.isDeleteSkipsAssociation(activity),
                "deleteRecovery" to SettingsPreferences.isDeleteRecovery(activity),
                "predictionOn" to SettingsPreferences.isSmartPredictionEnabled(activity),
            ),
            "cursor" to mapOf(
                "spaceHold" to spaceHold.name,
                "spaceHoldOptions" to CursorChoices.spaceHoldChoices.map { action ->
                    mapOf(
                        "name" to action.name,
                        "label" to action.label,
                        "hint" to when (action) {
                            SpaceHoldAction.CURSOR -> "按住左右拖"
                            SpaceHoldAction.REPEAT -> "按住一直出空格"
                            SpaceHoldAction.VOICE_TOGGLE -> "按住说，松手上屏"
                        },
                    )
                },
                "sttEnabled" to SettingsPreferences.isSttEnabled(activity),
                "voiceSwipeCancel" to settings.voiceSwipeCancel,
                "voiceSwipeCancelLock" to voiceSwipeCancelLock,
                "keyboardSwipeOn" to CursorChoices.keyboardSwipe(settings),
                "keyboardSwipeLock" to CursorChoices.keyboardSwipeLock(settings),
                "bottomLiftCursor" to settings.bottomLiftCursor,
                "showStepHaptics" to (SettingsPreferences.getHapticMode(activity) != "disabled"),
                "cursorStepHaptic" to settings.cursorStepHaptic,
                "showStepSound" to SettingsPreferences.isSoundEnabled(activity),
                "cursorStepSound" to settings.cursorStepSound,
                "showCursorDistance" to showCursorSteps,
                "cursorHoldSeconds" to settings.cursorHoldSeconds,
                "spaceHoldActionText" to when (settings.effectiveSpaceHold) {
                    SpaceHoldAction.CURSOR -> "移动光标"
                    SpaceHoldAction.REPEAT -> "连续输入空格"
                    SpaceHoldAction.VOICE_TOGGLE -> "说话"
                },
                "cursorSwipeLines" to settings.cursorSwipeLines,
                "cursorStepDp" to settings.cursorStepDp,
                "cursorStepMm" to cursorDistanceMillimeters(settings.cursorStepDp),
                "languageKeyImePicker" to settings.languageKeyImePicker,
                "languageMenuHoldSeconds" to settings.languageMenuHoldSeconds,
                "symbolKeyHoldSeconds" to settings.symbolKeyHoldSeconds,
            ),
            "edge" to mapOf(
                "edgeGestureExclusion" to settings.edgeGestureExclusion,
                "supported" to AndroidPlatform.gestureExclusion,
                "subtitle" to if (AndroidPlatform.gestureExclusion) "打开后在键盘两边不能侧滑返回" else "需要 Android 10 及以上",
            ),
        )
    }

    private fun slideSubtitle(slide: KeySlide, keyboard: SlideKeyboard): String = when (slide) {
        KeySlide.CORNER -> "关掉后键上不画角标，滑动、长按都不出角标"
        KeySlide.KEY_LETTERS -> if (keyboard == SlideKeyboard.T9) "上下左右滑出这个键的字母，数字改为长按"
            else "左右滑出双字母键的左边、右边字母"
        KeySlide.GLIDE -> "手指连着划过几个字母打出整个词"
        KeySlide.STROKE -> "打拼音时在键上划横竖撇点折筛字"
        KeySlide.HANDWRITING -> "没在打拼音时直接在键盘上写字"
        KeySlide.CURSOR -> "在键盘上左右横扫移动光标"
        KeySlide.OFF -> ""
    }

    private fun buildKeyboardLayout(): Map<String, Any?> = mapOf(
        "japaneseEnabled" to LanguagePreferences.japaneseOn(activity),
        "orientationLayouts" to OrientationLayouts.isEnabled(activity),
        "punctuationCandidate" to SettingsPreferences.isPunctuationCommitsCandidateEnabled(activity),
        "pairedSymbols" to SettingsPreferences.isPairedSymbolsEnabled(activity),
        "digitSmartPunctuation" to SettingsPreferences.isDigitSmartPunctuationEnabled(activity),
        "emojiReturn" to SettingsPreferences.isEmojiReturnAfterPickEnabled(activity),
        "enterSends" to SettingsPreferences.isEnterSendsEnabled(activity),
        "splitKeyboard" to SettingsPreferences.isSplitKeyboardEnabled(activity),
        "splitRightG" to SettingsPreferences.isSplitRightGEnabled(activity),
        "fillBlankAreas" to SettingsPreferences.isKeyboardBlankFilled(activity),
        "wideKeys" to SettingsPreferences.isWideKeysEnabled(activity),
        "evenMergedKeys" to SettingsPreferences.isEvenMergedKeysEnabled(activity),
        "zhuyinEnabled" to SchemaManager.isSchemaEnabled(activity, "zime_zhuyin"),
        "zhuyinAligned" to prefs.getBoolean(ZhuyinKeys.ALIGNED_LAYOUT_KEY, false),
        "autoNumberKeyboard" to SettingsPreferences.isAutoNumberKeyboardEnabled(activity),
        "keyboardPageMemory" to SettingsPreferences.isKeyboardPageMemoryEnabled(activity),
        "numberPadTop789" to SettingsPreferences.isNumberPadTop789(activity),
        "numberRow" to SettingsPreferences.isNumberRowEnabled(activity),
        "numberRowFullHeight" to SettingsPreferences.isNumberRowFullHeight(activity),
        "digitPhrases" to DigitPhrases.isEnabled(activity),
        "englishPhrases" to EnglishPhrases.isEnabled(activity),
        "numberHistory" to NumberHistory.isEnabled(activity),
    )

    private fun buildUpdateNotice(): Map<String, Any?>? {
        val state = AppUpdater.state.value
        val release = pendingUpdate(state) ?: return null
        val skipped = AppUpdater.skipped.value
        if (state is AppUpdateState.Available && AppUpdater.isSkipped(release, skipped)) return null
        val summary = release.notes.firstOrNull()
            ?.let { ReleaseNoteMarkdown.summary(it.markdown, maxChars = 40) }
            .orEmpty()
        val subtitle = when (state) {
            is AppUpdateState.Downloading ->
                if (state.total > 0) {
                    "下载进度 ${(state.downloaded * 100 / state.total).coerceIn(0, 100)}%，点击前往「关于」查看"
                } else {
                    "正在下载，点击前往「关于」查看"
                }
            is AppUpdateState.ReadyToInstall -> "下载完成，点击前往「关于」安装"
            else -> if (summary.isNotEmpty()) {
                "新内容：$summary"
            } else {
                "当前版本 ${BuildConfig.VERSION_NAME}，点击查看更新内容"
            }
        }
        return mapOf(
            "version" to release.version,
            "subtitle" to subtitle,
            "action" to if (state is AppUpdateState.Available) "notes" else "about",
            "metered" to (state is AppUpdateState.Available &&
                release.asset != null && AppUpdater.isMeteredNetwork(activity)),
            "hasAsset" to (release.asset != null),
            "assetBytes" to (release.asset?.sizeBytes ?: 0L),
            "pageUrl" to release.pageUrl,
            "notes" to release.notes.map { mapOf("version" to it.version, "markdown" to it.markdown) },
        )
    }

    private fun buildReleaseNotes(): Map<String, Any?> {
        return mapOf(
            "currentVersion" to BuildConfig.VERSION_NAME,
            "supported" to AppUpdater.supported,
            "promptEnabled" to ReleaseNotes.isPromptEnabled(activity),
            "seenVersion" to ReleaseNotes.seenVersion(activity),
            "releasesPage" to AppUpdateCatalog.releasesPage(DownloadMirrors.prefersDomestic(activity)),
            "notes" to ReleaseNotes.load(activity).map {
                mapOf("version" to it.version, "markdown" to it.markdown)
            },
        )
    }

    private fun openUri(url: String) {
        runCatching {
            activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
        }.onFailure {
            showToast("无法打开链接")
        }
    }

    private fun showToast(message: String) {
        android.widget.Toast.makeText(activity, message, android.widget.Toast.LENGTH_SHORT).show()
    }

    companion object {
        const val CHANNEL = "com.ziven.zime/settings"

        private val OBSERVED_KEYS = setOf(
            SettingsPreferences.KEY_STT_ENABLED,
            "dark_mode",
            "keyboard_theme",
            FrostedGlassPreferences.KEY_ENABLED,
            TypingStats.PREF_ENABLED,
            KeyboardInputPreferences.HANDWRITING_RECOGNIZE_EARLY_KEY,
            KeyboardInputPreferences.PEN_AUTO_HANDWRITING_KEY,
            KeyboardInputPreferences.STYLUS_FIELD_HANDWRITING_KEY,
            KeyboardInputPreferences.PEN_KEYBOARD_INK_KEY,
            "handwriting_pause_seconds",
            "handwriting_pause_seconds_v2",
            "handwriting_formula_delimiter",
        )

        private val ALLOWED_ROUTES = setOf(
            SettingsRoutes.TypingStats,
            SettingsRoutes.ClipboardSync,
            SettingsRoutes.Theme,
            SettingsRoutes.LayoutDisplay,
            "layout_input_qwerty",
            "layout_input_nine",
            "layout_input_glide",
            SettingsRoutes.KeyboardResize,
            SettingsRoutes.ToolbarArrange,
            SettingsRoutes.Dictionary,
            SettingsRoutes.CellDictionaries,
            SettingsRoutes.SpeechToText,
            SettingsRoutes.ClipboardPanel,
            SettingsRoutes.WebDav,
            SettingsRoutes.Backup,
            SettingsRoutes.About,
            SettingsRoutes.StorageSpace,
            SettingsRoutes.LogViewer,
            SettingsRoutes.Privacy,
            SettingsRoutes.Licenses,
            SettingsRoutes.Credits,
            SettingsRoutes.ModelLocal,
            "languages",
            SettingsRoutes.ChineseInput,
            SettingsRoutes.EnglishInput,
            SettingsRoutes.JapaneseInput,
            SettingsRoutes.DoublePinyin,
            SettingsRoutes.Schema,
            SettingsRoutes.SchemaImport,
        )
    }
}
