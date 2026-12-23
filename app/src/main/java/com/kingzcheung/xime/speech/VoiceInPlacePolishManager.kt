package com.kingzcheung.xime.speech

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.zIndex
import com.kingzcheung.xime.settings.InputLanguage
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import java.util.concurrent.Executors

/**
 * 方案 B：语音识别定稿立刻秒上屏，随后在键盘顶部弹出极简润色询问条（4.5 秒自动消失）；
 * 用户点选风格后后台极速润色并原地替换刚才上屏的文字，不点则完全零等待、零开销。
 */
internal object VoiceInPlacePolishManager {
    data class UiState(
        val visible: Boolean = false,
        val rawText: String = "",
        val committedText: String = "",
        val appliedStyle: VoiceAiPolisher.Style? = null,
        val isPolishing: Boolean = false,
        val statusText: String = "",
    )

    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor { r -> Thread(r, "VoiceInPlacePolish").apply { isDaemon = true } }
    private val _state = MutableStateFlow(UiState())
    val state: StateFlow<UiState> = _state

    @Volatile private var generation = 0L
    @Volatile private var language: InputLanguage = InputLanguage.CHINESE
    @Volatile private var replaceHandler: ((oldText: String, newText: String) -> Boolean)? = null
    private val autoDismissRunnable = Runnable { dismiss() }

    private const val AUTO_DISMISS_MS = 4_800L

    fun offer(
        rawText: String,
        lang: InputLanguage,
        onReplace: (oldText: String, newText: String) -> Boolean,
    ) {
        val trimmed = rawText.trim()
        if (trimmed.length < 3) return
        mainHandler.post {
            generation += 1
            language = lang
            replaceHandler = onReplace
            _state.value = UiState(
                visible = true,
                rawText = trimmed,
                committedText = trimmed,
                appliedStyle = null,
                isPolishing = false,
                statusText = "润色?",
            )
            scheduleAutoDismiss()
        }
    }

    fun applyStyle(context: Context, style: VoiceAiPolisher.Style) {
        val current = _state.value
        if (!current.visible || current.isPolishing || current.rawText.isEmpty()) return
        val gen = generation
        mainHandler.removeCallbacks(autoDismissRunnable)
        _state.value = current.copy(isPolishing = true, statusText = "${style.label}中…")
        val appCtx = context.applicationContext ?: context
        val source = current.rawText
        val lang = language
        executor.execute {
            val result = VoiceAiPolisher.polish(appCtx, source, styleOverride = style, language = lang)
            mainHandler.post {
                if (generation != gen || !_state.value.visible) return@post
                val polished = result.getOrNull()?.trim().orEmpty()
                if (polished.isEmpty()) {
                    _state.value = _state.value.copy(isPolishing = false, statusText = "已保留原文")
                    scheduleAutoDismiss(2_200L)
                    return@post
                }
                val oldCommitted = _state.value.committedText
                val replaced = if (polished == oldCommitted) true
                else replaceHandler?.invoke(oldCommitted, polished) == true
                if (replaced) {
                    _state.value = _state.value.copy(
                        committedText = polished,
                        appliedStyle = style,
                        isPolishing = false,
                        statusText = "已替换",
                    )
                } else {
                    _state.value = _state.value.copy(isPolishing = false, statusText = "光标已移开")
                }
                scheduleAutoDismiss(4_000L)
            }
        }
    }

    fun restoreRaw() {
        val current = _state.value
        if (!current.visible || current.isPolishing || current.appliedStyle == null) return
        val replaced = replaceHandler?.invoke(current.committedText, current.rawText) == true
        if (replaced) {
            _state.value = current.copy(
                committedText = current.rawText,
                appliedStyle = null,
                statusText = "已还原",
            )
        }
        scheduleAutoDismiss(3_000L)
    }

    fun dismiss() {
        mainHandler.post {
            mainHandler.removeCallbacks(autoDismissRunnable)
            if (_state.value.visible || _state.value.isPolishing) {
                generation += 1
                VoiceAiPolisher.cancelInFlight()
                replaceHandler = null
                _state.value = UiState()
            }
        }
    }

    private fun scheduleAutoDismiss(delayMs: Long = AUTO_DISMISS_MS) {
        mainHandler.removeCallbacks(autoDismissRunnable)
        mainHandler.postDelayed(autoDismissRunnable, delayMs)
    }
}

@Composable
internal fun VoiceInPlacePolishLayer(
    keyTextColor: Color,
    keyboardBgColor: Color,
    accentColor: Color,
    context: Context,
) {
    val ui by VoiceInPlacePolishManager.state.collectAsState()
    if (!ui.visible) return
    val quickStyles = listOf(
        VoiceAiPolisher.Style.SMOOTH,
        VoiceAiPolisher.Style.FORMAL,
        VoiceAiPolisher.Style.CONCISE,
        VoiceAiPolisher.Style.TRANSLATE,
    )
    Box(
        modifier = Modifier
            .fillMaxSize()
            .zIndex(28f)
            .padding(top = 6.dp, start = 8.dp, end = 8.dp),
        contentAlignment = Alignment.TopCenter,
    ) {
        Row(
            modifier = Modifier
                .clip(RoundedCornerShape(10.dp))
                .background(keyboardBgColor.copy(alpha = 0.96f))
                .border(1.dp, accentColor.copy(alpha = 0.45f), RoundedCornerShape(10.dp))
                .horizontalScroll(rememberScrollState())
                .padding(horizontal = 10.dp, vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            if (ui.isPolishing) {
                CircularProgressIndicator(
                    modifier = Modifier.size(13.dp),
                    strokeWidth = 1.8.dp,
                    color = accentColor,
                )
                Text(
                    text = ui.statusText,
                    color = accentColor,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.SemiBold,
                )
            } else {
                Text(
                    text = "✨ ${ui.statusText}",
                    color = keyTextColor,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.SemiBold,
                )
                quickStyles.forEach { style ->
                    val selected = ui.appliedStyle == style
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(6.dp))
                            .background(if (selected) accentColor.copy(alpha = 0.22f) else keyTextColor.copy(alpha = 0.08f))
                            .border(
                                0.8.dp,
                                if (selected) accentColor.copy(alpha = 0.75f) else keyTextColor.copy(alpha = 0.16f),
                                RoundedCornerShape(6.dp),
                            )
                            .clickable { VoiceInPlacePolishManager.applyStyle(context, style) }
                            .padding(horizontal = 8.dp, vertical = 4.dp),
                    ) {
                        Text(
                            text = style.label,
                            color = if (selected) accentColor else keyTextColor,
                            fontSize = 11.5.sp,
                            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
                        )
                    }
                }
                if (ui.appliedStyle != null) {
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(6.dp))
                            .background(keyTextColor.copy(alpha = 0.08f))
                            .clickable { VoiceInPlacePolishManager.restoreRaw() }
                            .padding(horizontal = 7.dp, vertical = 4.dp),
                    ) {
                        Text("还原", color = keyTextColor.copy(alpha = 0.85f), fontSize = 11.5.sp)
                    }
                }
            }
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(6.dp))
                    .clickable { VoiceInPlacePolishManager.dismiss() }
                    .padding(horizontal = 5.dp, vertical = 2.dp),
            ) {
                Text("✕", color = keyTextColor.copy(alpha = 0.65f), fontSize = 12.sp)
            }
        }
    }
}
