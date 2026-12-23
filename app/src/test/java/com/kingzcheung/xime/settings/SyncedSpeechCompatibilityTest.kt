package com.kingzcheung.xime.settings

import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

class SyncedSpeechCompatibilityTest {
    @Test fun compatibleHttpAndRealtimeEndpointsDoNotWarn() {
        for (url in listOf(
            "https://api.openai.com/v1",
            "wss://dashscope.aliyuncs.com/api-ws/v1/realtime",
            "openspeech.bytedance.com",
        )) {
            assertNull(url, LanUserDbSync.asrCompatibilityIssue(url, "test-key", requiresLocalOptions = false))
        }
    }

    @Test fun incompleteOrDeviceSpecificSettingsWarnBeforeImport() {
        val url = "https://api.openai.com/v1"
        assertNotNull(LanUserDbSync.asrCompatibilityIssue(url, "", requiresLocalOptions = false))
        assertNotNull(LanUserDbSync.asrCompatibilityIssue("invalid", "test-key", requiresLocalOptions = false))
        assertNotNull(LanUserDbSync.asrCompatibilityIssue(url, "test-key", requiresLocalOptions = true))
    }
}
