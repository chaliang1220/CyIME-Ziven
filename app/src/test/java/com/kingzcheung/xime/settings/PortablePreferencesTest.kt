package com.kingzcheung.xime.settings

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.kingzcheung.xime.ui.keyboard.KeyboardInputPreferences
import kotlinx.coroutines.runBlocking
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config

@RunWith(AndroidJUnit4::class)
@Config(sdk = [34], application = android.app.Application::class)
class PortablePreferencesTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()

    @Test fun settingsOnlyExportDoesNotReadOrLeakPersonalOrDeviceData() = runBlocking {
        val prefs = SettingsPreferences.getPrefsPublic(context)
        prefs.edit().putString("password", "secret").putString("current_schema", "private_layout")
            .putInt("dark_mode", 2).putBoolean("sound_enabled", false)
            .putBoolean(KeyboardInputPreferences.CANDIDATE_EMOJI_KEY, false).commit()
        PersonalDictManager.saveCustomPhrases(context, entries = listOf(DictEntry("私有短语", "dz", 321)))
        val text = PortableBackupIO.build(context, false).bytes.decodeToString()
        val json = JSONObject(text)
        assertFalse(json.has("personal"))
        assertFalse(listOf("secret", "private_layout", "私有短语").any { it in text })
        assertTrue(json.isNull("preferences"))
        assertEquals("system", json.getJSONObject("shared").getString("Theme"))
        assertFalse(json.getJSONObject("shared").getBoolean("CandidateEmoji"))
        assertFalse(json.getJSONObject("shared").getBoolean("KeySound"))
        assertFalse(json.getJSONObject("shared").has("ChinesePunctuation"))
    }

    @Test fun sparseMobileAndDesktopPreferencesOnlyChangeSelectedFields() = runBlocking {
        val prefs = SettingsPreferences.getPrefsPublic(context)
        prefs.edit().putBoolean("mixed_input", true).putString("current_schema", "keep")
            .putInt("dark_mode", 1).putBoolean("paired_symbols", false).commit()
        val mobile = PortableBackup.decode("""{"schema":1,"source":"ios","preferences":null,"phrases":[],
            "shared":{"Prediction":false,"Theme":"light","KeyVibration":false,"current_schema":"wrong"}}""")
        PortableBackupIO.merge(context, mobile.select(true, false, false))
        assertTrue(prefs.getBoolean("mixed_input", false))
        assertFalse(SettingsPreferences.isSmartPredictionEnabled(context))
        assertEquals(1, SettingsPreferences.getDarkMode(context))
        assertFalse(SettingsPreferences.isVibrationEnabled(context))
        val desktop = PortableBackup.decode("""{"schema":1,"preferences":{"Theme":"system","Accent":"blue",
            "FontSize":22,"PairedSymbols":true,"PreeditPosition":"inline","CandidateComments":"hide",
            "CandidateEmoji":false,"LearnedMarkPen":true,"BackupIncludePersonal":true},"phrases":[]}""")
        PortableBackupIO.merge(context, desktop.select(false, true, false))
        assertEquals("soft_blue", SettingsPreferences.getKeyboardTheme(context))
        assertEquals(2, SettingsPreferences.getDarkMode(context))
        assertEquals(22, SettingsPreferences.getCandidateTextSize(context))
        assertEquals(SettingsPreferences.INPUT_TEXT_INPUT_BOX, SettingsPreferences.getInputTextLocation(context))
        assertEquals(CandidateCommentMode.AUTO, SettingsPreferences.candidateCommentMode(context))
        assertFalse(SettingsPreferences.isPairedSymbolsEnabled(context))
        PortableBackupIO.merge(context, desktop)
        assertTrue(prefs.getBoolean(SettingsPreferences.KEY_PAIRED_SYMBOLS, false))
        assertFalse(prefs.getBoolean(KeyboardInputPreferences.CANDIDATE_EMOJI_KEY, true))
        assertEquals("keep", prefs.getString("current_schema", null))
        assertFalse(prefs.contains("backup_include_personal"))
    }

    @Test fun macBackupMergesPhrasesAndAppearanceWithoutReplacingInputPreferences() = runBlocking {
        val prefs = SettingsPreferences.getPrefsPublic(context)
        val flags = mapOf(
            SettingsPreferences.KEY_CHINESE_PREDICTION to false,
            SettingsPreferences.KEY_ASSOCIATION_SINGLE_MODE to true,
            KeyboardInputPreferences.MIXED_INPUT_KEY to false,
            "neighbor_correction" to false,
            SettingsPreferences.KEY_PAIRED_SYMBOLS to false,
            KeyboardInputPreferences.TRADITIONAL_OUTPUT_KEY to true,
        )
        prefs.edit().apply { flags.forEach { (key, value) -> putBoolean(key, value) } }.commit()
        val plan = PortableBackup.decode("""{"schema":1,"source":"macos",
            "preferences":{"activeSchemaId":"rime_ice","PairedSymbols":true},
            "shared":{"Theme":"dark","TraditionalOutput":false},
            "typing":{"Prediction":true,"Continuous":true,"MixedInput":true,"NeighborCorrection":true},
            "phrases":[{"Code":"dz","Text":"我的地址"}]}""")
        assertFalse(plan.hasInput)
        assertTrue(plan.hasPersonal && plan.hasDisplay)
        PortableBackupIO.merge(context, plan)
        flags.forEach { (key, value) -> assertEquals(key, value, prefs.getBoolean(key, !value)) }
        assertEquals(1, SettingsPreferences.getDarkMode(context))
        val phraseFile = PersonalDictManager.getCustomPhraseFile(context)
        assertTrue(PersonalDictManager.parseStableDbEntries(phraseFile.readText()).any { it.word == "我的地址" })
    }
}
