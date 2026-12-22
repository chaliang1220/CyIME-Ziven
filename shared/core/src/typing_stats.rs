use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

/// Pure-Rust cross-platform `typing_stats.txt` codec & N-device G-Counter merger.
/// Wire-compatible with Android `TypingStatsData.kt` and macOS `TypingStatsManager.swift` (v=1).
///
/// This module is the single source of truth for parsing, encoding, G-Counter accumulation and
/// backup merging. Platform shells only map the camelCase JSON shape to their local UI models.

const DAY_FIELDS: usize = 14;
const COMBO_FIELDS: usize = 12;
const SOURCE_COUNT: usize = 7;
const FIX_COUNT: usize = 4;
const WRONG_PAIR_COUNT: usize = 26 * 26;

/// Maximum number of input-mode combo entries kept in one stats record.
pub const MAX_COMBOS: usize = 64;
/// Maximum number of merged lineage ids remembered.
pub const MAX_MERGED: usize = 256;

#[derive(Debug, Clone, Default, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "camelCase", default)]
pub struct ComboRecord {
    pub label: String,
    pub counts: [i64; COMBO_FIELDS],
}

#[derive(Debug, Clone, Default, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "camelCase", default)]
pub struct TypingStatsRecord {
    pub total: [i64; DAY_FIELDS],
    pub hours: [i64; 24],
    pub sources: [i64; SOURCE_COUNT],
    pub fixes: [i64; FIX_COUNT],
    pub wrong_pairs: BTreeMap<i32, i64>,
    pub combos: BTreeMap<String, ComboRecord>,
    pub best_speed: i64,
    pub best_day_chars: i64,
    pub best_day: i64,
    pub legacy_best_speed: i64,
    pub days: BTreeMap<i32, [i64; DAY_FIELDS]>,
    pub key_days: BTreeMap<i32, BTreeMap<String, i64>>,
    pub lineage: String,
    pub merged_lineages: Vec<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BackupMerge {
    Empty,
    Added,
    Same,
    Already,
}

impl BackupMerge {
    pub fn as_str(self) -> &'static str {
        match self {
            BackupMerge::Empty => "EMPTY",
            BackupMerge::Added => "ADDED",
            BackupMerge::Same => "SAME",
            BackupMerge::Already => "ALREADY",
        }
    }
}

