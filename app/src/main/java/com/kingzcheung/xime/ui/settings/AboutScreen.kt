package com.kingzcheung.xime.ui.settings

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.filled.OpenInNew
import androidx.compose.material.icons.twotone.BugReport
import androidx.compose.material.icons.twotone.Code
import androidx.compose.material.icons.twotone.Description
import androidx.compose.material.icons.twotone.EmojiEmotions
import androidx.compose.material.icons.twotone.Favorite
import androidx.compose.material.icons.twotone.Feedback
import androidx.compose.material.icons.twotone.Language
import androidx.compose.material.icons.twotone.NewReleases
import androidx.compose.material.icons.twotone.PersonOutline
import androidx.compose.material.icons.twotone.PrivacyTip
import androidx.compose.material.icons.twotone.Storage
import androidx.compose.material.icons.twotone.Sync
import androidx.compose.material.icons.twotone.SystemUpdate
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.kingzcheung.xime.BuildConfig
import com.kingzcheung.xime.R
import com.kingzcheung.xime.model.DownloadMirrors
import com.kingzcheung.xime.platform.AndroidPlatform
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.ui.i18n.Text
import com.kingzcheung.xime.ui.theme.MaterialLevel
import com.kingzcheung.xime.ui.theme.VisualStyles
import com.kingzcheung.xime.ui.theme.visualMaterial
import com.kingzcheung.xime.update.AppUpdateCatalog
import com.kingzcheung.xime.util.FileLogger

private const val ZIME_REPO_URL = "https://github.com/chaliang1220/CyIME-Ziven"
private const val ZIME_DOCS_URL = "$ZIME_REPO_URL/blob/main/docs/usage.md"
private const val CYIME_URL = "https://github.com/Cyletix/CyIME"
private const val DEVELOPER_URL = "https://github.com/chaliang1220"
private const val UPSTREAM_AUTHOR_URL = "https://github.com/Cyletix"

data class LicenseItem(
    val name: String,
    val license: String,
    val url: String
)

data class LicenseGroup(
    val title: String,
    val items: List<LicenseItem>
)

object AppInfo {
    val versionName: String = BuildConfig.VERSION_NAME
    val versionCode: Int = BuildConfig.VERSION_CODE
    val gitHash: String = BuildConfig.GIT_HASH

    val androidVersion: String = AndroidPlatform.versionLabel
    val deviceModel: String = AndroidPlatform.deviceLabel

