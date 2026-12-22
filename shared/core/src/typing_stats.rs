use std::collections::BTreeMap;

/// Pure-Rust cross-platform `typing_stats.txt` codec & N-device G-Counter merger.
/// Wire-compatible with Android `TypingStatsData.kt` and macOS `TypingStatsManager.swift` (v=1).

const DAY_FIELDS: usize = 14;
const COMBO_FIELDS: usize = 12;
const SOURCE_COUNT: usize = 7;
const FIX_COUNT: usize = 4;

#[derive(Debug, Clone, Default)]
pub struct ComboRecord {
    pub label: String,
    pub counts: [i64; COMBO_FIELDS],
}

#[derive(Debug, Clone, Default)]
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
    pub lineage: String,
    pub merged_lineages: Vec<String>,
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
                                if cnt > 0 {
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
                    out.lineage = value.trim().to_string();
                }
                "merged" => {
                    for token in value.split(',').map(str::trim).filter(|t| !t.is_empty()) {
                        if !out.merged_lineages.iter().any(|x| x == token) {
                            out.merged_lineages.push(token.to_string());
                        }
                    }
                }
                _ if key.starts_with("c/") => {
                    let id = key[2..].trim();
                    if id.is_empty() {
                        continue;
                    }
                    if let Some((nums, label)) = value.split_once(';') {
                        let mut counts = [0i64; COMBO_FIELDS];
                        fill_slice(&mut counts, nums);
                        out.combos.insert(
                            id.to_string(),
                            ComboRecord {
                                label: label.to_string(),
                                counts,
                            },
                        );
                    }
                }
                _ if key.starts_with('d') => {
                    if let Ok(day_idx) = key[1..].parse::<i32>() {
                        let mut arr = [0i64; DAY_FIELDS];
                        fill_slice(&mut arr, value);
                        out.days.insert(day_idx, arr);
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
            .filter(|(_, v)| **v > 0)
            .map(|(k, v)| format!("{k}:{v}"))
            .collect::<Vec<_>>()
            .join(",");
        lines.push(format!("pairs={pairs}"));
        lines.push(format!(
            "best={},{},{}",
            self.legacy_best_speed, self.best_day_chars, self.best_day
        ));
        lines.push(format!("best2={}", self.best_speed));
        if !self.lineage.is_empty() {
            lines.push(format!("id={}", self.lineage));
        }
        if !self.merged_lineages.is_empty() {
            lines.push(format!("merged={}", self.merged_lineages.join(",")));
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
        let mut s = lines.join("\n");
        s.push('\n');
        s
    }

    pub fn plus(&self, other: &Self) -> Self {
        let mut out = Self::default();
        for i in 0..DAY_FIELDS {
            out.total[i] = self.total[i].saturating_add(other.total[i]);
        }
        for i in 0..24 {
            out.hours[i] = self.hours[i].saturating_add(other.hours[i]);
        }
        for i in 0..SOURCE_COUNT {
            out.sources[i] = self.sources[i].saturating_add(other.sources[i]);
        }
        for i in 0..FIX_COUNT {
            out.fixes[i] = self.fixes[i].saturating_add(other.fixes[i]);
        }
        out.best_speed = self.best_speed.max(other.best_speed);
        out.legacy_best_speed = self.legacy_best_speed.max(other.legacy_best_speed);
        if self.best_day_chars >= other.best_day_chars {
            out.best_day_chars = self.best_day_chars;
            out.best_day = self.best_day;
        } else {
            out.best_day_chars = other.best_day_chars;
            out.best_day = other.best_day;
        }
        for (k, v) in &self.wrong_pairs {
            *out.wrong_pairs.entry(*k).or_insert(0) += *v;
        }
        for (k, v) in &other.wrong_pairs {
            *out.wrong_pairs.entry(*k).or_insert(0) += *v;
        }
        for (id, combo) in &self.combos {
            out.combos.insert(id.clone(), combo.clone());
        }
        for (id, combo) in &other.combos {
            let entry = out.combos.entry(id.clone()).or_insert_with(|| ComboRecord {
                label: combo.label.clone(),
                counts: [0i64; COMBO_FIELDS],
            });
            if entry.label.is_empty() {
                entry.label = combo.label.clone();
            }
            for i in 0..COMBO_FIELDS {
                entry.counts[i] = entry.counts[i].saturating_add(combo.counts[i]);
            }
        }
        for (k, v) in &self.days {
            out.days.insert(*k, *v);
        }
        for (k, v) in &other.days {
            let entry = out.days.entry(*k).or_insert([0i64; DAY_FIELDS]);
            for i in 0..DAY_FIELDS {
                entry[i] = entry[i].saturating_add(v[i]);
            }
            if entry[0] > out.best_day_chars {
                out.best_day_chars = entry[0];
                out.best_day = *k as i64;
            }
        }
        for lineage in self
            .merged_lineages
            .iter()
            .chain(other.merged_lineages.iter())
        {
            if !lineage.is_empty() && !out.merged_lineages.iter().any(|x| x == lineage) {
                out.merged_lineages.push(lineage.clone());
            }
        }
        for lineage in [&self.lineage, &other.lineage] {
            if !lineage.is_empty() && !out.merged_lineages.iter().any(|x| x == lineage) {
                out.merged_lineages.push(lineage.clone());
            }
        }
        out
    }
}

/// Merge N independent per-device `typing_stats.txt` snapshots into a single G-Counter sum.
pub fn merge_typing_stats_texts(snapshots: &[&str]) -> String {
    let mut acc = TypingStatsRecord::default();
    for text in snapshots {
        if text.trim().is_empty() {
            continue;
        }
        acc = acc.plus(&TypingStatsRecord::decode(text));
    }
    acc.encode()
}

fn fill_slice(target: &mut [i64], value: &str) {
    for (slot, part) in target.iter_mut().zip(value.split(',')) {
        *slot = part.trim().parse::<i64>().unwrap_or(0);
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
d20809=2139,0,6627,744,739,695,0,0,0,0,1797,88208,1797,0\n";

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
d20809=184,159,1114,400,70,64,14,5,0,0,184,226146,178,0\n";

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
        let combo = merged.combos.get("kb/zh/pinyin/qwerty").unwrap();
        assert_eq!(combo.counts[0], 406);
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
    }
}
