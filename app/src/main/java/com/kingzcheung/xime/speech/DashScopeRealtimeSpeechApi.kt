package com.kingzcheung.xime.speech

import com.kingzcheung.xime.settings.InputLanguage
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import okio.ByteString.Companion.toByteString
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.net.URLEncoder
import java.util.Base64
import java.util.UUID
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * 统一的在线实时双向流式会话接口（火山引擎豆包 / 阿里百炼千问实时 / Paraformer 实时共用）。
 */
internal interface OnlineLiveSession {
    val latestTranscript: String
    fun feed(pcmChunk: ByteArray)
    fun finish(timeoutMs: Long = 8_000L): String
    fun cancel()
}

/**
 * 阿里云百炼 / DashScope 实时双向流式语音识别（WebSocket）：
 *
 * 自动适配两条官方实时协议：
 * 1. **Qwen Realtime 协议**（`wss://dashscope.aliyuncs.com/api-ws/v1/realtime`，模型如 `qwen3-asr-flash-realtime`）：
 *    - 建连时携带 `?model=<model>` 与 `Authorization: Bearer <apiKey>`、`OpenAI-Beta: realtime=v1`；
 *    - `session.update` 配置 16kHz PCM + 手动提交模式（`turn_detection: null`）；
 *    - 说话中按 200ms 切片发 `input_audio_buffer.append`（Base64 PCM），实时接收
 *      `conversation.item.input_audio_transcription.text` / `.delta` 边说边出字；
 *    - 松手时发 `input_audio_buffer.commit` + `session.finish`，等 `.completed` / `session.finished` 定稿。
 * 2. **DashScope Inference 双工协议**（`wss://dashscope.aliyuncs.com/api-ws/v1/inference`，模型如 `paraformer-realtime-v2` / `fun-asr-realtime`）：
 *    - 建连后发 `run-task`（`task_group: audio`, `task: asr`, `function: recognition`, `format: pcm`, `sample_rate: 16000`）；
 *    - 收到 `task-started` 后直接以二进制帧流式发送 200ms 原始 PCM，实时接收 `result-generated` 边说边出字；
 *    - 松手时发 `finish-task`，等 `task-finished` 定稿。
 */
internal object DashScopeRealtimeSpeechApi {
    const val QWEN_REALTIME_URL = "wss://dashscope.aliyuncs.com/api-ws/v1/realtime"
    const val INFERENCE_WS_URL = "wss://dashscope.aliyuncs.com/api-ws/v1/inference"
    const val DEFAULT_QWEN_REALTIME_MODEL = "qwen3-asr-flash-realtime"
    const val DEFAULT_PARAFORMER_MODEL = "paraformer-realtime-v2"

    /** 200 ms @ 16 kHz / 16-bit mono PCM = 6400 字节。 */
    private const val CHUNK_BYTES = 6400

    enum class Protocol { QWEN_REALTIME, INFERENCE }

    fun isDashScopeRealtime(baseUrl: String, model: String = ""): Boolean {
        val u = baseUrl.trim().lowercase()
        val m = model.trim().lowercase()
        if (u.startsWith("wss://") || u.startsWith("ws://")) {
            if ("dashscope" in u || "aliyuncs.com" in u || "qianwenaiapi.com" in u) return true
        }
        return m.startsWith("qwen3-asr") && "realtime" in m ||
            m.startsWith("paraformer-realtime") ||
            m.startsWith("fun-asr-realtime")
    }

    fun protocolFor(baseUrl: String, model: String): Protocol {
        val u = baseUrl.trim().lowercase()
        val m = model.trim().lowercase()
        if ("/api-ws/v1/inference" in u || m.startsWith("paraformer") || m.startsWith("fun-asr")) {
            return Protocol.INFERENCE
        }
        return Protocol.QWEN_REALTIME
    }

    fun endpoint(baseUrl: String, model: String): String {
        val trimmed = baseUrl.trim().trimEnd('/')
        val proto = protocolFor(trimmed, model)
        val wsBase = when {
            trimmed.startsWith("wss://", ignoreCase = true) || trimmed.startsWith("ws://", ignoreCase = true) -> trimmed
            proto == Protocol.INFERENCE -> INFERENCE_WS_URL
            else -> QWEN_REALTIME_URL
        }
        if (proto == Protocol.INFERENCE) return wsBase
        val effectiveModel = model.trim().ifEmpty { DEFAULT_QWEN_REALTIME_MODEL }
        if ("model=" in wsBase.lowercase()) return wsBase
        val sep = if ('?' in wsBase) "&" else "?"
        return "$wsBase${sep}model=${URLEncoder.encode(effectiveModel, "UTF-8")}"
    }

