package com.kingzcheung.xime.settings

import com.kingzcheung.xime.clipboard.sync.MacLanReconnect
import android.app.Application
import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.util.Base64
import com.kingzcheung.xime.plugin.PluginConfigStoreImpl
import com.kingzcheung.xime.speech.OnlineSpeechApi
import com.kingzcheung.xime.speech.VolcengineSpeechApi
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
import java.net.URI
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@Serializable
internal data class WireFollower(
    val id: String = "",
    val name: String = "",
    val platform: String = "",
    val last_seen: Long = 0L,
)

/**
 * 局域网 / WebDAV 双向同步「用户词典、短语与词库配置」：
 * 根节点唯一且权威，从节点整表覆盖词库配置，根节点可以移出从节点。
 */
internal object LanUserDbSync {
    private const val PLUGIN_ID = "com.zime.plugin.windows_clipboard"
    private const val PREF_LAST_SYNC_MS = "lan_userdb_last_sync_ms"
    private const val PREF_DEVICE_ID = "zime_sync_device_id"
    private const val PREF_IS_HUB = "zime_sync_is_hub"
    private const val PREF_CONFIG_REV = "zime_sync_config_rev"
    private const val PREF_LAST_HUB_NAME = "zime_sync_last_hub_name"
    private const val PREF_ROLE_CHANGED_AT = "zime_sync_role_changed_at"
    private const val PREF_FOLLOWERS = "zime_sync_followers"
    private const val PREF_KICKED_DEVICES = "zime_sync_kicked_devices"
    private const val PREF_KICKED = "zime_sync_kicked"
    private const val PREF_ASR_COMPATIBILITY = "zime_sync_asr_compatibility"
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

    /** 用户切换角色时记录时间戳，作为唯一根节点的仲裁依据；切换时清除被移出标记。 */
    fun setIsHub(context: Context, hub: Boolean) {
        val prefs = SettingsPreferences.getPrefsPublic(context)
        val old = prefs.getBoolean(PREF_IS_HUB, false)
        val edit = prefs.edit().putBoolean(PREF_IS_HUB, hub)
        if (old != hub) edit.putLong(PREF_ROLE_CHANGED_AT, System.currentTimeMillis()).remove(PREF_ASR_COMPATIBILITY)
        if (prefs.getBoolean(PREF_KICKED, false)) edit.putBoolean(PREF_KICKED, false)
        edit.apply()
    }

    fun roleChangedAt(context: Context): Long =
        SettingsPreferences.getPrefsPublic(context).getLong(PREF_ROLE_CHANGED_AT, 0L)

    fun lastHubName(context: Context): String =
        SettingsPreferences.getPrefsPublic(context).getString(PREF_LAST_HUB_NAME, "") ?: ""

    private fun setLastHubName(context: Context, name: String) {
        if (name.isBlank()) return
        SettingsPreferences.getPrefsPublic(context).edit().putString(PREF_LAST_HUB_NAME, name).apply()
    }

    fun isKicked(context: Context): Boolean =
        SettingsPreferences.getPrefsPublic(context).getBoolean(PREF_KICKED, false)

    fun clearKicked(context: Context) {
        val prefs = SettingsPreferences.getPrefsPublic(context)
        if (prefs.getBoolean(PREF_KICKED, false)) {
            prefs.edit().putBoolean(PREF_KICKED, false).apply()
        }
    }

    private fun setKicked(context: Context, kicked: Boolean) {
        val prefs = SettingsPreferences.getPrefsPublic(context)
        if (prefs.getBoolean(PREF_KICKED, false) != kicked) {
            prefs.edit().putBoolean(PREF_KICKED, kicked).apply()
        }
    }

    fun kickedDevices(context: Context): List<String> =
        SettingsPreferences.getPrefsPublic(context)
            .getStringSet(PREF_KICKED_DEVICES, emptySet())?.filter { it.isNotBlank() } ?: emptyList()

