package com.kingzcheung.xime.ui.settings

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchColors
import androidx.compose.material3.SwitchDefaults
import com.kingzcheung.xime.ui.i18n.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.takeOrElse
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.kingzcheung.xime.ui.theme.visualMaterial
import com.kingzcheung.xime.ui.theme.VisualStyles

@Composable
fun SettingsSection(
    title: String,
    /** 设置搜索跳转用的定位名；标题随界面语言翻译时传中文原名，搜索仍能找到这里。 */
    searchKey: String = title,
    content: @Composable ColumnScope.() -> Unit
) {
    Column {
        SettingsGroupTitle(title)
        Surface(
            modifier = Modifier
                .fillMaxWidth()
                .border(
                    width = 0.85.dp,
                    color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.65f),
                    shape = RoundedCornerShape(10.dp)
                ),
            shape = RoundedCornerShape(10.dp),
            color = MaterialTheme.colorScheme.surfaceContainerLow,
            shadowElevation = 0.dp
        ) {
            Column(Modifier.settingsSearchAnchor(searchKey)
                .visualMaterial(VisualStyles.current, 10.dp, level = com.kingzcheung.xime.ui.theme.MaterialLevel.RAISED), content = content)
        }
    }
}

/**
 * 列表页（词库、布局管理、已安装的方案）的一行：和 [SettingsSection] 同一种底色和圆角。每行单独放进 LazyColumn，
 * 组里第一行圆上边、最后一行圆下边，中间用和首页一样的细分隔线，几行连起来就是一张卡片，长列表也不用一次排完。
 */
@Composable
internal fun SettingsGroupRow(index: Int, count: Int, modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    val radius = 10.dp
    val top = if (index == 0) radius else 0.dp
    val bottom = if (index >= count - 1) radius else 0.dp
    Column(modifier.fillMaxWidth()
        .clip(RoundedCornerShape(topStart = top, topEnd = top, bottomStart = bottom, bottomEnd = bottom))
        .background(MaterialTheme.colorScheme.surfaceContainerLow)) {
        if (index > 0) SettingsRowDivider()
        content()
    }
}

/** 卡片里两行之间的分隔线，与 Material 3 列表文字起点对齐。 */
@Composable
internal fun SettingsRowDivider(modifier: Modifier = Modifier) {
    HorizontalDivider(modifier.padding(horizontal = 16.dp), thickness = 0.5.dp,
        color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f))
}

/**
 * 卡片上方的组名：Material 3 风格主题色小标题，清晰区分分组又不喧宾夺主。
 */
@Composable
internal fun SettingsGroupTitle(title: String, modifier: Modifier = Modifier) {
    Row(
        modifier.padding(start = 4.dp, top = 6.dp, bottom = 7.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(7.dp),
    ) {
        Box(
            modifier = Modifier
                .width(3.dp)
                .height(13.dp)
                .background(MaterialTheme.colorScheme.primary)
        )
        Text(
            title,
            style = MaterialTheme.typography.labelLarge.copy(fontFamily = androidx.compose.ui.text.font.FontFamily.Monospace),
            fontSize = 12.5.sp,
            fontWeight = FontWeight.Bold,
            color = MaterialTheme.colorScheme.onSurface,
            modifier = Modifier.semantics { heading() }
        )
    }
}

/** 卡片下面的一句说明：小字、次要色。提醒色只留给真正的警告。[jumps] 里列出的「」指路点一下跳到那一项（见 [settingsJumpText]）。 */
@Composable
internal fun SettingsNote(text: String, modifier: Modifier = Modifier, jumps: List<String> = emptyList()) {
    Text(settingsJumpText(text, jumps, MaterialTheme.colorScheme.primary), style = MaterialTheme.typography.bodySmall,
        color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = modifier.padding(horizontal = 4.dp, vertical = 4.dp))
}

/** 卡片里的一行：标题、灰色第二行，右边放这一行的开关或按钮。和 [SettingsItem] 同样的字号字重，只是不带图标。 */
@Composable
internal fun SettingsListRow(title: String, detail: String, modifier: Modifier = Modifier,
                             /** 灰字要提醒时换的颜色（如词库超出正常的代价）；不填是平常的灰字。 */
                             detailColor: Color = Color.Unspecified,
                             trailing: @Composable () -> Unit = {}) {
    Row(modifier.fillMaxWidth().heightIn(min = 56.dp).padding(start = 16.dp, end = 4.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f).padding(vertical = 10.dp)) {
            Text(title, style = MaterialTheme.typography.bodyLarge, fontWeight = FontWeight.Medium)
            if (detail.isNotEmpty()) Text(detail, style = MaterialTheme.typography.bodySmall,
                color = detailColor.takeOrElse { MaterialTheme.colorScheme.onSurfaceVariant })
        }
        trailing()
    }
}

