package com.kingzcheung.xime.speech

import android.content.Context
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.TimeUnit

/**
 * 语音识别后自动 AI 调整表述方式与润色（OpenAI 兼容 /chat/completions）：
 * - 去口水词（嗯、呃、就是说、那个）、修正口误重复、自动补全标点；
 * - 支持多种风格切换（口语润色 / 职场正式 / 精简要点 / 轻松聊天）；
 * - 可通过局域网与 macOS 端同步同一套配置，失败时静默回退原文，绝不丢字。
 */
object VoiceAiPolisher {
    private const val PREFS = "voice_ai_polish"
    private const val KEY_ENABLED = "enabled"
    private const val KEY_BASE_URL = "base_url"
    private const val KEY_API_KEY = "api_key"
    private const val KEY_MODEL = "model"
    private const val KEY_STYLE = "style"

    const val DEFAULT_BASE_URL = "https://api.deepseek.com/v1"
    const val DEFAULT_MODEL = "deepseek-chat"

    enum class Style(val id: String, val label: String, val systemPrompt: String) {
        SMOOTH(
            "smooth",
            "口语润色",
            "你是输入法文本润色助手。请将用户的口语或草稿整理为自然、通顺的书面中文：去掉「嗯、呃、就是说、那个」等口水词和明显口误重复，补全恰当标点，严格保留原意。只输出润色后的最终文本，不要解释、不要加引号。"
        ),
        FORMAL(
            "formal",
            "职场正式",
            "你是职场文字助手。请将用户输入改写为礼貌、得体、专业、条理清晰的职场沟通表达，保留全部关键信息。只输出改写后的最终文本，不要解释、不要加引号。"
        ),
        CONCISE(
            "concise",
            "精简要点",
            "你是精简表达助手。请提炼用户输入的核心意思，去掉赘述和重复，改写为简短干练、直奔主题的句子。只输出改写后的最终文本，不要解释、不要加引号。"
        ),
        CASUAL(
            "casual",
            "轻松聊天",
            "你是聊天润色助手。请将用户输入改写为自然、亲切、轻松的日常聊天口吻，通顺易读不生硬。只输出改写后的最终文本，不要解释、不要加引号。"
        ),
        TRANSLATE(
            "translate",
            "中英互译",
            "你是专业中英互译助手。若用户输入以中文为主，请翻译为地道自然的英文；若以英文为主，请翻译为准确流畅的简体中文。只输出译文，不要解释、不要加引号。"
        );

        companion object {
            fun fromId(id: String?): Style = entries.firstOrNull { it.id == id } ?: SMOOTH
        }
    }

    data class Preset(val name: String, val baseUrl: String, val model: String)

    val presets = listOf(
        Preset("DeepSeek", "https://api.deepseek.com/v1", "deepseek-chat"),
        Preset("阿里百炼", "https://dashscope.aliyuncs.com/compatible-mode/v1", "qwen-turbo"),
        Preset("硅基流动", "https://api.siliconflow.cn/v1", "Qwen/Qwen2.5-7B-Instruct"),
        Preset("豆包", "https://ark.cn-beijing.volces.com/api/v3", "doubao-1-5-lite-32k-250115"),
        Preset("OpenAI", "https://api.openai.com/v1", "gpt-4o-mini"),
    )

    data class Config(
        val enabled: Boolean,
        val baseUrl: String,
        val apiKey: String,
        val model: String,
        val style: Style,
    )

    private val client by lazy {
        OkHttpClient.Builder()
            .connectTimeout(6, TimeUnit.SECONDS)
            .readTimeout(12, TimeUnit.SECONDS)
            .writeTimeout(10, TimeUnit.SECONDS)
            .build()
    }

    /** 立即中止所有在途的 AI 润色请求。 */
    fun cancelInFlight() {
        runCatching { client.dispatcher.cancelAll() }
    }

    private fun prefs(context: Context) =
        (context.applicationContext ?: context).getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun config(context: Context): Config {
        val p = prefs(context)
        return Config(
            enabled = p.getBoolean(KEY_ENABLED, false),
            baseUrl = p.getString(KEY_BASE_URL, DEFAULT_BASE_URL)?.trim()?.ifBlank { DEFAULT_BASE_URL } ?: DEFAULT_BASE_URL,
            apiKey = p.getString(KEY_API_KEY, "")?.trim().orEmpty(),
            model = p.getString(KEY_MODEL, DEFAULT_MODEL)?.trim()?.ifBlank { DEFAULT_MODEL } ?: DEFAULT_MODEL,
            style = Style.fromId(p.getString(KEY_STYLE, Style.SMOOTH.id)),
        )
    }

    fun save(context: Context, cfg: Config) {
        prefs(context).edit()
            .putBoolean(KEY_ENABLED, cfg.enabled)
            .putString(KEY_BASE_URL, cfg.baseUrl.trim())
            .putString(KEY_API_KEY, cfg.apiKey.trim())
            .putString(KEY_MODEL, cfg.model.trim())
            .putString(KEY_STYLE, cfg.style.id)
            .apply()
    }

    fun isActive(context: Context): Boolean {
        val cfg = config(context)
        return cfg.enabled && cfg.apiKey.isNotBlank() && cfg.baseUrl.isNotBlank() && cfg.model.isNotBlank()
    }

    /** 同步调用（需在 IO/后台线程调用）。 */
    fun polish(context: Context, rawText: String, styleOverride: Style? = null): Result<String> {
        val trimmed = rawText.trim()
        if (trimmed.length < 3) return Result.success(rawText)
        val cfg = config(context)
        if (cfg.apiKey.isBlank() || cfg.baseUrl.isBlank() || cfg.model.isBlank()) {
            return Result.failure(IllegalStateException("请先填写 AI 润色 API 密钥与模型"))
        }
        val style = styleOverride ?: cfg.style
        val base = cfg.baseUrl.trimEnd('/')
        val endpoint = if (base.endsWith("/chat/completions")) base else "$base/chat/completions"

        val hotwords = VoiceWords.cloudHotwords(context, 80)
        val hotwordsJson = JSONArray(hotwords).toString()
        val systemPrompt = com.kingzcheung.xime.core.ZimeCoreNative.aiPolishPrompt(style.id, hotwordsJson)
            ?: if (hotwords.isEmpty()) {
                style.systemPrompt
            } else {
                style.systemPrompt + "\n参考用户个人词库（若发现同音或近音错别字，结合上下文优先修正为这些准确词条）：${hotwords.joinToString("、")}"
            }

        val bodyJson = JSONObject().apply {
            put("model", cfg.model)
            put("temperature", 0.25)
            put("messages", JSONArray().apply {
                put(JSONObject().put("role", "system").put("content", systemPrompt))
                put(JSONObject().put("role", "user").put("content", trimmed))
            })
        }

        return runCatching {
            val req = Request.Builder()
                .url(endpoint)
                .header("Authorization", "Bearer ${cfg.apiKey}")
                .header("Content-Type", "application/json; charset=utf-8")
                .post(bodyJson.toString().toRequestBody("application/json; charset=utf-8".toMediaType()))
                .build()
            client.newCall(req).execute().use { resp ->
                val text = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) {
                    error("HTTP ${resp.code}：${text.take(120)}")
                }
                val content = JSONObject(text)
                    .optJSONArray("choices")
                    ?.optJSONObject(0)
                    ?.optJSONObject("message")
                    ?.optString("content")
                    ?.trim()
                if (content.isNullOrBlank()) trimmed else content
            }
        }
    }
}