    private fun setKickedDevices(context: Context, ids: Set<String>) {
        SettingsPreferences.getPrefsPublic(context).edit()
            .putStringSet(PREF_KICKED_DEVICES, ids.filter { it.isNotBlank() }.toSet())
            .apply()
    }

    private fun rawFollowers(context: Context): List<WireFollower> {
        val text = SettingsPreferences.getPrefsPublic(context).getString(PREF_FOLLOWERS, null) ?: return emptyList()
        return runCatching { json.decodeFromString<List<WireFollower>>(text) }.getOrDefault(emptyList())
    }

    fun followers(context: Context): List<WireFollower> {
        val kicked = kickedDevices(context).toSet()
        return rawFollowers(context).filter { it.id.isNotBlank() && it.id !in kicked }
    }

    private fun setFollowers(context: Context, list: List<WireFollower>) {
        val dedup = list.filter { it.id.isNotBlank() }
            .groupBy { it.id }
            .mapNotNull { (_, rows) -> rows.maxByOrNull { it.last_seen } }
            .sortedByDescending { it.last_seen }
        val text = json.encodeToString(dedup)
        SettingsPreferences.getPrefsPublic(context).edit().putString(PREF_FOLLOWERS, text).apply()
    }

    fun recordFollower(context: Context, id: String, name: String, platform: String) {
        if (id.isBlank() || id == deviceId(context) || id in kickedDevices(context)) return
        val list = rawFollowers(context).filter { it.id != id }
        val updated = listOf(
            WireFollower(
                id = id,
                name = name.ifBlank { id },
                platform = platform.ifBlank { "unknown" },
                last_seen = System.currentTimeMillis(),
            )
        ) + list
        setFollowers(context, updated)
    }

    fun kickFollower(context: Context, id: String) {
        if (id.isBlank() || id == deviceId(context)) return
        setKickedDevices(context, kickedDevices(context).toSet() + id)
        setFollowers(context, rawFollowers(context).filter { it.id != id })
    }

    fun unkickFollower(context: Context, id: String) {
        setKickedDevices(context, kickedDevices(context).toSet() - id)
        if (isKicked(context) && !isHub(context)) clearKicked(context)
    }

    private fun autoDemoteToFollower(context: Context, hubName: String) {
        val prefs = SettingsPreferences.getPrefsPublic(context)
        val edit = prefs.edit()
        if (prefs.getBoolean(PREF_IS_HUB, false)) edit.putBoolean(PREF_IS_HUB, false)
        if (hubName.isNotBlank()) edit.putString(PREF_LAST_HUB_NAME, hubName)
        edit.apply()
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
        val asr_requires_local_options: Boolean = false,
    )

    @Serializable
    private data class WireHubConfig(
        val hub_device_id: String = "",
        val hub_device_name: String = "",
        val config_rev: Int = 0,
        val updated_at: Long = 0L,
        val enabled_builtin_cells: List<String> = emptyList(),
        val ai_config: WireAIConfig? = null,
        val role_changed_at: Long? = null,
        val dictionary: SyncDictionary? = null,
        val followers: List<WireFollower>? = null,
        val kicked_devices: List<String>? = null,
    )

    @Serializable
    private data class WirePayload(
        val voice_memory: String? = null,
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
        val role_changed_at: Long? = null,
        val dictionary: SyncDictionary? = null,
        val followers: List<WireFollower>? = null,
        val kicked_devices: List<String>? = null,
    )

