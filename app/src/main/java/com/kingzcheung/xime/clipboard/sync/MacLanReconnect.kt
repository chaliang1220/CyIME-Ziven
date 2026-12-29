package com.kingzcheung.xime.clipboard.sync

import android.app.Application
import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.SystemClock
import com.kingzcheung.xime.platform.AndroidPlatform
import com.kingzcheung.xime.plugin.PluginConfigStoreImpl
import com.kingzcheung.xime.settings.LanUserDbSync
import com.kingzcheung.xime.settings.SettingsPreferences
import java.net.Inet4Address
import java.net.Proxy
import java.net.URI
import java.util.concurrent.TimeUnit
import kotlin.coroutines.resume
import kotlinx.coroutines.*
import kotlinx.coroutines.channels.Channel
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONObject

/** Rediscover a paired Mac without putting its pairing code, or a stable identifier, on Bonjour. */
internal object MacLanReconnect {
    const val PLUGIN = "com.zime.plugin.windows_clipboard"
    private const val TYPE = "_zime-lan._tcp."
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var search: Job? = null
    private val pairingLock = Any()

    fun savePairing(app: Application, origin: String, code: String) = synchronized(pairingLock) {
        val store = PluginConfigStoreImpl(app, PLUGIN)
        if (store.get("pairingCode") != code) {
            store.remove("macProofRequired")
            SettingsPreferences.getPrefsPublic(app).edit().remove(MESH_STATE).apply()
        }
        store.set("serverUrl", origin)
        store.set("pairingCode", code)
        verified = null
    }

    private var lastAttempt = -30_000L
    var onConnected: (() -> Unit)? = null
    private val client by lazy {
        OkHttpClient.Builder().proxy(Proxy.NO_PROXY).followRedirects(false).followSslRedirects(false)
            .callTimeout(1800, TimeUnit.MILLISECONDS).retryOnConnectionFailure(false).build()
    }

    private class Verified(val network: Network, val origin: String, val code: String, val at: Long)
    @Volatile private var verified: Verified? = null

    private fun enabled(app: Context) = SettingsPreferences.isClipboardSyncEnabled(app) &&
        SettingsPreferences.getClipboardSyncPluginId(app) == PLUGIN

