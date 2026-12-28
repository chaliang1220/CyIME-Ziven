package com.kingzcheung.xime.ui.settings


/** 备份页记住的选项。 */
internal object BackupChoices {
    const val KEY_INCLUDE_PERSONAL = "backup_include_personal"
    fun includePersonal(context: android.content.Context): Boolean =
        com.kingzcheung.xime.settings.SettingsPreferences.getPrefsPublic(context).getBoolean(KEY_INCLUDE_PERSONAL, false)
    fun setIncludePersonal(context: android.content.Context, include: Boolean) {
        com.kingzcheung.xime.settings.SettingsPreferences.getPrefsPublic(context).edit()
            .putBoolean(KEY_INCLUDE_PERSONAL, include).apply()
    }

    /** 「包含剪贴板历史」，默认关（用户 11-11 转述）；固定和分组的记录不看它，总会备份。 */
    const val KEY_INCLUDE_CLIPBOARD_HISTORY = "backup_include_clipboard_history"
    fun includeClipboardHistory(context: android.content.Context): Boolean =
        com.kingzcheung.xime.settings.SettingsPreferences.getPrefsPublic(context).getBoolean(KEY_INCLUDE_CLIPBOARD_HISTORY, false)
    fun setIncludeClipboardHistory(context: android.content.Context, include: Boolean) {
        com.kingzcheung.xime.settings.SettingsPreferences.getPrefsPublic(context).edit()
            .putBoolean(KEY_INCLUDE_CLIPBOARD_HISTORY, include).apply()
    }
}
