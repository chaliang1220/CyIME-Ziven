package com.kingzcheung.xime.ui.settings

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * 精简后设置搜索索引覆盖校验：
 * 确认 8 个主入口及其核心子项均可被搜索到，无重复条目，且已隐藏的极客/社区功能不再暴露在搜索索引中。
 */
class SettingsSearchCoverageTest {
    private val primaryEntries = listOf(
        "跨端同步与快传",
        "输入与方案",
        "键盘与手感",
        "主题与外观",
        "语音与 AI 润色",
        "词库与短语",
        "输入统计与热力图",
        "关于 ZIME",
    )

    @Test fun allEightPrimaryEntriesAreIndexedAndSearchable() {
        val indexedTitles = SettingsSearchIndex.map { it.title }.toSet()
        for (title in primaryEntries) {
            assertTrue("主入口「$title」不在搜索索引中", title in indexedTitles)
            assertTrue("搜不到主入口「$title」", searchSettings(title).any { it.title == title })
        }
    }

    @Test fun indexHasNoDuplicatesAndEveryPathStartsWithPrimaryGroup() {
        val dup = SettingsSearchIndex.groupBy { it.title }.filterValues { it.size > 1 }.keys
        assertTrue("搜索索引存在重复标题：$dup", dup.isEmpty())
        val groups = primaryEntries.toSet()
        val stray = SettingsSearchIndex.filter { it.path.substringBefore(" › ") !in groups }.map { it.title }
        assertTrue("路径不在 8 个主分组下：$stray", stray.isEmpty())
        for (entry in SettingsSearchIndex) {
            assertTrue("空目标路由：${entry.title}", entry.target.isNotBlank())
            assertTrue("空路径：${entry.title}", entry.path.isNotBlank())
            entry.anchor?.let { assertTrue("空锚点：${entry.title}", it.isNotBlank()) }
        }
    }

    @Test fun hiddenCommunityAndGeekEntriesStayExcluded() {
        val excluded = listOf("插件市场", "主题商城", "游戏直通", "手柄操作", "键面光效", "声调筛选", "候选页笔画按钮")
        val indexedTitles = SettingsSearchIndex.map { it.title }.toSet()
        for (title in excluded) {
            assertFalse("已精简功能「$title」不应出现在搜索索引中", title in indexedTitles)
        }
    }
}
