package com.kingzcheung.xime.ui.keyboard

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.service.TerminalEditor
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config

@RunWith(AndroidJUnit4::class)
@Config(sdk = [34], application = android.app.Application::class)
class KeyboardPreeditPreferencesTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()

    @Test fun keyboardReadsPinyinDisplaySettingsInsteadOfLockedDefaults() {
        SettingsPreferences.setInputTextLocation(context, SettingsPreferences.INPUT_TEXT_INPUT_BOX)
        SettingsPreferences.setShowPreeditPreview(context, false)
        SettingsPreferences.setPreeditStyle(context, SettingsPreferences.PREEDIT_STYLE_LINE)
        SettingsPreferences.setPreeditAlign(context, SettingsPreferences.PREEDIT_ALIGN_RIGHT)
        SettingsPreferences.setPreeditBubbleOpacity(context, 0.45f)
        SettingsPreferences.setPreeditTones(context, true)

        val prefs = KeyboardInputPreferences.read(context, isDark = false)

        assertEquals(SettingsPreferences.INPUT_TEXT_INPUT_BOX, prefs.inputTextLocation)
        assertFalse(prefs.showPreeditPreview)
        assertEquals(SettingsPreferences.PREEDIT_STYLE_LINE, prefs.preeditStyle)
        assertEquals(SettingsPreferences.PREEDIT_ALIGN_RIGHT, prefs.preeditAlign)
        assertEquals(0.45f, prefs.preeditBubbleOpacity, 0.0001f)
        assertTrue(prefs.preeditTones)
        assertFalse(prefs.showCodeInCandidateBar)
    }

    @Test fun candidateBarPreeditStillFollowsSettings() {
        SettingsPreferences.setInputTextLocation(context, SettingsPreferences.INPUT_TEXT_CANDIDATE_BAR)
        SettingsPreferences.setShowPreeditPreview(context, true)
        SettingsPreferences.setPreeditStyle(context, SettingsPreferences.PREEDIT_STYLE_STRIP)

        val prefs = KeyboardInputPreferences.read(context, isDark = false)

        assertTrue(prefs.showCodeInCandidateBar)
        assertTrue(prefs.preeditOnTopLine)
        assertEquals(SettingsPreferences.INPUT_TEXT_CANDIDATE_BAR, TerminalEditor.inputTextLocation(context))
    }
}
