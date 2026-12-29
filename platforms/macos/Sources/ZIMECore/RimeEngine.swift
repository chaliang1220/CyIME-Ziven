import Foundation
import CLibrime

public struct RimeCandidateItem: Identifiable, Equatable {
    public let id: Int
    public let index: Int
    public let label: String
    public let text: String
    public let comment: String?
    public let isLearned: Bool

    public init(index: Int, label: String, text: String, comment: String?, isLearned: Bool = false) {
        self.id = index
        self.index = index
        self.label = label
        self.text = text
        self.comment = comment
        self.isLearned = isLearned
    }
}

public struct RimeContextSnapshot: Equatable {
    public let preedit: String
    public let cursorPos: Int
    public let selStart: Int
    public let selEnd: Int
    public let commitTextPreview: String?
    public let pageNo: Int
    public let pageSize: Int
    public let isLastPage: Bool
    public let highlightedIndex: Int
    public let candidates: [RimeCandidateItem]

    public var isEmpty: Bool {
        preedit.isEmpty && candidates.isEmpty
    }
}

public struct RimeStatusSnapshot: Equatable {
    public let schemaId: String
    public let schemaName: String
    public let isDisabled: Bool
    public let isComposing: Bool
    public let isAsciiMode: Bool
    public let isFullShape: Bool
    public let isSimplified: Bool
    public let isTraditional: Bool
    public let isAsciiPunct: Bool
}

public struct RimeSchemaItem: Identifiable, Equatable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

public final class RimeEngine {
    public static let shared = RimeEngine()

    private let queue = DispatchQueue(label: "com.ziven.zime.rime")
    private let stateLock = NSLock()
    private var api: UnsafeMutablePointer<RimeApi>?
    private var lastRecordedKey: TimeInterval = 0
    private var isStarted = false
    private var _isReady = false
    private var _cachedSchemas: [RimeSchemaItem] = []
    private var _learnedWords: Set<String> = []
    private var _rankedHotwords: [String] = []
    private var sharedDataDir: String = ""
    private var userDataDir: String = ""
    private var logDir: String?

    public var isReady: Bool {
        stateLock.lock(); defer { stateLock.unlock() }
        return _isReady
    }

    public var cachedSchemas: [RimeSchemaItem] {
        stateLock.lock(); defer { stateLock.unlock() }
        return _cachedSchemas
    }

    public var onDeployStatusChanged: ((String) -> Void)?

    private init() {}

    public func start(sharedDataDir: String, userDataDir: String, logDir: String? = nil, waitForDeploy: Bool = true) {
        queue.sync {
            if isStarted { return }
            self.sharedDataDir = sharedDataDir
            self.userDataDir = userDataDir
            self.logDir = logDir

            try? FileManager.default.createDirectory(atPath: userDataDir, withIntermediateDirectories: true)
            if let logDir {
                try? FileManager.default.createDirectory(atPath: logDir, withIntermediateDirectories: true)
            }

            guard let rimeApi = zime_rime_get_api() else {
                NSLog("[ZIME] Failed to obtain RimeApi pointer")
                return
            }
            self.api = rimeApi

            withTraits(sharedDir: sharedDataDir, userDir: userDataDir, logDir: logDir) { traitsPtr in
                rimeApi.pointee.setup(traitsPtr)
                rimeApi.pointee.initialize(traitsPtr)
            }

            _ = rimeApi.pointee.start_maintenance(1)
            if waitForDeploy {
                rimeApi.pointee.join_maintenance_thread()
            }
            isStarted = true
            let schemas = self.readSchemaListLocked(rimeApi: rimeApi)
            stateLock.lock()
            _cachedSchemas = schemas
            _isReady = true
            stateLock.unlock()
            reloadLearnedWords()
        }
    }

