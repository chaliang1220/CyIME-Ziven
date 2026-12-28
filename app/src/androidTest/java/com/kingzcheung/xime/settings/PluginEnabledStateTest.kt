package com.kingzcheung.xime.settings

import android.content.Context
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class PluginEnabledStateTest {

    private lateinit var context: Context

    @Before
    fun setup() {
        context = object : android.content.ContextWrapper(InstrumentationRegistry.getInstrumentation().targetContext) {
            override fun getSharedPreferences(name: String, mode: Int) =
                super.getSharedPreferences("PluginEnabledStateTest_$name", mode)
        }
        clearPluginPreferences()
    }

    private fun clearPluginPreferences() {
        context.getSharedPreferences("kime_settings", Context.MODE_PRIVATE)
            .edit()
            .clear()
            .commit()
    }

    @Test
    fun unknownPluginUsesEnabledDefault() {
        val pluginId = "fixture-prediction"
        
        val isEnabled = SettingsPreferences.isPluginEnabled(context, pluginId)
        
        assertTrue(isEnabled)
    }

    @Test
    fun pluginEnabledStateCanBeSetToTrue() {
        val pluginId = "fixture-prediction"
        
        SettingsPreferences.setPluginEnabled(context, pluginId, true)
        
        assertTrue(SettingsPreferences.isPluginEnabled(context, pluginId))
    }

    @Test
    fun pluginEnabledStateCanBeToggled() {
        val pluginId = "fixture-prediction"
        
        SettingsPreferences.setPluginEnabled(context, pluginId, true)
        assertTrue(SettingsPreferences.isPluginEnabled(context, pluginId))
        
        SettingsPreferences.setPluginEnabled(context, pluginId, false)
        assertFalse(SettingsPreferences.isPluginEnabled(context, pluginId))
    }

    @Test
    fun differentPluginsHaveIndependentEnabledStates() {
        val plugin1 = "fixture-prediction"
        val plugin2 = "fixture-meme"
        
        SettingsPreferences.setPluginEnabled(context, plugin1, true)
        SettingsPreferences.setPluginEnabled(context, plugin2, false)
        
        assertTrue(SettingsPreferences.isPluginEnabled(context, plugin1))
        assertFalse(SettingsPreferences.isPluginEnabled(context, plugin2))
        
        SettingsPreferences.setPluginEnabled(context, plugin2, true)
        
        assertTrue(SettingsPreferences.isPluginEnabled(context, plugin1))
        assertTrue(SettingsPreferences.isPluginEnabled(context, plugin2))
    }

    @Test
    fun clearingOverrideRestoresDefault() {
        val pluginId = "fixture-prediction"
        
        SettingsPreferences.setPluginEnabled(context, pluginId, true)
        assertTrue(SettingsPreferences.isPluginEnabled(context, pluginId))
        
        context.getSharedPreferences("kime_settings", Context.MODE_PRIVATE)
            .edit()
            .clear()
            .commit()
        
        assertFalse(SettingsPreferences.getPrefsPublic(context).contains("plugin_enabled_$pluginId"))
        assertTrue(SettingsPreferences.isPluginEnabled(context, pluginId))
    }

    @Test
    fun pluginEnabledStateKeysAreIsolated() {
        val plugin1 = "fixture-prediction"
        val plugin2 = "fixture-kaomoji"
        
        SettingsPreferences.setPluginEnabled(context, plugin1, true)
        
        val prefs = context.getSharedPreferences("kime_settings", Context.MODE_PRIVATE)
        
        assertTrue(prefs.getBoolean("plugin_enabled_fixture-prediction", false))
        assertFalse(prefs.contains("plugin_enabled_$plugin2"))
        assertFalse(prefs.contains("plugin_enabled_unknown"))
    }

    @Test
    fun multiplePluginsEnabledStatesAreTrackedIndependently() {
        val plugins = listOf("fixture-prediction", "fixture-meme", "fixture-kaomoji")
        
        plugins.forEachIndexed { index, pluginId ->
            SettingsPreferences.setPluginEnabled(context, pluginId, index % 2 == 0)
        }
        
        assertTrue(SettingsPreferences.isPluginEnabled(context, "fixture-prediction"))
        assertFalse(SettingsPreferences.isPluginEnabled(context, "fixture-meme"))
        assertTrue(SettingsPreferences.isPluginEnabled(context, "fixture-kaomoji"))
    }
}