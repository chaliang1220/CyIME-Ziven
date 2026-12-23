package com.kingzcheung.xime.ui.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.twotone.Sync
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

/** 设置 › 剪贴板：精简为历史开关、固定上限（300 条 / 30 天）和同步入口。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ClipboardPanelSettingsContent(onBack: () -> Unit, onNavigateToGroups: () -> Unit = {}, onNavigateToSync: () -> Unit = {}) {
    Scaffold(
        containerColor = MaterialTheme.colorScheme.surface,
        topBar = {
            TopAppBar(
                title = { Text("剪贴板") },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "返回")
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
            modifier = Modifier.fillMaxSize().padding(padding).padding(horizontal = 16.dp).settingsVerticalScroll(),
            verticalArrangement = Arrangement.spacedBy(20.dp)
        ) {
            ClipboardHistorySettingsPanel()
            SettingsSection(title = "同步与备份", content = {
                SettingsItem(
                    icon = Icons.TwoTone.Sync,
                    title = "剪贴板同步",
                    subtitle = "扫码连接电脑、手机或平板",
                    onClick = onNavigateToSync,
                    showArrow = true,
                )
            })
            Spacer(Modifier.height(8.dp))
        }
    }
}
