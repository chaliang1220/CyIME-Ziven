package com.kingzcheung.xime.model

import android.content.Context
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.speech.AsrModelManager
import com.kingzcheung.xime.speech.SpeechModelCatalog
import com.kingzcheung.xime.speech.SpeechModelSelection
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/** Cross-process, device-only evidence. A marker contains no text, audio or handwriting. */
internal object ModelUsage {
    private val recent = ConcurrentHashMap<String, Long>()
    private val writer = Executors.newSingleThreadExecutor()
    private val valid = Regex("[a-zA-Z0-9_-]{1,96}")
    private fun marker(context: Context, id: String) = File(context.noBackupFilesDir, "model-usage/$id")

    fun result(context: Context, id: String) {
        val now = System.currentTimeMillis()
        if (now - (recent[id] ?: 0L) in 0 until 60_000L || !valid.matches(id)) return
        recent[id] = now
        writer.execute {
            runCatching {
                if (SettingsPreferences.isIncognito(context)) return@runCatching
                val file = marker(context, id)
                file.parentFile?.mkdirs()
                file.createNewFile()
                file.setLastModified(now)
            }
        }
    }

    fun lastResult(context: Context, id: String): Long =
        if (valid.matches(id)) marker(context, id).lastModified() else 0L

    fun speechRoles(context: Context, installed: Set<String>): Map<String, String> {
        if (!SettingsPreferences.isSttEnabled(context)) return emptyMap()
        val manager = AsrModelManager(context)
        val roles = mutableMapOf<String, MutableList<String>>()
        for (language in com.kingzcheung.xime.settings.InputLanguage.speech) {
            val mode = runCatching { manager.getSelectedModelId(language) }.getOrNull() ?: continue
            val plan = SpeechModelSelection.pipeline(mode, language.id == "zh",
                SettingsPreferences.isSttWholeSentence(context), SpeechModelCatalog.XASR in installed,
                SettingsPreferences.getSttWholeFinalizer(context))
            fun add(id: String, use: String) {
                roles.getOrPut(id) { mutableListOf() }.add(language.displayName + use)
            }
            if (plan.preview != null && plan.preview != plan.finalizer) add(plan.preview, "预览")
            add(plan.finalizer, if (plan.preview == null || plan.preview == plan.finalizer) "识别" else "定稿")
        }
        return roles.mapValues { "本地方案 · " + it.value.joinToString("、") }
    }
}