@Composable
fun SettingsItem(
    icon: ImageVector,
    title: String,
    subtitle: String,
    onClick: () -> Unit,
    showArrow: Boolean = false,
    /** 右侧状态小字，如「已设置」「未连接」或当前主题名；[statusTone] 决定颜色。 */
    status: String? = null,
    statusTone: SettingsStatusTone = SettingsStatusTone.NEUTRAL,
    /** 搜索定位和测试标签用的名字，见 [SettingsSection]。 */
    searchKey: String = title,
) {
    Row(
        modifier = Modifier
            .settingsSearchAnchor(searchKey)
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(16.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        // Material 3 Tonal 图标胶囊背景
        Box(
            modifier = Modifier
                .size(40.dp)
                .clip(RoundedCornerShape(12.dp))
                .background(MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.6f)),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.primary,
                modifier = Modifier.size(21.dp)
            )
        }
        Spacer(modifier = Modifier.width(14.dp))
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = title,
                style = MaterialTheme.typography.bodyLarge,
                fontWeight = FontWeight.Medium,
                color = MaterialTheme.colorScheme.onSurface
            )
            if (subtitle.isNotEmpty()) Text(
                text = subtitle,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        if (status != null) {
            Spacer(Modifier.width(10.dp))
            val toneColor = statusTone.color()
            val pillBg = when (statusTone) {
                SettingsStatusTone.OK -> toneColor.copy(alpha = 0.14f)
                SettingsStatusTone.WARNING -> MaterialTheme.colorScheme.error.copy(alpha = 0.14f)
                SettingsStatusTone.NEUTRAL -> MaterialTheme.colorScheme.surfaceContainerHigh
            }
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(999.dp))
                    .background(pillBg)
                    .padding(horizontal = 10.dp, vertical = 4.dp)
            ) {
                Text(
                    status,
                    style = MaterialTheme.typography.labelMedium,
                    color = toneColor,
                    maxLines = 1,
                    modifier = Modifier.testTag("settings-status:$searchKey")
                )
            }
        }
        if (showArrow) {
            Spacer(Modifier.width(4.dp))
            Icon(
                imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.7f),
                modifier = Modifier.size(20.dp)
            )
        }
    }
}

enum class SettingsStatusTone { OK, WARNING, NEUTRAL }

/** 绿色和提醒色按页面底色深浅取不同明度，浅色、深色与半透明玻璃底上都看得清。 */
@Composable
private fun SettingsStatusTone.color(): Color {
    val dark = MaterialTheme.colorScheme.surface.luminance() < .5f
    return when (this) {
        SettingsStatusTone.OK -> if (dark) Color(0xFF81C995) else Color(0xFF1E8E3E)
        SettingsStatusTone.WARNING -> MaterialTheme.colorScheme.error
        SettingsStatusTone.NEUTRAL -> MaterialTheme.colorScheme.onSurfaceVariant
    }
}