impl TypingStatsRecord {
    pub fn decode(text: &str) -> Self {
        let mut out = Self::default();
        for raw_line in text.lines() {
            let Some((key, value)) = raw_line.split_once('=') else {
                continue;
            };
            let key = key.trim();
            match key {
                "total" => fill_slice(&mut out.total, value),
                "hours" => fill_slice(&mut out.hours, value),
                "sources" => fill_slice(&mut out.sources, value),
                "fixes" => fill_slice(&mut out.fixes, value),
                "pairs" => {
                    for token in value.split(',').filter(|t| !t.trim().is_empty()) {
                        if let Some((idx, cnt)) = token.split_once(':') {
                            if let (Ok(idx), Ok(cnt)) =
                                (idx.trim().parse::<i32>(), cnt.trim().parse::<i64>())
                            {
                                if (0..WRONG_PAIR_COUNT as i32).contains(&idx) && cnt > 0 {
                                    out.wrong_pairs.insert(idx, cnt);
                                }
                            }
                        }
                    }
                }
                "best" => {
                    let parts: Vec<&str> = value.split(',').collect();
                    if let Some(v) = parts.first().and_then(|s| s.trim().parse::<i64>().ok()) {
                        out.legacy_best_speed = v;
                    }
                    if let Some(v) = parts.get(1).and_then(|s| s.trim().parse::<i64>().ok()) {
                        out.best_day_chars = v;
                    }
                    if let Some(v) = parts.get(2).and_then(|s| s.trim().parse::<i64>().ok()) {
                        out.best_day = v;
                    }
                }
                "best2" => {
                    out.best_speed = value.trim().parse::<i64>().unwrap_or(0);
                }
                "id" => {
                    let lineage = value.trim();
                    out.lineage = if is_valid_lineage(lineage) {
                        lineage.to_string()
                    } else {
                        String::new()
                    };
                }
                "merged" => {
                    for token in value.split(',').map(str::trim).filter(|t| !t.is_empty()) {
                        if out.merged_lineages.len() >= MAX_MERGED {
                            break;
                        }
                        if is_valid_lineage(token)
                            && !out.merged_lineages.iter().any(|x| x == token)
                        {
                            out.merged_lineages.push(token.to_string());
                        }
                    }
                }
                _ if key.starts_with("c/") => {
                    let id = key[2..].trim();
                    if id.is_empty() {
                        continue;
                    }
                    if out.combos.len() >= MAX_COMBOS && !out.combos.contains_key(id) {
                        continue;
                    }
                    let (numbers, label) = match value.split_once(';') {
                        Some((nums, label)) => (nums, label),
                        None => (value, id),
                    };
                    let mut counts = [0i64; COMBO_FIELDS];
                    fill_slice(&mut counts, numbers);
                    out.combos.insert(
                        id.to_string(),
                        ComboRecord {
                            label: label.to_string(),
                            counts,
                        },
                    );
                }
                _ if key.starts_with('d') => {
                    if let Ok(day_idx) = key[1..].parse::<i32>() {
                        let mut arr = [0i64; DAY_FIELDS];
                        fill_slice(&mut arr, value);
                        out.days.insert(day_idx, arr);
                    }
                }
                _ if key.starts_with('k') => {
                    if let Ok(day_idx) = key[1..].parse::<i32>() {
                        let entry = out.key_days.entry(day_idx).or_default();
                        for token in value.split(',').filter(|t| !t.trim().is_empty()) {
                            if let Some((key_id, cnt)) = token.split_once(':') {
                                let key_id = key_id.trim();
                                let cnt = cnt.trim().parse::<i64>().unwrap_or(0);
                                if !key_id.is_empty() && cnt > 0 {
                                    *entry.entry(key_id.to_string()).or_insert(0) += cnt;
                                }
                            }
                        }
                    }
                }
                _ => {}
            }
        }
        out
    }

    pub fn encode(&self) -> String {
        let mut lines = Vec::with_capacity(12 + self.combos.len() + self.days.len());
        lines.push("v=1".to_string());
        lines.push(format!("total={}", join_i64(&self.total)));
        lines.push(format!("hours={}", join_i64(&self.hours)));
        lines.push(format!("sources={}", join_i64(&self.sources)));
        lines.push(format!("fixes={}", join_i64(&self.fixes)));
        let pairs = self
            .wrong_pairs
            .iter()
            .filter(|(k, v)| **v > 0 && **k >= 0 && (**k as usize) < WRONG_PAIR_COUNT)
            .map(|(k, v)| format!("{k}:{v}"))
            .collect::<Vec<_>>()
            .join(",");
        lines.push(format!("pairs={pairs}"));
        lines.push(format!(
            "best={},{},{}",
            self.legacy_best_speed, self.best_day_chars, self.best_day
        ));
        lines.push(format!("best2={}", self.best_speed));
        if is_valid_lineage(&self.lineage) {
            lines.push(format!("id={}", self.lineage));
        }
        let merged = self.clean_merged_lineages();
        if !merged.is_empty() {
            lines.push(format!("merged={}", merged.join(",")));
        }
        for (id, combo) in &self.combos {
            let clean_label = combo.label.replace(['\r', '\n'], " ");
            lines.push(format!(
                "c/{}={};{}",
                id,
                join_i64(&combo.counts),
                clean_label
            ));
        }
        for (day_idx, vals) in &self.days {
            lines.push(format!("d{}={}", day_idx, join_i64(vals)));
        }
        for (day_idx, keys) in &self.key_days {
            let mut pairs = keys
                .iter()
                .filter(|(_, v)| **v > 0)
                .map(|(k, v)| format!("{k}:{v}"))
                .collect::<Vec<_>>();
            pairs.sort();
            if !pairs.is_empty() {
                lines.push(format!("k{}={}", day_idx, pairs.join(",")));
            }
        }
        let mut s = lines.join("\n");
        s.push('\n');
        s
    }

