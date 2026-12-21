package com.kingzcheung.xime.service

import android.app.Service
import android.content.Intent
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import com.kingzcheung.xime.speech.AsrMemoryPressure
import com.kingzcheung.xime.speech.AsrModelManager
import com.kingzcheung.xime.speech.LocalSpeechSession
import com.kingzcheung.xime.speech.ResidentSpeechSessionOwner
import com.kingzcheung.xime.speech.SherpaSpeechEngine
import com.kingzcheung.xime.speech.SpeechModelSelection
import com.kingzcheung.xime.speech.SpeechTuningRecorder
import com.kingzcheung.xime.util.FileLogger
import com.kingzcheung.xime.settings.InputLanguage
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicLong

/** Model weights and both decode workers live in :asr, never on the keyboard UI thread. */
class AsrInferenceService : Service() {
    private val lock = Any()
    private val idleHandler = Handler(Looper.getMainLooper())
    private val sessions = ResidentSpeechSessionOwner().also { owner ->
        owner.onResidencyChanged = { broadcastResidency() }
    }
    /** 输入法登记的「模型装入/卸掉」通知（键盘语音图标变色，用户 12-07）。 */
    private val residencyCallbacks = android.os.RemoteCallbackList<IAsrResidencyCallback>()

    private fun broadcastResidency() {
        // RemoteCallbackList 的一轮广播不能嵌套：加载和释放可能在两个线程上同时结束。
        synchronized(residencyCallbacks) {
            val count = residencyCallbacks.beginBroadcast()
            try {
                for (i in 0 until count) try { residencyCallbacks.getBroadcastItem(i).onResidencyChanged() } catch (_: Exception) { }
            } finally { residencyCallbacks.finishBroadcast() }
        }
    }
    private var keepAlive = false
    // 语音内存阶梯（毫秒，0 = 永不）：先卸 SenseVoice 第二遍，再卸全部。默认等于原来的 60 秒全部释放。
    private var refinerIdleMs = 60_000L
    private var engineIdleMs = 60_000L
    @Volatile private var saveTuningAudio = false
    @Volatile private var wholeSentenceFinal = false
    @Volatile private var wholeSentenceFinalizer = SpeechModelSelection.DEFAULT_WHOLE_FINALIZER
    /** 最近一次语音输入用的模型；结束后据此在后台准备 Zipformer 的快速加载副本。 */
    @Volatile private var lastDictation: AsrModelManager.Selection? = null
    // Opt-in only; keyed by the client's session binder, like pushed PCM.
    private val recorders = ConcurrentHashMap<IBinder, SpeechTuningRecorder>()
    private val generation = AtomicLong()
    private val idleRelease = Runnable {
        synchronized(lock) {
            if (!keepAlive) sessions.release(onlyIfIdle = true)
        }
    }
    private val refinerRelease = Runnable {
        synchronized(lock) {
            sessions.releaseRefinementIfIdle {
                FileLogger.i("AsrInferenceService", "idle ladder: second pass released, streaming model kept")
            }
        }
    }

    private fun cancelIdleRelease() {
        idleHandler.removeCallbacks(idleRelease)
        idleHandler.removeCallbacks(refinerRelease)
    }

    private fun scheduleRelease() {
        synchronized(lock) {
            cancelIdleRelease()
            if (!sessions.isIdle) return
            com.kingzcheung.xime.speech.TranscribeArbiter.setKeyboardBusy(false)
            val engineMs = if (keepAlive) 0L else engineIdleMs
            // 第一级只有早于全部释放时才有意义。
            if (refinerIdleMs > 0 && (engineMs == 0L || refinerIdleMs < engineMs))
                idleHandler.postDelayed(refinerRelease, refinerIdleMs)
            if (engineMs > 0) idleHandler.postDelayed(idleRelease, engineMs)
        }
    }

