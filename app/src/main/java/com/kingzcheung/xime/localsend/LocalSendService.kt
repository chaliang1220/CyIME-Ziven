package com.kingzcheung.xime.localsend

import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.provider.MediaStore
import android.provider.OpenableColumns
import com.kingzcheung.xime.platform.AndroidPlatform
import com.kingzcheung.xime.settings.LanUserDbSync
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.BufferedInputStream
import java.io.ByteArrayOutputStream
import java.net.DatagramPacket
import java.net.InetAddress
import java.net.MulticastSocket
import java.net.ServerSocket
import java.net.Socket
import java.net.URLDecoder
import java.security.MessageDigest
import java.security.SecureRandom
import java.security.cert.X509Certificate
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import javax.net.ssl.SSLContext
import javax.net.ssl.TrustManager
import javax.net.ssl.X509TrustManager

@Serializable
data class ZimeSyncAdvert(
    val v: Int = 1,
    val deviceId: String = "",
    val syncPort: Int = 0,
    val syncEnabled: Boolean = false,
    val role: String = "follower",
    val meshId: String? = null,
)

@Serializable
data class LocalSendDeviceInfo(
    val alias: String,
    val version: String = "2.1",
    val deviceModel: String? = null,
    val deviceType: String? = null,
    val fingerprint: String,
    val port: Int,
    @SerialName("protocol") val protocolName: String = "http",
    val download: Boolean = false,
    val announce: Boolean? = null,
    val zimeSync: ZimeSyncAdvert? = null,
)

data class LocalSendPeer(
    val fingerprint: String,
    val alias: String,
    val ip: String,
    val port: Int,
    val protocolName: String,
    val deviceModel: String,
    val deviceType: String,
    val lastSeenMs: Long,
    val zimeSync: ZimeSyncAdvert? = null,
)

data class LanPairingUiState(
    val requestId: String,
    val peerAlias: String,
    val code: String,
    val status: String, // pending | approved | rejected | error
    val message: String,
)

@Serializable
private data class FileMetadata(
    val id: String,
    val fileName: String,
    val size: Long,
    val fileType: String,
    val sha256: String? = null,
    val preview: String? = null,
)

@Serializable
private data class PrepareUploadRequest(
    val info: LocalSendDeviceInfo,
    val files: Map<String, FileMetadata>,
)

@Serializable
private data class PrepareUploadResponse(
    val sessionId: String,
    val files: Map<String, String>,
)

private data class IncomingSession(
    val sessionId: String,
    val senderAlias: String,
    val files: Map<String, FileMetadata>,
    val tokens: Map<String, String>,
)

/**
 * Android 内置 LocalSend Protocol v2.1 局域网快传服务：
 * - UDP 组播 224.0.0.167:53317 广播与发现，可被正经官方 LocalSend（Windows / macOS / iOS / Android）及 ZIME Mac 直接发现；
 * - 标准 `/api/localsend/v2/{info,register,prepare-upload,upload,cancel}` 服务端；
 * - 收到文本自动写剪贴板，收到图片存相册并写剪贴板，收到任意文件存 `Download/ZIME/`。
 */
object LocalSendService {
    private const val MULTICAST_GROUP = "224.0.0.167"
    private const val MULTICAST_PORT = 53317

    private val json = Json { ignoreUnknownKeys = true; encodeDefaults = true }
    private val ioPool = Executors.newCachedThreadPool { r -> Thread(r, "zime-localsend").apply { isDaemon = true } }

    @Volatile private var appContext: Context? = null
    @Volatile private var running = false
    @Volatile private var serverSocket: ServerSocket? = null
    @Volatile private var multicastSocket: MulticastSocket? = null
    @Volatile private var multicastLock: WifiManager.MulticastLock? = null
    @Volatile private var boundPort: Int = MULTICAST_PORT

    private val peerMap = ConcurrentHashMap<String, LocalSendPeer>()
    private val sessions = ConcurrentHashMap<String, IncomingSession>()

