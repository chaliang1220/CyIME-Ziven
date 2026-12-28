package com.kingzcheung.xime.ui.settings

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import com.kingzcheung.xime.ui.i18n.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.dp

/** The search box every tab starts with. */
@Composable
internal fun DictionarySearchField(value: String, onValueChange: (String) -> Unit, placeholder: String,
                                   modifier: Modifier = Modifier,
                                   shape: androidx.compose.ui.graphics.Shape = OutlinedTextFieldDefaults.shape,
                                   leadingIcon: (@Composable () -> Unit)? = null,
                                   trailingIcon: (@Composable () -> Unit)? = null) {
    // 进页面不抢焦点、不弹键盘：手指按到搜索框才允许它拿焦点（11-03：从键盘菜单进词库时搜索框自己弹出键盘）。
    var touched by remember { mutableStateOf(false) }
    OutlinedTextField(value = value, onValueChange = onValueChange, placeholder = { Text(placeholder) },
        singleLine = true, shape = shape, leadingIcon = leadingIcon, trailingIcon = trailingIcon, modifier = modifier
            .pointerInput(Unit) {
                awaitEachGesture { awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial); touched = true }
            }
            .focusProperties { canFocus = touched })
}

/** A tab with nothing to list: one plain line in the middle. */
@Composable
internal fun DictionaryEmptyLine(text: String) {
    Box(Modifier.fillMaxWidth().padding(32.dp), contentAlignment = Alignment.Center) {
        Text(text, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}
