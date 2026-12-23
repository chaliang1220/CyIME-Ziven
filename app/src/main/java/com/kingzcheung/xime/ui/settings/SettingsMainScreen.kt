package com.kingzcheung.xime.ui.settings

import android.content.Intent
import android.provider.Settings
import android.view.inputmethod.InputMethodManager
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.twotone.MenuBook
import androidx.compose.material.icons.twotone.AutoAwesome
import androidx.compose.material.icons.twotone.AppSettingsAlt
import androidx.compose.material.icons.twotone.GraphicEq
import androidx.compose.material.icons.twotone.Info
import androidx.compose.material.icons.twotone.Keyboard
import androidx.compose.material.icons.twotone.Language
import androidx.compose.material.icons.twotone.Palette
import androidx.compose.material.icons.twotone.QueryStats
import androidx.compose.material.icons.twotone.Sync
import androidx.compose.material.icons.twotone.ToggleOn
import androidx.compose.material.icons.twotone.Vibration
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.MediumTopAppBar
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.Alignment
import androidx.compose.ui.draw.clip
import com.kingzcheung.xime.R
import com.kingzcheung.xime.settings.SettingsPreferences
import androidx.lifecycle.repeatOnLifecycle
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsMainContent(
    onNavigateToSchema: () -> Unit = {},
    onNavigateToMarket: () -> Unit = {},
    onNavigateToTheme: () -> Unit = {},
    onNavigateToKeyEffect: () -> Unit = {},
    onNavigateToLayoutDisplay: () -> Unit = {},
    onNavigateToDictionary: () -> Unit = {},
    onNavigateToPlugins: () -> Unit = {},
    onNavigateToModelLocal: () -> Unit = {},
    onNavigateToHandwritingTraining: () -> Unit = {},
    onNavigateToSmartPrediction: () -> Unit = {},
    onNavigateToSpeechToText: () -> Unit = {},
    onNavigateToAbout: () -> Unit = {},
    onNavigateToClipboard: () -> Unit = {},
    onNavigateToBackup: () -> Unit = {},
    onNavigateToHardwareKeyboard: () -> Unit = {},
    onNavigateToLanguages: () -> Unit = {},
    onNavigateToRoute: (String) -> Unit = {},
    onOpenFlutterSettings: (() -> Unit)? = null,
) {
    val context = LocalContext.current
    var searchQuery by androidx.compose.runtime.saveable.rememberSaveable { mutableStateOf("") }
    var entryStatus by remember { mutableStateOf(readMainEntryStatus(context)) }
    val lifecycle = androidx.lifecycle.compose.LocalLifecycleOwner.current.lifecycle
    LaunchedEffect(lifecycle) {
        lifecycle.repeatOnLifecycle(androidx.lifecycle.Lifecycle.State.RESUMED) {
            while (true) { entryStatus = readMainEntryStatus(context); delay(500) }
        }
    }
    val density = LocalDensity.current
    val imeBottomDp = with(density) { WindowInsets.ime.getBottom(density).toDp() }
    val lanEndpoint = remember(entryStatus) {
        com.kingzcheung.xime.settings.LanUserDbSync.configuredEndpoint(context)
    }
    val lanConnState by com.kingzcheung.xime.settings.LanUserDbSync.connectionState.collectAsState()
    val lanSyncing by com.kingzcheung.xime.settings.LanUserDbSync.syncing.collectAsState()
    val syncBadge = when {
        lanSyncing -> "同步中"
        lanConnState == com.kingzcheung.xime.settings.LanUserDbSync.ConnectionState.ONLINE -> "已连接"
        lanEndpoint != null -> "已配对"
        else -> "未连接"
    }
    val syncTone = if (lanSyncing) SettingsStatusTone.NEUTRAL
    else if (lanConnState == com.kingzcheung.xime.settings.LanUserDbSync.ConnectionState.ONLINE || lanEndpoint != null)
        SettingsStatusTone.OK else SettingsStatusTone.NEUTRAL
    val scrollBehavior = TopAppBarDefaults.exitUntilCollapsedScrollBehavior()
    val navigate = { route: String -> onNavigateToRoute(route) }

    Scaffold(
        modifier = Modifier.fillMaxSize(),
        containerColor = MaterialTheme.colorScheme.surface,
        topBar = {
            MediumTopAppBar(
                title = { Text(stringResource(R.string.settings_title)) },
                actions = {
                    if (onOpenFlutterSettings != null) {
                        IconButton(onClick = onOpenFlutterSettings) {
                            Icon(
                                imageVector = Icons.TwoTone.AutoAwesome,
                                contentDescription = "新版设置",
                                tint = MaterialTheme.colorScheme.primary,
                            )
                        }
                    }
                    TypingStatsTitleEntry { navigate(SettingsRoutes.TypingStats) }
                },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = MaterialTheme.colorScheme.surface,
                    scrolledContainerColor = MaterialTheme.colorScheme.surface,
                    navigationIconContentColor = Color.Unspecified,
                    titleContentColor = MaterialTheme.colorScheme.onSurface,
                    actionIconContentColor = Color.Unspecified
                ),
                scrollBehavior = scrollBehavior
            )
        }
    ) { innerPadding ->
        val listState = rememberLazyListState()
        LazyColumn(
            state = listState,
            modifier = Modifier.settingsGutterScroll(listState, scrollBehavior.nestedScrollConnection)
                .fillMaxSize()
                .nestedScroll(scrollBehavior.nestedScrollConnection)
                .consumeWindowInsets(innerPadding)
                .padding(horizontal = 16.dp),
            contentPadding = PaddingValues(
                top = innerPadding.calculateTopPadding(),
                bottom = maxOf(innerPadding.calculateBottomPadding(), imeBottomDp),
            ),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            item { SettingsSearchField(searchQuery, { searchQuery = it }) }
            if (searchQuery.isBlank()) item {
                val imeActive = entryStatus.imeEnabled && entryStatus.imeSelected
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    ZimeM3HeroCard(
                        imeActive = imeActive,
                        themeName = entryStatus.themeName,
                    )
                    if (!imeActive) {
                        SettingsSection(title = "启用输入法", searchKey = "启用输入法", content = {
                            if (!entryStatus.imeEnabled) {
                                SettingsItem(
                                    icon = Icons.TwoTone.AppSettingsAlt,
                                    title = stringResource(R.string.item_enable_ime_title),
                                    searchKey = "启用输入法",
                                    subtitle = stringResource(R.string.item_enable_ime_summary),
                                    status = stringResource(R.string.status_not_set),
                                    statusTone = SettingsStatusTone.WARNING,
                                    onClick = {
                                        context.startActivity(Intent(Settings.ACTION_INPUT_METHOD_SETTINGS))
                                    }
                                )
                                HorizontalDivider(
                                    modifier = Modifier.padding(start = 70.dp, end = 16.dp),
                                    thickness = 0.5.dp,
                                    color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f)
                                )
                            }
                            SettingsItem(
                                icon = Icons.TwoTone.ToggleOn,
                                title = stringResource(R.string.item_select_ime_title),
                                searchKey = "选择输入法",
                                subtitle = stringResource(R.string.item_select_ime_summary),
                                status = if (entryStatus.imeSelected) stringResource(R.string.status_set) else stringResource(R.string.status_not_set),
                                statusTone = if (entryStatus.imeSelected) SettingsStatusTone.OK else SettingsStatusTone.WARNING,
                                onClick = {
                                    val imm = context.getSystemService(android.content.Context.INPUT_METHOD_SERVICE)
                                        as InputMethodManager
                                    imm.showInputMethodPicker()
                                }
                            )
                        })
                    }
                }
            }
            if (searchQuery.isNotBlank()) item {
                SettingsSearchResults(searchQuery) { entry -> navigate(entry.target) }
            }
            if (searchQuery.isBlank()) {
                item {
                    SettingsSection(title = "ZIME", searchKey = "ZIME", content = {
                        SettingsItem(
                            icon = Icons.TwoTone.Sync,
                            title = "跨端同步与快传",
                            searchKey = "跨端同步与快传",
                            subtitle = "局域网扫码、WebDAV 加密同步、节点角色与 LocalSend",
                            status = syncBadge,
                            statusTone = syncTone,
                            onClick = { navigate(SettingsRoutes.ClipboardSync) },
                            showArrow = true,
                        )
                        DividerLine()
                        SettingsItem(
                            icon = Icons.TwoTone.Language,
                            title = "输入与方案",
                            searchKey = "输入与方案",
                            subtitle = "全拼、九键、双拼、模糊音、中英空格与括号配对",
                            onClick = onNavigateToLanguages,
                            showArrow = true,
                        )
                        DividerLine()
                        SettingsItem(
                            icon = Icons.TwoTone.Keyboard,
                            title = "键盘与手感",
                            searchKey = "键盘与手感",
                            subtitle = "键盘高度、按键震动与音效、手势",
                            onClick = onNavigateToLayoutDisplay,
                            showArrow = true,
                        )
                        DividerLine()
                        SettingsItem(
                            icon = Icons.TwoTone.Palette,
                            title = "主题与外观",
                            searchKey = "主题与外观",
                            subtitle = "莱茵金属双模与精选主题",
                            status = entryStatus.themeName,
                            onClick = onNavigateToTheme,
                            showArrow = true,
                        )
                        DividerLine()
                        SettingsItem(
                            icon = Icons.TwoTone.GraphicEq,
                            title = "语音与 AI 润色",
                            searchKey = "语音与 AI 润色",
                            subtitle = "在线语音大模型、本地兜底与 AI 润色风格",
                            onClick = onNavigateToSpeechToText,
                            showArrow = true,
                        )
                        DividerLine()
                        SettingsItem(
                            icon = Icons.AutoMirrored.TwoTone.MenuBook,
                            title = "词库与短语",
                            searchKey = "词库与短语",
                            subtitle = "细胞词库、自定义短语与个人词频记忆",
                            onClick = onNavigateToDictionary,
                            showArrow = true,
                        )
                        DividerLine()
                        SettingsItem(
                            icon = Icons.TwoTone.QueryStats,
                            title = "输入统计与热力图",
                            searchKey = "输入统计与热力图",
                            subtitle = "多端合并统计与按键热力图",
                            onClick = { navigate(SettingsRoutes.TypingStats) },
                            showArrow = true,
                        )
                        DividerLine()
                        SettingsItem(
                            icon = Icons.TwoTone.Info,
                            title = "关于 ZIME",
                            searchKey = "关于 ZIME",
                            subtitle = "版本、存储空间、日志查看器、隐私与开源许可",
                            onClick = onNavigateToAbout,
                            showArrow = true,
                        )
                    })
                }
            }
        }
    }
}