    /// G-Counter accumulation of two independent per-device records.
    pub fn plus(&self, other: &Self) -> Self {
        let mut out = self.clone();
        for i in 0..DAY_FIELDS {
            out.total[i] = out.total[i].saturating_add(other.total[i]);
        }
        for i in 0..24 {
            out.hours[i] = out.hours[i].saturating_add(other.hours[i]);
        }
        for i in 0..SOURCE_COUNT {
            out.sources[i] = out.sources[i].saturating_add(other.sources[i]);
        }
        for i in 0..FIX_COUNT {
            out.fixes[i] = out.fixes[i].saturating_add(other.fixes[i]);
        }
        for (k, v) in &other.wrong_pairs {
            *out.wrong_pairs.entry(*k).or_insert(0) += *v;
        }
        for (day_idx, vals) in &other.days {
            let entry = out.days.entry(*day_idx).or_insert([0i64; DAY_FIELDS]);
            for i in 0..DAY_FIELDS {
                entry[i] = entry[i].saturating_add(vals[i]);
            }
        }
        for (day_idx, keys) in &other.key_days {
            let entry = out.key_days.entry(*day_idx).or_default();
            for (k, v) in keys {
                *entry.entry(k.clone()).or_insert(0) += *v;
            }
        }
        for (id, combo) in &other.combos {
            if let Some(entry) = out.combos.get_mut(id) {
                let same_day = entry.counts[8] > 0
                    && combo.counts[8] > 0
                    && entry.counts[9] == combo.counts[9];
                for i in 0..COMBO_FIELDS {
                    match i {
                        8 => {
                            // DAYS: both devices counted the same last day, so only count it once.
                            entry.counts[i] = entry.counts[i]
                                .saturating_add(combo.counts[i])
                                .saturating_sub(if same_day { 1 } else { 0 });
                        }
                        9 => entry.counts[i] = entry.counts[i].max(combo.counts[i]),
                        _ => entry.counts[i] = entry.counts[i].saturating_add(combo.counts[i]),
                    }
                }
                entry.label = combo.label.clone();
            } else if out.combos.len() < MAX_COMBOS {
                out.combos.insert(id.clone(), combo.clone());
            }
        }
        out.best_speed = out.best_speed.max(other.best_speed);
        out.legacy_best_speed = out.legacy_best_speed.max(other.legacy_best_speed);
        out.recompute_best_day();
        if other.best_day_chars > out.best_day_chars {
            out.best_day_chars = other.best_day_chars;
            out.best_day = other.best_day;
        }
        let own_lineage = out.lineage.clone();
        let other_lineage = other.lineage.clone();
        let other_merged = other.merged_lineages.clone();
        out.merge_lineages_in(&[other_merged, vec![other_lineage], vec![own_lineage]]);
        out
    }

    /// Field-wise maximum, used when merging two snapshots of the same lineage.
    pub fn max_with(&self, other: &Self) -> Self {
        let mut out = self.clone();
        max_slice(&mut out.total, &other.total);
        max_slice(&mut out.hours, &other.hours);
        max_slice(&mut out.sources, &other.sources);
        max_slice(&mut out.fixes, &other.fixes);
        for (k, v) in &other.wrong_pairs {
            let slot = out.wrong_pairs.entry(*k).or_insert(0);
            if *v > *slot {
                *slot = *v;
            }
        }
        for (day_idx, vals) in &other.days {
            let entry = out.days.entry(*day_idx).or_insert([0i64; DAY_FIELDS]);
            max_slice(entry, vals);
        }
        for (day_idx, keys) in &other.key_days {
            let entry = out.key_days.entry(*day_idx).or_default();
            for (k, v) in keys {
                let slot = entry.entry(k.clone()).or_insert(0);
                if *v > *slot {
                    *slot = *v;
                }
            }
        }
        for (id, combo) in &other.combos {
            if let Some(entry) = out.combos.get_mut(id) {
                max_slice(&mut entry.counts, &combo.counts);
            } else if out.combos.len() < MAX_COMBOS {
                out.combos.insert(id.clone(), combo.clone());
            }
        }
        out.best_speed = out.best_speed.max(other.best_speed);
        out.legacy_best_speed = out.legacy_best_speed.max(other.legacy_best_speed);
        if other.best_day_chars > out.best_day_chars {
            out.best_day_chars = other.best_day_chars;
            out.best_day = other.best_day;
        }
        out.recompute_best_day();
        out.merge_lineages_in(&[
            other.merged_lineages.clone(),
            vec![other.lineage.clone()],
        ]);
        let own = out.lineage.clone();
        out.merged_lineages.retain(|x| x != &own);
        out
    }

