package com.kingzcheung.xime

import android.app.Application
import android.content.Intent
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class MainActivityEntryTest {
    @Test fun completedSetupUsesFlutterHome() {
        assertTrue(MainActivity.shouldOpenFlutterSettingsHome(Intent(Intent.ACTION_MAIN), null, null, true))
        assertTrue(MainActivity.shouldOpenFlutterSettingsHome(null, null, null, true))
        assertTrue(MainActivity.shouldOpenFlutterSettingsHome(Intent(Intent.ACTION_MAIN), "main", null, true))
    }

    @Test fun firstRunAndEntryExceptionsStayNative() {
        assertFalse(MainActivity.shouldOpenFlutterSettingsHome(Intent(Intent.ACTION_MAIN), null, null, false))
        assertFalse(MainActivity.shouldOpenFlutterSettingsHome(Intent(Intent.ACTION_MAIN), "theme", null, true))
        assertFalse(MainActivity.shouldOpenFlutterSettingsHome(Intent(Intent.ACTION_MAIN), null, "plugin.ocr", true))
        assertFalse(MainActivity.shouldOpenFlutterSettingsHome(Intent(Intent.ACTION_SEND), null, null, true))
        assertFalse(MainActivity.shouldOpenFlutterSettingsHome(Intent(Intent.ACTION_SEND_MULTIPLE), null, null, true))
        assertFalse(
            MainActivity.shouldOpenFlutterSettingsHome(
                Intent("android.view.inputmethod.action.STYLUS_HANDWRITING_SETTINGS"),
                null,
                null,
                true,
            ),
        )
    }
}
