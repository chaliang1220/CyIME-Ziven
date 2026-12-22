package com.kingzcheung.xime.ui.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.twotone.AutoAwesome
import androidx.compose.material.icons.twotone.Backup
import androidx.compose.material.icons.twotone.Draw
import androidx.compose.material.icons.twotone.KeyboardAlt
import androidx.compose.material.icons.twotone.QueryStats
import androidx.compose.material.icons.twotone.Speed
import androidx.compose.material.icons.twotone.Storefront
import androidx.compose.material.icons.twotone.Tune
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import com.kingzcheung.xime.ui.i18n.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.kingzcheung.xime.R

/**
 * 首页「系统 › 高级设置」：收纳低频与进阶功能，保持首页清爽聚焦；所有子项仍可通过首页搜索直达。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun OtherSettingsContent(onBack: () -> Unit, onNavigateToRoute: (String) -> Unit) {
    val divider: @Composable () -> Unit = {
        HorizontalDivider(
            modifier = Modifier.padding(start = 70.dp, end = 16.dp),
            thickness = 0.5.dp,
            color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f)
        )
    }
    Scaffold(
        containerColor = MaterialTheme.colorScheme.surface,
        topBar = {
            TopAppBar(
                title = { Text("高级设置") },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(imageVector = Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "返回")
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = MaterialTheme.colorScheme.surface,
                    titleContentColor = MaterialTheme.colorScheme.onSurface
                ),
            )
        }
    ) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(horizontal = 16.dp, vertical = 8.dp)
                .settingsVerticalScroll(),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            SettingsSection(title = "智能与输入扩展", searchKey = "智能", content = {
                SettingsItem(
                    icon = Icons.TwoTone.AutoAwesome,
                    title = stringResource(R.string.item_prediction_title), searchKey = "智能联想",
                    subtitle = stringResource(R.string.item_prediction_summary),
                    onClick = { onNavigateToRoute(SettingsRoutes.SmartPrediction) },
                    showArrow = true
                )
                divider()
                SettingsItem(
                    icon = Icons.TwoTone.Draw,
                    title = stringResource(R.string.item_handwriting_title), searchKey = "手写",
                    subtitle = stringResource(R.string.item_handwriting_summary),
                    onClick = { onNavigateToRoute(SettingsRoutes.Handwriting) },
                    showArrow = true
                )
                divider()
                SettingsItem(
                    icon = Icons.TwoTone.KeyboardAlt,
                    title = stringResource(R.string.item_hardware_title), searchKey = "物理键盘",
                    subtitle = stringResource(R.string.item_hardware_summary),
                    onClick = { onNavigateToRoute(SettingsRoutes.HardwareKeyboard) },
                    showArrow = true
                )
                divider()
                SettingsItem(
                    icon = Icons.TwoTone.QueryStats,
                    title = "打字统计", searchKey = "打字统计",
                    subtitle = "只在本机记字数、速度和码长，不记内容",
                    onClick = { onNavigateToRoute(SettingsRoutes.TypingStats) },
                    showArrow = true
                )
            })

            SettingsSection(title = "扩展与数据", searchKey = "扩展", content = {
                SettingsItem(
                    icon = Icons.TwoTone.Storefront,
                    title = stringResource(R.string.item_extensions_title), searchKey = "扩展",
                    subtitle = stringResource(R.string.item_extensions_summary),
                    onClick = { onNavigateToRoute(SettingsRoutes.Market) },
                    showArrow = true
                )
                divider()
                SettingsItem(
                    icon = Icons.TwoTone.Backup,
                    title = stringResource(R.string.item_backup_title), searchKey = "备份与恢复",
                    subtitle = stringResource(R.string.item_backup_summary),
                    onClick = { onNavigateToRoute(SettingsRoutes.Backup) },
                    showArrow = true
                )
            })

            SettingsSection(title = "设备与偏好", searchKey = "其他设置", content = {
                SettingsItem(
                    icon = Icons.TwoTone.Tune,
                    title = stringResource(R.string.item_setup_guide_title), searchKey = "按设备推荐配置",
                    subtitle = stringResource(R.string.item_setup_guide_summary),
                    onClick = { onNavigateToRoute(SettingsRoutes.SetupGuide) },
                    showArrow = true
                )
                divider()
                SettingsItem(
                    icon = Icons.TwoTone.Speed,
                    title = stringResource(R.string.item_performance_title), searchKey = "性能与省电",
                    subtitle = stringResource(R.string.item_performance_summary),
                    onClick = { onNavigateToRoute(SettingsRoutes.Performance) },
                    showArrow = true
                )
                divider()
                AppLanguageItem()
            })
        }
    }
}
