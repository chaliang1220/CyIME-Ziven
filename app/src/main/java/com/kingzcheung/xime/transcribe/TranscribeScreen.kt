package com.kingzcheung.xime.transcribe

import android.Manifest
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.GenericShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.DeleteOutline
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material.icons.twotone.AudioFile
import androidx.compose.material.icons.twotone.AutoAwesome
import androidx.compose.material.icons.twotone.Download
import androidx.compose.material.icons.twotone.FileDownload
import androidx.compose.material.icons.twotone.GraphicEq
import androidx.compose.material.icons.twotone.Mic
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Slider
import androidx.compose.material3.Surface
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import com.kingzcheung.xime.model.ModelDownloadState
import com.kingzcheung.xime.model.ModelManager
import com.kingzcheung.xime.speech.AsrModelManager
import com.kingzcheung.xime.speech.SpeechModelCatalog
import com.kingzcheung.xime.ui.i18n.Text
import com.kingzcheung.xime.ui.i18n.UiToast
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun TranscribeScreen(
    initialTaskId: String? = null,
    onBack: () -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val downloads by ModelManager.downloadStates.collectAsState()
    val installedRev by ModelManager.installedRevision.collectAsState()

    var tasks by remember { mutableStateOf<List<TranscribeTask>>(emptyList()) }
    var selectedTaskId by remember(initialTaskId) { mutableStateOf(initialTaskId) }
    var senseReady by remember { mutableStateOf(false) }
    var paraReady by remember { mutableStateOf(false) }
    var qwenReady by remember { mutableStateOf(false) }

    var editingSegment by remember { mutableStateOf<TranscribeSegment?>(null) }
    var editingText by remember { mutableStateOf("") }
    var pendingExportContent by remember { mutableStateOf<String?>(null) }
    var deleteConfirmTask by remember { mutableStateOf<TranscribeTask?>(null) }

    LaunchedEffect(installedRev, downloads) {
        withContext(Dispatchers.IO) {
            val mgr = AsrModelManager(context)
            senseReady = mgr.senseVoiceDir() != null
            paraReady = mgr.paraformerDir() != null
            qwenReady = mgr.isQwen3Ready()
        }
    }

    // 轮询本地任务文件刷新（在录音、初稿或深度精修进行中时 450 ms 刷新，静止时 2 s 刷新）
    LaunchedEffect(selectedTaskId) {
        while (true) {
            val loaded = withContext(Dispatchers.IO) { TranscribeStore.listTasks(context) }
            tasks = loaded
            if (selectedTaskId == null && initialTaskId != null && loaded.any { it.id == initialTaskId }) {
                selectedTaskId = initialTaskId
            }
            val activeRunning = loaded.any {
                it.phase == TaskPhase.RECORDING ||
                    it.phase == TaskPhase.DECODING ||
                    it.phase == TaskPhase.DRAFTING ||
                    it.phase == TaskPhase.REFINING ||
                    it.phase == TaskPhase.PAUSED_BY_KEYBOARD
            }
            delay(if (activeRunning) 450L else 1_800L)
        }
    }

    val selectedTask = remember(tasks, selectedTaskId) {
        selectedTaskId?.let { id -> tasks.firstOrNull { it.id == id } }
    }

    val filePicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) {
            runCatching {
                context.contentResolver.takePersistableUriPermission(
                    uri,
                    android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION,
                )
            }
            val name = resolveDisplayName(context, uri)
            selectedTaskId = TranscribeEngineService.startFileImport(context, uri, name)
        }
    }

    val micPermissionLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) {
            selectedTaskId = TranscribeEngineService.startLiveRecording(context)
        } else {
            UiToast.makeText(context, "需要麦克风权限才能开始现场录音", Toast.LENGTH_SHORT).show()
        }
    }

    val exportDocLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("text/plain"),
    ) { uri ->
        val content = pendingExportContent
        pendingExportContent = null
        if (uri != null && content != null) {
            scope.launch(Dispatchers.IO) {
                val ok = runCatching {
                    context.contentResolver.openOutputStream(uri)?.use { out ->
                        out.write(content.toByteArray(Charsets.UTF_8))
                    } != null
                }.getOrDefault(false)
                withContext(Dispatchers.Main) {
                    UiToast.makeText(context, if (ok) "导出成功" else "导出失败", Toast.LENGTH_SHORT).show()
                }
            }
        }
    }

    fun startRecordingWithCheck() {
        if (!paraReady && !senseReady && !qwenReady) {
            UiToast.makeText(context, "请先下载至少一个本地语音模型", Toast.LENGTH_SHORT).show()
            return
        }
        val granted = ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        if (granted) {
            selectedTaskId = TranscribeEngineService.startLiveRecording(context)
        } else {
            micPermissionLauncher.launch(Manifest.permission.RECORD_AUDIO)
        }
    }

    fun startImportWithCheck() {
        if (!senseReady && !qwenReady) {
            UiToast.makeText(context, "请先下载 SenseVoice 或 Qwen3-ASR 0.6B 模型", Toast.LENGTH_SHORT).show()
            return
        }
        filePicker.launch(arrayOf("audio/*", "video/*"))
    }

    val palette = rememberTranscribePalette()
    TranscribeBackdrop(palette = palette) {
        Scaffold(
            containerColor = Color.Transparent,
            topBar = {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .statusBarsPadding()
                        .padding(start = 4.dp, end = 12.dp, top = 6.dp, bottom = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    IconButton(
                        onClick = {
                            if (selectedTask != null) selectedTaskId = null else onBack()
                        },
                    ) {
                        Icon(
                            Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = "返回",
                            tint = palette.ink,
                        )
                    }
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = selectedTask?.title ?: "录音转文字",
                            color = palette.ink,
                            fontSize = 20.sp,
                            fontWeight = FontWeight.ExtraBold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        Spacer(Modifier.height(2.dp))
                        Text(
                            text = if (selectedTask == null) "ZIME // TRANSCRIBE" else "ZIME // TRANSCRIBE DETAIL",
                            color = palette.primary,
                            fontSize = 9.5.sp,
                            fontWeight = FontWeight.Bold,
                            fontFamily = FontFamily.Monospace,
                            letterSpacing = 1.3.sp,
                            maxLines = 1,
                        )
                    }
                    if (selectedTask != null) {
                        IconButton(
                            onClick = { copyFullText(context, selectedTask) },
                            enabled = selectedTask.segments.any { it.text.isNotBlank() },
                        ) {
                            Icon(
                                Icons.Default.ContentCopy,
                                contentDescription = "复制全文",
                                tint = palette.ink,
                            )
                        }
                    }
                }
            },
        ) { padding ->
            if (selectedTask == null) {
                TranscribeHomeContent(
                    modifier = Modifier.fillMaxSize().padding(padding),
                    palette = palette,
                    tasks = tasks,
                    paraReady = paraReady,
                    senseReady = senseReady,
                    qwenReady = qwenReady,
                    qwenDownloadState = downloads[SpeechModelCatalog.QWEN3_ASR_06B],
                    senseDownloadState = downloads[SpeechModelCatalog.SENSEVOICE],
                    onStartRecord = ::startRecordingWithCheck,
                    onImportFile = ::startImportWithCheck,
                    onDownloadModel = { id ->
                        ModelManager.getModel(id)?.let { ModelManager.downloadModelInBackground(context, it) }
                    },
                    onOpenTask = { selectedTaskId = it.id },
                    onRequestDelete = { deleteConfirmTask = it },
                )
            } else {
                TranscribeDetailContent(
                    modifier = Modifier.fillMaxSize().padding(padding),
                    palette = palette,
                    task = selectedTask,
                    qwenReady = qwenReady,
                    qwenDownloadState = downloads[SpeechModelCatalog.QWEN3_ASR_06B],
                    onStopRecording = { TranscribeEngineService.stopLiveRecording(context, selectedTask.id) },
                    onDownloadQwen = {
                        ModelManager.getModel(SpeechModelCatalog.QWEN3_ASR_06B)?.let {
                            ModelManager.downloadModelInBackground(context, it)
                        }
                    },
                    onEditSegment = { seg ->
                        editingSegment = seg
                        editingText = seg.text
                    },
                    onCopyAll = { copyFullText(context, selectedTask) },
                    onExportTxt = {
                        pendingExportContent = TranscribeStore.formatTxt(selectedTask)
                        exportDocLauncher.launch("${selectedTask.title}.txt")
                    },
                    onExportSrt = {
                        pendingExportContent = TranscribeStore.formatSrt(selectedTask)
                        exportDocLauncher.launch("${selectedTask.title}.srt")
                    },
                )
            }
        }
    }

    val segToEdit = editingSegment
    if (segToEdit != null && selectedTask != null) {
        AlertDialog(
            onDismissRequest = { editingSegment = null },
            title = { Text("编辑段落 [${TranscribeStore.formatTimestamp(segToEdit.startMs)}]") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = editingText,
                        onValueChange = { editingText = it },
                        modifier = Modifier.fillMaxWidth(),
                        minLines = 3,
                        maxLines = 8,
                    )
                    Text(
                        "手动修改后的段落会锁定为「已编辑」，后台 Qwen3-ASR 精修不会覆盖你的修改。",
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        val taskId = selectedTask.id
                        val idx = segToEdit.index
                        val updatedText = editingText
                        editingSegment = null
                        scope.launch(Dispatchers.IO) {
                            TranscribeStore.updateSegmentText(context, taskId, idx, updatedText)
                            val refreshed = TranscribeStore.listTasks(context)
                            withContext(Dispatchers.Main) { tasks = refreshed }
                        }
                    },
                ) { Text("保存") }
            },
            dismissButton = {
                TextButton(onClick = { editingSegment = null }) { Text("取消") }
            },
        )
    }

    val taskToDelete = deleteConfirmTask
    if (taskToDelete != null) {
        AlertDialog(
            onDismissRequest = { deleteConfirmTask = null },
            title = { Text("删除转写记录？") },
            text = { Text("将从本机删除「${taskToDelete.title}」的转写文字与缓存音频。") },
            confirmButton = {
                TextButton(
                    onClick = {
                        val id = taskToDelete.id
                        deleteConfirmTask = null
                        // 先让服务停下这个任务，否则正在跑的录音或精修会把刚删的记录再写回来。
                        TranscribeEngineService.cancelTask(context, id)
                        scope.launch(Dispatchers.IO) {
                            TranscribeStore.deleteTask(context, id)
                            val refreshed = TranscribeStore.listTasks(context)
                            withContext(Dispatchers.Main) {
                                tasks = refreshed
                                if (selectedTaskId == id) selectedTaskId = null
                            }
                        }
                    },
                ) { Text("删除", color = MaterialTheme.colorScheme.error) }
            },
            dismissButton = {
                TextButton(onClick = { deleteConfirmTask = null }) { Text("取消") }
            },
        )
    }
}

