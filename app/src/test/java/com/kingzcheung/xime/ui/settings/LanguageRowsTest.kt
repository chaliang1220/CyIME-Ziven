package com.kingzcheung.xime.ui.settings

import com.kingzcheung.xime.settings.InputLanguage
import org.junit.Assert.assertEquals
import org.junit.Test

class LanguageRowsTest {
    @Test
    fun disabledLanguagesAreFilteredOutAndEnabledStayUnique() {
        val staleOrder = listOf("zh", "en", "ja", "zh")
        val enabled = setOf(InputLanguage.CHINESE, InputLanguage.ENGLISH, InputLanguage.UNSPECIFIED)
        val rows = languageRows(staleOrder, enabled)
        assertEquals(listOf("zh", "en"), rows)
    }

    @Test
    fun turningOffALanguageRemovesItFromRows() {
        val order = listOf("zh", "ja", "en")
        order.filter { it != "en" }.forEach { off ->
            val enabled = InputLanguage.supported.filter { it.id != off }.toSet()
            val rows = languageRows(order, enabled)
            assertEquals(rows.distinct(), rows)
            assertEquals(order.filter { it != off }, rows)
        }
    }

    @Test
    fun coreLanguagesNeverFoldUnderMoreLanguages() {
        val enabled = setOf(InputLanguage.CHINESE, InputLanguage.ENGLISH, InputLanguage.UNSPECIFIED)
        val rows = languageRows(listOf("zh", "en"), enabled)
        val folded = foldedLanguages(rows, enabled)
        assertEquals(false, "zh" in folded)
        assertEquals(false, "en" in folded)
        assertEquals(false, "ja" in folded)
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
        assertEquals(listOf("ja", "en", "zh"), rows)
    }
}