    private val binder = object : IInferenceAsrService.Stub() {
        override fun startAsr(modelId: String, callback: IInferenceAsrCallback): Boolean =
            startSession(modelId, null, callback)
        override fun startAsrForLanguage(modelId: String, languageId: String, callback: IInferenceAsrCallback): Boolean {
            val language = InputLanguage.fromId(languageId)
            if (language == null || language == InputLanguage.UNSPECIFIED) {
                callback.onError("当前方案未标注可用的语音语言")
                return false
            }
            return startSession(modelId, language, callback)
        }
        private fun startSession(modelId: String, language: InputLanguage?, callback: IInferenceAsrCallback): Boolean {
            com.kingzcheung.xime.speech.TranscribeArbiter.setKeyboardBusy(true)
            return startDictation(modelId, language, callback)
        }
        private fun startDictation(modelId: String, language: InputLanguage?, callback: IInferenceAsrCallback): Boolean {
            cancelIdleRelease()
            val token = generation.incrementAndGet()
            val startedAt = SystemClock.elapsedRealtime()
            var constructed = false
            var modelLoadMs = 0L
            recorders.remove(callback.asBinder())?.close("replaced", "")
            return try {
                val manager = AsrModelManager(this@AsrInferenceService)
                val (selection, wholeSentence) = dictationSelection(manager, modelId, language, wholeSentenceFinal, wholeSentenceFinalizer)
                val recorder = if (saveTuningAudio) SpeechTuningRecorder(
                    java.io.File(getExternalFilesDir(null) ?: filesDir, "speech_tuning"), mapOf(
                        "mode" to selection.mode, "language" to (language?.id ?: ""),
                        "device" to com.kingzcheung.xime.platform.AndroidPlatform.deviceLabel,
                        "app_version" to com.kingzcheung.xime.BuildConfig.VERSION_NAME,
                        "whole_sentence" to wholeSentence,
                        "finalizer" to (selection.finalizerDir?.name ?: ""),
                    )).also { recorders[callback.asBinder()] = it } else null
                val selectedAt = SystemClock.elapsedRealtime()
                val firstText = java.util.concurrent.atomic.AtomicBoolean(false)
                val ready = sessions.start(selection.key,
                    createEngine = {
                        constructed = true
                        val loadingAt = SystemClock.elapsedRealtime()
                        try { SherpaSpeechEngine(this@AsrInferenceService, selection) }
                        finally { modelLoadMs = SystemClock.elapsedRealtime() - loadingAt }
                    },
                    createSession = { engine -> LocalSpeechSession(engine,
                        onText = { text ->
                            // Release builds too: `adb logcat -s CyIME-AsrTiming` measures the delay to the first words.
                            if (text.isNotEmpty() && firstText.compareAndSet(false, true)) android.util.Log.i("CyIME-AsrTiming",
                                "first text ${SystemClock.elapsedRealtime() - startedAt} ms after start mode=${selection.mode}")
                            recorder?.text(text)
                            if (generation.get() == token) try { callback.onPartialResult(text) } catch (_: Exception) { }
                        },
                        onError = { message ->
                            recorder?.error(message)
                            if (generation.get() == token) try { callback.onError(message) } catch (_: Exception) { }
                        },
                        onRegion = { id, samples, boundary -> recorder?.region(id, samples, boundary) },
                        wholeSentence = wholeSentence,
                        // 极速版：说话中的字一个一个出（不改文字，只改节奏）。
                        pace = true,
                        // 极速版：接着说话时不回头改上一段，结束时一起改。
                        holdLateCorrections = true) },
                    owner = callback.asBinder(), isActive = { generation.get() == token })
                val readyAt = SystemClock.elapsedRealtime()
                val modelState = if (constructed) "loaded" else if (ready) "resident" else "superseded"
                android.util.Log.i("CyIME-AsrTiming", "start ready=$ready model=$modelState modelMs=$modelLoadMs " +
                    "totalMs=${readyAt - startedAt} mode=${selection.mode}")
                FileLogger.i("AsrInferenceService", "start ready=$ready model=$modelState " +
                    "selectionMs=${selectedAt - startedAt} modelMs=$modelLoadMs " +
                    "sessionWaitMs=${readyAt - selectedAt - modelLoadMs} totalMs=${readyAt - startedAt} " +
                    "whole=$wholeSentence xasr=${selection.finalizerDir != null} lang=${selection.recognitionLanguage}")
                if (!ready) { scheduleRelease(); recorders.remove(callback.asBinder())?.close("not_started", "") }
                else lastDictation = selection
                ready
            } catch (e: Exception) {
                FileLogger.e("AsrInferenceService", "startAsr failed", e)
                recorders.remove(callback.asBinder())?.close("start_failed", "")
                if (generation.get() == token) callback.onError(startFailureMessage(e))
                scheduleRelease()
                false
            } catch (e: LinkageError) {
                FileLogger.e("AsrInferenceService", "startAsr runtime missing", e)
                if (generation.get() == token) callback.onError(com.kingzcheung.xime.speech.SpeechStartProblems.runtimeMissing(e.message))
                scheduleRelease()
                false
            }
        }
        override fun pushAsrAudio(session: IBinder, audioData: ByteArray) {
            sessions.acceptPcm(audioData, session)
            recorders[session]?.audio(audioData)
        }
        override fun stopAsr(session: IBinder): String {
            val token = generation.get()
            FileLogger.d("AsrInferenceService", "stop generation=$token idle=${sessions.isIdle}")
            val text = sessions.finish(session) {
                generation.compareAndSet(token, token + 1)
                scheduleRelease()
                lastDictation?.let { com.kingzcheung.xime.speech.OptimizedEncoder.prepareLater(this@AsrInferenceService, it) }
            } ?: ""
            recorders.remove(session)?.close("stop", text)
            return text
        }
        override fun cancelAsr(session: IBinder) {
            FileLogger.d("AsrInferenceService", "cancel generation=${generation.get()} idle=${sessions.isIdle}")
            val token = generation.get()
            if (sessions.cancel(session)) generation.compareAndSet(token, token + 1)
            recorders.remove(session)?.close("cancel", "")
            scheduleRelease()
        }
        override fun releaseAsr(session: IBinder) {
            FileLogger.d("AsrInferenceService", "release generation=${generation.get()} idle=${sessions.isIdle}")
            val token = generation.get()
            if (sessions.release(owner = session)) {
                generation.compareAndSet(token, token + 1)
                cancelIdleRelease()
            }
            if (sessions.isIdle) com.kingzcheung.xime.speech.TranscribeArbiter.setKeyboardBusy(false)
        }
        override fun setSaveTuningAudio(enabled: Boolean) {
            saveTuningAudio = enabled
        }
        override fun setWholeSentenceFinal(enabled: Boolean) {
            wholeSentenceFinal = enabled
        }
        override fun setWholeSentenceFinalizer(modelId: String?) {
            wholeSentenceFinalizer = SpeechModelSelection.wholeFinalizer(modelId)
        }
        override fun onKeyboardHidden() {
            val memory = android.app.ActivityManager.MemoryInfo()
            try { getSystemService(android.app.ActivityManager::class.java)?.getMemoryInfo(memory) ?: return }
            catch (_: Exception) { return }
            if (!AsrMemoryPressure.isTight(memory.availMem, memory.threshold, memory.totalMem, memory.lowMemory)) return
            synchronized(lock) {
                if (!sessions.isIdle) return
                FileLogger.w("AsrInferenceService", "keyboard hidden, memory tight (avail=${memory.availMem shr 20} MB " +
                    "threshold=${memory.threshold shr 20} MB total=${memory.totalMem shr 20} MB): releasing voice models")
                releaseIdleModels()
            }
        }
        override fun releaseIdleModelsNow(): Boolean = synchronized(lock) {
            if (!sessions.isIdle) return false
            FileLogger.i("AsrInferenceService", "release requested from settings: releasing voice models")
            releaseIdleModels()
            true
        }
        override fun memoryKb(): Long = com.kingzcheung.xime.settings.MemoryStats.selfPssKb() ?: 0L
        override fun setKeepModelAlive(keep: Boolean) = synchronized(lock) {
            keepAlive = keep
            cancelIdleRelease()
            if (sessions.isIdle) scheduleRelease()
        }
        override fun isDictationResident(modelId: String, languageId: String, wholeSentence: Boolean, finalizerId: String?): Boolean {
            val resident = sessions.residentKey ?: return false
            val language = InputLanguage.fromId(languageId)?.takeUnless { it == InputLanguage.UNSPECIFIED } ?: return false
            return try {
                val manager = AsrModelManager(this@AsrInferenceService)
                dictationSelection(manager, modelId, language, wholeSentence, SpeechModelSelection.wholeFinalizer(finalizerId)).first.key == resident
            } catch (_: Exception) { false }
        }
        override fun setResidencyCallback(callback: IAsrResidencyCallback?) {
            callback?.let(residencyCallbacks::register)
        }
        override fun setIdleLadder(refinerIdleSeconds: Int, engineIdleSeconds: Int) = synchronized(lock) {
            refinerIdleMs = refinerIdleSeconds.coerceAtLeast(0) * 1000L
            engineIdleMs = engineIdleSeconds.coerceAtLeast(0) * 1000L
            keepAlive = engineIdleMs == 0L
            cancelIdleRelease()
            if (sessions.isIdle) scheduleRelease()
        }
    }
    /**
     * 系统缺内存时按阶梯提前释放：先卸 SenseVoice 第二遍，内存很紧或进程进了后台列表再全部卸掉。
     * 正在说话时一律不动。
     */
    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        synchronized(lock) {
            if (!sessions.isIdle) return
            val all = level == android.content.ComponentCallbacks2.TRIM_MEMORY_RUNNING_CRITICAL ||
                level >= android.content.ComponentCallbacks2.TRIM_MEMORY_BACKGROUND
            val refiner = !all && level >= android.content.ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW
            // 写明卸了什么：以前只记级别，看日志分不清模型是不是被这一下卸掉的。
            FileLogger.w("AsrInferenceService", "trim level=$level release=${if (all) "all" else if (refiner) "second pass" else "none"}")
            if (refiner) sessions.releaseRefinementIfIdle()
            if (all) releaseIdleModels()
        }
    }

    /** 调用方持有 [lock]，且已确认没在说话。 */
    private fun releaseIdleModels() {
        cancelIdleRelease()
        sessions.release(onlyIfIdle = true)
    }

    override fun onBind(intent: Intent): IBinder = binder
    override fun onDestroy() {
        generation.incrementAndGet()
        cancelIdleRelease()
        sessions.release()
        residencyCallbacks.kill()
        super.onDestroy()
    }
}

