import Cocoa
import CryptoKit
import ZIMECore

final class SystemClipboardStorage: ClipboardStorage {
    func readText() -> String? {
        if Thread.isMainThread {
            return NSPasteboard.general.string(forType: .string)
        }
        return DispatchQueue.main.sync {
            NSPasteboard.general.string(forType: .string)
        }
    }

    func writeText(_ text: String) -> Bool {
        let work: () -> Bool = {
            let pb = NSPasteboard.general
            pb.clearContents()
            return pb.setString(text, forType: .string)
        }
        if Thread.isMainThread {
            return work()
        }
        return DispatchQueue.main.sync(execute: work)
    }

    func currentChangeCount() -> Int {
        if Thread.isMainThread {
            return NSPasteboard.general.changeCount
        }
        return DispatchQueue.main.sync { NSPasteboard.general.changeCount }
    }

    func readImageData() -> (data: Data, contentType: String, hash: String)? {
        let work: () -> (Data, String, String)? = {
            let pb = NSPasteboard.general
            guard let img = NSImage(pasteboard: pb),
                  let tiff = img.tiffRepresentation,
                  let rep = NSBitmapImageRep(data: tiff) else {
                return nil
            }
            let png = rep.representation(using: .png, properties: [:])
            let outData: Data
            let mime: String
            if let png, png.count <= 1_500_000 {
                outData = png
                mime = "image/png"
            } else if let jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85]),
                      jpeg.count <= 5_500_000 {
                outData = jpeg
                mime = "image/jpeg"
            } else if let jpegLow = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.65]),
                      jpegLow.count <= 5_500_000 {
                outData = jpegLow
                mime = "image/jpeg"
            } else {
                return nil
            }
            let digest = SHA256.hash(data: outData).map { String(format: "%02x", $0) }.joined()
            return (outData, mime, digest)
        }
        return Thread.isMainThread ? work() : DispatchQueue.main.sync(execute: work)
    }

    func writeImageData(_ data: Data) -> Bool {
        guard let image = NSImage(data: data) else { return false }
        let work: () -> Bool = {
            let pb = NSPasteboard.general
            pb.clearContents()
            return pb.writeObjects([image])
        }
        return Thread.isMainThread ? work() : DispatchQueue.main.sync(execute: work)
    }
}

private struct UserDbWireRecord: Codable {
    let name: String
    let snapshot: String
}

struct SyncedAIConfig: Codable {
    let asr_enabled: Bool
    let asr_base_url: String
    let asr_api_key: String
    let asr_model: String
    let ai_enabled: Bool
    let ai_base_url: String
    let ai_api_key: String
    let ai_model: String
    let ai_style: String
    var asr_requires_local_options: Bool? = nil

    private var asrCompatibilityIssue: String? {
        guard !asr_api_key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "缺少在线语音 API 密钥"
        }
        let address = asr_base_url.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsed = URLComponents(string: address)
        let host = parsed?.host?.lowercased() ?? ""
        let path = parsed?.path.lowercased() ?? ""
        let scheme = parsed?.scheme?.lowercased() ?? ""
        if host == "openspeech.bytedance.com" || address.lowercased() == "openspeech.bytedance.com"
            || path.contains("/sauc/") || path.contains("/recognize/flash") {
            return "Mac 端暂不支持火山引擎（豆包）语音识别"
        }
        if path.contains("/asrproxy/") || path.hasSuffix("/sync_transcribe") {
            return "Mac 端暂不支持腾讯 TokenHub 语音识别"
        }
        guard !host.isEmpty, ["http", "https", "ws", "wss"].contains(scheme) else {
            return "在线语音服务地址无效"
        }
        if (scheme == "ws" || scheme == "wss"),
           !DashScopeRealtimeASR.isRealtime(baseURL: address, model: asr_model) {
            return "Mac 端暂不支持此实时语音协议"
        }
        if asr_requires_local_options == true {
            return "此语音服务依赖源设备专用的请求参数"
        }
        return nil
    }

    func apply(to prefs: ZIMEPreferences, overwriteExisting: Bool) {
        if overwriteExisting || prefs.onlineAsrApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if let issue = asrCompatibilityIssue {
                prefs.syncAsrCompatibility = asr_enabled ? "在线语音配置未应用：\(issue)。已保留本机语音配置。" : nil
            } else {
                prefs.onlineAsrBaseURL = asr_base_url
                prefs.onlineAsrApiKey = asr_api_key
                prefs.onlineAsrModel = asr_model
                prefs.onlineAsrEnabled = asr_enabled
                prefs.syncAsrCompatibility = nil
            }
        }
        if !ai_api_key.isEmpty && (overwriteExisting || prefs.aiApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
            prefs.aiApiBaseURL = ai_base_url
            prefs.aiApiKey = ai_api_key
            prefs.aiModel = ai_model
            prefs.aiPolishStyle = ai_style
            prefs.aiPolishEnabled = ai_enabled
        }
    }
}

