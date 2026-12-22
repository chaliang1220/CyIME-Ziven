import Foundation
import CoreGraphics
import CoreText
import Network
import ZIMECore

@main
struct ZIMESmokeTest {
    static func main() {
        let args = CommandLine.arguments
        guard args.count >= 3 else {
            fputs("Usage: ZIMESmokeTest <shared_data_dir> <user_data_dir>\n", stderr)
            exit(2)
        }
        let sharedDir = args[1]
        let userDir = args[2]

        testRimeEngine(sharedDir: sharedDir, userDir: userDir)
        testPortableBackup(userDir: userDir)
        testClipboardSyncProtocol()
        testOfflineOCR()
        testAppSwitchPreferences()

        print("[SmokeTest] ALL PHASE 1, 2 & 3 TESTS PASSED!")
    }

    static func testRimeEngine(sharedDir: String, userDir: String) {
        print("[SmokeTest] 1/3 Testing RimeEngine...")
        let engine = RimeEngine.shared
        engine.start(sharedDataDir: sharedDir, userDataDir: userDir, waitForDeploy: true)

        let schemas = engine.availableSchemas()
        print("[SmokeTest] Available schemas (\(schemas.count)): \(schemas.map { $0.id }.joined(separator: ", "))")
        assertCondition(!schemas.isEmpty, "No schemas deployed")

        let session = engine.createSession()
        assertCondition(session != 0, "Could not create Rime session")
        defer {
            engine.destroySession(session)
            engine.shutdown()
        }

        _ = engine.selectSchema(sessionId: session, schemaId: "rime_ice")
        for ch in "nihao" {
            let code = Int32(ch.unicodeScalars.first!.value)
            assertCondition(engine.processKey(sessionId: session, keyCode: code, mask: 0), "Key '\(ch)' not handled")
        }
        guard let ctx = engine.context(sessionId: session), !ctx.candidates.isEmpty else {
            fail("No candidates for 'nihao'")
        }
        print("[SmokeTest] Preedit='\(ctx.preedit)' Top=\(ctx.candidates.prefix(3).map { $0.text }.joined(separator: ","))")

        _ = engine.processKey(sessionId: session, keyCode: RimeKeyCodeMap.XK_space, mask: 0)
        let committed = engine.consumeCommitText(sessionId: session) ?? ""
        assertCondition(committed == "你好", "Expected '你好', got '\(committed)'")
        print("[SmokeTest] RimeEngine PASS")
    }

    static func testPortableBackup(userDir: String) {
        print("[SmokeTest] 2/3 Testing ZIME Portable Backup v1...")
        let suiteName = "com.ziven.zime.smoketest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs = ZIMEPreferences(defaults: defaults)
        let androidJSON = """
        {
          "schema": 1,
          "source": "android",
          "preferences": null,
          "typing": {
            "Prediction": true,
            "Continuous": true,
            "MixedInput": true,
            "NeighborCorrection": true
          },
          "shared": {
            "Theme": "dark",
            "FontSize": 18,
            "CandidateComments": "show",
            "PreeditPosition": "candidate",
            "TraditionalOutput": true,
            "ChinesePunctuation": false
          },
          "phrases": [
            { "Code": "dz", "Text": "北京市海淀区", "Weight": 10 },
            { "Code": "yx", "Text": "test@example.com" }
          ]
        }
        """

        let summary = try! PortableBackupManager.importJSONData(Data(androidJSON.utf8), into: prefs, userDataDir: userDir)
        assertCondition(summary.appliedPreferences, "Preferences not applied")
        assertCondition(summary.importedPhrases == 2, "Expected 2 imported phrases, got \(summary.importedPhrases)")
        assertCondition(prefs.theme == .dark, "Expected dark theme")
        assertCondition(prefs.fontSize == 18, "Expected fontSize 18")
        assertCondition(prefs.traditionalOutput == true, "Expected traditionalOutput true")
        assertCondition(prefs.chinesePunctuation == false, "Expected chinesePunctuation false")
        assertCondition(prefs.neighborCorrection == true, "Expected neighborCorrection true")

        let exportedData = try! PortableBackupManager.exportJSONData(prefs: prefs, userDataDir: userDir)
        let decoded = try! JSONDecoder().decode(ZIMEPortableBackup.self, from: exportedData)
        assertCondition(decoded.schema == 1, "Exported schema != 1")
        assertCondition(decoded.source == "macos", "Exported source != macos")
        assertCondition(decoded.phrases.count == 2, "Exported phrases count != 2")
        print("[SmokeTest] Portable Backup v1 PASS")
    }