    val licenseGroups: List<LicenseGroup> = listOf(
        LicenseGroup(
            title = "应用与上游",
            items = listOf(
                LicenseItem("ZIME（本 fork）", "GPL-3.0", ZIME_REPO_URL),
                LicenseItem("CyIME（上游）", "GPL-3.0", CYIME_URL),
                LicenseItem("Xime（CyIME 的上游）", "GPL-3.0", "https://github.com/ximeiorg/Xime"),
            )
        ),
        LicenseGroup(
            title = "输入与语言",
            items = listOf(
                LicenseItem("Rime / librime", "BSD-3-Clause", "https://github.com/rime/librime"),
                LicenseItem("OpenCC", "Apache-2.0", "https://github.com/BYVoid/OpenCC"),
                LicenseItem("Boost", "BSL-1.0", "https://www.boost.org"),
                LicenseItem("KaTeX", "MIT", "https://github.com/KaTeX/KaTeX"),
                LicenseItem("azooKey", "MIT", "https://github.com/azooKey/AzooKeyKanaKanjiConverter"),
                LicenseItem("slimt（离线翻译）", "GPL-2.0", "https://github.com/jerinphilip/slimt"),
            )
        ),
        LicenseGroup(
            title = "语音与模型",
            items = listOf(
                LicenseItem("sherpa-onnx", "Apache-2.0", "https://github.com/k2-fsa/sherpa-onnx"),
                LicenseItem("ONNX Runtime", "MIT", "https://github.com/microsoft/onnxruntime"),
                LicenseItem("SenseVoice 模型", "FunASR 模型许可", "https://github.com/FunAudioLLM/SenseVoice"),
                LicenseItem("Paraformer 模型", "Apache-2.0", "https://github.com/modelscope/FunASR"),
                LicenseItem("Silero VAD", "MIT", "https://github.com/snakers4/silero-vad"),
            )
        ),
        LicenseGroup(
            title = "字体与资源",
            items = listOf(
                LicenseItem("Plangothic（ZIME Han Ext 字体）", "SIL OFL 1.1",
                    "https://github.com/Fitzgerald-Porthmouth-Koenigsegg/Plangothic-Project"),
            )
        ),
        LicenseGroup(
            title = "界面与运行库",
            items = listOf(
                LicenseItem("Kotlin", "Apache-2.0", "https://kotlinlang.org"),
                LicenseItem("Jetpack Compose", "Apache-2.0", "https://developer.android.com/jetpack/compose"),
                LicenseItem("AndroidX", "Apache-2.0", "https://developer.android.com/jetpack/androidx"),
                LicenseItem("Navigation Compose", "Apache-2.0",
                    "https://developer.android.com/jetpack/compose/navigation"),
                LicenseItem("Lifecycle", "Apache-2.0",
                    "https://developer.android.com/jetpack/androidx/releases/lifecycle"),
                LicenseItem("Material Design Icons", "Apache-2.0", "https://fonts.google.com/icons"),
                LicenseItem("OkHttp", "Apache-2.0", "https://square.github.io/okhttp/"),
                LicenseItem("Coil", "Apache-2.0", "https://github.com/coil-kt/coil"),
                LicenseItem("ZXing", "Apache-2.0", "https://github.com/zxing/zxing"),
                LicenseItem("CameraX", "Apache-2.0", "https://developer.android.com/jetpack/androidx/releases/camera"),
                LicenseItem("OpenCV", "Apache-2.0", "https://github.com/opencv/opencv"),
                LicenseItem("sora-editor", "LGPL-2.1", "https://github.com/Rosemoe/sora-editor"),
                LicenseItem("Apache Commons Compress", "Apache-2.0",
                    "https://commons.apache.org/proper/commons-compress/"),
            )
        ),
    )