@Composable
private fun DividerLine() {
    HorizontalDivider(
        modifier = Modifier.padding(start = 70.dp, end = 16.dp),
        thickness = 0.5.dp,
        color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f)
    )
}

/** 首页入口右侧的状态：输入法启用/选中、当前主题。 */
internal data class MainEntryStatus(
    val imeEnabled: Boolean = false,
    val imeSelected: Boolean = false,
    val keyboardConnected: Boolean = false,
    val themeName: String = "",
    val sttEnabled: Boolean = false,
)

internal fun readMainEntryStatus(context: android.content.Context): MainEntryStatus {
    val input = context.getSystemService(android.content.Context.INPUT_SERVICE) as? android.hardware.input.InputManager
    val devices: List<android.view.InputDevice> =
        input?.let { manager -> manager.inputDeviceIds.map { id -> manager.getInputDevice(id) }.filterNotNull() }.orEmpty()
    val theme = com.kingzcheung.xime.ui.theme.KeyboardThemes.getThemeById(SettingsPreferences.getKeyboardTheme(context)).name
    val glass = com.kingzcheung.xime.settings.FrostedGlassPreferences.read(context).enabled
    return MainEntryStatus(
        imeEnabled = isZimeEnabled(context),
        imeSelected = isZimeSelected(context),
        keyboardConnected = com.kingzcheung.xime.service.hasPhysicalTextKeyboard(devices,
            com.kingzcheung.xime.settings.HardwareKeyboardPreferences.typedKeyboards(context)),
        themeName = if (glass) context.getString(R.string.status_glass_suffix, theme) else theme,
        sttEnabled = SettingsPreferences.isSttEnabled(context),
    )
}

