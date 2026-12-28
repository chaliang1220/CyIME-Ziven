package com.kingzcheung.xime.ui.settings

import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import com.kingzcheung.xime.BuildConfig
import com.kingzcheung.xime.platform.AndroidPlatform

private const val ZIME_REPO_URL = "https://github.com/chaliang1220/CyIME-Ziven"

private const val CYIME_URL = "https://github.com/Cyletix/CyIME"

data class LicenseItem(
    val name: String,
    val license: String,
    val url: String
)

data class LicenseGroup(
    val title: String,
    val items: List<LicenseItem>
)

object AppInfo {
    val versionName: String = BuildConfig.VERSION_NAME
    val versionCode: Int = BuildConfig.VERSION_CODE
    val gitHash: String = BuildConfig.GIT_HASH

    val androidVersion: String = AndroidPlatform.versionLabel
    val deviceModel: String = AndroidPlatform.deviceLabel

    val licenseGroups: List<LicenseGroup> = listOf(
        LicenseGroup(
            title = "应用与上游",
            items = listOf(
                LicenseItem("ZIME（本 fork）", "GPL-3.0", ZIME_REPO_URL),
                LicenseItem("CyIME（上游）", "GPL-3.0", CYIME_URL),
                LicenseItem("Xime（CyIME 的上游）", "GPL-3.0", "https://github.com/ximeiorg/Xime"),
            )
        ),
        LicenseGroup(
            title = "输入与语言",
            items = listOf(
                LicenseItem("Rime / librime", "BSD-3-Clause", "https://github.com/rime/librime"),
                LicenseItem("OpenCC", "Apache-2.0", "https://github.com/BYVoid/OpenCC"),
                LicenseItem("Boost", "BSL-1.0", "https://www.boost.org"),
                LicenseItem("KaTeX", "MIT", "https://github.com/KaTeX/KaTeX"),
                LicenseItem("azooKey", "MIT", "https://github.com/azooKey/AzooKeyKanaKanjiConverter"),
                LicenseItem("slimt（离线翻译）", "GPL-2.0", "https://github.com/jerinphilip/slimt"),
            )
        ),
        LicenseGroup(
            title = "语音与模型",
            items = listOf(
                LicenseItem("sherpa-onnx", "Apache-2.0", "https://github.com/k2-fsa/sherpa-onnx"),
                LicenseItem("ONNX Runtime", "MIT", "https://github.com/microsoft/onnxruntime"),
                LicenseItem("SenseVoice 模型", "FunASR 模型许可", "https://github.com/FunAudioLLM/SenseVoice"),
                LicenseItem("Paraformer 模型", "Apache-2.0", "https://github.com/modelscope/FunASR"),
                LicenseItem("Silero VAD", "MIT", "https://github.com/snakers4/silero-vad"),
            )
        ),
        LicenseGroup(
            title = "字体与资源",
            items = listOf(
                LicenseItem("Plangothic（ZIME Han Ext 字体）", "SIL OFL 1.1",
                    "https://github.com/Fitzgerald-Porthmouth-Koenigsegg/Plangothic-Project"),
            )
        ),
        LicenseGroup(
            title = "界面与运行库",
            items = listOf(
                LicenseItem("Kotlin", "Apache-2.0", "https://kotlinlang.org"),
                LicenseItem("Jetpack Compose", "Apache-2.0", "https://developer.android.com/jetpack/compose"),
                LicenseItem("AndroidX", "Apache-2.0", "https://developer.android.com/jetpack/androidx"),
                LicenseItem("Navigation Compose", "Apache-2.0",
                    "https://developer.android.com/jetpack/compose/navigation"),
                LicenseItem("Lifecycle", "Apache-2.0",
                    "https://developer.android.com/jetpack/androidx/releases/lifecycle"),
                LicenseItem("Material Design Icons", "Apache-2.0", "https://fonts.google.com/icons"),
                LicenseItem("OkHttp", "Apache-2.0", "https://square.github.io/okhttp/"),
                LicenseItem("Coil", "Apache-2.0", "https://github.com/coil-kt/coil"),
                LicenseItem("ZXing", "Apache-2.0", "https://github.com/zxing/zxing"),
                LicenseItem("CameraX", "Apache-2.0", "https://developer.android.com/jetpack/androidx/releases/camera"),
                LicenseItem("sora-editor", "LGPL-2.1", "https://github.com/Rosemoe/sora-editor"),
                LicenseItem("Apache Commons Compress", "Apache-2.0",
                    "https://commons.apache.org/proper/commons-compress/"),
            )
        ),
    )

    val dependencies: List<LicenseItem> = licenseGroups.flatMap { it.items }
}
