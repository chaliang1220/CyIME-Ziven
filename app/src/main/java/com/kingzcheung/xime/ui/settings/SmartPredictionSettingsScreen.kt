package com.kingzcheung.xime.ui.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.twotone.AutoAwesome
import androidx.compose.material.icons.twotone.Spellcheck
import androidx.compose.material3.HorizontalDivider
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.kingzcheung.xime.ui.keyboard.rememberKeyboardInputPreferences
import com.kingzcheung.xime.viewmodel.SmartPredictionSettingsViewModel

/** 智能联想精简页：只保留「输入联想词」与「智能纠错」两个开关。 */
@Composable
fun SmartPredictionSettingsContent(onBack: () -> Unit) {
    val viewModel: SmartPredictionSettingsViewModel = viewModel()
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    KeyboardSettingsScaffold("智能联想", onBack, preview = true) { modifier ->
        val listState = rememberSettingsSearchListState()
        LazyColumn(
            state = listState,
            modifier = modifier.settingsGutterScroll(listState).padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
            contentPadding = PaddingValues(vertical = 8.dp)
        ) {
            item {
                PredictionSwitches(uiState.isEnabled, uiState.isLoading, viewModel::setEnabled)
            }
        }
    }
}

@Composable
internal fun PredictionSwitches(chineseEnabled: Boolean, loading: Boolean, onChineseChange: (Boolean) -> Unit) {
    val context = LocalContext.current
    val input = rememberKeyboardInputPreferences()
    SettingsSection(title = "功能开关", searchKey = "智能联想", content = {
        SettingsToggleItem(
            icon = Icons.TwoTone.AutoAwesome,
            title = "输入联想词",
            subtitle = "上屏后提示常接的词语",
            checked = chineseEnabled,
            onCheckedChange = onChineseChange,
            searchKey = "输入联想词",
            costItem = com.kingzcheung.xime.settings.PerformanceCosts.Item.PREDICTION,
            enabled = !loading,
        )
        HorizontalDivider()
        SettingsToggleItem(
            icon = Icons.TwoTone.Spellcheck,
            title = "智能纠错",
            subtitle = "按邻键自动纠正打错的拼音",
            checked = input.neighborCorrection,
            onCheckedChange = { input.copy(neighborCorrection = it).save(context) },
            searchKey = "智能纠错",
            costItem = com.kingzcheung.xime.settings.PerformanceCosts.Item.NEIGHBOR_CORRECTION,
        )
    })
}
