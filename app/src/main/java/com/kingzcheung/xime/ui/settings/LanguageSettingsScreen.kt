package com.kingzcheung.xime.ui.settings

import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import com.kingzcheung.xime.settings.*

internal const val MORE_LANGUAGES_ROW = "more-languages"

/** 收进「更多语言」的：没开启的字母类语言（西、德、法、意、俄、韩语）。开着的、中文、日语照常列出。 */
internal fun foldedLanguages(rows: List<String>, enabled: Set<InputLanguage>): List<String> =
    rows.filter { id -> enabled.none { it.id == id } && InputLanguage.fromId(id)?.let { LetterLanguage.of(it) } != null }

/** 实际列出的行：收起时只到「更多语言」那一行，展开时它下面接着列这些语言。 */
internal fun languageListRows(rows: List<String>, enabled: Set<InputLanguage>, moreOpen: Boolean): List<String> {
    val folded = foldedLanguages(rows, enabled)
    if (folded.isEmpty()) return rows
    return rows.filterNot { it in folded } + MORE_LANGUAGES_ROW + (if (moreOpen) folded else emptyList())
}

/** 只列已启用的语言：默认中文 + 英文；日韩等默认不曝光，已启用的保留。 */
internal fun languageRows(enabledOrder: List<String>, enabled: Set<InputLanguage>): List<String> =
    enabledOrder.distinct().filter { id ->
        id != InputLanguage.UNSPECIFIED.id && enabled.any { it.id == id }
    }
