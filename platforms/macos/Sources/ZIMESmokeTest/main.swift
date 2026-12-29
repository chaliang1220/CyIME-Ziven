import Foundation
import CoreGraphics
import CoreText
import Network
import CryptoKit
import ZIMECore

@main
struct ZIMESmokeTest {
    static func main() {
        let args = CommandLine.arguments
        if args.count == 4 && args[1] == "--voice-memory" {
            let engine = RimeEngine.shared
            engine.start(sharedDataDir:args[2],userDataDir:args[3],waitForDeploy:true)
            let session = engine.createSession()
            _ = engine.selectSchema(sessionId:session,schemaId:"rime_ice")
            let code = "tuopujinshu"
            for c in code.utf8 { _ = engine.processKey(sessionId:session,keyCode:Int32(c),mask:0) }
            let before = engine.context(sessionId:session)?.candidates.map(\.text) ?? []
            print("[Voice] before",before)
            assertCondition(!before.contains("拓扑金树"),"Fixture already present")
            engine.destroySession(session)
            let memory = VoiceMemory(directory:args[3])
            let result = memory.command(["op":"correct","wrong":"拓扑金书","right":"拓扑金树"])
            assertCondition(result["pending"] as? Bool == false, "Voice merge failed: \(result)")
            assertCondition(memory.corrected("说拓扑金书") == "说拓扑金树", "Correction failed")
            assertCondition(memory.hot.contains("拓扑金树"), "Hotword missing")
            let id = engine.createSession()
            _ = engine.selectSchema(sessionId:id,schemaId:"rime_ice")
            for c in code.utf8 { _ = engine.processKey(sessionId:id,keyCode:Int32(c),mask:0) }
            let words = engine.context(sessionId:id)?.candidates.map(\.text) ?? []
            print("[Voice] candidates", words)
            assertCondition(words.contains("拓扑金树"),"Missing learned candidate")
            engine.destroySession(id)
            engine.shutdown()
            return
        }
        if args.dropFirst().first == "--clipboard-only" {
            testClipboardSyncProtocol()
            return
        }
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
        testTypingExtrasPreferences()
        testFuzzyPinyinPatcher(sharedDir: sharedDir)
        testFuzzyPinyinRuntime(sharedDir: sharedDir)
        testPairedSymbols()
        testSyncDictionaryOverwrite()
        testSyncRoleKickPreferences()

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

        func typeText(_ text: String) {
            for ch in text {
                let code = Int32(ch.unicodeScalars.first!.value)
                _ = engine.processKey(sessionId: session, keyCode: code, mask: 0)
            }
        }
        func candidateTexts() -> [String] {
            engine.context(sessionId: session)?.candidates.map(\.text) ?? []
        }
        func allCandidateTexts(limitPages: Int = 20) -> [String] {
            var texts = candidateTexts()
            var page = engine.context(sessionId: session)?.pageNo ?? 0
            var steps = 0
            while steps < limitPages, let ctx = engine.context(sessionId: session), !ctx.isLastPage,
                  engine.changePage(sessionId: session, backward: false),
                  let next = engine.context(sessionId: session), next.pageNo != page {
                texts.append(contentsOf: next.candidates.map(\.text))
                page = next.pageNo
                steps += 1
            }
            return texts
        }

        engine.clearComposition(sessionId: session)
        engine.setOption(sessionId: session, name: "_zime_calc_off", value: false)
        typeText("cC1+2")
        let calcOn = candidateTexts()
        assertCondition(calcOn.contains("3") && calcOn.contains("1+2=3"),
                        "Calculator enabled should yield result, got \(calcOn.prefix(5))")
        print("[SmokeTest] Calculator ON -> \(calcOn.prefix(2))")

        engine.clearComposition(sessionId: session)
        engine.setOption(sessionId: session, name: "_zime_calc_off", value: true)
        typeText("cC1+2")
        let calcOff = candidateTexts()
        assertCondition(!calcOff.contains("3") && !calcOff.contains("1+2=3"),
                        "Calculator disabled should not yield result, got \(calcOff.prefix(5))")

        let today = DateFormatter()
        today.locale = Locale(identifier: "en_US_POSIX")
        today.dateFormat = "yyyy-MM-dd"
        let todayText = today.string(from: Date())

        engine.clearComposition(sessionId: session)
        engine.setOption(sessionId: session, name: "_zime_datetime_off", value: false)
        typeText("rq")
        let dateOn = candidateTexts()
        assertCondition(dateOn.contains(todayText),
                        "Datetime enabled should yield '\(todayText)', got \(dateOn.prefix(5))")
        print("[SmokeTest] Datetime ON -> \(dateOn.prefix(2))")

        engine.clearComposition(sessionId: session)
        engine.setOption(sessionId: session, name: "_zime_datetime_off", value: true)
        typeText("rq")
        let dateOff = candidateTexts()
        assertCondition(!dateOff.contains(todayText),
                        "Datetime disabled should not yield '\(todayText)', got \(dateOff.prefix(5))")
        engine.setOption(sessionId: session, name: "_zime_datetime_off", value: false)

        engine.clearComposition(sessionId: session)
        engine.setOption(sessionId: session, name: "_zime_cn_en_spacer_off", value: false)
        typeText("bzhan")
        let spacerOn = allCandidateTexts()
        assertCondition(spacerOn.contains("B 站"),
                        "CN/EN spacer enabled should yield 'B 站', got \(spacerOn.prefix(10))")
        print("[SmokeTest] CN/EN spacer ON -> B 站 present")

        engine.clearComposition(sessionId: session)
        engine.setOption(sessionId: session, name: "_zime_cn_en_spacer_off", value: true)
        typeText("bzhan")
        let spacerOff = allCandidateTexts()
        assertCondition(spacerOff.contains("B站") && !spacerOff.contains("B 站"),
                        "CN/EN spacer disabled should preserve 'B站', got \(spacerOff.prefix(10))")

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
        assertCondition(decoded.typing == nil, "Mac backup should omit placeholder typing preferences")
        assertCondition(decoded.shared?.Prediction == nil && decoded.shared?.MixedInput == nil, "Mac backup should omit placeholder shared preferences")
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

        let verify = URL(string: "http://127.0.0.1:18749/api/lan/verify")!
        let nonce = String(repeating: "ab", count: 32)
        let (status, headers, _) = syncHTTP(method: "GET", url: verify, headers: ["X-ZIME-Nonce": nonce])
        let proof = HMAC<SHA256>.authenticationCode(for: Data("zime-lan-v1\n\(nonce)\n127.0.0.1:18749".utf8),
                                                    using: SymmetricKey(data: Data(pairingCode.utf8)))
        assertCondition(status == 200 && headers["x-zime-proof"] == Data(proof).base64EncodedString(),
                        "Endpoint verification failed (HTTP \(status))")
        assertCondition(syncHTTP(method: "GET", url: verify, headers: ["X-ZIME-Nonce": "bad"]).0 == 400,
                        "Malformed challenge accepted")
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
        let suite = "mesh.test." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let access = MeshAccess(defaults: defaults)
        server.meshAccess = access
        let a = access.issue("a"), b = access.issue("b")
        func request(_ token: String, method: String = "GET") -> Int {
            syncHTTP(method: method, url: url, headers: [
                "Authorization": "Basic " + Data("zime:\(token)".utf8).base64EncodedString()
            ], body: method == "PUT" ? body : nil).0
        }
        assertCondition(request(pairingCode) == 401, "Legacy credential still enabled")
        assertCondition(request(a) == 200 && request(b) == 200, "Independent grants")
        assertCondition(syncHTTP(method: "GET", url: verify, headers: [
            "X-ZIME-Nonce": nonce, "X-ZIME-Grant": String(a.prefix(13))]).0 == 200, "Individual proof")
        access.setMuted("a", true)
        assertCondition(request(a) == 200 && request(a, method: "PUT") == 403, "Receive-only")
        access.setPaused("a", true)
        access.setMuted("a", false)
        assertCondition(request(a) == 403 && request(b) == 200, "Pause isolation")
        access.setPaused("a", false)
        assertCondition(request(a) == 200, "Resume")
        access.revoke("a")
        assertCondition(request(a) == 401 && request(b) == 200, "Revocation isolation")
        let replacement = access.issue("a")
        assertCondition(request(a) == 401 && request(replacement) == 200, "Fresh grant after re-pair")
        assertCondition(MeshAccess(defaults: defaults).grants["a"] == replacement, "Persisted grant")
        print("[SmokeTest] Mesh grants PASS")
        let testDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let left = testDir.appendingPathComponent("left"), right = testDir.appendingPathComponent("right")
        try! FileManager.default.createDirectory(at:left,withIntermediateDirectories:true)
        try! FileManager.default.createDirectory(at:right,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:testDir) }
        let from = VoiceMemory(directory:left.path), to = VoiceMemory(directory:right.path)
        server.voiceMemory = to
        _ = from.command(["op":"correct","wrong":"莱茵金书","right":"莱茵金属"])
        _ = to.command(["op":"correct","wrong":"节电拓扑","right":"节点拓扑"])
        let endpoint = URL(string:"http://127.0.0.1:18749/api/voice-memory")!
        func exchange(_ token:String) -> (Int, String) {
            let (status,_,data) = syncHTTP(method:"POST",url:endpoint,headers:[
                "Authorization":"Basic " + Data("zime:\(token)".utf8).base64EncodedString()
            ],body:Data(from.wire!.utf8))
            return (status,String(decoding:data,as:UTF8.self))
        }
        assertCondition(exchange(a).0 == 401,"Revoked voice upload")
        access.setPaused("a",true)
        assertCondition(exchange(replacement).0 == 403,"Paused voice upload")
        access.setPaused("a",false)
        access.setMuted("a",true)
        let (code,reply) = exchange(replacement)
        assertCondition(code == 200 && !reply.contains("莱茵金属"),"Muted voice upload")
        _ = from.command(["op":"merge","wire":reply])
        assertCondition(from.corrected("节电拓扑") == "节点拓扑","Voice download")
        access.setMuted("a",false)
        let (_,second) = exchange(replacement)
        assertCondition(to.corrected("莱茵金书") == "莱茵金属" && second == from.wire,"Voice upload")
        assertCondition(exchange(replacement).1 == second,"Duplicate voice upload")
        print("[SmokeTest] Two-way voice memory PASS")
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

