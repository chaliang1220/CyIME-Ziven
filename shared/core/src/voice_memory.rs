//! Only bounded Chinese terms survive a voice event. Never persist the transcript.
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::sync::OnceLock;

const MAX_WORDS: usize = 1500;
const MAX_RULES: usize = 256;
const DAY: u64 = 86_400_000;

fn han(c: char) -> bool {
    ('一'..='龥').contains(&c)
}
fn valid(s: &str) -> bool {
    (2..=12).contains(&s.chars().count()) && s.chars().all(han) && !sensitive(s)
}
fn sensitive(s: &str) -> bool {
    [
        "验证码",
        "密码",
        "口令",
        "身份证",
        "手机号",
        "银行卡",
        "信用卡",
        "密钥",
        "地址是",
        "账号是",
        "住址",
        "电话是",
        "http",
        "www.",
        "@",
        "私钥",
    ]
    .iter()
    .any(|k| s.contains(k))
        || s.split(|c: char| !c.is_numeric() && !"零一二三四五六七八九幺".contains(c))
            .any(|g| g.chars().count() >= 4)
}
fn normalize(p: &str) -> String {
    p.chars()
        .map(|c| match c {
            'ā' | 'á' | 'ǎ' | 'à' => 'a',
            'ē' | 'é' | 'ě' | 'è' => 'e',
            'ī' | 'í' | 'ǐ' | 'ì' => 'i',
            'ō' | 'ó' | 'ǒ' | 'ò' => 'o',
            'ū' | 'ú' | 'ǔ' | 'ù' => 'u',
            'ü' | 'ǖ' | 'ǘ' | 'ǚ' | 'ǜ' => 'v',
            _ => c,
        })
        .collect()
}
fn lexicon() -> &'static HashMap<&'static str, String> {
    static LEX: OnceLock<HashMap<&str, String>> = OnceLock::new();
    LEX.get_or_init(|| {
        let mut map = HashMap::new();
        for line in
            include_str!("../../../app/src/main/assets/handwriting/hanzi_pinyin.tsv").lines()
        {
            if let Some((word, code)) = line.split_once('\t') {
                map.insert(word, normalize(code.split('/').next().unwrap_or("")));
            }
        }
        for (w, p) in include_str!("../../../app/src/main/assets/glide_pinyin_words.txt")
            .lines()
            .zip(include_str!("../../../app/src/main/assets/glide_pinyin.txt").lines())
        {
            if w.chars().count() > 1 && w.chars().count() == p.split_whitespace().count() {
                map.entry(w).or_insert_with(|| p.to_owned());
            }
        }
        for line in include_str!("../../../app/src/main/assets/pinyin/tone_words.tsv").lines() {
            if let Some((w, p)) = line.split_once('\t') {
                if w.chars().count() == p.split_whitespace().count() {
                    map.insert(w, normalize(p));
                }
            }
        }
        for (w, p) in [
            ("莱茵金属", "lai yin jin shu"),
            ("组网", "zu wang"),
            ("拓扑", "tuo pu"),
            ("节点拓扑", "jie dian tuo pu"),
            ("主节点", "zhu jie dian"),
            ("从节点", "cong jie dian"),
            ("输入法", "shu ru fa"),
            ("语音识别", "yu yin shi bie"),
            ("双拼", "shuang pin"),
            ("热词", "re ci"),
            ("词频", "ci pin"),
            ("用户词库", "yong hu ci ku"),
        ] {
            map.insert(w, p.to_owned());
        }
        map
    })
}
// A Han run contains only three-byte UTF-8 characters.
fn token(run: &str) -> (&str, Option<&str>) {
    let dict = lexicon();
    for n in (1..=12.min(run.len() / 3)).rev() {
        let w = &run[..n * 3];
        if let Some(p) = dict.get(w) {
            return (w, Some(p));
        }
    }
    (&run[..3], None)
}
fn pinyin(mut w: &str) -> Option<String> {
    if !valid(w) {
        return None;
    }
    let mut parts = vec![];
    while !w.is_empty() {
        let (seg, p) = token(w);
        let code = p?;
        if !code.bytes().all(|b| b.is_ascii_lowercase() || b == b' ') {
            return None;
        }
        parts.push(code);
        w = &w[seg.len()..];
    }
    Some(parts.join(" "))
}
fn extract(text: &str) -> BTreeSet<String> {
    let mut words = BTreeSet::new();
    if text.len() > 8192 || sensitive(text) {
        return words;
    }
    for mut run in text.split(|c| !han(c)).filter(|r| !r.is_empty()) {
        if run.len() <= 18
            && run.len() >= 9
            && !lexicon().contains_key(run)
            && !run
                .chars()
                .any(|c| "我你他她是了的啊着吗呢在有不想说个这那把给请就去吧还要".contains(c))
        {
            words.insert(run.to_string());
        }
        while !run.is_empty() {
            let (w, _) = token(run);
            if w.len() >= 6
                && ![
                    "我们",
                    "你们",
                    "他们",
                    "这个",
                    "那个",
                    "就是",
                    "现在",
                    "可以",
                    "什么",
                    "然后",
                    "一个",
                    "一下",
                    "已经",
                    "因为",
                    "所以",
                    "没有",
                    "还是",
                    "需要",
                    "这样",
                    "时候",
                    "自己",
                    "如何",
                    "今天",
                    "明天",
                    "感觉",
                    "应该",
                    "好的",
                    "帮我",
                    "如果",
                    "可能",
                    "知道",
                    "是不是",
                ]
                .contains(&w)
            {
                words.insert(w.to_string());
            }
            run = &run[w.len()..];
        }
    }
    words
}