    @Serializable
    private data class WireError(
        val error: String = "",
        val hub_device_id: String = "",
        val hub_device_name: String = "",
        val kicked_device_id: String = "",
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

    private val probeMutex = Mutex()

    suspend fun probeConnection(context: Context, silent: Boolean = false): ConnectionState =
        probeMutex.withLock { probeOnce(context, silent) }

    private suspend fun probeOnce(context: Context, silent: Boolean): ConnectionState {
        val ep = configuredEndpoint(context)
        if (ep == null) {
            _connectionState.value = ConnectionState.UNCONFIGURED
            return ConnectionState.UNCONFIGURED
        }
        if (!silent) _connectionState.value = ConnectionState.CHECKING
        val (serverUrl, pairingCode) = ep
        val result = withContext(Dispatchers.IO) {
            runCatching {
                if (silent || pairingCode.startsWith("zm2-")) {
                    MacLanReconnect.heartbeat(context, serverUrl, pairingCode)?.let { state ->
                        return@runCatching state
                    }
                }
                val auth = "Basic " + Base64.encodeToString("zime:$pairingCode".toByteArray(Charsets.UTF_8), Base64.NO_WRAP)
                check(MacLanReconnect.checkEndpoint(context, serverUrl, pairingCode)) { "正在重新连接已配对的电脑" }
                val conn = (URL("$serverUrl/api/clipboard").openConnection() as HttpURLConnection).apply {
                    instanceFollowRedirects = false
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
        if (configuredEndpoint(context) != ep) return _connectionState.value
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

    /** 在 Wi-Fi 下（或已配置 WebDAV 时）且距上次同步超过 [minIntervalMs] 时静默触发同步。 */
    suspend fun syncIfDue(context: Context, minIntervalMs: Long = DEFAULT_INTERVAL_MS) {
        if (isKicked(context) && !isHub(context)) return
        val hasLan = configuredEndpoint(context) != null && isOnWifiOrLan(context)
        val hasWebDav = com.kingzcheung.xime.webdav.WebDav.isConfigured(context)
        if (!hasLan && !hasWebDav) return
        val last = SettingsPreferences.getPrefsPublic(context).getLong(PREF_LAST_SYNC_MS, 0L)
        if (System.currentTimeMillis() - last < minIntervalMs) return
        runCatching { syncNow(context) }
    }

    /** 立即同步（局域网优先，跨网络自动走 WebDAV）。 */
    suspend fun syncNow(context: Context): Result<String> = mutex.withLock {
        val endpoint = configuredEndpoint(context)
        val webdavConfigured = com.kingzcheung.xime.webdav.WebDav.isConfigured(context)
        if (endpoint == null && !webdavConfigured) {
            return Result.failure(IllegalStateException("尚未扫码配对电脑，也未配置 WebDAV 网盘"))
        }
        _syncing.value = true
        _status.value = if (endpoint != null && isOnWifiOrLan(context)) "正在通过局域网同步词库与统计…" else "正在通过 WebDAV 跨网络同步词库与统计…"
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
                val lanError = lanTry.exceptionOrNull()
                if (lanError?.message?.contains("移出同步") == true || !webdavConfigured) {
                    throw lanError ?: IllegalStateException("同步失败")
                }
                _status.value = "局域网未连通，正在切换 WebDAV 云端同步…"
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
        val asrCfg = OnlineSpeechApi.config(context)
        val aiCfg = com.kingzcheung.xime.speech.VoiceAiPolisher.config(context)
        return WireAIConfig(
            asr_enabled = !SettingsPreferences.isSttUseLocal(context),
            asr_base_url = asrCfg.baseUrl,
            asr_api_key = asrCfg.apiKey,
            asr_model = asrCfg.model,
            asr_requires_local_options = asrCfg.bodyTemplate.isNotBlank() ||
                asrCfg.appId.isNotBlank() && VolcengineSpeechApi.isVolcengine(asrCfg.baseUrl),
            ai_enabled = aiCfg.enabled,
            ai_base_url = aiCfg.baseUrl,
            ai_api_key = aiCfg.apiKey,
            ai_model = aiCfg.model,
            ai_style = aiCfg.style.id,
        )
    }

    fun statusWithAsrCompatibility(context: Context, message: String?): String? {
        val note = SettingsPreferences.getPrefsPublic(context).getString(PREF_ASR_COMPATIBILITY, null)
        return listOfNotNull(message, note).joinToString("\n").ifEmpty { null }
    }

    internal fun asrCompatibilityIssue(baseUrl: String, apiKey: String, requiresLocalOptions: Boolean): String? {
        val address = baseUrl.trim()
        val url = runCatching {
            URI(if ("://" !in address && VolcengineSpeechApi.isVolcengine(address)) "https://$address" else address)
        }.getOrNull()
        return when {
            apiKey.isBlank() -> "缺少在线语音 API 密钥"
            url == null || url.host.isNullOrBlank() || url.scheme?.lowercase(Locale.ROOT) !in setOf("http", "https", "ws", "wss") ->
                "在线语音服务地址无效"
            requiresLocalOptions -> "此语音服务需要在本机填写专用请求参数"
            else -> null
        }
    }

    private fun applyRemoteAiConfig(context: Context, rc: WireAIConfig, overwriteExisting: Boolean) {
        val currentAsr = OnlineSpeechApi.config(context)
        if (overwriteExisting || currentAsr.apiKey.isBlank()) {
            val issue = asrCompatibilityIssue(rc.asr_base_url, rc.asr_api_key, rc.asr_requires_local_options)
            val note = issue?.takeIf { rc.asr_enabled }?.let { "在线语音配置未应用：$it。已保留本机语音配置。" }
            SettingsPreferences.getPrefsPublic(context).edit().putString(PREF_ASR_COMPATIBILITY, note).apply()
            if (issue == null) {
                OnlineSpeechApi.save(
                    context, OnlineSpeechApi.Config(
                        baseUrl = rc.asr_base_url,
                        apiKey = rc.asr_api_key,
                        model = rc.asr_model,
                    )
                )
                if (rc.asr_enabled) {
                    SettingsPreferences.setSttOnlinePluginId(context, OnlineSpeechApi.BUILTIN_ID)
                    SettingsPreferences.setSttUseLocal(context, false)
                }
            }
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
        }
    }

    /** 应用根节点配置：被移出则标记并停止，否则采纳模型配置和整表词库。返回 (是否覆盖词库, 是否被移出)。 */
    private suspend fun applyHubConfig(
        context: Context,
        localId: String,
        hubCfg: WireHubConfig,
    ): Pair<Boolean, Boolean> {
        if (hubCfg.kicked_devices?.contains(localId) == true) {
            if (hubCfg.hub_device_name.isNotBlank()) setLastHubName(context, hubCfg.hub_device_name)
            setKicked(context, true)
            return false to true
        }
        if (hubCfg.hub_device_name.isNotBlank()) setLastHubName(context, hubCfg.hub_device_name)
        clearKicked(context)
        val aiConfig = hubCfg.ai_config
        if (aiConfig == null) {
            SettingsPreferences.getPrefsPublic(context).edit().remove(PREF_ASR_COMPATIBILITY).apply()
        } else {
            applyRemoteAiConfig(context, aiConfig, overwriteExisting = true)
        }
        val dict = hubCfg.dictionary
        if (dict != null) {
            val ok = SyncDictionaryStore.apply(context, dict)
            if (!ok) throw IllegalStateException("应用主节点词库失败")
            return true to false
        }
        return false to false
    }

    private suspend fun syncOverWebDav(context: Context): String = withContext(Dispatchers.IO) {
        val cfg = com.kingzcheung.xime.webdav.WebDav.config(context)
        val client = com.kingzcheung.xime.webdav.WebDavClient(cfg)
        val phraseFile = PersonalDictManager.getCustomPhraseFile(context)
        val localId = deviceId(context)
        val localName = deviceName()
        val localIsHub = isHub(context)
        val localRoleTs = roleChangedAt(context)
        val prefs = SettingsPreferences.getPrefsPublic(context)

        fun cachedEtag(relPath: String): String? = prefs.getString("webdav_etag_$relPath", null)
        fun saveEtag(relPath: String, etag: String?) {
            if (!etag.isNullOrBlank()) prefs.edit().putString("webdav_etag_$relPath", etag).apply()
        }

        // 1. 先读取根节点配置：唯一根节点仲裁与移出检查在合并任何数据之前完成。
        val hubRel = "sync/hub_config.json"
        var remoteHub: WireHubConfig? = null
        var remoteHubEtag: String? = null
        // 从节点每次都拉取根节点配置：本地改动在下一次同步时必须被根节点覆盖，不能因 304 跳过。
        val hubHeaders = if (localIsHub) {
            cachedEtag(hubRel)?.let { mapOf("If-None-Match" to it) } ?: emptyMap()
        } else emptyMap()
        val hubResp = client.request("GET", cfg.resolve(hubRel), headers = hubHeaders)
        if (hubResp.status != 304 && hubResp.ok && hubResp.body.isNotEmpty()) {
            runCatching {
                val hubText = SyncEnvelope.decode(hubResp.body, cfg.passphrase).toString(Charsets.UTF_8)
                remoteHub = json.decodeFromString<WireHubConfig>(hubText)
                remoteHubEtag = hubResp.etag
            }
        } else if (hubResp.status == 304) {
            remoteHub = null
        }

        var effectiveIsHub = localIsHub
        var effectiveHubId: String? = if (localIsHub) localId else null
        var effectiveHubName: String? = if (localIsHub) localName else lastHubName(context).ifBlank { null }
        var hubNote = ""
        var appliedDictionary = false

        if (localIsHub) {
            val remote = remoteHub
            if (remote != null && remote.hub_device_id.isNotBlank() && remote.hub_device_id != localId) {
                val remoteTs = remote.role_changed_at ?: 0L
                val remoteWins = remoteTs > localRoleTs ||
                    (remoteTs == localRoleTs && remote.hub_device_id > localId)
                if (remoteWins) {
                    autoDemoteToFollower(context, remote.hub_device_name.ifBlank { "根节点" })
                    effectiveIsHub = false
                    effectiveHubId = remote.hub_device_id
                    effectiveHubName = remote.hub_device_name.ifBlank { remote.hub_device_id }
                    val (applied, kicked) = applyHubConfig(context, localId, remote)
                    if (kicked) {
                        throw IllegalStateException("本机已被主节点「${remote.hub_device_name.ifBlank { "根节点" }}」移出同步")
                    }
                    appliedDictionary = applied
                    hubNote = " · 已跟随主节点「${remote.hub_device_name.ifBlank { "根节点" }}」" +
                        if (applied) "并覆盖词库" else ""
                    saveEtag(hubRel, remoteHubEtag)
                }
            }
        } else {
            val remote = remoteHub
            if (remote != null && remote.hub_device_id.isNotBlank() && remote.hub_device_id != localId) {
                effectiveHubId = remote.hub_device_id
                effectiveHubName = remote.hub_device_name.ifBlank { remote.hub_device_id }
                val (applied, kicked) = applyHubConfig(context, localId, remote)
                if (kicked) {
                    throw IllegalStateException("本机已被主节点「${remote.hub_device_name.ifBlank { "根节点" }}」移出同步")
                }
                appliedDictionary = applied
                hubNote = " · 已跟随主节点「${remote.hub_device_name.ifBlank { "根节点" }}」" +
                    if (applied) "并覆盖词库" else ""
                saveEtag(hubRel, remoteHubEtag)
            }
        }

        // 2. 拉取 sync/devices/ 下其他设备的快照：只合并记忆库与统计，记录从节点；词库配置以根节点为准。
        val effectiveKickedIds = if (effectiveIsHub) {
            kickedDevices(context).toSet()
        } else {
            remoteHub?.kicked_devices?.toSet().orEmpty()
        }
        var mergedPeerCount = 0
        var skippedUnchanged = 0
        val seenFollowers = mutableListOf<WireFollower>()

        fun mergeRemoteSnapshot(remote: WirePayload, fallbackPeerId: String) {
            val peerId = remote.device_id?.trim().takeUnless { it.isNullOrEmpty() } ?: fallbackPeerId
            if (peerId == localId || peerId in effectiveKickedIds) return
            if (remote.databases.isNotEmpty()) {
                PortableUserDb.merge(context, remote.databases)
            }
            if (remote.is_hub != true && peerId !in kickedDevices(context)) {
                seenFollowers += WireFollower(
                    id = peerId,
                    name = remote.device_name?.takeIf { it.isNotBlank() } ?: peerId,
                    platform = remote.platform?.takeIf { it.isNotBlank() } ?: "unknown",
                    last_seen = System.currentTimeMillis(),
                )
            }
            if (!remote.typing_stats.isNullOrBlank()) {
                com.kingzcheung.xime.stats.TypingStats.updatePeerStats(context, peerId, remote.typing_stats)
            }
            remote.peer_typing_stats?.forEach { (pid, statsText) ->
                if (pid != localId && pid.isNotBlank() && pid !in effectiveKickedIds) {
                    com.kingzcheung.xime.stats.TypingStats.updatePeerStats(context, pid, statsText)
                }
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

        // 3. 根节点发布权威配置（唯一根节点才发布）。
        if (effectiveIsHub) {
            for (f in seenFollowers) {
                recordFollower(context, f.id, f.name, f.platform)
            }
            val dict = runCatching { SyncDictionaryStore.capture(context) }.getOrNull()
            val cellState = CellDictionaryManager.store(context).read()
            val enabledBuiltins = (dict?.selected_cells ?: cellState.selected)
                .filter { it.startsWith("builtin_") }
            val nextRev = maxOf(prefs.getInt(PREF_CONFIG_REV, 0), remoteHub?.config_rev ?: 0) + 1
            prefs.edit().putInt(PREF_CONFIG_REV, nextRev).apply()
            val hubRaw = json.encodeToString(
                WireHubConfig(
                    hub_device_id = localId,
                    hub_device_name = localName,
                    config_rev = nextRev,
                    updated_at = System.currentTimeMillis(),
                    enabled_builtin_cells = enabledBuiltins,
                    ai_config = buildLocalAiWire(context),
                    role_changed_at = roleChangedAt(context),
                    dictionary = dict,
                    followers = followers(context),
                    kicked_devices = kickedDevices(context),
                )
            ).toByteArray(Charsets.UTF_8)
            val hubEncoded = SyncEnvelope.encode(hubRaw, cfg.passphrase)
            val hubPut = client.put("sync/hub_config.json", hubEncoded, "application/octet-stream")
            if (hubPut.ok) hubNote = " · 主节点词库配置已发布"
        }

        // 4. 上传本机最新独立快照到 sync/devices/<device_id>.json（快照不携带权威词库配置）。
        val databases = PortableUserDb.export(context)
        val localPhrases = if (phraseFile.exists()) {
            PersonalDictManager.parseStableDbEntries(phraseFile.readText()).map {
                WirePhrase(Code = it.code, Text = it.word, Weight = it.weight)
            }
        } else emptyList()
        val localTypingStats = com.kingzcheung.xime.stats.TypingStats.localStatsText(context)
        val cellState = CellDictionaryManager.store(context).read()
        val enabledBuiltins = cellState.selected.filter { it.startsWith("builtin_") }
        val rawPayload = json.encodeToString(
            WirePayload(
                device_id = localId,
                device_name = localName,
                platform = "android",
                is_hub = effectiveIsHub,
                hub_device_id = if (effectiveIsHub) localId else effectiveHubId,
                hub_device_name = if (effectiveIsHub) localName else effectiveHubName,
                databases = databases,
                phrases = localPhrases,
                enabled_builtin_cells = enabledBuiltins,
                typing_stats = localTypingStats,
                updated_at = System.currentTimeMillis(),
                role_changed_at = if (effectiveIsHub) roleChangedAt(context) else localRoleTs,
                followers = if (effectiveIsHub) followers(context) else null,
                kicked_devices = if (effectiveIsHub) kickedDevices(context) else null,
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
        val dictNote = if (appliedDictionary) " · 词库已按主节点覆盖" else ""
        "WebDAV 跨网络已同步（$timeStr · $peerNote · $secTag$hubNote$dictNote）"
    }

    private suspend fun syncOverLan(context: Context, serverUrl: String, pairingCode: String): String = withContext(Dispatchers.IO) {
        val localId = deviceId(context)
        val localName = deviceName()
        val localIsHub = isHub(context)
        val localRoleTs = roleChangedAt(context)

        val databases = PortableUserDb.export(context)
        val phraseFile = PersonalDictManager.getCustomPhraseFile(context)
        val localPhrases = if (phraseFile.exists()) {
            PersonalDictManager.parseStableDbEntries(phraseFile.readText()).map {
                WirePhrase(Code = it.code, Text = it.word, Weight = it.weight)
            }
        } else emptyList()

        val cellStore = CellDictionaryManager.store(context)
        val cellState = cellStore.read()
        val enabledBuiltins = cellState.selected.filter { it.startsWith("builtin_") }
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
        val localDictionary = if (localIsHub) runCatching { SyncDictionaryStore.capture(context) }.getOrNull() else null

        val muted = MacLanReconnect.sharingPaused(context)
        val bodyBytes = json.encodeToString(
            WirePayload(
                device_id = localId,
                device_name = localName,
                platform = "android",
                is_hub = localIsHub,
                hub_device_id = if (localIsHub) localId else null,
                hub_device_name = if (localIsHub) localName else null,
                voice_memory = if (muted || !pairingCode.startsWith("zm2-")) null else VoiceMemory.wire(context),
                databases = if (muted) emptyList() else databases,
                phrases = if (muted) emptyList() else localPhrases,
                enabled_builtin_cells = if (muted) null else enabledBuiltins,
                custom_cells = if (muted) null else customCells,
                typing_stats = if (muted) null else localTypingStats,
                ai_config = if (muted) null else localAiWire,
                updated_at = System.currentTimeMillis(),
                role_changed_at = localRoleTs,
                dictionary = if (muted) null else localDictionary,
                followers = if (localIsHub) followers(context) else null,
                kicked_devices = if (localIsHub) kickedDevices(context) else null,
            )
        ).toByteArray(Charsets.UTF_8)
        val auth = "Basic " + Base64.encodeToString("zime:$pairingCode".toByteArray(Charsets.UTF_8), Base64.NO_WRAP)
        check(MacLanReconnect.checkEndpoint(context, serverUrl, pairingCode)) { "正在重新连接已配对的电脑" }
        val conn = (URL("$serverUrl/api/userdb/sync").openConnection() as HttpURLConnection).apply {
            instanceFollowRedirects = false
            requestMethod = "POST"
            connectTimeout = 4000
            readTimeout = 30000
            doOutput = true
            setRequestProperty("Authorization", auth)
            setRequestProperty("Content-Type", "application/json; charset=utf-8")
            setRequestProperty("Accept", "application/json")
            setFixedLengthStreamingMode(bodyBytes.size)
        }
        var httpCode = 0
        var respText = ""
        var errText = ""
        try {
            conn.outputStream.use { it.write(bodyBytes) }
            httpCode = conn.responseCode
            if (httpCode == 200) {
                respText = conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
            } else {
                errText = runCatching {
                    conn.errorStream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() } ?: ""
                }.getOrDefault("")
            }
        } finally {
            conn.disconnect()
        }
        if (httpCode == 401) error("配对码不匹配，请重新扫码配对")
        if (httpCode == 403) {
            val err = runCatching { json.decodeFromString<WireError>(errText) }.getOrNull()
            if (err?.error == "kicked") {
                val hubName = err.hub_device_name.ifBlank { "根节点" }
                if (localIsHub) autoDemoteToFollower(context, hubName)
                else setLastHubName(context, hubName)
                setKicked(context, true)
                throw IllegalStateException("本机已被主节点「$hubName」移出同步")
            }
            if (err?.error == "kicked_follower") {
                if (localIsHub) {
                    // 从节点确认已被本机移出：根节点保持角色，不视为失败。
                    SettingsPreferences.getPrefsPublic(context).edit()
                        .putLong(PREF_LAST_SYNC_MS, System.currentTimeMillis())
                        .apply()
                    val timeStr = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date())
                    return@withContext "已同步（$timeStr · 已移出从节点）"
                }
                throw IllegalStateException("对方节点已被主节点移出同步")
            }
            error("电脑端返回 HTTP 403")
        }
        if (httpCode != 200) error("电脑端返回 HTTP $httpCode")

        val remote = json.decodeFromString<WirePayload>(respText)
        val remotePeerId = remote.device_id?.trim().takeUnless { it.isNullOrEmpty() } ?: "mac-default"
        val remotePeerName = remote.device_name?.takeIf { it.isNotBlank() } ?: remotePeerId
        val remoteIsHub = remote.is_hub == true
        val remoteChangedAt = remote.role_changed_at ?: 0L
        val remoteHubName = remote.hub_device_name?.takeIf { it.isNotBlank() } ?: remotePeerName
        val newProtocol = remote.role_changed_at != null || remote.dictionary != null ||
            remote.followers != null || remote.kicked_devices != null

        var effectiveIsHub = localIsHub
        var adoptedHub = false
        var appliedDictionary = false
        var hubNote = ""

        fun remoteAsHub(): WireHubConfig = WireHubConfig(
            hub_device_id = remote.hub_device_id?.takeIf { it.isNotBlank() } ?: remotePeerId,
            hub_device_name = remoteHubName,
            config_rev = 0,
            updated_at = remote.updated_at ?: 0L,
            enabled_builtin_cells = remote.enabled_builtin_cells ?: emptyList(),
            ai_config = remote.ai_config,
            role_changed_at = remoteChangedAt,
            dictionary = remote.dictionary,
            followers = remote.followers,
            kicked_devices = remote.kicked_devices,
        )

        if (localIsHub) {
            if (remoteIsHub && remotePeerId != localId) {
                // 对方以根节点身份回应：唯一根节点仲裁后本机自动降为从节点并覆盖词库。
                autoDemoteToFollower(context, remoteHubName)
                effectiveIsHub = false
                val (applied, kicked) = applyHubConfig(context, localId, remoteAsHub())
                if (kicked) {
                    throw IllegalStateException("本机已被主节点「$remoteHubName」移出同步")
                }
                appliedDictionary = applied
                adoptedHub = true
                hubNote = " · 已跟随主节点「$remoteHubName」" + if (applied) "并覆盖词库" else ""
            } else {
                effectiveIsHub = true
                recordFollower(context, remotePeerId, remotePeerName, remote.platform ?: "macos")
                hubNote = " · 主节点（${followers(context).size} 个从节点）"
            }
        } else {
            if (remoteIsHub && remotePeerId != localId) {
                val (applied, kicked) = applyHubConfig(context, localId, remoteAsHub())
                if (kicked) {
                    throw IllegalStateException("本机已被主节点「$remoteHubName」移出同步")
                }
                appliedDictionary = applied
                adoptedHub = true
                hubNote = " · 跟随「$remoteHubName」" + if (applied) "并覆盖词库" else ""
            }
        }

        if (pairingCode.startsWith("zm2-")) VoiceMemory.merge(context,remote.voice_memory)
        if (remote.databases.isNotEmpty()) {
            PortableUserDb.merge(context, remote.databases)
        }
        var addedPhrases = 0
        if (!newProtocol && remote.phrases.isNotEmpty()) {
            // 只有未升级的旧节点才走增量合并；新协议下词库以根节点为准。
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

        if (!adoptedHub) {
            remote.ai_config?.let { rc ->
                applyRemoteAiConfig(context, rc, overwriteExisting = false)
            }
        }

        SettingsPreferences.getPrefsPublic(context).edit()
            .putLong(PREF_LAST_SYNC_MS, System.currentTimeMillis())
            .apply()
        val timeStr = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date())
        "词库与统计已同步（$timeStr · ${remote.databases.size} 个词库" +
            (if (addedPhrases > 0) " · 新增 $addedPhrases 条短语" else "") +
            (if (appliedDictionary) " · 词库已按主节点覆盖" else "") +
            hubNote + "）"
    }
}
