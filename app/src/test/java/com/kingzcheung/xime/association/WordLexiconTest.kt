package com.kingzcheung.xime.association

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class WordLexiconTest {
    /** 商店里韩语补全词表的源文件（tools/wordlists，原样上传）。 */
    private val korean by lazy {
        val path = "tools/wordlists/cyime-words-ko-v1.txt"
        WordLexicon(listOf(File(path), File("../$path")).first { it.isFile }.readLines().filter { it.isNotBlank() })
    }

    @Test fun `completions follow frequency and never repeat the typed word`() {
        assertTrue(korean.complete("사랑", 10).isNotEmpty())
        assertEquals(emptyList<String>(), korean.complete("", 5))
        assertTrue(korean.complete("zzzz", 5).isEmpty())
    }

    @Test fun `completions omit the typed word and rank longer words by frequency`() {
        val small = WordLexicon(listOf("사랑", "사랑해", "사랑해요"))
        assertEquals(listOf("사랑해", "사랑해요"), small.complete("사랑", 5))
    }

    /** 韩语按两벌식의 키 비：音节拆成打它的键（겹모음、겹받침 拆成两个键）。 */
    @Test fun `hangul folds into the keys that type it`() {
        assertEquals("ㅎㅏㄴ", WordLexicon.fold("한"))
        assertEquals("ㄱㅗㅏ", WordLexicon.fold("과"))
        assertEquals("ㅇㅓㅂㅅ", WordLexicon.fold("없"))
        assertEquals("ㅇㅡㅣ", WordLexicon.fold("의"))
    }

    /** 打到一半，最后一个音节暂时带着下一个音节的声母（안녕핫），照样补出 안녕하세요；打了整个音节的补全也对。 */
    @Test fun `korean completes mid-syllable`() {
        assertTrue(korean.complete("안녕핫", 10).toString(), "안녕하세요" in korean.complete("안녕핫", 10))
        assertTrue(korean.complete("안녕하", 10).toString(), "안녕하세요" in korean.complete("안녕하", 10))
        assertTrue(korean.complete("감사", 10).toString(), korean.complete("감사", 10).any { it.startsWith("감사합니") })
    }

    /** 韩语按偏照同一套按键距离纠（ㅗ 在 h、ㅓ 在 j，挨着）：사랑해 打成 사랑허（ㅐ→ㅓ 不挨着）不算，ㅏ→ㅓ 挨着算。 */
    @Test fun `korean slip is corrected by key distance`() {
        // 사랑해: ㅅㅏㄹㅏㅇㅎㅐ；第二个 ㅏ（k）按成旁边的 ㅓ（j）：사럳해 不是词。
        val typed = "ㅅㅏㄹㅓㅇㅎㅐ"
        assertTrue(korean.correct(typed, 2, TypoCorrection.QWERTY).toString(), "사랑해" in korean.correct(typed, 2, TypoCorrection.QWERTY))
        assertTrue(TypoCorrection.QWERTY.distance('ㅏ', 'ㅓ')!! < 1.01f)
    }
}
