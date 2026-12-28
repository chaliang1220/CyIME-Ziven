package com.kingzcheung.xime.ui.settings

import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import com.kingzcheung.xime.ui.i18n.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import com.kingzcheung.xime.viewmodel.ModelItemState
import com.kingzcheung.xime.viewmodel.PendingReplace

/** 模型页上说明认不出版本的同名文件：模型商店的卡片和模型详情页共用。 */
internal fun unknownFileNote(files: List<String>): String =
    "输入法目录里有一份认不出版本的 ${files.joinToString("、")}，点获取可以替换"

/** 点获取时目录里有认不出版本的同名文件：说清楚再替换。模型商店和模型详情页共用。 */
@Composable
internal fun ModelReplaceUnknownDialog(
    pending: PendingReplace,
    onConfirm: () -> Unit,
    onDismiss: () -> Unit,
) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("替换同名文件") },
        text = {
            val files = pending.files.joinToString("、")
            Text("输入法目录里已有一份 $files，认不出是哪一版（可能是自己放进去的，或从别处拷来的）。替换会删掉它，换成下载的「${pending.modelName}」。")
        },
        confirmButton = {
            TextButton(modifier = Modifier.testTag("model-replace-confirm"), onClick = onConfirm) {
                Text("替换", color = MaterialTheme.colorScheme.error)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("取消")
            }
        },
    )
}

/** 删除模型的确认框：模型管理页和模型详情页共用。 */
@Composable
internal fun ModelDeleteDialog(
    item: ModelItemState,
    onConfirm: () -> Unit,
    onDismiss: () -> Unit,
) {
    val context = LocalContext.current
    val note = remember(item.model.id) { modelDeleteNote(context, item.model.id) }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("删除模型") },
        text = {
            Text("删除「${item.model.name}」？删除后不能恢复。" +
                (note?.let { "\n$it" } ?: ""))
        },
        confirmButton = {
            TextButton(modifier = Modifier.testTag("model-delete-confirm"), onClick = onConfirm) {
                Text("删除", color = MaterialTheme.colorScheme.error)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("取消")
            }
        },
    )
}

/**
 * 补全词表跟着语言走：语言开着时，打这门语言发现词表不在就会在后台重新下载。
 * 删之前说清楚，免得以为没删掉；语言没开时不提示。
 */
internal fun modelDeleteNote(context: android.content.Context, modelId: String): String? {
    val letters = com.kingzcheung.xime.settings.LetterLanguage.entries
        .firstOrNull { it.wordsModel == modelId } ?: return null
    if (letters.language !in com.kingzcheung.xime.settings.LanguagePreferences.enabled(context)) return null
    val name = letters.language.displayName
    return "${name}还开着，打${name}时会重新下载。"
}