    internal fun qwenSessionUpdateJson(language: InputLanguage, hotwords: List<String> = emptyList()): String {
        val transcription = JSONObject().apply {
            when (language) {
                InputLanguage.CHINESE -> put("language", "zh")
                InputLanguage.ENGLISH -> put("language", "en")
                InputLanguage.JAPANESE -> put("language", "ja")
                else -> Unit
            }
            if (hotwords.isNotEmpty()) {
                put("corpus", JSONObject().put("text", hotwords.take(50).joinToString(" ")))
            }
        }
        val session = JSONObject()
            .put("modalities", JSONArray().put("text"))
            .put("input_audio_format", "pcm")
            .put("sample_rate", 16000)
            .put("input_audio_transcription", transcription)
            .put("turn_detection", JSONObject.NULL)
        return JSONObject()
            .put("event_id", "evt_${UUID.randomUUID().toString().replace("-", "").take(12)}")
            .put("type", "session.update")
            .put("session", session)
            .toString()
    }

    internal fun inferenceRunTaskJson(taskId: String, model: String, language: InputLanguage): String {
        val params = JSONObject()
            .put("format", "pcm")
            .put("sample_rate", 16000)
            .put("punctuation_prediction_enabled", true)
            .put("inverse_text_normalization_enabled", true)
        val hints = when (language) {
            InputLanguage.CHINESE -> JSONArray().put("zh").put("en")
            InputLanguage.ENGLISH -> JSONArray().put("en")
            InputLanguage.JAPANESE -> JSONArray().put("ja")
            else -> null
        }
        if (hints != null) params.put("language_hints", hints)
        return JSONObject()
            .put(
                "header",
                JSONObject()
                    .put("action", "run-task")
                    .put("task_id", taskId)
                    .put("streaming", "duplex"),
            )
            .put(
                "payload",
                JSONObject()
                    .put("task_group", "audio")
                    .put("task", "asr")
                    .put("function", "recognition")
                    .put("model", model.trim().ifEmpty { DEFAULT_PARAFORMER_MODEL })
                    .put("parameters", params)
                    .put("input", JSONObject()),
            )
            .toString()
    }

    internal fun inferenceFinishTaskJson(taskId: String): String =
        JSONObject()
            .put(
                "header",
                JSONObject()
                    .put("action", "finish-task")
                    .put("task_id", taskId)
                    .put("streaming", "duplex"),
            )
            .put("payload", JSONObject().put("input", JSONObject()))
            .toString()

    /** 测试模式或整段兜底调用：将 PCM 按 200ms 喂给流式会话并等待定稿。 */
    fun transcribe(
        client: OkHttpClient,
        baseUrl: String,
        apiKey: String,
        model: String,
        language: InputLanguage,
        pcm: ByteArray,
        httpError: (Int, String?) -> String,
        hotwords: List<String> = emptyList(),
        timeoutMs: Long = 10_000L,
    ): String {
        val session = LiveSession(client, baseUrl, apiKey, model, language, hotwords, httpError) {}
        return try {
            feedPcmInChunks(pcm, CHUNK_BYTES) { session.feed(it) }
            session.finish(timeoutMs)
        } finally {
            session.cancel()
        }
    }

