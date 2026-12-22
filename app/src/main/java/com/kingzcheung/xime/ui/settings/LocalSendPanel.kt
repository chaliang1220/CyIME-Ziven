package com.kingzcheung.xime.ui.settings

import android.content.ClipboardManager
import android.content.Context
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Devices
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.kingzcheung.xime.localsend.LocalSendPeer
import com.kingzcheung.xime.localsend.LocalSendService
import com.kingzcheung.xime.ui.i18n.Text
import kotlinx.coroutines.launch

@Composable
internal fun LocalSendPanel() {
    val context = LocalContext.current
    val cs = MaterialTheme.colorScheme
    val scope = rememberCoroutineScope()

    val isRunning by LocalSendService.isRunning.collectAsState()
    val status by LocalSendService.status.collectAsState()
    val peers by LocalSendService.peers.collectAsState()
    val lastEvent by LocalSendService.lastEvent.collectAsState()

    var pendingTarget by remember { mutableStateOf<LocalSendPeer?>(null) }
    var feedback by remember { mutableStateOf<String?>(null) }
    var sending by remember { mutableStateOf(false) }

    val filePicker = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri ->
        val peer = pendingTarget
        pendingTarget = null
        if (uri != null && peer != null) {
            sending = true
            feedback = "正在发送文件至 ${peer.alias}…"
            scope.launch {
                val res = LocalSendService.sendUri(context, peer, uri)
                sending = false
                feedback = res.fold(onSuccess = { it }, onFailure = { "发送失败：${it.message}" })
            }
        }
    }

    LaunchedEffect(Unit) {
        LocalSendService.start(context)
    }

    val accent = if (isRunning) Color(0xFF16A34A) else cs.outline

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
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(
                    text = "LocalSend 局域网快传",
                    style = MaterialTheme.typography.titleSmall,
                    color = cs.onSurface,
                    fontWeight = FontWeight.SemiBold,
                )
                Text(
                    text = status,
                    style = MaterialTheme.typography.labelSmall,
                    fontFamily = FontFamily.Monospace,
                    color = cs.onSurfaceVariant,
                    maxLines = 1,
                )
            }
            OutlinedButton(
                onClick = {
                    feedback = "正在扫描局域网 LocalSend 设备…"
                    LocalSendService.scanNearby(context)
                },
                modifier = Modifier.height(34.dp),
                shape = RoundedCornerShape(6.dp),
                contentPadding = PaddingValues(horizontal = 10.dp, vertical = 0.dp),
            ) {
                Icon(Icons.Rounded.Refresh, contentDescription = null, modifier = Modifier.size(15.dp))
                Spacer(Modifier.width(4.dp))
                Text("扫描", style = MaterialTheme.typography.labelMedium, maxLines = 1, softWrap = false)
            }
        }

        if (peers.isEmpty()) {
            Text(
                text = "已开启 LocalSend v2.1 组播广播（${LocalSendService.alias()}）。官方 LocalSend（Windows / macOS / iOS / Android）可直接发现本机；收到文本自动写剪贴板，文件存至 Download/ZIME。",
                style = MaterialTheme.typography.bodySmall,
                color = cs.onSurfaceVariant,
            )
        } else {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                peers.forEach { peer ->
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(6.dp))
                            .background(cs.surfaceContainer)
                            .border(0.6.dp, cs.outlineVariant.copy(alpha = 0.65f), RoundedCornerShape(6.dp))
                            .padding(10.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Icon(
                                Icons.Rounded.Devices,
                                contentDescription = null,
                                tint = cs.primary,
                                modifier = Modifier.size(18.dp),
                            )
                            Column(Modifier.weight(1f)) {
                                Text(
                                    text = peer.alias,
                                    style = MaterialTheme.typography.bodyMedium,
                                    fontWeight = FontWeight.SemiBold,
                                    color = cs.onSurface,
                                    maxLines = 1,
                                )
                                Text(
                                    text = "${peer.ip}:${peer.port} · ${peer.protocolName.uppercase()}",
                                    style = MaterialTheme.typography.labelSmall,
                                    fontFamily = FontFamily.Monospace,
                                    color = cs.onSurfaceVariant,
                                    maxLines = 1,
                                )
                            }
                        }
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            OutlinedButton(
                                onClick = {
                                    val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
                                    val clipText = cm?.primaryClip?.getItemAt(0)?.coerceToText(context)?.toString().orEmpty()
                                    if (clipText.isBlank()) {
                                        feedback = "当前剪贴板没有文本内容"
                                    } else {
                                        sending = true
                                        feedback = "正在发送剪贴板文本至 ${peer.alias}…"
                                        scope.launch {
                                            val res = LocalSendService.sendText(context, peer, clipText)
                                            sending = false
                                            feedback = res.fold(onSuccess = { it }, onFailure = { "发送失败：${it.message}" })
                                        }
                                    }
                                },
                                enabled = !sending,
                                modifier = Modifier.weight(1f).height(34.dp),
                                shape = RoundedCornerShape(6.dp),
                                contentPadding = PaddingValues(horizontal = 8.dp, vertical = 0.dp),
                            ) {
                                Text("发剪贴板", style = MaterialTheme.typography.labelMedium, maxLines = 1, softWrap = false)
                            }
                            Button(
                                onClick = {
                                    pendingTarget = peer
                                    filePicker.launch("*/*")
                                },
                                enabled = !sending,
                                modifier = Modifier.weight(1f).height(34.dp),
                                shape = RoundedCornerShape(6.dp),
                                contentPadding = PaddingValues(horizontal = 8.dp, vertical = 0.dp),
                            ) {
                                Text("发文件/图", style = MaterialTheme.typography.labelMedium, maxLines = 1, softWrap = false)
                            }
                        }
                    }
                }
            }
        }

        val banner = feedback ?: lastEvent
        if (!banner.isNullOrBlank()) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(6.dp))
                    .background(accent.copy(alpha = 0.10f))
                    .padding(horizontal = 10.dp, vertical = 7.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = banner,
                    style = MaterialTheme.typography.labelSmall,
                    color = cs.onSurface,
                )
            }
        }
    }
}