#[derive(Default, Clone, Serialize, Deserialize, Eq, PartialEq, Debug)]
struct Word {
    n: u16,
    at: u64,
}
#[derive(Default, Clone, Serialize, Deserialize, Eq, PartialEq, Debug, Ord, PartialOrd)]
struct Rule {
    at: u64,
    right: String,
}
#[derive(Default, Serialize, Deserialize)]
#[serde(default)]
struct State {
    disabled: bool,
    words: BTreeMap<String, Word>,
    rules: BTreeMap<String, Rule>,
    pending: BTreeSet<String>,
}
impl State {
    fn hear(&mut self, w: &str, strong: bool, now: u64) {
        if pinyin(w).is_none() || self.rules.get(w).is_some_and(|r| !r.right.is_empty()) {
            return;
        }
        let x = self.words.entry(w.to_owned()).or_default();
        if !strong && x.at != 0 && now.saturating_sub(x.at) < 3000 {
            return;
        }
        if x.n < 3 && now.saturating_sub(x.at) > 30 * DAY {
            x.n = 0;
        }
        let old = x.n;
        x.n = if strong {
            x.n.max(8)
        } else {
            (x.n + 1).min(64)
        };
        x.at = now;
        if x.n >= 3 && old != x.n {
            self.pending.insert(w.to_string());
        }
    }
    fn merge(&mut self, other: State, now: u64) {
        for (w, r) in other.rules {
            if valid(&w)
                && (r.right.is_empty() || pinyin(&r.right).is_some())
                && r.at <= now + DAY
                && self.rules.get(&w).is_none_or(|old| old < &r)
                && (self.rules.contains_key(&w) || self.rules.len() < MAX_RULES)
            {
                self.rules.insert(w, r);
            }
        }
        for (w, x) in other.words {
            if !(3..=64).contains(&x.n) || x.at > now + DAY || pinyin(&w).is_none() {
                continue;
            }
            let entry = self.words.entry(w.clone()).or_default();
            if x.n > entry.n {
                entry.n = x.n;
                self.pending.insert(w);
            }
            entry.at = entry.at.max(x.at);
        }
    }
    fn update(&mut self, cmd: &Value, now: u64) -> Result<(), String> {
        let get = |k: &str| cmd[k].as_str().unwrap_or("");
        match get("op") {
            "toggle" => self.disabled = cmd["enabled"] != true,
            "ack" => self.pending.clear(),
            "status" => {}
            _ if self.disabled => return Ok(()),
            "correct" => {
                let (wrong, right) = (get("wrong"), get("right"));
                if !valid(wrong) || wrong == right || (!right.is_empty() && pinyin(right).is_none())
                {
                    return Err("请填写两个不同的中文词，每个 2～12 字".into());
                }
                if !self.rules.contains_key(wrong) && self.rules.len() >= MAX_RULES {
                    return Err("纠错词表已满".into());
                }
                self.rules.insert(
                    wrong.to_owned(),
                    Rule {
                        right: right.to_owned(),
                        at: now,
                    },
                );
                if !right.is_empty() {
                    self.hear(right, true, now);
                }
            }
            "edit" => {
                // A same-length homophone correction inside the just committed span.
                // Never persist the source or create a global replacement from inferred edits.
                let (old, new) = (get("before"), get("after"));
                if old == new
                    || old.len() > 768
                    || old.len() != new.len()
                    || sensitive(old)
                    || sensitive(new)
                {
                    return Ok(());
                }
                let mut changes = old
                    .char_indices()
                    .zip(new.char_indices())
                    .filter(|((i, a), (j, b))| i != j || a != b);
                let Some(((first, _), _)) = changes.next() else {
                    return Ok(());
                };
                let last = changes.last().map_or(first, |((i, _), _)| i);
                for run in new.split(|c| !han(c)).filter(|w| !w.is_empty()) {
                    let offset = run.as_ptr() as usize - new.as_ptr() as usize;
                    if first < offset || last >= offset + run.len() {
                        continue;
                    }
                    for n in (2..=12.min(run.len() / 3)).rev() {
                        for start in (offset..=offset + run.len() - 3 * n).step_by(3) {
                            let end = start + 3 * n;
                            if start > first || end <= last {
                                continue;
                            }
                            let word = &new[start..end];
                            if word != run && !lexicon().contains_key(word) {
                                continue;
                            }
                            let Some(prev) = old.get(start..end) else {
                                continue;
                            };
                            if pinyin(word).is_some() && pinyin(word) == pinyin(prev) {
                                self.hear(word, true, now);
                                return Ok(());
                            }
                        }
                    }
                }
            }
            "hear" => {
                let text = get("text");
                if sensitive(text) || text.len() > 8192 {
                    return Ok(());
                }
                for w in extract(text).into_iter().take(48) {
                    self.hear(&w, false, now);
                }
                if let Some(array) = cmd["confirmed"].as_array() {
                    for w in array.iter().filter_map(Value::as_str).take(16) {
                        if text.contains(w) {
                            self.hear(w, true, now)
                        }
                    }
                }
            }
            "merge" => {
                let raw = get("wire");
                if raw.len() > 250_000 {
                    return Err("语音记忆过大".into());
                }
                self.merge(
                    serde_json::from_str(raw).map_err(|_| "语音记忆格式错误")?,
                    now,
                );
            }
            _ => return Err("未知操作".into()),
        }
        self.words.retain(|w, x| {
            (x.n >= 3 || now.saturating_sub(x.at) < 30 * DAY)
                && !self.rules.get(w).is_some_and(|r| !r.right.is_empty())
        });
        if self.words.len() > MAX_WORDS {
            let mut rank: Vec<_> = self
                .words
                .iter()
                .map(|(w, x)| (x.n >= 3, x.at, w.clone()))
                .collect();
            rank.sort();
            for (_, _, w) in rank.into_iter().take(self.words.len() - MAX_WORDS) {
                self.words.remove(&w);
            }
        }
        self.pending.retain(|w| self.words.contains_key(w));
        Ok(())
    }
    fn view(&self) -> Value {
        let mut ranked: Vec<_> = self.words.iter().collect();
        ranked.sort_by_key(|(_, x)| std::cmp::Reverse((x.at, x.n)));
        let mut wire = State::default();
        let mut hot = vec![];
        let mut rows = String::new();
        if !self.disabled {
            wire.rules = self.rules.clone();
            for (w, x) in &ranked {
                if x.n < 3 {
                    continue;
                }
                wire.words.insert(w.to_string(), (*x).clone());
                if hot.len() < 80 {
                    hot.push(w);
                }
                if self.pending.contains(*w) {
                    if let Some(py) = pinyin(w) {
                        rows.push_str(&format!("{py} \t{w}\tc={} d={} t=1\n", x.n, x.n));
                    }
                }
            }
        }
        let rules: BTreeMap<_, _> = wire
            .rules
            .iter()
            .filter(|(_, r)| !r.right.is_empty())
            .map(|(w, r)| (w, &r.right))
            .collect();
        let recent: Vec<_> = ranked
            .iter()
            .take(24)
            .map(|(w, x)| json!({"word":w,"score":x.n}))
            .collect();
        json!({"enabled":!self.disabled,"hot":hot,"rules":rules,"rows":rows,"recent":recent,"total":wire.words.len(),
          "wire":serde_json::to_string(&wire).unwrap()})
    }
}

