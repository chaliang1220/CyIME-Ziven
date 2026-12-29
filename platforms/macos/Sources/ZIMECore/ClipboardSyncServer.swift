import Foundation
import Network
import CryptoKit
import CZimeCore

// MARK: - ZIME LAN Clipboard Sync Server (protocol/clipboard-v1)
// Validation, SHA-256 hashing, pairing code & constant-time Basic auth powered by Rust zime-core!

public struct ClipboardProfileV1: Codable, Equatable {
    public let type: String
    public let has_data: Bool
    public let data_name: String?
    public let text: String
    public let size: Int
    public let hash: String
    public let source: String?

    public init(text: String, source: String? = "ZIME-macOS") {
        let jsonPtr: UnsafeMutablePointer<CChar>? = text.withCString { cText in
            if let source {
                return source.withCString { cSrc in
                    zime_clipboard_profile_create(cText, cSrc)
                }
            } else {
                return zime_clipboard_profile_create(cText, nil)
            }
        }
        if let ptr = jsonPtr {
            defer { zime_string_free(ptr) }
            if let decoded = try? JSONDecoder().decode(ClipboardProfileV1.self, from: Data(String(cString: ptr).utf8)) {
                self = decoded
                return
            }
        }
        let utf8 = Data(text.utf8)
        self.type = "text"
        self.has_data = false
        self.data_name = nil
        self.text = text
        self.size = utf8.count
        self.hash = ""
        self.source = source
    }

    public func isValid() -> Bool {
        guard let encoded = try? JSONEncoder().encode(self),
              let json = String(data: encoded, encoding: .utf8) else { return false }
        let ptr = json.withCString { zime_clipboard_profile_validate($0) }
        guard let ptr else { return false }
        zime_string_free(ptr)
        return true
    }
}

public protocol ClipboardStorage: AnyObject {
    func readText() -> String?
    func writeText(_ text: String) -> Bool
    func readImageData() -> (data: Data, contentType: String, hash: String)?
    func writeImageData(_ data: Data) -> Bool
    func currentChangeCount() -> Int
}

public extension ClipboardStorage {
    func readImageData() -> (data: Data, contentType: String, hash: String)? { nil }
    func writeImageData(_ data: Data) -> Bool { false }
    func currentChangeCount() -> Int { 0 }
}

public final class InMemoryClipboardStorage: ClipboardStorage {
    private let lock = NSLock()
    private var text: String?

    public init(initialText: String? = nil) {
        self.text = initialText
    }

    public func readText() -> String? {
        lock.lock(); defer { lock.unlock() }
        return text
    }

    public func writeText(_ text: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        self.text = text
        return true
    }
}

public final class ClipboardSyncServer {
    public struct Config: Equatable {
        public var port: UInt16
        public var pairingCode: String
        public var allowSendToPhone: Bool
        public var allowReceiveFromPhone: Bool
        public var bindLocalhostOnly: Bool

        public init(
            port: UInt16 = 18740,
            pairingCode: String,
            allowSendToPhone: Bool = true,
            allowReceiveFromPhone: Bool = true,
            bindLocalhostOnly: Bool = false
        ) {
            self.port = port
            self.pairingCode = pairingCode
            self.allowSendToPhone = allowSendToPhone
            self.allowReceiveFromPhone = allowReceiveFromPhone
            self.bindLocalhostOnly = bindLocalhostOnly
        }
    }

    private let queue = DispatchQueue(label: "com.ziven.zime.clipboard-sync")
    private var listener: NWListener?
    private let storage: ClipboardStorage
    private var config: Config
    private var sseClients: [ObjectIdentifier: NWConnection] = [:]
    private var sseTimer: DispatchSourceTimer?
    private var lastBroadcastChangeCount: Int = -1

