package com.kingzcheung.xime.ui.settings

import android.content.SharedPreferences
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.QrCodeScanner
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Devices
import androidx.compose.material.icons.rounded.ErrorOutline
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Sync
import androidx.compose.material.icons.rounded.Wifi
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.LifecycleStartEffect
import com.kingzcheung.xime.clipboard.sync.WindowsDevices
import com.kingzcheung.xime.clipboard.sync.WindowsPairingConfirmation
import com.kingzcheung.xime.clipboard.sync.WindowsPeer
import com.kingzcheung.xime.settings.LanUserDbSync
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.ui.i18n.Text
import kotlinx.coroutines.launch

@Composable
fun WindowsDevicesPanel() {
    val context = LocalContext.current
    val devices by WindowsDevices.nearby.collectAsState()
    val status by WindowsDevices.status.collectAsState()
    val paired by WindowsDevices.paired.collectAsState()
    val saved by WindowsDevices.saved.collectAsState()
    val reachable by WindowsDevices.reachable.collectAsState()
    val failureHint by WindowsDevices.failureHint.collectAsState()
    val confirmation by WindowsDevices.confirmation.collectAsState()

    var scanning by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var imageSyncMessage by remember { mutableStateOf<String?>(null) }
    var imageBusy by remember { mutableStateOf(false) }
    var endpointVersion by remember { mutableIntStateOf(0) }

    val userDbSyncStatus by LanUserDbSync.status.collectAsState()
    val userDbSyncing by LanUserDbSync.syncing.collectAsState()
    val lastSyncOk by LanUserDbSync.lastSyncOk.collectAsState()
    val connState by LanUserDbSync.connectionState.collectAsState()

    val lanEndpoint = remember(endpointVersion, userDbSyncStatus) {
        LanUserDbSync.configuredEndpoint(context)
    }
    val scope = rememberCoroutineScope()
    val imagePicker = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri ->
        if (uri != null) {
            imageBusy = true
            imageSyncMessage = "正在压缩并发送图片到电脑剪贴板…"
            scope.launch {
                val res = com.kingzcheung.xime.settings.LanClipboardImageSync.pushImageToMac(context, uri)
                imageBusy = false
                imageSyncMessage = res.fold(onSuccess = { it }, onFailure = { "发图失败：${it.message}" })
            }
        }
    }

    fun isEnabled() = SettingsPreferences.isClipboardSyncEnabled(context) &&
        SettingsPreferences.getClipboardSyncPluginId(context) == WindowsDevices.ID
    var enabled by remember { mutableStateOf(isEnabled()) }

    LaunchedEffect(endpointVersion) {
        LanUserDbSync.probeConnection(context)
    }

    LifecycleStartEffect(context) {
        WindowsDevices.initialize(context)
        WindowsDevices.enterSettings()
        onStopOrDispose { WindowsDevices.leaveSettings() }
    }
    DisposableEffect(context) {
        val prefs = SettingsPreferences.getPrefsPublic(context)
        val listener = SharedPreferences.OnSharedPreferenceChangeListener { _, _ -> enabled = isEnabled() }
        prefs.registerOnSharedPreferenceChangeListener(listener)
        onDispose { prefs.unregisterOnSharedPreferenceChangeListener(listener) }
    }

    if (scanning) WindowsPairingScanner(onDismiss = { scanning = false }) { code ->
        scanning = false; error = null
        val lan = com.kingzcheung.xime.clipboard.sync.PairingQrDecoder.parseLanSync(code)
        if (lan != null) {
            scope.launch(kotlinx.coroutines.Dispatchers.IO) {
                val outcome = runCatching {
                    val pluginId = "com.zime.plugin.windows_clipboard"
                    val app = context.applicationContext as android.app.Application
                    val configStore = com.kingzcheung.xime.plugin.PluginConfigStoreImpl(app, pluginId)
                    configStore.set("serverUrl", lan.serverUrl)
                    configStore.set("pairingCode", lan.pairingCode)
                    com.kingzcheung.xime.plugin.core.lua.ws.NetworkPolicy.extractHttpHost(lan.serverUrl)?.let { host ->
                        SettingsPreferences.authorizePluginHost(context, pluginId, host)
                    }
                    SettingsPreferences.setClipboardSyncPluginId(context, pluginId)
                    SettingsPreferences.setPluginEnabled(context, pluginId, true)
                    com.kingzcheung.xime.plugin.core.runtime.PluginManager.launchPlugin(pluginId)
                    SettingsPreferences.setClipboardSyncEnabled(context, true)
                    lan.serverUrl
                }
                kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.Main) {
                    outcome.onSuccess {
                        endpointVersion++
                        scope.launch { LanUserDbSync.syncNow(context) }
                    }.onFailure { ex ->
                        error = "扫码配对失败：${ex.message ?: "未知错误"}"
                    }
                }
            }
        } else if (code.startsWith("zime://relay?")) {
            com.kingzcheung.xime.clipboard.sync.ClipboardRelayChannel.scannedCode.value = code
        } else {
            WindowsDevices.pairQr(code)
        }
    }

    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
        // 1. 顶部实时连接状态主卡片（醒目视觉反馈）
        SyncHeroStatusCard(
            endpointUrl = lanEndpoint?.first,
            connState = connState,
            syncing = userDbSyncing || imageBusy,
            syncStatusMessage = LanUserDbSync.statusWithAsrCompatibility(context, imageSyncMessage ?: userDbSyncStatus),
            lastSyncOk = lastSyncOk,
            errorMessage = error,
            onSyncNow = {
                error = null
                imageSyncMessage = null
                scope.launch { LanUserDbSync.syncNow(context) }
            },
            onProbe = {
                error = null
                scope.launch { LanUserDbSync.probeConnection(context) }
            },
            onScan = {
                WindowsDevices.cancelPairing()
                error = null
                scanning = true
            },
            onPushImage = {
                error = null
                imagePicker.launch("image/*")
            },
            onPullImage = {
                error = null
                imageBusy = true
                imageSyncMessage = "正在从电脑剪贴板拉取图片…"
                scope.launch {
                    val res = com.kingzcheung.xime.settings.LanClipboardImageSync.pullImageFromMac(context)
                    imageBusy = false
                    imageSyncMessage = res.fold(onSuccess = { it }, onFailure = { "拉取失败：${it.message}" })
                }
            },
        )

        // 1.5 多端节点角色卡片（根服务器 / 跟随节点 + N 端独立快照状态）
        SyncNodeRoleCard(syncStatusTrigger = userDbSyncStatus)

        // 1.8 内置 LocalSend v2.1 局域网快传（兼容官方 LocalSend）
        LocalSendPanel()

        // 2. 传统局域网配对确认 / 已保存设备（仅在有相关状态或设备时展示，避免界面杂乱）
        if (paired != null || confirmation != null || devices.isNotEmpty() || (lanEndpoint == null && failureHint != null)) {
            WindowsDevicesPanelContent(
                status = status,
                paired = paired,
                devices = devices,
                enabled = enabled,
                confirmation = confirmation,
                error = null,
                onScan = { WindowsDevices.cancelPairing(); error = null; scanning = true },
                onRetry = { error = null; WindowsDevices.retryDiscovery() },
                onConnect = { error = null; WindowsDevices.requestNearby(it) },
                onForget = { WindowsDevices.forget(it) },
                onEnabled = {
                    if (it) SettingsPreferences.setClipboardSyncPluginId(context, WindowsDevices.ID)
                    SettingsPreferences.setClipboardSyncEnabled(context, it)
                    enabled = it
                },
                onConfirm = { requestId ->
                    error = null
                    runCatching { WindowsDevices.confirmConnection(requestId) }
                        .onFailure { error = it.message ?: "连接保存失败，请重试" }
                },
                onCancel = { error = null; WindowsDevices.cancelPairing() },
                saved = saved,
                reachable = reachable,
                onUse = { error = null; WindowsDevices.use(it) },
                failureHint = failureHint,
                showScanCard = false,
            )
        }

        DeviceHostPanel()
    }
}

