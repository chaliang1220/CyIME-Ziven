package com.kingzcheung.xime.speech

import com.kingzcheung.xime.settings.InputLanguage
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DashScopeRealtimeSpeechApiTest {
    @Test fun detectsRealtimeEndpointsAndProtocols() {
        assertTrue(DashScopeRealtimeSpeechApi.isDashScopeRealtime(DashScopeRealtimeSpeechApi.QWEN_REALTIME_URL, "qwen3-asr-flash-realtime"))
        assertTrue(DashScopeRealtimeSpeechApi.isDashScopeRealtime(DashScopeRealtimeSpeechApi.INFERENCE_WS_URL, "paraformer-realtime-v2"))
        assertTrue(DashScopeRealtimeSpeechApi.isDashScopeRealtime("https://dashscope.aliyuncs.com/compatible-mode/v1", "qwen3-asr-flash-realtime"))
        assertTrue(DashScopeRealtimeSpeechApi.isDashScopeRealtime("https://dashscope.aliyuncs.com/compatible-mode/v1", "fun-asr-realtime"))
        assertFalse(DashScopeRealtimeSpeechApi.isDashScopeRealtime("https://dashscope.aliyuncs.com/compatible-mode/v1", "qwen3-asr-flash"))
        assertFalse(DashScopeRealtimeSpeechApi.isDashScopeRealtime("https://api.openai.com/v1", "whisper-1"))

        assertEquals(
            DashScopeRealtimeSpeechApi.Protocol.QWEN_REALTIME,
            DashScopeRealtimeSpeechApi.protocolFor(DashScopeRealtimeSpeechApi.QWEN_REALTIME_URL, "qwen3-asr-flash-realtime"),
        )
        assertEquals(
            DashScopeRealtimeSpeechApi.Protocol.INFERENCE,
            DashScopeRealtimeSpeechApi.protocolFor(DashScopeRealtimeSpeechApi.INFERENCE_WS_URL, "paraformer-realtime-v2"),
        )
        assertEquals(
            "wss://dashscope.aliyuncs.com/api-ws/v1/realtime?model=qwen3-asr-flash-realtime",
            DashScopeRealtimeSpeechApi.endpoint(DashScopeRealtimeSpeechApi.QWEN_REALTIME_URL, "qwen3-asr-flash-realtime"),
        )
        assertEquals(
            "wss://dashscope.aliyuncs.com/api-ws/v1/inference",
            DashScopeRealtimeSpeechApi.endpoint("https://dashscope.aliyuncs.com/compatible-mode/v1", "paraformer-realtime-v2"),
        )
    }

    @Test fun qwenSessionUpdateIncludesPcmHotwordsAndManualCommit() {
        val json = JSONObject(DashScopeRealtimeSpeechApi.qwenSessionUpdateJson(InputLanguage.CHINESE, listOf("莱茵金属", "雾凇拼音")))
        assertEquals("session.update", json.getString("type"))
        val session = json.getJSONObject("session")
        assertEquals("pcm", session.getString("input_audio_format"))
        assertEquals(16000, session.getInt("sample_rate"))
        assertTrue(session.isNull("turn_detection"))
        val trans = session.getJSONObject("input_audio_transcription")
        assertEquals("zh", trans.getString("language"))
        assertTrue(trans.getJSONObject("corpus").getString("text").contains("莱茵金属"))
    }

    @Test fun inferenceRunAndFinishPayloadsMatchDashScopeSchema() {
        val run = JSONObject(DashScopeRealtimeSpeechApi.inferenceRunTaskJson("task123", "paraformer-realtime-v2", InputLanguage.CHINESE))
        assertEquals("run-task", run.getJSONObject("header").getString("action"))
        assertEquals("task123", run.getJSONObject("header").getString("task_id"))
        val payload = run.getJSONObject("payload")
        assertEquals("paraformer-realtime-v2", payload.getString("model"))
        assertEquals("pcm", payload.getJSONObject("parameters").getString("format"))
        assertEquals(16000, payload.getJSONObject("parameters").getInt("sample_rate"))

        val fin = JSONObject(DashScopeRealtimeSpeechApi.inferenceFinishTaskJson("task123"))
        assertEquals("finish-task", fin.getJSONObject("header").getString("action"))
        assertEquals("task123", fin.getJSONObject("header").getString("task_id"))
    }

    @Test fun chatAudioBodyMergesPolishPromptForOmniModels() {
        val rawBody = OnlineSpeechApi.chatAudioBody("qwen3.5-omni-flash", ByteArray(64), InputLanguage.CHINESE, listOf("ZIME"))
        val rawPrompt = rawBody.getJSONArray("messages").getJSONObject(0).getJSONArray("content").getJSONObject(1).getString("text")
        assertTrue(rawPrompt.contains("逐字精确转写"))
        assertTrue(rawPrompt.contains("ZIME"))

        val polishedBody = OnlineSpeechApi.chatAudioBody(
            "qwen3.5-omni-flash",
            ByteArray(64),
            InputLanguage.CHINESE,
            listOf("ZIME"),
            polishStyle = VoiceAiPolisher.Style.SMOOTH,
        )
        val polishedPrompt = polishedBody.getJSONArray("messages").getJSONObject(0).getJSONArray("content").getJSONObject(1).getString("text")
        assertTrue(polishedPrompt.contains(VoiceAiPolisher.Style.SMOOTH.systemPrompt))
        assertTrue(polishedPrompt.contains("ZIME"))
    }

    @Test fun trimSilenceCutsDeadPaddingAndPreservesSpeech() {
        // 1s silence + 0.5s speech + 1s silence = 2.5s @ 16kHz 16-bit mono (80,000 bytes)
        val totalBytes = 16000 * 2 * 5 / 2
        val pcm = ByteArray(totalBytes)
        val speechStart = 16000 * 2
        val speechEnd = 16000 * 2 * 3 / 2
        var i = speechStart
        while (i + 1 < speechEnd) {
            pcm[i] = 0x00
            pcm[i + 1] = 0x10 // sample = 4096 (loud speech)
            i += 2
        }
        val trimmed = OnlineSpeechApi.trimSilence(pcm)
        assertTrue("Expected trimmed (${trimmed.size}) < original (${pcm.size})", trimmed.size < pcm.size)
        assertTrue("Expected trimmed (${trimmed.size}) >= speech (${speechEnd - speechStart})", trimmed.size >= speechEnd - speechStart)

        // Pure silence (e.g. test clip) stays untouched
        val silence = ByteArray(16000 * 2 * 2)
        assertEquals(silence.size, OnlineSpeechApi.trimSilence(silence).size)
    }
}
