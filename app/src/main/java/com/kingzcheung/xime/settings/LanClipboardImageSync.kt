package com.kingzcheung.xime.settings

import com.kingzcheung.xime.clipboard.sync.MacLanReconnect
import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.graphics.ImageDecoder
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
            check(!MacLanReconnect.sharingPaused(context)) { "已暂停分享" }
            val (serverUrl, pairingCode) = LanUserDbSync.configuredEndpoint(context)
                ?: error("尚未配对电脑，请先扫码连接")
            val (payload, mime) = encodeImage(context, imageUri)
            val auth = "Basic " + Base64.encodeToString("zime:$pairingCode".toByteArray(Charsets.UTF_8), Base64.NO_WRAP)
            check(MacLanReconnect.checkEndpoint(context, serverUrl, pairingCode)) { "正在重新连接已配对的电脑" }
            val conn = (URL("$serverUrl/api/clipboard/image").openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                requestMethod = "PUT"
                connectTimeout = 4000
                readTimeout = 15000
                doOutput = true
                setRequestProperty("Authorization", auth)
                setRequestProperty("Content-Type", mime)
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
            check(MacLanReconnect.checkEndpoint(context, serverUrl, pairingCode)) { "正在重新连接已配对的电脑" }
            val conn = (URL("$serverUrl/api/clipboard/image").openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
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

    // Decode at the target size and apply EXIF rotation before sending. Never forward
    // arbitrary bytes from an exported share target, even if the sender claims image/*.
    private fun encodeImage(context: Context, uri: Uri): Pair<ByteArray, String> {
        val source = ImageDecoder.createSource(context.contentResolver, uri)
        val bitmap = ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            val size = info.size
            val scale = minOf(1.0, MAX_DIMENSION.toDouble() / maxOf(size.width, size.height))
            decoder.setTargetSize((size.width * scale).toInt().coerceAtLeast(1),
                (size.height * scale).toInt().coerceAtLeast(1))
        }
        try {
            val out = ByteArrayOutputStream()
            if (bitmap.hasAlpha() && bitmap.compress(Bitmap.CompressFormat.PNG, 100, out) && out.size() <= MAX_BYTES)
                return out.toByteArray() to "image/png"
            for (quality in 90 downTo 42 step 12) {
                out.reset()
                if (bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out) && out.size() <= MAX_BYTES)
                    return out.toByteArray() to "image/jpeg"
            }
            error("图片过大，请缩小后重试")
        } finally {
            bitmap.recycle()
        }
    }
}
