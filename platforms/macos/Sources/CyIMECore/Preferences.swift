import Foundation

public enum CandidateOrientation: String, CaseIterable, Identifiable {
    case horizontal
    case vertical

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .horizontal: return "横排"
        case .vertical: return "竖排"
        }
    }
}

public enum CandidateTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark
    case glass

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        case .glass: return "毛玻璃"
        }
    }
}

public enum CandidateCommentMode: String, CaseIterable, Identifiable {
    case auto
    case show
    case hide

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .auto: return "自动"
        case .show: return "始终显示"
        case .hide: return "隐藏"
        }
    }
}

public enum PreeditPositionMode: String, CaseIterable, Identifiable {
    case inline
    case candidate

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .inline: return "跟随光标内联"
        case .candidate: return "仅在候选窗显示"
        }
    }
}

public final class CyIMEPreferences: ObservableObject {
    public static let shared = CyIMEPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let orientation = "cyime.candidate.orientation"
        static let theme = "cyime.candidate.theme"
        static let fontSize = "cyime.candidate.fontSize"
        static let shiftToggleAscii = "cyime.behavior.shiftToggleAscii"
        static let showPreeditInCandidate = "cyime.candidate.showPreedit"
        static let activeSchemaId = "cyime.rime.activeSchemaId"
        static let candidateComments = "cyime.candidate.comments"
        static let preeditPosition = "cyime.candidate.preeditPosition"
        static let traditionalOutput = "cyime.typing.traditionalOutput"
        static let chinesePunctuation = "cyime.typing.chinesePunctuation"
        static let neighborCorrection = "cyime.typing.neighborCorrection"
        static let clipboardSyncEnabled = "cyime.sync.enabled"
        static let clipboardSyncPort = "cyime.sync.port"
        static let clipboardPairingCode = "cyime.sync.pairingCode"
        static let clipboardAllowSend = "cyime.sync.allowSend"
        static let clipboardAllowReceive = "cyime.sync.allowReceive"
        static let voiceLocale = "cyime.multimodal.voiceLocale"
        static let voiceOnDeviceOnly = "cyime.multimodal.voiceOnDeviceOnly"
        static let ocrCopyToClipboard = "cyime.multimodal.ocrCopyToClipboard"
        static let ocrAutoInsert = "cyime.multimodal.ocrAutoInsert"
    }

    @Published public var orientation: CandidateOrientation {
        didSet { defaults.set(orientation.rawValue, forKey: Keys.orientation) }
    }

    @Published public var theme: CandidateTheme {
        didSet { defaults.set(theme.rawValue, forKey: Keys.theme) }
    }

    @Published public var fontSize: Double {
        didSet { defaults.set(fontSize, forKey: Keys.fontSize) }
    }

    @Published public var shiftToggleAscii: Bool {
        didSet { defaults.set(shiftToggleAscii, forKey: Keys.shiftToggleAscii) }
    }

    @Published public var showPreeditInCandidate: Bool {
        didSet { defaults.set(showPreeditInCandidate, forKey: Keys.showPreeditInCandidate) }
    }

    @Published public var activeSchemaId: String {
        didSet { defaults.set(activeSchemaId, forKey: Keys.activeSchemaId) }
    }

    @Published public var candidateComments: CandidateCommentMode {
        didSet { defaults.set(candidateComments.rawValue, forKey: Keys.candidateComments) }
    }

    @Published public var preeditPosition: PreeditPositionMode {
        didSet { defaults.set(preeditPosition.rawValue, forKey: Keys.preeditPosition) }
    }

    @Published public var traditionalOutput: Bool {
        didSet { defaults.set(traditionalOutput, forKey: Keys.traditionalOutput) }
    }

    @Published public var chinesePunctuation: Bool {
        didSet { defaults.set(chinesePunctuation, forKey: Keys.chinesePunctuation) }
    }

    @Published public var neighborCorrection: Bool {
        didSet { defaults.set(neighborCorrection, forKey: Keys.neighborCorrection) }
    }

    @Published public var clipboardSyncEnabled: Bool {
        didSet { defaults.set(clipboardSyncEnabled, forKey: Keys.clipboardSyncEnabled) }
    }

    @Published public var clipboardSyncPort: Int {
        didSet { defaults.set(clipboardSyncPort, forKey: Keys.clipboardSyncPort) }
    }

    @Published public var clipboardPairingCode: String {
        didSet { defaults.set(clipboardPairingCode, forKey: Keys.clipboardPairingCode) }
    }

    @Published public var clipboardAllowSend: Bool {
        didSet { defaults.set(clipboardAllowSend, forKey: Keys.clipboardAllowSend) }
    }

    @Published public var clipboardAllowReceive: Bool {
        didSet { defaults.set(clipboardAllowReceive, forKey: Keys.clipboardAllowReceive) }
    }

    @Published public var voiceLocale: String {
        didSet { defaults.set(voiceLocale, forKey: Keys.voiceLocale) }
    }

    @Published public var voiceOnDeviceOnly: Bool {
        didSet { defaults.set(voiceOnDeviceOnly, forKey: Keys.voiceOnDeviceOnly) }
    }

    @Published public var ocrCopyToClipboard: Bool {
        didSet { defaults.set(ocrCopyToClipboard, forKey: Keys.ocrCopyToClipboard) }
    }

    @Published public var ocrAutoInsert: Bool {
        didSet { defaults.set(ocrAutoInsert, forKey: Keys.ocrAutoInsert) }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.orientation = CandidateOrientation(rawValue: defaults.string(forKey: Keys.orientation) ?? "") ?? .horizontal
        self.theme = CandidateTheme(rawValue: defaults.string(forKey: Keys.theme) ?? "") ?? .glass
        let savedFontSize = defaults.double(forKey: Keys.fontSize)
        self.fontSize = savedFontSize > 0 ? savedFontSize : 15.0
        self.shiftToggleAscii = defaults.object(forKey: Keys.shiftToggleAscii) == nil ? true : defaults.bool(forKey: Keys.shiftToggleAscii)
        self.showPreeditInCandidate = defaults.object(forKey: Keys.showPreeditInCandidate) == nil ? true : defaults.bool(forKey: Keys.showPreeditInCandidate)
        self.activeSchemaId = defaults.string(forKey: Keys.activeSchemaId) ?? "rime_ice"
        self.candidateComments = CandidateCommentMode(rawValue: defaults.string(forKey: Keys.candidateComments) ?? "") ?? .auto
        self.preeditPosition = PreeditPositionMode(rawValue: defaults.string(forKey: Keys.preeditPosition) ?? "") ?? .inline
        self.traditionalOutput = defaults.bool(forKey: Keys.traditionalOutput)
        self.chinesePunctuation = defaults.object(forKey: Keys.chinesePunctuation) == nil ? true : defaults.bool(forKey: Keys.chinesePunctuation)
        self.neighborCorrection = defaults.bool(forKey: Keys.neighborCorrection)
        self.clipboardSyncEnabled = defaults.bool(forKey: Keys.clipboardSyncEnabled)
        let savedPort = defaults.integer(forKey: Keys.clipboardSyncPort)
        self.clipboardSyncPort = (savedPort >= 1024 && savedPort <= 65535) ? savedPort : 18740
        if let savedCode = defaults.string(forKey: Keys.clipboardPairingCode), savedCode.count >= 16 {
            self.clipboardPairingCode = savedCode
        } else {
            let generated = ClipboardSyncServer.generatePairingCode(length: 24)
            defaults.set(generated, forKey: Keys.clipboardPairingCode)
            self.clipboardPairingCode = generated
        }
        self.clipboardAllowSend = defaults.object(forKey: Keys.clipboardAllowSend) == nil ? true : defaults.bool(forKey: Keys.clipboardAllowSend)
        self.clipboardAllowReceive = defaults.object(forKey: Keys.clipboardAllowReceive) == nil ? true : defaults.bool(forKey: Keys.clipboardAllowReceive)
        self.voiceLocale = defaults.string(forKey: Keys.voiceLocale) ?? "zh-CN"
        self.voiceOnDeviceOnly = defaults.object(forKey: Keys.voiceOnDeviceOnly) == nil ? true : defaults.bool(forKey: Keys.voiceOnDeviceOnly)
        self.ocrCopyToClipboard = defaults.object(forKey: Keys.ocrCopyToClipboard) == nil ? true : defaults.bool(forKey: Keys.ocrCopyToClipboard)
        self.ocrAutoInsert = defaults.object(forKey: Keys.ocrAutoInsert) == nil ? true : defaults.bool(forKey: Keys.ocrAutoInsert)
    }
}
