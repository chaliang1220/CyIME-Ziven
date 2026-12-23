package com.kingzcheung.xime.ui.render

import android.graphics.Bitmap
import android.graphics.Canvas
import androidx.activity.ComponentActivity
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.speech.VoiceAiPolisher
import com.kingzcheung.xime.ui.settings.VoiceAiTextProcessingSection
import com.kingzcheung.xime.ui.settings.searchSettings
import com.kingzcheung.xime.ui.theme.XimeTheme
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

@RunWith(AndroidJUnit4::class)
@Config(sdk = [34], application = android.app.Application::class, qualifiers = "zh-rCN-w360dp-h920dp-xhdpi")
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class SpeechOnlineCorrectionRenderTest {
    @get:Rule
    val rule = createAndroidComposeRule<ComponentActivity>()

    @Test
    fun unifiedVoiceAiTextProcessingSectionRendersAllModesOneConfigAndTimeoutOnlyInCorrection() {
        val ctx = rule.activity
        SettingsPreferences.setSttUseLocal(ctx, true)
        VoiceAiPolisher.save(
            ctx,
            VoiceAiPolisher.Config(
                enabled = true,
                baseUrl = "https://api.deepseek.com/v1",
                apiKey = "sk-render-key-919",
                model = "deepseek-chat",
                style = VoiceAiPolisher.Style.CORRECT,
            ),
        )
        SettingsPreferences.setSttOnlineCorrectionTimeoutMs(ctx, 600)

        rule.setContent {
            XimeTheme {
                Column(Modifier.verticalScroll(rememberScrollState())) {
                    VoiceAiTextProcessingSection()
                }
            }
        }

        rule.onNodeWithText("AI 文本处理").assertIsDisplayed()
        rule.onNodeWithText("语音识别后自动 AI 文本处理").assertIsDisplayed()
        VoiceAiPolisher.Style.entries.forEach { mode ->
            rule.onNodeWithTag("speech-ai-mode-${mode.id}").performScrollTo().assertIsDisplayed()
            rule.onNodeWithText(mode.label).assertIsDisplayed()
        }
        rule.onNodeWithTag("speech-ai-mode-correct").performScrollTo().performClick()
        rule.onNodeWithText("校正等待上限").performScrollTo().assertIsDisplayed()
        rule.onNodeWithTag("speech-ai-timeout:200").performScrollTo().assertIsDisplayed().assertIsEnabled()
        rule.onNodeWithTag("speech-ai-timeout:600").performScrollTo().assertIsDisplayed().assertIsEnabled()
        rule.onNodeWithTag("speech-ai-timeout:1000").performScrollTo().assertIsDisplayed().assertIsEnabled()

        rule.onNodeWithTag("speech-ai-mode-smooth").performScrollTo().performClick()
        rule.onNodeWithTag("speech-ai-timeout:600").assertDoesNotExist()

        rule.onNodeWithText("快捷厂商预设").performScrollTo().assertIsDisplayed()
        rule.onNodeWithTag("speech-ai-preset-DeepSeek").performScrollTo().assertIsDisplayed()
        rule.onNodeWithTag("speech-ai-url").performScrollTo().assertIsDisplayed()
        rule.onNodeWithTag("speech-ai-key").performScrollTo().assertIsDisplayed()
        rule.onNodeWithTag("speech-ai-model").performScrollTo().assertIsDisplayed()
        rule.onNodeWithTag("speech-ai-status").performScrollTo().assertIsDisplayed()
        rule.onNodeWithTag("speech-ai-test").performScrollTo().assertIsDisplayed().assertIsEnabled()

        assertTrue(searchSettings("润色").any { it.title == "语音与 AI 润色" })

        System.getenv("ZIME_RENDER_OUT")?.let { outDir ->
            File(outDir).mkdirs()
            rule.runOnIdle {
                val view = rule.activity.window.decorView
                val bitmap = Bitmap.createBitmap(view.width, view.height, Bitmap.Config.ARGB_8888)
                view.draw(Canvas(bitmap))
                File(outDir, "online-text-correction.png").outputStream().use {
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
                }
            }
        }
    }
}
