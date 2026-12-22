import Foundation
import ZIMECore

private struct WebDAVSyncDbRecord: Codable {
    let name: String
    let snapshot: String
}

private struct WebDAVSyncSnapshot: Codable {
    let device_id: String?
    let device_name: String?
    let platform: String?
    let databases: [WebDAVSyncDbRecord]
    let phrases: [ZIMEBackupPhrase]
    let enabled_builtin_cells: [String]?
    let typing_stats: String?
    let updated_at: Int64?
}

private struct WebDAVHubConfig: Codable {
    let hub_device_id: String
    let hub_device_name: String
    let config_rev: Int
    let updated_at: Int64
    let enabled_builtin_cells: [String]
    let ai_config: SyncedAIConfig
}

/// macOS 端 WebDAV 跨网络云同步管理器（兼容坚果云 / Nextcloud / 群晖 / Alist）：
/// - N 端同步协议 v2：
///   - `sync/devices/<device_id>.json`：每台设备只写自己的独立快照（userdb + 短语 + 纯本机输入统计），绝不互相覆盖；
///   - `sync/hub_config.json`：仅「根服务器（主节点）」发布全局权威配置（在线语音 ASR / AI 润色 / 细胞词库列表），跟随节点自动采纳；
///   - 兼容读取旧版 `sync/android_snapshot.json`；
/// - 也支持将跨端 JSON 备份上传到 `{server}/{folder}/backups/`，与安卓端 WebDAV 备份列表互通。
public final class WebDAVSyncManager: ObservableObject {
    public static let shared = WebDAVSyncManager()

    @Published public private(set) var isSyncing: Bool = false
    @Published public private(set) var statusText: String = "未同步"
    @Published public private(set) var lastSyncSuccess: Bool? = nil

    private let syncQueue = DispatchQueue(label: "com.ziven.zime.webdav", qos: .utility)
    private var autoTimer: Timer?
    private var etagCache: [String: String] = [:]

    private enum DownloadResult {
        case notFound
        case notModified
        case ok(Data, etag: String?)
    }

    private init() {
        scheduleAutoSyncIfEnabled()
    }

    public func scheduleAutoSyncIfEnabled() {
        DispatchQueue.main.async { [self] in
            self.autoTimer?.invalidate()
            self.autoTimer = nil
            guard ZIMEPreferences.shared.webdavEnabled else { return }
            self.autoTimer = Timer.scheduledTimer(withTimeInterval: 30 * 60, repeats: true) { [weak self] _ in
                self?.syncNow(silent: true)
            }
        }
    }

    // MARK: - Test Connection

    public func testConnection(completion: ((Bool, String) -> Void)? = nil) {
        let cfg = currentConfig()
        guard cfg.isValid else {
            let msg = "请先填写完整的 WebDAV 地址、账号与密码"
            updateStatus(msg, ok: false)
            completion?(false, msg)
            return
        }
        setSyncing(true, message: "正在测试 WebDAV 连接...")
        syncQueue.async {
            do {
                try self.ensureDirectory(cfg: cfg, relativeDir: "")
                let msg = "连接成功（\(cfg.folder) 目录可读写）"
                self.setSyncing(false, message: msg, ok: true)
                completion?(true, msg)
            } catch {
                let msg = "连接失败：\(error.localizedDescription)"
                self.setSyncing(false, message: msg, ok: false)
                completion?(false, msg)
            }
        }
    }

    // MARK: - N-Device Bidirectional Merge Sync (Hub Config + Per-Device Snapshots)

