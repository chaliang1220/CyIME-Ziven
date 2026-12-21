package com.kingzcheung.xime.settings

import org.junit.Assert.assertEquals
import org.junit.Test

class KeyLabelCaseTest {
    @Test fun `letter caps follow shift, other labels stay as written`() {
        assertEquals("Q", keyLabelWithCase("q", isShifted = true))
        assertEquals("q", keyLabelWithCase("Q", isShifted = false))
        // 韩语 Shift：ㄱ → ㄲ、ㅐ → ㅒ，没有双写的字母不变。
        assertEquals("ㄲ", keyLabelWithCase("ㄱ", isShifted = true))
        assertEquals("ㅒ", keyLabelWithCase("ㅐ", isShifted = true))
        assertEquals("ㅁ", keyLabelWithCase("ㅁ", isShifted = true))
        assertEquals("ㄱ", keyLabelWithCase("ㄱ", isShifted = false))
        for (label in listOf("手", "ㄅ", "，", "@language", "q1")) assertEquals(label, keyLabelWithCase(label, isShifted = true))
    }
}
