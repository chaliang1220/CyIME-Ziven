import Foundation
import ZIMECore

/// 阿里云百炼 / DashScope 实时双向流式语音识别（macOS 原生 URLSessionWebSocketTask）。
/// 自动兼容两条官方协议：
/// 1. Qwen Realtime（`wss://dashscope.aliyuncs.com/api-ws/v1/realtime`，模型 `qwen3-asr-flash-realtime`）
/// 2. DashScope Inference 双工（`wss://dashscope.aliyuncs.com/api-ws/v1/inference`，模型 `paraformer-realtime-v2` / `fun-asr-realtime`）
public enum DashScopeRealtimeASR {
    public static let qwenRealtimeURL = "wss://dashscope.aliyuncs.com/api-ws/v1/realtime"
    public static let inferenceWSURL = "wss://dashscope.aliyuncs.com/api-ws/v1/inference"
    public static let defaultQwenRealtimeModel = "qwen3-asr-flash-realtime"
    public static let defaultParaformerModel = "paraformer-realtime-v2"

    public enum ProtocolKind {
        case qwenRealtime
        case inference
    }

    public static func isRealtime(baseURL: String, model: String = "") -> Bool {
        let u = baseURL.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let m = model.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if u.hasPrefix("wss://") || u.hasPrefix("ws://") {
            if u.contains("dashscope") || u.contains("aliyuncs.com") || u.contains("qianwenaiapi.com") {
                return true
            }
        }
        return (m.hasPrefix("qwen3-asr") && m.contains("realtime"))
            || m.hasPrefix("paraformer-realtime")
            || m.hasPrefix("fun-asr-realtime")
    }

    public static func protocolFor(baseURL: String, model: String) -> ProtocolKind {
        let u = baseURL.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let m = model.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if u.contains("/api-ws/v1/inference") || m.hasPrefix("paraformer") || m.hasPrefix("fun-asr") {
            return .inference
        }
        return .qwenRealtime
    }

    public static func endpoint(baseURL: String, model: String) -> String {
        let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let proto = protocolFor(baseURL: trimmed, model: model)
        let wsBase: String
        if trimmed.lowercased().hasPrefix("wss://") || trimmed.lowercased().hasPrefix("ws://") {
            wsBase = trimmed
        } else {
            wsBase = (proto == .inference) ? inferenceWSURL : qwenRealtimeURL
        }
        if proto == .inference { return wsBase }
        let effectiveModel = model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? defaultQwenRealtimeModel
            : model.trimmingCharacters(in: .whitespacesAndNewlines)
        if wsBase.lowercased().contains("model=") { return wsBase }
        let sep = wsBase.contains("?") ? "&" : "?"
        let encoded = effectiveModel.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? effectiveModel
        return "\(wsBase)\(sep)model=\(encoded)"
    }
}

public final class DashScopeRealtimeSession: NSObject, URLSessionWebSocketDelegate {
    private static let chunkBytes = 6400 // 200ms @ 16kHz 16-bit mono

    private let proto: DashScopeRealtimeASR.ProtocolKind
    private let endpointURL: String
    private let apiKey: String
    private let model: String
    private let hotwords: [String]
    private let onPartial: (String) -> Void

    private let lock = NSLock()
    private var urlSession: URLSession?
    private var wsTask: URLSessionWebSocketTask?
    private let taskId = UUID().uuidString.replacingOccurrences(of: "-", with: "")
    private var pendingPCM = Data()
    private var queuedChunks: [Data] = []
    private var readyToStream = false
    private var finishRequested = false
    private var ended = false

    private var committed = ""
    private var currentPartial = ""
    private var _latestTranscript = ""
    private var finishCompletion: ((Result<String, Error>) -> Void)?
    private var timeoutWorkItem: DispatchWorkItem?

    public var latestTranscript: String {
        lock.lock()
        defer { lock.unlock() }
        return _latestTranscript
    }