    public func syncNow(silent: Bool = false, completion: ((Bool, String) -> Void)? = nil) {
        let cfg = currentConfig()
        guard cfg.isValid else {
            let msg = "请先填写 WebDAV 服务器地址、账号与密码"
            if !silent { updateStatus(msg, ok: false) }
            completion?(false, msg)
            return
        }
        if isSyncing {
            completion?(false, "WebDAV 同步正在进行中")
            return
        }
        if !silent { setSyncing(true, message: "正在通过 WebDAV 合并多端记忆与统计...") }

        syncQueue.async {
            do {
                try self.ensureDirectory(cfg: cfg, relativeDir: "")
                try self.ensureDirectory(cfg: cfg, relativeDir: "sync/")
                try self.ensureDirectory(cfg: cfg, relativeDir: "sync/devices/")

                let (localId, localName, localRole): (String, String, SyncDeviceRole) = DispatchQueue.main.sync {
                    let p = ZIMEPreferences.shared
                    return (p.syncDeviceId, p.syncDeviceName, p.syncDeviceRole)
                }

                let userDir = AppPaths.userDataDir
                let fm = FileManager.default
                let syncRoot = (userDir as NSString).appendingPathComponent("sync")
                let allowedNames: Set<String> = ["rime_ice", "wubi86", "zime_cangjie", "zime_quick"]

                var localPhrases = CustomPhraseStore.load(userDataDir: userDir)
                var seenPhrases = Set(localPhrases.map { "\($0.Code)\t\($0.Text)" })
                var phrasesChanged = false
                var mergedPeerCount = 0

                func mergeSnapshot(_ remote: WebDAVSyncSnapshot, fallbackPeerId: String) {
                    let rawPeerId = (remote.device_id ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let peerId = rawPeerId.isEmpty ? fallbackPeerId : rawPeerId
                    if peerId == localId { return }

                    let safePeerId = peerId.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "_", options: .regularExpression)
                    let peerDir = (syncRoot as NSString).appendingPathComponent("webdav_\(safePeerId)")
                    try? fm.createDirectory(atPath: peerDir, withIntermediateDirectories: true)

                    for record in remote.databases {
                        let localName = (record.name == "zime") ? "rime_ice" : record.name
                        guard allowedNames.contains(localName),
                              record.snapshot.hasPrefix("# Rime user dictionary") else { continue }
                        let normalized = record.snapshot
                            .replacingOccurrences(of: "#@/db_name\tzime\n", with: "#@/db_name\trime_ice\n")
                            .replacingOccurrences(of: "#@/db_name\tzime.userdb\n", with: "#@/db_name\trime_ice\n")
                        let dest = (peerDir as NSString).appendingPathComponent("\(localName).userdb.txt")
                        try? normalized.write(toFile: dest, atomically: true, encoding: .utf8)
                    }

                    for p in remote.phrases {
                        let key = "\(p.Code)\t\(p.Text)"
                        if CustomPhraseStore.isValidCode(p.Code), !p.Text.isEmpty, !seenPhrases.contains(key) {
                            seenPhrases.insert(key)
                            localPhrases.append(p)
                            phrasesChanged = true
                        }
                    }

                    if let peerStats = remote.typing_stats, !peerStats.isEmpty {
                        _ = TypingStatsManager.shared.syncWithPeer(deviceId: peerId, incomingText: peerStats)
                    }
                    mergedPeerCount += 1
                }

                // 1. Pull all other devices' snapshots from sync/devices/*.json (with ETag 304 skip + E2EE/Gzip decode)
                let deviceFiles = (try? self.listJsonFiles(cfg: cfg, relativeDir: "sync/devices/")) ?? []
                var skippedUnchanged = 0
                for fileName in deviceFiles {
                    if fileName == "\(localId).json" { continue }
                    let relPath = "sync/devices/\(fileName)"
                    switch try self.downloadConditional(cfg: cfg, relativePath: relPath) {
                    case .notModified:
                        skippedUnchanged += 1
                    case .notFound:
                        continue
                    case .ok(let rawData, let etag):
                        let decodedJson = try SyncEnvelope.decode(rawData, passphrase: cfg.passphrase)
                        if let remote = try? JSONDecoder().decode(WebDAVSyncSnapshot.self, from: decodedJson) {
                            let fallbackId = String(fileName.dropLast(".json".count))
                            mergeSnapshot(remote, fallbackPeerId: fallbackId)
                            if let etag, !etag.isEmpty { self.etagCache[relPath] = etag }
                        }
                    }
                }

                // Backward-compatible fallback to legacy sync/android_snapshot.json
                if mergedPeerCount == 0 && skippedUnchanged == 0,
                   case .ok(let legacyRaw, _) = try self.downloadConditional(cfg: cfg, relativePath: "sync/android_snapshot.json") {
                    let decodedLegacy = try SyncEnvelope.decode(legacyRaw, passphrase: cfg.passphrase)
                    if let legacy = try? JSONDecoder().decode(WebDAVSyncSnapshot.self, from: decodedLegacy) {
                        mergeSnapshot(legacy, fallbackPeerId: "legacy-android")
                    }
                }

                if phrasesChanged {
                    try? CustomPhraseStore.save(localPhrases, userDataDir: userDir)
                }

                // 2. Hub Config synchronization (sync/hub_config.json)
                var hubSyncedNote = ""
                if localRole == .follower {
                    let hubPath = "sync/hub_config.json"
                    if case .ok(let hubRaw, let hubEtag) = try self.downloadConditional(cfg: cfg, relativePath: hubPath) {
                        let hubJson = try SyncEnvelope.decode(hubRaw, passphrase: cfg.passphrase)
                        if let hubCfg = try? JSONDecoder().decode(WebDAVHubConfig.self, from: hubJson) {
                            var cellsChanged = false
                            var nextEnabled: [String] = []
                            DispatchQueue.main.sync {
                                let p = ZIMEPreferences.shared
                                p.syncLastHubName = hubCfg.hub_device_name
                                let inc = hubCfg.ai_config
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
                                let mapped = hubCfg.enabled_builtin_cells.compactMap { CellDictionaryManager.macId(fromAndroidId: $0) }
                                let customOnly = p.enabledCellDictionaries.filter { !$0.hasPrefix("builtin_") }
                                nextEnabled = Array(NSOrderedSet(array: mapped + customOnly)) as? [String] ?? p.enabledCellDictionaries
                                if nextEnabled != p.enabledCellDictionaries {
                                    p.enabledCellDictionaries = nextEnabled
                                    cellsChanged = true
                                }
                            }
                            if cellsChanged {
                                try? CellDictionaryManager.applyEnabledDictionaries(
                                    enabledIds: nextEnabled,
                                    sharedDataDir: AppPaths.sharedDataDir,
                                    userDataDir: userDir
                                )
                                RimeEngine.shared.redeploy()
                            }
                            if let hubEtag, !hubEtag.isEmpty { self.etagCache[hubPath] = hubEtag }
                            hubSyncedNote = " · 已跟随主节点「\(hubCfg.hub_device_name)」"
                        }
                    }
                } else {
                    // Local is Primary Hub: publish authoritative hub_config.json (Gzip + optional E2EE)
                    let hubConfig: WebDAVHubConfig = DispatchQueue.main.sync {
                        let p = ZIMEPreferences.shared
                        p.syncConfigRevision += 1
                        let builtins = p.enabledCellDictionaries.compactMap { CellDictionaryManager.androidId(fromMacId: $0) }
                        let ai = SyncedAIConfig(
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
                        return WebDAVHubConfig(
                            hub_device_id: localId,
                            hub_device_name: localName,
                            config_rev: p.syncConfigRevision,
                            updated_at: Int64(Date().timeIntervalSince1970 * 1000),
                            enabled_builtin_cells: builtins,
                            ai_config: ai
                        )
                    }
                    let hubBytes = try SyncEnvelope.encode(try JSONEncoder().encode(hubConfig), passphrase: cfg.passphrase)
                    let ct = cfg.passphrase.isEmpty ? "application/octet-stream" : "application/octet-stream"
                    try self.upload(cfg: cfg, relativePath: "sync/hub_config.json", data: hubBytes, contentType: ct)
                    hubSyncedNote = " · 主节点配置已发布"
                }

                // 3. Native librime merge & export
                _ = RimeEngine.shared.syncUserData()

                // 4. Collect freshly exported Mac userdb snapshots (skipping peer / webdav dirs)
                var exportedDbs: [WebDAVSyncDbRecord] = []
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
                                exportedDbs.append(WebDAVSyncDbRecord(name: baseName, snapshot: content))
                            }
                        }
                    }
                }