    static func testTypingExtrasPreferences() {
        print("[SmokeTest] Testing typing extras preferences...")
        let suiteName = "com.ziven.zime.smoketest.typing.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs = ZIMEPreferences(defaults: defaults)
        assertCondition(prefs.cnEnAutoSpace, "cnEnAutoSpace should default to true")
        assertCondition(prefs.datetimeCandidates, "datetimeCandidates should default to true")
        assertCondition(prefs.calculator, "calculator should default to true")
        assertCondition(!prefs.pairedSymbols, "pairedSymbols should default to false")
        assertCondition(prefs.fuzzyPinyin.isEmpty, "fuzzyPinyin should default to empty")
        assertCondition(prefs.fuzzyDoublePinyin, "fuzzyDoublePinyin should default to true")

        prefs.cnEnAutoSpace = false
        prefs.datetimeCandidates = false
        prefs.calculator = false
        prefs.pairedSymbols = true
        prefs.fuzzyPinyin = ["in_ing", "bogus", "z_zh", "z_zh"]
        assertCondition(prefs.fuzzyPinyin == ["z_zh", "in_ing"], "fuzzyPinyin didSet must normalize, got \(prefs.fuzzyPinyin)")
        prefs.fuzzyDoublePinyin = false

        let reread = ZIMEPreferences(defaults: defaults)
        assertCondition(!reread.cnEnAutoSpace && !reread.datetimeCandidates && !reread.calculator, "Disabled extras did not persist")
        assertCondition(reread.pairedSymbols, "pairedSymbols did not persist")
        assertCondition(reread.fuzzyPinyin == ["z_zh", "in_ing"], "fuzzyPinyin did not round-trip, got \(reread.fuzzyPinyin)")
        assertCondition(!reread.fuzzyDoublePinyin, "fuzzyDoublePinyin did not persist")
        print("[SmokeTest] Typing extras preferences PASS")
    }

