package com.kingzcheung.xime.ui

import android.app.Application
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.unit.dp
import androidx.test.core.app.ApplicationProvider
import com.kingzcheung.xime.keyboard.KeyboardPage
import com.kingzcheung.xime.keyboard.MainType
import com.kingzcheung.xime.ui.keyboard.*
import com.kingzcheung.xime.viewmodel.KeyboardUiState
import com.kingzcheung.xime.viewmodel.KeyboardViewModel
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test

class ToolbarOverlayWorkflowTest {
    @get:Rule val rule = createComposeRule()
    @Test fun transparentPanelsStayBelowToolbarAndSecondTapReturns() {
        val vm = KeyboardViewModel(ApplicationProvider.getApplicationContext<Application>())
        rule.setContent {
            MaterialTheme {
                Box(Modifier.fillMaxSize().background(Color.White)) {
                    KeyboardView(vm, KeyboardUiState(
                        isDarkTheme = true,
                        toolbarButtons = listOf(
                            com.kingzcheung.xime.keyboard.ToolbarButton.SCHEMA.id,
                            com.kingzcheung.xime.keyboard.ToolbarButton.EMOJI.id,
                            com.kingzcheung.xime.keyboard.ToolbarButton.CLIPBOARD.id,
                        ),
                    ),
                        KeyboardCallbacks(onKeyPress = { _, _ -> }, onCandidateSelect = {}),
                        modifier = Modifier.fillMaxWidth().height(330.dp).graphicsLayer {
                            alpha = 0.5f; compositingStrategy = CompositingStrategy.ModulateAlpha
                        })
                }
            }
        }
        // 按钮的说明就是 ToolbarButton 的 label（ToolbarButtonIcon），从那里取，改名时测试跟着走。
        for (tool in listOf(com.kingzcheung.xime.keyboard.ToolbarButton.SCHEMA, com.kingzcheung.xime.keyboard.ToolbarButton.EMOJI, com.kingzcheung.xime.keyboard.ToolbarButton.CLIPBOARD).map { it.label }) {
            rule.onNodeWithContentDescription(tool).performTouchInput { down(center); up() }
            rule.onNodeWithContentDescription(tool).assertIsDisplayed().assertIsSelected()
            val toolbar = rule.onNodeWithTag("toolbar-order-row").fetchSemanticsNode().boundsInRoot
            val overlay = rule.onNodeWithTag("keyboard-overlay").fetchSemanticsNode().boundsInRoot
            assertTrue("半透明 $tool 面板必须位于工具栏下方", overlay.top >= toolbar.bottom)
            rule.onAllNodesWithContentDescription("返回").assertCountEquals(1)
            val back = rule.onNodeWithContentDescription("返回").fetchSemanticsNode().boundsInRoot
            assertEquals("返回必须在工具栏内", toolbar.center.y, back.center.y, 1f)
            rule.onNodeWithContentDescription(tool).performTouchInput { down(center); up() }
            rule.onNodeWithTag("keyboard-overlay").assertDoesNotExist()
            rule.runOnIdle { assertEquals(KeyboardPage.Main(MainType.FULL), vm.page.value) }
            rule.onNodeWithContentDescription(tool).performClick()
            rule.onNodeWithContentDescription("返回").performClick()
            rule.onNodeWithTag("keyboard-overlay").assertDoesNotExist()
        }
    }
}
