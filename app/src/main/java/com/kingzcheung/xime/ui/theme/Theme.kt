package com.kingzcheung.xime.ui.theme

import android.content.SharedPreferences
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.toArgb
import androidx.core.graphics.ColorUtils
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Density
import com.kingzcheung.xime.settings.KeysConfigHelper
import com.kingzcheung.xime.settings.SettingsPreferences

internal val LocalSelectedCandidateWeight = androidx.compose.runtime.compositionLocalOf { FontWeight.Medium }

private fun hclColor(hue: Float, chroma: Float, lightness: Float): Color {
    val s = (chroma / 100f).coerceIn(0f, 1f)
    val l = (lightness / 100f).coerceIn(0f, 1f)
    return Color(ColorUtils.HSLToColor(floatArrayOf(hue, s, l)))
}

private fun deriveSecondaryHue(hue: Float): Float {
    return (hue + 30f) % 360f
}

private fun deriveTertiaryHue(hue: Float): Float {
    return (hue + 60f) % 360f
}

private fun hslOf(color: Color): FloatArray {
    val argb = color.toArgb()
    val h = FloatArray(3)
    ColorUtils.RGBToHSL(
        (argb shr 16) and 0xFF,
        (argb shr 8) and 0xFF,
        argb and 0xFF,
        h
    )
    return h
}

private val ZimeM3Shapes = Shapes(
    extraSmall = RoundedCornerShape(4.dp),
    small = RoundedCornerShape(6.dp),
    medium = RoundedCornerShape(8.dp),
    large = RoundedCornerShape(10.dp),
    extraLarge = RoundedCornerShape(14.dp),
)

private val ZimeM3Typography = Typography(
    headlineSmall = TextStyle(fontSize = 24.sp, lineHeight = 32.sp, fontWeight = FontWeight.SemiBold),
    titleLarge = TextStyle(fontSize = 21.sp, lineHeight = 28.sp, fontWeight = FontWeight.SemiBold),
    titleMedium = TextStyle(fontSize = 16.sp, lineHeight = 24.sp, fontWeight = FontWeight.SemiBold, letterSpacing = 0.1.sp),
    titleSmall = TextStyle(fontSize = 14.sp, lineHeight = 20.sp, fontWeight = FontWeight.SemiBold, letterSpacing = 0.1.sp),
    bodyLarge = TextStyle(fontSize = 15.5.sp, lineHeight = 22.sp, fontWeight = FontWeight.Normal),
    bodyMedium = TextStyle(fontSize = 14.sp, lineHeight = 20.sp, fontWeight = FontWeight.Normal),
    bodySmall = TextStyle(fontSize = 12.5.sp, lineHeight = 17.sp, fontWeight = FontWeight.Normal),
    labelLarge = TextStyle(fontSize = 13.5.sp, lineHeight = 18.sp, fontWeight = FontWeight.Medium, letterSpacing = 0.1.sp),
    labelMedium = TextStyle(fontSize = 12.sp, lineHeight = 16.sp, fontWeight = FontWeight.Medium, letterSpacing = 0.2.sp),
    labelSmall = TextStyle(fontSize = 11.sp, lineHeight = 14.sp, fontWeight = FontWeight.Medium, letterSpacing = 0.2.sp),
)

