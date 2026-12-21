package com.kingzcheung.xime.ui.settings

import com.kingzcheung.xime.settings.InputLanguage
import org.junit.Assert.assertEquals
import org.junit.Test

class LanguageRowsTest {
    private val all = InputLanguage.supported.map { it.id }

    @Test
    fun justTurnedOffLanguageAppearsOnce() {
        // 关掉韩语后的那一帧：拖动顺序还没更新，仍含 ko。
        val staleOrder = listOf("zh", "en", "ko", "ja")
        val enabled = setOf(InputLanguage.CHINESE, InputLanguage.ENGLISH, InputLanguage.JAPANESE, InputLanguage.UNSPECIFIED)
        val rows = languageRows(staleOrder, enabled)
        assertEquals(rows.distinct(), rows)
        assertEquals(all.toSet(), rows.toSet())
        assertEquals(listOf("zh", "en", "ja"), rows.take(3))
    }

    @Test
    fun everyLanguageTurnedOffOneByOneStaysUnique() {
        val order = listOf("zh", "ja", "en", "ko")
        order.filter { it != "en" }.forEach { off ->
            val enabled = InputLanguage.supported.filter { it.id != off }.toSet()
            val rows = languageRows(order, enabled)
            assertEquals(rows.distinct(), rows)
            assertEquals(off, rows.last())
        }
    }

    @Test
    fun unusedLetterLanguagesFoldUnderMoreLanguages() {
        val enabled = setOf(InputLanguage.CHINESE, InputLanguage.ENGLISH, InputLanguage.UNSPECIFIED)
        val rows = languageRows(listOf("zh", "en", "ko"), enabled)
        val folded = foldedLanguages(rows, enabled)
        // 开着的、以及非字母语言的中文、日语都不收；没开的韩语收进去。
        assertEquals(false, "zh" in folded)
        assertEquals(false, "en" in folded)
        assertEquals(false, "ja" in folded)
        assertEquals(true, "ko" in folded)
        val closed = languageListRows(rows, enabled, moreOpen = false)
        assertEquals(MORE_LANGUAGES_ROW, closed.last())
        assertEquals(rows.filterNot { it in folded }, closed.dropLast(1))
        val open = languageListRows(rows, enabled, moreOpen = true)
        assertEquals(closed + folded, open)
        assertEquals(open.distinct(), open)
    }

    @Test
    fun noMoreLanguagesRowWhenEveryLanguageIsOn() {
        val enabled = InputLanguage.supported.toSet()
        val rows = languageRows(InputLanguage.supported.map { it.id }, enabled)
        assertEquals(rows, languageListRows(rows, enabled, moreOpen = false))
    }

    @Test
    fun keepsDragOrderOfEnabledLanguages() {
        val enabled = setOf(InputLanguage.JAPANESE, InputLanguage.CHINESE, InputLanguage.ENGLISH)
        val rows = languageRows(listOf("ja", "en", "zh"), enabled)
        assertEquals(listOf("ja", "en", "zh"), rows.take(3))
    }
}
