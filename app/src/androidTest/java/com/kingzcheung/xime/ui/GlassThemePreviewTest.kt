package com.kingzcheung.xime.ui

import android.content.ContextWrapper
import android.app.Application
import android.content.Context
import android.graphics.Bitmap
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.*
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.test.platform.app.InstrumentationRegistry
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.ViewModelStoreOwner
import androidx.lifecycle.viewmodel.compose.LocalViewModelStoreOwner
import com.kingzcheung.xime.SharedPreferencesTestRule
import com.kingzcheung.xime.settings.FrostedGlassProfiles
import com.kingzcheung.xime.settings.FrostedGlassConfig
import com.kingzcheung.xime.settings.FrostedGlassPreferences
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.ui.settings.ThemePreviewSheet
import com.kingzcheung.xime.viewmodel.ThemeSettingsViewModel
import com.kingzcheung.xime.ui.settings.FrostedThemeControls
import com.kingzcheung.xime.ui.theme.KeyboardThemes
import com.kingzcheung.xime.ui.theme.TransparentGlassTheme
import com.kingzcheung.xime.settings.BackgroundConfig
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import java.io.File

class GlassThemePreviewTest {
    @get:Rule val rule = createComposeRule()
    @get:Rule val preferences = SharedPreferencesTestRule()
    private val context by lazy {
        object : ContextWrapper(InstrumentationRegistry.getInstrumentation().targetContext) {
            override fun getSharedPreferences(name: String, mode: Int) = preferences.getSharedPreferences()
        }
    }

    @Test fun fixedGradientPreviewHasNoGlassControlsAndApplyPreservesMaterial() {
        SettingsPreferences.setDarkMode(context, 1)
        SettingsPreferences.setKeyboardTheme(context, "pure_black")
        FrostedGlassPreferences.saveProfiles(context, FrostedGlassProfiles(
            FrostedGlassConfig.defaults(false).copy(enabled = false, blurRadiusDp = 19f),
            FrostedGlassConfig.defaults(true).copy(enabled = false, blurRadiusDp = 17f)))
        val original = FrostedGlassPreferences.readProfiles(context)
        var showing by mutableStateOf(true)
        var applied = false
        rule.setContent {
            CompositionLocalProvider(LocalContext provides context) {
                MaterialTheme {
                    if (showing) ThemePreviewSheet(TransparentGlassTheme.create(), onApply = {
                        applied = true
                        SettingsPreferences.setKeyboardTheme(context, TransparentGlassTheme.ID)
                        showing = false
                    }, onDismiss = { showing = false })
                }
            }
        }
        rule.onNodeWithTag("theme-preview-glass-switch").assertDoesNotExist()
        rule.onNodeWithText("玻璃效果").assertDoesNotExist()
        rule.onNodeWithContentDescription("模糊强度").assertDoesNotExist()
        rule.onNodeWithContentDescription("背景不透明度").assertDoesNotExist()
        rule.onNodeWithContentDescription("按键不透明度").assertDoesNotExist()
        saveScreen("ios-gradient-preview")
        selectAppearance(false)
        rule.runOnIdle {
            assertEquals("pure_black", SettingsPreferences.getKeyboardTheme(context))
            assertEquals(original, FrostedGlassPreferences.readProfiles(context))
        }
        rule.onNodeWithText("取消").performScrollTo().performClick()
        rule.runOnIdle { assertFalse(applied); showing = true }
        rule.onNodeWithContentDescription("模糊强度").assertDoesNotExist()
        rule.onNodeWithText("应用").performScrollTo().performClick()
        rule.runOnIdle {
            assertTrue(applied)
            assertEquals(original, FrostedGlassPreferences.readProfiles(context))
            assertEquals(TransparentGlassTheme.ID, SettingsPreferences.getKeyboardTheme(context))
            SettingsPreferences.setKeyboardTheme(context, "lavender_purple")
            assertEquals(original, FrostedGlassPreferences.readProfiles(context))
        }
    }

    private fun sliderValue(label: String): Float = rule.onNodeWithContentDescription(label)
        .fetchSemanticsNode().config[SemanticsProperties.ProgressBarRangeInfo].current

    private fun changeSlider(label: String, value: Float): Float {
        rule.onNodeWithContentDescription(label).performScrollTo().performTouchInput {
            swipe(Offset(width * 0.25f, centerY), Offset(width * value, centerY), durationMillis = 250)
        }
        return sliderValue(label)
    }

    private fun selectAppearance(isDark: Boolean) {
        rule.onNodeWithTag(if (isDark) "theme-preview-dark" else "theme-preview-light")
            .performScrollTo().performClick()
        rule.waitForIdle()
    }

    private fun saveScreen(name: String) {
        rule.waitForIdle()
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val image = checkNotNull(instrumentation.uiAutomation.takeScreenshot())
        val directory = File(instrumentation.targetContext.getExternalFilesDir(null), "glass-theme-settings")
        check(directory.isDirectory || directory.mkdirs())
        File(directory, "$name.png").outputStream().use { image.compress(Bitmap.CompressFormat.PNG, 100, it) }
        image.recycle()
    }

    @Test fun catalogueIncludesFixedIosGradientWithOriginalPalette() {
        assertEquals(listOf("rheinmetall", "transparent_glass", "pure_black", "dynamic"),
            KeyboardThemes.themes.take(4).map { it.id })
        val gradient = KeyboardThemes.getThemeById(TransparentGlassTheme.ID)
        assertEquals(TransparentGlassTheme.ID, gradient.id)
        assertEquals("iOS 渐变", gradient.name)
        assertEquals(BackgroundConfig(type = "gradient", angle = 135,
            colors = listOf(0xB0BDD6L, 0xDEC9D4L, 0x9DCCCCL),
            colorsDark = listOf(0x1F2229L, 0x2B2628L, 0x1B2626L)), gradient.keyboardBackground)
        val blackWhite = KeyboardThemes.getThemeById("pure_black")
        assertNotEquals(blackWhite.keyboardBackground, gradient.keyboardBackground)
        assertEquals(blackWhite.keyBgLight, gradient.keyBgLight)
        assertEquals(androidx.compose.ui.graphics.Color(0xFF55555A), gradient.keyBgDark)
        assertEquals(blackWhite.keyTextColorLight, gradient.keyTextColorLight)
        assertEquals(blackWhite.keyTextColorDark, gradient.keyTextColorDark)
    }
}