    public func redeploy(completion: (() -> Void)? = nil) {
        queue.async { [weak self] in
            guard let self, let rimeApi = self.api, self.isStarted else {
                completion?()
                return
            }
            DispatchQueue.main.async { self.onDeployStatusChanged?("start") }
            self.stateLock.lock()
            self._isReady = false
            self.stateLock.unlock()
            rimeApi.pointee.finalize()
            self.withTraits(sharedDir: self.sharedDataDir, userDir: self.userDataDir, logDir: self.logDir) { traitsPtr in
                rimeApi.pointee.initialize(traitsPtr)
            }
            _ = rimeApi.pointee.start_maintenance(1)
            rimeApi.pointee.join_maintenance_thread()
            let schemas = self.readSchemaListLocked(rimeApi: rimeApi)
            self.stateLock.lock()
            self._cachedSchemas = schemas
            self._isReady = true
            self.stateLock.unlock()
            DispatchQueue.main.async {
                self.onDeployStatusChanged?("success")
                completion?()
            }
        }
    }

    public func shutdown() {
        queue.sync {
            guard isStarted, let rimeApi = api else { return }
            rimeApi.pointee.finalize()
            isStarted = false
        }
    }

    /// Runs librime's native userdb sync (merges all *.userdb.txt in sync/*/ and exports current userdb snapshots).
    @discardableResult
    public func syncUserData() -> Bool {
        guard isReady else { return false }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return false }
            let ok = rimeApi.pointee.sync_user_data() != 0
            rimeApi.pointee.join_maintenance_thread()
            if ok { self.reloadLearnedWords() }
            return ok
        }
    }

    // Merge absolute counts with librime's clock. A temporary peer snapshot is
    // never exported as a second local database or reused after a deletion.
    func mergeVoiceRows(_ rows: String) -> Bool {
        guard isReady, !rows.isEmpty else { return false }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return false }
            let dir = URL(fileURLWithPath:userDataDir).appendingPathComponent("sync/peer_voice_memory")
            let file = dir.appendingPathComponent("rime_ice.userdb.txt")
            let header = "# Rime user dictionary\n#@/db_name\trime_ice\n#@/db_type\tuserdb\n#@/tick\t1\n#@/user_id\tpeer_voice_memory\n"
            do {
                try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
                try (header + rows).write(to:file,atomically:true,encoding:.utf8)
                defer { try? FileManager.default.removeItem(at:file) }
                let ok = rimeApi.pointee.sync_user_data() != 0
                rimeApi.pointee.join_maintenance_thread()
                if ok { reloadLearnedWords() }
                return ok
            } catch { return false }
        }
    }

    public func createSession() -> UInt {
        guard isReady else { return 0 }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return 0 }
            return rimeApi.pointee.create_session()
        }
    }

    public func destroySession(_ sessionId: UInt) {
        guard sessionId != 0, isReady else { return }
        queue.sync {
            guard isStarted, let rimeApi = api else { return }
            _ = rimeApi.pointee.destroy_session(sessionId)
        }
    }

    public func ensureSession(_ sessionId: UInt) -> UInt {
        guard isReady else { return 0 }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return 0 }
            if sessionId != 0 && rimeApi.pointee.find_session(sessionId) != 0 {
                return sessionId
            }
            return rimeApi.pointee.create_session()
        }
    }

    public func processKey(sessionId: UInt, keyCode: Int32, mask: Int32) -> Bool {
        guard sessionId != 0, isReady else { return false }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return false }
            let processed = rimeApi.pointee.process_key(sessionId, keyCode, mask) != 0
            let now = Date().timeIntervalSince1970
            if processed && now - lastRecordedKey >= 60 {
                lastRecordedKey = now
                UserDefaults.standard.set(Int(now * 1000), forKey: "zime.usage.rime")
            }
            return processed
        }
    }

    public func commitComposition(sessionId: UInt) -> Bool {
        guard sessionId != 0, isReady else { return false }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return false }
            return rimeApi.pointee.commit_composition(sessionId) != 0
        }
    }

    public func clearComposition(sessionId: UInt) {
        guard sessionId != 0, isReady else { return }
        queue.sync {
            guard isStarted, let rimeApi = api else { return }
            rimeApi.pointee.clear_composition(sessionId)
        }
    }

    public func consumeCommitText(sessionId: UInt) -> String? {
        guard sessionId != 0, isReady else { return nil }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return nil }
            var commit = RimeCommit()
            zime_rime_init_commit(&commit)
            guard rimeApi.pointee.get_commit(sessionId, &commit) != 0 else { return nil }
            defer { _ = rimeApi.pointee.free_commit(&commit) }
            guard let cStr = commit.text else { return nil }
            let committed = String(cString: cStr)
            if committed.count >= 2 && committed.count <= 16 {
                stateLock.lock()
                _learnedWords.insert(committed)
                if !_rankedHotwords.contains(committed) {
                    _rankedHotwords.insert(committed, at: 0)
                    if _rankedHotwords.count > 200 { _rankedHotwords.removeLast() }
                }
                stateLock.unlock()
            }
            return committed
        }
    }

    public struct LearnedWordEntry: Identifiable, Equatable {
        public let id: String
        public let code: String
        public let word: String
        public let commits: Int
        public let tick: Int64
    }

    /// 返回按「自定义短语 → 最近高频养成词」排序的个人热词表，供在线语音大模型与 AI 润色参考。
    public func topPersonalHotwords(limit: Int = 80) -> [String] {
        stateLock.lock()
        let list = _rankedHotwords
        stateLock.unlock()
        return Array(list.prefix(limit))
    }

    /// 扫描本机 userdb 快照，返回按词频与最近使用排序的个人养成词列表（供「我的输入记忆」管理面板展示）。
    public func listLearnedWords(limit: Int = 150) -> [LearnedWordEntry] {
        let dir = userDataDir
        guard !dir.isEmpty else { return [] }
        let fm = FileManager.default
        let syncRoot = (dir as NSString).appendingPathComponent("sync")
        if !fm.fileExists(atPath: syncRoot) {
            _ = syncUserData()
        }
        var byKey: [String: LearnedWordEntry] = [:]
        if let subdirs = try? fm.contentsOfDirectory(atPath: syncRoot) {
            for sub in subdirs where sub != "zime_cleanup" {
                let subPath = (syncRoot as NSString).appendingPathComponent(sub)
                guard let files = try? fm.contentsOfDirectory(atPath: subPath) else { continue }
                for f in files where f.hasSuffix(".userdb.txt") {
                    let full = (subPath as NSString).appendingPathComponent(f)
                    guard let text = try? String(contentsOfFile: full, encoding: .utf8) else { continue }
                    for line in text.split(whereSeparator: \.isNewline) {
                        if line.hasPrefix("#") { continue }
                        let cols = line.split(separator: "\t")
                        guard cols.count >= 2 else { continue }
                        let code = String(cols[0]).trimmingCharacters(in: .whitespaces)
                        let word = String(cols[1]).trimmingCharacters(in: .whitespaces)
                        guard !code.isEmpty, !word.isEmpty else { continue }
                        var commits = 0
                        var tick: Int64 = 0
                        if cols.count >= 3 {
                            for tok in cols[2].split(separator: " ") {
                                if tok.hasPrefix("c="), let c = Int(tok.dropFirst(2)) { commits = c }
                                else if tok.hasPrefix("t="), let t = Int64(tok.dropFirst(2)) { tick = t }
                            }
                        }
                        guard commits > 0 else { continue }
                        let key = "\(code)\t\(word)"
                        if let old = byKey[key] {
                            if commits > old.commits || tick > old.tick {
                                byKey[key] = LearnedWordEntry(id: key, code: code, word: word, commits: max(commits, old.commits), tick: max(tick, old.tick))
                            }
                        } else {
                            byKey[key] = LearnedWordEntry(id: key, code: code, word: word, commits: commits, tick: tick)
                        }
                    }
                }
            }
        }
        return byKey.values
            .sorted { a, b in
                if a.commits != b.commits { return a.commits > b.commits }
                return a.tick > b.tick
            }
            .prefix(limit)
            .map { $0 }
    }

    /// 删除一条误学的个人词（写入 Rime userdb tombstone `c=-1` 并触发原生 sync_user_data 立即清理）。
    @discardableResult
    public func deleteLearnedWord(code: String, word: String) -> Bool {
        let dir = userDataDir
        guard !dir.isEmpty, !code.isEmpty, !word.isEmpty else { return false }
        let cleanupDir = ((dir as NSString).appendingPathComponent("sync") as NSString).appendingPathComponent("zime_cleanup")
        try? FileManager.default.createDirectory(atPath: cleanupDir, withIntermediateDirectories: true)
        let dest = (cleanupDir as NSString).appendingPathComponent("rime_ice.userdb.txt")
        let tick = Int64(Date().timeIntervalSince1970)
        let tombstone = """
        # Rime user dictionary
        #@/db_name\trime_ice
        #@/db_type\tuserdb
        #@/rime_version\t1.11.2
        #@/tick\t\(tick)
        #@/user_id\tzime_cleanup
        \(code) \t\(word)\tc=-1 d=0 t=\(tick)
        """
        do {
            try tombstone.write(toFile: dest, atomically: true, encoding: .utf8)
            _ = syncUserData()
            reloadLearnedWords()
            return true
        } catch {
            return false
        }
    }

    public func reloadLearnedWords() {
        let dir = userDataDir
        guard !dir.isEmpty else { return }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self else { return }
            var words = Set<String>()
            var customList: [String] = []
            var userdbScored: [String: (tick: Int64, commits: Int)] = [:]
            let fm = FileManager.default

            // 1. Load custom phrases first (highest priority for cloud hotwords)
            let customPath = (dir as NSString).appendingPathComponent("custom_phrase.txt")
            if let text = try? String(contentsOfFile: customPath, encoding: .utf8) {
                for line in text.split(whereSeparator: \.isNewline) {
                    if line.hasPrefix("#") { continue }
                    let cols = line.split(separator: "\t")
                    if cols.count >= 2 {
                        let w = String(cols[0]).trimmingCharacters(in: .whitespaces)
                        if w.count >= 2 && w.count <= 12 {
                            words.insert(w)
                            customList.append(w)
                        }
                    }
                }
            }

            // 2. Load synced userdb snapshots (Mac + Android synced words with frequency & recency)
            let syncRoot = (dir as NSString).appendingPathComponent("sync")
            if let subdirs = try? fm.contentsOfDirectory(atPath: syncRoot) {
                for sub in subdirs {
                    let subPath = (syncRoot as NSString).appendingPathComponent(sub)
                    guard let files = try? fm.contentsOfDirectory(atPath: subPath) else { continue }
                    for f in files where f.hasSuffix(".userdb.txt") {
                        let full = (subPath as NSString).appendingPathComponent(f)
                        if let text = try? String(contentsOfFile: full, encoding: .utf8) {
                            for line in text.split(whereSeparator: \.isNewline) {
                                if line.hasPrefix("#") { continue }
                                let cols = line.split(separator: "\t")
                                if cols.count >= 2 {
                                    let w = String(cols[1]).trimmingCharacters(in: .whitespaces)
                                    guard w.count >= 2 && w.count <= 12 else { continue }
                                    words.insert(w)
                                    var commits = 1
                                    var tick: Int64 = 0
                                    if cols.count >= 3 {
                                        for tok in cols[2].split(separator: " ") {
                                            if tok.hasPrefix("c="), let c = Int(tok.dropFirst(2)) { commits = c }
                                            else if tok.hasPrefix("t="), let t = Int64(tok.dropFirst(2)) { tick = t }
                                        }
                                    }
                                    if commits >= 2 {
                                        if let old = userdbScored[w] {
                                            userdbScored[w] = (max(old.tick, tick), max(old.commits, commits))
                                        } else {
                                            userdbScored[w] = (tick, commits)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            let rankedUserdb = userdbScored
                .sorted { a, b in
                    if a.value.tick != b.value.tick { return a.value.tick > b.value.tick }
                    return a.value.commits > b.value.commits
                }
                .map { $0.key }

            var ordered: [String] = []
            var seen = Set<String>()
            for w in customList + rankedUserdb {
                if seen.insert(w).inserted {
                    ordered.append(w)
                    if ordered.count >= 200 { break }
                }
            }

            self.stateLock.lock()
            self._learnedWords.formUnion(words)
            self._rankedHotwords = ordered
            self.stateLock.unlock()
        }
    }

    public func context(sessionId: UInt) -> RimeContextSnapshot? {
        guard sessionId != 0, isReady else { return nil }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return nil }
            var ctx = RimeContext()
            zime_rime_init_context(&ctx)
            guard rimeApi.pointee.get_context(sessionId, &ctx) != 0 else { return nil }
            defer { _ = rimeApi.pointee.free_context(&ctx) }

            let preedit = ctx.composition.preedit.map { String(cString: $0) } ?? ""
            let preview = ctx.commit_text_preview.map { String(cString: $0) }
            let count = Int(ctx.menu.num_candidates)

            var selectKeyChars: [Character] = []
            if let sk = ctx.menu.select_keys {
                selectKeyChars = Array(String(cString: sk))
            }

            stateLock.lock()
            let learnedSnapshot = _learnedWords
            stateLock.unlock()

            var items: [RimeCandidateItem] = []
            if count > 0, let rawCandidates = ctx.menu.candidates {
                items.reserveCapacity(count)
                for i in 0..<count {
                    let cand = rawCandidates[i]
                    let text = cand.text.map { String(cString: $0) } ?? ""
                    let comment = cand.comment.map { String(cString: $0) }
                    let label: String
                    if let labelsPtr = ctx.select_labels, let lbl = labelsPtr[i] {
                        label = String(cString: lbl)
                    } else if i < selectKeyChars.count {
                        label = String(selectKeyChars[i])
                    } else {
                        label = "\(i + 1)"
                    }
                    let learned = text.count >= 2 && learnedSnapshot.contains(text)
                    items.append(RimeCandidateItem(index: i, label: label, text: text, comment: comment, isLearned: learned))
                }
            }

            return RimeContextSnapshot(
                preedit: preedit,
                cursorPos: Int(ctx.composition.cursor_pos),
                selStart: Int(ctx.composition.sel_start),
                selEnd: Int(ctx.composition.sel_end),
                commitTextPreview: preview,
                pageNo: Int(ctx.menu.page_no),
                pageSize: Int(ctx.menu.page_size),
                isLastPage: ctx.menu.is_last_page != 0,
                highlightedIndex: Int(ctx.menu.highlighted_candidate_index),
                candidates: items
            )
        }
    }

    public func status(sessionId: UInt) -> RimeStatusSnapshot? {
        guard sessionId != 0, isReady else { return nil }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return nil }
            var st = RimeStatus()
            zime_rime_init_status(&st)
            guard rimeApi.pointee.get_status(sessionId, &st) != 0 else { return nil }
            defer { _ = rimeApi.pointee.free_status(&st) }

            return RimeStatusSnapshot(
                schemaId: st.schema_id.map { String(cString: $0) } ?? "",
                schemaName: st.schema_name.map { String(cString: $0) } ?? "",
                isDisabled: st.is_disabled != 0,
                isComposing: st.is_composing != 0,
                isAsciiMode: st.is_ascii_mode != 0,
                isFullShape: st.is_full_shape != 0,
                isSimplified: st.is_simplified != 0,
                isTraditional: st.is_traditional != 0,
                isAsciiPunct: st.is_ascii_punct != 0
            )
        }
    }

    public func setOption(sessionId: UInt, name: String, value: Bool) {
        guard sessionId != 0, isReady else { return }
        queue.sync {
            guard isStarted, let rimeApi = api else { return }
            name.withCString { cName in
                rimeApi.pointee.set_option(sessionId, cName, value ? 1 : 0)
            }
        }
    }

    public func getOption(sessionId: UInt, name: String) -> Bool {
        guard sessionId != 0, isReady else { return false }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return false }
            return name.withCString { cName in
                rimeApi.pointee.get_option(sessionId, cName) != 0
            }
        }
    }

    public func selectCandidateOnCurrentPage(sessionId: UInt, index: Int) -> Bool {
        guard sessionId != 0, isReady else { return false }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return false }
            if let fn = rimeApi.pointee.select_candidate_on_current_page {
                return fn(sessionId, index) != 0
            }
            // Fallback: send digit key 1..9
            if index >= 0 && index < 9 {
                let digitKey = Int32(0x31 + index)
                return rimeApi.pointee.process_key(sessionId, digitKey, 0) != 0
            }
            return false
        }
    }

    public func changePage(sessionId: UInt, backward: Bool) -> Bool {
        guard sessionId != 0, isReady else { return false }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return false }
            if let fn = rimeApi.pointee.change_page {
                return fn(sessionId, backward ? 1 : 0) != 0
            }
            let key = backward ? RimeKeyCodeMap.XK_Page_Up : RimeKeyCodeMap.XK_Page_Down
            return rimeApi.pointee.process_key(sessionId, key, 0) != 0
        }
    }

    public func availableSchemas() -> [RimeSchemaItem] {
        queue.sync {
            guard isStarted, let rimeApi = api else { return [] }
            let schemas = readSchemaListLocked(rimeApi: rimeApi)
            stateLock.lock()
            _cachedSchemas = schemas
            stateLock.unlock()
            return schemas
        }
    }

    private func readSchemaListLocked(rimeApi: UnsafeMutablePointer<RimeApi>) -> [RimeSchemaItem] {
        var list = RimeSchemaList()
        guard rimeApi.pointee.get_schema_list(&list) != 0 else { return [] }
        defer { rimeApi.pointee.free_schema_list(&list) }
        guard list.size > 0, let ptr = list.list else { return [] }
        var result: [RimeSchemaItem] = []
        for i in 0..<list.size {
            let item = ptr[i]
            let id = item.schema_id.map { String(cString: $0) } ?? ""
            let name = item.name.map { String(cString: $0) } ?? id
            if !id.isEmpty {
                result.append(RimeSchemaItem(id: id, name: name))
            }
        }
        return result
    }

    public func selectSchema(sessionId: UInt, schemaId: String) -> Bool {
        guard sessionId != 0, isReady else { return false }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return false }
            return schemaId.withCString { cId in
                rimeApi.pointee.select_schema(sessionId, cId) != 0
            }
        }
    }

    private func withTraits(
        sharedDir: String,
        userDir: String,
        logDir: String?,
        body: (UnsafeMutablePointer<RimeTraits>) -> Void
    ) {
        sharedDir.withCString { cShared in
            userDir.withCString { cUser in
                "ZIME".withCString { cDistName in
                    "ZIME".withCString { cDistCode in
                        "0.1.0".withCString { cDistVer in
                            "rime.zime".withCString { cAppName in
                                var traits = RimeTraits()
                                zime_rime_init_traits(&traits)
                                traits.shared_data_dir = cShared
                                traits.user_data_dir = cUser
                                traits.distribution_name = cDistName
                                traits.distribution_code_name = cDistCode
                                traits.distribution_version = cDistVer
                                traits.app_name = cAppName
                                traits.min_log_level = 2 // ERROR only
                                if let logDir {
                                    logDir.withCString { cLog in
                                        traits.log_dir = cLog
                                        body(&traits)
                                    }
                                } else {
                                    "".withCString { cEmpty in
                                        traits.log_dir = cEmpty
                                        body(&traits)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