    private val _isRunning = MutableStateFlow(false)
    val isRunning: StateFlow<Boolean> = _isRunning

    private val _status = MutableStateFlow("未启动")
    val status: StateFlow<String> = _status

    private val _peers = MutableStateFlow<List<LocalSendPeer>>(emptyList())
    val peers: StateFlow<List<LocalSendPeer>> = _peers

    private val _lastEvent = MutableStateFlow<String?>(null)
    val lastEvent: StateFlow<String?> = _lastEvent

    private val _lanPairing = MutableStateFlow<LanPairingUiState?>(null)
    val lanPairing: StateFlow<LanPairingUiState?> = _lanPairing

    @Volatile private var pairingCancelled = false
    @Volatile private var activePairingReqId: String? = null

    private val lanHttpClient: OkHttpClient by lazy {
        val trustAll = object : X509TrustManager {
            override fun checkClientTrusted(chain: Array<out X509Certificate>?, authType: String?) {}
            override fun checkServerTrusted(chain: Array<out X509Certificate>?, authType: String?) {}
            override fun getAcceptedIssuers(): Array<X509Certificate> = emptyArray()
        }
        val ssl = SSLContext.getInstance("TLS").apply {
            init(null, arrayOf<TrustManager>(trustAll), SecureRandom())
        }
        OkHttpClient.Builder()
            .proxy(java.net.Proxy.NO_PROXY)
            .sslSocketFactory(ssl.socketFactory, trustAll)
            .hostnameVerifier { _, _ -> true }
            .connectTimeout(6, TimeUnit.SECONDS)
            .readTimeout(60, TimeUnit.SECONDS)
            .writeTimeout(120, TimeUnit.SECONDS)
            .build()
    }

    fun fingerprint(context: Context): String {
        val id = LanUserDbSync.deviceId(context)
        val digest = MessageDigest.getInstance("SHA-256").digest(("zime-localsend:$id").toByteArray(Charsets.UTF_8))
        return digest.joinToString("") { "%02x".format(it) }
    }

    fun alias(): String = "ZIME · ${LanUserDbSync.deviceName()}"

    fun meshId(pairingCode: String): String {
        val trimmed = pairingCode.trim()
        if (trimmed.length < 16) return ""
        val digest = MessageDigest.getInstance("SHA-256")
            .digest(("zime-mesh-v1:$trimmed").toByteArray(Charsets.UTF_8))
        return digest.take(6).joinToString("") { "%02x".format(it) }
    }

    fun currentPairingCode(context: Context): String {
        val app = context.applicationContext as? android.app.Application ?: return ""
        val store = com.kingzcheung.xime.plugin.PluginConfigStoreImpl(
            app,
            com.kingzcheung.xime.clipboard.sync.MacLanReconnect.PLUGIN,
        )
        return store.get("pairingCode")?.trim().orEmpty()
    }

    fun currentMeshId(context: Context): String = meshId(currentPairingCode(context))

    fun localInfo(context: Context, announce: Boolean? = null): LocalSendDeviceInfo {
        val mid = currentMeshId(context).takeIf { it.isNotEmpty() }
        return LocalSendDeviceInfo(
            alias = alias(),
            version = "2.1",
            deviceModel = Build.MODEL ?: "Android",
            deviceType = "mobile",
            fingerprint = fingerprint(context),
            port = boundPort,
            protocolName = "http",
            download = false,
            announce = announce,
            zimeSync = ZimeSyncAdvert(
                v = 1,
                deviceId = LanUserDbSync.deviceId(context),
                syncPort = 0,
                syncEnabled = false,
                role = if (LanUserDbSync.isHub(context)) "hub" else "follower",
                meshId = mid,
            ),
        )
    }

    fun start(context: Context) {
        appContext = context.applicationContext
        if (running) {
            scanNearby(context)
            return
        }
        running = true
        ioPool.execute { startTcpServer(context.applicationContext) }
        ioPool.execute { startUdpMulticast(context.applicationContext) }
    }

