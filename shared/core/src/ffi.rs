use crate::backup::{
    export_backup_json, import_backup_json, load_custom_phrases, save_custom_phrases, BackupPhrase,
};
use crate::clipboard::{generate_pairing_code, verify_basic_auth, ClipboardProfileV1};
use crate::CORE_VERSION;
use std::ffi::{CStr, CString};
use std::os::raw::c_char;
use std::path::Path;
use std::ptr;

fn to_c_string(s: String) -> *mut c_char {
    CString::new(s)
        .map(CString::into_raw)
        .unwrap_or(ptr::null_mut())
}

unsafe fn from_c_str<'a>(ptr: *const c_char) -> Option<&'a str> {
    if ptr.is_null() {
        return None;
    }
    CStr::from_ptr(ptr).to_str().ok()
}

#[no_mangle]
pub unsafe extern "C" fn zime_string_free(ptr: *mut c_char) {
    if !ptr.is_null() {
        let _ = CString::from_raw(ptr);
    }
}

#[no_mangle]
pub extern "C" fn zime_core_version() -> *mut c_char {
    to_c_string(CORE_VERSION.to_string())
}

#[no_mangle]
pub unsafe extern "C" fn zime_phrases_load_json(user_dir: *const c_char) -> *mut c_char {
    let Some(dir) = from_c_str(user_dir) else {
        return ptr::null_mut();
    };
    let phrases = load_custom_phrases(Path::new(dir));
    match serde_json::to_string(&phrases) {
        Ok(json) => to_c_string(json),
        Err(_) => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_phrases_save_json(
    user_dir: *const c_char,
    phrases_json: *const c_char,
) -> i32 {
    let (Some(dir), Some(json)) = (from_c_str(user_dir), from_c_str(phrases_json)) else {
        return -1;
    };
    let Ok(phrases) = serde_json::from_str::<Vec<BackupPhrase>>(json) else {
        return -2;
    };
    match save_custom_phrases(Path::new(dir), &phrases) {
        Ok(()) => 0,
        Err(_) => -3,
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_backup_export_json(
    prefs_json: *const c_char,
    user_dir: *const c_char,
) -> *mut c_char {
    let (Some(prefs), Some(dir)) = (from_c_str(prefs_json), from_c_str(user_dir)) else {
        return ptr::null_mut();
    };
    match export_backup_json(prefs, Path::new(dir)) {
        Ok(json) => to_c_string(json),
        Err(_) => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_backup_import_json(
    backup_json: *const c_char,
    user_dir: *const c_char,
    merge_phrases: i32,
    merge_dictionaries: i32,
) -> *mut c_char {
    let (Some(json), Some(dir)) = (from_c_str(backup_json), from_c_str(user_dir)) else {
        return ptr::null_mut();
    };
    let payload = import_backup_json(json, Path::new(dir), merge_phrases != 0, merge_dictionaries != 0);
    match serde_json::to_string(&payload) {
        Ok(out) => to_c_string(out),
        Err(_) => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_clipboard_profile_create(
    text: *const c_char,
    source: *const c_char,
) -> *mut c_char {
    let Some(t) = from_c_str(text) else {
        return ptr::null_mut();
    };
    let src = from_c_str(source);
    let Some(profile) = ClipboardProfileV1::create(t, src) else {
        return ptr::null_mut();
    };
    match serde_json::to_string(&profile) {
        Ok(out) => to_c_string(out),
        Err(_) => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_clipboard_profile_validate(
    profile_json: *const c_char,
) -> *mut c_char {
    let Some(json) = from_c_str(profile_json) else {
        return ptr::null_mut();
    };
    if json.len() > crate::clipboard::MAX_BODY_BYTES {
        return ptr::null_mut();
    }
    let Ok(profile) = serde_json::from_str::<ClipboardProfileV1>(json) else {
        return ptr::null_mut();
    };
    if !profile.is_valid() {
        return ptr::null_mut();
    }
    match serde_json::to_string(&profile) {
        Ok(out) => to_c_string(out),
        Err(_) => ptr::null_mut(),
    }
}

#[no_mangle]
pub extern "C" fn zime_clipboard_generate_pairing_code(length: u32) -> *mut c_char {
    match generate_pairing_code(length as usize) {
        Some(code) => to_c_string(code),
        None => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_clipboard_verify_basic_auth(
    auth_header: *const c_char,
    pairing_code: *const c_char,
) -> i32 {
    let (Some(auth), Some(code)) = (from_c_str(auth_header), from_c_str(pairing_code)) else {
        return 0;
    };
    if verify_basic_auth(auth, code) {
        1
    } else {
        0
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_ai_polish_prompt(
    style_id: *const c_char,
    hotwords_json: *const c_char,
) -> *mut c_char {
    let style = from_c_str(style_id).unwrap_or("smooth");
    let words_owned: Vec<String> = from_c_str(hotwords_json)
        .and_then(|j| serde_json::from_str::<Vec<String>>(j).ok())
        .unwrap_or_default();
    let refs: Vec<&str> = words_owned.iter().map(String::as_str).collect();
    to_c_string(crate::ai_prompt::polish_system_prompt(style, &refs))
}

#[no_mangle]
pub unsafe extern "C" fn zime_phrase_code_valid(code: *const c_char) -> i32 {
    let Some(code) = from_c_str(code) else {
        return 0;
    };
    if crate::backup::is_valid_phrase_code(code) {
        1
    } else {
        0
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_typing_stats_merge_json(
    snapshots_json: *const c_char,
) -> *mut c_char {
    let Some(json) = from_c_str(snapshots_json) else {
        return ptr::null_mut();
    };
    match crate::typing_stats::merge_typing_stats_json(json) {
        Some(out) => to_c_string(out),
        None => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_typing_stats_decode_json(text: *const c_char) -> *mut c_char {
    let Some(text) = from_c_str(text) else {
        return ptr::null_mut();
    };
    to_c_string(crate::typing_stats::decode_to_json(text))
}

#[no_mangle]
pub unsafe extern "C" fn zime_typing_stats_encode_text(record_json: *const c_char) -> *mut c_char {
    let Some(json) = from_c_str(record_json) else {
        return ptr::null_mut();
    };
    match crate::typing_stats::encode_from_json(json) {
        Some(text) => to_c_string(text),
        None => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_typing_stats_merge_texts_json(
    texts_json: *const c_char,
) -> *mut c_char {
    let Some(json) = from_c_str(texts_json) else {
        return ptr::null_mut();
    };
    match crate::typing_stats::merge_texts_to_json(json) {
        Some(out) => to_c_string(out),
        None => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_typing_stats_merge_records_json(
    records_json: *const c_char,
) -> *mut c_char {
    let Some(json) = from_c_str(records_json) else {
        return ptr::null_mut();
    };
    match crate::typing_stats::merge_records_json(json) {
        Some(out) => to_c_string(out),
        None => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_typing_stats_merge_backup_json(
    local_json: *const c_char,
    backup_json: *const c_char,
) -> *mut c_char {
    let (Some(local), Some(backup)) = (from_c_str(local_json), from_c_str(backup_json)) else {
        return ptr::null_mut();
    };
    match crate::typing_stats::merge_backup_json(local, backup) {
        Some(out) => to_c_string(out),
        None => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_typing_stats_max_with_json(
    a_json: *const c_char,
    b_json: *const c_char,
) -> *mut c_char {
    let (Some(a), Some(b)) = (from_c_str(a_json), from_c_str(b_json)) else {
        return ptr::null_mut();
    };
    match crate::typing_stats::max_with_json(a, b) {
        Some(out) => to_c_string(out),
        None => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_sync_envelope_encode_b64(
    plain: *const c_char,
    passphrase: *const c_char,
) -> *mut c_char {
    let Some(plain) = from_c_str(plain) else {
        return ptr::null_mut();
    };
    let pass = from_c_str(passphrase).unwrap_or("");
    match crate::sync_envelope::encode_base64(plain.as_bytes(), pass) {
        Ok(encoded) => to_c_string(encoded),
        Err(_) => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn zime_sync_envelope_decode_b64(
    encoded: *const c_char,
    passphrase: *const c_char,
) -> *mut c_char {
    let result = match (from_c_str(encoded), from_c_str(passphrase)) {
        (Some(encoded), pass) => match crate::sync_envelope::decode_base64(encoded, pass.unwrap_or("")) {
            Ok(bytes) => match String::from_utf8(bytes) {
                Ok(text) => serde_json::json!({"ok": true, "data": text}),
                Err(_) => serde_json::json!({"ok": false, "error": "同步信封内容不是有效 UTF-8"}),
            },
            Err(error) => serde_json::json!({"ok": false, "error": error}),
        },
        (None, _) => serde_json::json!({"ok": false, "error": "缺少同步信封参数"}),
    };
    to_c_string(result.to_string())
}

#[no_mangle]
pub unsafe extern "C" fn zime_voice_memory(
    state: *const c_char,
    command: *const c_char,
) -> *mut c_char {
    let (Some(state), Some(command)) = (from_c_str(state), from_c_str(command)) else {
        return ptr::null_mut();
    };
    to_c_string(
        crate::voice_memory::run(state, command)
            .unwrap_or_else(|e| serde_json::json!({"error":e}).to_string()),
    )
}
