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

    fun decodeTypingStatsJson(text: String): String? =
        if (available) runCatching { nativeDecodeTypingStatsJson(text).takeIf { it.isNotBlank() } }.getOrNull()
        else null

    fun encodeTypingStatsText(recordJson: String): String? =
        if (available) runCatching { nativeEncodeTypingStatsText(recordJson).takeIf { it.isNotBlank() } }.getOrNull()
        else null

    fun mergeTypingStatsTextsJson(textsJson: String): String? =
        if (available) runCatching { nativeMergeTypingStatsTextsJson(textsJson).takeIf { it.isNotBlank() } }.getOrNull()
        else null

    fun mergeTypingStatsRecordsJson(recordsJson: String): String? =
        if (available) runCatching { nativeMergeTypingStatsRecordsJson(recordsJson).takeIf { it.isNotBlank() } }.getOrNull()
        else null

    fun mergeTypingStatsBackupJson(localJson: String, backupJson: String): String? =
        if (available) runCatching { nativeMergeTypingStatsBackupJson(localJson, backupJson).takeIf { it.isNotBlank() } }.getOrNull()
        else null

    fun maxWithTypingStatsJson(aJson: String, bJson: String): String? =
        if (available) runCatching { nativeMaxWithTypingStatsJson(aJson, bJson).takeIf { it.isNotBlank() } }.getOrNull()
        else null

    fun phraseCodeValid(code: String): Boolean? =
        if (available) runCatching { nativePhraseCodeValid(code) }.getOrNull()
        else null

    fun syncEnvelopeEncodeB64(plain: String, passphrase: String): String? =
        if (available) runCatching { nativeSyncEnvelopeEncodeB64(plain, passphrase).takeIf { it.isNotBlank() } }.getOrNull()
        else null

    fun syncEnvelopeDecodeB64(encoded: String, passphrase: String): String? =
        if (available) runCatching { nativeSyncEnvelopeDecodeB64(encoded, passphrase).takeIf { it.isNotBlank() } }.getOrNull()
        else null

    @JvmStatic external fun nativeVoiceMemory(state: String, command: String): String
    @JvmStatic private external fun nativeCoreVersion(): String
    @JvmStatic private external fun nativeAiPolishPrompt(styleId: String, hotwordsJson: String): String
    @JvmStatic private external fun nativeMergeTypingStatsJson(snapshotsJson: String): String
    @JvmStatic private external fun nativeDecodeTypingStatsJson(text: String): String
    @JvmStatic private external fun nativeEncodeTypingStatsText(recordJson: String): String
    @JvmStatic private external fun nativeMergeTypingStatsTextsJson(textsJson: String): String
    @JvmStatic private external fun nativeMergeTypingStatsRecordsJson(recordsJson: String): String
    @JvmStatic private external fun nativeMergeTypingStatsBackupJson(localJson: String, backupJson: String): String
    @JvmStatic private external fun nativeMaxWithTypingStatsJson(aJson: String, bJson: String): String
    @JvmStatic private external fun nativePhraseCodeValid(code: String): Boolean
    @JvmStatic private external fun nativeSyncEnvelopeEncodeB64(plain: String, passphrase: String): String
    @JvmStatic private external fun nativeSyncEnvelopeDecodeB64(encoded: String, passphrase: String): String
}
