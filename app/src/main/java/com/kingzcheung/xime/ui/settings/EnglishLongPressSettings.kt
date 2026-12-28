package com.kingzcheung.xime.ui.settings

import com.kingzcheung.xime.settings.EnglishLongPress
import com.kingzcheung.xime.settings.EnglishLongPressGroup
import com.kingzcheung.xime.settings.GestureDef
import com.kingzcheung.xime.settings.LongPressConfig

/** 26 键英文排法下长按 [letter] 弹出的项（内置表 = 大小写 + 西欧字母，再按勾的分类排）。 */
internal fun englishLongPressPreview(letter: Char, groups: Set<EnglishLongPressGroup>): List<String> {
    val builtIn = listOf(letter.toString(), letter.uppercase()) + EnglishLongPressGroup.WESTERN.itemsFor(letter, letter)
    val config = LongPressConfig("bubble", builtIn.map { GestureDef(label = it, value = it) })
    return EnglishLongPress.apply(config, letter.toString(), groups)?.values.orEmpty().map { it.label }
}
