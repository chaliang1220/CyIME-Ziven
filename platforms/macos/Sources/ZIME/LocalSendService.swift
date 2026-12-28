import Cocoa
import CryptoKit
import Darwin
import Foundation
import Network
import ZIMECore

// MARK: - LocalSend Protocol v2.1 Models (100% compatible with official LocalSend)

public struct ZimeSyncAdvert: Codable, Equatable {
    public let v: Int
    public let deviceId: String
    public let syncPort: Int
    public let syncEnabled: Bool
    public let role: String
    public let meshId: String?
}

public struct PendingLanPairRequest: Identifiable, Equatable {
    public var id: String { requestId }
    public let requestId: String
    public let fromDeviceId: String
    public let fromAlias: String
    public let fromPlatform: String
    public let fromIp: String
    public let fromSyncPort: Int
    public let code: String
    public let createdAt: Date
}

public struct LocalSendDeviceInfo: Codable, Equatable {
    public let alias: String
    public let version: String
    public let deviceModel: String?
    public let deviceType: String?
    public let fingerprint: String
    public let port: Int
    public let protocolName: String
    public let download: Bool?
    public let announce: Bool?
    public let zimeSync: ZimeSyncAdvert?

    enum CodingKeys: String, CodingKey {
        case alias, version, deviceModel, deviceType, fingerprint, port
        case protocolName = "protocol"
        case download, announce, zimeSync
    }
}

public struct LocalSendPeer: Identifiable, Equatable {
    public var id: String { fingerprint }
    public let fingerprint: String
    public let alias: String
    public let ip: String
    public let port: Int
    public let protocolName: String
    public let deviceModel: String
    public let deviceType: String
    public let lastSeen: Date
    public let zimeSync: ZimeSyncAdvert?
}

private struct PrepareUploadRequest: Codable {
    let info: LocalSendDeviceInfo
    let files: [String: FileMetadata]
}

private struct FileMetadata: Codable {
    let id: String
    let fileName: String
    let size: Int64
    let fileType: String
    let sha256: String?
    let preview: String?
}

private struct PrepareUploadResponse: Codable {
    let sessionId: String
    let files: [String: String]
}

private struct IncomingSession {
    let sessionId: String
    let senderAlias: String
    let files: [String: FileMetadata]
    let tokens: [String: String]
}

/// Trust self-signed TLS certificates on local LAN when sending to official LocalSend HTTPS peers.
private final class LocalSendTLSDelegate: NSObject, URLSessionDelegate {
    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

/// macOS 内置 LocalSend Protocol v2.1 局域网快传服务：
/// - UDP 组播 224.0.0.167:53317 自动发现与广播，可被正经官方 LocalSend（Windows / iOS / Android / Linux）直接发现；
/// - 内置标准 `/api/localsend/v2/{info,register,prepare-upload,upload,cancel}` 服务端，默认端口 53317（冲突时自动避让 53318+）；
/// - 收到纯文本自动写入剪贴板，收到图片落盘并写入剪贴板，收到任意文件落盘到 `~/Downloads/ZIME-LocalSend/`。
public final class LocalSendService: ObservableObject {
    public static let shared = LocalSendService()

    public static let multicastGroup = "224.0.0.167"
    public static let multicastPort: UInt16 = 53317

    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var boundPort: UInt16 = 53317
    @Published public private(set) var peers: [LocalSendPeer] = []
    @Published public private(set) var statusText: String = "未启动"
    @Published public private(set) var recentLogs: [String] = []
    @Published public private(set) var pendingPairRequests: [PendingLanPairRequest] = []

    private struct PairEntry {
        let request: PendingLanPairRequest
        var status: String // pending | approved | rejected
        var payload: [String: Any]?
    }
    private var pairLock = NSLock()
    private var pairEntries: [String: PairEntry] = [:]

    private let serverQueue = DispatchQueue(label: "com.ziven.zime.localsend.server", qos: .userInitiated)
    private let udpQueue = DispatchQueue(label: "com.ziven.zime.localsend.udp", qos: .utility)
    private var listener: NWListener?
    private var udpSocket: Int32 = -1
    private var udpRunning: Bool = false
    private var sessions: [String: IncomingSession] = [:]
    private let tlsDelegate = LocalSendTLSDelegate()
    private lazy var httpSession: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.connectionProxyDictionary = [:]
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 300
        return URLSession(configuration: cfg, delegate: tlsDelegate, delegateQueue: nil)
    }()