pub fn run(raw: &str, command: &str) -> Result<String, String> {
    let mut state: State = serde_json::from_str(raw).map_err(|_| "无法读取语音记忆")?;
    let cmd: Value = serde_json::from_str(command).map_err(|_| "无效操作")?;
    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_millis() as u64;
    state.update(&cmd, now)?;
    Ok(json!({"state":serde_json::to_string(&state).unwrap(),"view":state.view()}).to_string())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn threshold_and_repeat() {
        let mut s = State::default();
        let cmd = json!({"op":"hear","text":"调整节点拓扑，节点拓扑"});
        for t in [1, 2, 4000] {
            s.update(&cmd, t).unwrap();
        }
        assert!(!s.view()["wire"].to_string().contains("节点拓扑"));
        s.update(&cmd, 8000).unwrap();
        assert!(s.view()["rows"]
            .as_str()
            .unwrap()
            .contains("jie dian tuo pu \t节点拓扑\tc=3"));
        assert_eq!(pinyin("重庆银行").unwrap(), "chong qing yin hang");
    }
    #[test]
    fn correction_round_trip() {
        let mut a = State::default();
        let mut b = State::default();
        a.update(
            &json!({"op":"correct","wrong":"莱茵金书","right":"莱茵金属"}),
            12,
        )
        .unwrap();
        let merge = json!({"op":"merge","wire":a.view()["wire"]});
        b.update(&merge, 13).unwrap();
        assert_eq!(a.view(), b.view());
        b.update(&json!({"op":"ack"}), 14).unwrap();
        b.update(&merge, 15).unwrap();
        assert_eq!(b.view()["rows"], "");
        assert_eq!(b.words["莱茵金属"].n, 8);
        b.update(&json!({"op":"correct","wrong":"莱茵金书","right":""}), 16)
            .unwrap();
        b.update(&merge, 17).unwrap();
        assert_eq!(b.view()["rules"], json!({}));
    }
    #[test]
    fn edited_homophones_only() {
        let mut s = State::default();
        s.update(
            &json!({"op":"edit","before":"节电拓扑","after":"节点拓扑"}),
            1,
        )
        .unwrap();
        assert_eq!(s.words["节点拓扑"].n, 8);
        s.update(
            &json!({"op":"edit","before":"节点拓扑","after":"语音识别"}),
            2,
        )
        .unwrap();
        assert_eq!(s.words.len(), 1);
    }
    #[test]
    fn privacy() {
        let mut s = State::default();
        for text in ["验证码是节点拓扑", "我的密码是组网", "莱茵金属 13900001234"]
        {
            s.update(&json!({"op":"hear","text":text}), 1).unwrap();
        }
        assert!(s.words.is_empty());
        s.update(&json!({"op":"toggle","enabled":false}), 2)
            .unwrap();
        s.update(&json!({"op":"hear","text":"节点拓扑"}), 3)
            .unwrap();
        assert!(s.words.is_empty());
    }
}
