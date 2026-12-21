package com.kingzcheung.xime.settings

import org.junit.Assert.*
import org.junit.Test

class LanguageSwitchPreferencesTest {
    private val zh = InputLanguage.CHINESE
    private val en = InputLanguage.ENGLISH
    private val ja = InputLanguage.JAPANESE
    private val all = linkedSetOf(zh, ja, en)

    @Test fun defaultKeepsCurrentNativeLanguageAndEnglishRegardlessOfLanguageOrder() {
        val options = LanguageSwitchOptions()
        assertEquals(en, LanguageSwitchPreferences.target(zh, zh, options, listOf(ja, zh, en), all))
        assertEquals(zh, LanguageSwitchPreferences.target(en, zh, options, listOf(ja, zh, en), all))
        assertEquals(en, LanguageSwitchPreferences.target(ja, ja, options, listOf(zh, en, ja), all))
        assertEquals(ja, LanguageSwitchPreferences.target(en, ja, options, listOf(zh, en, ja), all))
    }

    /** 12-07：开了全部语言、从列表进了韩语后，语言键只在它和英文之间来回，回不到中文。 */
    @Test fun defaultReturnsFromALetterLanguageToTheFirstLanguageNotEnglish() {
        val options = LanguageSwitchOptions()
        val ko = InputLanguage.KOREAN
        val order = listOf(zh, en, ja, ko)
        val available = setOf(zh, en, ja, ko)
        assertEquals(zh, LanguageSwitchPreferences.target(ko, ko, options, order, available))
        // 从中文出发照旧是中文 ↔ 英文；从英文回进英文之前的语言。
        assertEquals(en, LanguageSwitchPreferences.target(zh, zh, options, order, available))
        assertEquals(zh, LanguageSwitchPreferences.target(en, zh, options, order, available))
        assertEquals(ko, LanguageSwitchPreferences.target(en, ko, options, order, available))
        // 日语保持和英文互切（原有约定）。
        assertEquals(en, LanguageSwitchPreferences.target(ja, ja, options, order, available))
    }

    @Test fun letterLanguageThatIsFirstOrAloneStillSwitchesWithEnglish() {
        val options = LanguageSwitchOptions()
        val ko = InputLanguage.KOREAN
        assertEquals(en, LanguageSwitchPreferences.target(ko, ko, options, listOf(ko, en, zh), setOf(ko, en, zh)))
        assertEquals(en, LanguageSwitchPreferences.target(ko, ko, options, listOf(zh, en, ko), setOf(en, ko)))
        assertNull(LanguageSwitchPreferences.homeFrom(InputLanguage.UNSPECIFIED, listOf(zh, en), setOf(zh, en, InputLanguage.UNSPECIFIED)))
    }

    @Test fun defaultDoesNotEnableADisabledNativeLanguage() {
        assertNull(LanguageSwitchPreferences.target(en, zh, LanguageSwitchOptions(), listOf(en), setOf(en)))
    }

    @Test fun cycleUsesTheSavedLanguageOrderAndWraps() {
        val options = LanguageSwitchOptions(LanguageSwitchMode.CYCLE)
        val order = listOf(en, ja, zh)
        assertEquals(ja, LanguageSwitchPreferences.target(en, zh, options, order, all))
        assertEquals(zh, LanguageSwitchPreferences.target(ja, ja, options, order, all))
        assertEquals(en, LanguageSwitchPreferences.target(zh, zh, options, order, all))
    }

    @Test fun cycleSkipsDisabledOrUnavailableLanguagesAndDuplicateEntries() {
        val options = LanguageSwitchOptions(LanguageSwitchMode.CYCLE)
        assertEquals(en, LanguageSwitchPreferences.target(zh, zh, options, listOf(zh, ja, ja, en), setOf(zh, en)))
        assertNull(LanguageSwitchPreferences.target(en, zh, options, listOf(en), setOf(en)))
    }

    @Test fun specificChineseAndEnglishDoesNotDependOnTheEngineFallback() {
        val options = LanguageSwitchOptions(LanguageSwitchMode.SPECIFIC_ENGLISH, zh)
        assertEquals(zh, LanguageSwitchPreferences.target(en, ja, options, all.toList(), all))
        assertEquals(en, LanguageSwitchPreferences.target(zh, zh, options, all.toList(), all))
        assertEquals(zh, LanguageSwitchPreferences.target(ja, ja, options, all.toList(), all))
    }

    @Test fun specificJapaneseAndEnglishRetainsAnExplicitChoice() {
        val options = LanguageSwitchOptions(LanguageSwitchMode.SPECIFIC_ENGLISH, ja)
        assertEquals(ja, LanguageSwitchPreferences.target(zh, zh, options, all.toList(), all))
        assertEquals(en, LanguageSwitchPreferences.target(ja, ja, options, all.toList(), all))
        assertEquals(ja, LanguageSwitchPreferences.target(en, zh, options, all.toList(), all))
    }

