package com.kingzcheung.xime.settings

import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.provider.MediaStore
import android.util.Base64
import com.kingzcheung.xime.platform.AndroidPlatform
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL

/**
 * 局域网图片剪贴板同步（对接 macOS `GET / PUT /api/clipboard/image`）：
 * - 手机选图推送到电脑剪贴板（自动缩放压缩 ≤ 4MB，电脑直接 ⌘V 粘贴）；
 * - 从电脑剪贴板拉取最新截图并写入系统相册（Pictures/ZIME）与本机剪贴板 URI。
 */
internal object LanClipboardImageSync {
    private const val MAX_DIMENSION = 1920
    private const val MAX_BYTES = 4_500_000

    suspend fun pushImageToMac(context: Context, imageUri: Uri): Result<String> = withContext(Dispatchers.IO) {
        runCatching {
            val (serverUrl, pairingCode) = LanUserDbSync.configuredEndpoint(context)
                ?: error("尚未配对电脑，请先扫码连接")
            val rawBytes = context.contentResolver.openInputStream(imageUri)?.use { it.readBytes() }
                ?: error("无法读取所选图片")
            val payload = compressIfNeeded(rawBytes)
            val auth = "Basic " + Base64.encodeToString("zime:$pairingCode".toByteArray(Charsets.UTF_8), Base64.NO_WRAP)
            val conn = (URL("$serverUrl/api/clipboard/image").openConnection() as HttpURLConnection).apply {
                requestMethod = "PUT"
                connectTimeout = 4000
                readTimeout = 15000
                doOutput = true
                setRequestProperty("Authorization", auth)
                setRequestProperty("Content-Type", "image/jpeg")
                setFixedLengthStreamingMode(payload.size)
            }
            try {
                conn.outputStream.use { it.write(payload) }
                when (val code = conn.responseCode) {
                    in 200..299 -> "已发送到电脑剪贴板（${payload.size / 1024} KB），电脑可直接 ⌘V 粘贴"
                    401 -> error("配对码不匹配，请重新扫码")
                    403 -> error("电脑端未开启接收手机剪贴板")
                    else -> error("电脑端返回 HTTP $code")
                }
            } finally {
                conn.disconnect()
            }
        }
    }

    suspend fun pullImageFromMac(context: Context): Result<String> = withContext(Dispatchers.IO) {
        runCatching {
            val (serverUrl, pairingCode) = LanUserDbSync.configuredEndpoint(context)
                ?: error("尚未配对电脑，请先扫码连接")
            val auth = "Basic " + Base64.encodeToString("zime:$pairingCode".toByteArray(Charsets.UTF_8), Base64.NO_WRAP)
            val conn = (URL("$serverUrl/api/clipboard/image").openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 4000
                readTimeout = 15000
                setRequestProperty("Authorization", auth)
            }
            val (bytes, mime) = try {
                when (val code = conn.responseCode) {
                    204 -> error("电脑剪贴板当前没有图片")
                    401 -> error("配对码不匹配，请重新扫码")
                    403 -> error("电脑端未开启发送剪贴板")
                    in 200..299 -> conn.inputStream.use { it.readBytes() } to (conn.contentType ?: "image/png")
                    else -> error("电脑端返回 HTTP $code")
                }
            } finally {
                conn.disconnect()
            }
            if (bytes.isEmpty()) error("收到空图片")

            val ext = if (mime.contains("jpeg") || mime.contains("jpg")) "jpg" else "png"
            val name = "ZIME-Mac-${System.currentTimeMillis()}.$ext"
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, name)
                put(MediaStore.Images.Media.MIME_TYPE, if (ext == "jpg") "image/jpeg" else "image/png")
                if (AndroidPlatform.mediaStoreDownloads) {
                    put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/ZIME")
                }
            }
            val uri = context.contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                ?: error("无法写入相册")
            context.contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                ?: error("无法保存图片内容")

            val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            cm?.setPrimaryClip(ClipData.newUri(context.contentResolver, "ZIME Mac 图片", uri))
            "已拉取电脑图片（${bytes.size / 1024} KB）并存入相册与剪贴板"
        }
    }

    private fun compressIfNeeded(raw: ByteArray): ByteArray {
        if (raw.size <= 1_200_000) return raw
        val bmp = BitmapFactory.decodeByteArray(raw, 0, raw.size) ?: return raw
        val scale = minOf(1f, MAX_DIMENSION.toFloat() / maxOf(bmp.width, bmp.height).coerceAtLeast(1))
        val target = if (scale < 0.99f) {
            Bitmap.createScaledBitmap(bmp, (bmp.width * scale).toInt(), (bmp.height * scale).toInt(), true)
        } else {
            bmp
        }
        val out = ByteArrayOutputStream()
        var quality = 88
        do {
            out.reset()
            target.compress(Bitmap.CompressFormat.JPEG, quality, out)
            quality -= 12
        } while (out.size() > MAX_BYTES && quality >= 40)
        if (target !== bmp) target.recycle()
        bmp.recycle()
        return out.toByteArray()
    }
}
