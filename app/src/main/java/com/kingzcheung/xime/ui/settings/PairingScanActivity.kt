package com.kingzcheung.xime.ui.settings

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.isSystemInDarkTheme
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.ui.i18n.ProvideUiTranslations
import com.kingzcheung.xime.ui.theme.XimeTheme

/** Hosts the existing camera QR scanner for the Flutter clipboard sync page. */
class PairingScanActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            ProvideUiTranslations {
                val darkMode = SettingsPreferences.getEffectiveDarkMode(this)
                val darkTheme = when (darkMode) {
                    2 -> isSystemInDarkTheme()
                    1 -> true
                    else -> false
                }
                XimeTheme(
                    darkTheme = darkTheme,
                    themeId = SettingsPreferences.getKeyboardTheme(this),
                ) {
                    WindowsPairingScanner(
                        onDismiss = {
                            setResult(RESULT_CANCELED)
                            finish()
                        },
                        onCode = { code ->
                            setResult(
                                RESULT_OK,
                                Intent().putExtra(EXTRA_CODE, code),
                            )
                            finish()
                        },
                    )
                }
            }
        }
    }

    companion object {
        const val EXTRA_CODE = "pairing_code"
    }
}
