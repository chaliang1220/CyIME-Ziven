package com.kingzcheung.xime.ui

import androidx.activity.ComponentActivity
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.ui.settings.*
import com.kingzcheung.xime.ui.theme.XimeTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class PluginSettingsNavigationTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()

    @Test fun pluginManagementCanBrowseMarketAndImportFromFile() {
        val route = androidx.compose.runtime.mutableStateOf("plugins")
        rule.setContent {
            XimeTheme {
                NativeSettingsTool(route.value, { route.value = "plugins" }, { route.value = it })
            }
        }
        rule.onNodeWithText("插件管理").assertIsDisplayed()
        rule.onNodeWithContentDescription("从文件安装插件").assertIsDisplayed()
        rule.onNodeWithContentDescription("插件市场").performClick()
        rule.onNodeWithText("插件市场").assertIsDisplayed()
        rule.onNodeWithTag("market-installed").performClick()
        rule.onNodeWithText("插件管理").assertIsDisplayed()
    }

}