@Composable
private fun TranscribeHomeContent(
    modifier: Modifier,
    palette: TranscribePalette,
    tasks: List<TranscribeTask>,
    paraReady: Boolean,
    senseReady: Boolean,
    qwenReady: Boolean,
    qwenDownloadState: ModelDownloadState?,
    senseDownloadState: ModelDownloadState?,
    onStartRecord: () -> Unit,
    onImportFile: () -> Unit,
    onDownloadModel: (String) -> Unit,
    onOpenTask: (TranscribeTask) -> Unit,
    onRequestDelete: (TranscribeTask) -> Unit,
) {
    LazyColumn(
        modifier = modifier.padding(horizontal = 16.dp),
        contentPadding = PaddingValues(top = 6.dp, bottom = 28.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        item {
            Text(
                text = if (qwenReady) "先出初稿，再用 Qwen3-ASR 0.6B 精修 · 全程本机离线处理"
                else "SenseVoice 初稿（下载 Qwen3-ASR 0.6B 后错字更少）",
                color = palette.muted,
                fontSize = 12.sp,
                modifier = Modifier.padding(horizontal = 2.dp),
            )
        }

        item {
            Row(
                modifier = Modifier.fillMaxWidth().height(IntrinsicSize.Min),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                TranscribeActionHeroCard(
                    modifier = Modifier.weight(1f).fillMaxHeight().testTag("transcribe-start-record"),
                    palette = palette,
                    icon = Icons.TwoTone.Mic,
                    title = "开始录音",
                    subtitle = "边录边转写，停顿自动修正",
                    modelCaption = buildString {
                        if (paraReady) append("Paraformer → ")
                        append("SenseVoice")
                        if (qwenReady) append(" → Qwen3-ASR")
                    },
                    emphasized = true,
                    onClick = onStartRecord,
                )
                TranscribeActionHeroCard(
                    modifier = Modifier.weight(1f).fillMaxHeight().testTag("transcribe-import-file"),
                    palette = palette,
                    icon = Icons.TwoTone.AudioFile,
                    title = "导入音视频",
                    subtitle = "音频、视频文件转成文字",
                    modelCaption = if (qwenReady) "SenseVoice → Qwen3-ASR" else "SenseVoice · 可加装 Qwen3",
                    emphasized = false,
                    onClick = onImportFile,
                )
            }
        }

        if (!senseReady || !qwenReady) {
            item {
                ModelReadinessBanner(
                    palette = palette,
                    senseReady = senseReady,
                    qwenReady = qwenReady,
                    senseDownloadState = senseDownloadState,
                    qwenDownloadState = qwenDownloadState,
                    onDownloadModel = onDownloadModel,
                )
            }
        }

        if (tasks.isEmpty()) {
            item {
                TranscribeSectionCard(
                    palette = palette,
                    title = "最近转写",
                    code = "MODULE // HISTORY",
                    trailingText = "全程本机离线 · 不上传录音",
                ) {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(vertical = 12.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Box(
                            modifier = Modifier
                                .size(44.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(palette.primary.copy(alpha = 0.10f)),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(
                                Icons.TwoTone.GraphicEq,
                                contentDescription = null,
                                tint = palette.primary,
                                modifier = Modifier.size(26.dp),
                            )
                        }
                        Text(
                            "还没有转写记录",
                            color = palette.ink,
                            fontSize = 15.sp,
                            fontWeight = FontWeight.SemiBold,
                        )
                        Text(
                            "点击上方「开始录音」记录课堂/会议，或「导入音视频」转写本地 MP3、M4A、WAV、MP4 文件。",
                            color = palette.muted,
                            fontSize = 12.5.sp,
                            lineHeight = 18.sp,
                            textAlign = TextAlign.Center,
                        )
                    }
                }
            }
        } else {
            item {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(top = 2.dp, start = 2.dp, end = 2.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        text = "最近转写",
                        color = palette.ink,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Bold,
                    )
                    Spacer(Modifier.weight(1f))
                    Text(
                        text = "全程本机离线处理 · 不上传录音",
                        color = palette.muted,
                        fontSize = 11.5.sp,
                    )
                }
            }
            items(tasks, key = { it.id }) { task ->
                TranscribeTaskSummaryCard(
                    palette = palette,
                    task = task,
                    onClick = { onOpenTask(task) },
                    onDelete = { onRequestDelete(task) },
                )
            }
        }
    }
}

@Composable
private fun TranscribeActionHeroCard(
    modifier: Modifier,
    palette: TranscribePalette,
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    subtitle: String,
    modelCaption: String,
    emphasized: Boolean,
    onClick: () -> Unit,
) {
    val topColor = if (emphasized) palette.primarySoftTop else palette.panelTop
    val bottomColor = if (emphasized) palette.primarySoftBottom else palette.panelBottom
    val borderColor = if (emphasized) palette.primary.copy(alpha = 0.55f) else palette.border
    val accentColor = if (emphasized) palette.primary else palette.border
    TranscribeChamferBox(
        modifier = modifier,
        topColor = topColor,
        bottomColor = bottomColor,
        borderColor = borderColor,
        highlightColor = palette.panelHighlight,
        accentColor = accentColor,
        onClick = onClick,
    ) {
        Column(
            modifier = Modifier.fillMaxSize().padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Box(
                modifier = Modifier
                    .size(40.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .background(
                        if (emphasized) palette.primary.copy(alpha = 0.16f)
                        else palette.well,
                    ),
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    imageVector = icon,
                    contentDescription = null,
                    tint = if (emphasized) palette.primary else palette.ink,
                    modifier = Modifier.size(21.dp),
                )
            }
            Spacer(Modifier.height(4.dp))
            Text(
                title,
                color = palette.ink,
                fontSize = 16.sp,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            Text(
                subtitle,
                color = palette.muted,
                fontSize = 12.sp,
                lineHeight = 17.sp,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
            Spacer(Modifier.weight(1f, fill = true))
            Text(
                modelCaption,
                color = if (emphasized) palette.primary else palette.muted,
                fontSize = 11.sp,
                fontWeight = if (emphasized) FontWeight.SemiBold else FontWeight.Medium,
                lineHeight = 15.sp,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

@Composable
private fun ModelReadinessBanner(
    palette: TranscribePalette,
    senseReady: Boolean,
    qwenReady: Boolean,
    senseDownloadState: ModelDownloadState?,
    qwenDownloadState: ModelDownloadState?,
    onDownloadModel: (String) -> Unit,
) {
    TranscribeSectionCard(
        palette = palette,
        title = "离线语音模型",
        code = "MODULE // MODELS",
    ) {
        Column(
            modifier = Modifier.fillMaxWidth(),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            if (!senseReady) {
                SingleModelDownloadBar(
                    palette = palette,
                    title = "初稿模型还没下载",
                    modelSmall = "SenseVoice · 中英日粤韩 · 228\u00A0MB",
                    state = senseDownloadState,
                    onDownload = { onDownloadModel(SpeechModelCatalog.SENSEVOICE) },
                )
            }
            if (!senseReady && !qwenReady) {
                HorizontalDivider(color = palette.border.copy(alpha = 0.45f))
            }
            if (!qwenReady) {
                SingleModelDownloadBar(
                    palette = palette,
                    title = "精修模型（推荐）",
                    modelSmall = "Qwen3-ASR 0.6B · 再听一遍改错字 · 838\u00A0MB",
                    state = qwenDownloadState,
                    onDownload = { onDownloadModel(SpeechModelCatalog.QWEN3_ASR_06B) },
                )
            }
        }
    }
}

@Composable
private fun SingleModelDownloadBar(
    palette: TranscribePalette,
    title: String,
    modelSmall: String,
    state: ModelDownloadState?,
    onDownload: () -> Unit,
) {
    val progress = (state as? ModelDownloadState.Downloading)?.progress?.coerceIn(0f, 1f)
    val error = (state as? ModelDownloadState.Error)?.message
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            modifier = Modifier
                .size(36.dp)
                .clip(RoundedCornerShape(9.dp))
                .background(palette.primary.copy(alpha = 0.10f)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                Icons.TwoTone.AutoAwesome,
                contentDescription = null,
                tint = palette.primary,
                modifier = Modifier.size(19.dp),
            )
        }
        Column(
            modifier = Modifier.weight(1f).padding(horizontal = 12.dp),
            verticalArrangement = Arrangement.spacedBy(3.dp),
        ) {
            Text(title, color = palette.ink, fontSize = 14.5.sp, fontWeight = FontWeight.SemiBold)
            Text(modelSmall, color = palette.muted, fontSize = 11.5.sp, lineHeight = 16.sp)
            if (error != null) {
                Text(error, color = MaterialTheme.colorScheme.error, fontSize = 11.sp)
            }
        }
        if (progress != null) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                CircularProgressIndicator(
                    progress = { progress },
                    modifier = Modifier.size(20.dp),
                    strokeWidth = 2.dp,
                    color = palette.primary,
                )
                Text(
                    "${(progress * 100).toInt()}%",
                    color = palette.primary,
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.SemiBold,
                    fontFamily = FontFamily.Monospace,
                )
            }
        } else {
            FilledTonalButton(
                onClick = onDownload,
                shape = RoundedCornerShape(4.dp),
                colors = ButtonDefaults.filledTonalButtonColors(
                    containerColor = palette.primary.copy(alpha = 0.12f),
                    contentColor = palette.primary,
                ),
                contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp),
            ) {
                Icon(Icons.TwoTone.Download, contentDescription = null, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(4.dp))
                Text(
                    if (error != null) "重试" else "下载",
                    fontSize = 12.5.sp,
                    fontWeight = FontWeight.SemiBold,
                )
            }
        }
    }
}

@Composable
private fun TranscribeTaskSummaryCard(
    palette: TranscribePalette,
    task: TranscribeTask,
    onClick: () -> Unit,
    onDelete: () -> Unit,
) {
    TranscribeChamferBox(
        modifier = Modifier.fillMaxWidth(),
        topColor = palette.panelTop,
        bottomColor = palette.panelBottom,
        borderColor = palette.border,
        highlightColor = palette.panelHighlight,
        accentColor = palette.primary,
        onClick = onClick,
    ) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = task.title,
                    color = palette.ink,
                    fontSize = 15.sp,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f),
                )
                PhaseStatusChip(task, palette)
                IconButton(onClick = onDelete, modifier = Modifier.size(32.dp)) {
                    Icon(
                        Icons.Default.DeleteOutline,
                        contentDescription = "删除",
                        tint = palette.muted,
                        modifier = Modifier.size(18.dp),
                    )
                }
            }
            val snippet = task.fullText.replace('\n', ' ').trim()
            if (snippet.isNotEmpty()) {
                Text(
                    text = snippet,
                    color = palette.muted,
                    fontSize = 12.5.sp,
                    lineHeight = 18.sp,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            val refinedCount = task.segments.count { it.stage == SegmentStage.REFINED }
            Text(
                text = buildString {
                    append("时长 ").append(TranscribeStore.formatTimestamp(task.durationMs))
                    append(" · 共 ").append(task.segments.size).append(" 段")
                    if (refinedCount > 0) append(" · Qwen3-ASR 精修 ").append(refinedCount).append(" 段")
                },
                color = palette.muted.copy(alpha = 0.85f),
                fontSize = 11.5.sp,
            )
        }
    }
}

