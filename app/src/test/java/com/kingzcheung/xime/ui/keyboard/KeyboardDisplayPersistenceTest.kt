package com.kingzcheung.xime.ui.keyboard

import android.app.Application
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.kingzcheung.xime.keyboard.QuickActionLayout
import com.kingzcheung.xime.keyboard.ToolbarButton
import com.kingzcheung.xime.settings.SettingsPreferences
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config

@RunWith(AndroidJUnit4::class)
@Config(sdk = [34], application = Application::class)
class KeyboardDisplayPersistenceTest {
    private val context = ApplicationProvider.getApplicationContext<Application>()

    @Test fun keyLabelCaseSurvivesReload() {
        for (choice in KeyLabelCaseChoice.entries) {
            choice.applyTo(KeyboardInputPreferences.read(context)).save(context)
            assertEquals(choice, KeyLabelCaseChoice.of(KeyboardInputPreferences.read(context)))
        }
    }

    @Test fun customOrderAndEmptyToolbarSurviveReload() {
        val menu = listOf(ToolbarButton.VOICE.id, ToolbarButton.SETTINGS.id, ToolbarButton.ARRANGE.id)
        val bar = listOf(ToolbarButton.EMOJI.id, ToolbarButton.CLIPBOARD.id)
        for (toolbar in listOf(bar, emptyList())) {
            SettingsPreferences.setQuickActions(context, QuickActionLayout(toolbar, menu))
            assertEquals(toolbar, SettingsPreferences.getToolbarButtons(context))
            assertEquals(menu, SettingsPreferences.getMenuButtons(context))
        }
    }
}
