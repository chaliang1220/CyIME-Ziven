package com.kingzcheung.xime.settings

import org.junit.Assert.*
import org.junit.Test

class ZimeInputDefaultsTest {
    @Test fun modesHaveOneEntryPerLayoutWithOneEnglish() {
        val ids = listOf("pinyin_simp", "rime_ice", "t9", "t9_pinyin", "melt_eng", "jaroomaji", "japanese", "japanese_kana", "pinyin_14jian")
        assertEquals(listOf("rime_ice", "t9_pinyin", "japanese", "japanese_kana", "pinyin_14jian"), ZimeInputDefaults.canonicalIds(ids, ids.toSet()))
        val modes = InputModes.available(ids.map { SchemaInfo(it, it, "", "", "") })
        assertEquals(1, modes.count { it.schemaId == InputModes.ENGLISH })
        assertFalse(modes.any { it.schemaId in setOf("melt_eng", "pinyin_simp", "jaroomaji", "t9") })
    }
    /** 双拼停顿纠错的索引（每个双拼方案一个）只是依赖：不进输入方式列表，也不当备用方案。 */
    @Test fun doublePinyinPauseIndexIsNotAnInputMode() {
        val pause = DoublePinyinScheme.pauseId("double_pinyin_flypy")
        val custom = DoublePinyinScheme.pauseId(DoublePinyinScheme.CUSTOM_PREFIX + "0".repeat(32))
        val ids = listOf(pause, "double_pinyin_flypy", custom, "rime_ice")
        assertTrue(ZimeInputDefaults.isDependency(pause) && ZimeInputDefaults.isDependency(custom) && ZimeInputDefaults.isDependency("zime_omission"))
        assertFalse(ZimeInputDefaults.isDependency("double_pinyin_flypy"))
        assertEquals(listOf("double_pinyin_flypy", "rime_ice"), ZimeInputDefaults.canonicalIds(ids, ids.toSet()))
        assertFalse(ZimeInputDefaults.visibleSchema(pause, ids.toSet()))
        assertEquals(listOf("double_pinyin_flypy"), SchemaManager.fallbackNativeSchema(setOf(pause, "double_pinyin_flypy")))
        assertEquals("double_pinyin_flypy", com.kingzcheung.xime.rime.RimeConfigHelper.fallbackSchema("rime_ice", listOf(pause, "double_pinyin_flypy"), setOf("rime_ice")))
    }
    @Test fun marketOnlyAndUnknownSchemasKeepTheirIdsAndOrder() {
        val ids = listOf("my_personal", "pinyin_simp", "t9", "jaroomaji", "wanxiang")
        assertEquals(ids, ZimeInputDefaults.canonicalIds(ids, ids.toSet()))
    }
    @Test fun defaultChineseModesShareOneOfflineDictionaryFamily() {
        assertEquals(listOf("rime_ice", "t9_pinyin"), ZimeInputDefaults.recommended)
        assertFalse(ZimeInputDefaults.recommended.any { it in ZimeInputDefaults.dependencies })
    }
    @Test fun freshInstallAlsoShowsFourteenKeysButUpgradesKeepTheirList() {
        assertEquals(listOf("rime_ice", "double_pinyin_flypy", "t9_pinyin", "pinyin_14jian"),
            ZimeInputDefaults.firstDefaults(freshInstall = true))
        assertEquals(ZimeInputDefaults.recommended, ZimeInputDefaults.firstDefaults(freshInstall = false))
        // 关着的 14 键在「已安装的方案」里直接列出，不藏进高级。
        assertTrue("pinyin_14jian" in ZimeInputDefaults.listedWhenOff)
        assertTrue(ZimeInputDefaults.listedWhenOff.containsAll(ZimeInputDefaults.doublePinyin))
        // 形码、笔画、注音关着也直接列出，但不进默认启用。
        assertTrue(ZimeInputDefaults.listedWhenOff.containsAll(listOf("wubi86", "zime_cangjie", "zime_quick", "stroke", "zime_zhuyin")))
        assertTrue(ZimeInputDefaults.firstDefaults(freshInstall = true).none { it in ZimeInputDefaults.shapeAndStroke })
        // 新装：14 键和双拼都开着时，各双拼的 14 键版本跟着出现（组合配置），不单独占一项。
        val available = setOf("rime_ice", "t9_pinyin", "pinyin_14jian", "double_pinyin_flypy", "double_pinyin_flypy_14jian")
        assertEquals(listOf("rime_ice", "double_pinyin_flypy", "t9_pinyin", "pinyin_14jian", "double_pinyin_flypy_14jian"),
            ZimeInputDefaults.withCompanions(listOf("rime_ice", "double_pinyin_flypy", "t9_pinyin", "pinyin_14jian"), available))
    }
    @Test fun builtinDoublePinyinGoesRightAfterFullPinyinWithoutMovingOtherChoices() {
        val dp = ZimeInputDefaults.doublePinyin
        assertEquals(listOf("double_pinyin_flypy", "double_pinyin_shoudao", "double_pinyin_ziranma",
            "double_pinyin_znabc", "double_pinyin_jiajia", "double_pinyin_microsoft"), dp)
        val available = setOf("rime_ice", "t9_pinyin", "japanese") + dp
        assertEquals(listOf("rime_ice") + dp + listOf("t9_pinyin", "japanese"),
            ZimeInputDefaults.withDoublePinyin(listOf("rime_ice", "t9_pinyin", "japanese"), available))
        // 已经开着小鹤的不重复、不挪位置；没有中文26键时排在最后。
        assertEquals(listOf("t9_pinyin", "double_pinyin_flypy") + dp.drop(1),
            ZimeInputDefaults.withDoublePinyin(listOf("t9_pinyin", "double_pinyin_flypy"), available))
        assertEquals(listOf("rime_ice") + dp + "t9_pinyin",
            ZimeInputDefaults.withDoublePinyin(listOf("rime_ice", "double_pinyin_flypy", "t9_pinyin"), available))
    }
    @Test fun freshInstallLeavesDoublePinyinToTheGuideQuestion() {
        // 新装、接着会出「按设备推荐配置」：那一页问用哪种双拼，只打开选中的；向导第 2 步不先列出 6 种。
        assertFalse(ZimeInputDefaults.addsDoublePinyinToBar(freshInstall = true, guideWillAsk = true))
        // 升级的人、老人包（没有那一页）照旧补进方案栏。
        assertTrue(ZimeInputDefaults.addsDoublePinyinToBar(freshInstall = false, guideWillAsk = true))
        assertTrue(ZimeInputDefaults.addsDoublePinyinToBar(freshInstall = true, guideWillAsk = false))
        // 关着的内置双拼在「已安装的方案」里直接列出，跳过引导的人也找得到。
        assertTrue(ZimeInputDefaults.listedWhenOff.containsAll(ZimeInputDefaults.doublePinyin))
    }
    @Test fun doublePinyinWaitsUntilItsSchemasAreGeneratedAndBringsFourteenKeyCompanions() {
        val dp = ZimeInputDefaults.doublePinyin
        assertNull(ZimeInputDefaults.withDoublePinyin(listOf("rime_ice"), setOf("rime_ice", "double_pinyin_flypy")))
        // 每种内置双拼都有 14 键版本（微软双拼的分号并到 L 键）；文件不存在就不补。
        val k14 = dp.map { DoublePinyinScheme.k14Id(it) }
        val available = setOf("rime_ice", "pinyin_14jian") + dp + k14
        assertEquals(listOf("rime_ice") + dp + listOf("pinyin_14jian") + k14,
            ZimeInputDefaults.withDoublePinyin(listOf("rime_ice", "pinyin_14jian"), available))
    }
}
