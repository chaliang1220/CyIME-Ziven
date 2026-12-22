package com.kingzcheung.xime.keyboard

import org.junit.Assert.*
import org.junit.Test

class LetterNeighborsTest {
    private fun keyboard(): Map<Char, LetterKeyRect> = listOf("qwertyuiop", "asdfghjkl", "zxcvbnm").flatMapIndexed { row, text ->
        text.mapIndexed { col, key -> key to LetterKeyRect(col * 40f + row * 8f, row * 60f, 40f, 60f) }
    }.toMap()
    private fun near(keys: Map<Char, LetterKeyRect>, key: Char) = encodeLetterNeighbors(keys).split(';').first { it.startsWith("$key:") }.substring(2)

    @Test fun measuredRowsIncludeHorizontalAndStaggeredNeighbors() {
        val near = near(keyboard(), 's')
        assertTrue(near.contains('a')); assertTrue(near.contains('d')); assertTrue(near.contains('w'))
        assertFalse(near.contains('p'))
    }
    @Test fun customLayoutUsesMovedLettersRatherThanQwertyNames() {
        val keys = keyboard().toMutableMap(); val oldA = keys.getValue('a')
        keys['a'] = keys.getValue('p'); keys['p'] = oldA
        assertTrue(near(keys, 's').contains('p')); assertFalse(near(keys, 's').contains('a'))
    }
    @Test fun scalingAndSplitGapRespectTheActualPanel() {
        val keys = keyboard()
        assertEquals(encodeLetterNeighbors(keys), encodeLetterNeighbors(keys.mapValues { (_, r) ->
            LetterKeyRect(r.x * 2, r.y * 3, r.width * 2, r.height * 3)
        }))
        val split = keys.mapValues { (_, r) -> r.copy(x = r.x + if (r.x >= 200f) 400f else 0f) }
        assertFalse(near(split, 't').contains('y'))
    }
    @Test fun correctionOffSendsNothingExceptMarkedLayoutForUnreadablePairs() {
        val encoded = encodeLetterNeighbors(keyboard())
        assertEquals(encoded, letterNeighborsForEngine(encoded, correction = true, unreadableOnly = false))
        assertEquals("", letterNeighborsForEngine(encoded, correction = false, unreadableOnly = false))
        assertEquals("~;$encoded", letterNeighborsForEngine(encoded, correction = false, unreadableOnly = true))
        assertEquals("", letterNeighborsForEngine("", correction = false, unreadableOnly = true))
    }
    /** 11-03：「邻键纠错」一个开关管全拼和双拼；关了双拼也不再纠拼不成字的两个键。 */
    @Test fun oneNeighborSwitchForFullAndDoublePinyin() {
        val encoded = encodeLetterNeighbors(keyboard())
        assertEquals(encoded, letterNeighborsForEngine(encoded, neighborCorrection = true, doublePinyin = false, doublePinyinCorrection = false))
        assertEquals("", letterNeighborsForEngine(encoded, neighborCorrection = false, doublePinyin = false, doublePinyinCorrection = true))
        assertEquals("~;$encoded", letterNeighborsForEngine(encoded, neighborCorrection = true, doublePinyin = true, doublePinyinCorrection = false))
        assertEquals(encoded, letterNeighborsForEngine(encoded, neighborCorrection = true, doublePinyin = true, doublePinyinCorrection = true))
        assertEquals("", letterNeighborsForEngine(encoded, neighborCorrection = false, doublePinyin = true, doublePinyinCorrection = false))
        assertEquals("", letterNeighborsForEngine(encoded, neighborCorrection = false, doublePinyin = true, doublePinyinCorrection = true))
    }
    @Test fun incompleteMergedOrInvalidGeometryCannotEnableWrongLayoutCorrection() {
        assertEquals("", encodeLetterNeighbors(keyboard() - 'a'))
        assertEquals("", encodeLetterNeighbors(keyboard() + ('a' to LetterKeyRect(0f, 0f, 0f, 60f))))
    }
}

class NineKeyNeighborsTest {
    private fun grid(gapAfterColumn: Int? = null): Map<Char, LetterKeyRect> = ('2'..'9').associateWith { d ->
        val i = d - '1' // 1..8; key 1 (punctuation) sits at index 0
        val c = i % 3; val r = i / 3
        LetterKeyRect(c * 100f + (if (gapAfterColumn != null && c > gapAfterColumn) 300f else 0f), r * 80f, 100f, 80f)
    }

    private fun publishOf(keys: Map<Char, LetterKeyRect>): List<String> {
        val out = mutableListOf<String>()
        val n = NineKeyNeighbors { out += it }
        keys.forEach { (d, r) -> n.place(d, r) }
        return out
    }

    /** A plain 3×3 grid gives the schema's fixed table (t9_pinyin translator/zime_merged_key_neighbors). */
    @Test fun plainGridIsTheFixedTable() {
        val fixed = "2:35;3:26;4:57;5:2468;6:359;7:48;8:579;9:68".split(';').associate { it[0] to it.substringAfter(':').toSet() }
        val sent = publishOf(grid())
        assertEquals(1, sent.size)
        val measured = sent.single().split(';').associate { it[0] to it.substringAfter(':').toSet() }
        assertEquals(fixed, measured)
    }

    @Test fun nothingUntilAllEightKeysAreMeasured() {
        val out = mutableListOf<String>()
        val n = NineKeyNeighbors { out += it }
        grid().entries.take(7).forEach { (d, r) -> n.place(d, r) }
        n.place('1', LetterKeyRect(0f, 0f, 100f, 80f))
        assertTrue(out.isEmpty())
    }

    @Test fun aSplitGapSeparatesColumns() {
        val near = publishOf(grid(gapAfterColumn = 1)).single().split(';').associate { it[0] to it.substringAfter(':') }
        assertTrue(near.toString(), '6' !in near.getValue('5') && '5' !in near.getValue('6'))
        assertTrue(near.toString(), '4' in near.getValue('5'))
    }
}