private struct UserDbSyncPayload: Codable {
    var voice_memory: String? = nil
    let device_id: String?
    let device_name: String?
    let platform: String?
    let is_hub: Bool?
    let hub_device_id: String?
    let hub_device_name: String?
    let databases: [UserDbWireRecord]
    let phrases: [ZIMEBackupPhrase]
    let enabled_builtin_cells: [String]?
    let custom_cells: [SyncedCustomCellDict]?
    let typing_stats: String?
    let peer_typing_stats: [String: String]?
    let ai_config: SyncedAIConfig?
    let role_changed_at: Int64?
    let dictionary: SyncDictionary?
    let followers: [SyncFollower]?
    let kicked_devices: [String]?
}

public final class ClipboardSyncManager: ObservableObject {
    public static let shared = ClipboardSyncManager()

    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var statusText: String = "未启动"
    @Published public private(set) var lastUserDbSyncText: String = "尚未同步"

    private var server: ClipboardSyncServer?
    private var desiredConfig: ClipboardSyncServer.Config?
    private var pendingStart: DispatchWorkItem?
    private var portRetryCount = 0
    private let storage = SystemClipboardStorage()
    private let userDbSyncLock = NSLock()

    private init() {}

    private func makeConfig(_ prefs: ZIMEPreferences) -> ClipboardSyncServer.Config {
        ClipboardSyncServer.Config(
            port: UInt16(clamping: prefs.clipboardSyncPort),
            pairingCode: prefs.clipboardPairingCode,
            allowSendToPhone: prefs.clipboardAllowSend,
            allowReceiveFromPhone: prefs.clipboardAllowReceive,
            bindLocalhostOnly: false
        )
    }

    public func applyPreferences() {
        let prefs = ZIMEPreferences.shared
        guard prefs.clipboardSyncEnabled else {
            pendingStart?.cancel()
            pendingStart = nil
            desiredConfig = nil
            stopCurrentServer()
            return
        }
        let config = makeConfig(prefs)
        if desiredConfig == config, server != nil {
            return
        }
        desiredConfig = config
        scheduleStart(config, delay: server != nil || pendingStart != nil ? 0.25 : 0)
    }

    public func start(port: UInt16, pairingCode: String, allowSend: Bool, allowReceive: Bool) {
        let config = ClipboardSyncServer.Config(
            port: port,
            pairingCode: pairingCode,
            allowSendToPhone: allowSend,
            allowReceiveFromPhone: allowReceive,
            bindLocalhostOnly: false
        )
        desiredConfig = config
        scheduleStart(config, delay: server != nil || pendingStart != nil ? 0.25 : 0)
    }