    private fun lan(app: Context): Network? {
        val cm = app.getSystemService(ConnectivityManager::class.java)
        val network = cm.activeNetwork ?: return null
        val caps = cm.getNetworkCapabilities(network) ?: return null
        return network.takeIf { caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
            caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) }
    }

    /** A 404 is compatible only at an existing, never-upgraded v1 address. */
    private enum class Response { VERIFIED, LEGACY, REVOKED, FAILED }

    private fun probe(network: Network, origin: String, code: String): Response {
        val nonce = MacLanProof.nonce()
        val request = Request.Builder().url("$origin/api/lan/verify").header("X-ZIME-Nonce", nonce)
            .apply { if (code.startsWith("zm2-")) header("X-ZIME-Grant", code.take(13)) }.build()
        return runCatching {
            client.newBuilder().socketFactory(network.socketFactory).build().newCall(request).execute().use {
                when {
                    it.code == 401 -> Response.REVOKED
                    it.code == 404 && !code.startsWith("zm2-") -> Response.LEGACY
                    it.code == 200 && MacLanProof.valid(origin, code, nonce, it.header("X-ZIME-Proof")) -> Response.VERIFIED
                    else -> Response.FAILED
                }
            }
        }.getOrDefault(Response.FAILED)
    }

    private const val MESH_STATE = "lan_mesh_state_v2"
    private val controlLock = Any()

    fun meshState(context: Context): JSONObject = runCatching {
        JSONObject(SettingsPreferences.getPrefsPublic(context).getString(MESH_STATE, "{}") ?: "{}")
    }.getOrDefault(JSONObject())

    fun sharingPaused(context: Context): Boolean {
        val state = meshState(context)
        return state.optBoolean("sharingPaused") || state.optBoolean("blocked")
    }

    fun exchangeVoice(context: Context, wire: String): String? {
        val ep = LanUserDbSync.configuredEndpoint(context) ?: return null
        val (origin, code) = ep
        if (!code.startsWith("zm2-") || !MacLanProof.localOrigin(origin) ||
            !enabled(context) || !checkEndpoint(context,origin,code)) return null
        val request = Request.Builder().url("$origin/api/voice-memory")
            .header("Authorization",okhttp3.Credentials.basic("zime",code))
            .post((if (sharingPaused(context)) "" else wire).toRequestBody()).build()
        return client.newCall(request).execute().use {
            if (!it.isSuccessful || it.body.contentLength() !in 0..250_000 ||
                ep != LanUserDbSync.configuredEndpoint(context)) null else it.body.string()
        }
    }

    fun meshCommand(context: Context, action: String, id: String = "") = synchronized(controlLock) {
        val app = context.applicationContext as Application
        val ep = LanUserDbSync.configuredEndpoint(app) ?: error("请先配对")
        val (origin, code) = ep
        check(code.startsWith("zm2-")) { "请使用附近设备重新配对" }
        val prefs = SettingsPreferences.getPrefsPublic(app)
        val me = LanUserDbSync.deviceId(app)
        if (action == "mute") {
            prefs.edit().putString(MESH_STATE, meshState(app).put("sharingPaused", true).toString()).apply()
        }
        val response = runCatching {
            check(checkEndpoint(app, origin, code)) { "无法验证主机，请检查连接或重新配对" }
            val request = Request.Builder().url("$origin/api/mesh")
                .header("Authorization", okhttp3.Credentials.basic("zime", code))
                .post(JSONObject().put("action", action).put("id", id).toString().toRequestBody()).build()
            client.newCall(request).execute().use {
                check(it.isSuccessful) { "操作未授权或配对已失效" }
                JSONObject(it.body.string())
            }
        }
        synchronized(pairingLock) {
            check(LanUserDbSync.configuredEndpoint(app) == ep) { "设备已切换" }
            if (action == "leave" || response.getOrNull()?.optBoolean("removed") == true) {
                val store = PluginConfigStoreImpl(app, PLUGIN)
                store.remove("pairingCode")
                store.remove("serverUrl")
                store.remove("macProofRequired")
                verified = null
                prefs.edit().remove(MESH_STATE).apply()
                SettingsPreferences.setClipboardSyncEnabled(app, false)
                LanUserDbSync.setIsHub(app, false)
            } else {
                val state = response.getOrThrow()
                fun contains(key: String, value: String): Boolean {
                    val list = state.optJSONArray(key) ?: return false
                    return (0 until list.length()).any { list.optString(it) == value }
                }
                val hub = state.getString("owner") == me
                state.put("blocked", contains("paused", me))
                state.put("sharingPaused", contains("muted", me))
                if (LanUserDbSync.isHub(app) != hub) LanUserDbSync.setIsHub(app, hub)
                if (state.toString() != prefs.getString(MESH_STATE, null)) {
                    prefs.edit().putString(MESH_STATE, state.toString()).apply()
                }
            }
        }
        Unit
    }

    /** A live proof bypasses the 60s trust cache. Legacy hosts need the authenticated fallback. */
    fun heartbeat(context: Context, origin: String, code: String): LanUserDbSync.ConnectionState? {
        if (!MacLanProof.localOrigin(origin)) return null
        val app = context.applicationContext
        val network = lan(app) ?: return LanUserDbSync.ConnectionState.OFFLINE
        return when (probe(network, origin, code)) {
            Response.VERIFIED -> if (network == lan(app)) LanUserDbSync.ConnectionState.ONLINE else LanUserDbSync.ConnectionState.OFFLINE
            Response.LEGACY -> null
            Response.REVOKED -> LanUserDbSync.ConnectionState.AUTH_ERROR
            Response.FAILED -> LanUserDbSync.ConnectionState.OFFLINE
        }
    }

    /** Check an existing endpoint before sending credentials, including native image and dictionary sync. */
    fun checkEndpoint(context: Context, origin: String, code: String): Boolean {
        if (!MacLanProof.localOrigin(origin)) return true // custom domains and HTTPS keep their own transport
        val app = context.applicationContext as Application
        val network = lan(app) ?: return false
        val cached = verified
        if (cached != null && cached.network == network && cached.origin == origin && cached.code == code &&
            SystemClock.elapsedRealtime() - cached.at < 60_000) return true
        val store = PluginConfigStoreImpl(app, PLUGIN)
        val result = probe(network, origin, code)
        if (result == Response.FAILED || result == Response.REVOKED) { request(app); return false }
        return synchronized(pairingLock) {
            if (network != lan(app) || LanUserDbSync.configuredEndpoint(app) != (origin to code)) return false
            if (result == Response.LEGACY) return store.get("macProofRequired") == null && !store.isUnreadable("macProofRequired")
            if (store.get("macProofRequired") != "1") store.set("macProofRequired", "1")
            verified = Verified(network, origin, code, SystemClock.elapsedRealtime())
            true
        }
    }

    /** Coalesce wakeups. A changed default network supersedes any callbacks from the previous one. */
    fun request(context: Context, changed: Boolean = false) {
        val app = context.applicationContext as Application
        scope.launch {
            if (changed) {
                search?.cancel()
                search = null
                verified = null
                lastAttempt = -30_000L
            }
            if (search?.isActive == true || !enabled(app)) return@launch
            val network = lan(app) ?: return@launch
            val now = SystemClock.elapsedRealtime()
            if (now - lastAttempt < 30_000) return@launch
            lastAttempt = now
            search = scope.launch(Dispatchers.IO) attempt@{
                try {
                    val saved = LanUserDbSync.configuredEndpoint(app) ?: return@attempt
                    if (!MacLanProof.localOrigin(saved.first)) return@attempt
                    val origin = findMac(app, network, saved) ?: return@attempt
                    ensureActive()
                    if (network != lan(app) || !enabled(app)) return@attempt
                    val store = PluginConfigStoreImpl(app, PLUGIN)
                    synchronized(pairingLock) {
                        if (LanUserDbSync.configuredEndpoint(app) != saved) return@attempt
                        if (store.get("macProofRequired") != "1") store.set("macProofRequired", "1")
                        if (origin != saved.first) {
                            val host = URI(origin).host
                            SettingsPreferences.authorizePluginHost(app, PLUGIN, host)
                            store.set("serverUrl", origin)
                            val old = URI(saved.first).host
                            if (old != host) SettingsPreferences.revokePluginHost(app, PLUGIN, old)
                        }
                        verified = Verified(network, origin, saved.second, SystemClock.elapsedRealtime())
                    }
                    withContext(Dispatchers.Main) { onConnected?.invoke() }
                    android.util.Log.i("MacLanReconnect", if (origin == saved.first) "Paired Mac verified" else "Paired Mac address refreshed")
                    if (origin != saved.first || LanUserDbSync.connectionState.value == LanUserDbSync.ConnectionState.OFFLINE)
                        LanUserDbSync.probeConnection(app)
                } catch (e: CancellationException) { throw e }
                catch (_: Exception) { /* Keep the saved pairing if NSD or the keystore is unavailable. */ }
            }
        }
    }

    // The laptop may wake or join Wi-Fi later than the phone. No periodic scans while connected.
    private suspend fun findMac(app: Application, network: Network, saved: Pair<String, String>): String? {
        for (wait in longArrayOf(0, 20_000, 90_000)) {
            delay(wait)
            if (network != lan(app) || !enabled(app) || LanUserDbSync.configuredEndpoint(app) != saved) return null
            val result = probe(network, saved.first, saved.second)
            if (result == Response.VERIFIED) return saved.first
            discover(app, network, saved.second)?.let { return it }
            if (result == Response.LEGACY && PluginConfigStoreImpl(app, PLUGIN).get("macProofRequired") == null) return null
        }
        return null
    }

    @Suppress("DEPRECATION")
    private suspend fun discover(app: Application, network: Network, code: String): String? = withTimeoutOrNull(10_000) {
        val nsd = app.getSystemService(NsdManager::class.java)
        val queue = Channel<NsdServiceInfo>(16)
        val listener = object : NsdManager.DiscoveryListener {
            override fun onDiscoveryStarted(type: String) {}
            override fun onDiscoveryStopped(type: String) { queue.close() }
            override fun onStartDiscoveryFailed(type: String, error: Int) { queue.close() }
            override fun onStopDiscoveryFailed(type: String, error: Int) { queue.close() }
            override fun onServiceFound(info: NsdServiceInfo) { queue.trySend(info) }
            override fun onServiceLost(info: NsdServiceInfo) {}
        }
        try {
            nsd.discoverServices(TYPE, NsdManager.PROTOCOL_DNS_SD, listener)
            val seen = mutableSetOf<String>()
            for (service in queue) {
                val resolved = withTimeoutOrNull(2500) {
                    suspendCancellableCoroutine<NsdServiceInfo?> { cont ->
                        nsd.resolveService(service, object : NsdManager.ResolveListener {
                            override fun onResolveFailed(info: NsdServiceInfo, error: Int) { cont.resume(null) }
                            override fun onServiceResolved(info: NsdServiceInfo) { cont.resume(info) }
                        })
                    }
                } ?: continue
                val addresses = if (AndroidPlatform.nsdHostAddresses) resolved.hostAddresses else listOfNotNull(resolved.host)
                for (ip in addresses.filterIsInstance<Inet4Address>()) {
                    ensureActive()
                    val origin = "http://${ip.hostAddress}:${resolved.port}"
                    if (!MacLanProof.localOrigin(origin) || !seen.add(origin)) continue
                    if (probe(network, origin, code) == Response.VERIFIED) return@withTimeoutOrNull origin
                }
            }
            null
        } finally {
            queue.close()
            runCatching { nsd.stopServiceDiscovery(listener) }
        }
    }
}
