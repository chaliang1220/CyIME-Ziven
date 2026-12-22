use std::collections::BTreeMap;

/// Pure-Rust cross-platform `typing_stats.txt` codec & N-device G-Counter merger.
/// Wire-compatible with Android `TypingStatsData.kt` and macOS `TypingStatsManager.swift`.

const DAY_FIELDS: usize = 12;

#[derive(Debug, Clone, Default)]
pub struct TypingStatsRecord {
    pub total: [i64; DAY_FIELDS],
    pub hours: [i64; 24],
    pub sources: [i64; 5],
    pub fixes: [i64; 10],
    pub best_speed: i64,
    pub best_day_chars: i64,
    pub best_day: i64,
    pub legacy_best_speed: i64,
    pub days: BTreeMap<i32, [i64; DAY_FIELDS]>,
    pub lineage: String,
}

impl TypingStatsRecord {
    pub fn decode(text: &str) -> Self {
        let mut out = Self::default();
        for raw_line in text.lines() {
            let Some((key, value)) = raw_line.split_once('=') else {
                continue;
            };
            match key {
                "total" => fill_slice(&mut out.total, value),
                "hours" => fill_slice(&mut out.hours, value),
                "sources" => fill_slice(&mut out.sources, value),
                "fixes" => fill_slice(&mut out.fixes, value),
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
        let mut lines = Vec::with_capacity(8 + self.days.len());
        lines.push("v=2".to_string());
        lines.push(format!("total={}", join_i64(&self.total)));
        lines.push(format!("hours={}", join_i64(&self.hours)));
        lines.push(format!("sources={}", join_i64(&self.sources)));
        lines.push(format!("fixes={}", join_i64(&self.fixes)));
        lines.push(format!(
            "best={},{},{}",
            self.legacy_best_speed, self.best_day_chars, self.best_day
        ));
        lines.push(format!("best2={}", self.best_speed));
        if !self.lineage.is_empty() {
            lines.push(format!("id={}", self.lineage));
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
        for i in 0..5 {
            out.sources[i] = self.sources[i].saturating_add(other.sources[i]);
        }
        for i in 0..10 {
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

    #[test]
    fn merge_two_devices_gcounter() {
        let mac = "v=2\ntotal=100,200,10,0,0,0,0,0,0,0,0,0\nbest2=85\nd20400=100,200,10,0,0,0,0,0,0,0,0,0\n";
        let phone = "v=2\ntotal=50,80,5,0,0,0,0,0,0,0,0,0\nbest2=92\nd20400=50,80,5,0,0,0,0,0,0,0,0,0\n";
        let merged = TypingStatsRecord::decode(&merge_typing_stats_texts(&[mac, phone]));
        assert_eq!(merged.total[0], 150);
        assert_eq!(merged.total[1], 280);
        assert_eq!(merged.best_speed, 92);
        assert_eq!(merged.days.get(&20400).unwrap()[0], 150);
    }
}