    pub fn is_empty_stats(&self) -> bool {
        self.total.iter().all(|v| *v == 0)
    }

    /// Merge a backup snapshot without ever double-counting the same lineage.
    pub fn merge_backup(&self, backup: &Self) -> (Self, BackupMerge) {
        if backup.is_empty_stats() && backup.combos.is_empty() {
            return (self.clone(), BackupMerge::Empty);
        }
        let id = if backup.lineage.is_empty() {
            format!("h{:x}", java_string_hash_code(&backup.encode()) as u32)
        } else {
            backup.lineage.clone()
        };
        if id == self.lineage || backup.merged_lineages.iter().any(|x| x == &self.lineage) {
            return (self.max_with(backup), BackupMerge::Same);
        }
        if self.merged_lineages.iter().any(|x| x == &id) {
            return (self.clone(), BackupMerge::Already);
        }
        let mut out = self.plus(backup);
        out.lineage = self.lineage.clone();
        out.merged_lineages.clear();
        out.merge_lineages_in(&[
            self.merged_lineages.clone(),
            vec![id],
            backup.merged_lineages.clone(),
        ]);
        (out, BackupMerge::Added)
    }

    /// Drop old per-day detail while keeping all counters and records.
    pub fn prune(&mut self, today: i32) {
        const KEEP_DAYS: i32 = 400;
        self.days.retain(|k, _| *k > today - KEEP_DAYS && *k <= today + 1);
        self.key_days
            .retain(|k, _| *k > today - KEEP_DAYS && *k <= today + 1);
    }

    fn recompute_best_day(&mut self) {
        for (k, vals) in &self.days {
            if vals[0] > self.best_day_chars {
                self.best_day_chars = vals[0];
                self.best_day = *k as i64;
            }
        }
    }

    fn clean_merged_lineages(&self) -> Vec<String> {
        let mut out = Vec::new();
        for lineage in &self.merged_lineages {
            if out.len() >= MAX_MERGED {
                break;
            }
            if is_valid_lineage(lineage) && !out.iter().any(|x| x == lineage) {
                out.push(lineage.clone());
            }
        }
        out
    }

    fn merge_lineages_in(&mut self, groups: &[Vec<String>]) {
        for group in groups {
            for lineage in group {
                if self.merged_lineages.len() >= MAX_MERGED {
                    return;
                }
                if is_valid_lineage(lineage)
                    && !self.merged_lineages.iter().any(|x| x == lineage)
                {
                    self.merged_lineages.push(lineage.clone());
                }
            }
        }
    }
}

/// Merge N independent per-device `typing_stats.txt` snapshots into a single G-Counter sum.
pub fn merge_typing_stats_texts(snapshots: &[&str]) -> String {
    merge_typing_stats_texts_to_record(snapshots).encode()
}

/// Merge N snapshots and return the structured record (used by JSON FFI).
pub fn merge_typing_stats_texts_to_record(snapshots: &[&str]) -> TypingStatsRecord {
    let mut acc = TypingStatsRecord::default();
    for text in snapshots {
        if text.trim().is_empty() {
            continue;
        }
        acc = acc.plus(&TypingStatsRecord::decode(text));
    }
    acc
}

pub fn decode_to_json(text: &str) -> String {
    serde_json::to_string(&TypingStatsRecord::decode(text)).unwrap_or_default()
}

