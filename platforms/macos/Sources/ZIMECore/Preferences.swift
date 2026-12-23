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

public enum VoiceHoldKey: String, CaseIterable, Identifiable {
    case off = "off"
    case rightOption = "rightOption"
    case rightCommand = "rightCommand"
    case fn = "fn"
    case leftOption = "leftOption"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .off: return "关闭"
        case .rightOption: return "右 Option (⌥)（推荐）"
        case .rightCommand: return "右 Command (⌘)"
        case .fn: return "Fn / 地球键 (🌐)"
        case .leftOption: return "左 Option (⌥)"
        }
    }

    public var macKeyCode: UInt16? {
        switch self {
        case .off: return nil
        case .rightOption: return 61
        case .rightCommand: return 54
        case .fn: return 63
        case .leftOption: return 58
        }
    }
}

public enum SyncDeviceRole: String, CaseIterable, Identifiable {
    case hub = "hub"
    case follower = "follower"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .hub: return "根服务器（主节点）"
        case .follower: return "跟随节点"
        }
    }
}

public enum AppSwitchMode: String, Codable, CaseIterable {
    case chinese
    case english

    public var isAsciiMode: Bool { self == .english }
}

public struct AppSwitchRule: Codable, Equatable, Identifiable {
    public let bundleId: String
    public let name: String
    public let mode: AppSwitchMode

    public var id: String { bundleId }

    public init(bundleId: String, name: String, mode: AppSwitchMode) {
        self.bundleId = bundleId
        self.name = name
        self.mode = mode
    }
}

public final class ZIMEPreferences: ObservableObject {
    public static let shared = ZIMEPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let orientation = "zime.candidate.orientation"
        static let theme = "zime.candidate.theme"
        static let fontSize = "zime.candidate.fontSize"
        static let shiftToggleAscii = "zime.behavior.shiftToggleAscii"
        static let showPreeditInCandidate = "zime.candidate.showPreedit"
        static let activeSchemaId = "zime.rime.activeSchemaId"
        static let candidateComments = "zime.candidate.comments"
        static let preeditPosition = "zime.candidate.preeditPosition"
        static let traditionalOutput = "zime.typing.traditionalOutput"
        static let chinesePunctuation = "zime.typing.chinesePunctuation"
        static let neighborCorrection = "zime.typing.neighborCorrection"
        static let cnEnAutoSpace = "zime.typing.cnEnAutoSpace"
        static let datetimeCandidates = "zime.typing.datetimeCandidates"
        static let calculator = "zime.typing.calculator"
        static let pairedSymbols = "zime.typing.pairedSymbols"
        static let fuzzyPinyin = "zime.typing.fuzzyPinyin"
        static let fuzzyDoublePinyin = "zime.typing.fuzzyDoublePinyin"
        static let appSwitchEnabled = "zime.appSwitch.enabled"
        static let appSwitchRules = "zime.appSwitch.rules"
        static let clipboardSyncEnabled = "zime.sync.enabled"
        static let clipboardSyncPort = "zime.sync.port"
        static let clipboardPairingCode = "zime.sync.pairingCode"
        static let clipboardAllowSend = "zime.sync.allowSend"
        static let clipboardAllowReceive = "zime.sync.allowReceive"
        static let voiceLocale = "zime.multimodal.voiceLocale"
        static let voiceOnDeviceOnly = "zime.multimodal.voiceOnDeviceOnly"
        static let ocrCopyToClipboard = "zime.multimodal.ocrCopyToClipboard"
        static let ocrAutoInsert = "zime.multimodal.ocrAutoInsert"
        static let enabledCellDictionaries = "zime.dictionaries.enabledIds"
        static let onlineAsrEnabled = "zime.ai.onlineAsrEnabled"
        static let onlineAsrBaseURL = "zime.ai.onlineAsrBaseURL"
        static let onlineAsrApiKey = "zime.ai.onlineAsrApiKey"
        static let onlineAsrModel = "zime.ai.onlineAsrModel"
        static let aiPolishEnabled = "zime.ai.polishEnabled"
        static let aiApiBaseURL = "zime.ai.apiBaseURL"
        static let aiApiKey = "zime.ai.apiKey"
        static let aiModel = "zime.ai.model"
        static let aiPolishStyle = "zime.ai.polishStyle"
        static let voiceHoldKey = "zime.multimodal.voiceHoldKey"
        static let voiceHoldAutoCommit = "zime.multimodal.voiceHoldAutoCommit"
        static let webdavEnabled = "zime.webdav.enabled"
        static let webdavURL = "zime.webdav.url"
        static let webdavUser = "zime.webdav.user"
        static let webdavPassword = "zime.webdav.password"
        static let webdavFolder = "zime.webdav.folder"
        static let webdavPassphrase = "zime.webdav.passphrase"
        static let syncDeviceId = "zime.sync.deviceId"
        static let syncDeviceName = "zime.sync.deviceName"
        static let syncDeviceRole = "zime.sync.deviceRole"
        static let syncConfigRevision = "zime.sync.configRevision"
        static let syncLastHubName = "zime.sync.lastHubName"
        static let syncAsrCompatibility = "zime.sync.asrCompatibility"
        static let syncRoleChangedAt = "zime.sync.roleChangedAt"
        static let syncFollowers = "zime.sync.followers"
        static let syncKickedDevices = "zime.sync.kickedDevices"
        static let syncKicked = "zime.sync.kicked"
        static let localSendEnabled = "zime.localsend.enabled"
        static let localSendAutoAccept = "zime.localsend.autoAccept"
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

