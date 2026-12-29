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
char *zime_voice_memory(const char *state, const char *command);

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

/// Build the AI polish system prompt for `style_id` and JSON array of hotwords.
/// Returns UTF-8 string (caller must free with zime_string_free).
char *zime_ai_polish_prompt(const char *style_id, const char *hotwords_json);

/// Returns 1 if `code` is a valid custom phrase code, 0 otherwise.
int32_t zime_phrase_code_valid(const char *code);

/// Merge an array of typing_stats v=1 wire texts (N-device G-Counter).
/// `snapshots_json` is a JSON array of strings.
/// Returns merged v=1 wire text (caller must free) or NULL on error.
char *zime_typing_stats_merge_json(const char *snapshots_json);

/// Decode a typing_stats v=1 wire text into the canonical camelCase JSON record.
/// Returns JSON record (caller must free) or NULL on error.
char *zime_typing_stats_decode_json(const char *text);

/// Encode a canonical camelCase JSON record back to typing_stats v=1 wire text.
/// Returns wire text (caller must free) or NULL on invalid JSON.
char *zime_typing_stats_encode_text(const char *record_json);

/// Decode and merge an array of typing_stats v=1 wire texts into JSON record.
/// `texts_json` is a JSON array of strings. Returns JSON record (caller must free) or NULL.
char *zime_typing_stats_merge_texts_json(const char *texts_json);

/// Merge an array of canonical JSON records (N-device G-Counter) into one JSON record.
/// `records_json` is a JSON array of record objects. Returns JSON record (caller must free) or NULL.
char *zime_typing_stats_merge_records_json(const char *records_json);

/// Merge a backup JSON record into the local JSON record without double counting.
/// Returns JSON `{ "record": <record>, "result": "EMPTY|ADDED|SAME|ALREADY" }` or NULL.
char *zime_typing_stats_merge_backup_json(const char *local_json, const char *backup_json);

/// Field-wise maximum of two canonical JSON records (same-lineage snapshot merge).
/// Returns JSON record (caller must free) or NULL.
char *zime_typing_stats_max_with_json(const char *a_json, const char *b_json);

/// Encode plain UTF-8 bytes into a ZIMEENC1 sync envelope (gzip + optional AES-256-GCM),
/// returned as base64. Caller must free with zime_string_free. NULL on error.
char *zime_sync_envelope_encode_b64(const char *plain, const char *passphrase);

/// Decode a base64 ZIMEENC1 sync envelope.
/// Returns JSON `{ "ok": true, "data": "..." }` or `{ "ok": false, "error": "..." }`.
/// Caller must free with zime_string_free.
char *zime_sync_envelope_decode_b64(const char *encoded, const char *passphrase);

#ifdef __cplusplus
}
#endif

#endif // ZIME_CORE_H