@Composable
private fun PhaseStatusChip(task: TranscribeTask, palette: TranscribePalette) {
    val label = when (task.phase) {
        TaskPhase.DRAFTING -> "初稿 ${task.completedDrafts}/${task.totalSegments.coerceAtLeast(1)}"
        TaskPhase.REFINING -> "精修 ${task.refinedCount}/${task.totalSegments.coerceAtLeast(1)}"
        else -> task.phase.label
    }
    val highlight = task.phase == TaskPhase.RECORDING || task.phase == TaskPhase.REFINING || task.phase == TaskPhase.DRAFTING
    Surface(
        shape = RoundedCornerShape(4.dp),
        color = if (highlight) palette.primary.copy(alpha = 0.14f) else palette.well,
    ) {
        Text(
            text = label,
            fontSize = 11.sp,
            fontWeight = FontWeight.SemiBold,
            color = if (highlight) palette.primary else palette.muted,
            modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp),
        )
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun TranscribeDetailContent(
    modifier: Modifier,
    palette: TranscribePalette,
    task: TranscribeTask,
    qwenReady: Boolean,
    qwenDownloadState: ModelDownloadState?,
    onStopRecording: () -> Unit,
    onDownloadQwen: () -> Unit,
    onEditSegment: (TranscribeSegment) -> Unit,
    onCopyAll: () -> Unit,
    onExportTxt: () -> Unit,
    onExportSrt: () -> Unit,
) {
    val context = LocalContext.current
    val audioFile = remember(task.id, task.audioFileName) {
        task.audioFileName?.let { File(TranscribeStore.dir(context), it) }?.takeIf { it.isFile }
    }

    var mediaPlayer by remember { mutableStateOf<MediaPlayer?>(null) }
    var isPlaying by remember { mutableStateOf(false) }
    var playPosMs by remember { mutableLongStateOf(0L) }
    var playDurMs by remember { mutableIntStateOf(0) }

    DisposableEffect(task.id, task.phase) {
        onDispose {
            runCatching { mediaPlayer?.release() }
            mediaPlayer = null
            isPlaying = false
        }
    }

    LaunchedEffect(isPlaying, mediaPlayer) {
        while (isPlaying && mediaPlayer != null) {
            playPosMs = runCatching { mediaPlayer?.currentPosition?.toLong() ?: 0L }.getOrDefault(0L)
            delay(200L)
        }
    }

    fun ensurePlayer(): MediaPlayer? {
        if (task.phase == TaskPhase.RECORDING) return null
        val f = audioFile ?: return null
        mediaPlayer?.let { return it }
        return runCatching {
            MediaPlayer().apply {
                setDataSource(f.absolutePath)
                prepare()
                playDurMs = duration.coerceAtLeast(1)
                setOnCompletionListener {
                    isPlaying = false
                    playPosMs = 0L
                }
            }.also { mediaPlayer = it }
        }.getOrNull()
    }

    fun seekAndPlay(targetMs: Long) {
        val player = ensurePlayer() ?: return
        val total = player.duration.coerceAtLeast(1)
        val clamped = targetMs.coerceIn(0L, total.toLong()).toInt()
        player.seekTo(clamped)
        playPosMs = clamped.toLong()
        if (!player.isPlaying) {
            player.start()
            isPlaying = true
        }
    }

    Column(modifier = modifier) {
        // 顶部状态进度与播放器卡片
        TranscribeChamferBox(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp),
            topColor = palette.panelTop,
            bottomColor = palette.panelBottom,
            borderColor = palette.border,
            highlightColor = palette.panelHighlight,
            accentColor = palette.primary,
        ) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    PhaseStatusChip(task, palette)
                    Spacer(Modifier.width(8.dp))
                    Text(
                        text = when (task.phase) {
                            TaskPhase.RECORDING -> "边录边转写 · 时长 ${TranscribeStore.formatTimestamp(task.durationMs)}"
                            TaskPhase.DRAFTING -> "正在出初稿"
                            TaskPhase.REFINING -> "正在精修，文字已经可以看、可以复制"
                            TaskPhase.PAUSED_BY_KEYBOARD -> "正在用键盘语音输入，精修先停一下"
                            TaskPhase.COMPLETED -> "时长 ${TranscribeStore.formatTimestamp(task.durationMs)} · 共 ${task.segments.size} 段"
                            TaskPhase.DECODING -> "正在读取音频…"
                            TaskPhase.FAILED -> task.errorMessage ?: "转写中断"
                        },
                        style = MaterialTheme.typography.labelMedium,
                        color = if (task.phase == TaskPhase.FAILED) MaterialTheme.colorScheme.error
                        else MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.weight(1f),
                    )
                    if (task.phase == TaskPhase.RECORDING) {
                        Button(
                            onClick = onStopRecording,
                            modifier = Modifier.testTag("transcribe-stop-record"),
                            contentPadding = PaddingValues(horizontal = 14.dp, vertical = 6.dp),
                        ) {
                            Icon(Icons.Default.Stop, contentDescription = null, modifier = Modifier.size(16.dp))
                            Spacer(Modifier.width(4.dp))
                            Text("完成录音")
                        }
                    }
                }

                if (task.phase == TaskPhase.DRAFTING || task.phase == TaskPhase.REFINING || task.phase == TaskPhase.DECODING) {
                    val total = task.totalSegments.coerceAtLeast(1)
                    val frac = when (task.phase) {
                        TaskPhase.DECODING -> null
                        TaskPhase.DRAFTING -> (task.completedDrafts.toFloat() / total.toFloat()).coerceIn(0f, 1f)
                        TaskPhase.REFINING -> (task.refinedCount.toFloat() / total.toFloat()).coerceIn(0f, 1f)
                        else -> null
                    }
                    if (frac != null) {
                        LinearProgressIndicator(progress = { frac }, modifier = Modifier.fillMaxWidth())
                    } else {
                        LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                    }
                }

                if (audioFile != null && task.phase != TaskPhase.RECORDING && task.phase != TaskPhase.DECODING) {
                    val maxMs = maxOf(playDurMs.toLong(), task.durationMs, 1L)
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        IconButton(
                            onClick = {
                                val player = ensurePlayer() ?: return@IconButton
                                if (player.isPlaying) {
                                    player.pause()
                                    isPlaying = false
                                } else {
                                    player.start()
                                    isPlaying = true
                                }
                            },
                            modifier = Modifier.size(36.dp),
                        ) {
                            Icon(
                                if (isPlaying) Icons.Default.Pause else Icons.Default.PlayArrow,
                                contentDescription = if (isPlaying) "暂停播放" else "播放录音",
                            )
                        }
                        Slider(
                            value = playPosMs.toFloat().coerceIn(0f, maxMs.toFloat()),
                            onValueChange = { next ->
                                val clamped = next.toLong().coerceIn(0L, maxMs)
                                playPosMs = clamped
                                mediaPlayer?.seekTo(clamped.toInt())
                            },
                            valueRange = 0f..maxMs.toFloat().coerceAtLeast(1f),
                            modifier = Modifier.weight(1f).padding(horizontal = 6.dp),
                        )
                        Text(
                            text = "${TranscribeStore.formatTimestamp(playPosMs)} / ${TranscribeStore.formatTimestamp(maxMs)}",
                            style = MaterialTheme.typography.labelSmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }

                FlowRow(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    OutlinedButton(
                        onClick = onCopyAll,
                        enabled = task.segments.any { it.text.isNotBlank() },
                        contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp),
                    ) {
                        Icon(Icons.Default.ContentCopy, contentDescription = null, modifier = Modifier.size(15.dp))
                        Spacer(Modifier.width(4.dp))
                        Text("复制全文", style = MaterialTheme.typography.labelMedium)
                    }
                    OutlinedButton(
                        onClick = onExportTxt,
                        enabled = task.segments.any { it.text.isNotBlank() },
                        contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp),
                    ) {
                        Icon(Icons.TwoTone.FileDownload, contentDescription = null, modifier = Modifier.size(15.dp))
                        Spacer(Modifier.width(4.dp))
                        Text("导出 TXT", style = MaterialTheme.typography.labelMedium)
                    }
                    OutlinedButton(
                        onClick = onExportSrt,
                        enabled = task.segments.any { it.text.isNotBlank() },
                        contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp),
                    ) {
                        Icon(Icons.TwoTone.FileDownload, contentDescription = null, modifier = Modifier.size(15.dp))
                        Spacer(Modifier.width(4.dp))
                        Text("导出 SRT 字幕", style = MaterialTheme.typography.labelMedium)
                    }
                    if (!qwenReady) {
                        val dlProgress = (qwenDownloadState as? ModelDownloadState.Downloading)?.progress
                        FilledTonalButton(
                            onClick = onDownloadQwen,
                            enabled = dlProgress == null,
                            contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp),
                        ) {
                            Text(
                                if (dlProgress != null) "Qwen3 下载 ${(dlProgress * 100).toInt()}%"
                                else "下载 Qwen3-ASR 精修",
                                style = MaterialTheme.typography.labelMedium,
                            )
                        }
                    }
                }
            }
        }

        // 分段转写时间轴
        LazyColumn(
            modifier = Modifier.fillMaxSize().padding(horizontal = 16.dp),
            contentPadding = PaddingValues(bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            // 精修判为噪声、文字清空的段不显示（导出时同样跳过）。
            items(task.segments.filter { it.text.isNotBlank() }, key = { "${it.index}:${it.stage}" }) { seg ->
                TranscribeSegmentCard(
                    palette = palette,
                    segment = seg,
                    canSeek = audioFile != null && task.phase != TaskPhase.RECORDING,
                    onSeek = { seekAndPlay(seg.startMs) },
                    onEdit = { onEditSegment(seg) },
                )
            }
        }
    }
}