    @Published public var cnEnAutoSpace: Bool {
        didSet { defaults.set(cnEnAutoSpace, forKey: Keys.cnEnAutoSpace) }
    }

    @Published public var datetimeCandidates: Bool {
        didSet { defaults.set(datetimeCandidates, forKey: Keys.datetimeCandidates) }
    }

    @Published public var calculator: Bool {
        didSet { defaults.set(calculator, forKey: Keys.calculator) }
    }

    @Published public var pairedSymbols: Bool {
        didSet { defaults.set(pairedSymbols, forKey: Keys.pairedSymbols) }
    }

    @Published public var fuzzyPinyin: [String] {
        didSet {
            let normalized = FuzzyPinyin.normalize(fuzzyPinyin)
            if normalized != fuzzyPinyin {
                fuzzyPinyin = normalized
                return
            }
            defaults.set(fuzzyPinyin, forKey: Keys.fuzzyPinyin)
        }
    }

    @Published public var fuzzyDoublePinyin: Bool {
        didSet { defaults.set(fuzzyDoublePinyin, forKey: Keys.fuzzyDoublePinyin) }
    }

    @Published public var appSwitchEnabled: Bool {
        didSet { defaults.set(appSwitchEnabled, forKey: Keys.appSwitchEnabled) }
    }

    @Published public var appSwitchRules: [AppSwitchRule] {
        didSet { defaults.set(ZIMEPreferences.encodeAppSwitchRules(appSwitchRules), forKey: Keys.appSwitchRules) }
    }

    public func appSwitchMode(forBundleId bundleId: String) -> AppSwitchMode? {
        appSwitchRules.first { $0.bundleId == bundleId }?.mode
    }

