/// Unified AI Polish & ASR Hotword Prompt Builder (shared across macOS, Android, and future Windows).
///
/// Keeping prompt templates in `zime-core` guarantees identical output style and hotword behavior
/// across every platform without drift.

pub fn polish_system_prompt(style_id: &str, hotwords: &[&str]) -> String {
    let base = match style_id {
        "formal" => "你是输入法职场润色助手。请将用户的语音转写文本改写为清晰、专业、得体的书面表达，修正错别字与标点，保留原意。只输出改写后的最终文本，不要解释。",
        "concise" => "你是输入法精简助手。请提炼用户语音转写文本的核心意思，删除冗余重复与口头禅，输出简短有力的句子，修正错别字与标点。只输出最终文本，不要解释。",
        "casual" => "你是输入法聊天润色助手。请将用户的语音转写文本整理得自然流畅、像朋友聊天一样轻松，去除卡顿和无意义语气词，补全自然标点。只输出最终文本，不要解释。",
        "translate" => "你是中英互译助手。若用户输入以中文为主则翻译为地道自然的英文，若以英文为主则翻译为准确流畅的简体中文。只输出译文，不要解释。",
        "raw" | "correct" => "你是输入法文字校对助手。仅修正明显的同音错别字与基础标点，不做风格改写。只输出最终文本，不要解释。",
        _ => "你是输入法语音润色助手。请去除用户语音转写中的口水词（如嗯、呃、那个、就是说）、重复卡顿，修正同音错别字并补全准确标点，保持原本意思和自然口吻。只输出润色后的最终文本，不要加引号或任何解释。",
    };

    let clean_words: Vec<&str> = hotwords
        .iter()
        .map(|w| w.trim())
        .filter(|w| !w.is_empty())
        .take(80)
        .collect();

    if clean_words.is_empty() {
        base.to_string()
    } else {
        format!(
            "{}\n\n【用户个人常用词库参考（遇到同音或近音词时优先采用以下写法）】：{}",
            base,
            clean_words.join("、")
        )
    }
}

pub fn asr_transcription_prompt(hotwords: &[&str]) -> String {
    let clean_words: Vec<&str> = hotwords
        .iter()
        .map(|w| w.trim())
        .filter(|w| !w.is_empty())
        .take(80)
        .collect();

    if clean_words.is_empty() {
        "请准确转写这段语音的内容，保留中英文混排，不要添加任何多余解释。".to_string()
    } else {
        format!(
            "请准确转写这段语音的内容，保留中英文混排，不要添加任何多余解释。参考常用词：{}",
            clean_words.join("、")
        )
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn polish_prompt_includes_hotwords() {
        let p = polish_system_prompt("formal", &["ZIME", "莱茵金属", "  "]);
        assert!(p.contains("职场润色"));
        assert!(p.contains("ZIME、莱茵金属"));
    }

    #[test]
    fn asr_prompt_handles_empty_hotwords() {
        let p = asr_transcription_prompt(&[]);
        assert!(p.contains("准确转写"));
        assert!(!p.contains("参考常用词"));
    }
}
