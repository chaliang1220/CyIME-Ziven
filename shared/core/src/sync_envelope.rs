use aes_gcm::aead::{Aead, KeyInit};
use aes_gcm::{Aes256Gcm, Nonce};
use base64::engine::general_purpose::STANDARD;
use base64::Engine as _;
use flate2::read::GzDecoder;
use flate2::write::GzEncoder;
use flate2::Compression;
use sha2::{Digest, Sha256};
use std::io::{Read, Write};

const MAGIC: &[u8; 8] = b"ZIMEENC1";
const KEY_PREFIX: &str = "zime-e2ee-v1:";
const NONCE_LEN: usize = 12;
const TAG_LEN: usize = 16;

fn derive_key(passphrase: &str) -> [u8; 32] {
    let mut hasher = Sha256::new();
    hasher.update(KEY_PREFIX.as_bytes());
    hasher.update(passphrase.as_bytes());
    hasher.finalize().into()
}

fn gzip_compress(data: &[u8]) -> Result<Vec<u8>, String> {
    let mut encoder = GzEncoder::new(Vec::new(), Compression::default());
    encoder
        .write_all(data)
        .map_err(|_| "同步信封 Gzip 压缩失败".to_string())?;
    encoder
        .finish()
        .map_err(|_| "同步信封 Gzip 压缩失败".to_string())
}

fn gzip_decompress(data: &[u8]) -> Result<Vec<u8>, String> {
    let mut decoder = GzDecoder::new(data);
    let mut out = Vec::new();
    decoder
        .read_to_end(&mut out)
        .map_err(|_| "云端 Gzip 压缩数据解压失败".to_string())?;
    Ok(out)
}

/// Wire-compatible with macOS `SyncEnvelope.swift` and Android `SyncEnvelope.kt`:
/// optional RFC 1952 gzip (>256 bytes, only when smaller), optional
/// `ZIMEENC1` + 12-byte nonce + AES-256-GCM ciphertext + 16-byte tag.
pub fn encode(plain: &[u8], passphrase: &str) -> Result<Vec<u8>, String> {
    let trimmed = passphrase.trim();
    let payload = if plain.len() > 256 {
        let gz = gzip_compress(plain)?;
        if gz.len() < plain.len() {
            gz
        } else {
            plain.to_vec()
        }
    } else {
        plain.to_vec()
    };
    if trimmed.is_empty() {
        return Ok(payload);
    }
    let key = derive_key(trimmed);
    let cipher = Aes256Gcm::new_from_slice(&key)
        .map_err(|_| "无法初始化 AES-256-GCM 加密器".to_string())?;
    let mut nonce = [0u8; NONCE_LEN];
    getrandom::getrandom(&mut nonce).map_err(|_| "无法生成随机 Nonce".to_string())?;
    let ciphertext_and_tag = cipher
        .encrypt(Nonce::from_slice(&nonce), payload.as_ref())
        .map_err(|_| "同步信封加密失败".to_string())?;
    let mut out = Vec::with_capacity(MAGIC.len() + NONCE_LEN + ciphertext_and_tag.len());
    out.extend_from_slice(MAGIC);
    out.extend_from_slice(&nonce);
    out.extend_from_slice(&ciphertext_and_tag);
    Ok(out)
}

pub fn decode(raw: &[u8], passphrase: &str) -> Result<Vec<u8>, String> {
    let trimmed = passphrase.trim();
    let payload = if raw.len() >= MAGIC.len() && &raw[..MAGIC.len()] == MAGIC {
        if trimmed.is_empty() {
            return Err("云端数据已端到端加密，请先填写同步加密口令".to_string());
        }
        if raw.len() < MAGIC.len() + NONCE_LEN + TAG_LEN {
            return Err("云端加密数据损坏".to_string());
        }
        let nonce = &raw[MAGIC.len()..MAGIC.len() + NONCE_LEN];
        let ciphertext_and_tag = &raw[MAGIC.len() + NONCE_LEN..];
        let key = derive_key(trimmed);
        let cipher = Aes256Gcm::new_from_slice(&key)
            .map_err(|_| "无法初始化 AES-256-GCM 解密器".to_string())?;
        cipher
            .decrypt(Nonce::from_slice(nonce), ciphertext_and_tag)
            .map_err(|_| "同步加密口令错误，无法解密云端数据".to_string())?
    } else {
        raw.to_vec()
    };
    if payload.len() >= 2 && payload[0] == 0x1F && payload[1] == 0x8B {
        gzip_decompress(&payload)
    } else {
        Ok(payload)
    }
}

pub fn encode_base64(plain: &[u8], passphrase: &str) -> Result<String, String> {
    Ok(STANDARD.encode(encode(plain, passphrase)?))
}

pub fn decode_base64(encoded: &str, passphrase: &str) -> Result<Vec<u8>, String> {
    let raw = STANDARD
        .decode(encoded.trim())
        .map_err(|_| "同步信封 Base64 解码失败".to_string())?;
    decode(&raw, passphrase)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn small_plaintext_stays_uncompressed_without_passphrase() {
        let raw = encode(b"hello zime", "").unwrap();
        assert_eq!(raw, b"hello zime");
        assert_eq!(decode(&raw, "").unwrap(), b"hello zime");
    }

    #[test]
    fn large_plaintext_gzip_roundtrip() {
        let plain = "变量\tbian liang\t100\n".repeat(80).into_bytes();
        let raw = encode(&plain, "").unwrap();
        assert!(raw.len() > 2);
        assert_eq!(&raw[..2], &[0x1F, 0x8B]);
        assert_eq!(decode(&raw, "  ").unwrap(), plain);
    }

    #[test]
    fn passphrase_uses_zimeenc1_aes_gcm_layout() {
        let plain = "{\"device_id\":\"mac-test\"}".as_bytes();
        let raw = encode(plain, " secret ").unwrap();
        assert_eq!(&raw[..8], b"ZIMEENC1");
        assert!(raw.len() >= 8 + 12 + 16);
        assert_eq!(decode(&raw, "secret").unwrap(), plain);
        assert!(decode(&raw, "wrong").unwrap_err().contains("口令错误"));
        assert!(decode(&raw, "").unwrap_err().contains("口令"));
    }

    #[test]
    fn base64_helpers_roundtrip() {
        let plain = b"{\"phrases\":[]}";
        let encoded = encode_base64(plain, "pw").unwrap();
        assert_eq!(decode_base64(&encoded, "pw").unwrap(), plain);
        assert!(decode_base64("%%%", "pw").is_err());
    }
}
