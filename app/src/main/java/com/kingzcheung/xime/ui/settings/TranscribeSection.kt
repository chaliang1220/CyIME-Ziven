package com.kingzcheung.xime.ui.settings

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.twotone.Apps
import androidx.compose.material.icons.twotone.GraphicEq
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import com.kingzcheung.xime.transcribe.TranscribeActivity
import com.kingzcheung.xime.transcribe.TranscribePlugin

/** 录音转文字插件页内由宿主渲染的入口与桌面图标开关。 */
@Composable
internal fun TranscribePluginSection() {
    val context = LocalContext.current
    SettingsSection(title = "录音转文字") {
        SettingsItem(
            icon = Icons.TwoTone.GraphicEq,
            title = "打开录音转文字",
            subtitle = "录音或导入音频、视频，整段转成文字",
            onClick = { TranscribeActivity.open(context) },
            showArrow = true,
        )
        var icon by remember { mutableStateOf(TranscribePlugin.isLauncherIconOn(context)) }
        SettingsToggleItem(
            icon = Icons.TwoTone.Apps,
            title = "桌面显示“录音转文字”图标",
            subtitle = "在桌面添加录音转文字快捷方式",
            checked = icon,
            onCheckedChange = {
                icon = it
                TranscribePlugin.setLauncherIcon(context, it)
            },
        )
    }
}