    private func scheduleStart(_ config: ClipboardSyncServer.Config, delay: TimeInterval) {
        pendingStart?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingStart = nil
            let prefs = ZIMEPreferences.shared
            guard prefs.clipboardSyncEnabled else {
                self.desiredConfig = nil
                self.stopCurrentServer()
                return
            }
            let latest = self.makeConfig(prefs)
            self.desiredConfig = latest
            self.stopCurrentServer()
            let srv = ClipboardSyncServer(storage: self.storage, config: latest)
            srv.onStatusChanged = { [weak self, weak srv] running, msg in
                DispatchQueue.main.async {
                    guard let self, let srv, self.server === srv else { return }
                    self.isRunning = running
                    self.statusText = msg
                    if running {
                        self.portRetryCount = 0
                        return
                    }
                    if msg.contains("Address already in use"), self.portRetryCount < 3 {
                        self.portRetryCount += 1
                        self.server = nil
                        if let desired = self.desiredConfig {
                            self.scheduleStart(desired, delay: 0.4)
                        }
                    }
                }
            }
            srv.meshAccess = .shared
            srv.voiceMemory = .live
            srv.meshControl = { [weak self] id, data in
                guard let request = try? JSONSerialization.jsonObject(with: data) as? [String: String],
                      let action = request["action"] else { return nil }
                return self?.meshCommand(actor: id, action: action, target: request["id"] ?? "")
            }
            srv.onUserDbSync = { [weak self] body in
                guard let self else { return (500, Data("{\"error\":\"unavailable\"}".utf8)) }
                return self.handleUserDbSync(requestBody: body)
            }
            self.server = srv
            do {
                try srv.start()
            } catch {
                self.server = nil
                self.isRunning = false
                self.statusText = "启动失败：\(error.localizedDescription)"
            }
        }
        pendingStart = work
        if delay > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        } else {
            work.perform()
        }
    }

    public func stop() {
        pendingStart?.cancel()
        pendingStart = nil
        desiredConfig = nil
        portRetryCount = 0
        stopCurrentServer()
    }

    private func stopCurrentServer() {
        server?.stop()
        server = nil
        isRunning = false
        statusText = "未启动"
    }

    public var serverURLDisplay: String {
        let ip = ClipboardSyncServer.localLANAddress() ?? "127.0.0.1"
        return "http://\(ip):\(ZIMEPreferences.shared.clipboardSyncPort)"
    }

    public var activePort: UInt16 {
        server?.boundPort ?? 0
    }

    func refreshAccess() { server?.resetSubscriptions() }

    // Called only by the local control channel or an authenticated individual grant.
    func meshCommand(actor: String, action: String, target: String) -> Data? {
        let access = MeshAccess.shared
        let p = ZIMEPreferences.shared
        let local = p.syncDeviceId
        let owner = access.owner ?? local
        guard actor == local || access.grants[actor] != nil else { return nil }
        switch action {
        case "status": break
        case "mute", "unmute":
            guard actor != owner else { return nil }
            access.setMuted(actor, action == "mute")
        case "leave":
            guard actor != owner else { return nil }
            if actor == local {
                access.clear()
                p.setFollowerList([])
                p.clipboardSyncEnabled = false
                applyPreferences()
            } else {
                access.revoke(actor)
                p.setFollowerList(p.followerList().filter { $0.id != actor })
            }
        case "pause", "resume", "kick", "transfer":
            guard actor == owner, target != owner,
                  target == local || access.grants[target] != nil else { return nil }
            if action == "transfer" {
                guard !access.paused.contains(target) else { return nil }
                access.transfer(to: target == local ? nil : target)
                p.setSyncRole(target == local ? .hub : .follower)
            } else if action == "kick" {
                if target == local {
                    access.clear()
                    p.setFollowerList([])
                    p.syncKicked = true
                } else {
                    access.revoke(target)
                    p.kickFollower(id: target)
                }
            } else {
                access.setPaused(target, action == "pause")
            }
        default: return nil
        }
        if action != "status" { refreshAccess() }
        var members: [[String:Any]] = []
        if access.owner == actor {
            members = p.followerList().filter { $0.id != actor && access.grants[$0.id] != nil }.map {
                ["id": $0.id, "name": $0.name, "platform": $0.platform, "lastSeen": $0.last_seen]
            }
            members.append(["id":local, "name":p.syncDeviceName, "platform":"macOS", "lastSeen":Int(Date().timeIntervalSince1970 * 1000)])
        }
        let result: [String:Any] = [
            "host": local, "owner": access.owner ?? local,
            "members":members, "paused":Array(access.paused), "muted":Array(access.muted),
            "removed":actor != local && access.grants[actor] == nil
        ]
        return try? JSONSerialization.data(withJSONObject: result)
    }

    // MARK: - Bidirectional LAN UserDB & Custom Phrase Merge

    private func handleUserDbSync(requestBody: Data) -> (Int, Data) {
        userDbSyncLock.lock()
        defer { userDbSyncLock.unlock() }

        let incoming: UserDbSyncPayload
        if requestBody.isEmpty {
            incoming = UserDbSyncPayload(
                device_id: nil, device_name: nil, platform: nil, is_hub: nil, hub_device_id: nil, hub_device_name: nil,
                databases: [], phrases: [], enabled_builtin_cells: nil, custom_cells: nil,
                typing_stats: nil, peer_typing_stats: nil, ai_config: nil,
                role_changed_at: nil, dictionary: nil, followers: nil, kicked_devices: nil
            )
        } else if let decoded = try? JSONDecoder().decode(UserDbSyncPayload.self, from: requestBody) {
            incoming = decoded
        } else {
            return (400, Data("{\"error\":\"invalid payload\"}".utf8))
        }

        let snapshot: (id: String, name: String, role: SyncDeviceRole, roleChangedAt: Int64, kickedDevices: [String], kickedSelf: Bool, followers: [SyncFollower], lastHubName: String) = DispatchQueue.main.sync {
            let p = ZIMEPreferences.shared
            return (p.syncDeviceId, p.syncDeviceName, p.syncDeviceRole, p.syncRoleChangedAt, p.syncKickedDevices, p.syncKicked, p.followerList(), p.syncLastHubName)
        }
        let localId = snapshot.id
        let localName = snapshot.name
        let localRole = snapshot.role
        let rawPeerId = (incoming.device_id ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let peerId = rawPeerId.isEmpty ? "android-default" : rawPeerId
        let peerName = (incoming.device_name?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? incoming.device_name! : peerId)
        let safePeerId = peerId.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "_", options: .regularExpression)
        let incomingIsHub = incoming.is_hub == true
        let incomingHubId = (incoming.hub_device_id?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? incoming.hub_device_id! : peerId)
        let incomingHubName = (incoming.hub_device_name?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? incoming.hub_device_name! : peerName)
        let incomingChangedAt = incoming.role_changed_at ?? 0

        func encodeError(_ status: Int, _ fields: [String: Any]) -> (Int, Data) {
            let data = (try? JSONSerialization.data(withJSONObject: fields, options: [])) ?? Data("{\"error\":\"sync rejected\"}".utf8)
            return (status, data)
        }

        var effectiveRole = localRole
        var effectiveHubId = incomingIsHub ? incomingHubId : localId
        var effectiveHubName = incomingIsHub ? incomingHubName : (snapshot.lastHubName.isEmpty ? localName : snapshot.lastHubName)
        var applyIncomingDictionary = false

        if localRole == .hub {
            if incomingIsHub && incomingHubId != localId {
                let remoteWins = incomingChangedAt > snapshot.roleChangedAt ||
                    (incomingChangedAt == snapshot.roleChangedAt && incomingHubId > localId)
                if remoteWins {
                    DispatchQueue.main.sync { ZIMEPreferences.shared.autoDemoteToFollower(hubName: incomingHubName) }
                    if incoming.kicked_devices?.contains(localId) ?? false {
                        DispatchQueue.main.sync {
                            let p = ZIMEPreferences.shared
                            if !incomingHubName.isEmpty { p.syncLastHubName = incomingHubName }
                            if !p.syncKicked { p.syncKicked = true }
                        }
                        return encodeError(403, [
                            "error": "kicked_follower",
                            "hub_device_id": incomingHubId,
                            "hub_device_name": incomingHubName,
                            "kicked_device_id": localId
                        ])
                    }
                    effectiveRole = .follower
                    effectiveHubId = incomingHubId
                    effectiveHubName = incomingHubName
                    applyIncomingDictionary = incoming.dictionary != nil
                } else {
                    effectiveRole = .hub
                    effectiveHubId = localId
                    effectiveHubName = localName
                }
            } else {
                effectiveRole = .hub
                effectiveHubId = localId
                effectiveHubName = localName
            }
            if effectiveRole == .hub && snapshot.kickedDevices.contains(peerId) {
                return encodeError(403, [
                    "error": "kicked",
                    "hub_device_id": localId,
                    "hub_device_name": localName,
                    "kicked_device_id": peerId
                ])
            }
            if effectiveRole == .hub {
                DispatchQueue.main.sync {
                    ZIMEPreferences.shared.recordFollower(
                        id: peerId,
                        name: peerName,
                        platform: incoming.platform ?? "android"
                    )
                }
            }
        } else {
            if incomingIsHub && incomingHubId != localId {
                effectiveRole = .follower
                effectiveHubId = incomingHubId
                effectiveHubName = incomingHubName
                let kickedByIncoming = incoming.kicked_devices?.contains(localId) ?? false
                if kickedByIncoming {
                    DispatchQueue.main.sync {
                        let p = ZIMEPreferences.shared
                        if !incomingHubName.isEmpty { p.syncLastHubName = incomingHubName }
                        if !p.syncKicked { p.syncKicked = true }
                    }
                    return encodeError(403, [
                        "error": "kicked_follower",
                        "hub_device_id": incomingHubId,
                        "hub_device_name": incomingHubName,
                        "kicked_device_id": localId
                    ])
                }
                DispatchQueue.main.sync {
                    let p = ZIMEPreferences.shared
                    if !incomingHubName.isEmpty { p.syncLastHubName = incomingHubName }
                    if p.syncKicked { p.syncKicked = false }
                }
                applyIncomingDictionary = incoming.dictionary != nil
            } else {
                effectiveRole = .follower
                effectiveHubId = localId
                effectiveHubName = snapshot.lastHubName
                if snapshot.kickedSelf {
                    return encodeError(403, [
                        "error": "kicked_follower",
                        "hub_device_id": localId,
                        "hub_device_name": localName,
                        "kicked_device_id": localId
                    ])
                }
            }
        }

        if let wire = incoming.voice_memory, wire.utf8.count <= 250_000,
           DispatchQueue.main.sync(execute: { !MeshAccess.shared.muted.contains(peerId) }) {
            _ = VoiceMemory.live.command(["op":"merge","wire":wire])
        }
        let userDir = AppPaths.userDataDir
        let fm = FileManager.default
        let syncRoot = (userDir as NSString).appendingPathComponent("sync")
        let peerSyncDir = (syncRoot as NSString).appendingPathComponent("peer_\(safePeerId)")
        try? fm.createDirectory(atPath: peerSyncDir, withIntermediateDirectories: true)

        // 1. Write incoming peer userdb snapshots into sync/peer_<device_id>/*.userdb.txt so librime merges them without collisions
        let allowedNames: Set<String> = ["rime_ice", "wubi86", "zime_cangjie", "zime_quick"]
        for record in incoming.databases {
            let localName = (record.name == "zime") ? "rime_ice" : record.name
            guard allowedNames.contains(localName),
                  record.snapshot.hasPrefix("# Rime user dictionary") else { continue }
            let normalized = record.snapshot
                .replacingOccurrences(of: "#@/db_name\tzime\n", with: "#@/db_name\trime_ice\n")
                .replacingOccurrences(of: "#@/db_name\tzime.userdb\n", with: "#@/db_name\trime_ice\n")
            let destPath = (peerSyncDir as NSString).appendingPathComponent("\(localName).userdb.txt")
            try? normalized.write(toFile: destPath, atomically: true, encoding: .utf8)
        }

        var appliedDictionary = false
        var localPhrases = CustomPhraseStore.load(userDataDir: userDir)
        var addedPhrases = 0
        var currentEnabled = DispatchQueue.main.sync { ZIMEPreferences.shared.enabledCellDictionaries }

        // 2. Root-authoritative dictionary overwrite for followers; legacy peers without a dictionary blob keep union merge.
        let incomingNewProtocol = incoming.role_changed_at != nil || incoming.dictionary != nil || incoming.followers != nil || incoming.kicked_devices != nil
        if effectiveRole == .follower && applyIncomingDictionary, let incomingDictionary = incoming.dictionary {
            SyncDictionaryStore.apply(incomingDictionary, userDir: userDir, sharedDataDir: AppPaths.sharedDataDir)
            appliedDictionary = true
            localPhrases = CustomPhraseStore.load(userDataDir: userDir)
            currentEnabled = incomingDictionary.selected_cells.map { "cell_\($0)" }
            DispatchQueue.main.sync {
                ZIMEPreferences.shared.enabledCellDictionaries = currentEnabled
            }
            RimeEngine.shared.redeploy()
        } else if !incomingNewProtocol && incoming.dictionary == nil {
            var seen = Set(localPhrases.map { "\($0.Code)\t\($0.Text)" })
            for p in incoming.phrases {
                let key = "\(p.Code)\t\(p.Text)"
                if CustomPhraseStore.isValidCode(p.Code), !p.Text.isEmpty, !seen.contains(key) {
                    seen.insert(key)
                    localPhrases.append(p)
                    addedPhrases += 1
                }
            }
            if addedPhrases > 0 {
                try? CustomPhraseStore.save(localPhrases, userDataDir: userDir)
            }

            var cellListChanged = false
            if let incomingBuiltins = incoming.enabled_builtin_cells {
                if localRole == .follower && incoming.is_hub == true {
                    let mapped = incomingBuiltins.compactMap { CellDictionaryManager.macId(fromAndroidId: $0) }
                    let customOnly = currentEnabled.filter { !$0.hasPrefix("builtin_") }
                    let nextEnabled = Array(NSOrderedSet(array: mapped + customOnly)) as? [String] ?? currentEnabled
                    if nextEnabled != currentEnabled {
                        currentEnabled = nextEnabled
                        cellListChanged = true
                    }
                } else {
                    for aid in incomingBuiltins {
                        if let macId = CellDictionaryManager.macId(fromAndroidId: aid), !currentEnabled.contains(macId) {
                            currentEnabled.append(macId)
                            cellListChanged = true
                        }
                    }
                }
            }
            if let incomingCustom = incoming.custom_cells {
                for cell in incomingCustom {
                    if let savedId = try? CellDictionaryManager.saveSyncedCustomDictionary(cell, userDataDir: userDir),
                       !currentEnabled.contains(savedId) {
                        currentEnabled.append(savedId)
                        cellListChanged = true
                    }
                }
            }
            if cellListChanged {
                DispatchQueue.main.sync {
                    ZIMEPreferences.shared.enabledCellDictionaries = currentEnabled
                }
                try? CellDictionaryManager.applyEnabledDictionaries(
                    enabledIds: currentEnabled,
                    sharedDataDir: AppPaths.sharedDataDir,
                    userDataDir: userDir
                )
                RimeEngine.shared.redeploy()
            }
        }

        // 3. Trigger librime native sync_user_data() to merge all peer snapshots into live userdb
        _ = RimeEngine.shared.syncUserData()

        // 4. Read freshly exported macOS *.userdb.txt snapshots (skipping peer / webdav dirs)
        var exportedDbs: [UserDbWireRecord] = []
        if let subdirs = try? fm.contentsOfDirectory(atPath: syncRoot) {
            for sub in subdirs where sub != "android_lan" && sub != "android_webdav" && !sub.hasPrefix("peer_") && !sub.hasPrefix("webdav_") {
                let subPath = (syncRoot as NSString).appendingPathComponent(sub)
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: subPath, isDirectory: &isDir), isDir.boolValue else { continue }
                guard let files = try? fm.contentsOfDirectory(atPath: subPath) else { continue }
                for file in files where file.hasSuffix(".userdb.txt") {
                    let baseName = String(file.dropLast(".userdb.txt".count))
                    guard allowedNames.contains(baseName) else { continue }
                    let fullPath = (subPath as NSString).appendingPathComponent(file)
                    if let content = try? String(contentsOfFile: fullPath, encoding: .utf8),
                       content.hasPrefix("# Rime user dictionary") {
                        exportedDbs.append(UserDbWireRecord(name: baseName, snapshot: content))
                    }
                }
            }
        }

        // 5. N-device typing statistics merge (G-Counter per deviceId)
        if let extraPeers = incoming.peer_typing_stats {
            for (extraId, statsText) in extraPeers where extraId != localId && !extraId.isEmpty {
                _ = TypingStatsManager.shared.syncWithPeer(deviceId: extraId, incomingText: statsText)
            }
        }
        let (macTypingStatsText, otherPeersStats) = TypingStatsManager.shared.syncWithPeer(
            deviceId: peerId,
            incomingText: incoming.typing_stats
        )

        // 6. Sync Online ASR & AI Polish config (root hub is authoritative; follower adopts hub)
        let (syncedAI, reportedHubId, reportedHubName): (SyncedAIConfig, String?, String?) = DispatchQueue.main.sync {
            let p = ZIMEPreferences.shared
            let adoptsHub = incomingIsHub && effectiveRole == .follower
            if let inc = incoming.ai_config {
                inc.apply(to: p, overwriteExisting: adoptsHub)
            } else if adoptsHub {
                p.syncAsrCompatibility = nil
            }
            let cfg = SyncedAIConfig(
                asr_enabled: p.onlineAsrEnabled,
                asr_base_url: p.onlineAsrBaseURL,
                asr_api_key: p.onlineAsrApiKey,
                asr_model: p.onlineAsrModel,
                ai_enabled: p.aiPolishEnabled,
                ai_base_url: p.aiApiBaseURL,
                ai_api_key: p.aiApiKey,
                ai_model: p.aiModel,
                ai_style: p.aiPolishStyle
            )
            let hId = effectiveRole == .hub ? localId : effectiveHubId
            let hName = effectiveRole == .hub ? localName : effectiveHubName
            return (cfg, hId, hName)
        }

        let exportedAndroidBuiltins = currentEnabled.compactMap { CellDictionaryManager.androidId(fromMacId: $0) }
        let hubFollowers: [SyncFollower]? = effectiveRole == .hub ? DispatchQueue.main.sync { ZIMEPreferences.shared.followerList() } : nil
        let hubKicked: [String] = DispatchQueue.main.sync { ZIMEPreferences.shared.syncKickedDevices }
        let hubRoleChangedAt = DispatchQueue.main.sync { ZIMEPreferences.shared.syncRoleChangedAt }
        let responseDictionary: SyncDictionary? = effectiveRole == .hub ? SyncDictionaryStore.capture(userDir: userDir, sharedDataDir: AppPaths.sharedDataDir) : nil
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let timeStr = formatter.string(from: Date())
        let peerDisplay = peerName
        DispatchQueue.main.async {
            let note = appliedDictionary ? " · 已按主节点覆盖词库" : ""
            self.lastUserDbSyncText = "已同步（\(timeStr) · 来自 \(peerDisplay) · \(exportedDbs.count) 记忆库 / \(localPhrases.count) 短语\(note)）"
        }

        let muted = DispatchQueue.main.sync { MeshAccess.shared.muted.contains(localId) }
        let resp = UserDbSyncPayload(
            voice_memory: muted ? nil : VoiceMemory.live.wire,
            device_id: localId,
            device_name: localName,
            platform: "macos",
            is_hub: effectiveRole == .hub,
            hub_device_id: reportedHubId,
            hub_device_name: reportedHubName,
            databases: muted ? [] : exportedDbs,
            phrases: muted ? [] : localPhrases,
            enabled_builtin_cells: muted ? nil : exportedAndroidBuiltins,
            custom_cells: nil,
            typing_stats: muted ? nil : macTypingStatsText,
            peer_typing_stats: muted ? nil : otherPeersStats.isEmpty ? nil : otherPeersStats,
            ai_config: muted ? nil : syncedAI,
            role_changed_at: effectiveRole == .hub ? hubRoleChangedAt : (incomingIsHub ? incomingChangedAt : snapshot.roleChangedAt),
            dictionary: muted ? nil : responseDictionary,
            followers: hubFollowers,
            kicked_devices: effectiveRole == .hub ? hubKicked : (incoming.kicked_devices ?? [])
        )
        guard let data = try? JSONEncoder().encode(resp) else {
            return (500, Data("{\"error\":\"encode failed\"}".utf8))
        }
        return (200, data)
    }
}