    fun stop() {
        running = false
        runCatching { serverSocket?.close() }
        runCatching { multicastSocket?.close() }
        runCatching { if (multicastLock?.isHeld == true) multicastLock?.release() }
        serverSocket = null
        multicastSocket = null
        multicastLock = null
        _isRunning.value = false
        _status.value = "已停止"
    }

    fun scanNearby(context: Context) {
        appContext = context.applicationContext
        if (!running) {
            start(context)
            return
        }
        ioPool.execute { sendMulticastAnnouncement(context.applicationContext, announce = true) }
    }

    private fun startTcpServer(context: Context) {
        var opened: ServerSocket? = null
        for (port in 53317..53322) {
            try {
                opened = ServerSocket(port).apply { reuseAddress = true }
                boundPort = port
                break
            } catch (_: Exception) {
            }
        }
        if (opened == null) {
            _isRunning.value = false
            _status.value = "端口 53317-53322 均被占用"
            return
        }
        serverSocket = opened
        _isRunning.value = true
        _status.value = "在线 · 端口 $boundPort（兼容官方 LocalSend）"
        ioPool.execute { sendMulticastAnnouncement(context, announce = true) }

        while (running) {
            val client = try { opened.accept() } catch (_: Exception) { break }
            ioPool.execute { handleHttpClient(context, client) }
        }
    }

    private fun handleHttpClient(context: Context, socket: Socket) {
        socket.use { s ->
            s.soTimeout = 30_000
            val input = BufferedInputStream(s.getInputStream())
            val headerBytes = ByteArrayOutputStream()
            var prev3 = 0; var prev2 = 0; var prev1 = 0
            while (true) {
                val b = input.read()
                if (b == -1) return
                headerBytes.write(b)
                if (prev3 == '\r'.code && prev2 == '\n'.code && prev1 == '\r'.code && b == '\n'.code) break
                prev3 = prev2; prev2 = prev1; prev1 = b
                if (headerBytes.size() > 32768) return
            }
            val headerText = headerBytes.toString("UTF-8")
            val lines = headerText.split("\r\n")
            val reqParts = lines.firstOrNull()?.split(" ") ?: return
            if (reqParts.size < 2) return
            val method = reqParts[0].uppercase(Locale.US)
            val target = reqParts[1]
            val path = target.substringBefore('?')
            val query = parseQuery(target.substringAfter('?', ""))
            var contentLength = 0
            for (line in lines.drop(1)) {
                val idx = line.indexOf(':')
                if (idx > 0 && line.substring(0, idx).trim().equals("content-length", ignoreCase = true)) {
                    contentLength = line.substring(idx + 1).trim().toIntOrNull() ?: 0
                }
            }
            if (contentLength > 128_000_000) {
                writeHttpResponse(s, 413, "Payload Too Large", "")
                return
            }
            val body = ByteArray(contentLength)
            var readTotal = 0
            while (readTotal < contentLength) {
                val n = input.read(body, readTotal, contentLength - readTotal)
                if (n <= 0) break
                readTotal += n
            }
            val remoteIp = s.inetAddress.hostAddress?.removePrefix("::ffff:") ?: "127.0.0.1"

            when {
                method == "GET" && path == "/api/localsend/v2/info" -> {
                    writeHttpResponse(s, 200, "OK", json.encodeToString(localInfo(context)))
                }
                method == "POST" && path == "/api/localsend/v2/register" -> {
                    runCatching { json.decodeFromString<LocalSendDeviceInfo>(body.toString(Charsets.UTF_8)) }
                        .getOrNull()?.let { recordPeer(context, it, remoteIp) }
                    writeHttpResponse(s, 200, "OK", json.encodeToString(localInfo(context)))
                }
                method == "POST" && path == "/api/localsend/v2/prepare-upload" -> {
                    val req = runCatching { json.decodeFromString<PrepareUploadRequest>(body.toString(Charsets.UTF_8)) }.getOrNull()
                    if (req == null) {
                        writeHttpResponse(s, 400, "Bad Request", "")
                        return
                    }
                    recordPeer(context, req.info, remoteIp)
                    val sid = UUID.randomUUID().toString()
                    val tokens = req.files.keys.associateWith { UUID.randomUUID().toString().replace("-", "") }
                    sessions[sid] = IncomingSession(sid, req.info.alias, req.files, tokens)
                    writeHttpResponse(s, 200, "OK", json.encodeToString(PrepareUploadResponse(sid, tokens)))
                }
                method == "POST" && path == "/api/localsend/v2/upload" -> {
                    val sid = query["sessionId"]
                    val fid = query["fileId"]
                    val token = query["token"]
                    val session = sid?.let { sessions[it] }
                    val meta = if (session != null && fid != null && session.tokens[fid] == token) session.files[fid] else null
                    if (session == null || meta == null) {
                        writeHttpResponse(s, 403, "Forbidden", "")
                        return
                    }
                    handleReceivedFile(context, session.senderAlias, meta, body)
                    writeHttpResponse(s, 200, "OK", "")
                }
                method == "POST" && path == "/api/localsend/v2/cancel" -> {
                    query["sessionId"]?.let { sessions.remove(it) }
                    writeHttpResponse(s, 200, "OK", "")
                }
                else -> writeHttpResponse(s, 404, "Not Found", "")
            }
        }
    }