@Composable
private fun SyncNodeRoleCard(syncStatusTrigger: String?) {
    val context = LocalContext.current
    val cs = MaterialTheme.colorScheme
    val deviceId = remember { LanUserDbSync.deviceId(context) }
    var isHub by remember { mutableStateOf(LanUserDbSync.isHub(context)) }
    val lastHubName = remember(syncStatusTrigger, isHub) { LanUserDbSync.lastHubName(context) }
    var peerCount by remember { mutableIntStateOf(0) }

    LaunchedEffect(syncStatusTrigger) {
        peerCount = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
            com.kingzcheung.xime.stats.TypingStats.syncedPeerCount(context)
        }
    }

    val badgeColor = if (isHub) cs.primary else Color(0xFF16A34A)

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(8.dp))
            .background(cs.surfaceContainerLow)
            .border(0.85.dp, cs.outlineVariant.copy(alpha = 0.75f), RoundedCornerShape(8.dp))
            .padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(3.dp),
            ) {
                Text(
                    text = "多端节点角色",
                    style = MaterialTheme.typography.titleSmall,
                    color = cs.onSurface,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 1,
                )
                Text(
                    text = "$deviceId · 已合并 $peerCount 台设备",
                    style = MaterialTheme.typography.labelSmall,
                    fontFamily = FontFamily.Monospace,
                    color = cs.onSurfaceVariant,
                    maxLines = 1,
                )
            }
            Row(
                modifier = Modifier
                    .clip(RoundedCornerShape(4.dp))
                    .background(badgeColor.copy(alpha = 0.12f))
                    .border(0.6.dp, badgeColor.copy(alpha = 0.35f), RoundedCornerShape(4.dp))
                    .padding(horizontal = 8.dp, vertical = 4.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(5.dp),
            ) {
                Box(
                    modifier = Modifier
                        .size(6.dp)
                        .clip(RoundedCornerShape(2.dp))
                        .background(badgeColor)
                )
                Text(
                    text = if (isHub) "根服务器" else "跟随节点",
                    style = MaterialTheme.typography.labelSmall,
                    color = badgeColor,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 1,
                    softWrap = false,
                )
            }
        }

        // 莱茵金属精密分段切换轨（单槽双档，无笨重描边按钮）
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(6.dp))
                .background(cs.surfaceContainer)
                .border(0.75.dp, cs.outlineVariant.copy(alpha = 0.7f), RoundedCornerShape(6.dp))
                .padding(3.dp),
            horizontalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            RoleSegmentItem(
                label = "跟随节点",
                selected = !isHub,
                modifier = Modifier.weight(1f),
                onClick = {
                    isHub = false
                    LanUserDbSync.setIsHub(context, false)
                },
            )
            RoleSegmentItem(
                label = "根服务器（主节点）",
                selected = isHub,
                modifier = Modifier.weight(1f),
                onClick = {
                    isHub = true
                    LanUserDbSync.setIsHub(context, true)
                },
            )
        }

        Text(
            text = when {
                isHub -> "本机作为全局配置权威，同步时向所有关联设备下发在线语音 / AI 模型与词库开关。"
                lastHubName.isNotBlank() -> "当前跟随主节点「$lastHubName」，自动同步模型配置，各端词频与统计无冲突合并。"
                else -> "自动采纳根服务器的模型与词库配置；各设备独立保存快照，词频与统计无冲突累加。"
            },
            style = MaterialTheme.typography.bodySmall,
            color = cs.onSurfaceVariant,
        )
    }
}

