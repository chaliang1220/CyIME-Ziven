package com.kingzcheung.xime.ui.settings

import androidx.compose.ui.text.TextRange
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SettingsSearchTest {
    private fun titles(q: String) = searchSettings(q).map { it.title }

    @Test fun primaryFeaturesAreSearchableByEverydayWords() {
        assertTrue("跨端同步与快传" in titles("局域网"))
        assertTrue("跨端同步与快传" in titles("LocalSend"))
        assertTrue("WebDAV 云端同步" in titles("坚果云"))
        assertTrue("剪贴板历史" in titles("剪贴板"))
        assertTrue("语音与 AI 润色" in titles("语音"))
        assertTrue("语音与 AI 润色" in titles("润色"))
        assertTrue("输入统计与热力图" in titles("热力图"))
        assertTrue("细胞词库" in titles("词库"))
        assertTrue("备份与恢复" in titles("备份"))
    }

    @Test fun keyboardFeelSettingsAreSearchable() {
        assertTrue("键盘高度" in titles("高度"))
        assertTrue("数字行" in titles("数字行"))
        assertTrue("候选字号" in titles("字号"))
        assertTrue("按键震动" in titles("震动"))
        assertTrue("按键音效" in titles("声音"))
        assertTrue("按键弹窗气泡" in titles("气泡"))
        assertTrue("空格左右滑移光标" in titles("光标"))
        assertTrue("退格左滑删除" in titles("退格"))
        assertTrue("上滑输数字符号" in titles("角标"))
        assertTrue("滑行输入" in titles("swype"))
    }

    @Test fun inputAndSchemaSettingsRouteCorrectly() {
        assertEquals(SettingsRoutes.ChineseInput, searchSettings("模糊音").first { it.title == "中文输入" }.target)
        assertEquals(SettingsRoutes.DoublePinyin, searchSettings("小鹤").first { it.title == "双拼" }.target)
        assertEquals(SettingsRoutes.Schema, searchSettings("雾凇拼音").first { it.title == "已安装的方案" }.target)
        assertTrue("智能联想" in titles("联想"))
        assertTrue("智能纠错" in titles("纠错"))
    }

    @Test fun titleMatchesComeFirst() {
        assertEquals("键盘高度", titles("键盘高度").first())
        assertEquals("深色模式", titles("深色模式").first())
    }

    @Test fun allTermsMustMatchAndBlankFindsNothing() {
        assertTrue("语音与 AI 润色" in titles("语音 润色"))
        assertTrue(titles("语音 润色").none { it == "键盘高度" })
        assertTrue(titles("   ").isEmpty())
        assertTrue(titles("不存在的设置词").isEmpty())
    }

    @Test fun synonymsAndTraditionalCharactersWork() {
        // 同义词：振动/震动、剪切板/剪贴板、夜间/深色、皮肤/主题
        assertTrue("按键震动" in titles("振动"))
        assertTrue("剪贴板历史" in titles("剪切板"))
        assertTrue("深色模式" in titles("夜间"))
        assertTrue("主题与外观" in titles("皮肤"))
        // 繁体转简体
        assertEquals(titles("深色模式"), titles("深色模式"))
        assertTrue("键盘高度" in titles("鍵盤高度"))
        assertTrue("剪贴板历史" in titles("剪貼板"))
        assertTrue("词库与短语" in titles("詞庫"))
    }

    @Test fun japaneseEntriesHideWhenJapaneseIsOff() {
        val raw = searchSettings("日语")
        assertTrue(raw.any { it.title == "日语输入" })
        assertTrue(withJapaneseState(raw, japaneseOn = true).any { it.title == "日语输入" })
        assertFalse(withJapaneseState(raw, japaneseOn = false).any { it.title == "日语输入" })
    }

    @Test fun focusPrefersAnchorAndFallsBackToSection() {
        val entry = SettingsSearchEntry(
            title = "按键震动",
            path = "键盘与手感",
            target = SettingsRoutes.LayoutDisplay,
            anchor = "按键震动",
            section = "触感反馈",
        )
        // 只有组在页面上时，组亮。
        SettingsSearchFocus.open(entry)
        val first = SettingsSearchFocus.request!!
        SettingsSearchFocus.register("触感反馈")
        assertTrue(SettingsSearchFocus.claim("触感反馈", first))
        assertNull(SettingsSearchFocus.request)
        // 行和组都在时，组让给行，行亮一次后请求清空。
        SettingsSearchFocus.open(entry)
        val second = SettingsSearchFocus.request!!
        SettingsSearchFocus.register("按键震动")
        assertFalse(SettingsSearchFocus.claim("触感反馈", second))
        assertTrue(SettingsSearchFocus.claim("按键震动", second))
        assertFalse(SettingsSearchFocus.claim("按键震动", second))
        SettingsSearchFocus.unregister("触感反馈")
        SettingsSearchFocus.unregister("按键震动")
        // 整页条目不带定位。
        SettingsSearchFocus.open(SettingsSearchIndex.first { it.title == "主题与外观" })
        assertNull(SettingsSearchFocus.request)
    }

    @Test fun composingPinyinIsNotSearched() {
        assertEquals("", committedSearchText("wu'hen", TextRange(0, 6)))
        assertEquals("无", committedSearchText("无hen", TextRange(1, 4)))
        assertEquals("无痕", committedSearchText("无痕", null))
        assertEquals("无痕", committedSearchText("无痕", TextRange(2, 2)))
        assertEquals("无", committedSearchText("无h", TextRange(1, 9)))
        assertEquals("", searchTextFor("wu'hen", TextRange(0, 6)))
        assertEquals("字号", searchTextFor("字号", null))
        assertTrue(searchSettings("字号").isNotEmpty())
        assertEquals("字号", searchTextFor("字号", TextRange(1, 2)))
    }

    @Test fun englishScreenFindsSettingsByEnglishNames() {
        val english = com.kingzcheung.xime.ui.i18n.UiTranslations.parse(
            java.io.File("src/main/assets/i18n/en.tsv").readText(),
        )
        assertTrue(searchSettings("theme", english = english).any { it.title == "主题与外观" })
        assertTrue(searchSettings("主题", english = english).any { it.title == "主题与外观" })
        assertFalse(searchSettings("appearance").any { it.title == "主题与外观" })
    }
}