    private fun handleReceivedFile(context: Context, sender: String, meta: FileMetadata, data: ByteArray) {
        val time = SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(Date())
        val lowerType = meta.fileType.lowercase(Locale.US)
        val lowerName = meta.fileName.lowercase(Locale.US)
        if (lowerType.startsWith("text/plain") && data.size <= 65536) {
            val text = data.toString(Charsets.UTF_8)
            val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            cm?.setPrimaryClip(ClipData.newPlainText("ZIME LocalSend", text))
            _lastEvent.value = "[$time] 收到「$sender」文本（已写入剪贴板）：${text.take(28)}"
            return
        }
        val isImage = lowerType.startsWith("image/") || lowerName.endsWith(".png") || lowerName.endsWith(".jpg") || lowerName.endsWith(".jpeg") || lowerName.endsWith(".webp")
        val safeName = meta.fileName.replace("/", "_")
        runCatching {
            if (isImage) {
                val values = ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME, safeName)
                    put(MediaStore.Images.Media.MIME_TYPE, if (lowerType.startsWith("image/")) lowerType else "image/png")
                    if (AndroidPlatform.mediaStoreDownloads) {
                        put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/ZIME")
                    }
                }
                val uri = context.contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                if (uri != null) {
                    context.contentResolver.openOutputStream(uri)?.use { it.write(data) }
                    val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
                    cm?.setPrimaryClip(ClipData.newUri(context.contentResolver, "ZIME LocalSend 图片", uri))
                }
                _lastEvent.value = "[$time] 收到「$sender」图片「$safeName」（已存相册并写入剪贴板）"
            } else if (AndroidPlatform.mediaStoreDownloads) {
                val values = ContentValues().apply {
                    put(MediaStore.Downloads.DISPLAY_NAME, safeName)
                    put(MediaStore.Downloads.MIME_TYPE, lowerType.ifBlank { "application/octet-stream" })
                    put(MediaStore.Downloads.RELATIVE_PATH, "Download/ZIME")
                }
                val uri = context.contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                if (uri != null) {
                    context.contentResolver.openOutputStream(uri)?.use { it.write(data) }
                }
                _lastEvent.value = "[$time] 收到「$sender」文件「$safeName」（Download/ZIME · ${data.size / 1024} KB）"
            }
        }
    }

    private fun startUdpMulticast(context: Context) {
        try {
            val wm = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            val lock = wm?.createMulticastLock("zime-localsend")?.apply {
                setReferenceCounted(false)
                acquire()
            }
            multicastLock = lock

            val group = InetAddress.getByName(MULTICAST_GROUP)
            val sock = MulticastSocket(MULTICAST_PORT).apply {
                reuseAddress = true
                joinGroup(group)
            }
            multicastSocket = sock
            sendMulticastAnnouncement(context, announce = true)

            val buf = ByteArray(8192)
            while (running) {
                val pkt = DatagramPacket(buf, buf.size)
                try { sock.receive(pkt) } catch (_: Exception) { break }
                val text = String(pkt.data, pkt.offset, pkt.length, Charsets.UTF_8)
                val info = runCatching { json.decodeFromString<LocalSendDeviceInfo>(text) }.getOrNull() ?: continue
                if (info.fingerprint == fingerprint(context)) continue
                val ip = pkt.address?.hostAddress?.removePrefix("::ffff:") ?: continue
                recordPeer(context, info, ip)
                if (info.announce == true) {
                    sendMulticastAnnouncement(context, announce = false)
                }
            }
        } catch (_: Exception) {
        }
    }

    private fun sendMulticastAnnouncement(context: Context, announce: Boolean) {
        runCatching {
            val payload = json.encodeToString(localInfo(context, announce = announce)).toByteArray(Charsets.UTF_8)
            val group = InetAddress.getByName(MULTICAST_GROUP)
            val pkt = DatagramPacket(payload, payload.size, group, MULTICAST_PORT)
            val sock = multicastSocket
            if (sock != null && !sock.isClosed) {
                sock.send(pkt)
            } else {
                MulticastSocket().use { it.send(pkt) }
            }
        }
    }

    @Volatile private var lastMeshFailoverMs: Long = 0L

    private fun recordPeer(context: Context, info: LocalSendDeviceInfo, ip: String) {
        if (info.fingerprint == fingerprint(context)) return
        peerMap[info.fingerprint] = LocalSendPeer(
            fingerprint = info.fingerprint,
            alias = info.alias,
            ip = ip,
            port = info.port,
            protocolName = info.protocolName,
            deviceModel = info.deviceModel ?: "LocalSend",
            deviceType = info.deviceType ?: "desktop",
            lastSeenMs = System.currentTimeMillis(),
            zimeSync = info.zimeSync,
        )
        _peers.value = peerMap.values.sortedByDescending { it.lastSeenMs }
        // Transitive auto-mesh failover: if our primary paired host is offline and another
        // desktop in the exact same meshId is online on LAN, auto-connect with our shared key!
        val zs = info.zimeSync
        val myMesh = currentMeshId(context)
        val myCode = currentPairingCode(context)
        if (zs != null &&
            zs.syncPort > 0 &&
            myMesh.isNotEmpty() &&
            !myCode.startsWith("zm2-") && myCode.length >= 16 &&
            zs.meshId == myMesh &&
            LanUserDbSync.connectionState.value == LanUserDbSync.ConnectionState.OFFLINE
        ) {
            val now = System.currentTimeMillis()
            if (now - lastMeshFailoverMs > 15_000L) {
                lastMeshFailoverMs = now
                val nextUrl = "http://$ip:${zs.syncPort}"
                val app = context.applicationContext as? android.app.Application
                if (app != null) {
                    runCatching {
                        com.kingzcheung.xime.clipboard.sync.MacLanReconnect.savePairing(app, nextUrl, myCode)
                        com.kingzcheung.xime.settings.SettingsPreferences.authorizePluginHost(
                            app,
                            com.kingzcheung.xime.clipboard.sync.MacLanReconnect.PLUGIN,
                            ip,
                        )
                        _lastEvent.value = "同网自动切换至在线电脑「${info.alias}」($nextUrl)"
                    }
                    ioPool.execute {
                        runCatching {
                            kotlinx.coroutines.runBlocking {
                                LanUserDbSync.probeConnection(app)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Zero-QR 6-digit LAN Sync Pairing over LocalSend HTTP

    fun cancelLanPairing() {
        pairingCancelled = true
        activePairingReqId = null
        _lanPairing.value = null
    }

    fun requestLanPairing(
        context: Context,
        peer: LocalSendPeer,
        onApproved: (serverUrl: String, pairingCode: String, deviceId: String, deviceName: String) -> Unit,
    ) {
        val appCtx = context.applicationContext
        pairingCancelled = false
        val reqId = UUID.randomUUID().toString()
        activePairingReqId = reqId
        val rng = SecureRandom()
        val code = buildString { repeat(6) { append(rng.nextInt(10)) } }
        _lanPairing.value = LanPairingUiState(
            requestId = reqId,
            peerAlias = peer.alias,
            code = code,
            status = "pending",
            message = "请在「${peer.alias}」上核对 6 位确认码并点击「同意配对」",
        )
        ioPool.execute {
            try {
                val scheme = if (peer.protocolName.equals("https", ignoreCase = true)) "https" else "http"
                val base = "$scheme://${peer.ip}:${peer.port}"
                val payload = org.json.JSONObject()
                    .put("requestId", reqId)
                    .put("fromDeviceId", LanUserDbSync.deviceId(appCtx))
                    .put("fromAlias", alias())
                    .put("fromPlatform", "android")
                    .put("fromSyncPort", 0)
                    .put("code", code)
                    .toString()
                val req = Request.Builder()
                    .url("$base/api/zime/v1/pair/request")
                    .post(payload.toRequestBody("application/json; charset=utf-8".toMediaType()))
                    .build()
                lanHttpClient.newCall(req).execute().use { r ->
                    if (r.code != 200 && r.code != 202) {
                        error("对方暂不支持免扫码配对 (HTTP ${r.code})，请更新电脑端 ZIME")
                    }
                }
                val deadline = System.currentTimeMillis() + 120_000L
                while (System.currentTimeMillis() < deadline) {
                    if (pairingCancelled || activePairingReqId != reqId) return@execute
                    Thread.sleep(1100L)
                    if (pairingCancelled || activePairingReqId != reqId) return@execute
                    val pollReq = Request.Builder()
                        .url("$base/api/zime/v1/pair/status?requestId=$reqId")
                        .get()
                        .build()
                    val (httpCode, bodyText) = lanHttpClient.newCall(pollReq).execute().use { r ->
                        r.code to r.body.string()
                    }
                    if (httpCode == 404) error("配对请求已过期，请重试")
                    if (httpCode != 200) continue
                    val obj = org.json.JSONObject(bodyText)
                    when (obj.optString("status")) {
                        "rejected" -> error("对方拒绝了配对请求")
                        "approved" -> {
                            val syncPort = obj.optInt("syncPort", 18740)
                            val pairingCode = obj.optString("pairingCode", "")
                            if (pairingCode.length < 16) error("对方返回的配对码无效")
                            val serverUrl = "http://${peer.ip}:$syncPort"
                            val devId = obj.optString("deviceId", peer.zimeSync?.deviceId ?: peer.fingerprint)
                            val devName = obj.optString("deviceName", peer.alias)
                            onApproved(serverUrl, pairingCode, devId, devName)
                            _lanPairing.value = LanPairingUiState(
                                requestId = reqId,
                                peerAlias = devName,
                                code = code,
                                status = "approved",
                                message = "配对成功，已连接到「$devName」",
                            )
                            _lastEvent.value = "已免扫码配对「$devName」($serverUrl)"
                            Thread.sleep(1500L)
                            if (activePairingReqId == reqId) _lanPairing.value = null
                            return@execute
                        }
                    }
                }
                error("等待电脑确认超时（120 秒），请在电脑端点击「同意配对」")
            } catch (e: Exception) {
                if (!pairingCancelled && activePairingReqId == reqId) {
                    _lanPairing.value = LanPairingUiState(
                        requestId = reqId,
                        peerAlias = peer.alias,
                        code = code,
                        status = "error",
                        message = e.message ?: "免扫码配对失败",
                    )
                }
            }
        }
    }

    // MARK: - Outbound Sender

    suspend fun sendText(context: Context, peer: LocalSendPeer, text: String): Result<String> = withContext(Dispatchers.IO) {
        val bytes = text.toByteArray(Charsets.UTF_8)
        val meta = FileMetadata(
            id = UUID.randomUUID().toString(),
            fileName = "message.txt",
            size = bytes.size.toLong(),
            fileType = "text/plain",
            preview = text,
        )
        sendBinary(context, peer, meta, bytes)
    }

    suspend fun sendUri(context: Context, peer: LocalSendPeer, uri: Uri): Result<String> = withContext(Dispatchers.IO) {
        runCatching {
            val cr = context.contentResolver
            var name = "file_${System.currentTimeMillis()}"
            cr.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    c.getString(0)?.takeIf { it.isNotBlank() }?.let { name = it }
                }
            }
            val mime = cr.getType(uri) ?: "application/octet-stream"
            val bytes = cr.openInputStream(uri)?.use { it.readBytes() } ?: error("无法读取所选文件")
            val meta = FileMetadata(
                id = UUID.randomUUID().toString(),
                fileName = name,
                size = bytes.size.toLong(),
                fileType = mime,
            )
            sendBinary(context, peer, meta, bytes).getOrThrow()
        }
    }

    private fun sendBinary(context: Context, peer: LocalSendPeer, meta: FileMetadata, data: ByteArray): Result<String> = runCatching {
        val scheme = if (peer.protocolName.equals("https", ignoreCase = true)) "https" else "http"
        val base = "$scheme://${peer.ip}:${peer.port}"
        val prepBody = json.encodeToString(PrepareUploadRequest(localInfo(context), mapOf(meta.id to meta)))
            .toRequestBody("application/json; charset=utf-8".toMediaType())
        val prepReq = Request.Builder().url("$base/api/localsend/v2/prepare-upload").post(prepBody).build()
        val prepResp = lanHttpClient.newCall(prepReq).execute().use { r ->
            if (r.code == 403) error("对方拒绝了接收")
            if (!r.isSuccessful) error("握手失败 (HTTP ${r.code})")
            json.decodeFromString<PrepareUploadResponse>(r.body.string())
        }
        val token = prepResp.files[meta.id] ?: error("对方未返回上传令牌")
        val upUrl = "$base/api/localsend/v2/upload?sessionId=${prepResp.sessionId}&fileId=${meta.id}&token=$token"
        val upReq = Request.Builder()
            .url(upUrl)
            .post(data.toRequestBody("application/octet-stream".toMediaType()))
            .build()
        lanHttpClient.newCall(upReq).execute().use { r ->
            if (!r.isSuccessful) error("上传失败 (HTTP ${r.code})")
        }
        val time = SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(Date())
        val msg = "[$time] 已发送「${meta.fileName}」至 ${peer.alias}"
        _lastEvent.value = msg
        msg
    }

    private fun writeHttpResponse(socket: Socket, status: Int, text: String, body: String) {
        val bytes = body.toByteArray(Charsets.UTF_8)
        val header = "HTTP/1.1 $status $text\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: ${bytes.size}\r\nConnection: close\r\n\r\n"
        socket.getOutputStream().apply {
            write(header.toByteArray(Charsets.UTF_8))
            write(bytes)
            flush()
        }
    }

    private fun parseQuery(qs: String): Map<String, String> {
        if (qs.isEmpty()) return emptyMap()
        return qs.split('&').mapNotNull { part ->
            val idx = part.indexOf('=')
            if (idx <= 0) null
            else URLDecoder.decode(part.substring(0, idx), "UTF-8") to URLDecoder.decode(part.substring(idx + 1), "UTF-8")
        }.toMap()
    }
}
