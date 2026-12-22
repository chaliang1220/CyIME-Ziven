#include <jni.h>
#include <string>

extern "C" {
void zime_string_free(char* ptr);
char* zime_core_version(void);
char* zime_ai_polish_prompt(const char* style_id, const char* hotwords_json);
char* zime_typing_stats_merge_json(const char* snapshots_json);
}

static jstring takeRustString(JNIEnv* env, char* raw) {
    if (!raw) return env->NewStringUTF("");
    jstring result = env->NewStringUTF(raw);
    zime_string_free(raw);
    return result;
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeCoreVersion(JNIEnv* env, jclass) {
    return takeRustString(env, zime_core_version());
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeAiPolishPrompt(
    JNIEnv* env, jclass, jstring jStyle, jstring jHotwordsJson) {
    const char* style = jStyle ? env->GetStringUTFChars(jStyle, nullptr) : "smooth";
    const char* hotwords = jHotwordsJson ? env->GetStringUTFChars(jHotwordsJson, nullptr) : "[]";
    char* out = zime_ai_polish_prompt(style, hotwords);
    if (jStyle) env->ReleaseStringUTFChars(jStyle, style);
    if (jHotwordsJson) env->ReleaseStringUTFChars(jHotwordsJson, hotwords);
    return takeRustString(env, out);
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_kingzcheung_xime_core_ZimeCoreNative_nativeMergeTypingStatsJson(
    JNIEnv* env, jclass, jstring jSnapshotsJson) {
    const char* json = jSnapshotsJson ? env->GetStringUTFChars(jSnapshotsJson, nullptr) : "[]";
    char* out = zime_typing_stats_merge_json(json);
    if (jSnapshotsJson) env->ReleaseStringUTFChars(jSnapshotsJson, json);
    return takeRustString(env, out);
}