pub fn encode_from_json(record_json: &str) -> Option<String> {
    serde_json::from_str::<TypingStatsRecord>(record_json)
        .ok()
        .map(|record| record.encode())
}

pub fn merge_typing_stats_json(snapshots_json: &str) -> Option<String> {
    let snapshots: Vec<String> = serde_json::from_str(snapshots_json).ok()?;
    let refs: Vec<&str> = snapshots.iter().map(String::as_str).collect();
    Some(merge_typing_stats_texts(&refs))
}

pub fn merge_texts_to_json(texts_json: &str) -> Option<String> {
    let snapshots: Vec<String> = serde_json::from_str(texts_json).ok()?;
    let refs: Vec<&str> = snapshots.iter().map(String::as_str).collect();
    serde_json::to_string(&merge_typing_stats_texts_to_record(&refs)).ok()
}

pub fn merge_records_json(records_json: &str) -> Option<String> {
    let records: Vec<TypingStatsRecord> = serde_json::from_str(records_json).ok()?;
    let mut acc = TypingStatsRecord::default();
    for record in &records {
        acc = acc.plus(record);
    }
    serde_json::to_string(&acc).ok()
}

pub fn merge_backup_json(local_json: &str, backup_json: &str) -> Option<String> {
    let local: TypingStatsRecord = serde_json::from_str(local_json).ok()?;
    let backup: TypingStatsRecord = serde_json::from_str(backup_json).ok()?;
    let (record, result) = local.merge_backup(&backup);
    serde_json::to_string(&serde_json::json!({
        "record": record,
        "result": result.as_str(),
    }))
    .ok()
}

pub fn max_with_json(a_json: &str, b_json: &str) -> Option<String> {
    let a: TypingStatsRecord = serde_json::from_str(a_json).ok()?;
    let b: TypingStatsRecord = serde_json::from_str(b_json).ok()?;
    serde_json::to_string(&a.max_with(&b)).ok()
}

pub fn is_valid_lineage(s: &str) -> bool {
    let len = s.chars().count();
    (1..=64).contains(&len)
        && s.chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '-')
}

fn java_string_hash_code(s: &str) -> i32 {
    let mut h: i32 = 0;
    for unit in s.encode_utf16() {
        h = h.wrapping_mul(31).wrapping_add(unit as i32);
    }
    h
}

fn fill_slice(target: &mut [i64], value: &str) {
    for (slot, part) in target.iter_mut().zip(value.split(',')) {
        *slot = part.trim().parse::<i64>().unwrap_or(0);
    }
}

fn max_slice(target: &mut [i64], other: &[i64]) {
    for (slot, value) in target.iter_mut().zip(other.iter()) {
        if *value > *slot {
            *slot = *value;
        }
    }
}

fn join_i64(values: &[i64]) -> String {
    values
        .iter()
        .map(ToString::to_string)
        .collect::<Vec<_>>()
        .join(",")
}

#[cfg(test)]
mod tests {
    use super::*;

    const MAC: &str = "v=1\n\
total=2157,0,6689,764,743,699,0,0,0,0,1815,88608,1815,0\n\
hours=0,0,0,0,0,0,0,0,0,15,1031,384,176,367,166,0,0,0,0,0,0,0,0,18\n\
sources=0,1793,0,22,342,0,0\n\
fixes=0,0,0,0\n\
pairs=\n\
best=0,2139,20809\n\
best2=119\n\
id=mac-606ba228\n\
c/kb/zh/pinyin/qwerty=203,0,0,787,184,203,80,66,2,20809,313007,200;中文 · 拼音 · 26键\n\
d20808=18,0,62,20,4,4,0,0,0,0,18,400,18,0\n\
d20809=2139,0,6627,744,739,695,0,0,0,0,1797,88208,1797,0\n\
k20808=space:8,a:5\n\
k20809=space:99,a:31,backspace:12\n";

