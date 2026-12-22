package com.kingzcheung.xime.settings

import android.app.Application
import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.util.Base64
import com.kingzcheung.xime.plugin.PluginConfigStoreImpl
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * 局域网双向同步「用户词典与动态调频（userdb）+ 自定义短语」：
 * 复用扫码配对写入的 macOS 局域网地址与配对码，调用 POST /api/userdb/sync 实现增量合并（不互相覆盖）。
 */
internal object LanUserDbSync {
    private const val PLUGIN_ID = "com.zime.plugin.windows_clipboard"
    private const val PREF_LAST_SYNC_MS = "lan_userdb_last_sync_ms"
    private const val PREF_DEVICE_ID = "zime_sync_device_id"
    private const val PREF_IS_HUB = "zime_sync_is_hub"
    private const val PREF_CONFIG_REV = "zime_sync_config_rev"
    private const val PREF_LAST_HUB_NAME = "zime_sync_last_hub_name"
    private const val DEFAULT_INTERVAL_MS = 30L * 60L * 1000L // 30 分钟自动同步一次

    fun deviceId(context: Context): String {
        val prefs = SettingsPreferences.getPrefsPublic(context)
        val existing = prefs.getString(PREF_DEVICE_ID, null)?.trim()
        if (!existing.isNullOrEmpty()) return existing
        val generated = "android-" + java.util.UUID.randomUUID().toString().replace("-", "").take(8).lowercase()
        prefs.edit().putString(PREF_DEVICE_ID, generated).apply()
        return generated
    }

    fun deviceName(): String = android.os.Build.MODEL?.takeIf { it.isNotBlank() } ?: "Android"

    fun isHub(context: Context): Boolean =
        SettingsPreferences.getPrefsPublic(context).getBoolean(PREF_IS_HUB, false)

    fun setIsHub(context: Context, hub: Boolean) {
        SettingsPreferences.getPrefsPublic(context).edit().putBoolean(PREF_IS_HUB, hub).apply()
    }

    fun lastHubName(context: Context): String =
        SettingsPreferences.getPrefsPublic(context).getString(PREF_LAST_HUB_NAME, "") ?: ""

    private fun setLastHubName(context: Context, name: String) {
        if (name.isBlank()) return
        SettingsPreferences.getPrefsPublic(context).edit().putString(PREF_LAST_HUB_NAME, name).apply()
    }

    @Serializable
    private data class WirePhrase(
        val Code: String,
        val Text: String,
        val Weight: Int? = null,
    )

    @Serializable
    private data class WireCustomCell(
        val id: String,
        val name: String,
        val content: String,
    )

    @Serializable
    private data class WireAIConfig(
        val asr_enabled: Boolean = false,
        val asr_base_url: String = "",
        val asr_api_key: String = "",
        val asr_model: String = "",
        val ai_enabled: Boolean = false,
        val ai_base_url: String = "",
        val ai_api_key: String = "",
        val ai_model: String = "",
        val ai_style: String = "smooth",
    )

    @Serializable
    private data class WireHubConfig(
        val hub_device_id: String = "",
        val hub_device_name: String = "",
        val config_rev: Int = 0,
        val updated_at: Long = 0L,
        val enabled_builtin_cells: List<String> = emptyList(),
        val ai_config: WireAIConfig? = null,
    )

    @Serializable
    private data class WirePayload(
        val device_id: String? = null,
        val device_name: String? = null,
        val platform: String? = null,
        val is_hub: Boolean? = null,
        val hub_device_id: String? = null,
        val hub_device_name: String? = null,
        val databases: List<PortableUserDb> = emptyList(),
        val phrases: List<WirePhrase> = emptyList(),
        val enabled_builtin_cells: List<String>? = null,
        val custom_cells: List<WireCustomCell>? = null,
        val typing_stats: String? = null,
        val peer_typing_stats: Map<String, String>? = null,
        val ai_config: WireAIConfig? = null,
        val updated_at: Long? = null,
    )

    enum class ConnectionState {
        UNCONFIGURED,
        CHECKING,
        ONLINE,
        AUTH_ERROR,
        OFFLINE,
    }