    val dependencies: List<LicenseItem> = licenseGroups.flatMap { it.items }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AboutContent(
    onBack: () -> Unit,
    onNavigateToPrivacy: () -> Unit,
    onNavigateToLicenses: () -> Unit,
    onNavigateToCredits: () -> Unit = {},
    onNavigateToReleaseNotes: () -> Unit = {},
    onNavigateToLogViewer: () -> Unit = {},
    onNavigateToFeedback: () -> Unit = {},
    onNavigateToHandwritingCapture: () -> Unit = {},
    onNavigateToStorageSpace: () -> Unit = {},
) {
    val uriHandler = LocalUriHandler.current
    val context = LocalContext.current
    var verboseLoggingEnabled by remember {
        mutableStateOf(SettingsPreferences.isVerboseLoggingEnabled(context))
    }
    var launchAdEgg by remember { mutableStateOf(SettingsPreferences.isLaunchAdEggEnabled(context)) }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.surface,
        topBar = {
            TopAppBar(
                title = { Text("关于") },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = "返回"
                        )
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = MaterialTheme.colorScheme.surface,
                    titleContentColor = MaterialTheme.colorScheme.onSurface
                )
            )
        }
    ) { paddingValues ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(paddingValues)
                .settingsVerticalScroll()
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            AboutHeroCard(
                versionName = AppInfo.versionName,
                versionCode = AppInfo.versionCode,
                gitHash = AppInfo.gitHash,
                deviceId = com.kingzcheung.xime.settings.LanUserDbSync.deviceId(context),
            )

            AppUpdateSection()

            SettingsSection(title = "项目与源码") {
                AboutSettingsRow(
                    icon = Icons.TwoTone.Code,
                    title = "ZIME 开源仓库",
                    subtitle = "chaliang1220/CyIME-Ziven · macOS & Android 多端源码",
                    onClick = { uriHandler.openUri(ZIME_REPO_URL) },
                    trailing = { ExternalLinkIcon() }
                )
            }

            SettingsSection(title = "本机诊断与维护") {
                SettingsItem(
                    icon = Icons.TwoTone.Storage,
                    title = "存储空间",
                    subtitle = "查看词库、模型与本地缓存占用并按项清理",
                    onClick = onNavigateToStorageSpace,
                    showArrow = true
                )
                SettingsRowDivider()
                SettingsItem(
                    icon = Icons.TwoTone.BugReport,
                    title = "日志查看器",
                    subtitle = "查看或导出本机运行与崩溃日志",
                    onClick = onNavigateToLogViewer,
                    showArrow = true
                )
                if (BuildConfig.DEBUG) {
                    SettingsRowDivider()
                    SettingsToggleItem(
                        icon = Icons.TwoTone.BugReport,
                        title = "调试日志",
                        subtitle = "记录详细调试信息用于本机排查",
                        checked = verboseLoggingEnabled,
                        onCheckedChange = { enabled ->
                            verboseLoggingEnabled = enabled
                            SettingsPreferences.setVerboseLoggingEnabled(context, enabled)
                            FileLogger.setVerboseLoggingEnabled(enabled)
                        }
                    )
                }
            }

            SettingsSection(title = "许可与致谢") {
                SettingsItem(
                    icon = Icons.TwoTone.PrivacyTip,
                    title = "隐私说明",
                    subtitle = "本地离线边界、可选在线语音与多端同步说明",
                    onClick = onNavigateToPrivacy,
                    showArrow = true
                )
                SettingsRowDivider()
                SettingsItem(
                    icon = Icons.TwoTone.Description,
                    title = "开源许可证",
                    subtitle = "GNU GPLv3 · 含上游 CyIME / Xime / Rime 许可清单",
                    onClick = onNavigateToLicenses,
                    showArrow = true
                )
                SettingsRowDivider()
                SettingsItem(
                    icon = Icons.TwoTone.Favorite,
                    title = "开源鸣谢",
                    subtitle = "致谢 Rime、雾凇拼音、CyIME 与开源社区",
                    onClick = onNavigateToCredits,
                    showArrow = true
                )
            }

            SettingsSection(title = "设备信息") {
                InfoRow(label = "系统版本", value = AppInfo.androidVersion)
                SettingsRowDivider()
                InfoRow(label = "设备型号", value = AppInfo.deviceModel)
            }
        }
    }
}

@Composable
private fun AboutHeroCard(
    versionName: String,
    versionCode: Int,
    gitHash: String,
    deviceId: String,
) {
    val cs = MaterialTheme.colorScheme
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(8.dp))
            .background(cs.surfaceContainerLow)
            .border(0.85.dp, cs.outlineVariant.copy(alpha = 0.75f), RoundedCornerShape(8.dp))
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Image(
                painter = painterResource(R.drawable.zime_facet),
                contentDescription = "ZIME",
                contentScale = ContentScale.Crop,
                modifier = Modifier
                    .size(48.dp)
                    .clip(RoundedCornerShape(8.dp)),
            )
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(
                    "ZIME",
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold,
                    color = cs.onSurface,
                )
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(4.dp))
                            .background(cs.primary.copy(alpha = 0.12f))
                            .border(0.6.dp, cs.primary.copy(alpha = 0.35f), RoundedCornerShape(4.dp))
                            .padding(horizontal = 7.dp, vertical = 2.dp),
                    ) {
                        Text(
                            "多端协同输入法",
                            style = MaterialTheme.typography.labelSmall,
                            color = cs.primary,
                            fontWeight = FontWeight.SemiBold,
                        )
                    }
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(4.dp))
                            .background(cs.surfaceContainerHigh)
                            .padding(horizontal = 7.dp, vertical = 2.dp),
                    ) {
                        Text(
                            "GNU GPLv3",
                            style = MaterialTheme.typography.labelSmall,
                            color = cs.onSurfaceVariant,
                        )
                    }
                }
            }
        }
        Text(
            text = "基于 Rime 引擎与雾凇词库打造的多端协同输入法，覆盖 Android 与 macOS。支持局域网与 WebDAV N 端无冲突同步词频记忆、短语与输入统计，可选接入在线语音大模型与 AI 实时润色；核心打字完全本地离线运行。",
            style = MaterialTheme.typography.bodySmall,
            color = cs.onSurfaceVariant,
            lineHeight = 19.sp,
        )
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(6.dp))
                .background(cs.surfaceContainer)
                .border(0.6.dp, cs.outlineVariant.copy(alpha = 0.6f), RoundedCornerShape(6.dp))
                .padding(horizontal = 10.dp, vertical = 8.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = "v$versionName ($versionCode) · $gitHash",
                style = MaterialTheme.typography.labelSmall,
                color = cs.onSurface,
                fontFamily = androidx.compose.ui.text.font.FontFamily.Monospace,
            )
            Text(
                text = deviceId,
                style = MaterialTheme.typography.labelSmall,
                color = cs.onSurfaceVariant,
                fontFamily = androidx.compose.ui.text.font.FontFamily.Monospace,
            )
        }
    }
}