    class LiveSession(
        private val client: OkHttpClient,
        baseUrl: String,
        private val apiKey: String,
        private val model: String,
        private val language: InputLanguage,
        private val hotwords: List<String> = emptyList(),
        private val httpError: (Int, String?) -> String,
        private val onPartial: (String) -> Unit,
    ) : OnlineLiveSession {
        private val protocol = protocolFor(baseUrl, model)
        private val url = endpoint(baseUrl, model)
        private val taskId = UUID.randomUUID().toString().replace("-", "")
        private val lock = Any()
        private val pending = ByteArrayOutputStream()
        private val queued = ArrayList<ByteArray>()
        private var socket: WebSocket? = null
        private var readyToStream = false
        private var finishRequested = false
        private val ended = AtomicBoolean(false)
        private val done = CountDownLatch(1)

        // 累积已定稿句子 + 当前未定稿片段
        private val committed = StringBuilder()
        private var currentPartial = ""
        @Volatile private var finalText: String? = null
        @Volatile private var failure: String? = null
        @Volatile private var latest = ""

        override val latestTranscript: String get() = latest

        /** 在开始录音时立即预建 WebSocket 连接，把 TLS 握手隐藏在用户开口之前。 */
        fun preconnect() {
            synchronized(lock) {
                if (ended.get() || socket != null) return
                openLocked()
            }
        }

        override fun feed(pcmChunk: ByteArray) {
            if (pcmChunk.isEmpty() || ended.get()) return
            synchronized(lock) {
                if (ended.get() || finishRequested) return
                if (socket == null) openLocked()
                pending.write(pcmChunk)
                drainFullChunksLocked()
            }
        }

        override fun finish(timeoutMs: Long): String {
            synchronized(lock) {
                if (ended.get()) {
                    failure?.let { error(it) }
                    return (finalText ?: latest).trim()
                }
                finishRequested = true
                if (socket == null) {
                    if (pending.size() == 0) {
                        completeLocked("", null)
                        return ""
                    }
                    openLocked()
                }
                if (readyToStream) {
                    flushRemainingAndFinishLocked()
                }
            }
            if (!done.await(timeoutMs, TimeUnit.MILLISECONDS)) {
                cancel()
                if (latest.isNotBlank()) return latest.trim()
                error("阿里实时语音等待结果超时")
            }
            failure?.let { error(it) }
            return (finalText ?: latest).trim()
        }

        override fun cancel() {
            val ws: WebSocket?
            synchronized(lock) {
                ended.set(true)
                ws = socket
                socket = null
                pending.reset()
                queued.clear()
                done.countDown()
            }
            ws?.cancel()
        }

        private fun openLocked() {
            val req = Request.Builder()
                .url(url)
                .header("Authorization", "Bearer $apiKey")
                .apply {
                    if (protocol == Protocol.QWEN_REALTIME) {
                        header("OpenAI-Beta", "realtime=v1")
                    } else {
                        header("X-DashScope-DataInspection", "enable")
                    }
                }
                .build()
            socket = client.newWebSocket(req, object : WebSocketListener() {
                override fun onOpen(webSocket: WebSocket, response: Response) {
                    synchronized(lock) {
                        if (ended.get()) { webSocket.cancel(); return }
                        if (protocol == Protocol.QWEN_REALTIME) {
                            webSocket.send(qwenSessionUpdateJson(language, hotwords))
                            readyToStream = true
                            flushQueuedLocked(webSocket)
                            if (finishRequested) flushRemainingAndFinishLocked()
                        } else {
                            webSocket.send(inferenceRunTaskJson(taskId, model, language))
                        }
                    }
                }

                override fun onMessage(webSocket: WebSocket, text: String) {
                    handleServerMessage(webSocket, text)
                }

                override fun onClosing(webSocket: WebSocket, code: Int, reason: String) {
                    synchronized(lock) {
                        if (!ended.get()) {
                            if (latest.isNotBlank() && finishRequested) {
                                completeLocked(latest, null)
                            } else {
                                completeLocked(null, "服务器已断开" + reason.takeIf { it.isNotBlank() }?.let { "：$it" }.orEmpty())
                            }
                        }
                    }
                    webSocket.close(1000, null)
                }

                override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                    synchronized(lock) {
                        if (!ended.get()) {
                            val msg = if (response != null && response.code != 101) {
                                val body = runCatching { response.body?.string() }.getOrNull().orEmpty()
                                val detail = runCatching { JSONObject(body) }.getOrNull()
                                    ?.let { OnlineSpeechApi.serverMessage(it, body) }
                                    ?: body.trim().takeIf { it.isNotEmpty() && '<' !in it }?.take(80)
                                httpError(response.code, detail)
                            } else {
                                "连不上阿里实时语音服务"
                            }
                            completeLocked(null, msg)
                        }
                    }
                }
            })
        }

        private fun drainFullChunksLocked() {
            val bytes = pending.toByteArray()
            if (bytes.size < CHUNK_BYTES) return
            var offset = 0
            while (bytes.size - offset >= CHUNK_BYTES) {
                val slice = bytes.copyOfRange(offset, offset + CHUNK_BYTES)
                sendOrQueueLocked(slice)
                offset += CHUNK_BYTES
            }
            pending.reset()
            if (offset < bytes.size) pending.write(bytes, offset, bytes.size - offset)
        }

        private fun sendOrQueueLocked(chunk: ByteArray) {
            val ws = socket
            if (readyToStream && ws != null) {
                sendAudioFrame(ws, chunk)
            } else {
                queued.add(chunk)
            }
        }

        private fun flushQueuedLocked(ws: WebSocket) {
            for (chunk in queued) sendAudioFrame(ws, chunk)
            queued.clear()
        }

        private fun flushRemainingAndFinishLocked() {
            val ws = socket ?: return
            flushQueuedLocked(ws)
            if (pending.size() > 0) {
                val tail = pending.toByteArray()
                pending.reset()
                sendAudioFrame(ws, tail)
            }
            if (protocol == Protocol.QWEN_REALTIME) {
                ws.send(JSONObject().put("type", "input_audio_buffer.commit").toString())
                ws.send(JSONObject().put("type", "session.finish").toString())
            } else {
                ws.send(inferenceFinishTaskJson(taskId))
            }
        }

