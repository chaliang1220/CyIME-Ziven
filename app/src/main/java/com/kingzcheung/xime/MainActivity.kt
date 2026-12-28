package com.kingzcheung.xime

import android.content.Intent
import android.Manifest
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.tappableElement
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.unit.dp
import androidx.core.view.WindowInsetsControllerCompat
import com.kingzcheung.xime.rime.RimeEngine
import com.kingzcheung.xime.settings.ImportManager
import com.kingzcheung.xime.settings.KeysConfigHelper
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.ui.settings.FlutterSettingsActivity
import com.kingzcheung.xime.ui.settings.SettingsRoutes
import com.kingzcheung.xime.ui.settings.NativeSettingsTool
import com.kingzcheung.xime.ui.settings.isNativeTool
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.withContext
import com.kingzcheung.xime.ui.settings.SetupWizardScreen
import com.kingzcheung.xime.ui.theme.XimeTheme
import com.kingzcheung.xime.util.PermissionHelper
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        dispatch(intent)
    }

    companion object {
        private const val TAG = "MainActivity"
        private const val ACTION_STYLUS_HANDWRITING_SETTINGS = "android.view.inputmethod.action.STYLUS_HANDWRITING_SETTINGS"
        /** A real permission dialog takes the user longer than this to answer. */
        private const val NO_DIALOG_MS = 500L

        /** 插件面板「设置」：直接进插件设置页，不经过详情页（11-03 要点两次设置）。 */
        const val EXTRA_OPEN_PLUGIN_SETTINGS = "open_plugin_settings"
        const val EXTRA_FLUTTER_INITIAL_ROUTE = "flutter_initial_route"

        internal fun destination(intent: Intent): String {
            intent.getStringExtra("open_plugin_id")?.takeIf { it.isNotBlank() }?.let {
                return pluginLaunchRoute(it, intent.getBooleanExtra(EXTRA_OPEN_PLUGIN_SETTINGS, false))
            }
            if (intent.action == ACTION_STYLUS_HANDWRITING_SETTINGS) return SettingsRoutes.Handwriting
            return when (val route = intent.getStringExtra("open_fragment")?.substringBefore('?')) {
                null, "" -> SettingsRoutes.Main
                "manage_dict" -> SettingsRoutes.Dictionary
                "model_management" -> SettingsRoutes.ModelLocal
                else -> route
            }
        }

        /** 打开插件时落到哪一页：一个插件一页，联网授权也在设置页；只有已下架的进详情页。[settings] 留着兼容旧调用。 */
        @Suppress("UNUSED_PARAMETER")
        fun pluginLaunchRoute(pluginId: String, settings: Boolean): String =
            com.kingzcheung.xime.ui.settings.pluginPageRoute(pluginId)

        /** 构造跳转到指定插件那一页的 Intent（联网被拦时，IME 等后台场景调用）。 */
        fun buildPluginAuthIntent(context: android.content.Context, pluginId: String): Intent {
            return Intent(context, MainActivity::class.java).apply {
                putExtra("open_fragment", "plugins")
                putExtra("open_plugin_id", pluginId)
                // 设置已打开时只带 NEW_TASK 不会调 onNewIntent，停在旧页面；和 settingsActivityIntent 一样复用。
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
        }

        /** 构造直接打开指定插件设置页的 Intent（键盘里插件面板的「设置」）。 */
        fun buildPluginSettingsIntent(context: android.content.Context, pluginId: String): Intent {
            return Intent(context, MainActivity::class.java).apply {
                putExtra("open_fragment", "plugins")
                putExtra("open_plugin_id", pluginId)
                putExtra(EXTRA_OPEN_PLUGIN_SETTINGS, true)
                // 设置已打开时只带 NEW_TASK 不会调 onNewIntent，停在旧页面；和 settingsActivityIntent 一样复用。
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
        }
    }

    override fun onDestroy() {
        prewarmScope.cancel()
        super.onDestroy()
    }
    
    private val permissionLauncher = registerForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { isGranted ->
        // Denied at once with no dialog: refused before with "don't ask again" (or twice on Android 11+). The
        // system will never ask again, so the only way left is the app's settings page; the user is sent there.
        val noDialog = !isGranted && !shouldShowRequestPermissionRationale(Manifest.permission.RECORD_AUDIO) &&
            android.os.SystemClock.uptimeMillis() - permissionAskedAt < NO_DIALOG_MS
        if (noDialog) {
            PermissionHelper.onSentToAppSettings()
            com.kingzcheung.xime.ui.i18n.UiToast.makeText(this, "麦克风权限之前被拒绝过，请在设置的「权限」里允许麦克风", Toast.LENGTH_LONG).show()
            try {
                // Its own task: finishAndRemoveTask below must not take the settings page with it.
                startActivity(Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    android.net.Uri.fromParts("package", packageName, null)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            } catch (e: Exception) { Log.w(TAG, "App settings page unavailable", e) }
        } else {
            PermissionHelper.onRecordAudioResult(isGranted)
            if (isGranted) {
                com.kingzcheung.xime.ui.i18n.UiToast.makeText(this, "麦克风权限已授权", Toast.LENGTH_SHORT).show()
            } else {
                com.kingzcheung.xime.ui.i18n.UiToast.makeText(this, "麦克风权限被拒绝，无法使用语音输入", Toast.LENGTH_SHORT).show()
            }
        }
        finishAndRemoveTask()
    }
    /** When the permission request started; a denial faster than this came without a dialog. */
    private var permissionAskedAt = 0L
    
    private val prewarmScope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    
    private fun prewarmKeyboardConfig() {
        if (RimeEngine.isInitialized()) return
        prewarmScope.launch {
            try {
                KeysConfigHelper.loadConfig(this@MainActivity)
            } catch (e: Exception) {
                Log.w(TAG, "Keyboard config pre-warm failed, will load on demand", e)
            }
        }
    }
    
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        com.kingzcheung.xime.ui.settings.SettingsRefreshRate.apply(this)
        
        // The Application owns engine preparation, including installation and deployment.
        prewarmKeyboardConfig()

        dispatch(intent)
    }

    private fun dispatch(intent: Intent) {
        if (forwardImageShare(intent)) return
        if (intent.action == Intent.ACTION_SEND || intent.action == Intent.ACTION_SEND_MULTIPLE) {
            importSharedFiles(intent)
            return
        }
        com.kingzcheung.xime.platform.ImeEnableRecovery.handleRestoreShortcut(this, intent)
        
        val requestPermission = intent?.getStringExtra("request_permission")
        if (requestPermission == PermissionHelper.PERMISSION_RECORD_AUDIO) {
            if (!PermissionHelper.hasRecordAudioPermission(this)) {
                permissionAskedAt = android.os.SystemClock.uptimeMillis()
                permissionLauncher.launch(Manifest.permission.RECORD_AUDIO)
            } else {
                PermissionHelper.onRecordAudioResult(true)
                com.kingzcheung.xime.ui.i18n.UiToast.makeText(this, "麦克风权限已授权", Toast.LENGTH_SHORT).show()
                finishAndRemoveTask()
            }
            return
        }
        
        com.kingzcheung.xime.model.DefaultModelInstaller.start(applicationContext)
        val route = destination(intent)
        if (SettingsPreferences.isSetupCompleted(this) && !isNativeTool(route)) {
            openFlutter(route)
            return
        }

        setContent { com.kingzcheung.xime.ui.i18n.ProvideUiTranslations {
            val context = this
            val setupCompleted = SettingsPreferences.isSetupCompleted(context)
            var showWizard by remember { mutableStateOf(!setupCompleted) }
            var showGuide by androidx.compose.runtime.saveable.rememberSaveable { mutableStateOf(false) }
            var darkMode by remember { mutableIntStateOf(SettingsPreferences.getEffectiveDarkMode(context)) }
            var keyboardTheme by remember { mutableStateOf(SettingsPreferences.getKeyboardTheme(context)) }

            // Theme changes can also come from the IME while this activity stays
            // open. Its existing composition must follow the same saved choice.
            DisposableEffect(context) {
                val preferences = SettingsPreferences.getPrefsPublic(context)
                val listener = android.content.SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
                    if (key == null || key == "keyboard_theme" || key == "dark_mode") {
                        darkMode = SettingsPreferences.getEffectiveDarkMode(context)
                        keyboardTheme = SettingsPreferences.getKeyboardTheme(context)
                    }
                }
                preferences.registerOnSharedPreferenceChangeListener(listener)
                onDispose { preferences.unregisterOnSharedPreferenceChangeListener(listener) }
            }
            
            val isDarkTheme = when (darkMode) {
                2 -> isSystemInDarkTheme()
                1 -> true
                else -> false
            }

            XimeTheme(darkTheme = isDarkTheme, themeId = keyboardTheme) {
                val view = LocalView.current
                if (!view.isInEditMode) {
                    DisposableEffect(isDarkTheme) {
                        val window = (view.context as? ComponentActivity)?.window
                        if (window != null) {
                            val controller = WindowInsetsControllerCompat(window, view)
                            controller.isAppearanceLightStatusBars = !isDarkTheme
                            controller.isAppearanceLightNavigationBars = !isDarkTheme
                        }
                        onDispose { }
                    }
                }

                val density = LocalDensity.current
                val navBarHeight = with(density) {
                    WindowInsets.navigationBars.getBottom(density).toDp()
                }
                // 系统在输入法窗口外画透明按钮时，设置项也不能从按钮后面透出来。
                val imeVisible = WindowInsets.ime.getBottom(density) > 0
                val scrimHeight = if (imeVisible) maxOf(navBarHeight, with(density) {
                    WindowInsets.tappableElement.getBottom(density).toDp()
                }) else if (navBarHeight > 0.dp) navBarHeight else 32.dp

                Box(modifier = Modifier.fillMaxSize()) {
                    com.kingzcheung.xime.ui.settings.SettingsWidthLimit {
                    when {
                        showWizard -> SetupWizardScreen(
                            onNavigateToSchemaSettings = { openFlutter("wizard_schema", keepCaller = true) },
                            onCompleted = {
                                showWizard = false
                                showGuide = !BuildConfig.ELDER && !com.kingzcheung.xime.model.SetupGuide.isShown(context)
                            },
                        )
                        showGuide -> com.kingzcheung.xime.ui.settings.SetupGuideScreen(
                            firstRun = true,
                            onDone = { showGuide = false },
                            onOpenRoute = { target ->
                                showGuide = false
                                if (isNativeTool(target)) {
                                    startActivity(Intent(context, MainActivity::class.java).putExtra("open_fragment", target))
                                    finish()
                                } else openFlutter(target)
                            },
                        )
                        isNativeTool(route) -> androidx.compose.runtime.key(route) {
                            NativeSettingsTool(route, onBack = { finish() }, onOpen = { target ->
                                if (isNativeTool(target)) {
                                    startActivity(Intent(context, MainActivity::class.java).putExtra("open_fragment", target))
                                } else openFlutter(target, keepCaller = true)
                            })
                        }
                        else -> LaunchedEffect(route) { openFlutter(route) }
                    }
                    }
                    Box(
                        Modifier.fillMaxWidth().height(scrimHeight)
                            .align(Alignment.BottomCenter)
                            .then(if (imeVisible) Modifier.background(androidx.compose.material3.MaterialTheme.colorScheme.surface)
                                else Modifier.background(Brush.verticalGradient(
                                    colors = listOf(Color.Transparent, if (isDarkTheme) Color.White.copy(alpha = 0.10f)
                                        else Color.Black.copy(alpha = 0.10f))
                                )))
                    )
                }
            }
        }}
    }

    private fun openFlutter(route: String, keepCaller: Boolean = false) {
        startActivity(Intent(this, FlutterSettingsActivity::class.java).apply {
            if (route != SettingsRoutes.Main) putExtra(EXTRA_FLUTTER_INITIAL_ROUTE, route)
        })
        if (!keepCaller) finish()
    }

    // Older share shortcuts may still target MainActivity explicitly.
    private fun forwardImageShare(source: Intent): Boolean {
        if (!source.type.orEmpty().startsWith("image/") ||
            (source.action != Intent.ACTION_SEND && source.action != Intent.ACTION_SEND_MULTIPLE)) return false
        val uri = ImageShareActivity.sharedImage(source)
        if (uri != null) {
            startActivity(Intent(this, ImageShareActivity::class.java).apply {
                action = Intent.ACTION_SEND
                type = source.type
                putExtra(Intent.EXTRA_STREAM, uri)
                clipData = android.content.ClipData.newRawUri("image", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            })
        } else Toast.makeText(this, "请一次分享一张图片", Toast.LENGTH_SHORT).show()
        finish()
        return true
    }

    // Finish only after all streams have been consumed: the sender's grants belong to this activity.
    private fun importSharedFiles(source: Intent) {
        val uris = runCatching {
            if (source.action == Intent.ACTION_SEND_MULTIPLE)
                androidx.core.content.IntentCompat.getParcelableArrayListExtra(source, Intent.EXTRA_STREAM, android.net.Uri::class.java).orEmpty()
            else listOfNotNull(androidx.core.content.IntentCompat.getParcelableExtra(source, Intent.EXTRA_STREAM, android.net.Uri::class.java))
        }.getOrDefault(emptyList()).filter { it.scheme == "content" }.distinct()
        lifecycleScope.launch {
            var pending = false
            val messages = uris.map { uri ->
                val result = withContext(Dispatchers.IO) {
                    runCatching { ImportManager.import(this@MainActivity, uri, fromOtherApp = true) }.getOrNull()
                }
                when (result) {
                    is ImportManager.ImportResult.Content -> {
                        if (result.pendingPackageId != null) pending = true
                        result.message
                    }
                    is ImportManager.ImportResult.Plugin -> "插件「${result.pluginInfo?.name}」已安装，尚未启用"
                    is ImportManager.ImportResult.Failed -> "导入失败：${result.reason}"
                    is ImportManager.ImportResult.Unsupported -> "不支持的文件类型"
                    null -> "文件导入失败"
                }
            }
            val message = messages.distinct().joinToString("；").ifEmpty { "未收到可导入的文件" }
            com.kingzcheung.xime.ui.i18n.UiToast.makeText(this@MainActivity, message, Toast.LENGTH_LONG).show()
            if (pending) openFlutter(SettingsRoutes.Schema) else finish()
        }
    }
}