    public private(set) var isRunning: Bool = false
    public var onStatusChanged: ((Bool, String) -> Void)?
    /// Optional handler for `POST /api/userdb/sync` (receives JSON request body, returns HTTP status & JSON response body).
    public var meshAccess: MeshAccess?
    public var voiceMemory: VoiceMemory?
    public var meshControl: ((String, Data) -> Data?)?
    public func resetSubscriptions() {
        queue.async {
            for client in self.sseClients.values { client.cancel() }
            self.sseClients.removeAll()
        }
    }
    public var onUserDbSync: ((Data) -> (Int, Data))?

    public init(storage: ClipboardStorage, config: Config) {
        self.storage = storage
        self.config = config
    }

    public func updateConfig(_ newConfig: Config) {
        queue.async { [weak self] in
            self?.config = newConfig
        }
    }

    public func start() throws {
        stop()
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        if config.bindLocalhostOnly {
            params.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: NWEndpoint.Port(rawValue: config.port)!)
        }
        guard let nwPort = NWEndpoint.Port(rawValue: config.port) else {
            throw NSError(domain: "ClipboardSyncServer", code: 1, userInfo: [NSLocalizedDescriptionKey: "无效端口"])
        }
        let listener = try NWListener(using: params, on: config.bindLocalhostOnly ? .any : nwPort)
        // Bonjour follows interface changes and withdraws the service when the listener stops.
        if !config.bindLocalhostOnly {
            listener.service = NWListener.Service(name: "ZIME", type: "_zime-lan._tcp")
        }
        listener.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.isRunning = true
                let actualPort = listener.port?.rawValue ?? self.config.port
                DispatchQueue.main.async {
                    self.onStatusChanged?(true, "监听中（端口 \(actualPort)）")
                }
            case .failed(let err):
                self.isRunning = false
                DispatchQueue.main.async {
                    self.onStatusChanged?(false, "启动失败：\(err.localizedDescription)")
                }
            case .cancelled:
                self.isRunning = false
                DispatchQueue.main.async {
                    self.onStatusChanged?(false, "已停止")
                }
            default:
                break
            }
        }
        listener.newConnectionHandler = { [weak self] conn in
            self?.handleConnection(conn)
        }
        self.listener = listener
        listener.start(queue: queue)
    }

    public func stop() {
        sseTimer?.cancel()
        sseTimer = nil
        for (_, c) in sseClients { c.cancel() }
        sseClients.removeAll()
        listener?.cancel()
        listener = nil
        isRunning = false
    }

    public var boundPort: UInt16 {
        listener?.port?.rawValue ?? config.port
    }

    private func handleConnection(_ conn: NWConnection) {
        conn.start(queue: queue)
        receiveHTTPRequest(conn: conn, buffer: Data())
    }

    private func receiveHTTPRequest(conn: NWConnection, buffer: Data) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else { conn.cancel(); return }
            if error != nil {
                conn.cancel()
                return
            }
            var acc = buffer
            if let data { acc.append(data) }
            if acc.count > 67_108_864 {
                self.sendResponse(conn: conn, status: 413, statusText: "Payload Too Large")
                return
            }
            if let headerEnd = acc.range(of: Data("\r\n\r\n".utf8)) {
                let headerData = acc[..<headerEnd.lowerBound]
                let bodyStart = headerEnd.upperBound
                let headerStr = String(data: headerData, encoding: .utf8) ?? ""
                guard let contentLength = self.parseContentLength(headerStr) else {
                    self.sendResponse(conn: conn, status: 400, statusText: "Bad Request")
                    return
                }
                let isLargeBody = headerStr.hasPrefix("POST /api/userdb/sync ") || headerStr.hasPrefix("PUT /api/clipboard/image ")
                let maxBody = isLargeBody ? 64_000_000 : 262_144
                if contentLength > maxBody {
                    self.sendResponse(conn: conn, status: 413, statusText: "Payload Too Large")
                    return
                }
                if acc.count - bodyStart >= contentLength {
                    let bodyData = acc[bodyStart..<(bodyStart + contentLength)]
                    self.processHTTPRequest(conn: conn, headerStr: headerStr, body: Data(bodyData))
                    return
                }
            }
            if isComplete {
                conn.cancel()
            } else {
                self.receiveHTTPRequest(conn: conn, buffer: acc)
            }
        }
    }

    private func parseContentLength(_ headerStr: String) -> Int? {
        for line in headerStr.components(separatedBy: "\r\n").dropFirst() {
            let parts = line.split(separator: ":", maxSplits: 1)
            if parts.count == 2 && parts[0].lowercased().trimmingCharacters(in: .whitespaces) == "content-length" {
                guard let value = Int(parts[1].trimmingCharacters(in: .whitespaces)), value >= 0 else {
                    return nil
                }
                return value
            }
        }
        return 0
    }

    private func processHTTPRequest(conn: NWConnection, headerStr: String, body: Data) {
        let lines = headerStr.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else {
            sendResponse(conn: conn, status: 400, statusText: "Bad Request")
            return
        }
        let reqParts = requestLine.split(separator: " ")
        guard reqParts.count >= 2 else {
            sendResponse(conn: conn, status: 400, statusText: "Bad Request")
            return
        }
        let method = String(reqParts[0]).uppercased()
        let path = String(reqParts[1])

        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            let kv = line.split(separator: ":", maxSplits: 1)
            if kv.count == 2 {
                headers[kv[0].lowercased().trimmingCharacters(in: .whitespaces)] = kv[1].trimmingCharacters(in: .whitespaces)
            }
        }

        // No Basic credentials on discovery. Bind the proof to the actual socket endpoint,
        // never a Host header supplied by the caller.
        let managedMesh = meshAccess != nil
        let grants = meshAccess.map { access in DispatchQueue.main.sync { access.grants } } ?? ["legacy": config.pairingCode]
        if path == "/api/lan/verify" {
            let selector = headers["x-zime-grant"] ?? ""
            guard let grant = grants.first(where: { !managedMesh || String($0.value.prefix(13)) == selector }) else {
                sendResponse(conn: conn, status: 401, statusText: "Pairing Required")
                return
            }
            guard method == "GET", let nonce = headers["x-zime-nonce"],
                  case let .hostPort(host, port)? = conn.currentPath?.localEndpoint,
                  let proof = Self.discoveryProof(code: grant.value, nonce: nonce,
                                                  host: String(describing: host), port: port.rawValue) else {
                sendResponse(conn: conn, status: 400, statusText: "Bad Request")
                return
            }
            sendResponse(conn: conn, status: 200, statusText: "OK",
                         extraHeaders: ["Cache-Control": "no-store", "X-ZIME-Proof": proof])
            return
        }

        guard (managedMesh && (path == "/api/mesh" || path == "/api/voice-memory")) || path == "/api/clipboard"
                || path == "/api/userdb/sync"
                || path == "/api/clipboard/image"
                || path == "/api/clipboard/events" else {
            sendResponse(conn: conn, status: 404, statusText: "Not Found")
            return
        }

        // Verify Basic auth in constant time via Rust zime-core
        let authHeader = headers["authorization"] ?? ""
        guard let grant = grants.first(where: { item in
            authHeader.withCString { auth in
                item.value.withCString { code in zime_clipboard_verify_basic_auth(auth, code) == 1 }
            }
        }) else {
            sendResponse(conn: conn, status: 401, statusText: "Unauthorized")
            return
        }
        if let access = meshAccess {
            let id = grant.key
            if path == "/api/mesh" {
                let result: Data? = DispatchQueue.main.sync {
                    guard method == "POST", access.grants[id] == grant.value else { return nil }
                    access.touch(id)
                    return self.meshControl?(id, body)
                }
                sendResponse(conn: conn, status: result == nil ? 403 : 200,
                             statusText: result == nil ? "Forbidden" : "OK", body: result ?? Data())
                return
            }
            if path == "/api/voice-memory" {
                guard method == "POST", body.count <= 250_000, let memory = voiceMemory,
                      let wire = String(data:body,encoding:.utf8) else {
                    sendResponse(conn:conn,status:400,statusText:"Bad Request")
                    return
                }
                DispatchQueue.global(qos:.utility).async {
                    let rights = DispatchQueue.main.sync { () -> (Bool,Bool,Bool) in
                        let local = ZIMEPreferences.shared.syncDeviceId
                        let active = access.grants[id] == grant.value && !access.paused.contains(id) && !access.paused.contains(local)
                        return (active,!access.muted.contains(id),!access.muted.contains(local))
                    }
                    if rights.0 && rights.1 && !wire.isEmpty {
                        _ = memory.command(["op":"merge","wire":wire])
                    }
                    let response = rights.0 && rights.2 ? memory.wire ?? "" : ""
                    self.queue.async {
                        self.sendResponse(conn:conn,status:rights.0 ? 200 : 403,
                                          statusText:rights.0 ? "OK" : "Forbidden",body:Data(response.utf8))
                    }
                }
                return
            }
            let allowed = DispatchQueue.main.sync { () -> Bool in
                let local = ZIMEPreferences.shared.syncDeviceId
                guard access.grants[id] == grant.value, !access.paused.contains(id),
                      !access.paused.contains(local) else { return false }
                access.touch(id)
                if method == "GET" && access.muted.contains(local) { return false }
                if method == "PUT" && access.muted.contains(id) { return false }
                if path == "/api/userdb/sync" {
                    guard let obj = try? JSONSerialization.jsonObject(with: body) as? [String:Any],
                          obj["device_id"] as? String == id else { return false }
                    if obj["is_hub"] as? Bool == true &&
                        (access.owner != id || obj["hub_device_id"] as? String != id) { return false }
                }
                return true
            }
            guard allowed else {
                sendResponse(conn: conn, status: 403, statusText: "Forbidden")
                return
            }
        }

        if path == "/api/userdb/sync" {
            guard method == "POST" else {
                sendResponse(conn: conn, status: 405, statusText: "Method Not Allowed")
                return
            }
            guard let handler = onUserDbSync else {
                sendResponse(conn: conn, status: 501, statusText: "Not Implemented")
                return
            }
            DispatchQueue.global(qos: .userInitiated).async {
                let (status, respBody) = handler(body)
                let statusText: String
                switch status {
                case 200: statusText = "OK"
                case 400: statusText = "Bad Request"
                case 403: statusText = "Forbidden"
                case 413: statusText = "Payload Too Large"
                default: statusText = "Internal Server Error"
                }
                self.queue.async {
                    self.sendResponse(
                        conn: conn,
                        status: status,
                        statusText: statusText,
                        extraHeaders: ["Content-Type": "application/json; charset=utf-8"],
                        body: respBody
                    )
                }
            }
            return
        }

        if path == "/api/clipboard/image" {
            switch method {
            case "GET":
                handleGetImage(conn: conn, headers: headers)
            case "PUT":
                handlePutImage(conn: conn, body: body)
            default:
                sendResponse(conn: conn, status: 405, statusText: "Method Not Allowed")
            }
            return
        }

        if path == "/api/clipboard/events" {
            guard method == "GET" else {
                sendResponse(conn: conn, status: 405, statusText: "Method Not Allowed")
                return
            }
            handleSseSubscribe(conn: conn)
            return
        }

        switch method {
        case "GET":
            handleGet(conn: conn, headers: headers)
        case "PUT":
            handlePut(conn: conn, body: body)
        default:
            sendResponse(conn: conn, status: 405, statusText: "Method Not Allowed")
        }
    }

    private func handleGet(conn: NWConnection, headers: [String: String]) {
        guard config.allowSendToPhone else {
            sendResponse(conn: conn, status: 403, statusText: "Forbidden")
            return
        }
        guard let text = storage.readText(),
              !text.isEmpty,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !text.contains("\0"),
              Data(text.utf8).count <= 65536 else {
            sendResponse(conn: conn, status: 204, statusText: "No Content")
            return
        }

        let profile = ClipboardProfileV1(text: text)
        let etag = "\"\(profile.hash)\""
        if let inm = headers["if-none-match"], inm == etag || inm == profile.hash {
            sendResponse(conn: conn, status: 304, statusText: "Not Modified", extraHeaders: ["ETag": etag])
            return
        }

        guard let jsonData = try? JSONEncoder().encode(profile) else {
            sendResponse(conn: conn, status: 500, statusText: "Internal Server Error")
            return
        }
        sendResponse(
            conn: conn,
            status: 200,
            statusText: "OK",
            extraHeaders: ["Content-Type": "application/json; charset=utf-8", "ETag": etag],
            body: jsonData
        )
    }

    private func handlePut(conn: NWConnection, body: Data) {
        guard config.allowReceiveFromPhone else {
            sendResponse(conn: conn, status: 403, statusText: "Forbidden")
            return
        }
        guard body.count <= 262144 else {
            sendResponse(conn: conn, status: 413, statusText: "Payload Too Large")
            return
        }
        guard let profile = try? JSONDecoder().decode(ClipboardProfileV1.self, from: body),
              profile.isValid() else {
            sendResponse(conn: conn, status: 400, statusText: "Bad Request")
            return
        }
        guard storage.writeText(profile.text) else {
            sendResponse(conn: conn, status: 503, statusText: "Service Unavailable")
            return
        }
        let confirmed = ClipboardProfileV1(text: profile.text, source: profile.source)
        let etag = "\"\(confirmed.hash)\""
        let respBody = (try? JSONEncoder().encode(confirmed)) ?? Data()
        sendResponse(
            conn: conn,
            status: 200,
            statusText: "OK",
            extraHeaders: ["Content-Type": "application/json; charset=utf-8", "ETag": etag],
            body: respBody
        )
    }

    private func handleGetImage(conn: NWConnection, headers: [String: String]) {
        guard config.allowSendToPhone else {
            sendResponse(conn: conn, status: 403, statusText: "Forbidden")
            return
        }
        guard let img = storage.readImageData(), !img.data.isEmpty else {
            sendResponse(conn: conn, status: 204, statusText: "No Content")
            return
        }
        let etag = "\"\(img.hash)\""
        if let inm = headers["if-none-match"], inm == etag || inm == img.hash {
            sendResponse(conn: conn, status: 304, statusText: "Not Modified", extraHeaders: ["ETag": etag])
            return
        }
        sendResponse(
            conn: conn,
            status: 200,
            statusText: "OK",
            extraHeaders: [
                "Content-Type": img.contentType,
                "ETag": etag,
                "X-Image-Hash": img.hash
            ],
            body: img.data
        )
    }

    private func handlePutImage(conn: NWConnection, body: Data) {
        guard config.allowReceiveFromPhone else {
            sendResponse(conn: conn, status: 403, statusText: "Forbidden")
            return
        }
        guard !body.isEmpty, body.count <= 6_000_000 else {
            sendResponse(conn: conn, status: 413, statusText: "Payload Too Large")
            return
        }
        guard storage.writeImageData(body) else {
            sendResponse(conn: conn, status: 400, statusText: "Bad Request")
            return
        }
        let ack = Data("{\"ok\":true,\"size\":\(body.count)}".utf8)
        sendResponse(
            conn: conn,
            status: 200,
            statusText: "OK",
            extraHeaders: ["Content-Type": "application/json; charset=utf-8"],
            body: ack
        )
    }

    private func handleSseSubscribe(conn: NWConnection) {
        let id = ObjectIdentifier(conn)
        sseClients[id] = conn
        conn.stateUpdateHandler = { [weak self] state in
            if case .cancelled = state { self?.removeSseClient(id) }
            if case .failed = state { self?.removeSseClient(id) }
        }
        let header = [
            "HTTP/1.1 200 OK",
            "Content-Type: text/event-stream; charset=utf-8",
            "Cache-Control: no-cache",
            "Connection: keep-alive",
            "",
            ": connected\n\n"
        ].joined(separator: "\r\n")
        conn.send(content: Data(header.utf8), completion: .contentProcessed { [weak self] err in
            if err != nil { self?.removeSseClient(id) }
        })
        ensureSseWatcherLocked()
    }

    private func removeSseClient(_ id: ObjectIdentifier) {
        queue.async { [weak self] in
            guard let self else { return }
            self.sseClients.removeValue(forKey: id)
            if self.sseClients.isEmpty {
                self.sseTimer?.cancel()
                self.sseTimer = nil
            }
        }
    }

    private func ensureSseWatcherLocked() {
        guard sseTimer == nil else { return }
        lastBroadcastChangeCount = storage.currentChangeCount()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 0.35, repeating: 0.35)
        timer.setEventHandler { [weak self] in
            guard let self, !self.sseClients.isEmpty else { return }
            let current = self.storage.currentChangeCount()
            guard current != self.lastBroadcastChangeCount else { return }
            self.lastBroadcastChangeCount = current
            let hasImage = self.storage.readImageData() != nil
            let kind = hasImage ? "image" : "text"
            let eventPayload = Data("event: clipboard\ndata: {\"kind\":\"\(kind)\",\"changeCount\":\(current)}\n\n".utf8)
            for (id, client) in self.sseClients {
                client.send(content: eventPayload, completion: .contentProcessed { [weak self] err in
                    if err != nil { self?.removeSseClient(id) }
                })
            }
        }
        timer.resume()
        sseTimer = timer
    }

    private func sendResponse(
        conn: NWConnection,
        status: Int,
        statusText: String,
        extraHeaders: [String: String] = [:],
        body: Data = Data()
    ) {
        var headerLines = [
            "HTTP/1.1 \(status) \(statusText)",
            "Content-Length: \(body.count)",
            "Connection: close"
        ]
        for (k, v) in extraHeaders {
            headerLines.append("\(k): \(v)")
        }
        var response = Data((headerLines.joined(separator: "\r\n") + "\r\n\r\n").utf8)
        response.append(body)
        conn.send(content: response, completion: .contentProcessed { _ in
            conn.cancel()
        })
    }

    static func discoveryProof(code: String, nonce: String, host: String, port: UInt16) -> String? {
        guard code.count >= 16, nonce.utf8.count == 64,
              nonce.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }) else { return nil }
        var ip = String(host.prefix { $0 != "%" })
        if ip.hasPrefix("::ffff:") { ip.removeFirst(7) }
        guard IPv4Address(ip) != nil else { return nil }
        let message = "zime-lan-v1\n\(nonce)\n\(ip):\(port)"
        let mac = HMAC<SHA256>.authenticationCode(for: Data(message.utf8), using: SymmetricKey(data: Data(code.utf8)))
        return Data(mac).base64EncodedString()
    }

    public static func generatePairingCode(length: Int = 24) -> String {
        guard let ptr = zime_clipboard_generate_pairing_code(UInt32(length)) else {
            return UUID().uuidString.replacingOccurrences(of: "-", with: "")
        }
        defer { zime_string_free(ptr) }
        return String(cString: ptr)
    }

    public static func localLANAddress() -> String? {
        var address: String?
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let interface = ptr.pointee
            let addrFamily = interface.ifa_addr.pointee.sa_family
            if addrFamily == UInt8(AF_INET) {
                let name = String(cString: interface.ifa_name)
                if name == "en0" || name == "en1" {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    getnameinfo(
                        interface.ifa_addr,
                        socklen_t(interface.ifa_addr.pointee.sa_len),
                        &hostname,
                        socklen_t(hostname.count),
                        nil,
                        0,
                        NI_NUMERICHOST
                    )
                    address = String(cString: hostname)
                    if name == "en0" { break }
                }
            }
        }
        return address
    }
}