    public init(
        baseURL: String,
        apiKey: String,
        model: String,
        hotwords: [String] = [],
        onPartial: @escaping (String) -> Void
    ) {
        self.proto = DashScopeRealtimeASR.protocolFor(baseURL: baseURL, model: model)
        self.endpointURL = DashScopeRealtimeASR.endpoint(baseURL: baseURL, model: model)
        self.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        self.hotwords = hotwords
        self.onPartial = onPartial
        super.init()
    }

    /// 按下录音时即刻预建连接，把 TLS 握手隐藏在开口之前。
    public func preconnect() {
        lock.lock()
        defer { lock.unlock() }
        guard !ended, wsTask == nil else { return }
        openLocked()
    }

    public func feed(_ pcm: Data) {
        guard !pcm.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        guard !ended, !finishRequested else { return }
        if wsTask == nil { openLocked() }
        pendingPCM.append(pcm)
        drainFullChunksLocked()
    }

    public func finish(timeout: TimeInterval = 8.0, completion: @escaping (Result<String, Error>) -> Void) {
        lock.lock()
        if ended {
            let text = _latestTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
            lock.unlock()
            DispatchQueue.main.async {
                if !text.isEmpty {
                    completion(.success(text))
                } else {
                    completion(.failure(NSError(domain: "ZIME.ASR", code: -1, userInfo: [NSLocalizedDescriptionKey: "未识别到有效语音内容"])))
                }
            }
            return
        }
        finishRequested = true
        finishCompletion = completion
        if wsTask == nil {
            if pendingPCM.isEmpty {
                completeLocked(.failure(NSError(domain: "ZIME.ASR", code: -1, userInfo: [NSLocalizedDescriptionKey: "录音过短"])))
                lock.unlock()
                return
            }
            openLocked()
        }
        if readyToStream {
            flushRemainingAndFinishLocked()
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let fallback = self._latestTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
            if !self.ended {
                if !fallback.isEmpty {
                    self.completeLocked(.success(fallback))
                } else {
                    self.completeLocked(.failure(NSError(domain: "ZIME.ASR", code: -1001, userInfo: [NSLocalizedDescriptionKey: "阿里实时语音等待结果超时"])))
                }
            }
            self.lock.unlock()
        }
        timeoutWorkItem = work
        lock.unlock()
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + timeout, execute: work)
    }

    public func cancel() {
        lock.lock()
        ended = true
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil
        finishCompletion = nil
        let task = wsTask
        let sess = urlSession
        wsTask = nil
        urlSession = nil
        pendingPCM.removeAll()
        queuedChunks.removeAll()
        lock.unlock()
        task?.cancel(with: .goingAway, reason: nil)
        sess?.invalidateAndCancel()
    }

    // MARK: - Internal WebSocket Lifecycle

    private func openLocked() {
        guard let url = URL(string: endpointURL) else {
            completeLocked(.failure(NSError(domain: "ZIME.ASR", code: 400, userInfo: [NSLocalizedDescriptionKey: "阿里实时语音地址无效"])))
            return
        }
        var req = URLRequest(url: url, timeoutInterval: 10)
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        if proto == .qwenRealtime {
            req.setValue("realtime=v1", forHTTPHeaderField: "OpenAI-Beta")
        } else {
            req.setValue("enable", forHTTPHeaderField: "X-DashScope-DataInspection")
        }
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        let task = session.webSocketTask(with: req)
        self.urlSession = session
        self.wsTask = task
        task.resume()
        receiveNext(task)
    }

    public func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        lock.lock()
        defer { lock.unlock() }
        guard !ended else { return }
        if proto == .qwenRealtime {
            sendJSONLocked(qwenSessionUpdatePayload(), task: webSocketTask)
            readyToStream = true
            flushQueuedLocked(task: webSocketTask)
            if finishRequested { flushRemainingAndFinishLocked() }
        } else {
            sendJSONLocked(inferenceRunTaskPayload(), task: webSocketTask)
        }
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        lock.lock()
        defer { lock.unlock() }
        guard !ended else { return }
        let fallback = _latestTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        if finishRequested && !fallback.isEmpty {
            completeLocked(.success(fallback))
        } else {
            completeLocked(.failure(NSError(domain: "ZIME.ASR", code: -1, userInfo: [NSLocalizedDescriptionKey: "连不上阿里实时语音服务：\(error.localizedDescription)"])))
        }
    }

    private func receiveNext(_ task: URLSessionWebSocketTask) {
        task.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let message):
                if case .string(let text) = message {
                    self.handleServerText(text)
                }
                self.lock.lock()
                let keepGoing = !self.ended && self.wsTask === task
                self.lock.unlock()
                if keepGoing { self.receiveNext(task) }
            case .failure(let err):
                self.lock.lock()
                if !self.ended {
                    let fallback = self._latestTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
                    if self.finishRequested && !fallback.isEmpty {
                        self.completeLocked(.success(fallback))
                    } else {
                        self.completeLocked(.failure(err))
                    }
                }
                self.lock.unlock()
            }
        }
    }

    private func drainFullChunksLocked() {
        while pendingPCM.count >= Self.chunkBytes {
            let chunk = pendingPCM.prefix(Self.chunkBytes)
            pendingPCM.removeFirst(Self.chunkBytes)
            sendOrQueueLocked(Data(chunk))
        }
    }

    private func sendOrQueueLocked(_ chunk: Data) {
        if readyToStream, let task = wsTask {
            sendAudioFrameLocked(chunk, task: task)
        } else {
            queuedChunks.append(chunk)
        }
    }

    private func flushQueuedLocked(task: URLSessionWebSocketTask) {
        for chunk in queuedChunks {
            sendAudioFrameLocked(chunk, task: task)
        }
        queuedChunks.removeAll()
    }

    private func flushRemainingAndFinishLocked() {
        guard let task = wsTask else { return }
        flushQueuedLocked(task: task)
        if !pendingPCM.isEmpty {
            let tail = pendingPCM
            pendingPCM.removeAll()
            sendAudioFrameLocked(tail, task: task)
        }
        if proto == .qwenRealtime {
            sendJSONLocked(["type": "input_audio_buffer.commit"], task: task)
            sendJSONLocked(["type": "session.finish"], task: task)
        } else {
            sendJSONLocked([
                "header": ["action": "finish-task", "task_id": taskId, "streaming": "duplex"],
                "payload": ["input": [:] as [String: Any]]
            ], task: task)
        }
    }

    private func sendAudioFrameLocked(_ pcm: Data, task: URLSessionWebSocketTask) {
        if proto == .qwenRealtime {
            sendJSONLocked([
                "type": "input_audio_buffer.append",
                "audio": pcm.base64EncodedString()
            ], task: task)
        } else {
            task.send(.data(pcm)) { _ in }
        }
    }

    private func sendJSONLocked(_ obj: [String: Any], task: URLSessionWebSocketTask) {
        guard let data = try? JSONSerialization.data(withJSONObject: obj, options: [.withoutEscapingSlashes]),
              let str = String(data: data, encoding: .utf8) else { return }
        task.send(.string(str)) { _ in }
    }

    private func qwenSessionUpdatePayload() -> [String: Any] {
        var transcription: [String: Any] = ["language": "zh"]
        if !hotwords.isEmpty {
            transcription["corpus"] = ["text": hotwords.prefix(50).joined(separator: " ")]
        }
        return [
            "event_id": "evt_\(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(12))",
            "type": "session.update",
            "session": [
                "modalities": ["text"],
                "input_audio_format": "pcm",
                "sample_rate": 16000,
                "input_audio_transcription": transcription,
                "turn_detection": NSNull()
            ] as [String: Any]
        ]
    }

    private func inferenceRunTaskPayload() -> [String: Any] {
        let effectiveModel = model.isEmpty ? DashScopeRealtimeASR.defaultParaformerModel : model
        return [
            "header": [
                "action": "run-task",
                "task_id": taskId,
                "streaming": "duplex"
            ],
            "payload": [
                "task_group": "audio",
                "task": "asr",
                "function": "recognition",
                "model": effectiveModel,
                "parameters": [
                    "format": "pcm",
                    "sample_rate": 16000,
                    "punctuation_prediction_enabled": true,
                    "inverse_text_normalization_enabled": true,
                    "language_hints": ["zh", "en"]
                ] as [String: Any],
                "input": [:] as [String: Any]
            ] as [String: Any]
        ]
    }

    private func handleServerText(_ raw: String) {
        guard let data = raw.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        var emitPreview: String?
        lock.lock()
        if !ended {
            if proto == .qwenRealtime {
                let type = json["type"] as? String ?? ""
                switch type {
                case "conversation.item.input_audio_transcription.text":
                    let stable = json["text"] as? String ?? ""
                    let stash = json["stash"] as? String ?? ""
                    currentPartial = stable + stash
                    let combined = (committed + currentPartial).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !combined.isEmpty && combined != _latestTranscript {
                        _latestTranscript = combined
                        emitPreview = combined
                    }
                case "conversation.item.input_audio_transcription.delta":
                    let delta = json["delta"] as? String ?? ""
                    if !delta.isEmpty {
                        currentPartial += delta
                        let combined = (committed + currentPartial).trimmingCharacters(in: .whitespacesAndNewlines)
                        if combined != _latestTranscript {
                            _latestTranscript = combined
                            emitPreview = combined
                        }
                    }
                case "conversation.item.input_audio_transcription.completed":
                    let transcript = (json["transcript"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    if !transcript.isEmpty { committed += transcript }
                    currentPartial = ""
                    let combined = committed.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !combined.isEmpty {
                        _latestTranscript = combined
                        emitPreview = combined
                    }
                    if finishRequested {
                        completeLocked(.success(_latestTranscript))
                    }
                case "session.finished":
                    let combined = (committed + currentPartial).trimmingCharacters(in: .whitespacesAndNewlines)
                    completeLocked(.success(combined.isEmpty ? _latestTranscript : combined))
                case "error":
                    let errObj = json["error"] as? [String: Any]
                    let msg = (errObj?["message"] as? String) ?? (json["message"] as? String) ?? "阿里实时语音接口报错"
                    completeLocked(.failure(NSError(domain: "ZIME.ASR", code: 400, userInfo: [NSLocalizedDescriptionKey: msg])))
                default:
                    break
                }
            } else {
                let header = json["header"] as? [String: Any] ?? [:]
                let event = header["event"] as? String ?? ""
                switch event {
                case "task-started":
                    readyToStream = true
                    if let task = wsTask {
                        flushQueuedLocked(task: task)
                        if finishRequested { flushRemainingAndFinishLocked() }
                    }
                case "result-generated":
                    let payload = json["payload"] as? [String: Any]
                    let output = payload?["output"] as? [String: Any]
                    let sentence = output?["sentence"] as? [String: Any]
                    let piece = sentence?["text"] as? String ?? ""
                    let isEnd = sentence?["sentence_end"] as? Bool ?? false
                    if isEnd {
                        if !piece.isEmpty { committed += piece }
                        currentPartial = ""
                    } else {
                        currentPartial = piece
                    }
                    let combined = (committed + currentPartial).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !combined.isEmpty && combined != _latestTranscript {
                        _latestTranscript = combined
                        emitPreview = combined
                    }
                case "task-finished":
                    let combined = (committed + currentPartial).trimmingCharacters(in: .whitespacesAndNewlines)
                    completeLocked(.success(combined.isEmpty ? _latestTranscript : combined))
                case "task-failed":
                    let msg = (header["error_message"] as? String) ?? (header["error_code"] as? String) ?? "阿里实时语音识别失败"
                    completeLocked(.failure(NSError(domain: "ZIME.ASR", code: 400, userInfo: [NSLocalizedDescriptionKey: msg])))
                default:
                    break
                }
            }
        }
        lock.unlock()
        if let preview = emitPreview {
            DispatchQueue.main.async { self.onPartial(preview) }
        }
    }

    private func completeLocked(_ result: Result<String, Error>) {
        guard !ended else { return }
        ended = true
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil
        let cb = finishCompletion
        finishCompletion = nil
        let task = wsTask
        let sess = urlSession
        wsTask = nil
        urlSession = nil
        task?.cancel(with: .normalClosure, reason: nil)
        sess?.finishTasksAndInvalidate()
        if let cb {
            DispatchQueue.main.async { cb(result) }
        }
    }
}
