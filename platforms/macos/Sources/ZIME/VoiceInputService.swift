import Foundation
import AVFoundation
import Speech
import ZIMECore

extension VoiceMemory {
    static let live = VoiceMemory(directory: AppPaths.userDataDir)
}

public enum VoiceSettingsAction: Equatable {
    case keyboardDictation
    case speechPrivacy
    case micPrivacy

    public var buttonTitle: String {
        switch self {
        case .keyboardDictation: return "打开键盘设置"
        case .speechPrivacy: return "打开语音识别权限"
        case .micPrivacy: return "打开麦克风权限"
        }
    }

    public var systemSettingsURL: URL? {
        switch self {
        case .keyboardDictation:
            return URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension?Dictation")
        case .speechPrivacy:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_SpeechRecognition")
        case .micPrivacy:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")
        }
    }
}

/// 豆包同款混合语音识别引擎：
/// 1. 录音期间并行运行本地实时草稿转写（边说边出字）+ 16kHz PCM 缓冲；
/// 2. 停止录音后优先调用在线语音大模型高精度转写；弱网/断网/报错时自动无缝回退本地实时转写结果，不丢字；
/// 3. 先实时展示转写原文，再集中调用 AI 大模型润色调整表述并上屏。
public final class VoiceInputService: ObservableObject {
    public static let shared = VoiceInputService()

    @Published public var isListening: Bool = false
    @Published public private(set) var isStarting = false
    @Published public var isProcessing: Bool = false
    @Published public var isUsingOnlineASR: Bool = false
    private(set) var generatedTranscript = false
    @Published public var rawTranscript: String = ""
    @Published public var transcript: String = ""
    @Published public var audioLevel: Float = 0.0
    @Published public var audioHistory: [Float] = Array(repeating: 0.0, count: 24)
    @Published public var recordingSeconds: Double = 0.0
    @Published public var committedFlash: Bool = false
    /// 方案 B：已先把原文秒上屏，当前展示轻量润色询问条，用户点选风格后原地替换已上屏文本。
    @Published public var polishPromptActive: Bool = false
    @Published public var lastCommittedText: String = ""
    @Published public var inPlacePolishApplied: Bool = false
    @Published public var statusText: String = "就绪"
    @Published public var errorMessage: String?
    @Published public var settingsAction: VoiceSettingsAction?
    @Published public var activePolishStyle: AIPolishStyle = .smooth
    private var autoCommitOnFinish = false
    private var waitForRelease = false
    public var onAutoCommit: ((String) -> Void)?
    /// 原地替换已上屏文本回调：(oldCommittedText, newPolishedText)。
    public var onReplaceCommittedText: ((String, String) -> Void)?

