package com.kingzcheung.xime.keyboard

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** 键盘下方那排按钮（用户 12-01）：和工具栏、菜单共用一组入口，同一个只在一处。 */
class QuickActionBottomRowTest {
    @Test fun eachEntryLivesInOnePlaceToolbarFirstThenBottomThenMenu() {
        val layout = QuickActionLayout.normalize(listOf("emoji", "phrases"), listOf("phrases", "glass", "settings"),
            listOf("phrases", "glass", "clipboard", "clipboard"))
        assertEquals(listOf("emoji", "phrases"), layout.toolbar)
        assertEquals(listOf("glass", "clipboard"), layout.bottom)
        assertEquals(listOf("settings"), layout.menu)
    }

    @Test fun settingsInTheBottomRowStillCountsAsReachable() {
        val layout = QuickActionLayout.normalize(listOf("emoji"), listOf("glass"), listOf("settings"))
        assertEquals(listOf("glass"), layout.menu)
        assertEquals(listOf("settings"), layout.bottom)
    }

    @Test fun editorHasABottomSectionOnlyWhenTheRowIsOn() {
        val start = QuickActionLayout(listOf("emoji"), listOf("settings"), listOf("phrases"))
        val pool = listOf("emoji", "settings", "phrases", "glass")
        assertEquals(listOf("emoji", "#menu", "settings", "#bottom", "phrases", "#unused", "glass"),
            start.editorOrder(pool, withBottom = true))
        assertEquals(listOf("emoji", "#menu", "settings", "#unused", "phrases", "glass"),
            QuickActionLayout(listOf("emoji"), listOf("settings")).editorOrder(pool))
        // emoji 拖到下方那排最前，glass 拖进菜单
        val edited = listOf("#menu", "settings", "glass", "#bottom", "emoji", "phrases", "#unused")
        val layout = QuickActionLayout.fromEditorOrder(edited)
        assertEquals(emptyList<String>(), layout.toolbar)
        assertEquals(listOf("settings", "glass"), layout.menu)
        assertEquals(listOf("emoji", "phrases"), layout.bottom)
        // 没有底部那一区时照旧（旧的两区列表）
        assertEquals(QuickActionLayout(listOf("emoji"), listOf("settings")),
            QuickActionLayout.fromEditorOrder(listOf("emoji", "#menu", "settings", "#unused", "glass")))
    }

    @Test fun rowThatCannotShowFallsBackIntoTheMenuBeforeArrange() {
        val menu = listOf("settings", "glass", "arrange")
        assertEquals(listOf("settings", "glass", "phrases", "handwriting_lookup", "arrange"),
            QuickActionLayout.menuWithBottom(menu, listOf("blank1", "phrases", "handwriting_lookup", "blank2")))
        assertEquals(menu, QuickActionLayout.menuWithBottom(menu, emptyList()))
        assertEquals(listOf("settings", "phrases"), QuickActionLayout.menuWithBottom(listOf("settings"), listOf("phrases")))
    }

    @Test fun firstTimeSeedSkipsWhatIsAlreadyOnTheToolbar() {
        // 默认工具栏已有输入方式、表情、剪贴板、手写、语音
        assertEquals(listOf("phrases", "symbol"),
            QuickActionLayout.seedBottom(ToolbarButton.DEFAULT_VISIBLE.map { it.id }))
        assertEquals(listOf("phrases", "clipboard", "symbol", "emoji"), QuickActionLayout.seedBottom(listOf("voice")))
    }

    @Test fun turningTheRowOffPutsItsButtonsBackIntoTheMenu() {
        val on = QuickActionLayout(listOf("emoji"), listOf("settings", "arrange"), listOf("symbol", "blank1", "phrases"))
        val off = QuickActionLayout.withoutBottom(on)
        assertEquals(listOf("emoji"), off.toolbar)
        assertEquals(listOf("settings", "symbol", "phrases", "arrange"), off.menu)
        assertTrue(off.bottom.isEmpty())
    }

    /** 在九键里排：别的键盘专用的入口在下方那排里也按原位置放回。 */
    @Test fun hiddenBottomEntriesKeepTheirPlace() {
        val saved = QuickActionLayout(listOf("emoji"), listOf("settings"), listOf("phrases", "glide", "handwriting_lookup"))
        val edited = QuickActionLayout(listOf("emoji"), listOf("settings"), listOf("handwriting_lookup", "phrases"))
        assertEquals(listOf("handwriting_lookup", "glide", "phrases"),
            QuickActionLayout.restoreHidden(edited, saved, setOf("glide")).bottom)
        // 菜单里直接编辑（只管工具栏和菜单）保存时底部原样
        assertEquals(saved.bottom, QuickActionLayout.restoreHidden(
            QuickActionLayout(listOf("emoji", "settings"), emptyList(), saved.bottom), saved, emptySet()).bottom)
    }
}