/** 已经换成用户能看懂的话的启动失败（见 [com.kingzcheung.xime.speech.SpeechStartProblems]）。 */
private class SpeechStartProblem(message: String) : IllegalStateException(message)

/** 这次要用的模型：不支持这门语言、没下载完时直接说清，并指向语音设置。 */
internal fun startSelection(manager: AsrModelManager, modelId: String, language: InputLanguage?): AsrModelManager.Selection {
    val chosen = try { manager.selection(modelId, language) } catch (e: IllegalArgumentException) {
        throw SpeechStartProblem(language?.let { com.kingzcheung.xime.speech.SpeechStartProblems.languageUnsupported(it.displayName) }
            ?: com.kingzcheung.xime.speech.SpeechStartProblems.loadFailed(e.message))
    }
    if (!chosen.ready) throw SpeechStartProblem(com.kingzcheung.xime.speech.SpeechStartProblems.modelMissing(language?.displayName))
    return chosen
}

/**
 * 按麦克风时真正装进内存的模型：[startSelection] 再按整句定稿换定稿模型。录音开始和「图标变色」的查询共用这一条，
 * 两边算出的 key 才对得上。第二项是这次是否整句定稿。
 */
internal fun dictationSelection(
    manager: AsrModelManager, modelId: String, language: InputLanguage?, wholeSentenceOn: Boolean, finalizer: String,
): Pair<AsrModelManager.Selection, Boolean> {
    val chosen = startSelection(manager, modelId, language)
    // 整句定稿只用于中文（规则见 SpeechModelSelection.wholeSentenceApplies，设置页同一条）：
    // 语音页选了 X-ASR 且已下载时用它定稿（代替 SenseVoice），否则用 SenseVoice。
    val wholeSentence = wholeSentenceOn &&
        SpeechModelSelection.wholeSentenceApplies(chosen.mode, chosen.recognitionLanguage == "zh")
    return (if (wholeSentence) manager.wholeSentenceFinalizer(chosen, finalizer) else chosen) to wholeSentence
}

internal fun startFailureMessage(error: Exception): String =
    if (error is SpeechStartProblem) error.message.orEmpty() else com.kingzcheung.xime.speech.SpeechStartProblems.loadFailed(error.message)