@Composable
private fun TranscribeSegmentCard(
    palette: TranscribePalette,
    segment: TranscribeSegment,
    canSeek: Boolean,
    onSeek: () -> Unit,
    onEdit: () -> Unit,
) {
    val isRefined = segment.stage == SegmentStage.REFINED
    val isEdited = segment.stage == SegmentStage.EDITED
    TranscribeChamferBox(
        modifier = Modifier.fillMaxWidth().testTag("transcribe-segment:${segment.index}"),
        topColor = palette.panelTop,
        bottomColor = palette.panelBottom,
        borderColor = if (isRefined) palette.primary.copy(alpha = 0.45f) else palette.border,
        highlightColor = palette.panelHighlight,
        accentColor = if (isRefined) palette.primary else palette.border,
        cut = 7.dp,
    ) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(12.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Surface(
                    shape = RoundedCornerShape(4.dp),
                    color = palette.well,
                    modifier = if (canSeek) Modifier.clip(RoundedCornerShape(4.dp)).clickable(onClick = onSeek) else Modifier,
                ) {
                    Text(
                        text = "${TranscribeStore.formatTimestamp(segment.startMs)} - ${TranscribeStore.formatTimestamp(segment.endMs)}",
                        fontSize = 11.sp,
                        fontFamily = FontFamily.Monospace,
                        color = palette.ink,
                        modifier = Modifier.padding(horizontal = 7.dp, vertical = 2.dp),
                    )
                }
                Spacer(Modifier.width(8.dp))
                Text(
                    text = "${segment.stage.label} · ${segment.modelBadge}",
                    fontSize = 11.sp,
                    color = if (isRefined || isEdited) palette.primary else palette.muted,
                    modifier = Modifier.weight(1f),
                )
                if (segment.stage != SegmentStage.STREAMING) {
                    IconButton(onClick = onEdit, modifier = Modifier.size(28.dp)) {
                        Icon(
                            Icons.Default.Edit,
                            contentDescription = "编辑此段",
                            tint = palette.muted,
                            modifier = Modifier.size(16.dp),
                        )
                    }
                }
            }
            Text(
                text = segment.text.ifBlank { "（无语音文本）" },
                fontSize = 15.sp,
                lineHeight = 22.sp,
                color = palette.ink,
            )
            if (isRefined && segment.draftText.isNotBlank() && segment.draftText != segment.text) {
                Text(
                    text = "初稿（SenseVoice）：${segment.draftText}",
                    fontSize = 11.5.sp,
                    color = palette.muted.copy(alpha = 0.8f),
                )
            }
        }
    }
}

