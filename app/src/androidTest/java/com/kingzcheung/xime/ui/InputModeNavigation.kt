package com.kingzcheung.xime.ui

import android.app.ActivityManager
import android.content.ComponentName
import android.content.Context
import android.content.ContextWrapper
import android.os.ParcelFileDescriptor
import android.view.View
import android.view.ViewGroup
import android.view.inspector.WindowInspector
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.findViewTreeLifecycleOwner
import androidx.test.platform.app.InstrumentationRegistry
import com.kingzcheung.xime.keyboard.OverlayRoute
import com.kingzcheung.xime.rime.RimeEngine
import com.kingzcheung.xime.service.XimeInputMethodService
import com.kingzcheung.xime.settings.InputModes

internal fun findImeService(view: View): XimeInputMethodService? {
    var current: Context? = view.context
    while (current != null) {
        if (current is XimeInputMethodService) return current
        current = (current as? ContextWrapper)?.baseContext?.takeUnless { it === current }
    }
    if (view is ViewGroup) for (i in 0 until view.childCount) findImeService(view.getChildAt(i))?.let { return it }
    return null
}

/** Destroy any leftover IME service so the next test rule never binds to a disposed Compose recomposer. */
@Suppress("DEPRECATION")
internal fun ComposeTestRule.stopImeServiceForFreshCompose(context: Context) {
    val instrumentation = InstrumentationRegistry.getInstrumentation()
    val imeComponent = ComponentName(context, "com.kingzcheung.xime.service.XimeInputMethodService")
    val imeId = imeComponent.flattenToShortString()
    val activityManager = context.getSystemService(ActivityManager::class.java)
    val oldService = if (android.os.Build.VERSION.SDK_INT >= 29) runOnUiThread {
        WindowInspector.getGlobalWindowViews().firstNotNullOfOrNull { it.findViewTreeLifecycleOwner() as? XimeInputMethodService }
    } else null
    ParcelFileDescriptor.AutoCloseInputStream(
        instrumentation.uiAutomation.executeShellCommand("ime disable $imeId")
    ).bufferedReader().use { it.readText() }
    waitUntil(10_000) {
        activityManager.getRunningServices(Int.MAX_VALUE).none { it.service == imeComponent } &&
            (oldService == null || oldService.lifecycle.currentState == Lifecycle.State.DESTROYED)
    }
    instrumentation.waitForIdleSync()
}

/** Follow the two-level navigation instead of relying on every mode being in the globe menu. */
internal fun ComposeTestRule.chooseModeThroughLanguageAndPanel(id: String) {
    mainClock.autoAdvance = true
    waitForIdle()
    val engine = RimeEngine.getInstance()
    val language = InputModes.languageOf(id)
    val globe = onAllNodesWithTag("language-key-control", useUnmergedTree = true).onLast()
    globe.performTouchInput { down(center) }
    waitUntil(5000) { onAllNodesWithContentDescription("选择${language.displayName}").fetchSemanticsNodes().isNotEmpty() }
    val target = onNodeWithContentDescription("选择${language.displayName}").performScrollTo().fetchSemanticsNode()
    val key = globe.fetchSemanticsNode()
    globe.performTouchInput {
        moveTo(target.positionOnScreen + Offset(target.size.width / 2f, target.size.height / 2f) - key.positionOnScreen)
        up()
    }
    waitUntil(10_000) {
        if (id == InputModes.ENGLISH) engine.isAsciiMode()
        else !engine.isAsciiMode() && InputModes.languageOf(engine.getCurrentSchema()) == language
    }
    waitForIdle()
    if (id != InputModes.ENGLISH && engine.getCurrentSchema() != id) {
        val schemaLabel = com.kingzcheung.xime.keyboard.ToolbarButton.SCHEMA.label
        val service = runOnUiThread {
            WindowInspector.getGlobalWindowViews().firstNotNullOfOrNull(::findImeService)
        }
        fun openPanel() {
            if (onAllNodesWithTag("input-profile-panel", useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty()) return
            if (onAllNodesWithContentDescription(schemaLabel).fetchSemanticsNodes().isNotEmpty()) {
                onNodeWithContentDescription(schemaLabel).performClick()
            } else {
                checkNotNull(service) { "XimeInputMethodService not found to open SchemaList" }
                runOnUiThread { service.keyboardViewModel.showOverlay(OverlayRoute.SchemaList) }
            }
            waitUntil(5000) { onAllNodesWithTag("input-profile-panel", useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty() }
        }
        openPanel()
        val profile = com.kingzcheung.xime.settings.InputProfiles.current(id)
        onNodeWithTag("profile-layout-list:list").performScrollToNode(hasTestTag("panel-layout:${profile.layout.id}"))
        onNodeWithTag("panel-layout:${profile.layout.id}").performClick()
        waitForIdle()
        if (engine.getCurrentSchema() != id) {
            openPanel()
            if (onAllNodesWithTag("profile-scheme-list:list", useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty()) {
                onNodeWithTag("profile-scheme-list:list").performScrollToNode(hasTestTag("panel-scheme:$id"))
                onNodeWithTag("panel-scheme:$id").performClick()
            } else {
                onNodeWithTag("panel-scheme:$id").performScrollTo().performClick()
            }
        }
        waitUntil(10_000) { engine.getCurrentSchema() == id && !engine.isAsciiMode() }
        if (onAllNodesWithTag("input-profile-panel", useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty()) {
            if (service != null) runOnUiThread { service.keyboardViewModel.closeOverlay() }
            else onNodeWithTag("toolbar-leading").performClick()
            waitUntil(5000) { onAllNodesWithTag("input-profile-panel", useUnmergedTree = true).fetchSemanticsNodes().isEmpty() }
        }
    }
    waitForIdle()
}