private fun generateColorScheme(seed: Color, seedContainer: Color, dark: Boolean): ColorScheme {
    val hsl = hslOf(seed)
    val hue = hsl[0]
    val sat = hsl[1]
    val p = sat.coerceAtMost(0.55f)

    if (dark) {
        return darkColorScheme(
            primary = seed,
            onPrimary = hclColor(hue, p * 40f, 16f),
            primaryContainer = seedContainer,
            onPrimaryContainer = hclColor(hue, p * 25f, 92f),
            secondary = hclColor(deriveSecondaryHue(hue), p * 35f, 82f),
            onSecondary = hclColor(deriveSecondaryHue(hue), p * 20f, 18f),
            secondaryContainer = hclColor(deriveSecondaryHue(hue), p * 28f, 26f),
            onSecondaryContainer = hclColor(deriveSecondaryHue(hue), p * 20f, 90f),
            tertiary = hclColor(deriveTertiaryHue(hue), p * 30f, 80f),
            onTertiary = hclColor(deriveTertiaryHue(hue), p * 15f, 18f),
            tertiaryContainer = hclColor(deriveTertiaryHue(hue), p * 22f, 28f),
            onTertiaryContainer = hclColor(deriveTertiaryHue(hue), p * 15f, 90f),
            background = Color(0xFF0F1215),
            surface = Color(0xFF0F1215),
            surfaceDim = Color(0xFF0A0C0E),
            surfaceBright = Color(0xFF28303A),
            surfaceContainerLowest = Color(0xFF0A0C0E),
            surfaceContainerLow = Color(0xFF15191E),
            surfaceContainer = Color(0xFF1B2026),
            surfaceContainerHigh = Color(0xFF242B33),
            surfaceContainerHighest = Color(0xFF2E3742),
            onBackground = Color(0xFFE6EDF3),
            onSurface = Color(0xFFE6EDF3),
            surfaceVariant = Color(0xFF242B33),
            onSurfaceVariant = Color(0xFF8B949E),
            outline = Color(0xFF45505E),
            outlineVariant = Color(0xFF323A44),
            inverseSurface = Color(0xFFE6EDF3),
            inverseOnSurface = Color(0xFF14181D),
            inversePrimary = hclColor(hue, p * 80f, 40f),
            surfaceTint = seed
        )
    } else {
        return lightColorScheme(
            primary = seed,
            onPrimary = Color.White,
            primaryContainer = seedContainer,
            onPrimaryContainer = hclColor(hue, p * 40f, 16f),
            secondary = hclColor(deriveSecondaryHue(hue), p * 35f, 42f),
            onSecondary = Color.White,
            secondaryContainer = hclColor(deriveSecondaryHue(hue), p * 28f, 90f),
            onSecondaryContainer = hclColor(deriveSecondaryHue(hue), p * 25f, 16f),
            tertiary = hclColor(deriveTertiaryHue(hue), p * 30f, 42f),
            onTertiary = Color.White,
            tertiaryContainer = hclColor(deriveTertiaryHue(hue), p * 22f, 90f),
            onTertiaryContainer = hclColor(deriveTertiaryHue(hue), p * 20f, 16f),
            background = Color(0xFFECEFF3),
            onBackground = Color(0xFF14181D),
            surface = Color(0xFFECEFF3),
            surfaceDim = Color(0xFFD8DFE8),
            surfaceBright = Color(0xFFFFFFFF),
            surfaceContainerLowest = Color(0xFFFFFFFF),
            surfaceContainerLow = Color(0xFFF7F9FB),
            surfaceContainer = Color(0xFFE5EAF0),
            surfaceContainerHigh = Color(0xFFD8DFE8),
            surfaceContainerHighest = Color(0xFFCBD3DE),
            onSurface = Color(0xFF14181D),
            surfaceVariant = Color(0xFFDCE2EA),
            onSurfaceVariant = Color(0xFF4E5763),
            outline = Color(0xFF7B8694),
            outlineVariant = Color(0xFFC4CCD6),
            inverseSurface = Color(0xFF1C2128),
            inverseOnSurface = Color(0xFFF0F4F9),
            inversePrimary = hclColor(hue, p * 80f, 80f),
            surfaceTint = seed
        )
    }
}

@Composable
fun XimeTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    themeId: String? = null,
    content: @Composable () -> Unit
) {
    val context = LocalContext.current
    var emphasizeCandidate by remember(context) { mutableStateOf(SettingsPreferences.emphasizeSelectedCandidate(context)) }
    var currentThemeId by remember { mutableStateOf(themeId ?: SettingsPreferences.getKeyboardTheme(context)) }
    var configDarkThemeId by remember { mutableStateOf(KeysConfigHelper.loadThemeIdForMode(context, true)) }

    DisposableEffect(context, themeId) {
        val prefs = SettingsPreferences.getPrefsPublic(context)
        val listener = SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
            if (key == null || key == SettingsPreferences.KEY_EMPHASIZE_SELECTED_CANDIDATE) {
                emphasizeCandidate = SettingsPreferences.emphasizeSelectedCandidate(context)
            }
            if (key == "keyboard_theme" && themeId == null) {
                currentThemeId = SettingsPreferences.getKeyboardTheme(context)
            }
        }
        prefs.registerOnSharedPreferenceChangeListener(listener)
        onDispose { prefs.unregisterOnSharedPreferenceChangeListener(listener) }
    }

    val effectiveThemeId = if (themeId != null) {
        themeId
    } else if (darkTheme) {
        configDarkThemeId.takeIf { it.isNotEmpty() } ?: currentThemeId
    } else {
        currentThemeId
    }
    // 设置端统一采用莱茵金属（Rheinmetall）双模工业配色（亮色拉丝钛金 / 暗色阳极枪灰 + 精密钢蓝），
    // 不受系统壁纸莫奈绿或旧键盘主题染色干扰；键盘区域仍由 LocalKeyboardPalette 独立渲染。
    val colorScheme = if (darkTheme) {
        generateColorScheme(
            seed = Color(0xFF3B82F6),
            seedContainer = Color(0xFF1B2D48),
            dark = true,
        )
    } else {
        generateColorScheme(
            seed = Color(0xFF1E40AF),
            seedContainer = Color(0xFFDCE7FA),
            dark = false,
        )
    }

    CompositionLocalProvider(
        LocalSelectedCandidateWeight provides (if (emphasizeCandidate) FontWeight.Medium else FontWeight.Normal),
        LocalKeyboardPalette provides resolveKeyboardPalette(effectiveThemeId, darkTheme),
        LocalDensity provides Density(
            density = LocalDensity.current.density,
            fontScale = 1.0f
        )
    ) {
        MaterialTheme(
            colorScheme = colorScheme,
            shapes = ZimeM3Shapes,
            typography = ZimeM3Typography,
            content = content
        )
    }
}