private data class TranscribePalette(
    val dark: Boolean,
    val canvasTop: Color,
    val canvasBottom: Color,
    val gridLine: Color,
    val panelTop: Color,
    val panelBottom: Color,
    val panelHighlight: Color,
    val well: Color,
    val border: Color,
    val ink: Color,
    val muted: Color,
    val primary: Color,
    val primarySoftTop: Color,
    val primarySoftBottom: Color,
    val amber: Color,
)

@Composable
private fun rememberTranscribePalette(): TranscribePalette {
    val dark = MaterialTheme.colorScheme.background.luminance() < 0.5f || isSystemInDarkTheme() &&
        MaterialTheme.colorScheme.surface.luminance() < 0.5f
    return remember(dark) {
        if (dark) {
            TranscribePalette(
                dark = true,
                canvasTop = Color(0xFF0C1014),
                canvasBottom = Color(0xFF07090C),
                gridLine = Color(0xFF8FA2B8),
                panelTop = Color(0xFF171D25),
                panelBottom = Color(0xFF11161C),
                panelHighlight = Color(0x14FFFFFF),
                well = Color(0xFF1A222C),
                border = Color(0xFF2B3541),
                ink = Color(0xFFE8EEF4),
                muted = Color(0xFF8B97A5),
                primary = Color(0xFF4D8DFF),
                primarySoftTop = Color(0xFF172740),
                primarySoftBottom = Color(0xFF121D30),
                amber = Color(0xFFF2A33A),
            )
        } else {
            TranscribePalette(
                dark = false,
                canvasTop = Color(0xFFE7EBF1),
                canvasBottom = Color(0xFFD8DEE7),
                gridLine = Color(0xFF6C7B8E),
                panelTop = Color(0xFFFAFBFD),
                panelBottom = Color(0xFFEEF2F6),
                panelHighlight = Color(0xFFFFFFFF),
                well = Color(0xFFE7ECF2),
                border = Color(0xFFB6C0CC),
                ink = Color(0xFF10151B),
                muted = Color(0xFF53606E),
                primary = Color(0xFF1F4FAD),
                primarySoftTop = Color(0xFFE8F0FC),
                primarySoftBottom = Color(0xFFD9E5F8),
                amber = Color(0xFFD9820B),
            )
        }
    }
}