    @Test fun invalidSpecificChoiceFallsBackToAnAvailableNativeLanguage() {
        val options = LanguageSwitchOptions(LanguageSwitchMode.SPECIFIC_ENGLISH, ja)
        assertEquals(zh, LanguageSwitchPreferences.target(en, zh, options, listOf(en, zh), setOf(en, zh)))
        assertNull(LanguageSwitchPreferences.target(en, zh, options, listOf(en), setOf(en)))
    }

    @Test fun specificChoicesListEveryNonEnglishLanguageNotOnlyChineseAndJapanese() {
        val choices = LanguageSwitchPreferences.specificChoices(listOf(zh, en))
        assertFalse(en in choices)
        assertEquals(zh, choices.first())
        assertEquals(InputLanguage.supported.filterNot { it == en }.toSet(), choices.toSet())
        if (InputLanguage.KOREAN in InputLanguage.supported) assertTrue(InputLanguage.KOREAN in choices)
    }

    @Test fun specificKoreanAndEnglishSwitchesBothWays() {
        val ko = InputLanguage.KOREAN
        val options = LanguageSwitchOptions(LanguageSwitchMode.SPECIFIC_ENGLISH, ko)
        val available = setOf(zh, en, ko)
        assertEquals(ko, LanguageSwitchPreferences.target(zh, zh, options, listOf(zh, en, ko), available))
        assertEquals(en, LanguageSwitchPreferences.target(ko, ko, options, listOf(zh, en, ko), available))
        assertEquals(ko, LanguageSwitchPreferences.target(en, zh, options, listOf(zh, en, ko), available))
    }

    @Test fun specificPairSwitchesBetweenTwoLanguagesWithoutEnglish() {
        val partner = InputLanguage.JAPANESE
        val options = LanguageSwitchOptions(LanguageSwitchMode.SPECIFIC_PAIR, zh, partner)
        val available = setOf(zh, en, partner)
        val order = listOf(zh, en, partner)
        assertEquals(partner, LanguageSwitchPreferences.target(zh, zh, options, order, available))
        assertEquals(zh, LanguageSwitchPreferences.target(partner, partner, options, order, available))
        // 在英文里按语言键：回到第一种语言。
        assertEquals(zh, LanguageSwitchPreferences.target(en, zh, options, order, available))
    }

    @Test fun specificPairFallsBackToEnglishWhenThePartnerIsMissing() {
        val partner = InputLanguage.JAPANESE
        // 没选另一种、另一种没开、或和第一种相同：照「指定语言与英文切换」。
        for (missing in listOf(null, partner, zh)) {
            val options = LanguageSwitchOptions(LanguageSwitchMode.SPECIFIC_PAIR, zh, missing)
            assertEquals("$missing", en, LanguageSwitchPreferences.target(zh, zh, options, listOf(zh, en), setOf(zh, en)))
            assertEquals("$missing", zh, LanguageSwitchPreferences.target(en, zh, options, listOf(zh, en), setOf(zh, en)))
        }
        assertNull(LanguageSwitchPreferences.target(en, zh, LanguageSwitchOptions(LanguageSwitchMode.SPECIFIC_PAIR, zh, partner),
            listOf(en), setOf(en)))
    }

    @Test fun pairChoiceKeepsTheOldStoredModes() {
        val partner = InputLanguage.JAPANESE
        // 「当前语言 ↔ 英文」就是原来的默认，存的值不变。
        assertEquals(LanguageSwitchOptions(), LanguageSwitchPreferences.pair(null, en))
        assertEquals(LanguageSwitchOptions(), LanguageSwitchPreferences.pair(null, partner))
        assertEquals(LanguageSwitchOptions(LanguageSwitchMode.SPECIFIC_ENGLISH, ja), LanguageSwitchPreferences.pair(ja, en))
        assertEquals(LanguageSwitchOptions(LanguageSwitchMode.SPECIFIC_ENGLISH, ja), LanguageSwitchPreferences.pair(ja, ja))
        assertEquals(LanguageSwitchOptions(LanguageSwitchMode.SPECIFIC_PAIR, zh, partner), LanguageSwitchPreferences.pair(zh, partner))
    }

    @Test fun switchingLanguageDoesNotOverrideSelectedSchemeOrLayout() {
        val entries = listOf("rime_ice", "t9_pinyin", "japanese", "japanese_kana").map { SchemaInfo(it, it, "", "", "") }
        val options = LanguageSwitchOptions(LanguageSwitchMode.SPECIFIC_ENGLISH, ja)
        val target = LanguageSwitchPreferences.target(en, zh, options, all.toList(), all)!!
        assertEquals("japanese_kana", InputProfileSelection.preferred(entries, target, "japanese_kana", "t9_pinyin")?.schemaId)
    }
}
