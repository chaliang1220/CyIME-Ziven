package com.kingzcheung.xime.ui.keyboard

import com.kingzcheung.xime.settings.EngineProfile
import com.kingzcheung.xime.settings.InputLanguage
import com.kingzcheung.xime.settings.InputLayout
import com.kingzcheung.xime.settings.InputProfile
import com.kingzcheung.xime.settings.InputScheme
import com.kingzcheung.xime.settings.LayoutKind
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** 拖选改局部给 26 键和每键送一个小写字母的合并键布局的全拼、双拼；其它方案照旧用长按首选里的拆词重选，两种入口不同时出现。 */
class SentenceDragEditEntryTest {
    private fun profile(scheme: InputScheme, layout: InputLayout) =
        InputProfile(InputLanguage.CHINESE, scheme, layout, EngineProfile.Rime("test"))

    @Test fun qwertyAndCustomMergedPinyinUseDragEdit() {
        assertTrue(usesSentenceDragEdit(profile(InputScheme.DOUBLE_PINYIN, InputLayout.QWERTY)))
        assertTrue("全拼 26 键", usesSentenceDragEdit(profile(InputScheme.PINYIN, InputLayout.QWERTY)))
        assertFalse("双拼九键", usesSentenceDragEdit(profile(InputScheme.DOUBLE_PINYIN, InputLayout.T9)))
        // 没读到的合并键布局（不知道每个键送什么）不开；读到的自建十八键见 [CustomMergedSentenceEditTest]。
        assertFalse("没读到的合并键布局", usesSentenceDragEdit(profile(InputScheme.PINYIN,
            InputLayout("custom_17", "自建", LayoutKind.MERGED))))
        assertFalse("五笔", usesSentenceDragEdit(profile(InputScheme.WUBI, InputLayout.QWERTY)))
        assertFalse("全拼九键", usesSentenceDragEdit(profile(InputScheme.PINYIN, InputLayout.T9)))
    }

    /** 改局部时按下的单字母键原样接到编码后面，26 键和每键送小写字母的合并键布局一致。 */
    @Test fun encodingKeysKeepTheirLowercaseLetter() {
        assertEquals("l", sentenceEditKey("l"))
        assertEquals("a", sentenceEditKey("a"))
        assertEquals("a", sentenceEditKey("A"))
        assertEquals("'", sentenceEditKey("'"))
        assertEquals(";", sentenceEditKey(";"))
        assertNull("合并键名不是直接编码键", sentenceEditKey("qw"))
        assertNull(sentenceEditKey("delete"))
        assertNull(sentenceEditKey("1"))
    }

    /** 开着也只给 5 个字以上的首选（11-26 他把门槛从超过 6 个字放到 5 个字），更短的长按照旧出调词频、分词的卡片。 */
    @Test fun dragEditOnlyWhenOnAndForLongSentences() {
        assertFalse(sentenceDragApplies(null, enabled = true))
        assertFalse(sentenceDragApplies("甲".repeat(2), enabled = true))
        assertFalse(sentenceDragApplies("甲".repeat(4), enabled = true))
        assertTrue(sentenceDragApplies("甲".repeat(5), enabled = true))
        assertTrue(sentenceDragApplies("甲".repeat(7), enabled = true))
        assertFalse(sentenceDragApplies("甲".repeat(12), enabled = false))
        assertEquals(5, SENTENCE_DRAG_MIN_CHARS)
    }
}
