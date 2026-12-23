package com.kingzcheung.xime.ui.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.twotone.Backspace
import androidx.compose.material.icons.twotone.AspectRatio
import androidx.compose.material.icons.twotone.Dialpad
import androidx.compose.material.icons.twotone.Gesture
import androidx.compose.material.icons.twotone.Keyboard
import androidx.compose.material.icons.twotone.SwipeRight
import androidx.compose.material.icons.twotone.Tune
import androidx.compose.material.icons.twotone.VolumeUp
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.kingzcheung.xime.settings.KeyboardHeightProfiles
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.settings.VibrationStrength
import com.kingzcheung.xime.ui.keyboard.CursorChoices
import com.kingzcheung.xime.ui.keyboard.KeySlide
import com.kingzcheung.xime.ui.keyboard.KeySlideMode
import com.kingzcheung.xime.ui.keyboard.SpaceHoldAction
import com.kingzcheung.xime.ui.keyboard.rememberKeyboardInputPreferences
import com.kingzcheung.xime.viewmodel.KeyEffectSettingsViewModel
import kotlin.math.abs
import kotlin.math.roundToInt

private val HEIGHT_PRESETS = listOf("紧凑" to 0.88f, "标准" to 1.0f, "舒适" to 1.12f)
private val CANDIDATE_PRESETS = listOf("小" to 16, "中" to 19, "大" to 23)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LayoutDisplaySettingsContent(
    onBack: () -> Unit,
    onOpenLayout: (String) -> Unit = {},
    initialPage: String? = null,
) {
    val context = LocalContext.current
    val keyEffect: KeyEffectSettingsViewModel = viewModel()
    val uiState by keyEffect.uiState.collectAsStateWithLifecycle()
    val gestures = rememberKeyboardInputPreferences()

    val defaultHeight = remember(context) { KeyboardHeightProfiles.defaultFixed(context, false) }
    var savedHeight by remember(context) { mutableIntStateOf(KeyboardHeightProfiles.fixed(context, false)) }
    val selectedHeight = HEIGHT_PRESETS.minBy { (_, ratio) ->
        abs(savedHeight - (defaultHeight * ratio).roundToInt())
    }.first
    var numberRow by remember(context) { mutableStateOf(SettingsPreferences.isNumberRowEnabled(context)) }
    val savedCandidate = SettingsPreferences.getCandidateTextSize(context)
    var candidateSize by remember(context) { mutableIntStateOf(savedCandidate) }
    val selectedCandidate = CANDIDATE_PRESETS.minBy { (_, sp) -> abs(candidateSize - sp) }.first
    var soundVolume by remember(context) { mutableFloatStateOf(uiState.soundVolume.toFloat()) }

    fun saveGestures(next: com.kingzcheung.xime.ui.keyboard.KeyboardInputPreferences) {
        next.save(context)
    }

    KeyboardSettingsScaffold("键盘与手感", onBack, preview = true) { modifier ->
        val listState = rememberSettingsSearchListState()
        LazyColumn(
            state = listState,
            modifier = modifier.settingsGutterScroll(listState)
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
            contentPadding = keyboardPreviewContentPadding()
        ) {
            item {
                SettingsSection(title = "尺寸与候选", content = {
                    SettingsChoiceRow("键盘高度", "紧凑、标准、舒适三档", searchKey = "键盘高度") {
                        SettingsSegmented(HEIGHT_PRESETS, HEIGHT_PRESETS.first { it.first == selectedHeight },
                            { it.first }, "keyboard-height-preset", key = { it.first }) { (_, ratio) ->
                            val height = (defaultHeight * ratio).roundToInt().coerceIn(
                                KeyboardHeightProfiles.fixedBounds(context, false))
                            savedHeight = KeyboardHeightProfiles.save(
                                context, floating = false, landscape = false,
                                heightDp = height, hostHeightDp = context.resources.configuration.screenHeightDp)
                        }
                    }
                    SettingsRowDivider()
                    SettingsToggleItem(
                        icon = Icons.TwoTone.Dialpad,
                        title = "数字行",
                        subtitle = "在键盘顶部显示 1–0 数字键",
                        checked = numberRow,
                        onCheckedChange = {
                            numberRow = it
                            SettingsPreferences.setNumberRowEnabled(context, it)
                        },
                        searchKey = "数字行",
                    )
                    SettingsRowDivider()
                    SettingsChoiceRow("候选字号", "小、中、大三档", searchKey = "候选字号") {
                        SettingsSegmented(CANDIDATE_PRESETS, CANDIDATE_PRESETS.first { it.first == selectedCandidate },
                            { it.first }, "candidate-size-preset", key = { it.first }) { (_, sp) ->
                            candidateSize = sp
                            SettingsPreferences.setCandidateTextSize(context, sp)
                        }
                    }
                })
            }

            item {
                SettingsSection(title = "按键反馈", content = {
                    SettingsToggleItem(
                        icon = Icons.TwoTone.Tune,
                        title = "按键震动",
                        subtitle = "按下按键时轻微震动",
                        checked = uiState.hapticMode != "disabled",
                        onCheckedChange = { keyEffect.setVibrationEnabled(it) },
                        searchKey = "按键震动",
                    )
                    val vibrationOn = uiState.hapticMode != "disabled"
                    SettingsChoiceRow("震动强度", "从很轻到很强共五档", searchKey = "震动强度") {
                        SettingsSegmented(
                            VibrationStrength.LEVELS.toList(),
                            uiState.vibrationStrength,
                            { VibrationStrength.label(it) },
                            "vibration-strength",
                            enabled = vibrationOn,
                        ) { keyEffect.setVibrationStrength(it) }
                    }
                    SettingsRowDivider()
                    SettingsToggleItem(
                        icon = Icons.TwoTone.VolumeUp,
                        title = "按键音效",
                        subtitle = "按键时播放按键音",
                        checked = uiState.soundEnabled,
                        onCheckedChange = { keyEffect.setSoundEnabled(it) },
                        searchKey = "按键音效",
                    )
                    SettingsChoiceRow("按键音量", "${soundVolume.roundToInt()}%", searchKey = "按键音量") {
                        Slider(
                            value = soundVolume,
                            onValueChange = { soundVolume = it },
                            onValueChangeFinished = { keyEffect.setSoundVolume(soundVolume.roundToInt().coerceIn(0, 100)) },
                            valueRange = 0f..100f,
                            enabled = uiState.soundEnabled,
                            modifier = Modifier.testTag("sound-volume-slider"),
                        )
                    }
                    SettingsRowDivider()
                    SettingsToggleItem(
                        icon = Icons.TwoTone.Keyboard,
                        title = "按键弹窗气泡",
                        subtitle = "按下按键时弹出放大提示",
                        checked = uiState.showPressBubble,
                        onCheckedChange = { keyEffect.setShowPressBubble(it) },
                        searchKey = "按键气泡",
                    )
                })
            }

            item {
                val spaceCursor = CursorChoices.spaceHold(gestures) == SpaceHoldAction.CURSOR
                val cornerOn = com.kingzcheung.xime.ui.keyboard.SlideKeyboard.entries.all {
                    KeySlide.CORNER in gestures.keySlides[it]
                }
                val glideOn = gestures.glideTyping || gestures.chineseGlideTyping || gestures.t9GlideTyping
                SettingsSection(title = "核心手势", content = {
                    SettingsToggleItem(
                        icon = Icons.TwoTone.SwipeRight,
                        title = "空格左右滑移光标",
                        subtitle = "按住空格左右滑动移动光标",
                        checked = spaceCursor,
                        onCheckedChange = { on ->
                            saveGestures(CursorChoices.withSpaceHold(gestures,
                                if (on) SpaceHoldAction.CURSOR else SpaceHoldAction.REPEAT))
                        },
                        searchKey = "空格左右滑移光标",
                    )
                    SettingsRowDivider()
                    SettingsToggleItem(
                        icon = Icons.AutoMirrored.TwoTone.Backspace,
                        title = "退格左滑删除",
                        subtitle = "按住删除键左右滑动，连续删除文字",
                        checked = gestures.swipeDistanceDelete,
                        onCheckedChange = { on ->
                            saveGestures(gestures.copy(swipeDistanceDelete = on))
                        },
                        searchKey = "退格左滑删除",
                    )
                    SettingsRowDivider()
                    SettingsToggleItem(
                        icon = Icons.TwoTone.Keyboard,
                        title = "上滑输数字/符号",
                        subtitle = "在按键上滑动输入角标里的数字和符号",
                        checked = cornerOn,
                        onCheckedChange = { on ->
                            saveGestures(KeySlideMode.toggle(gestures, KeySlideMode.CORNER_SYMBOL, on))
                        },
                        searchKey = "上滑输数字/符号",
                    )
                    SettingsRowDivider()
                    SettingsToggleItem(
                        icon = Icons.TwoTone.Gesture,
                        title = "滑行输入",
                        subtitle = "一笔划过多个按键输入整词",
                        checked = glideOn,
                        onCheckedChange = { on ->
                            saveGestures(KeySlideMode.toggle(gestures, KeySlideMode.GLIDE, on))
                        },
                        searchKey = "滑行输入",
                    )
                })
            }

            item {
                SettingsSection(title = "布局与排序") {
                    val japanese = com.kingzcheung.xime.settings.LanguagePreferences.japaneseOn(context)
                    LayoutInputCategory.entries.forEachIndexed { index, category ->
                        if (index > 0) HorizontalDivider(Modifier.padding(horizontal = 16.dp))
                        SettingsItem(category.icon, category.title, category.description(japanese),
                            onClick = { onOpenLayout(category.route) }, showArrow = true)
                    }
                    SettingsRowDivider()
                    SettingsItem(Icons.TwoTone.AspectRatio,
                        keyboardPanelTitle(com.kingzcheung.xime.keyboard.KeyboardPanelLaunch.Panel.RESIZE),
                        "高度、宽度", onClick = { onOpenLayout(SettingsRoutes.KeyboardResize) }, showArrow = true)
                    SettingsRowDivider()
                    SettingsItem(Icons.TwoTone.Keyboard,
                        "键盘底部按钮", "排列键盘下方的快捷按钮",
                        onClick = { onOpenLayout(SettingsRoutes.ToolbarArrange) }, showArrow = true)
                }
            }
        }
    }
}

private val LayoutInputCategory.icon: androidx.compose.ui.graphics.vector.ImageVector
    get() = when (this) {
        LayoutInputCategory.Qwerty -> Icons.TwoTone.Keyboard
        LayoutInputCategory.Nine -> Icons.TwoTone.Dialpad
        LayoutInputCategory.Glide -> Icons.TwoTone.Gesture
    }

internal val LayoutDisplayPages = listOf(
    Triple("candidates", "键盘与手感", "候选字号"),
)

/** 手写：停顿识别、公式标记；放在「语音与手写」。 */
@Composable
internal fun HandwritingSettings() {
    InputExperienceSettings(setOf(InputExperiencePart.HANDWRITING), "手写")
}

internal fun candidateRightKeyName(mode: com.kingzcheung.xime.settings.CandidateRightKey): String = when (mode) {
    com.kingzcheung.xime.settings.CandidateRightKey.EXPAND -> "默认"
    com.kingzcheung.xime.settings.CandidateRightKey.HIDE -> "右侧收起"
    com.kingzcheung.xime.settings.CandidateRightKey.CLOSE -> "经典"
}