@Composable
private fun TranscribeBackdrop(
    palette: TranscribePalette,
    content: @Composable () -> Unit,
) {
    Box(modifier = Modifier.fillMaxSize()) {
        Canvas(modifier = Modifier.fillMaxSize()) {
            drawRect(
                brush = Brush.verticalGradient(listOf(palette.canvasTop, palette.canvasBottom)),
            )
            val step = 28.dp.toPx()
            if (step > 1f) {
                val lineColor = palette.gridLine.copy(alpha = if (palette.dark) 0.08f else 0.11f)
                var x = step
                while (x < size.width) {
                    drawLine(lineColor, Offset(x, 0f), Offset(x, size.height), strokeWidth = 1f)
                    x += step
                }
                var y = step
                while (y < size.height) {
                    drawLine(lineColor, Offset(0f, y), Offset(size.width, y), strokeWidth = 1f)
                    y += step
                }
            }
        }
        content()
    }
}

@Composable
private fun TranscribeChamferBox(
    modifier: Modifier = Modifier,
    topColor: Color,
    bottomColor: Color,
    borderColor: Color,
    highlightColor: Color,
    accentColor: Color,
    cut: Dp = 9.dp,
    onClick: (() -> Unit)? = null,
    content: @Composable () -> Unit,
) {
    val density = androidx.compose.ui.platform.LocalDensity.current
    val shape = remember(cut, density) {
        val cutPx = with(density) { cut.toPx() }
        GenericShape { size, _ ->
            val c = cutPx.coerceAtMost(minOf(size.width, size.height) * 0.25f)
            moveTo(c, 0f)
            lineTo(size.width, 0f)
            lineTo(size.width, size.height - c)
            lineTo(size.width - c, size.height)
            lineTo(0f, size.height)
            lineTo(0f, c)
            close()
        }
    }
    Box(
        modifier = modifier
            .clip(shape)
            .drawWithContent {
                val c = cut.toPx().coerceAtMost(minOf(size.width, size.height) * 0.25f)
                val path = Path().apply {
                    moveTo(c, 0f)
                    lineTo(size.width, 0f)
                    lineTo(size.width, size.height - c)
                    lineTo(size.width - c, size.height)
                    lineTo(0f, size.height)
                    lineTo(0f, c)
                    close()
                }
                drawPath(
                    path = path,
                    brush = Brush.linearGradient(
                        colors = listOf(topColor, bottomColor),
                        start = Offset.Zero,
                        end = Offset(size.width, size.height),
                    ),
                )
                drawContent()
                drawPath(path = path, color = borderColor, style = Stroke(width = 1.dp.toPx()))
                drawLine(
                    color = highlightColor,
                    start = Offset(c + 1f, 1f),
                    end = Offset(size.width - 1f, 1f),
                    strokeWidth = 0.8.dp.toPx(),
                )
                val accentStroke = 1.4.dp.toPx()
                drawLine(
                    color = accentColor.copy(alpha = 0.85f),
                    start = Offset(1f, c + 1f),
                    end = Offset(c * 0.55f, 1f),
                    strokeWidth = accentStroke,
                )
                drawLine(
                    color = accentColor.copy(alpha = 0.85f),
                    start = Offset(size.width - c * 0.55f, size.height - 1f),
                    end = Offset(size.width - 1f, size.height - c * 0.55f),
                    strokeWidth = accentStroke,
                )
            }
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier),
    ) {
        content()
    }
}