    static func testClipboardSyncProtocol() {
        print("[SmokeTest] 3/3 Testing LAN Clipboard Sync (protocol/clipboard-v1)...")
        let pairingCode = ClipboardSyncServer.generatePairingCode(length: 24)
        let storage = InMemoryClipboardStorage(initialText: nil)
        let server = ClipboardSyncServer(
            storage: storage,
            config: .init(port: 18749, pairingCode: pairingCode, allowSendToPhone: true, allowReceiveFromPhone: true, bindLocalhostOnly: true)
        )

        var isReady = false
        server.onStatusChanged = { running, _ in
            if running { isReady = true }
        }
        try! server.start()
        defer { server.stop() }
        let deadline = Date().addingTimeInterval(3.0)
        while !isReady && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        assertCondition(isReady, "ClipboardSyncServer failed to start")

        let url = URL(string: "http://127.0.0.1:18749/api/clipboard")!
        let authHeader = "Basic " + Data("zime:\(pairingCode)".utf8).base64EncodedString()

        // 1. Unauthorized -> 401
        let (s1, _, _) = syncHTTP(method: "GET", url: url, headers: [:])
        assertCondition(s1 == 401, "Expected 401, got \(s1)")

        // 2. Empty clipboard -> 204
        let (s2, _, _) = syncHTTP(method: "GET", url: url, headers: ["Authorization": authHeader])
        assertCondition(s2 == 204, "Expected 204, got \(s2)")

        // 3. PUT valid text -> 200 & storage updated
        let payload = ClipboardProfileV1(text: "你好 ZIME 跨端同步 🚀", source: "Android-Test")
        let body = try! JSONEncoder().encode(payload)
        let (s3, h3, d3) = syncHTTP(method: "PUT", url: url, headers: ["Authorization": authHeader, "Content-Type": "application/json"], body: body)
        assertCondition(s3 == 200, "Expected 200 on PUT, got \(s3)")
        assertCondition(storage.readText() == payload.text, "Storage did not receive text")
        let putResp = try! JSONDecoder().decode(ClipboardProfileV1.self, from: d3)
        assertCondition(putResp.hash == payload.hash, "PUT response hash mismatch")
        let etag = h3["ETag"] ?? h3["etag"] ?? ""
        assertCondition(!etag.isEmpty, "Missing ETag on PUT response")

        // 4. GET with If-None-Match -> 304
        let (s4, _, _) = syncHTTP(method: "GET", url: url, headers: ["Authorization": authHeader, "If-None-Match": etag])
        assertCondition(s4 == 304, "Expected 304 on ETag match, got \(s4)")

        // 5. GET fresh -> 200 with matching text
        let (s5, _, d5) = syncHTTP(method: "GET", url: url, headers: ["Authorization": authHeader])
        assertCondition(s5 == 200, "Expected 200 on GET, got \(s5)")
        let getResp = try! JSONDecoder().decode(ClipboardProfileV1.self, from: d5)
        assertCondition(getResp.text == payload.text && getResp.isValid(), "GET response invalid")

        // 6. Negative Content-Length -> 400, server must survive (regression: crash before auth)
        let negResp = rawHTTPRequest(port: 18749, request: "PUT /api/clipboard HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Length: -1\r\n\r\n")
        assertCondition(negResp?.hasPrefix("HTTP/1.1 400") == true, "Expected 400 for negative Content-Length, got: \(negResp ?? "<no response>")")

        // 7. Oversized Content-Length -> 413 before buffering
        let bigResp = rawHTTPRequest(port: 18749, request: "PUT /api/clipboard HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Length: 999999999999\r\n\r\n")
        assertCondition(bigResp?.hasPrefix("HTTP/1.1 413") == true, "Expected 413 for oversized Content-Length, got: \(bigResp ?? "<no response>")")

        // 8. Server still alive after malformed requests
        let (s8, _, _) = syncHTTP(method: "GET", url: url, headers: ["Authorization": authHeader])
        assertCondition(s8 == 200 || s8 == 304, "Server died after malformed requests, got \(s8)")

        print("[SmokeTest] Clipboard Sync v1 PASS")
    }

