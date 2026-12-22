package com.kingzcheung.xime.core

/**
 * Android JNI bridge into ZIME's shared Rust core (`shared/core` / `libzime_core.a`).
 * Falls back gracefully if the native library is unavailable on a given ABI.
 */
object ZimeCoreNative {
    @Volatile
    var available: Boolean = false
        private set

    init {
        available = runCatching {
            System.loadLibrary("zime_core_jni")
            true
        }.getOrDefault(false)
    }

    fun coreVersion(): String? = if (available) runCatching { nativeCoreVersion() }.getOrNull() else null

    fun aiPolishPrompt(styleId: String, hotwordsJson: String): String? =
        if (available) runCatching { nativeAiPolishPrompt(styleId, hotwordsJson).takeIf { it.isNotBlank() } }.getOrNull()
        else null

    fun mergeTypingStatsJson(snapshotsJson: String): String? =
        if (available) runCatching { nativeMergeTypingStatsJson(snapshotsJson).takeIf { it.isNotBlank() } }.getOrNull()
        else null

    @JvmStatic private external fun nativeCoreVersion(): String
    @JvmStatic private external fun nativeAiPolishPrompt(styleId: String, hotwordsJson: String): String
    @JvmStatic private external fun nativeMergeTypingStatsJson(snapshotsJson: String): String
}
