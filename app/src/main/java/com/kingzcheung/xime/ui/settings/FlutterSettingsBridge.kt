package com.kingzcheung.xime.ui.settings

import android.app.Activity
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
import com.kingzcheung.xime.model.ModelDownloadState
import com.kingzcheung.xime.model.ModelManager
import com.kingzcheung.xime.rime.AuxCodeComments
import com.kingzcheung.xime.settings.AppLanguage
import com.kingzcheung.xime.settings.CandidateCommentContent
import com.kingzcheung.xime.settings.CandidateCommentMode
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
import com.kingzcheung.xime.settings.LearnedMarkStyle
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.CustomLayoutActivity
import com.kingzcheung.xime.association.AssociationManager
import com.kingzcheung.xime.service.EnglishNextWords
import com.kingzcheung.xime.service.FeedbackManager
import com.kingzcheung.xime.handwriting.FormulaRecognizer
import com.kingzcheung.xime.keyboard.DeleteRepeatSpeed
import com.kingzcheung.xime.platform.AndroidPlatform
import com.kingzcheung.xime.service.DigitPhrases
import com.kingzcheung.xime.service.EnglishPhrases
import com.kingzcheung.xime.service.NumberHistory
import com.kingzcheung.xime.service.ZhuyinKeys
import com.kingzcheung.xime.settings.LanguagePreferences
import com.kingzcheung.xime.settings.OrientationLayouts
import com.kingzcheung.xime.settings.SchemaManager
import com.kingzcheung.xime.stats.TypingStats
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
        scope.cancel()
        prefs.unregisterOnSharedPreferenceChangeListener(listener)
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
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
                val release = (AppUpdater.state.value as? AppUpdateState.Available)?.release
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
                openUri(uri.toString())
                result.success(null)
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
            SettingsRoutes.KeyEffect,
            SettingsRoutes.LayoutDisplay,
            "${SettingsRoutes.LayoutDisplay}?page=gestures",
            "${SettingsRoutes.LayoutDisplay}?page=candidates",
            "${SettingsRoutes.LayoutDisplay}?page=bottom_gap",
            "${SettingsRoutes.LayoutDisplay}?page=key_tips",
            "layout_input_qwerty",
            "layout_input_nine",
            "layout_input_glide",
            SettingsRoutes.KeyboardResize,
            SettingsRoutes.ToolbarArrange,
            SettingsRoutes.Dictionary,
            SettingsRoutes.SpeechToText,
            SettingsRoutes.ClipboardPanel,
            SettingsRoutes.SmartPrediction,
            SettingsRoutes.Handwriting,
            SettingsRoutes.HandwritingTraining,
            SettingsRoutes.HandwritingContribute,
            SettingsRoutes.HardwareKeyboard,
            SettingsRoutes.Market,
            SettingsRoutes.Backup,
            SettingsRoutes.Performance,
            SettingsRoutes.About,
            SettingsRoutes.ModelLocal,
            SettingsRoutes.ReleaseNotes,
            "languages",
        )
    }
}