                let currentEnabled = DispatchQueue.main.sync { ZIMEPreferences.shared.enabledCellDictionaries }
                let androidBuiltins = currentEnabled.compactMap { CellDictionaryManager.androidId(fromMacId: $0) }
                let macStatsText = TypingStatsManager.shared.syncWithPeer(deviceId: "", incomingText: nil).localText

                let selfSnapshot = WebDAVSyncSnapshot(
                    device_id: localId,
                    device_name: localName,
                    platform: "macos",
                    databases: exportedDbs,
                    phrases: localPhrases,
                    enabled_builtin_cells: androidBuiltins,
                    typing_stats: macStatsText,
                    updated_at: Int64(Date().timeIntervalSince1970 * 1000)
                )
                let rawPayload = try JSONEncoder().encode(selfSnapshot)
                let encodedPayload = try SyncEnvelope.encode(rawPayload, passphrase: cfg.passphrase)
                try self.upload(cfg: cfg, relativePath: "sync/devices/\(localId).json", data: encodedPayload, contentType: "application/octet-stream")

                let df = DateFormatter()
                df.dateFormat = "HH:mm:ss"
                let timeStr = df.string(from: Date())
                let peerNote: String
                if mergedPeerCount > 0 && skippedUnchanged > 0 {
                    peerNote = "合并 \(mergedPeerCount) 台 / 跳过 \(skippedUnchanged) 台未变更"
                } else if mergedPeerCount > 0 {
                    peerNote = "已合并 \(mergedPeerCount) 台设备"
                } else if skippedUnchanged > 0 {
                    peerNote = "\(skippedUnchanged) 台设备无变更（304）"
                } else {
                    peerNote = "已上传本机快照"
                }
                let secTag = cfg.passphrase.isEmpty ? "Gzip" : "E2EE+Gzip"
                let msg = "WebDAV 同步完成（\(timeStr) · \(peerNote) · \(secTag)\(hubSyncedNote)）"
                self.setSyncing(false, message: msg, ok: true)
                completion?(true, msg)
            } catch {
                let msg = "WebDAV 同步失败：\(error.localizedDescription)"
                self.setSyncing(false, message: msg, ok: false)
                completion?(false, msg)
            }
        }
    }

    // MARK: - Upload Portable Backup (Interoperable with Android WebDavBackup)

    public func uploadPortableBackup() {
        let cfg = currentConfig()
        guard cfg.isValid else {
            updateStatus("请先填写 WebDAV 配置", ok: false)
            return
        }
        setSyncing(true, message: "正在上传跨端备份到 WebDAV...")
        syncQueue.async {
            do {
                try self.ensureDirectory(cfg: cfg, relativeDir: "")
                try self.ensureDirectory(cfg: cfg, relativeDir: "backups/")
                let data = try DispatchQueue.main.sync {
                    try PortableBackupManager.exportJSONData(prefs: ZIMEPreferences.shared, userDataDir: AppPaths.userDataDir)
                }
                let df = DateFormatter()
                df.dateFormat = "yyyy-MM-dd-HHmmss"
                let name = "ZIME-macOS-\(df.string(from: Date())).json"
                try self.upload(cfg: cfg, relativePath: "backups/\(name)", data: data, contentType: "application/json; charset=utf-8")
                self.setSyncing(false, message: "已上传备份「\(name)」", ok: true)
            } catch {
                self.setSyncing(false, message: "上传备份失败：\(error.localizedDescription)", ok: false)
            }
        }
    }

    // MARK: - Minimal WebDAV HTTP Helpers

    private struct Config {
        let url: String
        let user: String
        let password: String
        let folder: String
        let passphrase: String

        var isValid: Bool {
            (url.hasPrefix("http://") || url.hasPrefix("https://")) && !user.isEmpty && !password.isEmpty
        }

        func resolve(_ relative: String) -> URL? {
            let root = url.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let segs = (folder.split(separator: "/") + relative.split(separator: "/"))
                .map { String($0) }
                .filter { !$0.isEmpty }
                .compactMap { $0.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) }
            let isDir = relative.isEmpty || relative.hasSuffix("/")
            let full = root + "/" + segs.joined(separator: "/") + (isDir ? "/" : "")
            return URL(string: full)
        }

        var authHeader: String {
            let raw = "\(user):\(password)"
            return "Basic " + Data(raw.utf8).base64EncodedString()
        }
    }

    private func currentConfig() -> Config {
        DispatchQueue.main.sync {
            let p = ZIMEPreferences.shared
            return Config(
                url: p.webdavURL.trimmingCharacters(in: .whitespacesAndNewlines),
                user: p.webdavUser.trimmingCharacters(in: .whitespacesAndNewlines),
                password: p.webdavPassword.trimmingCharacters(in: .whitespacesAndNewlines),
                folder: p.webdavFolder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "ZIME" : p.webdavFolder.trimmingCharacters(in: .whitespacesAndNewlines),
                passphrase: p.webdavPassphrase.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }
    }

    private func ensureDirectory(cfg: Config, relativeDir: String) throws {
        guard let url = cfg.resolve(relativeDir) else {
            throw davError("WebDAV 地址格式无效")
        }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "MKCOL"
        req.setValue(cfg.authHeader, forHTTPHeaderField: "Authorization")
        let (_, status) = try performSync(req)
        // 201 Created, 405 Method Not Allowed (already exists on Nutstore/Nextcloud), 301/200 OK
        if status == 200 || status == 201 || status == 204 || status == 301 || status == 405 {
            return
        }
        throw davError(statusMessage(status))
    }

    private func listJsonFiles(cfg: Config, relativeDir: String) throws -> [String] {
        guard let url = cfg.resolve(relativeDir) else {
            throw davError("WebDAV 地址格式无效")
        }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "PROPFIND"
        req.setValue(cfg.authHeader, forHTTPHeaderField: "Authorization")
        req.setValue("1", forHTTPHeaderField: "Depth")
        req.setValue("application/xml; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.httpBody = Data("""
        <?xml version="1.0" encoding="utf-8"?>
        <d:propfind xmlns:d="DAV:"><d:prop><d:resourcetype/></d:prop></d:propfind>
        """.utf8)
        let (data, status) = try performSync(req)
        if status == 404 { return [] }
        guard (200...299).contains(status) else {
            throw davError(statusMessage(status))
        }
        guard let xml = String(data: data, encoding: .utf8) else { return [] }
        let pattern = "<(?:[A-Za-z0-9_]+:)?href[^>]*>([^<]+)</(?:[A-Za-z0-9_]+:)?href>"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        let nsRange = NSRange(xml.startIndex..<xml.endIndex, in: xml)
        var results: [String] = []
        var seen = Set<String>()
        for match in regex.matches(in: xml, range: nsRange) {
            guard match.numberOfRanges > 1, let r = Range(match.range(at: 1), in: xml) else { continue }
            let rawHref = String(xml[r]).trimmingCharacters(in: .whitespacesAndNewlines)
            let decoded = rawHref.removingPercentEncoding ?? rawHref
            let trimmed = decoded.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            guard let lastSeg = trimmed.split(separator: "/").last else { continue }
            let name = String(lastSeg)
            if name.hasSuffix(".json") && !seen.contains(name) {
                seen.insert(name)
                results.append(name)
            }
        }
        return results
    }

    private func downloadConditional(cfg: Config, relativePath: String) throws -> DownloadResult {
        guard let url = cfg.resolve(relativePath) else {
            throw davError("WebDAV 地址格式无效")
        }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "GET"
        req.setValue(cfg.authHeader, forHTTPHeaderField: "Authorization")
        if let cachedEtag = etagCache[relativePath], !cachedEtag.isEmpty {
            req.setValue(cachedEtag, forHTTPHeaderField: "If-None-Match")
        }
        let (data, status, etag) = try performSyncWithHeaders(req)
        if status == 304 { return .notModified }
        if status == 404 { return .notFound }
        guard (200...299).contains(status) else {
            throw davError(statusMessage(status))
        }
        return .ok(data, etag: etag)
    }

    private func upload(cfg: Config, relativePath: String, data: Data, contentType: String) throws {
        guard let url = cfg.resolve(relativePath) else {
            throw davError("WebDAV 地址格式无效")
        }
        var req = URLRequest(url: url, timeoutInterval: 25)
        req.httpMethod = "PUT"
        req.setValue(cfg.authHeader, forHTTPHeaderField: "Authorization")
        req.setValue(contentType, forHTTPHeaderField: "Content-Type")
        req.httpBody = data
        let (_, status) = try performSync(req)
        guard (200...299).contains(status) else {
            throw davError(statusMessage(status))
        }
    }

    private func performSync(_ request: URLRequest) throws -> (Data, Int) {
        let (data, status, _) = try performSyncWithHeaders(request)
        return (data, status)
    }

    private func performSyncWithHeaders(_ request: URLRequest) throws -> (Data, Int, String?) {
        let sem = DispatchSemaphore(value: 0)
        var outData = Data()
        var outStatus = 0
        var outEtag: String? = nil
        var outErr: Error?
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let data { outData = data }
            if let http = response as? HTTPURLResponse {
                outStatus = http.statusCode
                outEtag = http.value(forHTTPHeaderField: "ETag")
            }
            outErr = error
            sem.signal()
        }.resume()
        sem.wait()
        if let outErr { throw outErr }
        return (outData, outStatus, outEtag)
    }

    private func statusMessage(_ status: Int) -> String {
        switch status {
        case 401: return "账号或应用密码不对（坚果云需使用第三方应用密码，非登录密码）"
        case 403: return "无权访问该 WebDAV 目录 (403)"
        case 404: return "地址不存在，请检查服务器 URL (404)"
        case 503: return "请求过于频繁被限流，请稍后再试 (503)"
        default: return "服务器返回 HTTP \(status)"
        }
    }

    private func davError(_ msg: String) -> NSError {
        NSError(domain: "ZIME.WebDAV", code: -1, userInfo: [NSLocalizedDescriptionKey: msg])
    }

    private func updateStatus(_ msg: String, ok: Bool?) {
        DispatchQueue.main.async {
            self.statusText = msg
            self.lastSyncSuccess = ok
        }
    }

    private func setSyncing(_ syncing: Bool, message: String, ok: Bool? = nil) {
        DispatchQueue.main.async {
            self.isSyncing = syncing
            self.statusText = message
            if let ok { self.lastSyncSuccess = ok }
        }
    }
}