        private fun sendAudioFrame(ws: WebSocket, pcm: ByteArray) {
            if (protocol == Protocol.QWEN_REALTIME) {
                val frame = JSONObject()
                    .put("type", "input_audio_buffer.append")
                    .put("audio", Base64.getEncoder().encodeToString(pcm))
                    .toString()
                ws.send(frame)
            } else {
                ws.send(pcm.toByteString())
            }
        }

        private fun handleServerMessage(ws: WebSocket, raw: String) {
            val json = runCatching { JSONObject(raw) }.getOrNull() ?: return
            if (protocol == Protocol.QWEN_REALTIME) {
                handleQwenEvent(ws, json)
            } else {
                handleInferenceEvent(ws, json)
            }
        }

        private fun handleQwenEvent(ws: WebSocket, json: JSONObject) {
            val type = json.optString("type")
            var previewToEmit: String? = null
            synchronized(lock) {
                if (ended.get()) return
                when (type) {
                    "conversation.item.input_audio_transcription.text" -> {
                        val stable = json.optString("text")
                        val stash = json.optString("stash")
                        currentPartial = stable + stash
                        val combined = (committed.toString() + currentPartial).trim()
                        if (combined.isNotEmpty() && combined != latest) {
                            latest = combined
                            previewToEmit = combined
                        }
                    }
                    "conversation.item.input_audio_transcription.delta" -> {
                        val delta = json.optString("delta")
                        if (delta.isNotEmpty()) {
                            currentPartial += delta
                            val combined = (committed.toString() + currentPartial).trim()
                            if (combined != latest) {
                                latest = combined
                                previewToEmit = combined
                            }
                        }
                    }
                    "conversation.item.input_audio_transcription.completed" -> {
                        val transcript = json.optString("transcript").trim()
                        if (transcript.isNotEmpty()) {
                            committed.append(transcript)
                        }
                        currentPartial = ""
                        val combined = committed.toString().trim()
                        if (combined.isNotEmpty()) {
                            latest = combined
                            previewToEmit = combined
                        }
                        if (finishRequested) {
                            completeLocked(latest, null)
                            ws.close(1000, null)
                        }
                    }
                    "session.finished" -> {
                        val combined = (committed.toString() + currentPartial).trim().ifEmpty { latest }
                        completeLocked(combined, null)
                        ws.close(1000, null)
                    }
                    "error" -> {
                        val errObj = json.optJSONObject("error")
                        val msg = errObj?.optString("message")?.takeIf { it.isNotBlank() }
                            ?: json.optString("message").takeIf { it.isNotBlank() }
                            ?: "阿里实时语音接口报错"
                        completeLocked(null, msg)
                        ws.close(1000, null)
                    }
                }
            }
            previewToEmit?.let { if (!ended.get()) onPartial(it) }
        }

        private fun handleInferenceEvent(ws: WebSocket, json: JSONObject) {
            val header = json.optJSONObject("header") ?: return
            val event = header.optString("event")
            var previewToEmit: String? = null
            synchronized(lock) {
                if (ended.get()) return
                when (event) {
                    "task-started" -> {
                        readyToStream = true
                        flushQueuedLocked(ws)
                        if (finishRequested) flushRemainingAndFinishLocked()
                    }
                    "result-generated" -> {
                        val sentence = json.optJSONObject("payload")
                            ?.optJSONObject("output")
                            ?.optJSONObject("sentence")
                        val piece = sentence?.optString("text").orEmpty()
                        val sentenceEnd = sentence?.optBoolean("sentence_end", false) == true
                        if (sentenceEnd) {
                            if (piece.isNotEmpty()) committed.append(piece)
                            currentPartial = ""
                        } else {
                            currentPartial = piece
                        }
                        val combined = (committed.toString() + currentPartial).trim()
                        if (combined.isNotEmpty() && combined != latest) {
                            latest = combined
                            previewToEmit = combined
                        }
                    }
                    "task-finished" -> {
                        val combined = (committed.toString() + currentPartial).trim().ifEmpty { latest }
                        completeLocked(combined, null)
                        ws.close(1000, null)
                    }
                    "task-failed" -> {
                        val msg = header.optString("error_message").takeIf { it.isNotBlank() }
                            ?: header.optString("error_code").takeIf { it.isNotBlank() }
                            ?: "阿里实时语音识别失败"
                        completeLocked(null, msg)
                        ws.close(1000, null)
                    }
                }
            }
            previewToEmit?.let { if (!ended.get()) onPartial(it) }
        }

        private fun completeLocked(result: String?, error: String?) {
            if (!ended.compareAndSet(false, true)) return
            finalText = result
            failure = error
            done.countDown()
        }
    }
}
