package com.kingzcheung.xime.ui

import android.content.ContextWrapper
import android.content.Intent
import androidx.compose.foundation.layout.*
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.test.platform.app.InstrumentationRegistry
import com.kingzcheung.xime.settings.*
import com.kingzcheung.xime.ui.menubar.SchemaListView
import com.kingzcheung.xime.ui.settings.InputProfileSelectors
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import kotlin.math.abs

class SchemaGridLayoutTest {
    @get:Rule val rule = createComposeRule()
    private val schemas = listOf("rime_ice", "t9_pinyin", "double_pinyin_flypy", "japanese")
        .map { SchemaInfo(it, it, "", "", "") }

    @Test fun shortPanelSwitchesWithoutAnApplyStep() = checkChoices(360, 176, 1f)
    @Test fun narrowLargeTextChoicesRemainReachable() = checkChoices(280, 184, 2f)
    @Test fun landscapePanelUsesTheSameChoices() = checkChoices(640, 180, 1.3f)

    private fun checkChoices(width: Int, height: Int, fontScale: Float) {
        val selected = mutableListOf<String>()
        val current = mutableStateOf("rime_ice")
        rule.setContent {
            CompositionLocalProvider(LocalDensity provides Density(1f, fontScale)) {
                MaterialTheme {
                    SchemaListView(schemas, current.value, Color.White, Color.Blue, Color.Black, Color.LightGray,
                        onSelectSchema = { selected += it; current.value = it }, modifier = Modifier.size(width.dp, height.dp).testTag("schema-panel"))
                }
            }
        }
        rule.onAllNodesWithTag("profile-language").assertCountEquals(0)
        rule.onAllNodesWithTag("apply-input-profile").assertCountEquals(0)
        rule.onNodeWithTag("panel-scheme:double_pinyin_flypy").performScrollTo().performClick()
        rule.runOnIdle { assertEquals(listOf("double_pinyin_flypy"), selected) }
        rule.onNodeWithTag("profile-layout-list:list").performScrollToNode(hasTestTag("panel-layout:t9"))
        rule.onNodeWithTag("panel-layout:t9").performClick()
        rule.runOnIdle { assertEquals(listOf("double_pinyin_flypy", "t9_pinyin"), selected) }
        rule.onNodeWithTag("panel-layout:t9").assertIsSelected()
        rule.onNodeWithTag("panel-scheme:t9_pinyin").assertIsDisplayed().assertIsSelected()
        rule.onNodeWithTag("profile-layout-list:list").performScrollToNode(hasTestTag("panel-layout:qwerty"))
        rule.onNodeWithTag("panel-layout:qwerty").performClick()
        rule.runOnIdle { assertEquals(listOf("double_pinyin_flypy", "t9_pinyin", "rime_ice"), selected) }
        rule.onAllNodesWithTag("schema-tile:t9_pinyin").assertCountEquals(0)
    }

    @Test fun roomyPanelCentersActualChoicesWithoutAnApplyButton() {
        val current = mutableStateOf("t9_pinyin")
        rule.setContent { MaterialTheme {
            SchemaListView(schemas, current.value, Color.White, Color.Blue, Color.Black, Color.LightGray,
                { current.value = it }, modifier = Modifier.size(360.dp, 360.dp))
        } }
        rule.onNodeWithTag("panel-layout:t9").assertIsDisplayed().assertIsSelected()
        rule.onNodeWithTag("panel-scheme:t9_pinyin").assertIsDisplayed().assertIsSelected()
        rule.runOnIdle { current.value = "double_pinyin_flypy" }
        rule.onNodeWithTag("panel-scheme:double_pinyin_flypy").assertIsDisplayed().assertIsSelected()
        rule.onAllNodesWithTag("apply-input-profile").assertCountEquals(0)
    }

    @Test fun currentCombinationAndExternalChangesNeverDefaultToFirst() {
        val current = mutableStateOf("t9_pinyin")
        rule.setContent { MaterialTheme {
            SchemaListView(schemas, current.value, Color.White, Color.Blue, Color.Black, Color.LightGray,
                {}, modifier = Modifier.size(360.dp, 240.dp))
        } }
        rule.onNodeWithTag("panel-layout:t9").assertIsSelected()
        rule.onNodeWithTag("panel-scheme:t9_pinyin").assertIsSelected()
        rule.runOnIdle { current.value = "double_pinyin_flypy" }
        rule.onNodeWithTag("panel-scheme:double_pinyin_flypy").assertIsSelected()
        rule.runOnIdle { current.value = "not_available" }
        rule.onAllNodesWithTag("apply-input-profile").assertCountEquals(0)
    }
}
