package com.kingzcheung.xime.ui.settings

import android.content.Context
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import com.kingzcheung.xime.ui.i18n.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.kingzcheung.xime.settings.SchemaMeta
import com.kingzcheung.xime.settings.InputLanguage
import com.kingzcheung.xime.settings.InputModes

internal fun orderedInstalledModeIds(context: Context, schemas: List<SchemaMeta>): List<String> =
    InputModes.ordered(context, schemas.map { schema ->
        schema.toSchemaInfo()
    }).map { it.schemaId }

/** Keep inactive modes in their saved slots while reordering the visible cards. */
internal fun reorderEnabledModes(context: Context, schemas: List<SchemaMeta>, enabledIds: Set<String>,
    englishEnabled: Boolean, reordered: List<String>): Boolean {
    val installedIds = schemas.map { it.schemaId }.toSet()
    val visibleIds = schemas.filter {
        com.kingzcheung.xime.settings.ZimeInputDefaults.hasIndependentToggle(it.schemaId, installedIds)
    }.mapTo(mutableSetOf()) { it.schemaId }
    val fullOrder = orderedInstalledModeIds(context, schemas)
    val enabledOrder = fullOrder.filter { id ->
        (id == InputModes.ENGLISH && englishEnabled) || (id in enabledIds && id in visibleIds)
    }
    return InputModes.saveReorderedModes(context, fullOrder, enabledOrder, reordered)
}

@Composable
internal fun SchemaToggleItem(
    schema: SchemaMeta,
    enabled: Boolean,
    isCompiled: Boolean,
    isCurrent: Boolean,
    onToggle: () -> Unit,
    onSelect: () -> Unit,
    isBuiltIn: Boolean = false,
    /** 没写语言的导入方案：点「选择语言」。 */
    onChooseLanguage: () -> Unit = {},
    reorderModifier: Modifier = Modifier,
    isDragging: Boolean = false,
    isDropTarget: Boolean = false,
    /** 在同一张卡片里的第几行、共几行（见 SettingsGroupRow）；单独一行时四角都圆。正拖着的那行单独浮起、四角圆。 */
    groupIndex: Int = 0,
    groupSize: Int = 1,
    /** 开着的方案应用得怎么样（已生效、正在应用、没生效及原因）；关着的方案为 null。 */
    status: SchemaApplyStatus? = null,
) {
    val radius = 12.dp
    val top = if (isDragging || groupIndex == 0) radius else 0.dp
    val bottom = if (isDragging || groupIndex >= groupSize - 1) radius else 0.dp
    val groupColor = MaterialTheme.colorScheme.surfaceContainerLow
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .testTag("schema-card:${schema.schemaId}")
            .then(reorderModifier)
            .then(if (isBuiltIn) Modifier else Modifier.clickable { if (enabled && isCompiled) onSelect() }),
        shape = RoundedCornerShape(topStart = top, topEnd = top, bottomStart = bottom, bottomEnd = bottom),
        colors = CardDefaults.cardColors(
            containerColor = if (isDragging)
                MaterialTheme.colorScheme.secondaryContainer
            else if (isDropTarget)
                MaterialTheme.colorScheme.primaryContainer
            else if (isCurrent)
                MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.4f).compositeOver(groupColor)
            else
                groupColor
        ),
        elevation = CardDefaults.cardElevation(defaultElevation = if (isDragging) 6.dp else 0.dp),
    ) {
        if (groupIndex > 0 && !isDragging) SettingsRowDivider()
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(start = 16.dp, end = 4.dp, top = 10.dp, bottom = 10.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        text = schema.toSchemaInfo().resourceLabel,
                        style = MaterialTheme.typography.bodyLarge,
                        fontWeight = FontWeight.Medium,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        color = if (enabled) MaterialTheme.colorScheme.onSurface
                        else MaterialTheme.colorScheme.outline
                    )
                    if (isCurrent && isCompiled) {
                        Spacer(modifier = Modifier.width(6.dp))
                        Icon(
                            imageVector = Icons.Default.CheckCircle,
                            contentDescription = "当前方案",
                            tint = MaterialTheme.colorScheme.primary,
                            modifier = Modifier.size(16.dp)
                        )
                    }
                }
                val profile = schema.toSchemaInfo().profile
                Text("${profile.language.displayName} · ${profile.summary}",
                    style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                // 没写语言的导入方案（GitHub #86）：在这里选一次语言，选过的也能改。
                if (schema.languageAssignable && !isBuiltIn) TextButton(onClick = onChooseLanguage,
                    contentPadding = PaddingValues(0.dp),
                    modifier = Modifier.heightIn(min = 36.dp).testTag("schema-language:${schema.schemaId}")) {
                    Text(if (schema.languageChosen || schema.language != InputLanguage.UNSPECIFIED) "修改语言" else "选择语言",
                        style = MaterialTheme.typography.labelLarge)
                }
                com.kingzcheung.xime.settings.ZimeInputDefaults.description(schema.schemaId)?.let { description ->
                    Text(description, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                if (isBuiltIn) {
                    Text("内置英文模式 · 始终开启", style = MaterialTheme.typography.labelSmall,
                        maxLines = 1, overflow = TextOverflow.Ellipsis, color = MaterialTheme.colorScheme.outline)
                } else Row(
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    if (schema.version.isNotEmpty()) {
                        Text(
                            text = "${schema.version}",
                            style = MaterialTheme.typography.labelSmall,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            color = MaterialTheme.colorScheme.outline
                        )
                    }
                    if (schema.author.isNotEmpty()) {
                        Text(
                            text = schema.author,
                            style = MaterialTheme.typography.labelSmall,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f, fill = false),
                            color = MaterialTheme.colorScheme.outline
                        )
                    }
                    // 以前这里写「已编译」，编译出来但没进方案列表时也这么写（11-15 首道双拼）。现在写实际应用结果，
                    // 短的（已生效、正在应用）放在原位置，行高不变；没生效的原因长，单独一行。
                    if (status != null && !status.isError) Text(
                        text = status.text,
                        style = MaterialTheme.typography.labelSmall,
                        maxLines = 1,
                        color = MaterialTheme.colorScheme.primary,
                        modifier = Modifier.testTag("schema-status:${schema.schemaId}")
                    )
                }
                if (status != null && status.isError) Text(
                    text = status.text,
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.error,
                    modifier = Modifier.testTag("schema-status:${schema.schemaId}")
                )
            }

            Switch(
                checked = enabled,
                enabled = !isBuiltIn,
                onCheckedChange = { if (!isBuiltIn) onToggle() },
                colors = settingsSwitchColors(),
                modifier = Modifier.testTag("schema-toggle:${schema.schemaId}")
            )
        }
    }
}
