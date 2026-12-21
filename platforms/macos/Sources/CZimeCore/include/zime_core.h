#ifndef ZIME_CORE_H
#define ZIME_CORE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Free any heap-allocated UTF-8 string returned by zime-core FFI functions.
void zime_string_free(char *ptr);

/// Returns library version string (caller must free with zime_string_free).
char *zime_core_version(void);

/// Load custom phrases from `<user_dir>/custom_phrase.txt` as a JSON array.
/// Returns NULL on error. Caller must free with zime_string_free.
char *zime_phrases_load_json(const char *user_dir);

/// Save custom phrases JSON array to `<user_dir>/custom_phrase.txt`.
/// Returns 0 on success, non-zero on error.
int32_t zime_phrases_save_json(const char *user_dir, const char *phrases_json);

/// Export ZIME Portable Backup v1 JSON.
/// `prefs_json` is a JSON object with macOS/desktop shared preference fields.
/// Returns UTF-8 JSON string (caller must free) or NULL on error.
char *zime_backup_export_json(const char *prefs_json, const char *user_dir);

/// Import ZIME Portable Backup v1 JSON, merging phrases/dictionaries into `user_dir`.
/// Returns a JSON result object `{ "ok": true, "summary": {...}, "shared": {...}, "typing": {...} }`
/// or `{ "ok": false, "error": "..." }`. Caller must free with zime_string_free.
char *zime_backup_import_json(
    const char *backup_json,
    const char *user_dir,
    int32_t merge_phrases,
    int32_t merge_dictionaries
);

/// Build a validated protocol/clipboard-v1 JSON profile for `text` and optional `source`.
/// Returns JSON string (caller must free) or NULL if text is invalid/too large.
char *zime_clipboard_profile_create(const char *text, const char *source);

/// Validate a protocol/clipboard-v1 JSON payload (checks type, size <= 64KiB, no NUL, SHA-256).
/// Returns normalized JSON string (caller must free) or NULL if invalid.
char *zime_clipboard_profile_validate(const char *profile_json);

/// Generate a cryptographically random pairing code of `length` characters (16..128).
/// Caller must free with zime_string_free.
char *zime_clipboard_generate_pairing_code(uint32_t length);

/// Verify HTTP `Authorization: Basic ...` header for user `zime` and `pairing_code`.
/// Returns 1 if valid, 0 otherwise.
int32_t zime_clipboard_verify_basic_auth(const char *auth_header, const char *pairing_code);

#ifdef __cplusplus
}
#endif

#endif // ZIME_CORE_H
