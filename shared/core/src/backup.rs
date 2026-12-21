use serde::{Deserialize, Serialize};
use std::collections::{BTreeMap, HashSet};
use std::fs;
use std::path::{Path, PathBuf};

pub const MAX_BACKUP_BYTES: usize = 32 * 1024 * 1024;
pub const MAX_PHRASES: usize = 1000;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[allow(non_snake_case)]
pub struct TypingSection {
    pub Prediction: bool,
    pub Continuous: bool,
    pub MixedInput: bool,
    pub NeighborCorrection: bool,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize, PartialEq, Eq)]
#[allow(non_snake_case)]
pub struct SharedSection {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub Theme: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub FontSize: Option<i32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub CandidateComments: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub PreeditPosition: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub TraditionalOutput: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub ChinesePunctuation: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub NeighborCorrection: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub Prediction: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub MixedInput: Option<bool>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[allow(non_snake_case)]
pub struct BackupPhrase {
    pub Code: String,
    pub Text: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub Weight: Option<i32>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[allow(non_snake_case)]
pub struct DictPack {
    pub Id: String,
    pub Name: String,
    pub Count: i32,
    pub Enabled: bool,
    pub Weight: i32,
    pub ContentId: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[allow(non_snake_case)]
pub struct BackupDictionary {
    pub Pack: DictPack,
    pub Original: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub Edited: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct BackupUserDb {
    pub name: String,
    pub snapshot: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct PersonalSection {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub learning: Option<String>,
    pub dictionaries: Vec<BackupDictionary>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub rime_userdb: Option<Vec<BackupUserDb>>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PortableBackupV1 {
    pub schema: i32,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub source: Option<String>,
    pub preferences: Option<BTreeMap<String, String>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub typing: Option<TypingSection>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub shared: Option<SharedSection>,
    #[serde(default)]
    pub phrases: Vec<BackupPhrase>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub personal: Option<PersonalSection>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ImportSummary {
    pub applied_preferences: bool,
    pub imported_phrases: usize,
    pub imported_dictionaries: usize,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ImportResultPayload {
    pub ok: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub summary: Option<ImportSummary>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub shared: Option<SharedSection>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub typing: Option<TypingSection>,
}

#[derive(Debug, Clone, Default, Deserialize)]
pub struct ExportPrefsInput {
    pub source: Option<String>,
    pub preferences: Option<BTreeMap<String, String>>,
    pub shared: Option<SharedSection>,
    pub typing: Option<TypingSection>,
}

pub fn is_valid_phrase_code(code: &str) -> bool {
    !code.is_empty()
        && code.len() <= 32
        && code.bytes().all(|b| b.is_ascii_lowercase())
}

pub fn custom_phrase_path(user_dir: &Path) -> PathBuf {
    user_dir.join("custom_phrase.txt")
}

pub fn load_custom_phrases(user_dir: &Path) -> Vec<BackupPhrase> {
    let path = custom_phrase_path(user_dir);
    let Ok(content) = fs::read_to_string(path) else {
        return Vec::new();
    };
    let mut out = Vec::new();
    let mut seen = HashSet::new();
    for raw_line in content.lines() {
        let line = raw_line.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        let parts: Vec<&str> = line.split('\t').collect();
        if parts.len() < 2 {
            continue;
        }
        let text = parts[0];
        let code = parts[1].to_ascii_lowercase();
        let weight = parts.get(2).and_then(|s| s.parse::<i32>().ok());
        if !is_valid_phrase_code(&code) || text.is_empty() || text.chars().count() > 64 {
            continue;
        }
        let key = format!("{code}\t{text}");
        if seen.insert(key) {
            out.push(BackupPhrase {
                Code: code,
                Text: text.to_string(),
                Weight: weight,
            });
        }
    }
    out
}

pub fn save_custom_phrases(user_dir: &Path, phrases: &[BackupPhrase]) -> Result<(), String> {
    fs::create_dir_all(user_dir).map_err(|e| format!("create_dir_all failed: {e}"))?;
    let mut lines = vec![
        "# Rime table".to_string(),
        "# coding: utf-8".to_string(),
        "#@db_name\tcustom_phrase.txt".to_string(),
        "# Managed by cyime-core (Rust)".to_string(),
        String::new(),
    ];
    let mut seen = HashSet::new();
    for p in phrases.iter() {
        let code = p.Code.trim().to_ascii_lowercase();
        let text = p.Text.replace(['\r', '\n', '\t'], "");
        if !is_valid_phrase_code(&code) || text.is_empty() || text.chars().count() > 64 {
            continue;
        }
        let key = format!("{code}\t{text}");
        if !seen.insert(key) {
            continue;
        }
        let weight = p.Weight.unwrap_or(1);
        lines.push(format!("{text}\t{code}\t{weight}"));
    }
    let output = format!("{}\n", lines.join("\n"));
    fs::write(custom_phrase_path(user_dir), output)
        .map_err(|e| format!("write custom_phrase.txt failed: {e}"))
}

pub fn export_backup_json(prefs_json: &str, user_dir: &Path) -> Result<String, String> {
    let input: ExportPrefsInput =
        serde_json::from_str(prefs_json).map_err(|e| format!("invalid prefs json: {e}"))?;
    let phrases = load_custom_phrases(user_dir);
    let backup = PortableBackupV1 {
        schema: 1,
        source: Some(input.source.unwrap_or_else(|| "macos".to_string())),
        preferences: Some(input.preferences.unwrap_or_default()),
        typing: input.typing,
        shared: input.shared,
        phrases,
        personal: None,
    };
    serde_json::to_string_pretty(&backup).map_err(|e| format!("serialize backup failed: {e}"))
}

pub fn import_backup_json(
    backup_json: &str,
    user_dir: &Path,
    merge_phrases: bool,
    merge_dictionaries: bool,
) -> ImportResultPayload {
    if backup_json.len() > MAX_BACKUP_BYTES {
        return ImportResultPayload {
            ok: false,
            error: Some("备份文件超过 32 MiB 上限".to_string()),
            summary: None,
            shared: None,
            typing: None,
        };
    }

    let backup: PortableBackupV1 = match serde_json::from_str(backup_json) {
        Ok(b) => b,
        Err(e) => {
            return ImportResultPayload {
                ok: false,
                error: Some(format!("JSON 解析失败：{e}")),
                summary: None,
                shared: None,
                typing: None,
            };
        }
    };

    if backup.schema != 1 {
        return ImportResultPayload {
            ok: false,
            error: Some(format!("不支持的备份版本 schema={}（仅支持 v1）", backup.schema)),
            summary: None,
            shared: None,
            typing: None,
        };
    }

    let mut imported_phrases = 0usize;
    if merge_phrases && !backup.phrases.is_empty() {
        let mut existing = load_custom_phrases(user_dir);
        let mut seen: HashSet<String> = existing
            .iter()
            .map(|p| format!("{}\t{}", p.Code, p.Text))
            .collect();
        for p in backup.phrases.iter().take(MAX_PHRASES) {
            let code = p.Code.trim().to_ascii_lowercase();
            let text = p.Text.replace(['\r', '\n', '\t'], "");
            if !is_valid_phrase_code(&code) || text.is_empty() || text.chars().count() > 64 {
                continue;
            }
            let key = format!("{code}\t{text}");
            if seen.insert(key) {
                existing.push(BackupPhrase {
                    Code: code,
                    Text: text,
                    Weight: p.Weight,
                });
                imported_phrases += 1;
            }
        }
        if let Err(e) = save_custom_phrases(user_dir, &existing) {
            return ImportResultPayload {
                ok: false,
                error: Some(e),
                summary: None,
                shared: None,
                typing: None,
            };
        }
    }

    let mut imported_dictionaries = 0usize;
    if merge_dictionaries {
        if let Some(personal) = &backup.personal {
            if !personal.dictionaries.is_empty() {
                let dict_dir = user_dir.join("cyime_imported_dicts");
                if let Err(e) = fs::create_dir_all(&dict_dir) {
                    return ImportResultPayload {
                        ok: false,
                        error: Some(format!("创建词库目录失败：{e}")),
                        summary: None,
                        shared: None,
                        typing: None,
                    };
                }
                for d in &personal.dictionaries {
                    if !d.Pack.Enabled {
                        continue;
                    }
                    let raw = d.Edited.as_deref().unwrap_or(&d.Original);
                    let safe_name = d.Pack.Name.replace('/', "_").replace("..", "_");
                    if let Err(e) = fs::write(dict_dir.join(format!("{safe_name}.txt")), raw) {
                        return ImportResultPayload {
                            ok: false,
                            error: Some(format!("写入词库失败：{e}")),
                            summary: None,
                            shared: None,
                            typing: None,
                        };
                    }
                    imported_dictionaries += 1;
                }
            }
        }
    }

    let applied_preferences = backup.shared.is_some() || backup.typing.is_some();
    ImportResultPayload {
        ok: true,
        error: None,
        summary: Some(ImportSummary {
            applied_preferences,
            imported_phrases,
            imported_dictionaries,
        }),
        shared: backup.shared,
        typing: backup.typing,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn roundtrip_android_backup() {
        let tmp = std::env::temp_dir().join(format!("cyime_rust_test_{}", std::process::id()));
        let _ = fs::remove_dir_all(&tmp);
        fs::create_dir_all(&tmp).unwrap();

        let android_json = r#"{
            "schema": 1,
            "source": "android",
            "preferences": null,
            "typing": {
                "Prediction": true,
                "Continuous": true,
                "MixedInput": true,
                "NeighborCorrection": true
            },
            "shared": {
                "Theme": "dark",
                "FontSize": 18,
                "TraditionalOutput": true
            },
            "phrases": [
                { "Code": "dz", "Text": "北京市海淀区", "Weight": 10 },
                { "Code": "dz", "Text": "北京市海淀区", "Weight": 5 },
                { "Code": "BAD!", "Text": "ignored" },
                { "Code": "yx", "Text": "hello@cyime.dev" }
            ]
        }"#;

        let res = import_backup_json(android_json, &tmp, true, true);
        assert!(res.ok, "import failed: {:?}", res.error);
        let summary = res.summary.unwrap();
        assert!(summary.applied_preferences);
        assert_eq!(summary.imported_phrases, 2);

        let loaded = load_custom_phrases(&tmp);
        assert_eq!(loaded.len(), 2);
        assert_eq!(loaded[0].Code, "dz");
        assert_eq!(loaded[0].Text, "北京市海淀区");

        let exported = export_backup_json(r#"{"source":"macos"}"#, &tmp).unwrap();
        let parsed: PortableBackupV1 = serde_json::from_str(&exported).unwrap();
        assert_eq!(parsed.schema, 1);
        assert_eq!(parsed.source.as_deref(), Some("macos"));
        assert_eq!(parsed.phrases.len(), 2);

        let _ = fs::remove_dir_all(&tmp);
    }

    #[test]
    fn save_preserves_phrases_beyond_import_cap() {
        let tmp = std::env::temp_dir().join(format!("cyime_rust_cap_test_{}", std::process::id()));
        let _ = fs::remove_dir_all(&tmp);
        fs::create_dir_all(&tmp).unwrap();

        let mut codes = Vec::new();
        for a in ['a', 'b', 'c', 'd'] {
            for b in 'a'..='z' {
                for c in 'a'..='z' {
                    codes.push(format!("{a}{b}{c}"));
                }
            }
        }
        let phrases: Vec<BackupPhrase> = codes
            .iter()
            .take(1200)
            .enumerate()
            .map(|(i, code)| BackupPhrase {
                Code: code.clone(),
                Text: format!("短语{}", i),
                Weight: Some(1),
            })
            .collect();
        save_custom_phrases(&tmp, &phrases).unwrap();
        let loaded = load_custom_phrases(&tmp);
        assert_eq!(loaded.len(), 1200, "save must not silently drop phrases");

        let _ = fs::remove_dir_all(&tmp);
    }

    #[test]
    fn tabs_in_phrase_text_are_stripped() {
        let tmp = std::env::temp_dir().join(format!("cyime_rust_tab_test_{}", std::process::id()));
        let _ = fs::remove_dir_all(&tmp);
        fs::create_dir_all(&tmp).unwrap();

        let phrases = vec![BackupPhrase {
            Code: "dz".to_string(),
            Text: "北京市\t海淀区".to_string(),
            Weight: None,
        }];
        save_custom_phrases(&tmp, &phrases).unwrap();
        let loaded = load_custom_phrases(&tmp);
        assert_eq!(loaded.len(), 1);
        assert_eq!(loaded[0].Text, "北京市海淀区");
        assert_eq!(loaded[0].Code, "dz");

        let _ = fs::remove_dir_all(&tmp);
    }
}
