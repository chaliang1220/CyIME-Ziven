package com.kingzcheung.xime.ui.settings

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.twotone.ContentPaste
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import com.kingzcheung.xime.clipboard.ClipboardHistoryLimits
import com.kingzcheung.xime.clipboard.ClipboardManager
import com.kingzcheung.xime.clipboard.ClipboardRetention
import com.kingzcheung.xime.settings.SettingsPreferences
import kotlinx.coroutines.launch

/** 剪贴板历史总开关 + 固定上限（300 条 / 30 天）。 */
@Composable
internal fun ClipboardHistorySettingsPanel() {
    val context = LocalContext.current
    var enabled by remember { mutableStateOf(SettingsPreferences.isClipboardHistoryEnabled(context)) }
    SettingsSection(title = "剪贴板历史", searchKey = "历史记录", content = {
        SettingsToggleItem(
            icon = Icons.TwoTone.ContentPaste,
            title = "剪贴板历史",
            subtitle = "记下最近复制的文字，关闭后不再记录",
            checked = enabled,
            onCheckedChange = {
                enabled = it
                SettingsPreferences.setClipboardHistoryEnabled(context, it)
            },
            searchKey = "剪贴板历史",
        )
        if (enabled) {
            SettingsRowDivider()
            ClipboardHistoryLimitsSetting()
        }
    })
}

@Composable
internal fun ClipboardHistoryLimitsSetting() {
    val context = LocalContext.current
    val manager = remember(context) { ClipboardManager.getInstance(context) }
    val scope = rememberCoroutineScope()
    var limits by remember { mutableStateOf<ClipboardHistoryLimits?>(null) }
    var pending by remember { mutableStateOf<Pair<ClipboardHistoryLimits, Int>?>(null) }
    LaunchedEffect(manager) { limits = manager.historyLimits() }
    fun save(next: ClipboardHistoryLimits) {
        limits = next
        manager.setHistoryLimits(next)
    }
    fun choose(next: ClipboardHistoryLimits) {
        scope.launch {
            val removed = manager.removedBy(next)
            if (removed > 0) pending = next to removed else save(next)
        }
    }
    val shown = limits ?: ClipboardHistoryLimits(ClipboardRetention.DEFAULT_COUNT, ClipboardRetention.DEFAULT_DAYS)
    val textCount by manager.unpinnedCount.collectAsState()
    Text("现在存着 ${textCount.coerceAtLeast(0)} 条未固定的文字",
        style = MaterialTheme.typography.bodySmall,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 14.dp).testTag("clipboard-usage"))
    SettingsChoiceRow("数量上限", "超出时删最早的，固定和分组的不算", searchKey = "数量上限") {
        SettingsSegmented(ClipboardRetention.COUNT_OPTIONS, shown.maxCount, ::shortCountLabel, "clipboard-max-count",
            enabled = limits != null) { choose(shown.copy(maxCount = it)) }
    }
    SettingsChoiceRow("保留时间", "到期自动删，固定和分组的保留", searchKey = "保留时间") {
        SettingsSegmented(ClipboardRetention.DAY_OPTIONS, shown.keepDays, ClipboardRetention::daysLabel, "clipboard-keep-days",
            enabled = limits != null) { choose(shown.copy(keepDays = it)) }
    }
    pending?.let { (next, removed) ->
        AlertDialog(
            onDismissRequest = { pending = null },
            title = { Text("删掉 $removed 条记录？") },
            text = { Text("按新设置，较早的 $removed 条历史记录会被删掉，固定和分组的保留。") },
            confirmButton = { Button(onClick = { pending = null; save(next) }) { Text("删除") } },
            dismissButton = { OutlinedButton(onClick = { pending = null }) { Text("取消") } },
        )
    }
}

/** 「保存」顶上那句：现在存了几条文字、图片占多大（还没读到就只说文字）。 */
internal fun clipboardUsageLine(textCount: Int, imageBytes: Long?): String {
    val text = "现在存着 ${textCount.coerceAtLeast(0)} 条未固定的文字"
    val mb = imageBytes ?: return text
    val size = if (mb >= 1024L * 1024 * 1024) "%.1f GB".format(mb / (1024.0 * 1024 * 1024))
        else "${(mb + 512 * 1024) / (1024 * 1024)} MB"
    return "$text，图片占 $size"
}

private fun shortCountLabel(count: Int): String =
    if (count == ClipboardRetention.UNLIMITED) "不限" else count.toString()