    static func testFuzzyPinyinPatcher(sharedDir: String) {
        print("[SmokeTest] Testing fuzzy pinyin patcher...")
        assertCondition(FuzzyPinyin.normalize(["in_ing", "unknown", "z_zh", "z_zh"]) == ["z_zh", "in_ing"],
                        "FuzzyPinyin.normalize order/filter mismatch")
        let zRules = FuzzyPinyin.rules(for: ["z_zh"])
        assertCondition(zRules.contains("fuzz/^zh/z/"), "Expected penalized fuzzy rule, got \(zRules)")

        let fm = FileManager.default
        let tempRoot = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("zime-smoke-fuzzy-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: tempRoot) }
        let fakeShared = tempRoot.appendingPathComponent("shared", isDirectory: true)
        let fakeUser = tempRoot.appendingPathComponent("user", isDirectory: true)
        try! fm.createDirectory(at: fakeShared, withIntermediateDirectories: true)
        try! fm.createDirectory(at: fakeUser, withIntermediateDirectories: true)

        let schema = """
        schema:
          schema_id: rime_ice
        speller:
          algebra:
            - erase/^xx$/
            - derive/^zh/z/
            - xform/^([a-z]+)$/\\1/
          other: keep
        """
        try! schema.write(to: fakeShared.appendingPathComponent("rime_ice.schema.yaml"), atomically: true, encoding: .utf8)
        let doubleSchema = schema.replacingOccurrences(of: "rime_ice", with: "double_pinyin_flypy")
        try! doubleSchema.write(to: fakeShared.appendingPathComponent("double_pinyin_flypy.schema.yaml"), atomically: true, encoding: .utf8)
        let customURL = fakeUser.appendingPathComponent("rime_ice.custom.yaml")
        try! "patch:\n  menu/page_size: 7\n".write(to: customURL, atomically: true, encoding: .utf8)

        let applied = FuzzyPinyinPatcher.apply(
            sharedDataDir: fakeShared.path,
            userDataDir: fakeUser.path,
            fuzzyIDs: ["z_zh", "in_ing"],
            doublePinyin: true
        )
        assertCondition(applied, "Fuzzy patch should report changed files")
        let patched = try! String(contentsOf: customURL, encoding: .utf8)
        assertCondition(patched.contains("menu/page_size: 7"), "Existing custom content was not preserved")
        assertCondition(patched.contains(FuzzyPinyinPatcher.startMarker), "Missing begin marker")
        assertCondition(patched.contains("\"speller/algebra\":"), "Missing algebra key")
        assertCondition(patched.contains("\"fuzz/^zh/z/\""), "Missing z_zh fuzzy rule")
        assertCondition(patched.contains("\"fuzz/ing$/in/\""), "Missing in_ing fuzzy rule")
        let eraseIndex = patched.range(of: "\"erase/^xx$/\"")!.lowerBound
        let fuzzyIndex = patched.range(of: "\"fuzz/^zh/z/\"")!.lowerBound
        let xformIndex = patched.range(of: "xform/")!.lowerBound
        assertCondition(eraseIndex < fuzzyIndex && fuzzyIndex < xformIndex,
                        "Fuzzy rules must be inserted after erase rules and before first xform")
        let doubleCustomURL = fakeUser.appendingPathComponent("double_pinyin_flypy.custom.yaml")
        assertCondition(fm.fileExists(atPath: doubleCustomURL.path), "Double pinyin schema was not patched")

        let disabled = FuzzyPinyinPatcher.apply(
            sharedDataDir: fakeShared.path,
            userDataDir: fakeUser.path,
            fuzzyIDs: [],
            doublePinyin: true
        )
        assertCondition(disabled, "Disabling fuzzy patch should report changed files")
        let afterDisable = try! String(contentsOf: customURL, encoding: .utf8)
        assertCondition(!afterDisable.contains(FuzzyPinyinPatcher.startMarker), "Managed block was not removed")
        assertCondition(afterDisable.contains("menu/page_size: 7"), "User content was lost when removing managed block")
        assertCondition(!fm.fileExists(atPath: doubleCustomURL.path), "Empty managed custom file was not deleted")

        let explicitURL = fakeUser.appendingPathComponent("rime_ice.custom.yaml")
        let explicit = "patch:\n  \"speller/algebra\":\n    - derive/^zh/z/\n"
        try! explicit.write(to: explicitURL, atomically: true, encoding: .utf8)
        _ = FuzzyPinyinPatcher.apply(
            sharedDataDir: fakeShared.path,
            userDataDir: fakeUser.path,
            fuzzyIDs: ["z_zh"],
            doublePinyin: false
        )
        let explicitAfter = try! String(contentsOf: explicitURL, encoding: .utf8)
        assertCondition(!explicitAfter.contains(FuzzyPinyinPatcher.startMarker), "Explicit user algebra should suppress managed block")

        let realSchema = URL(fileURLWithPath: sharedDir, isDirectory: true).appendingPathComponent("rime_ice.schema.yaml")
        if let realContent = try? String(contentsOf: realSchema, encoding: .utf8) {
            let rules = FuzzyPinyinPatcher.algebraRules(from: realContent)
            assertCondition(rules != nil && !(rules ?? []).isEmpty, "Failed to parse real rime_ice schema algebra")
        }
        print("[SmokeTest] Fuzzy pinyin patcher PASS")
    }

    static func testFuzzyPinyinRuntime(sharedDir: String) {
        print("[SmokeTest] Testing fuzzy pinyin runtime deployment...")
        let fm = FileManager.default
        let tempUser = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("zime-smoke-fuzzy-runtime-\(UUID().uuidString)", isDirectory: true)
        try! fm.createDirectory(at: tempUser, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempUser) }

        let applied = FuzzyPinyinPatcher.apply(
            sharedDataDir: sharedDir,
            userDataDir: tempUser.path,
            fuzzyIDs: ["z_zh"],
            doublePinyin: false
        )
        assertCondition(applied, "Fuzzy runtime patch should be written")

        let engine = RimeEngine.shared
        engine.start(sharedDataDir: sharedDir, userDataDir: tempUser.path, waitForDeploy: true)
        defer { engine.shutdown() }
        let session = engine.createSession()
        assertCondition(session != 0, "Fuzzy runtime session creation failed")
        defer { engine.destroySession(session) }
        _ = engine.selectSchema(sessionId: session, schemaId: "rime_ice")
        engine.setOption(sessionId: session, name: "_zime_calc_off", value: true)
        for ch in "zua" {
            let code = Int32(ch.unicodeScalars.first!.value)
            _ = engine.processKey(sessionId: session, keyCode: code, mask: 0)
        }
        var texts = engine.context(sessionId: session)?.candidates.map(\.text) ?? []
        var page = engine.context(sessionId: session)?.pageNo ?? 0
        var steps = 0
        while steps < 20, let ctx = engine.context(sessionId: session), !ctx.isLastPage,
              engine.changePage(sessionId: session, backward: false),
              let next = engine.context(sessionId: session), next.pageNo != page {
            texts.append(contentsOf: next.candidates.map(\.text))
            page = next.pageNo
            steps += 1
        }
        assertCondition(texts.contains("抓"),
                        "Fuzzy z_zh deployment should make zua yield 抓, got \(texts.prefix(10))")
        print("[SmokeTest] Fuzzy pinyin runtime deployment PASS")
    }

