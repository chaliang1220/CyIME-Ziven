use base64::engine::general_purpose::STANDARD as BASE64;
use base64::Engine;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

pub const MAX_TEXT_BYTES: usize = 65_536;
pub const MAX_BODY_BYTES: usize = 262_144;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ClipboardProfileV1 {
    #[serde(rename = "type")]
    pub kind: String,
    pub has_data: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub data_name: Option<String>,
    pub text: String,
    pub size: usize,
    pub hash: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub source: Option<String>,
}

pub fn sha256_hex(bytes: &[u8]) -> String {
    let digest = Sha256::digest(bytes);
    let mut s = String::with_capacity(64);
    for b in digest {
        use std::fmt::Write;
        let _ = write!(&mut s, "{b:02x}");
    }
    s
}

impl ClipboardProfileV1 {
    pub fn create(text: &str, source: Option<&str>) -> Option<Self> {
        if text.is_empty() || text.trim().is_empty() || text.contains('\0') {
            return None;
        }
        let bytes = text.as_bytes();
        if bytes.len() > MAX_TEXT_BYTES {
            return None;
        }
        if let Some(src) = source {
            if src.chars().count() > 128 {
                return None;
            }
        }
        Some(Self {
            kind: "text".to_string(),
            has_data: false,
            data_name: None,
            text: text.to_string(),
            size: bytes.len(),
            hash: sha256_hex(bytes),
            source: source.map(|s| s.to_string()),
        })
    }

    pub fn is_valid(&self) -> bool {
        if self.kind != "text" || self.has_data || self.data_name.is_some() {
            return false;
        }
        if self.text.is_empty() || self.text.trim().is_empty() || self.text.contains('\0') {
            return false;
        }
        let bytes = self.text.as_bytes();
        if bytes.len() > MAX_TEXT_BYTES || self.size != bytes.len() {
            return false;
        }
        if self.hash.to_ascii_lowercase() != sha256_hex(bytes) {
            return false;
        }
        if let Some(src) = &self.source {
            if src.chars().count() > 128 {
                return false;
            }
        }
        true
    }
}

pub fn generate_pairing_code(length: usize) -> Option<String> {
    const ALPHABET: &[u8] = b"abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    let clamped = length.clamp(16, 128);
    let mut raw = vec![0u8; clamped];
    for _ in 0..3 {
        if getrandom::getrandom(&mut raw).is_ok() {
            return Some(
                raw.into_iter()
                    .map(|b| ALPHABET[(b as usize) % ALPHABET.len()] as char)
                    .collect(),
            );
        }
    }
    None
}

pub fn verify_basic_auth(auth_header: &str, pairing_code: &str) -> bool {
    if pairing_code.len() < 16 || pairing_code.len() > 128 {
        return false;
    }
    let expected_raw = format!("cyime:{pairing_code}");
    let expected_header = format!("Basic {}", BASE64.encode(expected_raw.as_bytes()));
    constant_time_eq(auth_header.as_bytes(), expected_header.as_bytes())
}

fn constant_time_eq(a: &[u8], b: &[u8]) -> bool {
    if a.len() != b.len() {
        return false;
    }
    let mut diff = 0u8;
    for (&x, &y) in a.iter().zip(b.iter()) {
        diff |= x ^ y;
    }
    diff == 0
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn clipboard_profile_and_auth() {
        let p = ClipboardProfileV1::create("你好 CyIME 🚀", Some("CyIME-macOS")).unwrap();
        assert!(p.is_valid());
        assert_eq!(p.size, "你好 CyIME 🚀".len());

        let mut tampered = p.clone();
        tampered.text = "tampered".to_string();
        assert!(!tampered.is_valid());

        let code = generate_pairing_code(24).expect("getrandom should succeed in tests");
        assert_eq!(code.len(), 24);
        let auth = format!("Basic {}", BASE64.encode(format!("cyime:{code}")));
        assert!(verify_basic_auth(&auth, &code));
        assert!(!verify_basic_auth(&auth, "wrong_pairing_code_123456"));
    }
}
