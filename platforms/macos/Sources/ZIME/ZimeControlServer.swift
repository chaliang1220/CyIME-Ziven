import Darwin
import Foundation
import ZIMECore

/// 本地控制接口，仅供 ZIMEHub.app 等本机控制面板调用。
/// 监听 127.0.0.1 的临时端口，把端口与访问令牌写入
/// `~/Library/ZIME/control_endpoint.json`（0600）。常驻后台服务
/// （LocalSend、WebDAV 定时同步、Rime 引擎）只由 ZIME.app 独占运行。
public final class ZimeControlServer {
    public static let shared = ZimeControlServer()

    private let queue = DispatchQueue(label: "com.ziven.zime.control", qos: .utility)
    private var listenFD: Int32 = -1
    private var acceptSource: DispatchSourceRead?
    private let lock = NSLock()
    private var clientFDs = Set<Int32>()
    private var token = ""
    private var boundPort: UInt16 = 0

    public var endpointPath: String {
        (AppPaths.userDataDir as NSString).appendingPathComponent("control_endpoint.json")
    }

    private init() {}

    public func start() {
        lock.lock()
        defer { lock.unlock() }
        guard listenFD < 0 else { return }

        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return }
        var one: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = 0
        addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
        let bindResult = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0, listen(fd, 16) == 0 else {
            close(fd)
            return
        }

