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
}

private struct UserDbSyncPayload: Codable {
    let device_id: String?
    let device_name: String?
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
}

public final class ClipboardSyncManager: ObservableObject {
    public static let shared = ClipboardSyncManager()

    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var statusText: String = "未启动"
    @Published public private(set) var lastUserDbSyncText: String = "尚未同步"

    private var server: ClipboardSyncServer?
    private let storage = SystemClipboardStorage()
    private let userDbSyncLock = NSLock()

    private init() {}

    public func applyPreferences() {
        let prefs = ZIMEPreferences.shared
        if !prefs.clipboardSyncEnabled {
            stop()
            return
        }
        start(
            port: UInt16(clamping: prefs.clipboardSyncPort),
            pairingCode: prefs.clipboardPairingCode,
            allowSend: prefs.clipboardAllowSend,
            allowReceive: prefs.clipboardAllowReceive
        )
    }

    public func start(port: UInt16, pairingCode: String, allowSend: Bool, allowReceive: Bool) {
        stop()
        let config = ClipboardSyncServer.Config(
            port: port,
            pairingCode: pairingCode,
            allowSendToPhone: allowSend,
            allowReceiveFromPhone: allowReceive,
            bindLocalhostOnly: false
        )
        let srv = ClipboardSyncServer(storage: storage, config: config)
        srv.onStatusChanged = { [weak self] running, msg in
            self?.isRunning = running
            self?.statusText = msg
        }
        srv.onUserDbSync = { [weak self] body in
            guard let self else { return (500, Data("{\"error\":\"unavailable\"}".utf8)) }
            return self.handleUserDbSync(requestBody: body)
        }
        do {
            try srv.start()
            self.server = srv
        } catch {
            self.isRunning = false
            self.statusText = "启动失败：\(error.localizedDescription)"
        }
    }

    public func stop() {
        server?.stop()
        server = nil
        isRunning = false
        statusText = "未启动"
    }

    public var serverURLDisplay: String {
        let ip = ClipboardSyncServer.localLANAddress() ?? "127.0.0.1"
        return "http://\(ip):\(ZIMEPreferences.shared.clipboardSyncPort)"
    }

    // MARK: - Bidirectional LAN UserDB & Custom Phrase Merge

    private func handleUserDbSync(requestBody: Data) -> (Int, Data) {
        userDbSyncLock.lock()
        defer { userDbSyncLock.unlock() }

        let incoming: UserDbSyncPayload
        if requestBody.isEmpty {
            incoming = UserDbSyncPayload(
                device_id: nil, device_name: nil, is_hub: nil, hub_device_id: nil, hub_device_name: nil,
                databases: [], phrases: [], enabled_builtin_cells: nil, custom_cells: nil,
                typing_stats: nil, peer_typing_stats: nil, ai_config: nil
            )
        } else if let decoded = try? JSONDecoder().decode(UserDbSyncPayload.self, from: requestBody) {
            incoming = decoded
        } else {
            return (400, Data("{\"error\":\"invalid payload\"}".utf8))
        }

        let (localId, localName, localRole): (String, String, SyncDeviceRole) = DispatchQueue.main.sync {
            let p = ZIMEPreferences.shared
            return (p.syncDeviceId, p.syncDeviceName, p.syncDeviceRole)
        }
        let rawPeerId = (incoming.device_id ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let peerId = rawPeerId.isEmpty ? "android-default" : rawPeerId
        let safePeerId = peerId.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "_", options: .regularExpression)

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

        // 2. Merge custom phrases (union by Code + Text)
        var localPhrases = CustomPhraseStore.load(userDataDir: userDir)
        var seen = Set(localPhrases.map { "\($0.Code)\t\($0.Text)" })
        var addedPhrases = 0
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

        // 2.5. Merge enabled built-in & custom cell dictionaries
        var cellListChanged = false
        var currentEnabled = DispatchQueue.main.sync { ZIMEPreferences.shared.enabledCellDictionaries }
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

        // 6. Sync Online ASR & AI Polish config (Hub is authoritative; Follower adopts Hub)
        let (syncedAI, reportedHubId, reportedHubName): (SyncedAIConfig, String?, String?) = DispatchQueue.main.sync {
            let p = ZIMEPreferences.shared
            if incoming.is_hub == true && localRole == .follower {
                if let hubName = incoming.hub_device_name ?? incoming.device_name, !hubName.isEmpty {
                    p.syncLastHubName = hubName
                }
                if let inc = incoming.ai_config {
                    if !inc.asr_api_key.isEmpty {
                        p.onlineAsrBaseURL = inc.asr_base_url
                        p.onlineAsrApiKey = inc.asr_api_key
                        p.onlineAsrModel = inc.asr_model
                        p.onlineAsrEnabled = inc.asr_enabled
                    }
                    if !inc.ai_api_key.isEmpty {
                        p.aiApiBaseURL = inc.ai_base_url
                        p.aiApiKey = inc.ai_api_key
                        p.aiModel = inc.ai_model
                        p.aiPolishStyle = inc.ai_style
                        p.aiPolishEnabled = inc.ai_enabled
                    }
                }
            } else if let inc = incoming.ai_config {
                // Local is Hub (or neither is Hub): only fill empty local keys, never overwrite Hub's config
                if p.onlineAsrApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !inc.asr_api_key.isEmpty {
                    p.onlineAsrBaseURL = inc.asr_base_url
                    p.onlineAsrApiKey = inc.asr_api_key
                    p.onlineAsrModel = inc.asr_model
                    p.onlineAsrEnabled = inc.asr_enabled
                }
                if p.aiApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !inc.ai_api_key.isEmpty {
                    p.aiApiBaseURL = inc.ai_base_url
                    p.aiApiKey = inc.ai_api_key
                    p.aiModel = inc.ai_model
                    p.aiPolishStyle = inc.ai_style
                    p.aiPolishEnabled = inc.ai_enabled
                }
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
            let hId = (localRole == .hub) ? localId : incoming.hub_device_id
            let hName = (localRole == .hub) ? localName : (p.syncLastHubName.isEmpty ? nil : p.syncLastHubName)
            return (cfg, hId, hName)
        }

        let exportedAndroidBuiltins = currentEnabled.compactMap { CellDictionaryManager.androidId(fromMacId: $0) }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let timeStr = formatter.string(from: Date())
        let peerDisplay = (incoming.device_name?.isEmpty == false ? incoming.device_name! : peerId)
        DispatchQueue.main.async {
            self.lastUserDbSyncText = "已同步（\(timeStr) · 来自 \(peerDisplay) · \(exportedDbs.count) 记忆库 / \(localPhrases.count) 短语）"
        }

        let resp = UserDbSyncPayload(
            device_id: localId,
            device_name: localName,
            is_hub: localRole == .hub,
            hub_device_id: reportedHubId,
            hub_device_name: reportedHubName,
            databases: exportedDbs,
            phrases: localPhrases,
            enabled_builtin_cells: exportedAndroidBuiltins,
            custom_cells: nil,
            typing_stats: macTypingStatsText,
            peer_typing_stats: otherPeersStats.isEmpty ? nil : otherPeersStats,
            ai_config: syncedAI
        )
        guard let data = try? JSONEncoder().encode(resp) else {
            return (500, Data("{\"error\":\"encode failed\"}".utf8))
        }
        return (200, data)
    }
}
