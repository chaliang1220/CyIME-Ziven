package com.kingzcheung.xime.service

import com.kingzcheung.xime.settings.DoublePinyinScheme
import com.kingzcheung.xime.settings.DoublePinyinSchemes
import com.kingzcheung.xime.settings.InputLayout
import com.kingzcheung.xime.settings.InputModes
import com.kingzcheung.xime.settings.InputProfiles
import com.kingzcheung.xime.settings.InputScheme
import com.kingzcheung.xime.settings.LayoutKind
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DoublePinyinCapitalsTest {
    @Test fun shiftedLettersStayInCompositionAcrossTheAlphabeticDoublePinyinTemplates() {
        val custom = DoublePinyinScheme.CUSTOM_PREFIX + "1".repeat(32)
        for (id in DoublePinyinScheme.BUILTINS.map { it.id } + custom) {
            val state = InputUIState(currentSchemaId = id)
            assertTrue(id, state.typesEnglishCapitals())
            assertTrue(id, state.remembersEnglishOnEnter("MyRepo"))
            assertFalse(id, state.remembersEnglishOnEnter("jbtm"))
            assertFalse(id, state.copy(isAsciiMode = true).typesEnglishCapitals())
            val profile = InputProfiles.describe(id)
            assertFalse(id, DoublePinyinSchemes.acceptsEnglishCapitals(profile.copy(layout = InputLayout("qwerty_17", "17键", LayoutKind.MERGED))))
            assertFalse(id, DoublePinyinSchemes.acceptsEnglishCapitals(profile.handwriting()))
        }
    }

    @Test fun mergedKeysT9AndImportedSchemesKeepTheirOwnCaseRules() {
        for (id in listOf("pinyin_17jian", DoublePinyinScheme.t9Id("double_pinyin_flypy"),
            DoublePinyinScheme.LXSQ17_ID, DoublePinyinScheme.layoutVariantId("double_pinyin_flypy", "custom17"),
            "t9_pinyin", "flypy", "jaroomaji", "zime_zhuyin")) {
            assertFalse(id, InputUIState(currentSchemaId = id).typesEnglishCapitals())
        }
        val imported = InputProfiles.describe("third_party", scheme = InputScheme.DOUBLE_PINYIN,
            language = com.kingzcheung.xime.settings.InputLanguage.CHINESE)
        assertFalse(DoublePinyinSchemes.acceptsEnglishCapitals(imported))
    }

    @Test fun fullPinyinAndEnglishWordsStillLearnTypedWords() {
        for (id in listOf("rime_ice", InputModes.ENGLISH_WORDS)) {
            val state = InputUIState(currentSchemaId = id)
            assertTrue(id, state.typesEnglishCapitals())
            assertTrue(id, state.remembersEnglishOnEnter("review"))
        }
    }
}