    private let audioEngine = AVAudioEngine()
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    // Online ASR 16kHz mono Int16 PCM capture buffer
    private let pcmLock = NSLock()
    private var pcmBuffer = Data()
    private var audioConverter: AVAudioConverter?
    private let targetFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: true)!
    private var recordingStartTime: Date?
    private var durationTimer: Timer?
    private var localLiveDraft: String = ""
    private var sessionGeneration: Int = 0
    private var activeNetworkTask: URLSessionDataTask?
    private var realtimeSession: DashScopeRealtimeSession?
    private var realtimeHasPartial = false

    private var lastUsage: [String: TimeInterval] = [:]
    private func recordSpeechUse(_ key: String, text: String) {
        let now = Date().timeIntervalSince1970
        guard !text.isEmpty, now - (lastUsage[key] ?? 0) >= 60 else { return }
        lastUsage[key] = now
        UserDefaults.standard.set(Int(now * 1000), forKey: key)
    }

    private init() {
        let saved = ZIMEPreferences.shared.aiPolishStyle
        self.activePolishStyle = AIPolishStyle(rawValue: saved) ?? .smooth
    }

    public var onlineASRReady: Bool {
        let prefs = ZIMEPreferences.shared
        return prefs.onlineAsrEnabled && !prefs.onlineAsrApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var aiPolishReady: Bool {
        let prefs = ZIMEPreferences.shared
        return prefs.aiPolishEnabled && !prefs.aiApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public func startListening(
        localeIdentifier: String? = nil,
        onDeviceOnly: Bool? = nil,
        autoCommitOnFinish: Bool = false,
        waitForRelease: Bool = false
    ) {
        cancelListening()
        self.autoCommitOnFinish = autoCommitOnFinish
        self.waitForRelease = waitForRelease
        isStarting = true
        let generation = sessionGeneration
        errorMessage = nil
        settingsAction = nil
        generatedTranscript = false
        rawTranscript = ""
        transcript = ""
        localLiveDraft = ""
        isProcessing = false
        committedFlash = false
        recordingSeconds = 0.0
        audioHistory = Array(repeating: 0.0, count: 24)

        let prefs = ZIMEPreferences.shared
        activePolishStyle = AIPolishStyle(rawValue: prefs.aiPolishStyle) ?? .smooth
        let localeId = localeIdentifier ?? prefs.voiceLocale
        let forceOnDevice = onDeviceOnly ?? prefs.voiceOnDeviceOnly

        if onlineASRReady {
            isUsingOnlineASR = true
            statusText = "正在检查麦克风权限..."
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] micGranted in
                DispatchQueue.main.async {
                    guard let self, self.sessionGeneration == generation else { return }
                    self.isStarting = false
                    guard micGranted else {
                        self.errorMessage = "未获得麦克风权限，请在「系统设置 → 隐私与安全性 → 麦克风」中允许 ZIME。"
                        self.settingsAction = .micPrivacy
                        self.statusText = "无麦克风权限"
                        return
                    }
                    // 在线优先模式：同时尝试挂载本地实时草稿（若已有语音识别权限），边说边出字且弱网秒兜底
                    self.beginHybridOnlineRecording(localeId: localeId, forceOnDevice: forceOnDevice)
                }
            }
            return
        }

        isUsingOnlineASR = false
        statusText = "正在检查权限..."
        SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
            DispatchQueue.main.async {
                guard let self, self.sessionGeneration == generation else { return }
                guard authStatus == .authorized else {
                    self.isStarting = false
                    self.errorMessage = "未获得语音识别权限，请在「系统设置 → 隐私与安全性 → 语音识别」中允许 ZIME，或在「多模态」设置中开启在线语音大模型。"
                    self.settingsAction = .speechPrivacy
                    self.statusText = "无语音权限"
                    return
                }
                AVCaptureDevice.requestAccess(for: .audio) { micGranted in
                    DispatchQueue.main.async {
                        guard self.sessionGeneration == generation else { return }
                        self.isStarting = false
                        guard micGranted else {
                            self.errorMessage = "未获得麦克风权限，请在「系统设置 → 隐私与安全性 → 麦克风」中允许 ZIME。"
                            self.settingsAction = .micPrivacy
                            self.statusText = "无麦克风权限"
                            return
                        }
                        self.beginSystemRecognitionSession(localeId: localeId, forceOnDevice: forceOnDevice)
                    }
                }
            }
        }
    }

    /// 停止录音：
    /// - 在线优先模式：优先发在线大模型；若弱网/断网/报错，自动无缝回退到刚才本地实时转写的草稿；
    /// - 拿到转写文本后先即时展示，再集中 AI 润色后上屏。
    public func stopListening() {
        if isStarting {
            cancelListening()
            statusText = "已停止"
            return
        }
        guard isListening else { return }
        let wasOnlineListening = isUsingOnlineASR
        let capturedLocalDraft = localLiveDraft.trimmingCharacters(in: .whitespacesAndNewlines)

        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isListening = false
        audioLevel = 0.0
        stopDurationTimer()

        if wasOnlineListening {
            pcmLock.lock()
            let captured = pcmBuffer
            pcmBuffer = Data()
            pcmLock.unlock()

            if let rtSession = realtimeSession {
                realtimeSession = nil
                let gen = sessionGeneration
                isProcessing = true
                statusText = "阿里实时定稿中..."
                rtSession.finish(timeout: 8.0) { [weak self] result in
                    guard let self, self.sessionGeneration == gen else { return }
                    switch result {
                    case .success(let text):
                        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            self.handleTranscribedText(trimmed, sourceTag: "阿里实时识别完成", alreadyPolished: false)
                        } else if !capturedLocalDraft.isEmpty {
                            self.handleTranscribedText(capturedLocalDraft, sourceTag: "已回退本地识别", alreadyPolished: false)
                        } else {
                            self.isProcessing = false
                            self.statusText = "未识别到有效语音"
                        }
                    case .failure(let err):
                        let rtFallback = rtSession.latestTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !rtFallback.isEmpty {
                            self.handleTranscribedText(rtFallback, sourceTag: "已保留实时转写", alreadyPolished: false)
                        } else if !capturedLocalDraft.isEmpty {
                            self.handleTranscribedText(capturedLocalDraft, sourceTag: "弱网已回退本地识别", alreadyPolished: false)
                        } else {
                            self.isProcessing = false
                            self.errorMessage = err.localizedDescription
                            self.statusText = "识别失败"
                        }
                    }
                }
                return
            }

            guard captured.count >= 3200 else {
                if !capturedLocalDraft.isEmpty {
                    handleTranscribedText(capturedLocalDraft, sourceTag: "本地识别完成")
                } else {
                    statusText = "录音过短"
                }
                return
            }
            submitOnlineASR(pcmData: captured, localFallback: capturedLocalDraft)
            return
        }

        if errorMessage == nil {
            let finalText = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            if !finalText.isEmpty {
                handleTranscribedText(finalText, sourceTag: "本地识别完成")
            } else {
                statusText = "已停止"
            }
        }
    }

    /// 直接中断（立即中止麦克风、在途在线识别与 AI 润色请求，丢弃结果，绝不上屏）。
    public func cancelListening() {
        sessionGeneration += 1
        isStarting = false
        activeNetworkTask?.cancel()
        activeNetworkTask = nil
        realtimeSession?.cancel()
        realtimeSession = nil
        realtimeHasPartial = false
        polishPromptActive = false
        lastCommittedText = ""
        inPlacePolishApplied = false
        autoCommitOnFinish = false
        waitForRelease = false
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        pcmLock.lock()
        pcmBuffer = Data()
        pcmLock.unlock()
        isListening = false
        isProcessing = false
        audioLevel = 0.0
        stopDurationTimer()
    }

    private func startDurationTimer() {
        stopDurationTimer()
        recordingStartTime = Date()
        recordingSeconds = 0.0
        durationTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self, let start = self.recordingStartTime else { return }
            self.recordingSeconds = Date().timeIntervalSince(start)
        }
    }

    private func stopDurationTimer() {
        durationTimer?.invalidate()
        durationTimer = nil
        recordingStartTime = nil
    }

    private func pushAudioSample(_ level: Float) {
        let clamped = min(1.0, max(0.0, level))
        self.audioLevel = clamped
        if self.audioHistory.count >= 24 {
            self.audioHistory.removeFirst()
        }
        self.audioHistory.append(clamped)
    }

    /// 切换表达风格并立即对当前识别文本重新 AI 润色。
    public func selectStyleAndRepolish(_ style: AIPolishStyle) {
        activePolishStyle = style
        ZIMEPreferences.shared.aiPolishStyle = style.rawValue
        let sourceText = rawTranscript.isEmpty ? transcript : rawTranscript
        guard !sourceText.isEmpty, !isListening else { return }
        if style == .raw {
            transcript = sourceText
            statusText = "已切换为原样文本"
            return
        }
        applyPolish(rawText: sourceText, style: style)
    }

    // MARK: - Hybrid Online-First Recording (with Parallel Local Live Draft)

    private func beginHybridOnlineRecording(localeId: String, forceOnDevice: Bool) {
        pcmLock.lock()
        pcmBuffer = Data()
        pcmLock.unlock()
        realtimeSession?.cancel()
        realtimeSession = nil
        realtimeHasPartial = false

        let prefs = ZIMEPreferences.shared
        let gen = sessionGeneration
        if DashScopeRealtimeASR.isRealtime(baseURL: prefs.onlineAsrBaseURL, model: prefs.onlineAsrModel),
           !prefs.onlineAsrApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let hotwords = VoiceMemory.live.ranked(limit: 50)
            let rt = DashScopeRealtimeSession(
                baseURL: prefs.onlineAsrBaseURL,
                apiKey: prefs.onlineAsrApiKey,
                model: prefs.onlineAsrModel,
                hotwords: hotwords
            ) { [weak self] partial in
                guard let self, self.sessionGeneration == gen, self.isListening else { return }
                self.realtimeHasPartial = true
                self.transcript = partial
            }
            rt.preconnect()
            self.realtimeSession = rt
        }

        // 若本地语音识别已授权且可用，则静默并行启动本地实时转写，实现「边说边出字 + 弱网秒兜底」
        var liveReq: SFSpeechAudioBufferRecognitionRequest?
        if SFSpeechRecognizer.authorizationStatus() == .authorized,
           let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeId)),
           recognizer.isAvailable {
            self.speechRecognizer = recognizer
            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            if #available(macOS 13.0, *) { req.addsPunctuation = true }
            if forceOnDevice && recognizer.supportsOnDeviceRecognition {
                req.requiresOnDeviceRecognition = true
            }
            self.recognitionRequest = req
            liveReq = req
            let usageKey = req.requiresOnDeviceRecognition ? "zime.usage.speech" : "zime.usage.system"
            self.recognitionTask = recognizer.recognitionTask(with: req) { [weak self] result, _ in
                DispatchQueue.main.async {
                    guard let self, self.isListening else { return }
                    if let result {
                        let draft = result.bestTranscription.formattedString
                        if !draft.isEmpty {
                            self.recordSpeechUse(usageKey, text: draft)
                        self.localLiveDraft = draft
                            if !self.realtimeHasPartial {
                                self.transcript = draft
                            }
                        }
                    }
                }
            }
        }

        let inputNode = audioEngine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        audioConverter = AVAudioConverter(from: inputFormat, to: targetFormat)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
            guard let self else { return }
            liveReq?.append(buffer)
            let rms = Self.computeRMS(buffer: buffer)
            DispatchQueue.main.async {
                self.pushAudioSample(rms * 10.0)
            }
            if let pcm = self.convertTo16kPCM(buffer: buffer) {
                self.pcmLock.lock()
                self.pcmBuffer.append(pcm)
                self.pcmLock.unlock()
                self.realtimeSession?.feed(pcm)
            }
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            realtimeSession?.cancel()
            realtimeSession = nil
            errorMessage = "无法启动麦克风：\(error.localizedDescription)"
            statusText = "麦克风启动失败"
            return
        }

        isListening = true
        startDurationTimer()
        if realtimeSession != nil {
            statusText = "阿里实时流式转写中..."
        } else {
            statusText = (liveReq != nil) ? "实时转写中 · 松开在线精校" : "正在聆听 · 松开在线识别"
        }
    }

    private func convertTo16kPCM(buffer: AVAudioPCMBuffer) -> Data? {
        guard let converter = audioConverter else { return nil }
        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let outFrames = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outFrames) else { return nil }

        var error: NSError?
        var provided = false
        let status = converter.convert(to: outBuffer, error: &error) { _, outStatus in
            if provided {
                outStatus.pointee = .noDataNow
                return nil
            }
            provided = true
            outStatus.pointee = .haveData
            return buffer
        }
        guard status != .error, error == nil, let ch = outBuffer.int16ChannelData else { return nil }
        let byteCount = Int(outBuffer.frameLength) * MemoryLayout<Int16>.size
        return Data(bytes: ch[0], count: byteCount)
    }

    private func submitOnlineASR(pcmData: Data, localFallback: String) {
        let prefs = ZIMEPreferences.shared
        let trimmedPcm = OnlineAIServices.trimSilence(pcm16Data: pcmData, sampleRate: 16000)
        let wav = OnlineAIServices.encodeWav(pcm16Data: trimmedPcm, sampleRate: 16000)
        let desiredPolish: AIPolishStyle? = (aiPolishReady && activePolishStyle != .raw) ? activePolishStyle : nil
        let combinedPolish = OnlineAIServices.willCombinePolish(
            baseURL: prefs.onlineAsrBaseURL,
            model: prefs.onlineAsrModel,
            polishStyle: desiredPolish
        )
        let gen = sessionGeneration
        isProcessing = true
        statusText = combinedPolish
            ? "在线识别并\(desiredPolish?.title ?? "润色")中..."
            : (localFallback.isEmpty ? "在线大模型识别中..." : "在线精校转写中...")

        activeNetworkTask?.cancel()
        activeNetworkTask = OnlineAIServices.transcribe(
            wavData: wav,
            baseURL: prefs.onlineAsrBaseURL,
            apiKey: prefs.onlineAsrApiKey,
            model: prefs.onlineAsrModel,
            polishStyle: combinedPolish ? desiredPolish : nil
        ) { [weak self] result in
            guard let self, self.sessionGeneration == gen else { return }
            self.activeNetworkTask = nil
            switch result {
            case .success(let text):
                self.handleTranscribedText(
                    text,
                    sourceTag: combinedPolish ? "已\(desiredPolish?.title ?? "润色")" : "在线识别完成",
                    alreadyPolished: combinedPolish
                )
            case .failure(let err):
                // 弱网 / 断网 / 接口报错时，自动无缝回退本地实时转写草稿，保证绝不丢字
                if !localFallback.isEmpty {
                    self.handleTranscribedText(localFallback, sourceTag: "弱网已回退本地识别", alreadyPolished: false)
                } else {
                    self.isProcessing = false
                    self.errorMessage = err.localizedDescription
                    self.statusText = "识别失败"
                }
            }
        }
    }

    /// 统一后处理：
    /// - 自动上屏模式（方案 B）：立刻秒上屏原文（0 等待），若已开启 AI 润色则弹出极简润色询问条，用户点一下再原地替换。
    /// - 手动审阅模式：保持原有面板展示并按需润色。
    private func handleTranscribedText(_ raw: String, sourceTag: String, alreadyPolished: Bool = false) {
        generatedTranscript = alreadyPolished
        let text = VoiceMemory.live.corrected(raw)
        self.rawTranscript = text
        self.transcript = text
        if self.autoCommitOnFinish {
            self.autoCommitOnFinish = false
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                self.isProcessing = false
                self.statusText = sourceTag
                return
            }
            self.isProcessing = false
            self.committedFlash = true
            self.lastCommittedText = trimmed
            self.inPlacePolishApplied = alreadyPolished
            let offerPolish = !alreadyPolished && self.aiPolishReady && self.activePolishStyle != .raw && trimmed.count >= 3
            self.polishPromptActive = offerPolish
            self.statusText = offerPolish ? "已上屏 · 点选风格原地润色" : "已上屏"
            self.onAutoCommit?(trimmed)
            return
        }
        if !alreadyPolished && self.aiPolishReady && self.activePolishStyle != .raw {
            self.applyPolish(rawText: text, style: self.activePolishStyle)
        } else {
            self.isProcessing = false
            self.statusText = sourceTag
            self.triggerAutoCommitIfNeeded(text)
        }
    }

    /// 方案 B：用户点击润色条上的风格按钮，异步极速润色并原地替换刚才上屏的文字。
    public func polishCommittedInPlace(_ style: AIPolishStyle) {
        let source = rawTranscript.isEmpty ? lastCommittedText : rawTranscript
        let oldCommitted = lastCommittedText
        guard !source.isEmpty, !oldCommitted.isEmpty, !isListening else { return }
        activePolishStyle = style
        ZIMEPreferences.shared.aiPolishStyle = style.rawValue
        if style == .raw {
            if oldCommitted != source {
                onReplaceCommittedText?(oldCommitted, source)
                lastCommittedText = source
                transcript = source
            }
            inPlacePolishApplied = false
            statusText = "已还原原文"
            return
        }
        let gen = sessionGeneration
        isProcessing = true
        errorMessage = nil
        statusText = "AI \(style.title)中..."
        activeNetworkTask?.cancel()
        activeNetworkTask = OnlineAIServices.polishText(source, style: style) { [weak self] result in
            guard let self, self.sessionGeneration == gen else { return }
            self.activeNetworkTask = nil
            self.isProcessing = false
            switch result {
            case .success(let polished):
                let trimmed = polished.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty, trimmed != self.lastCommittedText {
                    let prev = self.lastCommittedText
                    self.onReplaceCommittedText?(prev, trimmed)
                    self.lastCommittedText = trimmed
                    self.transcript = trimmed
                    self.inPlacePolishApplied = true
                }
                self.statusText = "已原地\(style.title)"
            case .failure:
                self.statusText = "润色失败，已保留原文"
            }
        }
    }

    public func dismissPolishPrompt() {
        polishPromptActive = false
        lastCommittedText = ""
        inPlacePolishApplied = false
        if !isListening && !isProcessing {
            committedFlash = false
        }
    }

    private func applyPolish(rawText: String, style: AIPolishStyle) {
        let gen = sessionGeneration
        isProcessing = true
        errorMessage = nil
        statusText = "AI 集中\(style.title)中..."
        activeNetworkTask?.cancel()
        activeNetworkTask = OnlineAIServices.polishText(rawText, style: style) { [weak self] result in
            guard let self, self.sessionGeneration == gen else { return }
            self.activeNetworkTask = nil
            self.isProcessing = false
            switch result {
            case .success(let polished):
                self.transcript = polished
                self.statusText = "已\(style.title)"
                self.triggerAutoCommitIfNeeded(polished)
            case .failure:
                // AI 润色超时或断网时直接保留原转写文本上屏
                self.transcript = rawText
                self.statusText = "弱网已保留原文"
                self.triggerAutoCommitIfNeeded(rawText)
            }
        }
    }

    private func triggerAutoCommitIfNeeded(_ text: String) {
        guard autoCommitOnFinish else { return }
        autoCommitOnFinish = false
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        committedFlash = true
        statusText = "已上屏"
        onAutoCommit?(trimmed)
    }

    // MARK: - Apple System SFSpeechRecognizer (Pure Local Mode)

    private func beginSystemRecognitionSession(localeId: String, forceOnDevice: Bool) {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeId)) else {
            errorMessage = "不支持的语音语言：\(localeId)"
            statusText = "语言不可用"
            return
        }
        guard recognizer.isAvailable else {
            errorMessage = "系统语音识别当前不可用。可前往「系统设置 → 键盘 → 听写」开启，或在「多模态」设置中直接开启在线语音大模型。"
            settingsAction = .keyboardDictation
            statusText = "需开启听写"
            return
        }

        self.speechRecognizer = recognizer

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if #available(macOS 13.0, *) {
            request.addsPunctuation = true
        }
        if forceOnDevice && recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
            statusText = "本地实时转写中..."
        } else {
            statusText = "实时转写中..."
        }
        self.recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
            let rms = Self.computeRMS(buffer: buffer)
            DispatchQueue.main.async {
                self?.pushAudioSample(rms * 10.0)
            }
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            errorMessage = "无法启动麦克风：\(error.localizedDescription)"
            statusText = "麦克风启动失败"
            return
        }

        isListening = true
        startDurationTimer()
        let generation = sessionGeneration
        let usageKey = request.requiresOnDeviceRecognition ? "zime.usage.speech" : "zime.usage.system"
        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self, self.sessionGeneration == generation, self.isListening else { return }
                if let result {
                    self.rawTranscript = result.bestTranscription.formattedString
                    self.recordSpeechUse(usageKey, text: self.rawTranscript)
                    self.transcript = self.rawTranscript
                    if result.isFinal {
                        if !self.waitForRelease { self.stopListening() }
                        return
                    }
                }
                if let error, self.isListening {
                    let nsErr = error as NSError
                    if nsErr.code != 216 && nsErr.code != 203 {
                        let desc = error.localizedDescription
                        let lower = desc.lowercased()
                        if lower.contains("siri") || lower.contains("dictation") || lower.contains("disabled") {
                            self.errorMessage = "系统尚未开启「听写」功能。请开启系统听写，或在「多模态」设置中直接开启在线语音大模型。"
                            self.settingsAction = .keyboardDictation
                            self.statusText = "需开启听写"
                        } else if lower.contains("permission") || lower.contains("not authorized") {
                            self.errorMessage = "语音识别权限未开启，请在「系统设置 → 隐私与安全性 → 语音识别」中允许 ZIME。"
                            self.settingsAction = .speechPrivacy
                            self.statusText = "无语音权限"
                        } else {
                            self.errorMessage = "语音识别中断：\(desc)"
                            self.statusText = "识别中断"
                        }
                    }
                    self.cancelListening()
                }
            }
        }
    }

    private static func computeRMS(buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData?[0] else { return 0 }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<frameLength {
            let s = channelData[i]
            sum += s * s
        }
        return sqrt(sum / Float(frameLength))
    }
}


extension VoiceMemory {
    func ranked(limit: Int) -> [String] {
        var seen = Set<String>()
        return Array((hot + RimeEngine.shared.topPersonalHotwords(limit:limit))
            .filter { seen.insert($0).inserted }.prefix(limit))
    }
}