    const PHONE: &str = "v=1\n\
total=354,163,2353,818,147,123,19,15,0,0,354,514282,342,0\n\
hours=31,0,0,0,0,0,0,0,0,41,2,46,39,25,0,0,0,0,30,0,8,28,29,75\n\
sources=142,203,0,9,0,0,0\n\
fixes=17,0,0,1\n\
pairs=47:1,132:1,133:1,163:4\n\
best=0,184,20809\n\
best2=0\n\
id=android-01cc836b\n\
c/kb/zh/pinyin/qwerty=203,0,0,787,184,203,80,66,2,20809,313007,200;中文 · 拼音 · 26键\n\
c/kb/zh/pinyin/t9=142,0,0,473,59,142,63,53,2,20809,201275,142;中文 · 拼音 · 九键\n\
d20808=170,4,1239,418,77,59,5,10,0,0,170,288136,164,0\n\
d20809=184,159,1114,400,70,64,14,5,0,0,184,226146,178,0\n\
k20809=space:120,a:18,b:3\n";

    #[test]
    fn merge_two_devices_gcounter_v1() {
        let merged = TypingStatsRecord::decode(&merge_typing_stats_texts(&[MAC, PHONE]));
        assert_eq!(merged.total[0], 2511);
        assert_eq!(merged.total[2], 9042);
        assert_eq!(merged.total[11], 602890);
        assert_eq!(merged.total[13], 0);
        assert_eq!(merged.hours[9], 56);
        assert_eq!(merged.sources[1], 1996);
        assert_eq!(merged.fixes[0], 17);
        assert_eq!(merged.wrong_pairs.get(&163), Some(&4));
        assert_eq!(merged.wrong_pairs.get(&47), Some(&1));
        assert_eq!(merged.best_speed, 119);
        assert_eq!(merged.best_day_chars, 2323);
        assert_eq!(merged.best_day, 20809);
        assert_eq!(merged.days.get(&20809).unwrap()[0], 2323);
        let keys = merged.key_days.get(&20809).unwrap();
        assert_eq!(keys.get("space"), Some(&219));
        assert_eq!(keys.get("a"), Some(&49));
        assert_eq!(keys.get("b"), Some(&3));
        assert_eq!(merged.key_days.get(&20808).unwrap().get("a"), Some(&5));
        let combo = merged.combos.get("kb/zh/pinyin/qwerty").unwrap();
        assert_eq!(combo.counts[0], 406);
        assert_eq!(combo.counts[8], 3);
        assert_eq!(combo.label, "中文 · 拼音 · 26键");
        assert!(merged.combos.contains_key("kb/zh/pinyin/t9"));
    }

    #[test]
    fn encode_roundtrip_keeps_v1_fields() {
        let merged = merge_typing_stats_texts(&[MAC, PHONE]);
        let encoded = TypingStatsRecord::decode(&merged).encode();
        assert!(encoded.starts_with("v=1\n"));
        assert!(encoded.contains("pairs=47:1,132:1,133:1,163:4"));
        assert!(encoded.contains("c/kb/zh/pinyin/t9=142,0,0,473,59,142,63,53,2,20809,201275,142;中文 · 拼音 · 九键"));
        assert!(encoded.contains("d20808="));
        assert!(encoded.contains("k20809=a:49,b:3,backspace:12,space:219"));
        let legacy = TypingStatsRecord::decode("v=1\nd20808=18,0,62,20,4,4,0,0,0,0,18,400,18,0\n");
        assert!(legacy.key_days.is_empty());
        assert_eq!(legacy.days.get(&20808).unwrap()[2], 62);
    }

    #[test]
    fn decode_sanitizes_lineage_combos_and_wrong_pairs() {
        let rec = TypingStatsRecord::decode(
            "v=1\n\
total=5,x,7\n\
garbage\n\
d12=3\n\
pairs=9999:4,1:2\n\
best=oops\n\
id=../x y\n\
merged=ok-1,,bad id,zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz\n",
        );
        assert_eq!(rec.total[0], 5);
        assert_eq!(rec.total[1], 0);
        assert_eq!(rec.days.get(&12).unwrap()[0], 3);
        assert_eq!(rec.wrong_pairs.get(&1), Some(&2));
        assert!(!rec.wrong_pairs.contains_key(&9999));
        assert_eq!(rec.lineage, "");
        assert_eq!(rec.merged_lineages, vec!["ok-1"]);
        assert_eq!(rec.best_speed, 0);
    }

