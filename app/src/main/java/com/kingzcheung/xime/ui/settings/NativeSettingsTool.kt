package com.kingzcheung.xime.ui.settings

import androidx.compose.runtime.Composable
import com.kingzcheung.xime.keyboard.KeyboardPanelLaunch

/** Standalone IME tools. None of these owns a settings home or a navigation stack. */
internal fun isNativeTool(route: String): Boolean = when (route.substringBefore('/')) {
    SettingsRoutes.KeyboardResize, SettingsRoutes.ToolbarArrange, SettingsRoutes.Handwriting,
    "plugin_market", SettingsRoutes.Plugins, SettingsRoutes.SetupGuide, SettingsRoutes.Feedback, SettingsRoutes.TypoReport, SettingsRoutes.Performance -> true
    SettingsRoutes.PluginSettings, "schema_market_detail", "plugin_detail", "model_market_detail" -> route.substringAfter('/', "").isNotBlank()
    else -> false
}

@Composable
internal fun NativeSettingsTool(route: String, onBack: () -> Unit, onOpen: (String) -> Unit) {
    val id = route.substringAfter('/', "")
    when (route.substringBefore('/')) {
        SettingsRoutes.KeyboardResize -> KeyboardPanelSettingsContent(KeyboardPanelLaunch.Panel.RESIZE, onBack)
        SettingsRoutes.ToolbarArrange -> KeyboardPanelSettingsContent(KeyboardPanelLaunch.Panel.ARRANGE, onBack)
        SettingsRoutes.Handwriting -> HandwritingSettingsContent(onBack, onOpenModels = { onOpen(SettingsRoutes.ModelLocal) })
        SettingsRoutes.Performance -> PerformanceSettingsContent(onBack)
        SettingsRoutes.SetupGuide -> SetupGuideScreen(
            firstRun = false,
            onDone = onBack,
            onOpenPerformance = { onOpen(SettingsRoutes.Performance) },
            onOpenRoute = onOpen,
        )
        SettingsRoutes.Feedback -> FeedbackScreen(onBack)
        SettingsRoutes.TypoReport -> TypoReportScreen(onBack)
        SettingsRoutes.PluginSettings -> PluginSettingsContent(id, onBack)
        "plugin_detail" -> PluginDetailContent(id, onBack) { onOpen(pluginPageRoute(it)) }
        "model_market_detail" -> MarketModelDetailContent(id, onBack)
        "schema_market_detail" -> MarketSchemeDetailContent(id, onBack)
        "plugin_market" -> MarketHubContent(
            onBack = onBack,
            initialTab = 2,
            onNavigateToDetail = { onOpen("schema_market_detail/$it") },
            onNavigateToModelDetail = { onOpen("model_market_detail/$it") },
            onNavigateToPluginDetail = { onOpen("plugin_detail/$it") },
            onNavigateToPlugins = onBack,
            onNavigateToLocal = { onOpen(SettingsRoutes.Schema) },
            onNavigateToModelLocal = { onOpen(SettingsRoutes.ModelLocal) },
            onNavigateToLanguages = { onOpen("languages") },
        )
        SettingsRoutes.Plugins -> PluginsSettingsContent(
            onBack = onBack,
            onNavigateToPluginMarket = { onOpen("plugin_market") },
            onNavigateToPluginSettings = { onOpen(pluginPageRoute(it)) },
            onNavigateToPluginDetail = { onOpen("plugin_detail/$it") },
            onNavigateToSpeechToText = { onOpen(SettingsRoutes.SpeechToText) },
            onNavigateToClipboardSync = { onOpen(SettingsRoutes.ClipboardSync) },
        )
    }
}
