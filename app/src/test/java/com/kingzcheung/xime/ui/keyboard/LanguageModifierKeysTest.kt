package com.kingzcheung.xime.ui.keyboard

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import com.kingzcheung.xime.settings.LetterLanguage
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * 用户 11-17：各语言键盘的字母键和 26 键一样：Shift 拖过去打大写；按住 !@# 拖过去或另一根手指点它发 Ctrl+字母，
 * 拉丁字母认字母本身，韩语按位置取 26 键同一格的字母（和电脑上一样）。
 */
class LanguageModifierKeysTest {
    private val korean = listOf(
        listOf("ㅂ", "ㅈ", "ㄷ", "ㄱ", "ㅅ", "ㅛ", "ㅕ", "ㅑ", "ㅐ", "ㅔ"),
        listOf("ㅁ", "ㄴ", "ㅇ", "ㄹ", "ㅎ", "ㅗ", "ㅓ", "ㅏ", "ㅣ"),
        listOf("ㅋ", "ㅌ", "ㅊ", "ㅍ", "ㅠ", "ㅜ", "ㅡ"),
    )
    private val qwerty = listOf("qwertyuiop", "asdfghjkl", "zxcvbnm").map { row -> row.map(Char::toString) }

    @Test fun `korean keys send the ctrl letter of the same cell`() {
        assertEquals('c', LetterLanguage.ctrlLetter('ㅊ', korean))
        assertEquals('C', LetterLanguage.ctrlLetter('ㅊ', korean)?.uppercaseChar())
        assertEquals('v', LetterLanguage.ctrlLetter('ㅍ', korean))
        assertEquals('z', LetterLanguage.ctrlLetter('ㅋ', korean))
        assertEquals('a', LetterLanguage.ctrlLetter('ㅁ', korean))
        assertEquals('q', LetterLanguage.ctrlLetter('ㅂ', korean))
        assertEquals('p', LetterLanguage.ctrlLetter('ㅔ', korean))
        // 超出 26 键那一格的不多：第三排只有 7 个键。
        assertEquals('m', LetterLanguage.ctrlLetter('ㅡ', korean))
    }

    @Test fun `latin keyboards keep the letter itself and non-latin extras have no ctrl letter`() {
        assertEquals('a', LetterLanguage.ctrlLetter('a', qwerty))
        assertEquals('q', LetterLanguage.ctrlLetter('Q', qwerty))
        assertEquals('w', LetterLanguage.ctrlLetter('w', qwerty))
        for (key in "ñäöüßéèàçÑ") assertNull("$key", LetterLanguage.ctrlLetter(key, qwerty))
        assertNull(LetterLanguage.ctrlLetter('!', korean))
        assertNull(LetterLanguage.ctrlLetter('中', korean))
    }

    @Test fun `key letters cover every language keyboard but not symbols or kana`() {
        for (key in "aZㅂㄲ") assertTrue("$key", LetterLanguage.isKeyLetter(key))
        for (key in "!,'1あ中йñ") assertFalse("$key", LetterLanguage.isKeyLetter(key))
    }

    private val keyboard = Rect(0f, 0f, 400f, 280f)
    private val shift = Rect(0f, 160f, 60f, 220f)
    private val symbol = Rect(0f, 220f, 60f, 280f)
    private val c = Rect(100f, 160f, 140f, 220f)
    private val ha = Rect(355f, 10f, 400f, 75f)
    private val commits = mutableListOf<String>()
    private fun koreanTargets() = ShiftSlideTargets(ctrlLetterOf = { LetterLanguage.ctrlLetter(it, korean) }).apply {
        keyboardBounds = keyboard
        put("ㅊ", "ㅊ", c, commits::add)
        put("ㅡ", "ㅡ", ha, commits::add)
    }

    @Test fun `shift drag onto a korean key commits that key`() {
        val targets = koreanTargets()
        targets.move(shift, c.center)!!.commit()
        targets.move(shift, ha.center)!!.commit()
        // 键盘自己的大写交给 Shift（按着 Shift 送出）：ㅊ 由组字换成 ㅉ。
        assertEquals(listOf("ㅊ", "ㅡ"), commits)
    }

    @Test fun `ctrl drag and ctrl tap on a korean key send the letter of its cell`() {
        val targets = koreanTargets()
        val sent = mutableListOf<Char>()
        targets.beginCtrl { sent += it }
        val target = targets.move(symbol, c.center)
        assertEquals('c', target?.ctrl)
        assertTrue(targets.ctrlTap("ㅊ"))
        assertFalse(targets.ctrlTap("!"))
        assertEquals(listOf('c'), sent)
        assertEquals('c', targets.ctrlLetter('ㅊ'))
        targets.finish()
        assertFalse("松开 !@# 后点字母照常打字", targets.ctrlTap("ㅊ"))
        assertTrue(commits.isEmpty())
    }

    @Test fun `default targets still only send latin ctrl letters`() {
        val targets = ShiftSlideTargets().apply { keyboardBounds = keyboard }
        targets.put("q", "q", c) { }
        targets.put("ñ", "ñ", ha) { }
        targets.beginCtrl { }
        assertEquals('q', targets.move(symbol, c.center)?.ctrl)
        assertNull(targets.move(symbol, ha.center))
        assertFalse(targets.ctrlTap("ñ"))
        targets.finish()
    }

    @Test fun `enter target sends ctrl enter`() {
        val targets = koreanTargets()
        val enter = Rect(330f, 220f, 400f, 280f)
        targets.putEnter("enter", enter)
        targets.beginCtrl { }
        assertEquals(com.kingzcheung.xime.keyboard.CtrlShortcuts.ENTER, targets.move(symbol, enter.center)?.ctrl)
        targets.finish()
    }
}