@Composable
private fun RoleSegmentItem(
    label: String,
    selected: Boolean,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) {
    val cs = MaterialTheme.colorScheme
    Box(
        modifier = modifier
            .height(36.dp)
            .clip(RoundedCornerShape(4.dp))
            .background(if (selected) cs.primary else Color.Transparent)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelMedium,
            color = if (selected) cs.onPrimary else cs.onSurfaceVariant,
            fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Medium,
            maxLines = 1,
            softWrap = false,
        )
    }
}

@Composable
private fun SyncHeroStatusCard(
    endpointUrl: String?,
    connState: LanUserDbSync.ConnectionState,
    syncing: Boolean,
    syncStatusMessage: String?,
    lastSyncOk: Boolean?,
    errorMessage: String?,
    onSyncNow: () -> Unit,
    onProbe: () -> Unit,
    onScan: () -> Unit,
    onPushImage: () -> Unit = {},
    onPullImage: () -> Unit = {},
) {
    val cs = MaterialTheme.colorScheme
    val greenAccent = Color(0xFF2E9E57)
    val amberAccent = Color(0xFFE09F24)

    val (accentColor, badgeLabel, headline, subline) = when {
        syncing -> Quadruple(
            cs.primary,
            "正在同步",
            "正在与电脑双向合并数据…",
            "正在同步剪贴板、词库记忆与输入统计"
        )
        connState == LanUserDbSync.ConnectionState.CHECKING -> Quadruple(
            cs.primary,
            "检测中",
            "正在检测局域网连接…",
            endpointUrl?.removePrefix("http://")?.removePrefix("https://") ?: ""
        )
        connState == LanUserDbSync.ConnectionState.ONLINE -> Quadruple(
            greenAccent,
            "在线 · 已连接",
            "已连接到电脑同步服务",
            "同一 Wi-Fi 下自动同步剪贴板、词库记忆与输入统计"
        )
        connState == LanUserDbSync.ConnectionState.AUTH_ERROR -> Quadruple(
            cs.error,
            "配对码失效",
            "电脑配对码已变更",
            "请在电脑端重新打开二维码并点击下方「扫码重连」"
        )
        endpointUrl != null -> Quadruple(
            amberAccent,
            "已配对 · 未连通",
            "暂未连接到电脑",
            "请确认手机与电脑在同一 Wi-Fi，且电脑 ZIME 同步服务已开启"
        )
        else -> Quadruple(
            cs.outline,
            "未连接",
            "尚未配对电脑设备",
            "打开 Mac 端「ZIME 偏好设置 → 手机同步」，扫码即可一键互联"
        )
    }

    val pulse = rememberInfiniteTransition(label = "syncStatusPulse").animateFloat(
        initialValue = 0.35f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(
            animation = tween(900, easing = FastOutSlowInEasing),
            repeatMode = RepeatMode.Reverse,
        ),
        label = "pulseAlpha",
    )

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(8.dp))
            .background(cs.surfaceContainerLow)
            .border(
                width = if (connState == LanUserDbSync.ConnectionState.ONLINE || syncing) 1.dp else 0.85.dp,
                color = if (connState == LanUserDbSync.ConnectionState.ONLINE || syncing)
                    accentColor.copy(alpha = 0.5f) else cs.outlineVariant.copy(alpha = 0.75f),
                shape = RoundedCornerShape(8.dp),
            )
            .padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        // 状态头部：精密倒角图标板 + 状态标题 + 单行遥测徽章
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Box(
                modifier = Modifier
                    .size(44.dp)
                    .clip(RoundedCornerShape(6.dp))
                    .background(accentColor.copy(alpha = 0.14f))
                    .border(0.7.dp, accentColor.copy(alpha = 0.35f), RoundedCornerShape(6.dp)),
                contentAlignment = Alignment.Center,
            ) {
                if (syncing || connState == LanUserDbSync.ConnectionState.CHECKING) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(24.dp),
                        strokeWidth = 2.5.dp,
                        color = accentColor,
                    )
                } else {
                    val icon = when (connState) {
                        LanUserDbSync.ConnectionState.ONLINE -> Icons.Rounded.Wifi
                        LanUserDbSync.ConnectionState.AUTH_ERROR -> Icons.Rounded.ErrorOutline
                        LanUserDbSync.ConnectionState.OFFLINE -> Icons.Rounded.WifiOff
                        else -> Icons.Rounded.Devices
                    }
                    Icon(
                        imageVector = icon,
                        contentDescription = null,
                        tint = accentColor,
                        modifier = Modifier.size(26.dp),
                    )
                }
            }

            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(4.dp))
                            .background(accentColor.copy(alpha = 0.13f))
                            .border(0.6.dp, accentColor.copy(alpha = 0.32f), RoundedCornerShape(4.dp))
                            .padding(horizontal = 8.dp, vertical = 2.dp),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(5.dp),
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(6.dp)
                                    .clip(RoundedCornerShape(2.dp))
                                    .background(
                                        accentColor.copy(
                                            alpha = if (connState == LanUserDbSync.ConnectionState.ONLINE || syncing) pulse.value else 1f
                                        )
                                    )
                            )
                            Text(
                                text = badgeLabel,
                                style = MaterialTheme.typography.labelSmall,
                                color = accentColor,
                                fontWeight = FontWeight.SemiBold,
                                maxLines = 1,
                                softWrap = false,
                            )
                        }
                    }
                }
                Text(
                    text = headline,
                    style = MaterialTheme.typography.titleMedium,
                    color = cs.onSurface,
                    fontWeight = FontWeight.SemiBold,
                )
            }
        }

        // 实时进度条（同步或检测时显示）
        AnimatedVisibility(
            visible = syncing || connState == LanUserDbSync.ConnectionState.CHECKING,
            enter = fadeIn() + expandVertically(),
            exit = fadeOut() + shrinkVertically(),
        ) {
            LinearProgressIndicator(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(4.dp)
                    .clip(CircleShape),
                color = accentColor,
                trackColor = accentColor.copy(alpha = 0.18f),
            )
        }

        // 说明文字 + 已配对地址胶囊 + 三项同步能力标签
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            if (subline.isNotBlank()) {
                Text(
                    text = subline,
                    style = MaterialTheme.typography.bodySmall,
                    color = cs.onSurfaceVariant,
                )
            }
            if (endpointUrl != null) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(6.dp))
                        .background(cs.surfaceContainer)
                        .border(0.6.dp, cs.outlineVariant.copy(alpha = 0.6f), RoundedCornerShape(6.dp))
                        .padding(horizontal = 10.dp, vertical = 7.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                ) {
                    Text(
                        text = endpointUrl.removePrefix("http://").removePrefix("https://"),
                        style = MaterialTheme.typography.bodySmall.copy(fontFamily = FontFamily.Monospace),
                        color = cs.onSurface,
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        SyncCapabilityChip("剪贴板", connState == LanUserDbSync.ConnectionState.ONLINE, greenAccent)
                        SyncCapabilityChip("词库", connState == LanUserDbSync.ConnectionState.ONLINE, greenAccent)
                        SyncCapabilityChip("统计", connState == LanUserDbSync.ConnectionState.ONLINE, greenAccent)
                    }
                }
            }
        }

        // 同步结果反馈条（绿色成功 / 红色失败）
        val bannerText = errorMessage ?: syncStatusMessage
        val isBannerError = errorMessage != null || lastSyncOk == false
        val isBannerSuccess = errorMessage == null && lastSyncOk == true && !syncing
        AnimatedVisibility(
            visible = !bannerText.isNullOrBlank() && !syncing,
            enter = fadeIn() + expandVertically(),
            exit = fadeOut() + shrinkVertically(),
        ) {
            val bannerBg = when {
                isBannerError -> cs.errorContainer
                isBannerSuccess -> greenAccent.copy(alpha = 0.14f)
                else -> cs.surfaceContainerHigh
            }
            val bannerFg = when {
                isBannerError -> cs.onErrorContainer
                isBannerSuccess -> greenAccent
                else -> cs.onSurfaceVariant
            }
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(12.dp))
                    .background(bannerBg)
                    .padding(horizontal = 12.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Icon(
                    imageVector = if (isBannerError) Icons.Rounded.ErrorOutline else Icons.Rounded.CheckCircle,
                    contentDescription = null,
                    tint = bannerFg,
                    modifier = Modifier.size(18.dp),
                )
                Text(
                    text = bannerText.orEmpty(),
                    style = MaterialTheme.typography.bodySmall,
                    color = bannerFg,
                    modifier = Modifier.weight(1f),
                )
            }
        }

        // 主操作区
        if (endpointUrl != null) {
            Button(
                onClick = onSyncNow,
                enabled = !syncing,
                modifier = Modifier
                    .fillMaxWidth()
                    .height(42.dp),
                shape = RoundedCornerShape(6.dp),
            ) {
                if (syncing) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(16.dp),
                        strokeWidth = 2.dp,
                        color = cs.onPrimary,
                    )
                    Spacer(Modifier.width(8.dp))
                    Text("正在双向合并词库与统计…")
                } else {
                    Icon(Icons.Rounded.Sync, contentDescription = null, modifier = Modifier.size(17.dp))
                    Spacer(Modifier.width(8.dp))
                    Text("立即同步词库与输入统计")
                }
            }
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                OutlinedButton(
                    onClick = onScan,
                    modifier = Modifier
                        .weight(1f)
                        .height(38.dp)
                        .testTag("windows-scan-connect"),
                    shape = RoundedCornerShape(6.dp),
                ) {
                    Icon(Icons.Outlined.QrCodeScanner, contentDescription = null, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(6.dp))
                    Text("扫码重连", maxLines = 1, softWrap = false)
                }
                OutlinedButton(
                    onClick = onProbe,
                    enabled = !syncing && connState != LanUserDbSync.ConnectionState.CHECKING,
                    modifier = Modifier
                        .weight(1f)
                        .height(38.dp),
                    shape = RoundedCornerShape(6.dp),
                ) {
                    Icon(Icons.Rounded.Refresh, contentDescription = null, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(6.dp))
                    Text("检测连接", maxLines = 1, softWrap = false)
                }
            }
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                OutlinedButton(
                    onClick = onPushImage,
                    enabled = !syncing,
                    modifier = Modifier
                        .weight(1f)
                        .height(38.dp),
                    shape = RoundedCornerShape(6.dp),
                ) {
                    Text("发图到电脑", maxLines = 1, softWrap = false)
                }
                OutlinedButton(
                    onClick = onPullImage,
                    enabled = !syncing,
                    modifier = Modifier
                        .weight(1f)
                        .height(38.dp),
                    shape = RoundedCornerShape(6.dp),
                ) {
                    Text("拉取电脑截图", maxLines = 1, softWrap = false)
                }
            }
        } else {
            Button(
                onClick = onScan,
                modifier = Modifier
                    .fillMaxWidth()
                    .height(44.dp)
                    .testTag("windows-scan-connect"),
                shape = RoundedCornerShape(6.dp),
            ) {
                Icon(Icons.Outlined.QrCodeScanner, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text("扫码连接电脑")
            }
        }
    }
}

