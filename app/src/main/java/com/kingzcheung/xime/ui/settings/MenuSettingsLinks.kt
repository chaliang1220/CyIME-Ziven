package com.kingzcheung.xime.ui.settings

import com.kingzcheung.xime.keyboard.ToolbarButton
import com.kingzcheung.xime.keyboard.ToolbarButtonItem

/** 直接使用路由，避免文案或语言变化导致长按失效。 */
private val menuRoutes: Map<ToolbarButton, String> = mapOf(
    ToolbarButton.SCHEMA to "languages",
    ToolbarButton.CLIPBOARD to SettingsRoutes.ClipboardSync,
    ToolbarButton.PHRASES to SettingsRoutes.ClipboardSync,
    ToolbarButton.FLOAT to SettingsRoutes.KeyboardResize,
    ToolbarButton.FLOATING to SettingsRoutes.KeyboardResize,
    ToolbarButton.ONE_HANDED to SettingsRoutes.KeyboardResize,
    ToolbarButton.ARRANGE to SettingsRoutes.ToolbarArrange,
    ToolbarButton.HANDWRITING_LOOKUP to SettingsRoutes.Handwriting,
    ToolbarButton.VOICE to SettingsRoutes.SpeechToText,
    ToolbarButton.TRANSCRIBE to SettingsRoutes.SpeechToText,
    ToolbarButton.SOUND to SettingsRoutes.KeyEffect,
    ToolbarButton.GLASS to SettingsRoutes.Theme,
    ToolbarButton.DAY_NIGHT to SettingsRoutes.Theme,
    ToolbarButton.INCOGNITO to SettingsRoutes.ClipboardSync,
    ToolbarButton.TRADITIONAL to SettingsRoutes.ChineseInput,
    ToolbarButton.GLIDE to "layout_input_glide",
    ToolbarButton.T9_FLICK to "layout_input_nine",
    ToolbarButton.FOURTEEN_SWIPE to SettingsRoutes.LayoutDisplay,
    ToolbarButton.KANA_HINTS to SettingsRoutes.JapaneseInput,
    ToolbarButton.FLICK_DISC to SettingsRoutes.LayoutDisplay,
    ToolbarButton.TYPO_REPORT to SettingsRoutes.TypoReport,
    ToolbarButton.FEEDBACK_LOG to SettingsRoutes.Feedback,
)

/** [item] 长按要去的设置；插件按钮去这个插件的那一页（[pluginPageRoute]）。没有对应设置时为 null。 */
internal fun menuSettingsEntry(item: ToolbarButtonItem): SettingsSearchEntry? = when (item) {
    is ToolbarButtonItem.Builtin ->
        menuRoutes[item.button]?.let { route -> SettingsSearchEntry(item.button.id, "", route, anchor = null) }
    is ToolbarButtonItem.Plugin -> SettingsSearchEntry(item.label, "", pluginPageRoute(item.pluginId), anchor = null)
    is ToolbarButtonItem.Blank -> null
}
