package com.kingzcheung.xime.settings

import android.content.Context
import com.kingzcheung.xime.clipboard.sync.MacLanReconnect
import android.util.AtomicFile
import com.kingzcheung.xime.core.ZimeCoreNative
import com.kingzcheung.xime.service.VoiceCorrections
import java.io.File
import java.util.concurrent.Executors
import org.json.JSONArray
import org.json.JSONObject

/** One writer in the IME/settings process. The ASR process only reads the hotword cache. */
internal object VoiceMemory {
    private val worker = Executors.newSingleThreadExecutor()
    private const val PREF = "voice_memory_v1"
    private fun prefs(context: Context) = context.getSharedPreferences("zime_voice_memory", Context.MODE_PRIVATE)
    private const val HOT = "voice/approved.txt"

    fun hot(context: Context): List<String> = runCatching {
        File(context.filesDir, HOT).readLines().take(80)
    }.getOrDefault(emptyList())

    fun correct(context: Context, text: String): String {
        val rules = prefs(context).getString("voice_rules_v1", null)
        return if (rules.isNullOrEmpty()) text else VoiceCorrections.of(rules).apply(text)
    }

    @Volatile private var nextPull = 0L
    fun refresh(context: Context, force: Boolean = false) {
        if (IncognitoState.active || SettingsPreferences.isLockWordOrder(context)) return
        val now = android.os.SystemClock.elapsedRealtime()
        if (!force && now < nextPull) return
        nextPull = now + 60_000L
        val app = context.applicationContext ?: return
        worker.execute {
            runCatching {
                if (!ZimeCoreNative.available || prefs(app).getBoolean("voice_disabled_v1",false)) return@runCatching
                if (prefs(app).getBoolean("pending",false)) command(app,JSONObject().put("op","status"))
                MacLanReconnect.exchangeVoice(app, wire(app).orEmpty())?.let {
                    if (it.isNotEmpty() && it != wire(app)) merge(app,it)
                }
            }
        }
    }

    fun hear(context: Context, text: String, confirmed: List<String>, edited: String? = null) {
        if (text.isBlank() || text.length > 4096 || IncognitoState.active ||
            SettingsPreferences.isLockWordOrder(context) || !ZimeCoreNative.available) return
        val app = context.applicationContext
        worker.execute {
            runCatching {
                val clean = text.map { if (it.isSurrogate()) ' ' else it }.joinToString("")
                val previous = wire(app)
                if (edited != null) {
                    command(app, JSONObject().put("op","edit").put("before",clean).put("after",edited))
                } else command(app, JSONObject().put("op", "hear").put("text", clean)
                    .put("confirmed", JSONArray(confirmed.filter { it.length <= 12 && it.all { c -> c in '一'..'龥' } })))
                if (previous != wire(app)) refresh(app, true)
            }
        }
    }

    fun wire(context: Context): String? =
        prefs(context).getString("voice_wire_v1", null)

    fun merge(context: Context, wire: String?) {
        if (!ZimeCoreNative.available || wire.isNullOrBlank() || wire.length > 250_000 ||
            SettingsPreferences.isLockWordOrder(context)) return
        runCatching { command(context, JSONObject().put("op","merge").put("wire",wire)) }
    }

    @Synchronized
    fun command(context: Context, cmd: JSONObject): JSONObject {
        check(ZimeCoreNative.available) { "当前安装包未包含语音学习引擎" }
        val prefs = prefs(context)
        val previous = prefs.getString(PREF, "{}") ?: "{}"
        val result = JSONObject(ZimeCoreNative.nativeVoiceMemory(previous, cmd.toString()))
        check(!result.has("error")) { result.optString("error") }
        val view = result.getJSONObject("view")
        val state = result.getString("state")
        val rules = view.getJSONObject("rules")
        val lines = rules.keys().asSequence().joinToString("\n") { "$it\t${rules.getString(it)}" }
        val hot = view.getJSONArray("hot")
        val file = File(context.filesDir, HOT)
        if (previous != state || !file.exists()) {
            val dest = AtomicFile(file)
            file.parentFile?.mkdirs()
            val out = dest.startWrite()
            try {
                out.write((0 until hot.length()).joinToString("\n") { hot.getString(it) }.toByteArray())
                dest.finishWrite(out)
            } catch (e: Exception) { dest.failWrite(out); throw e }
            check(prefs.edit().putBoolean("pending",view.getString("rows").isNotEmpty()).putBoolean("voice_disabled_v1",!view.getBoolean("enabled")).putString(PREF, state).putString("voice_rules_v1", lines)
                .putString("voice_wire_v1", view.getString("wire").takeIf { view.getBoolean("enabled") })
                .commit()) { "语音记忆保存失败" }
        }
        val rows = view.getString("rows")
        if (rows.isNotEmpty() && !SettingsPreferences.isLockWordOrder(context)) {
            val snapshot = "# Rime user dictionary\n#@/db_name\tzime\n#@/db_type\tuserdb\n#@/tick\t1\n$rows"
            val ok = runCatching { PortableUserDb.merge(context, listOf(PortableUserDb("zime",snapshot))) }.isSuccess
            if (ok) return command(context, JSONObject().put("op","ack"))
        }
        view.remove("rows")
        view.remove("wire")
        view.remove("hot")
        return view.put("pending", rows.isNotEmpty())
    }
}
