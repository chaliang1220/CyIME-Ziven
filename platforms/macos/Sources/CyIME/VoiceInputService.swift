import Foundation
import AVFoundation
import Speech
import CyIMECore

public final class VoiceInputService: ObservableObject {
    public static let shared = VoiceInputService()

    @Published public var isListening: Bool = false
    @Published public var transcript: String = ""
    @Published public var audioLevel: Float = 0.0
    @Published public var statusText: String = "就绪"
    @Published public var errorMessage: String?

    private let audioEngine = AVAudioEngine()
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    private init() {}

    public func startListening(localeIdentifier: String? = nil, onDeviceOnly: Bool? = nil) {
        stopListening()
        errorMessage = nil
        transcript = ""
        statusText = "正在检查权限..."

        let localeId = localeIdentifier ?? CyIMEPreferences.shared.voiceLocale
        let forceOnDevice = onDeviceOnly ?? CyIMEPreferences.shared.voiceOnDeviceOnly

        SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
            DispatchQueue.main.async {
                guard let self else { return }
                guard authStatus == .authorized else {
                    self.errorMessage = "未获得语音识别权限，请在「系统设置 → 隐私与安全性 → 语音识别」中允许 CyIME。"
                    self.statusText = "无语音权限"
                    return
                }
                AVCaptureDevice.requestAccess(for: .audio) { micGranted in
                    DispatchQueue.main.async {
                        guard micGranted else {
                            self.errorMessage = "未获得麦克风权限，请在「系统设置 → 隐私与安全性 → 麦克风」中允许 CyIME。"
                            self.statusText = "无麦克风权限"
                            return
                        }
                        self.beginRecognitionSession(localeId: localeId, forceOnDevice: forceOnDevice)
                    }
                }
            }
        }
    }

    public func stopListening() {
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
        if errorMessage == nil {
            statusText = transcript.isEmpty ? "已停止" : "识别完成"
        }
    }

    public func clearTranscript() {
        transcript = ""
    }

    private func beginRecognitionSession(localeId: String, forceOnDevice: Bool) {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeId)) else {
            errorMessage = "不支持的语音语言：\(localeId)"
            statusText = "语言不可用"
            return
        }
        guard recognizer.isAvailable else {
            errorMessage = "语音识别服务当前不可用"
            statusText = "服务不可用"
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
            statusText = "离线聆听中（本地模型）..."
        } else if forceOnDevice {
            statusText = "聆听中（该语言本地模型未下载，已回退系统识别）..."
        } else {
            statusText = "聆听中..."
        }
        self.recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
            let rms = Self.computeRMS(buffer: buffer)
            DispatchQueue.main.async {
                self?.audioLevel = min(1.0, rms * 8.0)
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
        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let result {
                    self.transcript = result.bestTranscription.formattedString
                    if result.isFinal {
                        self.stopListening()
                    }
                }
                if let error, self.isListening {
                    let nsErr = error as NSError
                    // Ignore benign cancellation error (code 216 / 203)
                    if nsErr.code != 216 && nsErr.code != 203 {
                        self.errorMessage = error.localizedDescription
                        self.statusText = "识别中断"
                    }
                    self.stopListening()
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