@Composable
private fun AboutSettingsRow(
    icon: ImageVector,
    title: String,
    subtitle: String? = null,
    onClick: () -> Unit,
    trailing: (@Composable () -> Unit)? = null
) {
    Row(
        modifier = Modifier
            .settingsSearchAnchor(title)
            .fillMaxWidth()
            .clickable(onClick = onClick)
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
        Spacer(Modifier.width(14.dp))
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            Text(
                text = title,
                style = MaterialTheme.typography.bodyLarge,
                fontWeight = FontWeight.Medium
            )
            if (!subtitle.isNullOrBlank()) {
                Text(
                    text = subtitle,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
        Spacer(Modifier.width(12.dp))
        if (trailing != null) {
            trailing()
        } else {
            Icon(
                imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.7f),
                modifier = Modifier.size(20.dp)
            )
        }
    }
}

@Composable
private fun ExternalLinkIcon() {
    Icon(
        imageVector = Icons.AutoMirrored.Filled.OpenInNew,
        contentDescription = null,
        tint = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier.size(18.dp)
    )
}

@Composable
private fun InfoRow(label: String, value: String) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 14.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        Spacer(Modifier.width(12.dp))
        Text(
            text = value,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurface
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PrivacyPolicyContent(
    onBack: () -> Unit
) {
    val cs = MaterialTheme.colorScheme
    val sections = listOf(
        PrivacyBlock(
            icon = Icons.TwoTone.Storage,
            title = "本地处理与存储",
            content = "日常打字、词库、个人调频、手写识别、滑行输入、离线语音识别与离线翻译均在设备本地运行。设置、用户词库、短语与剪贴板历史默认仅保存在本机，备份文件仅导出至您手动选择的路径。您可随时在「存储空间」中查看并按项清理本地数据。"
        ),
        PrivacyBlock(
            icon = Icons.TwoTone.Language,
            title = "可选联网服务",
            content = "网络权限用于下载输入方案与模型、检查与下载应用更新，以及您主动开启的联网功能。使用在线语音识别、AI 文本改写或在线翻译时，相应的音频或待处理文本会发送到您配置的服务接口，其数据处理遵循对应服务商的隐私政策；未开启时不会向外部发送输入音频或文本。"
        ),
        PrivacyBlock(
            icon = Icons.TwoTone.Sync,
            title = "剪贴板与跨设备同步",
            content = "剪贴板历史默认仅存于本机，密码与验证码等敏感记录会按设置自动遮罩或定时清理。仅当您主动配置剪贴板同步时，数据才会在已配对设备间通过局域网直连传输，或经端到端加密后写入您自行配置的 WebDAV 网盘，不经过第三方中转服务。"
        ),
        PrivacyBlock(
            icon = Icons.TwoTone.SystemUpdate,
            title = "更新检查与下载源",
            content = "仅当您点击「检查更新」或开启「自动检查更新」「自动更新模型」时，应用才会向 GitHub、魔搭社区（ModelScope）或您配置的下载源查询版本号并下载对应安装包与模型文件，查询过程不包含任何个人输入内容。"
        ),
        PrivacyBlock(
            icon = Icons.TwoTone.BugReport,
            title = "诊断反馈与自愿贡献",
            content = "「问题反馈」与日志记录仅在您手动开启时记录运行状态，按键与输入正文在写入前即做脱敏替换；日志默认仅存于本机，只有在您主动分享诊断文件或跳转提交 GitHub Issue 时才会对外发出。手写样本、滑行轨迹、词库与错词反馈等贡献均默认关闭，仅在您明确同意并选择条目后上传所选样本，日常输入原文不会自动上传。"
        ),
        PrivacyBlock(
            icon = Icons.TwoTone.Code,
            title = "开源可审计",
            content = "ZIME 基于 CyIME 并以 GNU GPL-3.0 协议开源，完整源代码公开于 GitHub，任何人都可以通过源码核验上述本地存储与网络传输行为。"
        )
    )

    Scaffold(
        containerColor = cs.surface,
        topBar = {
            TopAppBar(
                title = { Text("隐私策略") },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = "返回"
                        )
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = cs.surface,
                    titleContentColor = cs.onSurface
                )
            )
        }
    ) { paddingValues ->
        val listState = rememberLazyListState()
        LazyColumn(
            state = listState,
            modifier = Modifier
                .settingsGutterScroll(listState)
                .fillMaxSize()
                .padding(paddingValues)
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
            contentPadding = PaddingValues(bottom = 24.dp)
        ) {
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(20.dp))
                        .background(cs.surfaceContainerLow)
                        .border(0.75.dp, cs.outlineVariant.copy(alpha = 0.35f), RoundedCornerShape(20.dp))
                        .visualMaterial(VisualStyles.current, 20.dp, level = MaterialLevel.RAISED)
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(
                            modifier = Modifier
                                .size(44.dp)
                                .clip(RoundedCornerShape(14.dp))
                                .background(cs.primaryContainer.copy(alpha = 0.6f)),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = Icons.TwoTone.PrivacyTip,
                                contentDescription = null,
                                tint = cs.primary,
                                modifier = Modifier.size(23.dp)
                            )
                        }
                        Spacer(Modifier.width(12.dp))
                        Column(
                            modifier = Modifier.weight(1f),
                            verticalArrangement = Arrangement.spacedBy(2.dp)
                        ) {
                            Text(
                                text = "ZIME 隐私策略",
                                style = MaterialTheme.typography.titleMedium,
                                fontWeight = FontWeight.Bold
                            )
                            Text(
                                text = "更新日期：2026年12月21日",
                                style = MaterialTheme.typography.bodySmall,
                                color = cs.onSurfaceVariant
                            )
                        }
                    }
                    Text(
                        text = "ZIME 默认在设备本地处理输入，核心打字与本地模型不联网。只有在您主动开启或触发对应功能时，才会访问网络或上传数据。",
                        style = MaterialTheme.typography.bodyMedium,
                        color = cs.onSurface,
                        lineHeight = 21.sp
                    )
                }
            }
            item {
                Surface(
                    modifier = Modifier
                        .fillMaxWidth()
                        .border(
                            width = 0.75.dp,
                            color = cs.outlineVariant.copy(alpha = 0.35f),
                            shape = RoundedCornerShape(20.dp)
                        ),
                    shape = RoundedCornerShape(20.dp),
                    color = cs.surfaceContainerLow,
                    shadowElevation = 0.dp
                ) {
                    Column(
                        Modifier.visualMaterial(VisualStyles.current, 20.dp, level = MaterialLevel.RAISED)
                    ) {
                        sections.forEachIndexed { index, section ->
                            if (index > 0) SettingsRowDivider()
                            PrivacySection(section)
                        }
                    }
                }
            }
        }
    }
}

