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
import com.kingzcheung.xime.settings.AppLanguage
import com.kingzcheung.xime.settings.AppLanguages
import com.kingzcheung.xime.settings.FrostedGlassPreferences
import com.kingzcheung.xime.settings.LanUserDbSync
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.handwriting.FormulaRecognizer
import com.kingzcheung.xime.stats.TypingStats
import com.kingzcheung.xime.update.AppUpdateCatalog
import com.kingzcheung.xime.update.AppUpdateState
import com.kingzcheung.xime.update.AppUpdater
import com.kingzcheung.xime.update.ReleaseNoteMarkdown
import com.kingzcheung.xime.update.ReleaseNotes
import com.kingzcheung.xime.model.DownloadMirrors
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import com.kingzcheung.xime.ui.keyboard.FormulaDelimiter
import com.kingzcheung.xime.ui.keyboard.KeyboardInputPreferences
import com.kingzcheung.xime.ui.keyboard.normalizeHandwritingPause
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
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
    private var disposed = false
    @Volatile
    private var releaseNotesPrompt = false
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
        SentenceModelGuarantee.ensure(activity)
        AppUpdater.checkIfDue(activity)
        scope.launch { LanUserDbSync.syncIfDue(activity) }
    }

    fun notifyOverviewChanged() {
        if (disposed) return
        channel.invokeMethod("overviewChanged", buildOverview())
    }

    fun onResume() {
        if (disposed) return
        releaseNotesPrompt = ReleaseNotes.shouldPromptNow(activity)
        notifyOverviewChanged()
    }

    fun dispose() {
        disposed = true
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