@Composable
fun SettingsToggleItem(
    icon: ImageVector,
    title: String,
    subtitle: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
    onClick: (() -> Unit)? = null,
    showArrow: Boolean = false,
    /** 被别的设置锁住时的原因（如「已被『按键角标的符号和数字：长按输入』锁定」）：开关置灰不可点，并在说明下显示这句。 */
    lockMessage: String? = null,
    /** 搜索定位用的名字，见 [SettingsSection]。 */
    searchKey: String = title,
    /** 说明里可点的「」指路，见 [settingsJumpText]。 */
    subtitleJumps: List<String> = emptyList(),
    /** 耗性能的开关：说明下面多一行实测代价（没测过不显示），见 [PerformanceCostNote]。 */
    costItem: com.kingzcheung.xime.settings.PerformanceCosts.Item? = null,
    /** [costItem] 下面再加的代价行（如同一组模糊音在九键上的代价）。 */
    extraCost: (@Composable () -> Unit)? = null,
    /** 暂时拨不了（如正在加载模型）：和 [lockMessage] 一样置灰不可点，但不加红字说明。 */
    enabled: Boolean = true,
) {
    val locked = lockMessage != null || !enabled
    Row(
        modifier = Modifier
            .settingsSearchAnchor(searchKey)
            .fillMaxWidth()
            .then(
                if (locked) Modifier
                else if (onClick != null) Modifier.clickable(onClick = onClick)
                else Modifier.clickable { onCheckedChange(!checked) }
            )
            .padding(16.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .size(40.dp)
                .clip(RoundedCornerShape(12.dp))
                .background(MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.6f)),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.primary,
                modifier = Modifier.size(21.dp)
            )
        }
        Spacer(modifier = Modifier.width(14.dp))
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = title,
                style = MaterialTheme.typography.bodyLarge,
                fontWeight = FontWeight.Medium,
                color = MaterialTheme.colorScheme.onSurface
            )
            // 说明为空时不占一行（如「启用开屏广告」，用户 11-16 要求不写说明）。
            if (subtitle.isNotEmpty()) Text(
                text = settingsJumpText(subtitle, subtitleJumps, MaterialTheme.colorScheme.primary),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            if (lockMessage != null) SettingsLockNote(lockMessage)
            costItem?.let { PerformanceCostNote(it) }
            extraCost?.invoke()
        }
        // 说明写满一行时也不能贴着开关：和其他“标题＋说明＋开关”的行一样留 12dp。
        Spacer(modifier = Modifier.width(12.dp))
        if (showArrow) {
            Icon(
                imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        Switch(
            checked = checked,
            onCheckedChange = onCheckedChange,
            enabled = !locked,
            colors = settingsSwitchColors()
        )
    }
}

/**
 * 设置里所有可能不能拨的开关（英文始终开启、被别的设置锁住、条件不满足、正在保存）都用这套颜色：
 * Material 默认「不能拨且开着」是灰底深色滑块，深色主题下看着像关着；「不能拨且关着」的底几乎透明，
 * 深色主题下是一块近黑的槽，和旁边能拨的关着开关不像一类（10-31 走查「右半边也放 G 键」）。
 * 这里两种都照能拨时的样子调淡：开着保留主题色，关着保留灰底、描边和滑块，一眼能分清开关状态，也能看出现在拨不动。
 */
@Composable
internal fun settingsSwitchColors(): SwitchColors {
    val scheme = MaterialTheme.colorScheme
    fun faded(color: Color) = color.copy(alpha = 0.55f).compositeOver(scheme.surface)
    return SwitchDefaults.colors(
        disabledCheckedThumbColor = scheme.onPrimary,
        disabledCheckedTrackColor = faded(scheme.primary),
        disabledCheckedIconColor = faded(scheme.primary),
        disabledCheckedBorderColor = Color.Transparent,
        disabledUncheckedThumbColor = faded(scheme.outline),
        disabledUncheckedTrackColor = faded(scheme.surfaceContainerHighest),
        disabledUncheckedIconColor = faded(scheme.surfaceContainerHighest),
        disabledUncheckedBorderColor = faded(scheme.outline),
    )
}

/** 被锁住的设置下面那一行「已被…锁定」，各页统一样式。「」里写的那项设置点一下跳过去，在那边关掉就解锁。 */
@Composable
fun SettingsLockNote(message: String, modifier: Modifier = Modifier) {
    Text(settingsJumpText(message, null, MaterialTheme.colorScheme.error), style = MaterialTheme.typography.bodySmall,
        color = MaterialTheme.colorScheme.error, modifier = modifier.padding(top = 2.dp).testTag("settings-lock:$message"))
}

// ========== Previews ==========
