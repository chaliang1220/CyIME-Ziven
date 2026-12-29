#include <jni.h>
#include <string>

#include "zime_core.h"

static jstring takeRustString(JNIEnv* env, char* raw) {
    if (!raw) return env->NewStringUTF("");
    jstring result = env->NewStringUTF(raw);
    zime_string_free(raw);
    return result;
}

static std::string takeString(JNIEnv* env, jstring value, const char* fallback) {
    if (!value) return fallback;
    const char* chars = env->GetStringUTFChars(value, nullptr);
    std::string out = chars ? chars : fallback;
    if (chars) env->ReleaseStringUTFChars(value, chars);
    return out;
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeCoreVersion(JNIEnv* env, jclass) {
    return takeRustString(env, zime_core_version());
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeAiPolishPrompt(
    JNIEnv* env, jclass, jstring jStyle, jstring jHotwordsJson) {
    std::string style = takeString(env, jStyle, "smooth");
    std::string hotwords = takeString(env, jHotwordsJson, "[]");
    return takeRustString(env, zime_ai_polish_prompt(style.c_str(), hotwords.c_str()));
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeMergeTypingStatsJson(
    JNIEnv* env, jclass, jstring jSnapshotsJson) {
    std::string json = takeString(env, jSnapshotsJson, "[]");
    return takeRustString(env, zime_typing_stats_merge_json(json.c_str()));
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeDecodeTypingStatsJson(
    JNIEnv* env, jclass, jstring jText) {
    std::string text = takeString(env, jText, "");
    return takeRustString(env, zime_typing_stats_decode_json(text.c_str()));
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeEncodeTypingStatsText(
    JNIEnv* env, jclass, jstring jRecordJson) {
    std::string json = takeString(env, jRecordJson, "{}");
    return takeRustString(env, zime_typing_stats_encode_text(json.c_str()));
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeMergeTypingStatsTextsJson(
    JNIEnv* env, jclass, jstring jTextsJson) {
    std::string json = takeString(env, jTextsJson, "[]");
    return takeRustString(env, zime_typing_stats_merge_texts_json(json.c_str()));
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeMergeTypingStatsRecordsJson(
    JNIEnv* env, jclass, jstring jRecordsJson) {
    std::string json = takeString(env, jRecordsJson, "[]");
    return takeRustString(env, zime_typing_stats_merge_records_json(json.c_str()));
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeMergeTypingStatsBackupJson(
    JNIEnv* env, jclass, jstring jLocalJson, jstring jBackupJson) {
    std::string local = takeString(env, jLocalJson, "{}");
    std::string backup = takeString(env, jBackupJson, "{}");
    return takeRustString(env, zime_typing_stats_merge_backup_json(local.c_str(), backup.c_str()));
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeMaxWithTypingStatsJson(
    JNIEnv* env, jclass, jstring jAJson, jstring jBJson) {
    std::string a = takeString(env, jAJson, "{}");
    std::string b = takeString(env, jBJson, "{}");
    return takeRustString(env, zime_typing_stats_max_with_json(a.c_str(), b.c_str()));
}

extern "C" JNIEXPORT jboolean JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativePhraseCodeValid(
    JNIEnv* env, jclass, jstring jCode) {
    std::string code = takeString(env, jCode, "");
    return zime_phrase_code_valid(code.c_str()) ? JNI_TRUE : JNI_FALSE;
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeSyncEnvelopeEncodeB64(
    JNIEnv* env, jclass, jstring jPlain, jstring jPassphrase) {
    std::string plain = takeString(env, jPlain, "");
    std::string pass = takeString(env, jPassphrase, "");
    return takeRustString(env, zime_sync_envelope_encode_b64(plain.c_str(), pass.c_str()));
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeSyncEnvelopeDecodeB64(
    JNIEnv* env, jclass, jstring jEncoded, jstring jPassphrase) {
    std::string encoded = takeString(env, jEncoded, "");
    std::string pass = takeString(env, jPassphrase, "");
    return takeRustString(env, zime_sync_envelope_decode_b64(encoded.c_str(), pass.c_str()));
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeVoiceMemory(
        JNIEnv* env, jclass, jstring state, jstring command) {
    const auto previous = takeString(env, state, "{}");
    const auto request = takeString(env, command, "{}");
    return takeRustString(env, zime_voice_memory(previous.c_str(), request.c_str()));
}