    #[test]
    fn combo_days_are_not_double_counted_on_same_last_day() {
        let mut a = TypingStatsRecord::default();
        a.combos.insert(
            "kb/zh/pinyin/t9".into(),
            ComboRecord {
                label: "九键".into(),
                counts: [10, 0, 0, 0, 0, 0, 0, 0, 2, 101, 0, 0],
            },
        );
        let mut b = TypingStatsRecord::default();
        b.combos.insert(
            "kb/zh/pinyin/t9".into(),
            ComboRecord {
                label: "九键".into(),
                counts: [20, 0, 0, 0, 0, 0, 0, 0, 1, 101, 0, 0],
            },
        );
        let merged = a.plus(&b);
        let c = merged.combos.get("kb/zh/pinyin/t9").unwrap();
        assert_eq!(c.counts[0], 30);
        assert_eq!(c.counts[8], 2);
        assert_eq!(c.counts[9], 101);

        let mut next = TypingStatsRecord::default();
        next.combos.insert(
            "kb/zh/pinyin/t9".into(),
            ComboRecord {
                label: "九键".into(),
                counts: [0, 0, 0, 0, 0, 0, 0, 0, 1, 102, 0, 0],
            },
        );
        let merged = merged.plus(&next);
        assert_eq!(merged.combos.get("kb/zh/pinyin/t9").unwrap().counts[8], 3);
        assert_eq!(merged.combos.get("kb/zh/pinyin/t9").unwrap().counts[9], 102);
    }

    #[test]
    fn json_roundtrip_and_merges_use_rust_canonical_record() {
        let json = decode_to_json(MAC);
        let record: TypingStatsRecord = serde_json::from_str(&json).unwrap();
        assert_eq!(record, TypingStatsRecord::decode(MAC));
        assert_eq!(encode_from_json(&json).unwrap(), record.encode());

        let merged_json = merge_texts_to_json(&serde_json::json!([MAC, PHONE]).to_string()).unwrap();
        let merged: TypingStatsRecord = serde_json::from_str(&merged_json).unwrap();
        assert_eq!(merged.total[0], 2511);
        assert_eq!(merged.combos.len(), 2);
        assert_eq!(merged.combos["kb/zh/pinyin/qwerty"].counts[8], 3);
        assert_eq!(merged.lineage, "");
        assert_eq!(
            merged.merged_lineages,
            vec!["mac-606ba228", "android-01cc836b"]
        );

        let a_json = decode_to_json(&TypingStatsRecord::decode(MAC).encode());
        let b_json = decode_to_json(&TypingStatsRecord::decode(PHONE).encode());
        let a: serde_json::Value = serde_json::from_str(&a_json).unwrap();
        let b: serde_json::Value = serde_json::from_str(&b_json).unwrap();
        let recs_json = merge_records_json(&serde_json::json!([a, b]).to_string()).unwrap();
        let recs: TypingStatsRecord = serde_json::from_str(&recs_json).unwrap();
        assert_eq!(recs.total[0], 2511);
    }

