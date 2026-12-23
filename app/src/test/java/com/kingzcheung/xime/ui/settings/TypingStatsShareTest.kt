package com.kingzcheung.xime.ui.settings

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class TypingStatsShareTest {
    @Test
    fun cardStaysPortraitForShareSheetAndFitsAllRows() {
        for (rows in 0..10) {
            val (width, height) = TypingStatsShare.cardSize(rows)
            assertEquals(9.0 / 13.0, width.toDouble() / height, 0.002)
            assertTrue(height >= 1521)
            assertTrue(height >= 128 + 200 + 110 + 168 * rows.coerceAtLeast(1))
        }
    }
}