    public static func parseAppSwitchRules(_ raw: String) -> [AppSwitchRule] {
        guard let data = raw.data(using: .utf8),
              let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        var seen = Set<String>()
        var rules: [AppSwitchRule] = []
        for item in list {
            guard let bundleId = (item["bundleId"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !bundleId.isEmpty,
                  !bundleId.contains(where: { $0.isWhitespace }),
                  let modeRaw = item["mode"] as? String,
                  let mode = AppSwitchMode(rawValue: modeRaw),
                  seen.insert(bundleId).inserted else { continue }
            let name = (item["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            rules.append(AppSwitchRule(bundleId: bundleId, name: name.isEmpty ? bundleId : name, mode: mode))
        }
        return rules
    }

    public static func encodeAppSwitchRules(_ rules: [AppSwitchRule]) -> String {
        guard !rules.isEmpty else { return "" }
        let payload = rules.map {
            ["bundleId": $0.bundleId, "name": $0.name, "mode": $0.mode.rawValue]
        }
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8) else {
            return ""
        }
        return text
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

    @Published public var enabledCellDictionaries: [String] {
        didSet { defaults.set(enabledCellDictionaries, forKey: Keys.enabledCellDictionaries) }
    }

    @Published public var onlineAsrEnabled: Bool {
        didSet { defaults.set(onlineAsrEnabled, forKey: Keys.onlineAsrEnabled) }
    }

    @Published public var onlineAsrBaseURL: String {
        didSet { defaults.set(onlineAsrBaseURL, forKey: Keys.onlineAsrBaseURL) }
    }

    @Published public var onlineAsrApiKey: String {
        didSet { defaults.set(onlineAsrApiKey, forKey: Keys.onlineAsrApiKey) }
    }

    @Published public var onlineAsrModel: String {
        didSet { defaults.set(onlineAsrModel, forKey: Keys.onlineAsrModel) }
    }

    @Published public var aiPolishEnabled: Bool {
        didSet { defaults.set(aiPolishEnabled, forKey: Keys.aiPolishEnabled) }
    }

    @Published public var aiApiBaseURL: String {
        didSet { defaults.set(aiApiBaseURL, forKey: Keys.aiApiBaseURL) }
    }

    @Published public var aiApiKey: String {
        didSet { defaults.set(aiApiKey, forKey: Keys.aiApiKey) }
    }

    @Published public var aiModel: String {
        didSet { defaults.set(aiModel, forKey: Keys.aiModel) }
    }

    @Published public var aiPolishStyle: String {
        didSet { defaults.set(aiPolishStyle, forKey: Keys.aiPolishStyle) }
    }

    @Published public var voiceHoldKey: VoiceHoldKey {
        didSet { defaults.set(voiceHoldKey.rawValue, forKey: Keys.voiceHoldKey) }
    }

    @Published public var voiceHoldAutoCommit: Bool {
        didSet { defaults.set(voiceHoldAutoCommit, forKey: Keys.voiceHoldAutoCommit) }
    }

    @Published public var webdavEnabled: Bool {
        didSet { defaults.set(webdavEnabled, forKey: Keys.webdavEnabled) }
    }

    @Published public var webdavURL: String {
        didSet { defaults.set(webdavURL, forKey: Keys.webdavURL) }
    }

    @Published public var webdavUser: String {
        didSet { defaults.set(webdavUser, forKey: Keys.webdavUser) }
    }

    @Published public var webdavPassword: String {
        didSet { defaults.set(webdavPassword, forKey: Keys.webdavPassword) }
    }

    @Published public var webdavFolder: String {
        didSet { defaults.set(webdavFolder, forKey: Keys.webdavFolder) }
    }

    @Published public var webdavPassphrase: String {
        didSet { defaults.set(webdavPassphrase, forKey: Keys.webdavPassphrase) }
    }

    public let syncDeviceId: String

    @Published public var syncDeviceName: String {
        didSet { defaults.set(syncDeviceName, forKey: Keys.syncDeviceName) }
    }

    @Published public var syncDeviceRole: SyncDeviceRole {
        didSet { defaults.set(syncDeviceRole.rawValue, forKey: Keys.syncDeviceRole) }
    }

    @Published public var syncConfigRevision: Int {
        didSet { defaults.set(syncConfigRevision, forKey: Keys.syncConfigRevision) }
    }

    @Published public var syncLastHubName: String {
        didSet { defaults.set(syncLastHubName, forKey: Keys.syncLastHubName) }
    }

    public var syncAsrCompatibility: String? {
        get { defaults.string(forKey: Keys.syncAsrCompatibility) }
        set { defaults.set(newValue, forKey: Keys.syncAsrCompatibility) }
    }

    @Published public var syncRoleChangedAt: Int64 {
        didSet { defaults.set(Int(syncRoleChangedAt), forKey: Keys.syncRoleChangedAt) }
    }

    @Published public var syncFollowersJson: String {
        didSet { defaults.set(syncFollowersJson, forKey: Keys.syncFollowers) }
    }

    @Published public var syncKickedDevices: [String] {
        didSet { defaults.set(syncKickedDevices, forKey: Keys.syncKickedDevices) }
    }

    @Published public var syncKicked: Bool {
        didSet { defaults.set(syncKicked, forKey: Keys.syncKicked) }
    }

    @Published public var localSendEnabled: Bool {
        didSet { defaults.set(localSendEnabled, forKey: Keys.localSendEnabled) }
    }

    @Published public var localSendAutoAccept: Bool {
        didSet { defaults.set(localSendAutoAccept, forKey: Keys.localSendAutoAccept) }
    }

    /// Re-reads values written by another process (for example, the Flutter Hub).
    public func reloadFromDefaults() {
        defaults.synchronize()
        let savedFontSize = defaults.double(forKey: Keys.fontSize)
        orientation = CandidateOrientation(rawValue: defaults.string(forKey: Keys.orientation) ?? "") ?? .horizontal
        theme = CandidateTheme(rawValue: defaults.string(forKey: Keys.theme) ?? "") ?? .glass
        fontSize = savedFontSize > 0 ? savedFontSize : 15.0
        shiftToggleAscii = defaults.object(forKey: Keys.shiftToggleAscii) == nil ? true : defaults.bool(forKey: Keys.shiftToggleAscii)
        showPreeditInCandidate = defaults.object(forKey: Keys.showPreeditInCandidate) == nil ? true : defaults.bool(forKey: Keys.showPreeditInCandidate)
        activeSchemaId = defaults.string(forKey: Keys.activeSchemaId) ?? "rime_ice"
        candidateComments = CandidateCommentMode(rawValue: defaults.string(forKey: Keys.candidateComments) ?? "") ?? .auto
        preeditPosition = PreeditPositionMode(rawValue: defaults.string(forKey: Keys.preeditPosition) ?? "") ?? .inline
        traditionalOutput = defaults.bool(forKey: Keys.traditionalOutput)
        chinesePunctuation = defaults.object(forKey: Keys.chinesePunctuation) == nil ? true : defaults.bool(forKey: Keys.chinesePunctuation)
        neighborCorrection = defaults.bool(forKey: Keys.neighborCorrection)
        cnEnAutoSpace = defaults.object(forKey: Keys.cnEnAutoSpace) == nil ? true : defaults.bool(forKey: Keys.cnEnAutoSpace)
        datetimeCandidates = defaults.object(forKey: Keys.datetimeCandidates) == nil ? true : defaults.bool(forKey: Keys.datetimeCandidates)
        calculator = defaults.object(forKey: Keys.calculator) == nil ? true : defaults.bool(forKey: Keys.calculator)
        pairedSymbols = defaults.bool(forKey: Keys.pairedSymbols)
        fuzzyPinyin = FuzzyPinyin.normalize(defaults.stringArray(forKey: Keys.fuzzyPinyin) ?? [])
        fuzzyDoublePinyin = defaults.object(forKey: Keys.fuzzyDoublePinyin) == nil ? true : defaults.bool(forKey: Keys.fuzzyDoublePinyin)
        appSwitchEnabled = defaults.bool(forKey: Keys.appSwitchEnabled)
        appSwitchRules = ZIMEPreferences.parseAppSwitchRules(defaults.string(forKey: Keys.appSwitchRules) ?? "")
        clipboardSyncEnabled = defaults.bool(forKey: Keys.clipboardSyncEnabled)
        let savedPort = defaults.integer(forKey: Keys.clipboardSyncPort)
        clipboardSyncPort = (savedPort >= 1024 && savedPort <= 65535) ? savedPort : 18740
        if let savedCode = defaults.string(forKey: Keys.clipboardPairingCode), savedCode.count >= 16 {
            clipboardPairingCode = savedCode
        }
        clipboardAllowSend = defaults.object(forKey: Keys.clipboardAllowSend) == nil ? true : defaults.bool(forKey: Keys.clipboardAllowSend)
        clipboardAllowReceive = defaults.object(forKey: Keys.clipboardAllowReceive) == nil ? true : defaults.bool(forKey: Keys.clipboardAllowReceive)
        voiceLocale = defaults.string(forKey: Keys.voiceLocale) ?? "zh-CN"
        voiceOnDeviceOnly = defaults.object(forKey: Keys.voiceOnDeviceOnly) == nil ? true : defaults.bool(forKey: Keys.voiceOnDeviceOnly)
        ocrCopyToClipboard = defaults.object(forKey: Keys.ocrCopyToClipboard) == nil ? true : defaults.bool(forKey: Keys.ocrCopyToClipboard)
        ocrAutoInsert = defaults.object(forKey: Keys.ocrAutoInsert) == nil ? true : defaults.bool(forKey: Keys.ocrAutoInsert)
        enabledCellDictionaries = defaults.stringArray(forKey: Keys.enabledCellDictionaries) ?? []
        onlineAsrEnabled = defaults.bool(forKey: Keys.onlineAsrEnabled)
        onlineAsrBaseURL = defaults.string(forKey: Keys.onlineAsrBaseURL) ?? "https://api.siliconflow.cn/v1"
        onlineAsrApiKey = defaults.string(forKey: Keys.onlineAsrApiKey) ?? ""
        onlineAsrModel = defaults.string(forKey: Keys.onlineAsrModel) ?? "FunAudioLLM/SenseVoiceSmall"
        aiPolishEnabled = defaults.bool(forKey: Keys.aiPolishEnabled)
        aiApiBaseURL = defaults.string(forKey: Keys.aiApiBaseURL) ?? "https://api.deepseek.com/v1"
        aiApiKey = defaults.string(forKey: Keys.aiApiKey) ?? ""
        aiModel = defaults.string(forKey: Keys.aiModel) ?? "deepseek-chat"
        aiPolishStyle = defaults.string(forKey: Keys.aiPolishStyle) ?? "smooth"
        voiceHoldKey = VoiceHoldKey(rawValue: defaults.string(forKey: Keys.voiceHoldKey) ?? "") ?? .rightOption
        voiceHoldAutoCommit = defaults.object(forKey: Keys.voiceHoldAutoCommit) == nil ? true : defaults.bool(forKey: Keys.voiceHoldAutoCommit)
        webdavEnabled = defaults.bool(forKey: Keys.webdavEnabled)
        webdavURL = defaults.string(forKey: Keys.webdavURL) ?? "https://dav.jianguoyun.com/dav/"
        webdavUser = defaults.string(forKey: Keys.webdavUser) ?? ""
        webdavPassword = defaults.string(forKey: Keys.webdavPassword) ?? ""
        webdavFolder = defaults.string(forKey: Keys.webdavFolder) ?? "ZIME"
        webdavPassphrase = defaults.string(forKey: Keys.webdavPassphrase) ?? ""
        syncDeviceName = defaults.string(forKey: Keys.syncDeviceName) ?? syncDeviceName
        syncDeviceRole = SyncDeviceRole(rawValue: defaults.string(forKey: Keys.syncDeviceRole) ?? "") ?? .hub
        syncConfigRevision = defaults.integer(forKey: Keys.syncConfigRevision)
        syncLastHubName = defaults.string(forKey: Keys.syncLastHubName) ?? ""
        syncRoleChangedAt = Int64(defaults.integer(forKey: Keys.syncRoleChangedAt))
        syncFollowersJson = defaults.string(forKey: Keys.syncFollowers) ?? "[]"
        syncKickedDevices = defaults.stringArray(forKey: Keys.syncKickedDevices) ?? []
        syncKicked = defaults.bool(forKey: Keys.syncKicked)
        localSendEnabled = defaults.object(forKey: Keys.localSendEnabled) == nil ? true : defaults.bool(forKey: Keys.localSendEnabled)
        localSendAutoAccept = defaults.object(forKey: Keys.localSendAutoAccept) == nil ? true : defaults.bool(forKey: Keys.localSendAutoAccept)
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
        self.cnEnAutoSpace = defaults.object(forKey: Keys.cnEnAutoSpace) == nil ? true : defaults.bool(forKey: Keys.cnEnAutoSpace)
        self.datetimeCandidates = defaults.object(forKey: Keys.datetimeCandidates) == nil ? true : defaults.bool(forKey: Keys.datetimeCandidates)
        self.calculator = defaults.object(forKey: Keys.calculator) == nil ? true : defaults.bool(forKey: Keys.calculator)
        self.pairedSymbols = defaults.bool(forKey: Keys.pairedSymbols)
        self.fuzzyPinyin = FuzzyPinyin.normalize(defaults.stringArray(forKey: Keys.fuzzyPinyin) ?? [])
        self.fuzzyDoublePinyin = defaults.object(forKey: Keys.fuzzyDoublePinyin) == nil ? true : defaults.bool(forKey: Keys.fuzzyDoublePinyin)
        self.appSwitchEnabled = defaults.bool(forKey: Keys.appSwitchEnabled)
        self.appSwitchRules = ZIMEPreferences.parseAppSwitchRules(defaults.string(forKey: Keys.appSwitchRules) ?? "")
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
        self.enabledCellDictionaries = defaults.stringArray(forKey: Keys.enabledCellDictionaries) ?? []
        self.onlineAsrEnabled = defaults.bool(forKey: Keys.onlineAsrEnabled)
        self.onlineAsrBaseURL = defaults.string(forKey: Keys.onlineAsrBaseURL) ?? "https://api.siliconflow.cn/v1"
        self.onlineAsrApiKey = defaults.string(forKey: Keys.onlineAsrApiKey) ?? ""
        self.onlineAsrModel = defaults.string(forKey: Keys.onlineAsrModel) ?? "FunAudioLLM/SenseVoiceSmall"
        self.aiPolishEnabled = defaults.bool(forKey: Keys.aiPolishEnabled)
        self.aiApiBaseURL = defaults.string(forKey: Keys.aiApiBaseURL) ?? "https://api.deepseek.com/v1"
        self.aiApiKey = defaults.string(forKey: Keys.aiApiKey) ?? ""
        self.aiModel = defaults.string(forKey: Keys.aiModel) ?? "deepseek-chat"
        self.aiPolishStyle = defaults.string(forKey: Keys.aiPolishStyle) ?? "smooth"
        self.voiceHoldKey = VoiceHoldKey(rawValue: defaults.string(forKey: Keys.voiceHoldKey) ?? "") ?? .rightOption
        self.voiceHoldAutoCommit = defaults.object(forKey: Keys.voiceHoldAutoCommit) == nil ? true : defaults.bool(forKey: Keys.voiceHoldAutoCommit)
        self.webdavEnabled = defaults.bool(forKey: Keys.webdavEnabled)
        self.webdavURL = defaults.string(forKey: Keys.webdavURL) ?? "https://dav.jianguoyun.com/dav/"
        self.webdavUser = defaults.string(forKey: Keys.webdavUser) ?? ""
        self.webdavPassword = defaults.string(forKey: Keys.webdavPassword) ?? ""
        self.webdavFolder = defaults.string(forKey: Keys.webdavFolder) ?? "ZIME"
        self.webdavPassphrase = defaults.string(forKey: Keys.webdavPassphrase) ?? ""
        if let existingId = defaults.string(forKey: Keys.syncDeviceId), !existingId.isEmpty {
            self.syncDeviceId = existingId
        } else {
            let generated = "mac-" + UUID().uuidString.prefix(8).lowercased()
            defaults.set(generated, forKey: Keys.syncDeviceId)
            self.syncDeviceId = generated
        }
        let hostName = Host.current().localizedName ?? "Mac"
        self.syncDeviceName = defaults.string(forKey: Keys.syncDeviceName) ?? hostName
        self.syncDeviceRole = SyncDeviceRole(rawValue: defaults.string(forKey: Keys.syncDeviceRole) ?? "") ?? .hub
        self.syncConfigRevision = defaults.integer(forKey: Keys.syncConfigRevision)
        self.syncLastHubName = defaults.string(forKey: Keys.syncLastHubName) ?? ""
        self.syncRoleChangedAt = Int64(defaults.integer(forKey: Keys.syncRoleChangedAt))
        self.syncFollowersJson = defaults.string(forKey: Keys.syncFollowers) ?? "[]"
        self.syncKickedDevices = defaults.stringArray(forKey: Keys.syncKickedDevices) ?? []
        self.syncKicked = defaults.bool(forKey: Keys.syncKicked)
        self.localSendEnabled = defaults.object(forKey: Keys.localSendEnabled) == nil ? true : defaults.bool(forKey: Keys.localSendEnabled)
        self.localSendAutoAccept = defaults.object(forKey: Keys.localSendAutoAccept) == nil ? true : defaults.bool(forKey: Keys.localSendAutoAccept)
    }

    // MARK: - Sync role / followers / kick list

    public func followerList() -> [SyncFollower] {
        guard let data = syncFollowersJson.data(using: .utf8),
              let list = try? JSONDecoder().decode([SyncFollower].self, from: data) else { return [] }
        return list.filter { !syncKickedDevices.contains($0.id) }
    }

    public func setFollowerList(_ list: [SyncFollower]) {
        let dedup = Dictionary(grouping: list.filter { !$0.id.isEmpty }, by: { $0.id }).compactMap { $0.value.max(by: { $0.last_seen < $1.last_seen }) }
        let sorted = dedup.sorted { $0.last_seen > $1.last_seen }
        let json = (try? JSONEncoder().encode(sorted)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
        if syncFollowersJson != json { syncFollowersJson = json }
    }

    public func recordFollower(id: String, name: String, platform: String) {
        guard !id.isEmpty, id != syncDeviceId, !syncKickedDevices.contains(id) else { return }
        var list = followerList().filter { $0.id != id }
        list.insert(SyncFollower(
            id: id,
            name: name.isEmpty ? id : name,
            platform: platform,
            last_seen: Int64(Date().timeIntervalSince1970 * 1000)
        ), at: 0)
        setFollowerList(list)
    }

    public func setSyncRole(_ role: SyncDeviceRole) {
        if syncDeviceRole != role {
            syncAsrCompatibility = nil
            syncDeviceRole = role
            syncRoleChangedAt = Int64(Date().timeIntervalSince1970 * 1000)
        }
        if syncKicked { syncKicked = false }
    }

    public func autoDemoteToFollower(hubName: String) {
        if syncDeviceRole != .follower { syncDeviceRole = .follower }
        if !hubName.isEmpty { syncLastHubName = hubName }
    }

    public func kickFollower(id: String) {
        guard !id.isEmpty, id != syncDeviceId else { return }
        if !syncKickedDevices.contains(id) { syncKickedDevices.append(id) }
        setFollowerList(followerList().filter { $0.id != id })
    }

    public func unkickFollower(id: String) {
        syncKickedDevices.removeAll { $0 == id }
        if syncKicked && syncDeviceRole == .follower { syncKicked = false }
    }
}