    #[test]
    fn max_with_takes_fieldwise_maximum() {
        let mut a = TypingStatsRecord::default();
        a.total[0] = 50;
        a.best_speed = 60;
        a.days.insert(1, [50, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
        a.key_days
            .entry(20001)
            .or_default()
            .extend([("space".to_string(), 4)]);
        a.lineage = "a".into();
        let mut b = TypingStatsRecord::default();
        b.total[0] = 20;
        b.best_speed = 40;
        b.days.insert(1, [20, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
        b.days.insert(2, [10, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
        b.key_days
            .entry(20001)
            .or_default()
            .extend([("space".to_string(), 7), ("a".to_string(), 1)]);
        b.lineage = "b".into();
        b.merged_lineages = vec!["a".into()];
        let maxed = a.max_with(&b);
        assert_eq!(maxed.total[0], 50);
        assert_eq!(maxed.best_speed, 60);
        assert_eq!(maxed.days[&1][0], 50);
        assert_eq!(maxed.days[&2][0], 10);
        assert_eq!(maxed.key_days[&20001]["space"], 7);
        assert_eq!(maxed.key_days[&20001]["a"], 1);
        assert_eq!(maxed.lineage, "a");
        assert_eq!(maxed.merged_lineages, vec!["b"]);
    }

    fn stats_lineage(lineage: &str, day: i32, chars: i64) -> TypingStatsRecord {
        let mut rec = TypingStatsRecord::default();
        rec.lineage = lineage.into();
        rec.total[0] = chars;
        rec.hours[9] = chars;
        rec.sources[1] = chars;
        rec.days.insert(
            day,
            [chars, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        );
        rec.best_day = day as i64;
        rec.best_day_chars = chars;
        rec.combos.insert(
            "zh/pinyin/k14".into(),
            ComboRecord {
                label: "中文 · 拼音 · 14 键".into(),
                counts: [chars, 0, 0, 0, 0, 0, 0, 0, 1, day as i64, 0, 0],
            },
        );
        rec
    }

    #[test]
    fn backup_merge_adds_once_and_recognizes_own_lineage() {
        let old = stats_lineage("old", 20000, 1000);
        let fresh = stats_lineage("new", 20005, 30);

        let (merged, how) = fresh.merge_backup(&TypingStatsRecord::decode(&old.encode()));
        assert_eq!(how, BackupMerge::Added);
        assert_eq!(merged.total[0], 1030);
        assert_eq!(merged.lineage, "new");
        assert_eq!(merged.combos["zh/pinyin/k14"].counts[8], 2);
        assert_eq!(merged.best_day_chars, 1000);

        let (again, how2) = merged.merge_backup(&TypingStatsRecord::decode(&old.encode()));
        assert_eq!(how2, BackupMerge::Already);
        assert_eq!(again.total[0], 1030);

        let backup = stats_lineage("me", 20000, 100);
        let mut now = backup.clone();
        now.total[0] = 150;
        now.days.insert(
            20001,
            [50, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        );
        let (same, how) = now.merge_backup(&TypingStatsRecord::decode(&backup.encode()));
        assert_eq!(how, BackupMerge::Same);
        assert_eq!(same.total[0], 150);

        let (empty, how) = now.merge_backup(&TypingStatsRecord::default());
        assert_eq!(how, BackupMerge::Empty);
        assert_eq!(empty, now);
    }

    #[test]
    fn backup_chain_and_already_merged_backup_do_not_double_count() {
        let a = stats_lineage("a", 20000, 100);
        let (b, _) = stats_lineage("b", 20010, 10).merge_backup(&a);
        let (c, how) = stats_lineage("c", 20020, 1).merge_backup(&b);
        assert_eq!(how, BackupMerge::Added);
        assert_eq!(c.total[0], 111);
        let (c2, how2) = c.merge_backup(&a);
        assert_eq!(how2, BackupMerge::Already);
        assert_eq!(c2.total[0], 111);

        let phone = stats_lineage("phone", 20000, 100);
        let (tablet, _) = stats_lineage("tablet", 20001, 20).merge_backup(&phone);
        let (merged, how) = phone.merge_backup(&tablet);
        assert_eq!(how, BackupMerge::Same);
        assert_eq!(merged.total[0], 120);
        let (again, _) = merged.merge_backup(&tablet);
        assert_eq!(again.total[0], 120);
    }

    #[test]
    fn backup_without_lineage_matches_java_hash_fallback() {
        let hand = stats_lineage("", 20000, 40);
        let id = format!("h{:x}", java_string_hash_code(&hand.encode()) as u32);
        let (merged, how) = stats_lineage("me", 20003, 5).merge_backup(&TypingStatsRecord::decode(&hand.encode()));
        assert_eq!(how, BackupMerge::Added);
        assert!(merged.merged_lineages.contains(&id));
        let (again, how2) = merged.merge_backup(&TypingStatsRecord::decode(&hand.encode()));
        assert_eq!(how2, BackupMerge::Already);
        assert_eq!(again.total[0], 45);
    }
}
