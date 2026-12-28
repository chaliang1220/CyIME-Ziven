package com.kingzcheung.xime.ui

import androidx.compose.ui.test.assertIsSelected
import android.content.Context
import android.content.ContextWrapper
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.test.core.app.ApplicationProvider
import com.kingzcheung.xime.settings.InputLanguage
import com.kingzcheung.xime.settings.InputModes
import com.kingzcheung.xime.settings.LanguagePreferences
import com.kingzcheung.xime.settings.SchemaInfo
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.ui.menubar.SchemaListView
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class LanguageSettingsOrderTest {
    @get:Rule val rule = createComposeRule()

    private fun dragCardOver(fromTag: String, toTag: String) {
        rule.onNodeWithTag(toTag).performScrollTo().assertIsDisplayed()
        val source = rule.onNodeWithTag(fromTag).assertIsDisplayed()
        val from = source.fetchSemanticsNode().boundsInRoot
        val to = rule.onNodeWithTag(toTag).fetchSemanticsNode().boundsInRoot
        rule.mainClock.autoAdvance = false
        try {
            source.performTouchInput { down(Offset(width * 0.25f, center.y)) }
            rule.mainClock.advanceTimeBy(700)
            source.performTouchInput { moveBy(Offset(0f, to.center.y - from.center.y)); up() }
        } finally { rule.mainClock.autoAdvance = true }
        rule.waitForIdle()
    }

    private fun isolatedContext(): Context {
        val app = ApplicationProvider.getApplicationContext<Context>()
        val namespace = "language-order-audit-${System.nanoTime()}"
        return object : ContextWrapper(app) {
            override fun getSharedPreferences(name: String, mode: Int) =
                app.getSharedPreferences("$namespace-$name", mode)
        }
    }

    @Test fun completedSetupWithoutLanguageChoiceStartsWithChineseAndRequiredEnglish() {
        val context = isolatedContext()
        val prefs = SettingsPreferences.getPrefsPublic(context)
        SettingsPreferences.setSetupCompleted(context, true)
        assertEquals(setOf(InputLanguage.CHINESE, InputLanguage.ENGLISH, InputLanguage.UNSPECIFIED), LanguagePreferences.enabled(context))
        LanguagePreferences.initialize(context)
        assertEquals(setOf("zh", "en", "und"), prefs.getStringSet(LanguagePreferences.KEY, emptySet()))

        prefs.edit().putStringSet(LanguagePreferences.KEY, setOf("zh", "ja")).commit()
        assertEquals(setOf(InputLanguage.CHINESE, InputLanguage.JAPANESE, InputLanguage.ENGLISH, InputLanguage.UNSPECIFIED), LanguagePreferences.enabled(context))
        LanguagePreferences.initialize(context)
        assertEquals(setOf("zh", "ja", "en", "und"), prefs.getStringSet(LanguagePreferences.KEY, emptySet()))
    }

    @Test fun oldJapaneseOnlyChoiceKeepsChineseOffAndAddsRequiredEnglish() {
        val context = isolatedContext()
        val prefs = SettingsPreferences.getPrefsPublic(context)
        prefs.edit().putStringSet(LanguagePreferences.KEY, setOf("ja")).commit()
        LanguagePreferences.initialize(context)
        assertEquals(setOf("ja", "en", "und"), prefs.getStringSet(LanguagePreferences.KEY, emptySet()))
        assertEquals(setOf(InputLanguage.JAPANESE, InputLanguage.ENGLISH, InputLanguage.UNSPECIFIED), LanguagePreferences.enabled(context))
        assertEquals(listOf(InputLanguage.ENGLISH, InputLanguage.JAPANESE), InputModes.languageOrder(context))

        prefs.edit().putStringSet(LanguagePreferences.KEY, setOf("en")).commit()
        assertEquals(setOf(InputLanguage.ENGLISH, InputLanguage.UNSPECIFIED), LanguagePreferences.enabled(context))
        assertEquals(listOf(InputLanguage.ENGLISH), InputModes.languageOrder(context))
        val choices = InputModes.languageChoices(listOf(
            SchemaInfo("rime_ice", "中文26键", "", "", ""),
            SchemaInfo("japanese", "日语", "", "", "")),
            "rime_ice", emptyMap(), InputModes.languageOrder(context))
        assertEquals(listOf(InputModes.ENGLISH), choices.map { it.schemaId })
    }

}
