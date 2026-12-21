package com.kingzcheung.xime.ui.keyboard

import org.junit.Assert.assertEquals
import org.junit.Test

class LongPressChoiceTest {
    private fun route(label: String, accentLetters: String = ""): Pair<String, String> {
        var path = ""
        var value = ""
        commitLongPressChoice(label, { path = "commit"; value = it }, { path = "key"; value = it }, accentLetters)
        return path to value
    }

    @Test
    fun lowercaseLetterJoinsPinyinLikeATap() {
        // h + 长按 g 选 g：应接到拼音里，不能先上屏首选「和」再上屏 g。
        assertEquals("key" to "g", route("g"))
    }

    @Test
    fun otherChoicesStillCommitDirectly() {
        assertEquals("commit" to "G", route("G"))
        assertEquals("commit" to "è", route("è"))
        assertEquals("commit" to "3", route("3"))
    }

    @Test
    fun letterKeyboardLettersJoinTheWordBeingTyped() {
        // 韩语长按的 ㄲ 交给组字；别的键盘上同样的字母直接上屏。
        val korean = com.kingzcheung.xime.settings.LetterLanguage.KOREAN.extraLetters
        assertEquals("key" to "ㄲ", route("ㄲ", korean))
        assertEquals("key" to "ㅏ", route("ㅏ", korean))
        assertEquals("commit" to "A", route("A", korean))
        assertEquals("commit" to "가", route("가", korean))
        assertEquals("commit" to "ㄲ", route("ㄲ", ""))
        assertEquals("commit" to "á", route("á", korean))
    }

    @Test
    fun accentBubbleFollowsShift() {
        val accents = "èéÈÉ"
        // Shift 后气泡显示大写，和键帽一致；没 Shift 照旧小写。
        assertEquals(listOf("È", "É"), listOf("è", "é").map { longPressShownLabel(it, true, accents) })
        assertEquals("è", longPressShownLabel("è", false, accents))
        // 标点、别的字母不变。
        assertEquals("«", longPressShownLabel("«", true, accents))
        assertEquals("ñ", longPressShownLabel("ñ", true, accents))
        // 英文键盘（没有本语言字母）不改。
        assertEquals("g", longPressShownLabel("g", true, ""))
    }

    @Test
    fun koreanJamoHaveNoCaseInLongPressBubbles() {
        for (letters in com.kingzcheung.xime.settings.LetterLanguage.entries) {
            for (char in letters.extraLetters) {
                assertEquals("${letters.schemaId} $char", char.toString(),
                    longPressShownLabel(char.toString(), true, letters.extraLetters))
            }
        }
    }
}