    static func testPairedSymbols() {
        print("[SmokeTest] Testing paired symbols...")
        let asciiOpen = PairedSymbols.key(for: "(", chinesePunctuation: false)
        assertCondition(asciiOpen?.isOpening == true && asciiOpen?.pair.open == "(" && asciiOpen?.pair.close == ")", "ASCII '(' mapping mismatch")
        let asciiClose = PairedSymbols.key(for: ")", chinesePunctuation: false)
        assertCondition(asciiClose?.isOpening == false && asciiClose?.pair.close == ")", "ASCII ')' mapping mismatch")
        let cnSquare = PairedSymbols.key(for: "[", chinesePunctuation: true)
        assertCondition(cnSquare?.pair.open == "【" && cnSquare?.pair.close == "】", "Chinese '[' mapping mismatch")
        let cnBrace = PairedSymbols.key(for: "{", chinesePunctuation: true)
        assertCondition(cnBrace?.pair.open == "「" && cnBrace?.pair.close == "」", "Chinese '{' mapping mismatch")
        assertCondition(PairedSymbols.key(for: "a", chinesePunctuation: true) == nil, "Letter key must not map to pair")
        assertCondition(PairedSymbols.isEmptyPairAround(before: "（", after: "）"), "Chinese empty pair not detected")
        assertCondition(PairedSymbols.isEmptyPairAround(before: "(", after: ")"), "ASCII empty pair not detected")
        assertCondition(!PairedSymbols.isEmptyPairAround(before: "（", after: "内容）"), "Pair with inner text must not be empty")
        assertCondition(PairedSymbols.closing(forOpen: "「") == "」", "Closing lookup mismatch")
        print("[SmokeTest] Paired symbols PASS")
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

    static func testSyncDictionaryOverwrite() {
        print("[SmokeTest] Testing root-authoritative dictionary overwrite...")
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("zime-sync-dict-\(UUID().uuidString)")
        let userDir = root.appendingPathComponent("user").path
        let sharedDir = root.appendingPathComponent("shared").path
        defer { try? fm.removeItem(at: root) }
        try? fm.createDirectory(atPath: userDir, withIntermediateDirectories: true)
        try? fm.createDirectory(atPath: sharedDir, withIntermediateDirectories: true)
        try? "schema:\n  schema_id: rime_ice\nfilters:\n  - lua_filter@*pin_cand_filter\n"
            .write(toFile: (sharedDir as NSString).appendingPathComponent("rime_ice.schema.yaml"), atomically: true, encoding: .utf8)

        let cellContent = "---\nname: cell_local_abc123\nversion: \"1\"\nsort: by_weight\n...\n你好\tni hao\t1000\n"
        let dict = SyncDictionary(
            phrases: [ZIMEBackupPhrase(Code: "nihao", Text: "你好呀", Weight: 5)],
            pins: [SyncPin(code: "nihao", word: "你好", pinned_at: 10, place: 2, schema: "rime_ice")],
            hidden_words: ["坏词"],
            selected_cells: ["local_abc123"],
            custom_cells: [
                SyncCellContent(
                    id: "local_abc123",
                    name: "测试",
                    category: "同步",
                    content: cellContent,
                    english: "Hello\nTeam Spirit\n",
                    sha256: "abc",
                    count: 1
                )
            ],
            selected_english: true,
            auto_update: false
        )
        assertCondition(SyncDictionaryStore.apply(dict, userDir: userDir, sharedDataDir: sharedDir), "SyncDictionary apply failed")
        let captured = SyncDictionaryStore.capture(userDir: userDir, sharedDataDir: sharedDir)
        assertCondition(captured.phrases.count == 1 && captured.phrases[0].Text == "你好呀", "Root phrase overwrite mismatch")
        assertCondition(captured.pins.count == 1 && captured.pins[0].place == 2, "Root pins overwrite mismatch")
        assertCondition(captured.hidden_words == ["坏词"], "Root hidden list overwrite mismatch")
        assertCondition(captured.selected_cells.contains("local_abc123"), "Root selected cell mismatch")
        assertCondition(captured.custom_cells.first?.content == cellContent, "Custom cell content mismatch")
        assertCondition(captured.custom_cells.first?.english == "Hello\nTeam Spirit\n", "Custom cell English mismatch")
        assertCondition(captured.selected_english && !captured.auto_update, "Root toggles mismatch")
        let englishTable = (userDir as NSString).appendingPathComponent("user_zime_cells_en26.dict.yaml")
        let englishText = (try? String(contentsOfFile: englishTable, encoding: .utf8)) ?? ""
        assertCondition(englishText.contains("Hello\thello\t100") && englishText.contains("Team Spirit\tteamspirit\t100"), "English cell table mismatch")
        let schemaPatch = (userDir as NSString).appendingPathComponent("rime_ice.custom.yaml")
        let patchText = (try? String(contentsOfFile: schemaPatch, encoding: .utf8)) ?? ""
        assertCondition(patchText.contains("# BEGIN ZIME DICTIONARY") && patchText.contains("pin_cand_filter:") && patchText.contains("zime_hidden_filter"), "Root schema patch mismatch")

        let empty = SyncDictionary()
        assertCondition(SyncDictionaryStore.apply(empty, userDir: userDir, sharedDataDir: sharedDir), "Empty root dictionary apply failed")
        let after = SyncDictionaryStore.capture(userDir: userDir, sharedDataDir: sharedDir)
        assertCondition(after.phrases.isEmpty && after.pins.isEmpty && after.hidden_words.isEmpty, "Empty root list did not replace previous data")
        assertCondition(after.selected_cells.isEmpty && after.custom_cells.isEmpty && !after.selected_english, "Empty root cells did not replace previous cells")
        let stateDir = (userDir as NSString).appendingPathComponent("cell-dictionaries")
        assertCondition(!fm.fileExists(atPath: englishTable), "English table not removed after root disabled it")
        assertCondition(!fm.fileExists(atPath: (stateDir as NSString).appendingPathComponent("cell_local_abc123.dict.yaml")), "Stale custom cell file not removed")
        assertCondition(!fm.fileExists(atPath: (userDir as NSString).appendingPathComponent("cell_local_abc123.dict.yaml")), "Stale root cell copy not removed")
        let afterPatch = (try? String(contentsOfFile: schemaPatch, encoding: .utf8)) ?? ""
        assertCondition(!afterPatch.contains("# BEGIN ZIME DICTIONARY") && !afterPatch.contains("zime_hidden_filter"), "Root schema managed block not removed")
        print("[SmokeTest] Root-authoritative dictionary overwrite PASS")
    }

    static func testSyncRoleKickPreferences() {
        print("[SmokeTest] Testing unique root role arbitration and kick preferences...")
        let suiteName = "com.ziven.zime.syncsmoke.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let prefs = ZIMEPreferences(defaults: defaults)

        prefs.setSyncRole(.follower)
        let followerTs = prefs.syncRoleChangedAt
        assertCondition(followerTs > 0, "Role change timestamp not stamped")
        prefs.setSyncRole(.hub)
        let hubTs = prefs.syncRoleChangedAt
        assertCondition(prefs.syncDeviceRole == .hub && hubTs >= followerTs, "Root role change not persisted")

        prefs.recordFollower(id: "android-1", name: "手机", platform: "android")
        assertCondition(prefs.followerList().count == 1, "Follower not recorded")
        prefs.kickFollower(id: "android-1")
        assertCondition(prefs.syncKickedDevices.contains("android-1") && prefs.followerList().isEmpty, "Kick did not remove follower")
        prefs.recordFollower(id: "android-1", name: "手机", platform: "android")
        assertCondition(prefs.followerList().isEmpty, "Kicked follower was recorded again")
        prefs.unkickFollower(id: "android-1")
        prefs.recordFollower(id: "android-1", name: "手机", platform: "android")
        assertCondition(prefs.followerList().count == 1, "Unkicked follower not restorable")

        prefs.syncKicked = true
        prefs.autoDemoteToFollower(hubName: "手机")
        assertCondition(prefs.syncDeviceRole == .follower && prefs.syncLastHubName == "手机", "Auto-demotion did not follow new root")
        assertCondition(prefs.syncRoleChangedAt == hubTs, "Auto-demotion must preserve role timestamp")
        prefs.setSyncRole(.follower)
        assertCondition(!prefs.syncKicked && prefs.syncRoleChangedAt == hubTs, "Same-role selection should clear kicked without restamping")
        print("[SmokeTest] Unique root role arbitration PASS")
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
        let deadline = Date().addingTimeInterval(5)
        while sem.wait(timeout: .now()) != .success && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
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
