package com.kingzcheung.xime

import android.app.Application
import android.content.Intent
import org.junit.Assert.assertEquals
import com.kingzcheung.xime.ui.settings.isNativeTool
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class MainActivityEntryTest {
    @Test fun shortcutsResolveWithoutOpeningTheOldHome() {
        fun route(id: String?) = MainActivity.destination(Intent(Intent.ACTION_MAIN).putExtra("open_fragment", id))
        assertEquals("main", route(null))
        assertEquals("theme", route("theme"))
        assertEquals("dictionary", route("manage_dict"))
        assertEquals("model_local", route("model_management"))
        assertEquals("clipboard_sync", route("clipboard_sync"))
        assertTrue(listOf("main", "theme", "dictionary", "clipboard_sync").none(::isNativeTool))
    }

    @Test fun stylusAndKeyboardToolsRemainNative() {
        val stylus = Intent("android.view.inputmethod.action.STYLUS_HANDWRITING_SETTINGS")
        assertEquals("handwriting_settings", MainActivity.destination(stylus))
        assertTrue(isNativeTool(MainActivity.destination(stylus)))
        assertTrue(isNativeTool("keyboard_resize"))
        assertTrue(isNativeTool("toolbar_arrange"))
        assertTrue(isNativeTool("plugins"))
        assertTrue(isNativeTool("setup_guide"))
    }
}