@Composable
private fun TranscribeSectionCard(
    palette: TranscribePalette,
    title: String,
    code: String,
    trailingText: String? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    TranscribeChamferBox(
        modifier = Modifier.fillMaxWidth(),
        topColor = palette.panelTop,
        bottomColor = palette.panelBottom,
        borderColor = palette.border,
        highlightColor = palette.panelHighlight,
        accentColor = palette.primary,
    ) {
        Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 18.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.Top,
            ) {
                Column(
                    modifier = Modifier.padding(top = 2.dp),
                    verticalArrangement = Arrangement.spacedBy(2.dp),
                ) {
                    Box(Modifier.size(width = 3.dp, height = 6.dp).background(palette.amber))
                    Box(Modifier.size(width = 3.dp, height = 14.dp).background(palette.primary))
                }
                Spacer(Modifier.width(10.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = code,
                        color = palette.primary,
                        fontSize = 8.5.sp,
                        fontWeight = FontWeight.Bold,
                        fontFamily = FontFamily.Monospace,
                        letterSpacing = 1.4.sp,
                    )
                    Spacer(Modifier.height(4.dp))
                    Text(
                        text = title,
                        color = palette.ink,
                        fontSize = 13.5.sp,
                        fontWeight = FontWeight.Bold,
                        fontFamily = FontFamily.Monospace,
                    )
                }
                if (trailingText != null) {
                    Text(
                        text = trailingText,
                        color = palette.muted,
                        fontSize = 11.sp,
                        modifier = Modifier.padding(top = 14.dp),
                    )
                }
            }
            Spacer(Modifier.height(12.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    Modifier
                        .weight(1f)
                        .height(1.dp)
                        .background(palette.border.copy(alpha = 0.45f)),
                )
                Spacer(Modifier.width(8.dp))
                Box(Modifier.width(34.dp).height(1.dp).background(palette.primary))
            }
            Spacer(Modifier.height(14.dp))
            content()
        }
    }
}

private fun copyFullText(context: Context, task: TranscribeTask) {
    val text = task.fullText
    if (text.isBlank()) return
    val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager ?: return
    cm.setPrimaryClip(ClipData.newPlainText(task.title, text))
    UiToast.makeText(context, "已复制全文到剪贴板", Toast.LENGTH_SHORT).show()
}
