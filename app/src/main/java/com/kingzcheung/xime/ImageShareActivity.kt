package com.kingzcheung.xime

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.core.content.IntentCompat
import androidx.lifecycle.lifecycleScope
import com.kingzcheung.xime.settings.LanClipboardImageSync
import kotlinx.coroutines.launch

/** A single share goes to the paired Mac. No settings navigation or local clipboard write. */
class ImageShareActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState != null) { finish(); return }
        val image = sharedImage(intent)
        if (image == null || image.authority == "$packageName.fileprovider") {
            done("无法读取图片，请一次分享一张图片")
            return
        }
        lifecycleScope.launch {
            val result = LanClipboardImageSync.pushImageToMac(this@ImageShareActivity, image)
            done(result.fold({ "已发送到 Mac 剪贴板，可按 ⌘V 粘贴" }, { error ->
                when (error) {
                    is IllegalStateException -> error.message ?: "图片发送失败"
                    is android.graphics.ImageDecoder.DecodeException, is SecurityException,
                    is java.io.FileNotFoundException -> "无法读取分享的图片"
                    else -> "图片发送失败，请检查 Mac 同步服务和 Wi-Fi 连接"
                }
            }))
        }
    }

    private fun done(message: String) {
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show()
        finish()
    }

    companion object {
        internal fun sharedImage(intent: Intent): Uri? = runCatching {
            if (intent.action != Intent.ACTION_SEND || !intent.type.orEmpty().startsWith("image/")) return null
            val clip = intent.clipData
            if (clip != null && clip.itemCount != 1) return null
            val uri = IntentCompat.getParcelableExtra(intent, Intent.EXTRA_STREAM, Uri::class.java)
                ?: clip?.getItemAt(0)?.uri
            uri?.takeIf { it.scheme == "content" && !it.authority.isNullOrEmpty() }
        }.getOrNull()
    }
}