    static func rawHTTPRequest(port: UInt16, request: String) -> String? {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { return nil }
        let conn = NWConnection(host: "127.0.0.1", port: nwPort, using: .tcp)
        let sem = DispatchSemaphore(value: 0)
        var response = Data()
        conn.stateUpdateHandler = { state in
            switch state {
            case .ready:
                conn.send(content: Data(request.utf8), completion: .contentProcessed { _ in })
            case .failed, .cancelled:
                sem.signal()
            default:
                break
            }
        }
        func receiveMore() {
            conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, isComplete, error in
                if let data { response.append(data) }
                if isComplete || error != nil {
                    sem.signal()
                } else {
                    receiveMore()
                }
            }
        }
        conn.start(queue: DispatchQueue(label: "smoke.raw-http"))
        receiveMore()
        _ = sem.wait(timeout: .now() + 5)
        conn.cancel()
        return String(data: response, encoding: .utf8)
    }

    static func testAppSwitchPreferences() {
        print("[SmokeTest] 5/5 Testing per-app auto switch preferences...")
        let suiteName = "com.ziven.zime.smoketest.appswitch.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs = ZIMEPreferences(defaults: defaults)
        assertCondition(!prefs.appSwitchEnabled, "App switch should default to off")
        assertCondition(prefs.appSwitchRules.isEmpty, "App switch rules should default to empty")

        let rules = [
            AppSwitchRule(bundleId: "com.apple.Terminal", name: "终端", mode: .english),
            AppSwitchRule(bundleId: "com.apple.Notes", name: "备忘录", mode: .chinese),
        ]
        prefs.appSwitchEnabled = true
        prefs.appSwitchRules = rules
        assertCondition(prefs.appSwitchMode(forBundleId: "com.apple.Terminal") == .english, "Terminal rule missing")
        assertCondition(prefs.appSwitchMode(forBundleId: "com.apple.Notes") == .chinese, "Notes rule missing")
        assertCondition(prefs.appSwitchMode(forBundleId: "com.unknown.app") == nil, "Unknown app should not match")

        let reread = ZIMEPreferences(defaults: defaults)
        assertCondition(reread.appSwitchEnabled, "Enabled flag did not persist")
        assertCondition(reread.appSwitchRules == rules, "Rules did not round-trip through defaults")

        let dirty = """
        [
          {"bundleId":" com.apple.Terminal ","name":"","mode":"english"},
          {"bundleId":"com.apple.Terminal","name":"dup","mode":"chinese"},
          {"bundleId":"bad id","name":"bad","mode":"english"},
          {"bundleId":"com.example.badmode","mode":"klingon"},
          {"bundleId":"com.apple.Notes","mode":"chinese"}
        ]
        """
        let parsed = ZIMEPreferences.parseAppSwitchRules(dirty)
        assertCondition(parsed.count == 2, "Expected 2 valid unique rules, got \(parsed.count)")
        assertCondition(parsed[0].bundleId == "com.apple.Terminal" && parsed[0].name == "com.apple.Terminal" && parsed[0].mode == .english,
                        "First parsed rule mismatch: \(parsed[0])")
        assertCondition(parsed[1].bundleId == "com.apple.Notes" && parsed[1].mode == .chinese,
                        "Second parsed rule mismatch: \(parsed[1])")
        assertCondition(ZIMEPreferences.parseAppSwitchRules("not json").isEmpty, "Malformed rules must be ignored")
        print("[SmokeTest] Per-app auto switch preferences PASS")
    }

    static func testOfflineOCR() {
        print("[SmokeTest] 4/4 Testing Offline Vision OCR (zh-Hans + en-US)...")
        let width = 600
        let height = 140
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            fail("Failed to create CGContext for OCR test")
        }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

        let font = CTFontCreateWithName("PingFangSC-Semibold" as CFString, 42, nil)
        let attrs: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        ]
        let attrStr = CFAttributedStringCreate(nil, "你好 ZIME 离线识字" as CFString, attrs as CFDictionary)!
        let line = CTLineCreateWithAttributedString(attrStr)
        ctx.textPosition = CGPoint(x: 32, y: 52)
        CTLineDraw(line, ctx)

        guard let img = ctx.makeImage() else {
            fail("Failed to create CGImage for OCR test")
        }
        let text = try! ScreenOCRService.recognizeText(from: img)
        print("[SmokeTest] OCR recognized: '\(text)'")
        assertCondition(text.contains("你好") && text.contains("ZIME"), "Unexpected OCR result: \(text)")
        print("[SmokeTest] Offline Vision OCR PASS")
    }

    static func syncHTTP(method: String, url: URL, headers: [String: String], body: Data? = nil) -> (Int, [String: String], Data) {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.httpBody = body
        req.cachePolicy = .reloadIgnoringLocalCacheData
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }

        let sem = DispatchSemaphore(value: 0)
        var statusCode = -1
        var respHeaders: [String: String] = [:]
        var respData = Data()

        let task = URLSession.shared.dataTask(with: req) { data, resp, _ in
            if let http = resp as? HTTPURLResponse {
                statusCode = http.statusCode
                for (k, v) in http.allHeaderFields {
                    respHeaders["\(k)".lowercased()] = "\(v)"
                }
            }
            if let data { respData = data }
            sem.signal()
        }
        task.resume()
        _ = sem.wait(timeout: .now() + 5)
        return (statusCode, respHeaders, respData)
    }

    static func assertCondition(_ cond: Bool, _ msg: String) {
        if !cond { fail(msg) }
    }

    static func fail(_ msg: String) -> Never {
        fputs("[SmokeTest] FAIL: \(msg)\n", stderr)
        exit(1)
    }
}