    private val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
    }
    private val mutex = Mutex()

    private val _status = MutableStateFlow<String?>(null)
    val status: StateFlow<String?> = _status

    private val _syncing = MutableStateFlow(false)
    val syncing: StateFlow<Boolean> = _syncing

    private val _lastSyncOk = MutableStateFlow<Boolean?>(null)
    val lastSyncOk: StateFlow<Boolean?> = _lastSyncOk

    private val _connectionState = MutableStateFlow(ConnectionState.UNCONFIGURED)
    val connectionState: StateFlow<ConnectionState> = _connectionState

    suspend fun probeConnection(context: Context): ConnectionState {
        val ep = configuredEndpoint(context)
        if (ep == null) {
            _connectionState.value = ConnectionState.UNCONFIGURED
            return ConnectionState.UNCONFIGURED
        }
        _connectionState.value = ConnectionState.CHECKING
        val (serverUrl, pairingCode) = ep
        val result = withContext(Dispatchers.IO) {
            runCatching {
                val auth = "Basic " + Base64.encodeToString("zime:$pairingCode".toByteArray(Charsets.UTF_8), Base64.NO_WRAP)
                val conn = (URL("$serverUrl/api/clipboard").openConnection() as HttpURLConnection).apply {
                    requestMethod = "GET"
                    connectTimeout = 2000
                    readTimeout = 2000
                    setRequestProperty("Authorization", auth)
                }
                try {
                    when (conn.responseCode) {
                        in 200..299 -> ConnectionState.ONLINE
                        401, 403 -> ConnectionState.AUTH_ERROR
                        else -> ConnectionState.OFFLINE
                    }
                } finally {
                    conn.disconnect()
                }
            }.getOrDefault(ConnectionState.OFFLINE)
        }
        _connectionState.value = result
        return result
    }

    fun configuredEndpoint(context: Context): Pair<String, String>? {
        val app = context.applicationContext as? Application ?: return null
        val store = PluginConfigStoreImpl(app, PLUGIN_ID)
        val url = store.get("serverUrl")?.trim()?.trimEnd('/') ?: return null
        val code = store.get("pairingCode")?.trim() ?: return null
        if (!(url.startsWith("http://") || url.startsWith("https://")) || code.length < 16) return null
        return url to code
    }

    private fun isOnWifiOrLan(context: Context): Boolean {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return false
        val network = cm.activeNetwork ?: return false
        val caps = cm.getNetworkCapabilities(network) ?: return false
        return caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
            caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)
    }

    /** 在 Wi-Fi 下（或已配置 WebDAV 时）且距上次同步超过 [minIntervalMs] 时静默触发双向词库合并。 */
    suspend fun syncIfDue(context: Context, minIntervalMs: Long = DEFAULT_INTERVAL_MS) {
        val hasLan = configuredEndpoint(context) != null && isOnWifiOrLan(context)
        val hasWebDav = com.kingzcheung.xime.webdav.WebDav.isConfigured(context)
        if (!hasLan && !hasWebDav) return
        val last = SettingsPreferences.getPrefsPublic(context).getLong(PREF_LAST_SYNC_MS, 0L)
        if (System.currentTimeMillis() - last < minIntervalMs) return
        runCatching { syncNow(context) }
    }

    /** 立即与电脑端双向合并 userdb 词频记忆与自定义短语（局域网优先，跨网络自动走 WebDAV）。 */
    suspend fun syncNow(context: Context): Result<String> = mutex.withLock {
        val endpoint = configuredEndpoint(context)
        val webdavConfigured = com.kingzcheung.xime.webdav.WebDav.isConfigured(context)
        if (endpoint == null && !webdavConfigured) {
            return Result.failure(IllegalStateException("尚未扫码配对电脑，也未配置 WebDAV 网盘"))
        }
        _syncing.value = true
        _status.value = if (endpoint != null && isOnWifiOrLan(context)) "正在通过局域网合并词库与统计…" else "正在通过 WebDAV 跨网络合并词库与统计…"
        try {
            if (endpoint != null && isOnWifiOrLan(context)) {
                val lanTry = runCatching { syncOverLan(context, endpoint.first, endpoint.second) }
                if (lanTry.isSuccess) {
                    val message = lanTry.getOrThrow()
                    _status.value = message
                    _lastSyncOk.value = true
                    _connectionState.value = ConnectionState.ONLINE
                    return Result.success(message)
                }
                if (!webdavConfigured) throw lanTry.exceptionOrNull()!!
                _status.value = "局域网未连通，正在切换 WebDAV 云端合并…"
            }
            val message = syncOverWebDav(context)
            _status.value = message
            _lastSyncOk.value = true
            return Result.success(message)
        } catch (e: Exception) {
            val errMsg = "同步失败：${e.message ?: "请确认电脑同步服务或 WebDAV 配置可用"}"
            _status.value = errMsg
            _lastSyncOk.value = false
            _connectionState.value = if (e.message?.contains("配对码") == true) {
                ConnectionState.AUTH_ERROR
            } else {
                ConnectionState.OFFLINE
            }
            Result.failure(e)
        } finally {
            _syncing.value = false
        }
    }

    private fun buildLocalAiWire(context: Context): WireAIConfig {
        val asrCfg = com.kingzcheung.xime.speech.OnlineSpeechApi.config(context)
        val aiCfg = com.kingzcheung.xime.speech.VoiceAiPolisher.config(context)
        return WireAIConfig(
            asr_enabled = !SettingsPreferences.isSttUseLocal(context),
            asr_base_url = asrCfg.baseUrl,
            asr_api_key = asrCfg.apiKey,
            asr_model = asrCfg.model,
            ai_enabled = aiCfg.enabled,
            ai_base_url = aiCfg.baseUrl,
            ai_api_key = aiCfg.apiKey,
            ai_model = aiCfg.model,
            ai_style = aiCfg.style.id,
        )
    }

    private fun applyRemoteAiConfig(context: Context, rc: WireAIConfig, overwriteExisting: Boolean): Boolean {
        var applied = false
        val currentAsr = com.kingzcheung.xime.speech.OnlineSpeechApi.config(context)
        if (rc.asr_api_key.isNotBlank() && (overwriteExisting || currentAsr.apiKey.isBlank())) {
            com.kingzcheung.xime.speech.OnlineSpeechApi.save(
                context,
                com.kingzcheung.xime.speech.OnlineSpeechApi.Config(
                    baseUrl = rc.asr_base_url,
                    apiKey = rc.asr_api_key,
                    model = rc.asr_model,
                )
            )
            if (rc.asr_enabled) {
                SettingsPreferences.setSttOnlinePluginId(context, com.kingzcheung.xime.speech.OnlineSpeechApi.BUILTIN_ID)
                SettingsPreferences.setSttUseLocal(context, false)
            }
            applied = true
        }
        val currentAi = com.kingzcheung.xime.speech.VoiceAiPolisher.config(context)
        if (rc.ai_api_key.isNotBlank() && (overwriteExisting || currentAi.apiKey.isBlank())) {
            com.kingzcheung.xime.speech.VoiceAiPolisher.save(
                context,
                com.kingzcheung.xime.speech.VoiceAiPolisher.Config(
                    enabled = rc.ai_enabled,
                    baseUrl = rc.ai_base_url,
                    apiKey = rc.ai_api_key,
                    model = rc.ai_model,
                    style = com.kingzcheung.xime.speech.VoiceAiPolisher.Style.fromId(rc.ai_style),
                )
            )
            applied = true
        }
        return applied
    }

    private suspend fun syncOverWebDav(context: Context): String = withContext(Dispatchers.IO) {
        val cfg = com.kingzcheung.xime.webdav.WebDav.config(context)
        val client = com.kingzcheung.xime.webdav.WebDavClient(cfg)
        val phraseFile = PersonalDictManager.getCustomPhraseFile(context)
        val localId = deviceId(context)
        val localName = deviceName()
        val localIsHub = isHub(context)
        val prefs = SettingsPreferences.getPrefsPublic(context)

        fun cachedEtag(relPath: String): String? = prefs.getString("webdav_etag_$relPath", null)
        fun saveEtag(relPath: String, etag: String?) {
            if (!etag.isNullOrBlank()) prefs.edit().putString("webdav_etag_$relPath", etag).apply()
        }

        // 1. 拉取 sync/devices/ 下所有其他设备的独立快照并合并（ETag 304 跳过未变更 + 自动解密/解压）
        var mergedPeerCount = 0
        var skippedUnchanged = 0
        var addedPhrases = 0

        suspend fun mergeRemoteSnapshot(remote: WirePayload, fallbackPeerId: String) {
            val peerId = remote.device_id?.trim().takeUnless { it.isNullOrEmpty() } ?: fallbackPeerId
            if (peerId == localId) return
            if (remote.databases.isNotEmpty()) {
                PortableUserDb.merge(context, remote.databases)
            }
            if (remote.phrases.isNotEmpty()) {
                val raw = if (phraseFile.exists()) phraseFile.readText() else ""
                val incoming = remote.phrases.map { PhraseImport.Line(DictEntry(it.Text, it.Code, it.Weight)) }
                val extra = PhraseImport.plan(PersonalDictManager.parseStableDbEntries(raw), incoming).added
                if (extra.isNotEmpty()) {
                    if (raw.isEmpty()) PersonalDictManager.saveCustomPhrases(context, entries = extra)
                    else CellDictionaryStore.writeAtomic(phraseFile, PersonalDictManager.buildStableDbText(raw, extra))
                    PersonalDictManager.applyCustomPhrases(context, null)
                    addedPhrases += extra.size
                }
            }
            if (!remote.typing_stats.isNullOrBlank()) {
                com.kingzcheung.xime.stats.TypingStats.updatePeerStats(context, peerId, remote.typing_stats)
            }
            mergedPeerCount++
        }

        val entries = runCatching { client.list("sync/devices/") }.getOrDefault(emptyList())
        for (entry in entries) {
            if (!entry.name.endsWith(".json")) continue
            if (entry.name == "$localId.json") continue
            val relPath = "sync/devices/${entry.name}"
            val headers = cachedEtag(relPath)?.let { mapOf("If-None-Match" to it) } ?: emptyMap()
            val resp = client.request("GET", cfg.resolve(relPath), headers = headers)
            if (resp.status == 304) {
                skippedUnchanged++
                continue
            }
            if (resp.ok && resp.body.isNotEmpty()) {
                val decodedText = SyncEnvelope.decode(resp.body, cfg.passphrase).toString(Charsets.UTF_8)
                val remote = runCatching { json.decodeFromString<WirePayload>(decodedText) }.getOrNull()
                if (remote != null) {
                    mergeRemoteSnapshot(remote, entry.name.removeSuffix(".json"))
                    saveEtag(relPath, resp.etag)
                }
            }
        }

        // 兼容读取旧版 sync/mac_snapshot.json
        if (mergedPeerCount == 0 && skippedUnchanged == 0) {
            val legacyResp = client.request("GET", cfg.resolve("sync/mac_snapshot.json"))
            if (legacyResp.ok && legacyResp.body.isNotEmpty()) {
                val decodedText = SyncEnvelope.decode(legacyResp.body, cfg.passphrase).toString(Charsets.UTF_8)
                val legacy = runCatching { json.decodeFromString<WirePayload>(decodedText) }.getOrNull()
                if (legacy != null) mergeRemoteSnapshot(legacy, "legacy-mac")
            }
        }

        // 2. 同步根服务器权威配置 sync/hub_config.json（Gzip + 可选 AES-256-GCM 端到端加密）
        var hubNote = ""
        val cellState = CellDictionaryManager.store(context).read()
        val enabledBuiltins = cellState.selected.filter { it.startsWith("builtin_") }.toList()
        if (localIsHub) {
            val nextRev = prefs.getInt(PREF_CONFIG_REV, 0) + 1
            prefs.edit().putInt(PREF_CONFIG_REV, nextRev).apply()
            val hubRaw = json.encodeToString(
                WireHubConfig(
                    hub_device_id = localId,
                    hub_device_name = localName,
                    config_rev = nextRev,
                    updated_at = System.currentTimeMillis(),
                    enabled_builtin_cells = enabledBuiltins,
                    ai_config = buildLocalAiWire(context),
                )
            ).toByteArray(Charsets.UTF_8)
            val hubEncoded = SyncEnvelope.encode(hubRaw, cfg.passphrase)
            val hubPut = client.put("sync/hub_config.json", hubEncoded, "application/octet-stream")
            if (hubPut.ok) hubNote = " · 主节点配置已发布"
        } else {
            val hubRel = "sync/hub_config.json"
            val hubHeaders = cachedEtag(hubRel)?.let { mapOf("If-None-Match" to it) } ?: emptyMap()
            val hubResp = client.request("GET", cfg.resolve(hubRel), headers = hubHeaders)
            if (hubResp.ok && hubResp.body.isNotEmpty()) {
                val hubText = SyncEnvelope.decode(hubResp.body, cfg.passphrase).toString(Charsets.UTF_8)
                val hubCfg = runCatching { json.decodeFromString<WireHubConfig>(hubText) }.getOrNull()
                if (hubCfg != null) {
                    if (hubCfg.hub_device_name.isNotBlank()) {
                        setLastHubName(context, hubCfg.hub_device_name)
                    }
                    hubCfg.ai_config?.let { applyRemoteAiConfig(context, it, overwriteExisting = true) }
                    saveEtag(hubRel, hubResp.etag)
                    hubNote = if (hubCfg.hub_device_name.isNotBlank()) " · 跟随「${hubCfg.hub_device_name}」" else " · 已同步主节点配置"
                }
            }
        }

        // 3. 上传本机最新独立快照到 sync/devices/<device_id>.json（Gzip + 可选 E2EE）
        val databases = PortableUserDb.export(context)
        val localPhrases = if (phraseFile.exists()) {
            PersonalDictManager.parseStableDbEntries(phraseFile.readText()).map {
                WirePhrase(Code = it.code, Text = it.word, Weight = it.weight)
            }
        } else emptyList()
        val localTypingStats = com.kingzcheung.xime.stats.TypingStats.localStatsText(context)

        val rawPayload = json.encodeToString(
            WirePayload(
                device_id = localId,
                device_name = localName,
                platform = "android",
                is_hub = localIsHub,
                databases = databases,
                phrases = localPhrases,
                enabled_builtin_cells = enabledBuiltins,
                typing_stats = localTypingStats,
                updated_at = System.currentTimeMillis(),
            )
        ).toByteArray(Charsets.UTF_8)
        val encodedPayload = SyncEnvelope.encode(rawPayload, cfg.passphrase)

        val putResp = client.put("sync/devices/$localId.json", encodedPayload, "application/octet-stream")
        if (!putResp.ok) error("WebDAV 上传失败（HTTP ${putResp.status}）")

        prefs.edit()
            .putLong(PREF_LAST_SYNC_MS, System.currentTimeMillis())
            .apply()
        val timeStr = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date())
        val peerNote = when {
            mergedPeerCount > 0 && skippedUnchanged > 0 -> "合并 $mergedPeerCount 台 / 跳过 $skippedUnchanged 台未变更"
            mergedPeerCount > 0 -> "已合并 $mergedPeerCount 台设备"
            skippedUnchanged > 0 -> "$skippedUnchanged 台设备无变更（304）"
            else -> "已上传本机快照"
        }
        val secTag = if (cfg.passphrase.isBlank()) "Gzip" else "E2EE+Gzip"
        "WebDAV 跨网络已同步（$timeStr · $peerNote · $secTag" +
            (if (addedPhrases > 0) " · 新增 $addedPhrases 条短语" else "") +
            hubNote + "）"
    }

    private suspend fun syncOverLan(context: Context, serverUrl: String, pairingCode: String): String = withContext(Dispatchers.IO) {
        val localId = deviceId(context)
        val localName = deviceName()
        val localIsHub = isHub(context)

        val databases = PortableUserDb.export(context)
        val phraseFile = PersonalDictManager.getCustomPhraseFile(context)
        val localPhrases = if (phraseFile.exists()) {
            PersonalDictManager.parseStableDbEntries(phraseFile.readText()).map {
                WirePhrase(Code = it.code, Text = it.word, Weight = it.weight)
            }
        } else emptyList()

        val cellStore = CellDictionaryManager.store(context)
        val cellState = cellStore.read()
        val enabledBuiltins = cellState.selected.filter { it.startsWith("builtin_") }.toList()
        val customCells = mutableListOf<WireCustomCell>()
        var customCellBytes = 0L
        for (pack in cellState.installed) {
            if (pack.id.startsWith("builtin_") || pack.id !in cellState.selected || pack.count == 0) continue
            val f = cellStore.dictionaryFile(pack.id)
            if (!f.exists() || f.length() <= 0 || customCellBytes + f.length() > 4_000_000L) continue
            customCellBytes += f.length()
            customCells += WireCustomCell(id = pack.id, name = pack.name, content = f.readText())
        }

        val localTypingStats = com.kingzcheung.xime.stats.TypingStats.localStatsText(context)
        val localAiWire = buildLocalAiWire(context)

        val bodyBytes = json.encodeToString(
            WirePayload(
                device_id = localId,
                device_name = localName,
                platform = "android",
                is_hub = localIsHub,
                hub_device_id = if (localIsHub) localId else null,
                hub_device_name = if (localIsHub) localName else null,
                databases = databases,
                phrases = localPhrases,
                enabled_builtin_cells = enabledBuiltins,
                custom_cells = customCells,
                typing_stats = localTypingStats,
                ai_config = localAiWire,
                updated_at = System.currentTimeMillis(),
            )
        ).toByteArray(Charsets.UTF_8)
        val auth = "Basic " + Base64.encodeToString("zime:$pairingCode".toByteArray(Charsets.UTF_8), Base64.NO_WRAP)
        val conn = (URL("$serverUrl/api/userdb/sync").openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 4000
            readTimeout = 15000
            doOutput = true
            setRequestProperty("Authorization", auth)
            setRequestProperty("Content-Type", "application/json; charset=utf-8")
            setRequestProperty("Accept", "application/json")
            setFixedLengthStreamingMode(bodyBytes.size)
        }
        val respText = try {
            conn.outputStream.use { it.write(bodyBytes) }
            val code = conn.responseCode
            if (code == 401) error("配对码不匹配，请重新扫码配对")
            if (code != 200) error("电脑端返回 HTTP $code")
            conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
        } finally {
            conn.disconnect()
        }

        val remote = json.decodeFromString<WirePayload>(respText)
        val remotePeerId = remote.device_id?.trim().takeUnless { it.isNullOrEmpty() } ?: "mac-default"
        if (remote.databases.isNotEmpty()) {
            PortableUserDb.merge(context, remote.databases)
        }
        var addedPhrases = 0
        if (remote.phrases.isNotEmpty()) {
            val raw = if (phraseFile.exists()) phraseFile.readText() else ""
            val incoming = remote.phrases.map { PhraseImport.Line(DictEntry(it.Text, it.Code, it.Weight)) }
            val extra = PhraseImport.plan(PersonalDictManager.parseStableDbEntries(raw), incoming).added
            if (extra.isNotEmpty()) {
                if (raw.isEmpty()) PersonalDictManager.saveCustomPhrases(context, entries = extra)
                else CellDictionaryStore.writeAtomic(phraseFile, PersonalDictManager.buildStableDbText(raw, extra))
                PersonalDictManager.applyCustomPhrases(context, null)
                addedPhrases = extra.size
            }
        }

        if (!remote.typing_stats.isNullOrBlank()) {
            com.kingzcheung.xime.stats.TypingStats.updatePeerStats(context, remotePeerId, remote.typing_stats)
        }
        remote.peer_typing_stats?.forEach { (pid, statsText) ->
            if (pid != localId && pid.isNotBlank()) {
                com.kingzcheung.xime.stats.TypingStats.updatePeerStats(context, pid, statsText)
            }
        }

        val remoteIsHub = remote.is_hub == true
        if (remoteIsHub && !localIsHub) {
            val hubName = remote.hub_device_name?.takeIf { it.isNotBlank() } ?: remote.device_name ?: "Mac"
            setLastHubName(context, hubName)
        }
        var syncedAiModels = false
        remote.ai_config?.let { rc ->
            syncedAiModels = applyRemoteAiConfig(context, rc, overwriteExisting = (remoteIsHub && !localIsHub))
        }

        SettingsPreferences.getPrefsPublic(context).edit()
            .putLong(PREF_LAST_SYNC_MS, System.currentTimeMillis())
            .apply()
        val timeStr = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date())
        "词库、统计与模型配置已同步（$timeStr · ${remote.databases.size} 个词库" +
            (if (addedPhrases > 0) " · 新增 $addedPhrases 条短语" else "") +
            (if (syncedAiModels) " · 已同步主节点模型" else "") + "）"
    }
}
