package com.kingzcheung.xime.settings

import org.junit.Assert.assertEquals
import org.junit.Test

/** 双拼方案 + 自建合并键布局 → 自动提供双拼在该布局上的版本；缺一项或未安装时不出现。 */
class SchemaCompanionTest {
    private val layout = "custom_pinyin_" + "2".repeat(32)
    private val flypyOnLayout = DoublePinyinScheme.layoutVariantId("double_pinyin_flypy", layout)
    private val installed = setOf("rime_ice", "double_pinyin_flypy", layout, flypyOnLayout)

    @Test fun shuangpinAndMergedLayoutImplyShuangpinOnIt() {
        assertEquals(listOf("rime_ice", "double_pinyin_flypy", layout, flypyOnLayout),
            ZimeInputDefaults.withCompanions(listOf("rime_ice", "double_pinyin_flypy", layout), installed))
    }

    @Test fun companionFollowsItsRequirementsOnly() {
        // 布局关掉后，组合配置随之移除，即使旧列表里还有它。
        assertEquals(listOf("double_pinyin_flypy"),
            ZimeInputDefaults.withCompanions(listOf("double_pinyin_flypy", flypyOnLayout), installed))
        // 未安装组合文件时不凭空添加。
        assertEquals(listOf("double_pinyin_flypy", layout),
            ZimeInputDefaults.withCompanions(listOf("double_pinyin_flypy", layout), installed - flypyOnLayout))
    }

    @Test fun profileMapsTheCompanionToDoublePinyin() {
        val profile = InputProfiles.describe(flypyOnLayout)
        assertEquals(InputScheme.DOUBLE_PINYIN, profile.scheme)
        assertEquals(InputLanguage.CHINESE, profile.language)
        // 自带合并键布局的内置双拼（乱序十七）也按自己的布局描述。
        assertEquals(InputLayout("qwerty_lxsq17", "乱序17键", LayoutKind.MERGED),
            InputProfiles.describe(DoublePinyinScheme.LXSQ17_ID).layout)
        // 已移除的 14 键组合不再是组合配置。
        assertEquals(null, ZimeInputDefaults.companionNeeds("double_pinyin_flypy_14jian"))
        assertEquals(null, DoublePinyinSchemes.layoutOf("double_pinyin_flypy_14jian"))
    }

    /** 自然码、自定义双拼的布局版本和小鹤双拼一样：双拼方案和那个布局都启用时自动提供，排在各自的双拼方案后面。 */
    @Test fun everyShuangpinSchemeGetsItsVersionOnEachMergedCustomLayout() {
        val ziranma = DoublePinyinScheme.ZIRANMA_ID
        val custom = DoublePinyinScheme.CUSTOM_PREFIX + "0".repeat(32)
        val onLayout = DoublePinyinScheme.layoutVariantId(ziranma, layout)
        val customOnLayout = DoublePinyinScheme.layoutVariantId(custom, layout)
        val all = installed + listOf(ziranma, custom, layout, onLayout, customOnLayout)
        assertEquals(listOf(ziranma, "double_pinyin_flypy", layout, custom, onLayout, flypyOnLayout, customOnLayout),
            ZimeInputDefaults.withCompanions(listOf(ziranma, "double_pinyin_flypy", layout, custom), all))
        // 布局或双拼方案不启用时，它的布局版本跟着去掉。
        assertEquals(listOf("double_pinyin_flypy", layout, flypyOnLayout),
            ZimeInputDefaults.withCompanions(listOf("double_pinyin_flypy", layout, onLayout), all))
        assertEquals(listOf(ziranma, custom),
            ZimeInputDefaults.withCompanions(listOf(ziranma, custom, customOnLayout), all))
        assertEquals(listOf(ziranma, layout), ZimeInputDefaults.companionNeeds(onLayout))
        assertEquals(listOf(custom, layout), ZimeInputDefaults.companionNeeds(customOnLayout))
        // 布局版本不是自定义双拼方案本身（不在双拼方案页单独列出、不能单独编辑删除）。
        assertEquals(false, DoublePinyinSchemes.isCustom(customOnLayout))
        assertEquals(true, DoublePinyinSchemes.isCustom(custom))
        assertEquals(custom, DoublePinyinSchemes.baseId(customOnLayout))
        assertEquals(layout, DoublePinyinSchemes.layoutOf(customOnLayout))
        assertEquals(InputScheme.DOUBLE_PINYIN, InputProfiles.describe(onLayout).scheme)
        assertEquals(InputLanguage.CHINESE, InputProfiles.describe(customOnLayout).language)
        // 不是双拼方案的组合不算。
        assertEquals(null, ZimeInputDefaults.companionNeeds("someone_$layout"))
        assertEquals(null, DoublePinyinSchemes.layoutOf("someone_$layout"))
    }
}