        var actual = sockaddr_in()
        var len = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &actual) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                getsockname(fd, $0, &len)
            }
        }
        boundPort = UInt16(bigEndian: actual.sin_port)
        token = (UUID().uuidString + UUID().uuidString)
            .replacingOccurrences(of: "-", with: "")
            .lowercased()
        listenFD = fd

        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        source.setEventHandler { [weak self] in self?.acceptLoop() }
        source.setCancelHandler { close(fd) }
        source.resume()
        acceptSource = source

        writeEndpointFile()
        appendControlLog("控制接口已启动：127.0.0.1:\(boundPort)")
    }

    public func stop() {
        lock.lock()
        let source = acceptSource
        acceptSource = nil
        listenFD = -1
        let clients = Array(clientFDs)
        clientFDs.removeAll()
        lock.unlock()
        source?.cancel()
        for fd in clients { close(fd) }
        try? FileManager.default.removeItem(atPath: endpointPath)
    }

    private func writeEndpointFile() {
        let payload: [String: Any] = [
            "version": 1,
            "port": Int(boundPort),
            "token": token,
            "pid": Int(getpid()),
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload) else { return }
        let dir = AppPaths.userDataDir
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let tmp = (dir as NSString).appendingPathComponent("control_endpoint.json.tmp")
        let fm = FileManager.default
        fm.createFile(
            atPath: tmp,
            contents: data,
            attributes: [.posixPermissions: NSNumber(value: 0o600)]
        )
        chmod(tmp, 0o600)
        let dest = endpointPath
        if rename(tmp, dest) != 0 {
            try? data.write(to: URL(fileURLWithPath: dest))
            chmod(dest, 0o600)
        }
    }

    private func acceptLoop() {
        while true {
            let client = accept(listenFD, nil, nil)
            if client < 0 { break }
            var one: Int32 = 1
            setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))
            lock.lock()
            clientFDs.insert(client)
            lock.unlock()
            DispatchQueue.global(qos: .utility).async { [weak self] in self?.readLoop(client) }
        }
    }

    private func readLoop(_ fd: Int32) {
        defer {
            lock.lock()
            clientFDs.remove(fd)
            lock.unlock()
            close(fd)
        }
        var buffer = Data()
        var chunk = [UInt8](repeating: 0, count: 8192)
        while true {
            let n = chunk.withUnsafeMutableBytes { read(fd, $0.baseAddress, $0.count) }
            if n <= 0 { return }
            buffer.append(contentsOf: chunk[0..<n])
            while let newline = buffer.firstIndex(of: 0x0A) {
                let line = Data(buffer[buffer.startIndex..<newline])
                buffer = Data(buffer[(newline + 1)...])
                handleLine(line, fd: fd)
            }
        }
    }

    private func handleLine(_ line: Data, fd: Int32) {
        guard !line.isEmpty else { return }
        let response: [String: Any]
        if let request = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] {
            let supplied = (request["token"] as? String) ?? ""
            if supplied != token {
                response = ["ok": false, "error": "未授权的本地控制请求"]
            } else {
                response = handle(request)
            }
        } else {
            response = ["ok": false, "error": "无效的 JSON 请求"]
        }
        sendResponse(response, fd: fd)
    }

    private func sendResponse(_ response: [String: Any], fd: Int32) {
        guard var data = try? JSONSerialization.data(withJSONObject: response) else { return }
        data.append(0x0A)
        data.withUnsafeBytes { raw in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return }
            var offset = 0
            while offset < raw.count {
                let n = send(fd, base + offset, raw.count - offset, 0)
                if n <= 0 { break }
                offset += n
            }
        }
    }

    private func onMain<T>(_ block: () -> T) -> T {
        if Thread.isMainThread { return block() }
        return DispatchQueue.main.sync(execute: block)
    }

    private func waitForResult(_ start: (@escaping (Bool, String) -> Void) -> Void) -> [String: Any] {
        let sem = DispatchSemaphore(value: 0)
        var ok = false
        var message = ""
        start { success, text in
            ok = success
            message = text
            sem.signal()
        }
        if sem.wait(timeout: .now() + 310) == .timedOut {
            return ["ok": false, "error": "操作超时"]
        }
        return ["ok": true, "success": ok, "message": message]
    }

    private func handle(_ request: [String: Any]) -> [String: Any] {
        let op = (request["op"] as? String) ?? ""
        switch op {
        case "ping":
            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
            return [
                "ok": true,
                "owner": "ZIME.app",
                "version": version,
                "pid": Int(getpid()),
                "port": Int(boundPort),
            ]

        case "localsend.status":
            return onMain { ["ok": true, "status": Self.localSendStatus()] }

        case "sync.status":
            return onMain { ["ok": true, "status": Self.clipboardSyncStatus()] }

        case "sync.reload":
            return onMain {
                ZIMEPreferences.shared.reloadFromDefaults()
                ClipboardSyncManager.shared.applyPreferences()
                return ["ok": true, "status": Self.clipboardSyncStatus()]
            }

        case "sync.setRole":
            guard let rawRole = request["role"] as? String,
                  let role = SyncDeviceRole(rawValue: rawRole) else {
                return ["ok": false, "error": "role must be hub or follower"]
            }
            return onMain {
                let p = ZIMEPreferences.shared
                guard MeshAccess.shared.grants.isEmpty else {
                    return ["ok":false,"error":"请通过设备菜单移交管理权"]
                }
                p.setSyncRole(role)
                return ["ok": true, "status": Self.clipboardSyncStatus()]
            }

        case "voice.memory":
            guard let command = request["command"] as? [String:Any],
                  let operation = command["op"] as? String,
                  ["correct","toggle","status"].contains(operation) else { return ["ok":false,"error":"无效操作"] }
            let view = VoiceMemory.live.command(command)
            if let error = view["error"] { return ["ok":false,"error":error] }
            return ["ok":true,"memory":view]

        case "sync.mesh":
            return onMain {
                let p = ZIMEPreferences.shared
                guard let action = request["action"] as? String,
                      ClipboardSyncManager.shared.meshCommand(actor: p.syncDeviceId, action: action,
                        target: request["id"] as? String ?? "") != nil else {
                    return ["ok": false, "error": "操作未授权或设备需要重新配对"]
                }
                return ["ok":true,"status":Self.clipboardSyncStatus()]
            }

        case "sync.kickFollower":
            guard let id = request["id"] as? String, !id.isEmpty else {
                return ["ok": false, "error": "缺少从节点 id"]
            }
            return onMain {
                guard MeshAccess.shared.owner == nil, ZIMEPreferences.shared.syncDeviceRole == .hub else {
                    return ["ok": false, "error": "仅主节点可以移出设备"]
                }
                MeshAccess.shared.revoke(id)
                ClipboardSyncManager.shared.refreshAccess()
                ZIMEPreferences.shared.kickFollower(id: id)
                return ["ok": true, "status": Self.clipboardSyncStatus()]
            }

        case "sync.unkickFollower":
            guard let id = request["id"] as? String, !id.isEmpty else {
                return ["ok": false, "error": "缺少从节点 id"]
            }
            return onMain {
                ZIMEPreferences.shared.unkickFollower(id: id)
                return ["ok": true, "status": Self.clipboardSyncStatus()]
            }

        case "sync.clearKicked":
            return onMain {
                let p = ZIMEPreferences.shared
                if p.syncKicked { p.syncKicked = false }
                return ["ok": true, "status": Self.clipboardSyncStatus()]
            }

        case "localsend.start":
            onMain {
                ZIMEPreferences.shared.reloadFromDefaults()
                LocalSendService.shared.start()
            }
            return onMain { ["ok": true, "status": Self.localSendStatus()] }

        case "localsend.stop":
            onMain { LocalSendService.shared.stop() }
            return onMain { ["ok": true, "status": Self.localSendStatus()] }

        case "localsend.scan":
            onMain { LocalSendService.shared.scanNearby() }
            return ["ok": true]

        case "localsend.pair_approve":
            guard let requestId = request["requestId"] as? String, !requestId.isEmpty else {
                return ["ok": false, "error": "缺少 requestId"]
            }
            onMain { LocalSendService.shared.approvePairing(requestId: requestId) }
            return onMain { ["ok": true, "status": Self.localSendStatus()] }

        case "localsend.pair_reject":
            guard let requestId = request["requestId"] as? String, !requestId.isEmpty else {
                return ["ok": false, "error": "缺少 requestId"]
            }
            onMain { LocalSendService.shared.rejectPairing(requestId: requestId) }
            return onMain { ["ok": true, "status": Self.localSendStatus()] }

        case "localsend.send_text":
            guard let fingerprint = request["fingerprint"] as? String,
                  let text = request["text"] as? String else {
                return ["ok": false, "error": "缺少 fingerprint 或 text"]
            }
            let peer: LocalSendPeer? = onMain {
                LocalSendService.shared.peers.first { $0.fingerprint == fingerprint }
            }
            guard let target = peer else {
                return ["ok": false, "error": "未找到目标设备（可能已离线）"]
            }
            return waitForResult { done in
                LocalSendService.shared.sendText(text, to: target) { result in
                    switch result {
                    case .success(let message): done(true, message)
                    case .failure(let error): done(false, error.localizedDescription)
                    }
                }
            }

        case "localsend.send_file":
            guard let fingerprint = request["fingerprint"] as? String,
                  let path = request["path"] as? String else {
                return ["ok": false, "error": "缺少 fingerprint 或 path"]
            }
            let peer: LocalSendPeer? = onMain {
                LocalSendService.shared.peers.first { $0.fingerprint == fingerprint }
            }
            guard let target = peer else {
                return ["ok": false, "error": "未找到目标设备（可能已离线）"]
            }
            let url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
            guard FileManager.default.fileExists(atPath: url.path) else {
                return ["ok": false, "error": "文件不存在：\(url.path)"]
            }
            return waitForResult { done in
                LocalSendService.shared.sendFile(url: url, to: target) { result in
                    switch result {
                    case .success(let message): done(true, message)
                    case .failure(let error): done(false, error.localizedDescription)
                    }
                }
            }

        case "webdav.status":
            return onMain { ["ok": true, "status": Self.webDavStatus()] }

        case "webdav.reload":
            onMain {
                ZIMEPreferences.shared.reloadFromDefaults()
                WebDAVSyncManager.shared.scheduleAutoSyncIfEnabled()
            }
            return ["ok": true]

        case "webdav.test":
            onMain { ZIMEPreferences.shared.reloadFromDefaults() }
            return waitForResult { done in
                WebDAVSyncManager.shared.testConnection { ok, message in done(ok, message) }
            }

        case "webdav.sync":
            onMain { ZIMEPreferences.shared.reloadFromDefaults() }
            var result = waitForResult { done in
                WebDAVSyncManager.shared.syncNow(silent: false) { ok, message in done(ok, message) }
            }
            result["status"] = onMain { Self.webDavStatus() }
            return result

        case "appswitch.list_apps":
            let forceRefresh = (request["force"] as? Bool) ?? false
            return ["ok": true, "apps": AppSwitchCatalog.listApps(forceRefresh: forceRefresh)]

        default:
            return ["ok": false, "error": "未知控制指令：\(op)"]
        }
    }

    private static func localSendStatus() -> [String: Any] {
        let service = LocalSendService.shared
        return [
            "running": service.isRunning,
            "boundPort": Int(service.boundPort),
            "statusText": service.statusText,
            "alias": service.localAlias,
            "fingerprint": service.localFingerprint,
            "downloadDir": service.downloadsDir.path,
            "logs": service.recentLogs,
            "peers": service.peers.map { peer in
                var item: [String: Any] = [
                    "fingerprint": peer.fingerprint,
                    "alias": peer.alias,
                    "ip": peer.ip,
                    "port": peer.port,
                    "protocol": peer.protocolName,
                    "deviceModel": peer.deviceModel,
                    "deviceType": peer.deviceType,
                    "lastSeenMs": Int(peer.lastSeen.timeIntervalSince1970 * 1000),
                ]
                if let zs = peer.zimeSync {
                    var zm: [String: Any] = [
                        "v": zs.v,
                        "deviceId": zs.deviceId,
                        "syncPort": zs.syncPort,
                        "syncEnabled": zs.syncEnabled,
                        "role": zs.role,
                    ]
                    if let mid = zs.meshId, !mid.isEmpty {
                        zm["meshId"] = mid
                    }
                    item["zimeSync"] = zm
                }
                return item
            },
            "pendingPairs": service.pendingPairRequests.map { req in
                [
                    "requestId": req.requestId,
                    "fromDeviceId": req.fromDeviceId,
                    "fromAlias": req.fromAlias,
                    "fromPlatform": req.fromPlatform,
                    "fromIp": req.fromIp,
                    "fromSyncPort": req.fromSyncPort,
                    "code": req.code,
                    "createdAtMs": Int(req.createdAt.timeIntervalSince1970 * 1000),
                ] as [String: Any]
            },
        ]
    }

    private static func clipboardSyncStatus() -> [String: Any] {
        let manager = ClipboardSyncManager.shared
        let prefs = ZIMEPreferences.shared
        let port = manager.activePort > 0
            ? Int(manager.activePort)
            : prefs.clipboardSyncPort
        var out: [String: Any] = [
            "running": manager.isRunning,
            "enabled": prefs.clipboardSyncEnabled,
            "port": port,
            "configuredPort": prefs.clipboardSyncPort,
            "statusText": manager.statusText,
            "url": manager.serverURLDisplay,
            "deviceId": prefs.syncDeviceId,
            "deviceName": prefs.syncDeviceName,
            "deviceRole": prefs.syncDeviceRole.rawValue,
            "roleChangedAt": prefs.syncRoleChangedAt,
            "lastHubName": prefs.syncLastHubName,
            "kicked": prefs.syncKicked,
            "followers": prefs.followerList().map { Self.followerMap($0) },
            "meshOnline": MeshAccess.shared.online,
            "meshGrants": Array(MeshAccess.shared.grants.keys),
            "meshPaused": Array(MeshAccess.shared.paused),
            "meshMuted": Array(MeshAccess.shared.muted),
            "meshOwner": MeshAccess.shared.owner ?? "",
            "kickedDevices": prefs.syncKickedDevices,
        ]
        return out
    }

    private static func followerMap(_ follower: SyncFollower) -> [String: Any] {
        [
            "id": follower.id,
            "name": follower.name,
            "platform": follower.platform,
            "lastSeen": follower.last_seen,
        ]
    }

    private static func webDavStatus() -> [String: Any] {
        let manager = WebDAVSyncManager.shared
        let prefs = ZIMEPreferences.shared
        var out: [String: Any] = [
            "isSyncing": manager.isSyncing,
            "statusText": manager.statusText,
            "deviceRole": prefs.syncDeviceRole.rawValue,
            "roleChangedAt": prefs.syncRoleChangedAt,
            "lastHubName": prefs.syncLastHubName,
            "kicked": prefs.syncKicked,
            "followers": prefs.followerList().map { Self.followerMap($0) },
            "meshOnline": MeshAccess.shared.online,
            "meshGrants": Array(MeshAccess.shared.grants.keys),
            "meshPaused": Array(MeshAccess.shared.paused),
            "meshMuted": Array(MeshAccess.shared.muted),
            "meshOwner": MeshAccess.shared.owner ?? "",
            "kickedDevices": prefs.syncKickedDevices,
        ]
        if let success = manager.lastSyncSuccess {
            out["lastSyncSuccess"] = success
        }
        if let note = prefs.syncAsrCompatibility {
            out["asrCompatibility"] = note
        }
        return out
    }

    private func appendControlLog(_ text: String) {
        let dir = AppPaths.logDir
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let path = (dir as NSString).appendingPathComponent("control.log")
        let stamp = ISO8601DateFormatter().string(from: Date())
        let line = "[\(stamp)] \(text)\n"
        if let data = line.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: path),
               let handle = try? FileHandle(forWritingTo: URL(fileURLWithPath: path)) {
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
                try? handle.close()
            } else {
                try? data.write(to: URL(fileURLWithPath: path))
            }
        }
    }
}