    public var downloadsDir: URL {
        let dl = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads")
        return dl.appendingPathComponent("ZIME-LocalSend", isDirectory: true)
    }

    public var localFingerprint: String {
        let id = ZIMEPreferences.shared.syncDeviceId
        let digest = SHA256.hash(data: Data(("zime-localsend:" + id).utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public var localAlias: String {
        let name = ZIMEPreferences.shared.syncDeviceName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "ZIME Mac" : "ZIME · \(name)"
    }

    private init() {}

    public func applyPreferences() {
        if ZIMEPreferences.shared.localSendEnabled {
            start()
        } else {
            stop()
        }
    }

    public func start() {
        if isRunning { return }
        startTCPServer(candidatePorts: [53317, 53318, 53319, 53320, 53321])
        startUDPMulticast()
    }

    public func stop() {
        listener?.cancel()
        listener = nil
        udpRunning = false
        if udpSocket >= 0 {
            close(udpSocket)
            udpSocket = -1
        }
        DispatchQueue.main.async {
            self.isRunning = false
            self.statusText = "已停止"
        }
    }

    public func scanNearby() {
        peers.removeAll()
        if !isRunning { start() }
        udpQueue.async { [weak self] in
            self?.sendMulticastAnnouncement(announce: true)
        }
        appendLog("已广播 LocalSend 发现包（224.0.0.167:53317）")
    }

    // MARK: - Device Info

    public static func meshId(for pairingCode: String) -> String {
        let trimmed = pairingCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 16 else { return "" }
        let digest = SHA256.hash(data: Data("zime-mesh-v1:\(trimmed)".utf8))
        return digest.prefix(6).map { String(format: "%02x", $0) }.joined()
    }

    public func currentDeviceInfo(announce: Bool? = nil) -> LocalSendDeviceInfo {
        let prefs = ZIMEPreferences.shared
        let syncPort = ClipboardSyncManager.shared.activePort > 0
            ? Int(ClipboardSyncManager.shared.activePort)
            : prefs.clipboardSyncPort
        let mid = Self.meshId(for: prefs.clipboardPairingCode)
        return LocalSendDeviceInfo(
            alias: localAlias,
            version: "2.1",
            deviceModel: "macOS",
            deviceType: "desktop",
            fingerprint: localFingerprint,
            port: Int(boundPort),
            protocolName: "http",
            download: false,
            announce: announce,
            zimeSync: ZimeSyncAdvert(
                v: 1,
                deviceId: prefs.syncDeviceId,
                syncPort: syncPort,
                syncEnabled: prefs.clipboardSyncEnabled,
                role: prefs.syncDeviceRole.rawValue,
                meshId: mid.isEmpty ? nil : mid
            )
        )
    }

    public func approvePairing(requestId: String) {
        let prefs = ZIMEPreferences.shared
        if !prefs.clipboardSyncEnabled {
            prefs.clipboardSyncEnabled = true
            ClipboardSyncManager.shared.applyPreferences()
        }
        let syncPort = ClipboardSyncManager.shared.activePort > 0
            ? Int(ClipboardSyncManager.shared.activePort)
            : prefs.clipboardSyncPort
        let mid = Self.meshId(for: prefs.clipboardPairingCode)
        let payload: [String: Any] = [
            "status": "approved",
            "syncPort": syncPort,
            "pairingCode": prefs.clipboardPairingCode,
            "deviceId": prefs.syncDeviceId,
            "deviceName": localAlias,
            "platform": "macos",
            "role": prefs.syncDeviceRole.rawValue,
            "meshId": mid,
            "hasMesh": !prefs.followerList().isEmpty,
        ]
        pairLock.lock()
        if var entry = pairEntries[requestId] {
            entry.status = "approved"
            entry.payload = payload
            pairEntries[requestId] = entry
        }
        let remaining = pairEntries.values.filter { $0.status == "pending" }.map { $0.request }
        pairLock.unlock()
        DispatchQueue.main.async { self.pendingPairRequests = remaining }
        appendLog("已同意局域网同步配对请求")
    }

    public func rejectPairing(requestId: String) {
        pairLock.lock()
        if var entry = pairEntries[requestId] {
            entry.status = "rejected"
            pairEntries[requestId] = entry
        }
        let remaining = pairEntries.values.filter { $0.status == "pending" }.map { $0.request }
        pairLock.unlock()
        DispatchQueue.main.async { self.pendingPairRequests = remaining }
        appendLog("已拒绝局域网同步配对请求")
    }

    // MARK: - TCP HTTP Server (/api/localsend/v2/*)

    private func startTCPServer(candidatePorts: [UInt16]) {
        guard let port = candidatePorts.first, let nwPort = NWEndpoint.Port(rawValue: port) else {
            DispatchQueue.main.async {
                self.isRunning = false
                self.statusText = "端口 53317-53321 均被占用"
            }
            return
        }
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        do {
            let l = try NWListener(using: params, on: nwPort)
            l.stateUpdateHandler = { [weak self] state in
                guard let self else { return }
                switch state {
                case .ready:
                    let actual = l.port?.rawValue ?? port
                    DispatchQueue.main.async {
                        self.boundPort = actual
                        self.isRunning = true
                        self.statusText = "在线 · 端口 \(actual)（兼容 LocalSend v2.1）"
                    }
                    self.udpQueue.asyncAfter(deadline: .now() + 0.3) {
                        self.sendMulticastAnnouncement(announce: true)
                    }
                case .failed:
                    l.cancel()
                    let remaining = Array(candidatePorts.dropFirst())
                    if !remaining.isEmpty {
                        self.startTCPServer(candidatePorts: remaining)
                    } else {
                        DispatchQueue.main.async {
                            self.isRunning = false
                            self.statusText = "LocalSend 服务启动失败"
                        }
                    }
                default:
                    break
                }
            }
            l.newConnectionHandler = { [weak self] conn in
                self?.handleTCPConnection(conn)
            }
            self.listener = l
            l.start(queue: serverQueue)
        } catch {
            let remaining = Array(candidatePorts.dropFirst())
            if !remaining.isEmpty {
                startTCPServer(candidatePorts: remaining)
            }
        }
    }

    private func handleTCPConnection(_ conn: NWConnection) {
        conn.start(queue: serverQueue)
        readHTTPRequest(conn: conn, buffer: Data())
    }

    private func readHTTPRequest(conn: NWConnection, buffer: Data) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 262_144) { [weak self] data, _, isComplete, error in
            guard let self else { conn.cancel(); return }
            if error != nil { conn.cancel(); return }
            var acc = buffer
            if let data { acc.append(data) }
            if let headerEnd = acc.range(of: Data("\r\n\r\n".utf8)) {
                let headerStr = String(data: acc[..<headerEnd.lowerBound], encoding: .utf8) ?? ""
                let bodyStart = headerEnd.upperBound
                let contentLength = self.parseContentLength(headerStr)
                if contentLength > 256_000_000 {
                    self.sendHTTP(conn: conn, status: 413, text: "Payload Too Large")
                    return
                }
                if acc.count - bodyStart >= contentLength {
                    let body = Data(acc[bodyStart..<(bodyStart + contentLength)])
                    self.dispatchHTTP(conn: conn, headerStr: headerStr, body: body)
                    return
                }
            }
            if isComplete {
                conn.cancel()
            } else {
                self.readHTTPRequest(conn: conn, buffer: acc)
            }
        }
    }

    private func parseContentLength(_ headerStr: String) -> Int {
        for line in headerStr.components(separatedBy: "\r\n").dropFirst() {
            let kv = line.split(separator: ":", maxSplits: 1)
            if kv.count == 2 && kv[0].lowercased().trimmingCharacters(in: .whitespaces) == "content-length" {
                return Int(kv[1].trimmingCharacters(in: .whitespaces)) ?? 0
            }
        }
        return 0
    }

    private func dispatchHTTP(conn: NWConnection, headerStr: String, body: Data) {
        let firstLine = headerStr.components(separatedBy: "\r\n").first ?? ""
        let parts = firstLine.split(separator: " ")
        guard parts.count >= 2 else {
            sendHTTP(conn: conn, status: 400, text: "Bad Request")
            return
        }
        let method = String(parts[0]).uppercased()
        let fullTarget = String(parts[1])
        let comps = URLComponents(string: "http://localhost" + fullTarget)
        let path = comps?.path ?? fullTarget
        var query: [String: String] = [:]
        comps?.queryItems?.forEach { query[$0.name] = $0.value ?? "" }

        let remoteIP = extractRemoteIP(conn)

        switch (method, path) {
        case ("GET", "/api/localsend/v2/info"):
            let infoData = (try? JSONEncoder().encode(currentDeviceInfo())) ?? Data()
            sendHTTP(conn: conn, status: 200, text: "OK", body: infoData)

        case ("POST", "/api/localsend/v2/register"):
            if let peerInfo = try? JSONDecoder().decode(LocalSendDeviceInfo.self, from: body) {
                recordPeer(peerInfo, ip: remoteIP)
            }
            let resp = (try? JSONEncoder().encode(currentDeviceInfo())) ?? Data()
            sendHTTP(conn: conn, status: 200, text: "OK", body: resp)

        case ("POST", "/api/localsend/v2/prepare-upload"):
            guard let req = try? JSONDecoder().decode(PrepareUploadRequest.self, from: body) else {
                sendHTTP(conn: conn, status: 400, text: "Bad Request")
                return
            }
            recordPeer(req.info, ip: remoteIP)
            let sid = UUID().uuidString.lowercased()
            var tokens: [String: String] = [:]
            for (fid, _) in req.files {
                tokens[fid] = UUID().uuidString.replacingOccurrences(of: "-", with: "")
            }
            sessions[sid] = IncomingSession(sessionId: sid, senderAlias: req.info.alias, files: req.files, tokens: tokens)
            let resp = PrepareUploadResponse(sessionId: sid, files: tokens)
            let data = (try? JSONEncoder().encode(resp)) ?? Data()
            sendHTTP(conn: conn, status: 200, text: "OK", body: data)

        case ("POST", "/api/localsend/v2/upload"):
            guard let sid = query["sessionId"],
                  let fid = query["fileId"],
                  let token = query["token"],
                  let session = sessions[sid],
                  session.tokens[fid] == token,
                  let meta = session.files[fid] else {
                sendHTTP(conn: conn, status: 403, text: "Forbidden")
                return
            }
            handleReceivedFile(sender: session.senderAlias, meta: meta, data: body)
            sendHTTP(conn: conn, status: 200, text: "OK", body: Data())

        case ("POST", "/api/localsend/v2/cancel"):
            if let sid = query["sessionId"] {
                sessions.removeValue(forKey: sid)
            }
            sendHTTP(conn: conn, status: 200, text: "OK", body: Data())

        case ("POST", "/api/zime/v1/pair/request"):
            guard let json = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any],
                  let reqId = json["requestId"] as? String, !reqId.isEmpty,
                  let code = json["code"] as? String, code.count >= 4 else {
                sendHTTP(conn: conn, status: 400, text: "Bad Request")
                return
            }
            let req = PendingLanPairRequest(
                requestId: reqId,
                fromDeviceId: (json["fromDeviceId"] as? String) ?? "",
                fromAlias: (json["fromAlias"] as? String) ?? "ZIME 设备",
                fromPlatform: (json["fromPlatform"] as? String) ?? "unknown",
                fromIp: remoteIP,
                fromSyncPort: (json["fromSyncPort"] as? Int) ?? 0,
                code: code,
                createdAt: Date()
            )
            pairLock.lock()
            let cutoff = Date().addingTimeInterval(-120)
            pairEntries = pairEntries.filter { $0.value.request.createdAt >= cutoff }
            pairEntries[reqId] = PairEntry(request: req, status: "pending", payload: nil)
            let pending = pairEntries.values.filter { $0.status == "pending" }.map { $0.request }
            pairLock.unlock()
            DispatchQueue.main.async { self.pendingPairRequests = pending }
            appendLog("收到「\(req.fromAlias)」(\(remoteIP)) 的同步配对请求，确认码 \(code)")
            let respData = (try? JSONSerialization.data(withJSONObject: ["status": "pending", "requestId": reqId])) ?? Data()
            sendHTTP(conn: conn, status: 202, text: "Accepted", body: respData)

        case ("POST", "/api/zime/v1/pair/adopt-mesh"):
            guard let json = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any],
                  let currentCode = (json["currentPairingCode"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let newCode = (json["newPairingCode"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  newCode.count >= 16 else {
                sendHTTP(conn: conn, status: 400, text: "Bad Request")
                return
            }
            var accepted = false
            let sem = DispatchSemaphore(value: 0)
            DispatchQueue.main.async {
                let prefs = ZIMEPreferences.shared
                if prefs.clipboardPairingCode.count >= 16 && currentCode == prefs.clipboardPairingCode {
                    prefs.clipboardPairingCode = newCode
                    if !prefs.clipboardSyncEnabled {
                        prefs.clipboardSyncEnabled = true
                    }
                    ClipboardSyncManager.shared.applyPreferences()
                    accepted = true
                }
                sem.signal()
            }
            sem.wait()
            guard accepted else {
                sendHTTP(conn: conn, status: 403, text: "Forbidden")
                return
            }
            let mid = Self.meshId(for: newCode)
            udpQueue.async { [weak self] in
                self?.sendMulticastAnnouncement(announce: true)
            }
            appendLog("已同步加入统一局域网组网（meshId=\(mid)）")
            let resp = (try? JSONSerialization.data(withJSONObject: ["status": "adopted", "meshId": mid])) ?? Data()
            sendHTTP(conn: conn, status: 200, text: "OK", body: resp)

        case ("GET", "/api/zime/v1/pair/status"):
            let reqId = query["requestId"] ?? ""
            pairLock.lock()
            let cutoff = Date().addingTimeInterval(-120)
            pairEntries = pairEntries.filter { $0.value.request.createdAt >= cutoff }
            let entry = pairEntries[reqId]
            if entry?.status == "approved" || entry?.status == "rejected" {
                pairEntries.removeValue(forKey: reqId)
            }
            let pending = pairEntries.values.filter { $0.status == "pending" }.map { $0.request }
            pairLock.unlock()
            DispatchQueue.main.async { self.pendingPairRequests = pending }
            guard let entry else {
                let d = (try? JSONSerialization.data(withJSONObject: ["status": "expired"])) ?? Data()
                sendHTTP(conn: conn, status: 404, text: "Not Found", body: d)
                return
            }
            if entry.status == "approved", let payload = entry.payload {
                let d = (try? JSONSerialization.data(withJSONObject: payload)) ?? Data()
                sendHTTP(conn: conn, status: 200, text: "OK", body: d)
            } else {
                let d = (try? JSONSerialization.data(withJSONObject: ["status": entry.status])) ?? Data()
                sendHTTP(conn: conn, status: 200, text: "OK", body: d)
            }

        default:
            sendHTTP(conn: conn, status: 404, text: "Not Found")
        }
    }

    private func handleReceivedFile(sender: String, meta: FileMetadata, data: Data) {
        let lowerType = meta.fileType.lowercased()
        let lowerName = meta.fileName.lowercased()
        let isText = lowerType.hasPrefix("text/plain") && (meta.preview != nil || data.count <= 65536)
        if isText, let str = String(data: data, encoding: .utf8), !str.isEmpty {
            DispatchQueue.main.async {
                let pb = NSPasteboard.general
                pb.clearContents()
                pb.setString(str, forType: .string)
            }
            appendLog("收到来自「\(sender)」的文本（已写入剪贴板）：\(str.prefix(36))")
            return
        }

        // Save binary file to ~/Downloads/ZIME-LocalSend/
        let fm = FileManager.default
        try? fm.createDirectory(at: downloadsDir, withIntermediateDirectories: true)
        let safeName = meta.fileName.replacingOccurrences(of: "/", with: "_")
        var dest = downloadsDir.appendingPathComponent(safeName)
        if fm.fileExists(atPath: dest.path) {
            let stem = dest.deletingPathExtension().lastPathComponent
            let ext = dest.pathExtension
            let stamp = Int(Date().timeIntervalSince1970)
            dest = downloadsDir.appendingPathComponent(ext.isEmpty ? "\(stem)-\(stamp)" : "\(stem)-\(stamp).\(ext)")
        }
        try? data.write(to: dest, options: .atomic)

        let isImage = lowerType.hasPrefix("image/") || lowerName.hasSuffix(".png") || lowerName.hasSuffix(".jpg") || lowerName.hasSuffix(".jpeg") || lowerName.hasSuffix(".webp")
        if isImage, let img = NSImage(data: data) {
            DispatchQueue.main.async {
                let pb = NSPasteboard.general
                pb.clearContents()
                pb.writeObjects([img])
            }
            appendLog("收到来自「\(sender)」的图片「\(dest.lastPathComponent)」（已存盘并写入剪贴板）")
        } else {
            appendLog("收到来自「\(sender)」的文件「\(dest.lastPathComponent)」（\(data.count / 1024) KB）")
        }
    }

    private func sendHTTP(conn: NWConnection, status: Int, text: String, body: Data = Data()) {
        let header = [
            "HTTP/1.1 \(status) \(text)",
            "Content-Type: application/json; charset=utf-8",
            "Content-Length: \(body.count)",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        var out = Data(header.utf8)
        out.append(body)
        conn.send(content: out, completion: .contentProcessed { _ in conn.cancel() })
    }

    private func extractRemoteIP(_ conn: NWConnection) -> String {
        if case .hostPort(let host, _) = conn.endpoint {
            let raw = "\(host)"
            if let pct = raw.firstIndex(of: "%") { return String(raw[..<pct]) }
            return raw.replacingOccurrences(of: "::ffff:", with: "")
        }
        return "127.0.0.1"
    }

    // MARK: - UDP Multicast Discovery (224.0.0.167:53317)

    private func startUDPMulticast() {
        udpQueue.async { [weak self] in
            guard let self else { return }
            let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
            guard fd >= 0 else { return }

            var yes: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
            setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &yes, socklen_t(MemoryLayout<Int32>.size))

            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = Self.multicastPort.bigEndian
            addr.sin_addr.s_addr = INADDR_ANY.bigEndian

            let bindRes = withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            guard bindRes == 0 else {
                close(fd)
                return
            }

            var mreq = ip_mreq()
            mreq.imr_multiaddr.s_addr = inet_addr(Self.multicastGroup)
            mreq.imr_interface.s_addr = INADDR_ANY.bigEndian
            setsockopt(fd, IPPROTO_IP, IP_ADD_MEMBERSHIP, &mreq, socklen_t(MemoryLayout<ip_mreq>.size))

            self.udpSocket = fd
            self.udpRunning = true
            self.sendMulticastAnnouncement(announce: true)

            var buf = [UInt8](repeating: 0, count: 8192)
            while self.udpRunning {
                var srcAddr = sockaddr_in()
                var srcLen = socklen_t(MemoryLayout<sockaddr_in>.size)
                let n = withUnsafeMutablePointer(to: &srcAddr) {
                    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                        recvfrom(fd, &buf, buf.count, 0, $0, &srcLen)
                    }
                }
                if n <= 0 { break }
                let packet = Data(buf[0..<n])
                let ip = String(cString: inet_ntoa(srcAddr.sin_addr))
                if let info = try? JSONDecoder().decode(LocalSendDeviceInfo.self, from: packet) {
                    if info.fingerprint == self.localFingerprint { continue }
                    self.recordPeer(info, ip: ip)
                    if info.announce == true {
                        self.sendMulticastAnnouncement(announce: false)
                    }
                }
            }
        }
    }

    private func sendMulticastAnnouncement(announce: Bool) {
        let fd = udpSocket >= 0 ? udpSocket : socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        let shouldClose = udpSocket < 0
        guard fd >= 0 else { return }
        defer { if shouldClose { close(fd) } }

        guard let payload = try? JSONEncoder().encode(currentDeviceInfo(announce: announce)) else { return }
        var dest = sockaddr_in()
        dest.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        dest.sin_family = sa_family_t(AF_INET)
        dest.sin_port = Self.multicastPort.bigEndian
        dest.sin_addr.s_addr = inet_addr(Self.multicastGroup)

        payload.withUnsafeBytes { ptr in
            withUnsafePointer(to: &dest) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    _ = sendto(fd, ptr.baseAddress, payload.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
    }

    private func recordPeer(_ info: LocalSendDeviceInfo, ip: String) {
        guard info.fingerprint != localFingerprint else { return }
        let peer = LocalSendPeer(
            fingerprint: info.fingerprint,
            alias: info.alias,
            ip: ip,
            port: info.port,
            protocolName: info.protocolName,
            deviceModel: info.deviceModel ?? "LocalSend",
            deviceType: info.deviceType ?? "mobile",
            lastSeen: Date(),
            zimeSync: info.zimeSync
        )
        DispatchQueue.main.async {
            if let idx = self.peers.firstIndex(where: { $0.fingerprint == peer.fingerprint }) {
                self.peers[idx] = peer
            } else {
                self.peers.append(peer)
            }
        }
    }

    // MARK: - Outbound Sender (to Official LocalSend or ZIME peers)

    public func sendText(_ text: String, to peer: LocalSendPeer, completion: @escaping (Result<String, Error>) -> Void) {
        let data = Data(text.utf8)
        let meta = FileMetadata(
            id: UUID().uuidString.lowercased(),
            fileName: "message.txt",
            size: Int64(data.count),
            fileType: "text/plain",
            sha256: nil,
            preview: text
        )
        sendBinary(data: data, meta: meta, to: peer, completion: completion)
    }

    public func sendFile(url: URL, to peer: LocalSendPeer, completion: @escaping (Result<String, Error>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let data = try Data(contentsOf: url)
                let mime = Self.guessMimeType(for: url.pathExtension)
                let meta = FileMetadata(
                    id: UUID().uuidString.lowercased(),
                    fileName: url.lastPathComponent,
                    size: Int64(data.count),
                    fileType: mime,
                    sha256: nil,
                    preview: nil
                )
                self.sendBinary(data: data, meta: meta, to: peer, completion: completion)
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    private func sendBinary(data: Data, meta: FileMetadata, to peer: LocalSendPeer, completion: @escaping (Result<String, Error>) -> Void) {
        let scheme = peer.protocolName.lowercased() == "https" ? "https" : "http"
        let base = "\(scheme)://\(peer.ip):\(peer.port)"
        guard let prepURL = URL(string: "\(base)/api/localsend/v2/prepare-upload") else {
            DispatchQueue.main.async { completion(.failure(NSError(domain: "LocalSend", code: -1, userInfo: [NSLocalizedDescriptionKey: "无效目标地址"]))) }
            return
        }
        let prepReqObj = PrepareUploadRequest(info: currentDeviceInfo(), files: [meta.id: meta])
        guard let prepBody = try? JSONEncoder().encode(prepReqObj) else { return }

        var req = URLRequest(url: prepURL)
        req.httpMethod = "POST"
        req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.httpBody = prepBody

        httpSession.dataTask(with: req) { [weak self] respData, resp, err in
            guard let self else { return }
            if let err {
                DispatchQueue.main.async { completion(.failure(err)) }
                return
            }
            let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200,
                  let respData,
                  let prepResp = try? JSONDecoder().decode(PrepareUploadResponse.self, from: respData),
                  let token = prepResp.files[meta.id] else {
                let msg = status == 403 ? "对方拒绝了接收请求" : "握手失败 (HTTP \(status))"
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "LocalSend", code: status, userInfo: [NSLocalizedDescriptionKey: msg])))
                }
                return
            }

            var comps = URLComponents(string: "\(base)/api/localsend/v2/upload")
            comps?.queryItems = [
                URLQueryItem(name: "sessionId", value: prepResp.sessionId),
                URLQueryItem(name: "fileId", value: meta.id),
                URLQueryItem(name: "token", value: token),
            ]
            guard let uploadURL = comps?.url else { return }
            var upReq = URLRequest(url: uploadURL)
            upReq.httpMethod = "POST"
            upReq.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
            upReq.httpBody = data

            self.httpSession.dataTask(with: upReq) { _, upResp, upErr in
                if let upErr {
                    DispatchQueue.main.async { completion(.failure(upErr)) }
                    return
                }
                let upStatus = (upResp as? HTTPURLResponse)?.statusCode ?? 0
                if (200...299).contains(upStatus) {
                    let msg = "已发送「\(meta.fileName)」至 \(peer.alias)"
                    self.appendLog(msg)
                    DispatchQueue.main.async { completion(.success(msg)) }
                } else {
                    DispatchQueue.main.async {
                        completion(.failure(NSError(domain: "LocalSend", code: upStatus, userInfo: [NSLocalizedDescriptionKey: "上传失败 (HTTP \(upStatus))"])))
                    }
                }
            }.resume()
        }.resume()
    }

    private func appendLog(_ text: String) {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        let line = "[\(df.string(from: Date()))] \(text)"
        DispatchQueue.main.async {
            self.recentLogs.insert(line, at: 0)
            if self.recentLogs.count > 20 { self.recentLogs.removeLast() }
        }
    }

    private static func guessMimeType(for ext: String) -> String {
        switch ext.lowercased() {
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "webp": return "image/webp"
        case "gif": return "image/gif"
        case "pdf": return "application/pdf"
        case "txt", "md": return "text/plain"
        case "zip": return "application/zip"
        case "mp4": return "video/mp4"
        default: return "application/octet-stream"
        }
    }
}
