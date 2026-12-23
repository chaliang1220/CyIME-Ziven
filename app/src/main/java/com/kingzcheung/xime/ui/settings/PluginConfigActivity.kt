package com.kingzcheung.xime.ui.settings

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.kingzcheung.xime.plugin.core.config.IPluginConfigurable
import com.kingzcheung.xime.plugin.core.runtime.PluginManager
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.ui.i18n.ProvideUiTranslations
import com.kingzcheung.xime.ui.theme.XimeTheme

/** Opens a plugin's settings form for the Flutter clipboard sync page. */
class PluginConfigActivity : ComponentActivity() {
    @OptIn(ExperimentalMaterial3Api::class)
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val pluginId = intent.getStringExtra(EXTRA_PLUGIN_ID).orEmpty()
        setContent {
            ProvideUiTranslations {
                val darkMode = SettingsPreferences.getEffectiveDarkMode(this)
                val darkTheme = when (darkMode) {
                    2 -> isSystemInDarkTheme()
                    1 -> true
                    else -> false
                }
                XimeTheme(
                    darkTheme = darkTheme,
                    themeId = SettingsPreferences.getKeyboardTheme(this),
                ) {
                    val plugin = remember(pluginId) {
                        PluginManager.getPluginInstance(pluginId) as? IPluginConfigurable
                    }
                    val pluginName = remember(pluginId) {
                        PluginManager.getAllInstallPlugins()
                            .firstOrNull { it.id == pluginId }
                            ?.name
                            ?.ifBlank { pluginId }
                            ?: pluginId
                    }
                    if (plugin == null) {
                        Scaffold(
                            topBar = {
                                TopAppBar(
                                    title = { Text(pluginName) },
                                    navigationIcon = {
                                        IconButton(onClick = { finish() }) {
                                            Icon(
                                                Icons.AutoMirrored.Filled.ArrowBack,
                                                contentDescription = "返回",
                                            )
                                        }
                                    },
                                )
                            },
                        ) { padding ->
                            Box(
                                Modifier
                                    .fillMaxSize()
                                    .padding(padding)
                                    .padding(16.dp),
                            ) {
                                Text("插件没有加载，请重新启用后再试。")
                            }
                        }
                    } else {
                        PluginConfigFormScreen(
                            pluginId = pluginId,
                            plugin = plugin,
                            pluginName = pluginName,
                            onBack = { finish() },
                        )
                    }
                }
            }
        }
    }

    companion object {
        const val EXTRA_PLUGIN_ID = "plugin_id"
    }
}