@Composable
private fun SyncCapabilityChip(label: String, active: Boolean, activeColor: Color) {
    val cs = MaterialTheme.colorScheme
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(4.dp))
            .background(if (active) activeColor.copy(alpha = 0.14f) else cs.surfaceContainerHighest)
            .padding(horizontal = 6.dp, vertical = 2.dp),
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall,
            color = if (active) activeColor else cs.onSurfaceVariant,
            maxLines = 1,
            softWrap = false,
        )
    }
}

private data class Quadruple<A, B, C, D>(val first: A, val second: B, val third: C, val fourth: D)

/**
 * Keep status, saved devices and connection actions distinct; scanning is never gated by pairing
 * state. Several devices can be saved: scanning another adds it instead of replacing the first.
 */
@Composable
internal fun WindowsDevicesPanelContent(
    status: String, paired: WindowsPeer?, devices: List<WindowsPeer>, enabled: Boolean, confirmation: WindowsPairingConfirmation?, error: String?,
    onScan: () -> Unit, onRetry: () -> Unit, onConnect: (WindowsPeer) -> Unit,
    onForget: (WindowsPeer) -> Unit, onEnabled: (Boolean) -> Unit, onConfirm: (Long) -> Unit, onCancel: () -> Unit = {},
    saved: List<WindowsPeer> = listOfNotNull(paired), reachable: Map<String, Boolean> = emptyMap(),
    onUse: (WindowsPeer) -> Unit = {}, failureHint: String? = null,
    showScanCard: Boolean = true,
) {
    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
        if (confirmation != null || error != null || failureHint != null) {
            SettingsSection(title = "局域网配对", content = {
                Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text(status, style = MaterialTheme.typography.titleMedium)
                    if (failureHint != null && (paired == null || reachable[paired.id] != true)) {
                        Text(
                            failureHint,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.testTag("windows-failure-hint"),
                        )
                    }
                    confirmation?.let { pending ->
                        Text("${pending.computerName} · 连接码", style = MaterialTheme.typography.bodyMedium)
                        Text(pending.code, style = MaterialTheme.typography.headlineSmall,
                            modifier = Modifier.testTag("windows-pairing-code"))
                        Text("和电脑上显示的连接码一致再确认。", style = MaterialTheme.typography.bodyMedium)
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                            if (pending.ready) Button(onClick = { onConfirm(pending.requestId) },
                                modifier = Modifier.weight(1f).testTag("windows-confirm-pairing")) { Text("我已核对，连接并同步") }
                            TextButton(onClick = onCancel, modifier = Modifier.testTag("windows-cancel-pairing")) { Text("取消") }
                        }
                    }
                    error?.let { Text(it, color = MaterialTheme.colorScheme.error) }
                }
            })
        }
        if (paired != null) SettingsSection(title = "我的设备", content = {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                saved.forEach { peer ->
                    val active = peer.id == paired.id
                    Row(Modifier.fillMaxWidth().testTag("windows-saved:${peer.id}"),
                        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Column(Modifier.weight(1f)) {
                            Text(peer.name, style = MaterialTheme.typography.titleMedium)
                            Text(when {
                                active && reachable[peer.id] == true -> "正在同步"
                                active -> "当前选用 · 暂未连通"
                                reachable[peer.id] == true -> "可连接"
                                reachable[peer.id] == false -> "不在当前网络"
                                else -> "已记住"
                            }, style = MaterialTheme.typography.bodySmall,
                                color = if (active && reachable[peer.id] == true) MaterialTheme.colorScheme.primary
                                    else MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        if (!active) TextButton(onClick = { onUse(peer) }) { Text("改用") }
                        TextButton(onClick = { onForget(peer) }) { Text("取消配对") }
                    }
                }
                HorizontalDivider()
                Row(Modifier.settingsSearchAnchor("同步剪贴板", bleed = 16.dp, bleedVertical = 6.dp).fillMaxWidth(), verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Column(Modifier.weight(1f)) {
                        Text("同步剪贴板")
                        Text("自动同步复制的文字，暂不同步图片。", style = MaterialTheme.typography.bodySmall)
                    }
                    Switch(checked = enabled, onCheckedChange = onEnabled)
                }
                TextButton(onClick = onRetry) { Text("重新连接") }
            }
        })
        if (showScanCard || devices.isNotEmpty()) {
            val unpaired = devices.filterNot { peer -> saved.any { it.id == peer.id } }
            if (showScanCard || unpaired.isNotEmpty()) {
                SettingsSection(title = if (paired == null) "附近可连接设备" else "添加设备", content = {
                    Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        if (showScanCard) {
                            Button(onClick = onScan, modifier = Modifier.fillMaxWidth().testTag("windows-scan-connect")) {
                                Icon(Icons.Outlined.QrCodeScanner, contentDescription = null)
                                Spacer(Modifier.width(8.dp))
                                Text("扫码连接")
                            }
                        }
                        unpaired.forEach { peer ->
                            OutlinedButton(onClick = { onConnect(peer) }) { Text("连接 ${peer.name}") }
                        }
                        if (paired == null) TextButton(onClick = onRetry) { Text("重新查找附近电脑") }
                    }
                })
            }
        }
    }
}
