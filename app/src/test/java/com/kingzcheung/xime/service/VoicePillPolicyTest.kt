package com.kingzcheung.xime.service

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class VoicePillPolicyTest {
    @Test fun `tapping the text field while the voice bar shows brings the keyboard back`() {
        assertTrue(voicePillExpandsOnShowRequest(voiceCollapsed = true, configChange = false))
    }

    @Test fun `keyboard already shown and rotation do not expand`() {
        assertFalse(voicePillExpandsOnShowRequest(voiceCollapsed = false, configChange = false))
        assertFalse(voicePillExpandsOnShowRequest(voiceCollapsed = true, configChange = true))
    }

    @Test fun `hiding the keyboard never arms automatic listening even with continuous voice enabled`() {
        for (end in listOf(VoiceSessionEnd.COLLAPSE_BUTTON, VoiceSessionEnd.BACK_KEY, VoiceSessionEnd.APP_HIDES_KEYBOARD)) {
            assertFalse(end.name, voicePillResumeArmsAfter(end, pillByUser = true, enabled = true))
        }
    }

    @Test fun `the field turning empty after having text means it was sent`() {
        assertTrue(voiceFieldCleared(hadText = true, textNow = ""))
        assertFalse("still has text", voiceFieldCleared(hadText = true, textNow = "好"))
        assertFalse("was empty from the start", voiceFieldCleared(hadText = false, textNow = ""))
        assertFalse("could not read the field", voiceFieldCleared(hadText = true, textNow = null))
    }
}