private data class PrivacyBlock(
    val icon: ImageVector,
    val title: String,
    val content: String
)

@Composable
private fun PrivacySection(section: PrivacyBlock) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(16.dp)
    ) {
        Box(
            modifier = Modifier
                .size(36.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.6f)),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = section.icon,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.primary,
                modifier = Modifier.size(19.dp)
            )
        }
        Spacer(Modifier.width(12.dp))
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Text(
                text = section.title,
                style = MaterialTheme.typography.bodyLarge,
                fontWeight = FontWeight.SemiBold
            )
            Text(
                text = section.content,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                lineHeight = 20.sp
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LicensesContent(
    onBack: () -> Unit
) {
    val uriHandler = LocalUriHandler.current
    val cs = MaterialTheme.colorScheme

    Scaffold(
        containerColor = cs.surface,
        topBar = {
            TopAppBar(
                title = { Text("开源许可证") },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = "返回"
                        )
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = cs.surface,
                    titleContentColor = cs.onSurface
                )
            )
        }
    ) { paddingValues ->
        val listState = rememberLazyListState()
        LazyColumn(
            state = listState,
            modifier = Modifier
                .settingsGutterScroll(listState)
                .fillMaxSize()
                .padding(paddingValues)
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
            contentPadding = PaddingValues(bottom = 24.dp)
        ) {
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(20.dp))
                        .background(cs.surfaceContainerLow)
                        .border(0.75.dp, cs.outlineVariant.copy(alpha = 0.35f), RoundedCornerShape(20.dp))
                        .visualMaterial(VisualStyles.current, 20.dp, level = MaterialLevel.RAISED)
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(
                            modifier = Modifier
                                .size(44.dp)
                                .clip(RoundedCornerShape(14.dp))
                                .background(cs.primaryContainer.copy(alpha = 0.6f)),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = Icons.TwoTone.Code,
                                contentDescription = null,
                                tint = cs.primary,
                                modifier = Modifier.size(23.dp)
                            )
                        }
                        Spacer(Modifier.width(12.dp))
                        Column(
                            modifier = Modifier.weight(1f),
                            verticalArrangement = Arrangement.spacedBy(2.dp)
                        ) {
                            Text(
                                text = "开源许可",
                                style = MaterialTheme.typography.titleMedium,
                                fontWeight = FontWeight.Bold
                            )
                            Text(
                                text = "GNU GPLv3",
                                style = MaterialTheme.typography.labelMedium,
                                color = cs.primary
                            )
                        }
                    }
                    Text(
                        text = "ZIME 以 GNU GPL-3.0 开源。下列组件按各自许可证分发，点击可打开项目主页；完整清单与版权声明见「鸣谢」与包内 NOTICE。",
                        style = MaterialTheme.typography.bodyMedium,
                        color = cs.onSurfaceVariant,
                        lineHeight = 21.sp
                    )
                }
            }
            items(AppInfo.licenseGroups) { group ->
                Column {
                    Text(
                        text = group.title,
                        style = MaterialTheme.typography.labelLarge,
                        fontSize = 13.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = cs.primary,
                        modifier = Modifier.padding(start = 6.dp, bottom = 8.dp)
                    )
                    Surface(
                        modifier = Modifier
                            .fillMaxWidth()
                            .border(
                                width = 0.75.dp,
                                color = cs.outlineVariant.copy(alpha = 0.35f),
                                shape = RoundedCornerShape(20.dp)
                            ),
                        shape = RoundedCornerShape(20.dp),
                        color = cs.surfaceContainerLow,
                        shadowElevation = 0.dp
                    ) {
                        Column(
                            Modifier.visualMaterial(VisualStyles.current, 20.dp, level = MaterialLevel.RAISED)
                        ) {
                            group.items.forEachIndexed { index, item ->
                                if (index > 0) SettingsRowDivider()
                                LicenseRow(item) { uriHandler.openUri(item.url) }
                            }
                        }
                    }
                }
            }
            item {
                Text(
                    text = "点击组件可打开项目主页。完整清单与版权声明见「鸣谢」与包内 NOTICE。",
                    style = MaterialTheme.typography.bodySmall,
                    color = cs.onSurfaceVariant,
                    modifier = Modifier.padding(horizontal = 4.dp, vertical = 4.dp)
                )
            }
        }
    }
}

@Composable
private fun LicenseRow(item: LicenseItem, onClick: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            Text(
                text = item.name,
                style = MaterialTheme.typography.bodyLarge,
                fontWeight = FontWeight.Medium
            )
            Text(
                text = item.license,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.primary
            )
        }
        Spacer(Modifier.width(10.dp))
        ExternalLinkIcon()
    }
}
