package com.kingzcheung.xime.stats

/** 把屏幕键盘/实体键盘传来的键名归一到键盘图上的键标识。只保留键名，不保留任何输入文字。 */
object TypingKeyIds {
    fun canonical(raw: String): String? {
        val s = raw.trim().lowercase()
        if (s.isEmpty()) return null
        if (s.length == 1) return single(s[0])
        return when (s) {
            "delete", "backspace" -> "backspace"
            "enter", "return", "numpad_enter" -> "enter"
            "space", "spacebar" -> "space"
            "tab" -> "tab"
            "escape", "esc" -> "esc"
            "caps", "capslock", "caps_lock" -> "caps"
            "shift", "shift_left" -> "shift_l"
            "shift_right" -> "shift_r"
            "ctrl", "control", "ctrl_left" -> "ctrl"
            "ctrl_right" -> "ctrl_r"
            "alt", "option", "alt_left" -> "alt"
            "alt_right", "option_right" -> "alt_r"
            "meta", "win", "cmd", "command" -> "meta"
            "meta_right", "cmd_right", "win_right" -> "meta_r"
            "fn" -> "fn"
            "insert" -> "insert"
            "home" -> "home"
            "end" -> "end"
            "pageup", "page_up" -> "pageup"
            "pagedown", "page_down" -> "pagedown"
            "arrow_left", "left" -> "left"
            "arrow_right", "right" -> "right"
            "arrow_up", "up" -> "up"
            "arrow_down", "down" -> "down"
            else -> {
                val fn = s.removePrefix("f").toIntOrNull()
                if (s.startsWith("f") && fn != null && fn in 1..24) "f$fn" else null
            }
        }
    }

    private fun single(c: Char): String? {
        if (c in 'a'..'z' || c in '0'..'9') return c.toString()
        return when (c) {
            ' ' -> "space"
            '-', '－', '—' -> "minus"
            '=', '＝' -> "equal"
            '[', '【' -> "lbracket"
            ']', '】' -> "rbracket"
            '\\', '、' -> "backslash"
            ';', '；', '：' -> "semicolon"
            '\'', '"', '“', '”' -> "quote"
            ',', '，', '《' -> "comma"
            '.', '。', '》' -> "period"
            '/', '？' -> "slash"
            '`', '·' -> "grave"
            '！' -> "1"
            '（' -> "9"
            '）' -> "0"
            '…' -> "6"
            else -> null
        }
    }
}
