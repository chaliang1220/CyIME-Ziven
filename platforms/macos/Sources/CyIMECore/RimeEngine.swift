import Foundation
import CLibrime

public struct RimeCandidateItem: Identifiable, Equatable {
    public let id: Int
    public let index: Int
    public let label: String
    public let text: String
    public let comment: String?

    public init(index: Int, label: String, text: String, comment: String?) {
        self.id = index
        self.index = index
        self.label = label
        self.text = text
        self.comment = comment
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

    private let queue = DispatchQueue(label: "com.cyletix.cyime.rime")
    private let stateLock = NSLock()
    private var api: UnsafeMutablePointer<RimeApi>?
    private var isStarted = false
    private var _isReady = false
    private var _cachedSchemas: [RimeSchemaItem] = []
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

            guard let rimeApi = cyime_rime_get_api() else {
                NSLog("[CyIME] Failed to obtain RimeApi pointer")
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
        }
    }

    public func redeploy(completion: (() -> Void)? = nil) {
        queue.async { [weak self] in
            guard let self, let rimeApi = self.api, self.isStarted else {
                completion?()
                return
            }
            DispatchQueue.main.async { self.onDeployStatusChanged?("start") }
            rimeApi.pointee.finalize()
            self.withTraits(sharedDir: self.sharedDataDir, userDir: self.userDataDir, logDir: self.logDir) { traitsPtr in
                rimeApi.pointee.initialize(traitsPtr)
            }
            _ = rimeApi.pointee.start_maintenance(1)
            rimeApi.pointee.join_maintenance_thread()
            let schemas = self.readSchemaListLocked(rimeApi: rimeApi)
            self.stateLock.lock()
            self._cachedSchemas = schemas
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

    public func createSession() -> UInt {
        queue.sync {
            guard isStarted, let rimeApi = api else { return 0 }
            return rimeApi.pointee.create_session()
        }
    }

    public func destroySession(_ sessionId: UInt) {
        guard sessionId != 0 else { return }
        queue.sync {
            guard isStarted, let rimeApi = api else { return }
            _ = rimeApi.pointee.destroy_session(sessionId)
        }
    }

    public func ensureSession(_ sessionId: UInt) -> UInt {
        queue.sync {
            guard isStarted, let rimeApi = api else { return 0 }
            if sessionId != 0 && rimeApi.pointee.find_session(sessionId) != 0 {
                return sessionId
            }
            return rimeApi.pointee.create_session()
        }
    }

    public func processKey(sessionId: UInt, keyCode: Int32, mask: Int32) -> Bool {
        guard sessionId != 0 else { return false }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return false }
            return rimeApi.pointee.process_key(sessionId, keyCode, mask) != 0
        }
    }

    public func commitComposition(sessionId: UInt) -> Bool {
        guard sessionId != 0 else { return false }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return false }
            return rimeApi.pointee.commit_composition(sessionId) != 0
        }
    }

    public func clearComposition(sessionId: UInt) {
        guard sessionId != 0 else { return }
        queue.sync {
            guard isStarted, let rimeApi = api else { return }
            rimeApi.pointee.clear_composition(sessionId)
        }
    }

    public func consumeCommitText(sessionId: UInt) -> String? {
        guard sessionId != 0 else { return nil }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return nil }
            var commit = RimeCommit()
            cyime_rime_init_commit(&commit)
            guard rimeApi.pointee.get_commit(sessionId, &commit) != 0 else { return nil }
            defer { _ = rimeApi.pointee.free_commit(&commit) }
            guard let cStr = commit.text else { return nil }
            return String(cString: cStr)
        }
    }

    public func context(sessionId: UInt) -> RimeContextSnapshot? {
        guard sessionId != 0 else { return nil }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return nil }
            var ctx = RimeContext()
            cyime_rime_init_context(&ctx)
            guard rimeApi.pointee.get_context(sessionId, &ctx) != 0 else { return nil }
            defer { _ = rimeApi.pointee.free_context(&ctx) }

            let preedit = ctx.composition.preedit.map { String(cString: $0) } ?? ""
            let preview = ctx.commit_text_preview.map { String(cString: $0) }
            let count = Int(ctx.menu.num_candidates)

            var selectKeyChars: [Character] = []
            if let sk = ctx.menu.select_keys {
                selectKeyChars = Array(String(cString: sk))
            }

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
                    items.append(RimeCandidateItem(index: i, label: label, text: text, comment: comment))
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
        guard sessionId != 0 else { return nil }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return nil }
            var st = RimeStatus()
            cyime_rime_init_status(&st)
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
        guard sessionId != 0 else { return }
        queue.sync {
            guard isStarted, let rimeApi = api else { return }
            name.withCString { cName in
                rimeApi.pointee.set_option(sessionId, cName, value ? 1 : 0)
            }
        }
    }

    public func getOption(sessionId: UInt, name: String) -> Bool {
        guard sessionId != 0 else { return false }
        return queue.sync {
            guard isStarted, let rimeApi = api else { return false }
            return name.withCString { cName in
                rimeApi.pointee.get_option(sessionId, cName) != 0
            }
        }
    }

    public func selectCandidateOnCurrentPage(sessionId: UInt, index: Int) -> Bool {
        guard sessionId != 0 else { return false }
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
        guard sessionId != 0 else { return false }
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
        guard sessionId != 0 else { return false }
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
                "CyIME".withCString { cDistName in
                    "CyIME".withCString { cDistCode in
                        "0.1.0".withCString { cDistVer in
                            "rime.cyime".withCString { cAppName in
                                var traits = RimeTraits()
                                cyime_rime_init_traits(&traits)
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