internal fun formatModelMegabytes(bytes: Long): String = "${(bytes + 524_288) / 1_048_576} MB"

/** 标题栏右边一行小字：今天打了多少字，点进键盘热力图统计。关掉统计后不显示。 */
@Composable
private fun TypingStatsTitleEntry(onClick: () -> Unit) {
    val context = LocalContext.current
    val lifecycle = androidx.lifecycle.compose.LocalLifecycleOwner.current.lifecycle
    var summary by remember { mutableStateOf<com.kingzcheung.xime.stats.TypingStatsData?>(null) }
    LaunchedEffect(lifecycle) {
        lifecycle.repeatOnLifecycle(androidx.lifecycle.Lifecycle.State.RESUMED) {
            summary = if (!com.kingzcheung.xime.stats.TypingStats.isEnabled(context)) null
                else withContext(Dispatchers.IO) { com.kingzcheung.xime.stats.TypingStats.snapshot(context) }
        }
    }
    val stats = summary ?: return
    val today = com.kingzcheung.xime.stats.TypingStats.today()
    androidx.compose.material3.TextButton(onClick = onClick) {
        Text("今天 ${com.kingzcheung.xime.stats.TypingStatsText.count(stats.chars(today))} 字",
            style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.primary, maxLines = 1)
    }
}

@Composable
private fun ZimeM3HeroCard(
    imeActive: Boolean,
    themeName: String,
) {
    val cs = MaterialTheme.colorScheme
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .background(cs.surfaceContainerLow)
            .border(1.dp, cs.outlineVariant.copy(alpha = 0.7f), RoundedCornerShape(12.dp))
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Image(
                painter = painterResource(R.drawable.zime_facet),
                contentDescription = "ZIME",
                contentScale = androidx.compose.ui.layout.ContentScale.Crop,
                modifier = Modifier.size(44.dp).clip(RoundedCornerShape(10.dp)),
            )
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text(
                        "ZIME",
                        style = MaterialTheme.typography.titleMedium.copy(fontFamily = androidx.compose.ui.text.font.FontFamily.Monospace),
                        fontWeight = FontWeight.Bold,
                        color = cs.onSurface,
                    )
                    Text(
                        "RHEINMETALL // ANDROID",
                        style = MaterialTheme.typography.labelSmall.copy(fontFamily = androidx.compose.ui.text.font.FontFamily.Monospace),
                        color = cs.primary,
                    )
                }
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    androidx.compose.foundation.layout.Box(
                        Modifier.size(7.dp).clip(CircleShape)
                            .background(if (imeActive) Color(0xFF1E8E3E) else cs.error)
                    )
                    Text(
                        if (imeActive) "已启用 · 当前主题：$themeName" else "尚未设为默认输入法",
                        style = MaterialTheme.typography.bodySmall,
                        color = cs.onSurfaceVariant,
                    )
                }
            }
        }
    }
}
