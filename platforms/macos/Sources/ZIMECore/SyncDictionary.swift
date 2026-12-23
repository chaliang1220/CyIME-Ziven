import Foundation

public struct SyncPin: Codable, Equatable {
    public var code: String
    public var word: String
    public var pinned_at: Int
    public var place: Int
    public var schema: String

    public init(code: String, word: String, pinned_at: Int = 0, place: Int = 0, schema: String = "") {
        self.code = code
        self.word = word
        self.pinned_at = pinned_at
        self.place = place
        self.schema = schema
    }
}

public struct SyncCellContent: Codable, Equatable {
    public var id: String
    public var name: String
    public var category: String
    public var content: String
    public var english: String
    public var stroke: String
    public var sha256: String
    public var count: Int
    public var skipped: Int
    public var source_url: String
    public var annotated: Int
    public var known: Int
    public var readings_checked: Bool
    public var weights_kept: Bool
    public var weight_format: Int

    public init(
        id: String,
        name: String = "",
        category: String = "",
        content: String = "",
        english: String = "",
        stroke: String = "",
        sha256: String = "",
        count: Int = 0,
        skipped: Int = 0,
        source_url: String = "",
        annotated: Int = 0,
        known: Int = 0,
        readings_checked: Bool = false,
        weights_kept: Bool = true,
        weight_format: Int = 3
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.content = content
        self.english = english
        self.stroke = stroke
        self.sha256 = sha256
        self.count = count
        self.skipped = skipped
        self.source_url = source_url
        self.annotated = annotated
        self.known = known
        self.readings_checked = readings_checked
        self.weights_kept = weights_kept
        self.weight_format = weight_format
    }
}

public struct SyncDictionary: Codable, Equatable {
    public var phrases: [ZIMEBackupPhrase]
    public var pins: [SyncPin]
    public var hidden_words: [String]
    public var selected_cells: [String]
    public var custom_cells: [SyncCellContent]
    public var selected_english: Bool
    public var auto_update: Bool

    public init(
        phrases: [ZIMEBackupPhrase] = [],
        pins: [SyncPin] = [],
        hidden_words: [String] = [],
        selected_cells: [String] = [],
        custom_cells: [SyncCellContent] = [],
        selected_english: Bool = false,
        auto_update: Bool = true
    ) {
        self.phrases = phrases
        self.pins = pins
        self.hidden_words = hidden_words
        self.selected_cells = selected_cells
        self.custom_cells = custom_cells
        self.selected_english = selected_english
        self.auto_update = auto_update
    }
}

public struct SyncFollower: Codable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var platform: String
    public var last_seen: Int64

    public init(id: String, name: String = "", platform: String = "", last_seen: Int64 = 0) {
        self.id = id
        self.name = name
        self.platform = platform
        self.last_seen = last_seen
    }
}

public enum SyncDictionaryStore {
    private static let managedStart = "# BEGIN ZIME DICTIONARY"
    private static let managedEnd = "# END ZIME DICTIONARY"

    public static func canonicalCellId(_ raw: String) -> String {
        var id = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if id.hasPrefix("cell_") { id = String(id.dropFirst("cell_".count)) }
        if id.hasPrefix("custom_sogou_") || id.hasPrefix("custom_local_") {
            id = String(id.dropFirst("custom_".count))
        }
        return id
    }

    private static func readLines(_ path: String) -> [String] {
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }
        return text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
    }

    private static func writeAtomic(_ path: String, _ text: String) throws {
        let url = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    private static func readJSONDictionary(_ path: String) -> [String: Any]? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return obj
    }

    private static func stringArray(_ value: Any?) -> [String] {
        (value as? [Any])?.compactMap { $0 as? String } ?? []
    }

    private static func intValue(_ value: Any?, _ fallback: Int = 0) -> Int {
        if let n = value as? NSNumber { return n.intValue }
        if let s = value as? String, let n = Int(s) { return n }
        return fallback
    }

    private static func boolValue(_ value: Any?, _ fallback: Bool = false) -> Bool {
        if let b = value as? Bool { return b }
        if let n = value as? NSNumber { return n.boolValue }
        return fallback
    }

    private static func encodeState(_ object: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]) else {
            return "{}"
        }
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    private static func readEnabledIds(userDir: String) -> [String] {
        let lines = readLines((userDir as NSString).appendingPathComponent("rime_ice.dict.yaml"))
        var out: [String] = []
        var inImports = false
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if !inImports {
                if trimmed == "import_tables:" { inImports = true }
                continue
            }
            if trimmed.hasPrefix("- ") {
                let id = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines)
                if id.contains("/") { continue }
                let normalized = id.hasPrefix("cell_") ? id : "cell_builtin_\(id)"
                let canonical = canonicalCellId(normalized)
                if !out.contains(canonical) { out.append(canonical) }
            } else if trimmed.isEmpty || trimmed.hasPrefix("#") {
                continue
            } else {
                break
            }
        }
        return out
    }

    private static func catalogEntries(sharedDataDir: String) -> [(id: String, androidId: String, name: String, category: String)] {
        let manifestPath = (sharedDataDir as NSString).appendingPathComponent("manifest.json")
        if let data = try? Data(contentsOf: URL(fileURLWithPath: manifestPath)),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let list = obj["builtin_cell_dictionaries"] as? [[String: Any]], !list.isEmpty {
            let mapped = list.compactMap { entry -> (id: String, androidId: String, name: String, category: String)? in
                guard let macId = entry["mac_id"] as? String,
                      let androidId = entry["android_id"] as? String else { return nil }
                return (canonicalCellId(macId), androidId, entry["name"] as? String ?? macId, entry["category"] as? String ?? "内置词库")
            }
            if !mapped.isEmpty { return mapped }
        }
        return CellDictionaryManager.builtinCatalog.map {
            (canonicalCellId($0.id), $0.androidId, $0.name, $0.category)
        }
    }

    private static func countEntries(path: String) -> Int {
        let lines = readLines(path)
        var inBody = false
        var count = 0
        for line in lines {
            if !inBody {
                if line.trimmingCharacters(in: .whitespaces) == "..." { inBody = true }
                continue
            }
            let t = line.trimmingCharacters(in: .whitespaces)
            if !t.isEmpty && !t.hasPrefix("#") && t.contains("\t") { count += 1 }
        }
        return count
    }

    private static func installedEntry(
        id: String,
        name: String,
        category: String,
        count: Int,
        skipped: Int = 0,
        sourceUrl: String = "",
        sha256: String = "",
        english: Int = 0,
        stroke: Int = 0,
        annotated: Int = 0,
        known: Int = 0,
        readingsChecked: Bool = false,
        weightsKept: Bool = true,
        weightFormat: Int = 3
    ) -> [String: Any] {
        [
            "id": id,
            "name": name,
            "category": category,
            "count": count,
            "skipped": skipped,
            "sourceUrl": sourceUrl,
            "sha256": sha256,
            "english": english,
            "stroke": stroke,
            "annotated": annotated,
            "known": known,
            "readingsChecked": readingsChecked,
            "weightsKept": weightsKept,
            "weightFormat": weightFormat
        ]
    }

    private static func contentText(_ dict: SyncDictionary, id: String, userDir: String) -> String {
        let statePath = (userDir as NSString).appendingPathComponent("cell-dictionaries/cell_\(id).dict.yaml")
        if let text = try? String(contentsOfFile: statePath, encoding: .utf8), !text.isEmpty { return text }
        let rootPath = (userDir as NSString).appendingPathComponent("cell_\(id).dict.yaml")
        if let text = try? String(contentsOfFile: rootPath, encoding: .utf8), !text.isEmpty { return text }
        let legacyCustomPath = (userDir as NSString).appendingPathComponent("cell_custom_\(id).dict.yaml")
        return (try? String(contentsOfFile: legacyCustomPath, encoding: .utf8)) ?? ""
    }

    // MARK: - Capture

    public static func capture(userDir: String, sharedDataDir: String) -> SyncDictionary {
        let fm = FileManager.default
        let stateDir = (userDir as NSString).appendingPathComponent("cell-dictionaries")
        let statePath = (stateDir as NSString).appendingPathComponent("state.json")
        let state = readJSONDictionary(statePath)
        let catalog = catalogEntries(sharedDataDir: sharedDataDir)

        var installed: [String: [String: Any]] = [:]
        if let rawInstalled = state?["installed"] as? [[String: Any]] {
            for entry in rawInstalled {
                guard let rawId = entry["id"] as? String else { continue }
                let id = canonicalCellId(rawId)
                if id.isEmpty { continue }
                var canonical = entry
                canonical["id"] = id
                installed[id] = canonical
            }
        }

        let enabledIds = readEnabledIds(userDir: userDir)
        let stateSelected = Set(stringArray(state?["selected"]).map(canonicalCellId))
        let baseSelected = state == nil ? Set(enabledIds) : stateSelected
        var selected = Set<String>()
        for id in baseSelected {
            if id.starts(with: "builtin_") {
                if let cat = catalog.first(where: { $0.id == id }) {
                    if installed[id] == nil {
                        let shared = (sharedDataDir as NSString).appendingPathComponent("cell_\(id).dict.yaml")
                        let count = countEntries(path: shared)
                        installed[id] = installedEntry(id: id, name: cat.name, category: cat.category, count: count)
                    }
                    selected.insert(id)
                } else if installed[id] != nil {
                    selected.insert(id)
                }
            } else if !id.isEmpty {
                selected.insert(id)
            }
        }

        // Discover custom cells from state and legacy root files.
        var customIds = Set<String>()
        for id in installed.keys where !id.starts(with: "builtin_") { customIds.insert(id) }
        if let files = try? fm.contentsOfDirectory(atPath: stateDir) {
            for file in files where file.hasPrefix("cell_") && (file.hasSuffix(".dict.yaml") || file.hasSuffix(".en.txt") || file.hasSuffix(".stroke.txt")) {
                if file.hasSuffix(".dict.yaml") {
                    let raw = String(file.dropLast(".dict.yaml".count))
                    let id = canonicalCellId(raw)
                    if !id.isEmpty && !id.starts(with: "builtin_") { customIds.insert(id) }
                }
            }
        }
        if let files = try? fm.contentsOfDirectory(atPath: userDir) {
            for file in files where file.hasPrefix("cell_custom_") && file.hasSuffix(".dict.yaml") {
                customIds.insert(canonicalCellId(String(file.dropLast(".dict.yaml".count))))
            }
        }

        var customCells: [SyncCellContent] = []
        for id in customIds.sorted() {
            let content = contentText(SyncDictionary(phrases: [], pins: [], hidden_words: [], selected_cells: [], custom_cells: [], selected_english: false, auto_update: true), id: id, userDir: userDir)
            if content.isEmpty { continue }
            let entry = installed[id] ?? [:]
            let enPathState = (stateDir as NSString).appendingPathComponent("cell_\(id).en.txt")
            let enPathRoot = (userDir as NSString).appendingPathComponent("cell_\(id).en.txt")
            let enText = (try? String(contentsOfFile: enPathState, encoding: .utf8))
                ?? (try? String(contentsOfFile: enPathRoot, encoding: .utf8)) ?? ""
            let strokePathState = (stateDir as NSString).appendingPathComponent("cell_\(id).stroke.txt")
            let strokePathRoot = (userDir as NSString).appendingPathComponent("cell_\(id).stroke.txt")
            let strokeText = (try? String(contentsOfFile: strokePathState, encoding: .utf8))
                ?? (try? String(contentsOfFile: strokePathRoot, encoding: .utf8)) ?? ""
            let displayName = (entry["name"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                ?? id.replacingOccurrences(of: "custom_", with: "")
            customCells.append(SyncCellContent(
                id: id,
                name: displayName,
                category: entry["category"] as? String ?? "自定义与同步词库",
                content: content,
                english: enText,
                stroke: strokeText,
                sha256: entry["sha256"] as? String ?? "",
                count: intValue(entry["count"], countEntries(path: (stateDir as NSString).appendingPathComponent("cell_\(id).dict.yaml"))),
                skipped: intValue(entry["skipped"]),
                source_url: entry["sourceUrl"] as? String ?? "",
                annotated: intValue(entry["annotated"]),
                known: intValue(entry["known"]),
                readings_checked: boolValue(entry["readingsChecked"]),
                weights_kept: boolValue(entry["weightsKept"], true),
                weight_format: intValue(entry["weightFormat"], 3)
            ))
        }
        // A selected custom id whose file vanished is not advertised.
        selected = selected.filter { id in
            id.starts(with: "builtin_") || customCells.contains(where: { $0.id == id })
        }

        let phrases = CustomPhraseStore.load(userDataDir: userDir)
        let pins = loadPins(userDir: userDir)
        let hidden = readLines((userDir as NSString).appendingPathComponent("zime-hidden-candidates.txt"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
        return SyncDictionary(
            phrases: phrases,
            pins: pins,
            hidden_words: hidden,
            selected_cells: selected.sorted(),
            custom_cells: customCells,
            selected_english: boolValue(state?["selectedEnglish"]),
            auto_update: state == nil ? true : boolValue(state?["autoUpdate"], true)
        )
    }

    private static func loadPins(userDir: String) -> [SyncPin] {
        let path = (userDir as NSString).appendingPathComponent("zime_pins.txt")
        var out: [SyncPin] = []
        for raw in readLines(path) {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let parts = line.components(separatedBy: "\t")
            guard parts.count >= 3 else { continue }
            let code = parts[0]
            let word = parts[1]
            if code.isEmpty || word.isEmpty { continue }
            out.append(SyncPin(
                code: code,
                word: word,
                pinned_at: Int(parts[2]) ?? 0,
                place: parts.count > 3 ? (Int(parts[3]) ?? 0) : 0,
                schema: parts.count > 4 ? parts[4] : ""
            ))
        }
        return out
    }

    // MARK: - Apply

    @discardableResult
    public static func apply(_ dict: SyncDictionary, userDir: String, sharedDataDir: String) -> Bool {
        let fm = FileManager.default
        let stateDir = (userDir as NSString).appendingPathComponent("cell-dictionaries")
        let statePath = (stateDir as NSString).appendingPathComponent("state.json")
        try? fm.createDirectory(atPath: stateDir, withIntermediateDirectories: true)
        try? fm.createDirectory(atPath: userDir, withIntermediateDirectories: true)

        // 1. Phrases are replaced wholesale from the root.
        let cleanPhrases = dict.phrases.compactMap { phrase -> ZIMEBackupPhrase? in
            let code = phrase.Code.lowercased()
            guard CustomPhraseStore.isValidCode(code), !phrase.Text.isEmpty else { return nil }
            return ZIMEBackupPhrase(Code: code, Text: phrase.Text, Weight: phrase.Weight)
        }
        if (try? CustomPhraseStore.save(cleanPhrases, userDataDir: userDir)) == nil {
            let lines = ["# Rime table", "# coding: utf-8", "#@db_name\tcustom_phrase.txt", ""] + cleanPhrases.map {
                "\($0.Text.replacingOccurrences(of: "[\\r\\n\\t]", with: "", options: .regularExpression))\t\($0.Code)\t\($0.Weight ?? 1)"
            }
            try? writeAtomic((userDir as NSString).appendingPathComponent("custom_phrase.txt"), lines.joined(separator: "\n") + "\n")
        }

        // 2. Pins and hidden candidates.
        let pins = dict.pins.filter { !$0.code.isEmpty && !$0.word.isEmpty }
        let pinsText = pins.map { pin in
            let cleanSchema = pin.schema.replacingOccurrences(of: "[\t\r\n]", with: "", options: .regularExpression)
            let cleanWord = pin.word.replacingOccurrences(of: "[\t\r\n]", with: " ", options: .regularExpression)
            return "\(pin.code)\t\(cleanWord)\t\(max(0, pin.pinned_at))\t\(max(0, min(27, pin.place)))\t\(cleanSchema)"
        }.joined(separator: "\n") + (pins.isEmpty ? "" : "\n")
        try? writeAtomic((userDir as NSString).appendingPathComponent("zime_pins.txt"), pinsText)

        let hiddenWords = dict.hidden_words
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
        let hiddenText = hiddenWords.isEmpty ? "" : hiddenWords.joined(separator: "\n") + "\n"
        try? writeAtomic((userDir as NSString).appendingPathComponent("zime-hidden-candidates.txt"), hiddenText)

        // 3. Cell dictionary state, contents and active copies.
        let oldState = readJSONDictionary(statePath) ?? [:]
        let catalog = catalogEntries(sharedDataDir: sharedDataDir)
        let oldInstalled = (oldState["installed"] as? [[String: Any]]) ?? []
        var builtinInstalled: [String: [String: Any]] = [:]
        for entry in oldInstalled {
            guard let rawId = entry["id"] as? String else { continue }
            let id = canonicalCellId(rawId)
            guard id.starts(with: "builtin_") else { continue }
            var canonical = entry
            canonical["id"] = id
            builtinInstalled[id] = canonical
        }
        for cat in catalog where builtinInstalled[cat.id] == nil {
            let shared = (sharedDataDir as NSString).appendingPathComponent("cell_\(cat.id).dict.yaml")
            if fm.fileExists(atPath: shared) {
                builtinInstalled[cat.id] = installedEntry(
                    id: cat.id, name: cat.name, category: cat.category, count: countEntries(path: shared)
                )
            }
        }

        var customEntries: [String: [String: Any]] = [:]
        var customIds = Set<String>()
        for cell in dict.custom_cells {
            let id = canonicalCellId(cell.id)
            guard !id.isEmpty, !id.starts(with: "builtin_") else { continue }
            customIds.insert(id)
            customEntries[id] = installedEntry(
                id: id,
                name: cell.name.isEmpty ? id : cell.name,
                category: cell.category.isEmpty ? "自定义与同步词库" : cell.category,
                count: cell.count,
                skipped: cell.skipped,
                sourceUrl: cell.source_url,
                sha256: cell.sha256,
                english: cell.english.isEmpty ? 0 : (cell.english.lazy.filter { $0 == "\n" }.count + (cell.english.hasSuffix("\n") || cell.english.isEmpty ? 0 : 1)),
                stroke: cell.stroke.isEmpty ? 0 : (cell.stroke.lazy.filter { $0 == "\n" }.count + (cell.stroke.hasSuffix("\n") || cell.stroke.isEmpty ? 0 : 1)),
                annotated: cell.annotated,
                known: cell.known,
                readingsChecked: cell.readings_checked,
                weightsKept: cell.weights_kept,
                weightFormat: cell.weight_format
            )
            if !cell.content.isEmpty {
                try? writeAtomic((stateDir as NSString).appendingPathComponent("cell_\(id).dict.yaml"), cell.content)
            }
            if cell.english.isEmpty {
                try? fm.removeItem(atPath: (stateDir as NSString).appendingPathComponent("cell_\(id).en.txt"))
            } else {
                try? writeAtomic((stateDir as NSString).appendingPathComponent("cell_\(id).en.txt"), cell.english)
            }
            if cell.stroke.isEmpty {
                try? fm.removeItem(atPath: (stateDir as NSString).appendingPathComponent("cell_\(id).stroke.txt"))
            } else {
                try? writeAtomic((stateDir as NSString).appendingPathComponent("cell_\(id).stroke.txt"), cell.stroke)
            }
        }

        // Remove stale non-root cell artifacts from the store.
        let existingStateFiles = (try? fm.contentsOfDirectory(atPath: stateDir)) ?? []
        for file in existingStateFiles where file.hasPrefix("cell_") {
            let isDict = file.hasSuffix(".dict.yaml")
            let isEn = file.hasSuffix(".en.txt")
            let isStroke = file.hasSuffix(".stroke.txt")
            guard isDict || isEn || isStroke else { continue }
            let raw = file
                .replacingOccurrences(of: ".dict.yaml", with: "")
                .replacingOccurrences(of: ".en.txt", with: "")
                .replacingOccurrences(of: ".stroke.txt", with: "")
            let id = canonicalCellId(raw)
            if id.starts(with: "builtin_") { continue }
            if !customIds.contains(id) {
                try? fm.removeItem(atPath: (stateDir as NSString).appendingPathComponent(file))
            }
        }

        var selected: [String] = []
        for raw in dict.selected_cells {
            let id = canonicalCellId(raw)
            if selected.contains(id) { continue }
            if id.starts(with: "builtin_") {
                let stateFile = (stateDir as NSString).appendingPathComponent("cell_\(id).dict.yaml")
                let sharedFile = (sharedDataDir as NSString).appendingPathComponent("cell_\(id).dict.yaml")
                let source = fm.fileExists(atPath: stateFile) ? stateFile : sharedFile
                guard fm.fileExists(atPath: source) else { continue }
                if !fm.fileExists(atPath: stateFile), let text = try? String(contentsOfFile: sharedFile, encoding: .utf8) {
                    try? writeAtomic(stateFile, text)
                }
                let sharedEn = (sharedDataDir as NSString).appendingPathComponent("cell_\(id).en.txt")
                let stateEn = (stateDir as NSString).appendingPathComponent("cell_\(id).en.txt")
                if !fm.fileExists(atPath: stateEn), let en = try? String(contentsOfFile: sharedEn, encoding: .utf8), !en.isEmpty {
                    try? writeAtomic(stateEn, en)
                }
                selected.append(id)
            } else {
                let stateFile = (stateDir as NSString).appendingPathComponent("cell_\(id).dict.yaml")
                guard customIds.contains(id), fm.fileExists(atPath: stateFile) else { continue }
                selected.append(id)
            }
        }
        selected.sort()

        var installedList: [[String: Any]] = []
        for cat in catalog {
            if let entry = builtinInstalled[cat.id] {
                installedList.append(entry)
                builtinInstalled.removeValue(forKey: cat.id)
            }
        }
        installedList.append(contentsOf: builtinInstalled.values.sorted { ($0["id"] as? String ?? "") < ($1["id"] as? String ?? "") })
        for id in customIds.sorted() {
            if let entry = customEntries[id] { installedList.append(entry) }
        }

        let oldSeeded = Set(stringArray(oldState["seeded"]).map(canonicalCellId))
        var seeded = oldSeeded
        for entry in installedList {
            if let id = entry["id"] as? String, id.starts(with: "builtin_") { seeded.insert(id) }
        }
        let newState: [String: Any] = [
            "installed": installedList,
            "selected": selected,
            "applied": selected,
            "seeded": seeded.sorted(),
            "selectedEnglish": dict.selected_english,
            "appliedEnglish": dict.selected_english,
            "autoUpdate": dict.auto_update,
            "downloadedWordRevision": 0,
            "appliedWordRevision": 0
        ]
        try? writeAtomic(statePath, encodeState(newState))

        // Replace root cell copies to match the selected root-authoritative set.
        let rootFiles = (try? fm.contentsOfDirectory(atPath: userDir)) ?? []
        for file in rootFiles where file.hasPrefix("cell_") &&
            (file.hasSuffix(".dict.yaml") || file.hasSuffix(".en.txt") || file.hasSuffix(".stroke.txt")) {
            try? fm.removeItem(atPath: (userDir as NSString).appendingPathComponent(file))
        }
        for id in selected {
            let file = "cell_\(id).dict.yaml"
            let stateFile = (stateDir as NSString).appendingPathComponent(file)
            let sharedFile = (sharedDataDir as NSString).appendingPathComponent(file)
            let source = fm.fileExists(atPath: stateFile) ? stateFile : sharedFile
            if fm.fileExists(atPath: source) {
                try? fm.copyItem(atPath: source, toPath: (userDir as NSString).appendingPathComponent(file))
            }
            for suffix in [".en.txt", ".stroke.txt"] {
                let name = "cell_\(id)\(suffix)"
                let src = (stateDir as NSString).appendingPathComponent(name)
                if fm.fileExists(atPath: src) {
                    try? fm.copyItem(atPath: src, toPath: (userDir as NSString).appendingPathComponent(name))
                }
            }
        }

        try? CellDictionaryManager.applyEnabledDictionaries(
            enabledIds: selected.map { "cell_\($0)" },
            sharedDataDir: sharedDataDir,
            userDataDir: userDir
        )
        let mainExtra = (userDir as NSString).appendingPathComponent("zime_cells/zime_main_words.dict.yaml")
        if fm.fileExists(atPath: mainExtra) {
            let rimePath = (userDir as NSString).appendingPathComponent("rime_ice.dict.yaml")
            if let rimeText = try? String(contentsOfFile: rimePath, encoding: .utf8),
               !rimeText.contains("zime_cells/zime_main_words") {
                let patched = rimeText.replacingOccurrences(of: "\n...", with: "\n  - zime_cells/zime_main_words\n...")
                try? writeAtomic(rimePath, patched)
            }
        }

        applySchemaPatches(
            userDir: userDir,
            sharedDataDir: sharedDataDir,
            pins: pins,
            hiddenCount: hiddenWords.count,
            state: newState
        )
        return true
    }

    // MARK: - Schema patches (mirrors the Flutter Hub dictionary service)

    private static func schemaIdsWithPinFilter(sharedDataDir: String) -> [String] {
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: sharedDataDir) else { return [] }
        var out: [String] = []
        for file in files.sorted() where file.hasSuffix(".schema.yaml") {
            let path = (sharedDataDir as NSString).appendingPathComponent(file)
            if let text = try? String(contentsOfFile: path, encoding: .utf8),
               text.contains("lua_filter@*pin_cand_filter") {
                out.append(String(file.dropLast(".schema.yaml".count)))
            }
        }
        return out
    }

    private static func managedRegex() -> NSRegularExpression {
        let escapedStart = NSRegularExpression.escapedPattern(for: managedStart)
        let escapedEnd = NSRegularExpression.escapedPattern(for: managedEnd)
        let pattern = "^[ \\t]*\(escapedStart)[^\\n]*\\n[\\s\\S]*?^[ \\t]*\(escapedEnd)[^\\n]*\\n?"
        return (try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])) ?? NSRegularExpression()
    }

    private static func replaceManaged(in text: String, with replacement: String = "") -> String {
        let regex = managedRegex()
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: replacement)
    }

    private static func patchSchemaText(_ original: String, managedLines: [String]) -> String {
        let base = replaceManaged(in: original)
        if managedLines.isEmpty { return base }
        var body = "  \(managedStart)\n  # Managed by ZIME macOS Hub; edits here are replaced.\n"
        for line in managedLines {
            body += "  \(line)\n"
        }
        body += "  \(managedEnd)\n"
        let patchPattern = "^patch:[ \\t]*(?:#[^\\n]*)?\\n"
        if let regex = try? NSRegularExpression(pattern: patchPattern, options: [.anchorsMatchLines]) {
            let ns = NSRange(base.startIndex..<base.endIndex, in: base)
            if let match = regex.firstMatch(in: base, range: ns), let r = Range(match.range, in: base) {
                var out = base
                out.insert(contentsOf: body, at: r.upperBound)
                return out
            }
        }
        let trimmed = base.replacingOccurrences(of: "\\s+$", with: "", options: .regularExpression)
        let lead = trimmed.isEmpty ? "" : (trimmed.hasSuffix("\n") ? trimmed : "\(trimmed)\n")
        return "\(lead)patch:\n\(body)"
    }

    private static func applyEnglishTable(userDir: String, enabled: Bool, words: [String]) {
        let dictPath = (userDir as NSString).appendingPathComponent("user_zime_cells_en26.dict.yaml")
        let schemaPath = (userDir as NSString).appendingPathComponent("user_zime_cells_en26.schema.yaml")
        let fm = FileManager.default
        func removeBoth() {
            try? fm.removeItem(atPath: dictPath)
            try? fm.removeItem(atPath: schemaPath)
        }
        guard enabled && !words.isEmpty else {
            removeBoth()
            return
        }
        var dict = "# Imported dictionary English words; managed by ZIME\n---\nname: user_zime_cells_en26\nversion: \"1\"\nsort: by_weight\n...\n"
        var count = 0
        for word in words {
            let lower = word.lowercased()
            let code = lower.replacingOccurrences(of: "[^a-z0-9]", with: "", options: .regularExpression)
            if code.count < 2 { continue }
            let cleanWord = word.replacingOccurrences(of: "[\\t\\r\\n]", with: "", options: .regularExpression)
            dict += "\(cleanWord)\t\(code)\t100\n"
            count += 1
        }
        guard count > 0 else {
            removeBoth()
            return
        }
        if (try? String(contentsOfFile: dictPath, encoding: .utf8)) != dict {
            try? writeAtomic(dictPath, dict)
        }
        let schema = """
        # Internal dependency for English words from imported dictionaries; managed by ZIME
        schema:
          schema_id: user_zime_cells_en26
          name: 导入词库英文依赖
          version: "1"
        engine:
          processors: [speller, selector, express_editor]
          segmentors: [abc_segmentor]
          translators: [table_translator]
        speller:
          alphabet: "zyxwvutsrqponmlkjihgfedcba9876543210"
          algebra: []
        translator:
          dictionary: user_zime_cells_en26
          enable_completion: false
          enable_sentence: false

        """
        if (try? String(contentsOfFile: schemaPath, encoding: .utf8)) != schema {
            try? writeAtomic(schemaPath, schema)
        }
    }

    private static func applySchemaPatches(
        userDir: String,
        sharedDataDir: String,
        pins: [SyncPin],
        hiddenCount: Int,
        state: [String: Any]
    ) {
        let schemaIds = schemaIdsWithPinFilter(sharedDataDir: sharedDataDir)
        guard !schemaIds.isEmpty else { return }

        var englishEnabled = boolValue(state["appliedEnglish"])
        var words: [String] = []
        var seen = Set<String>()
        if englishEnabled {
            for id in stringArray(state["applied"]) {
                let path = (userDir as NSString).appendingPathComponent("cell_\(id).en.txt")
                for raw in readLines(path) {
                    let word = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !word.isEmpty, seen.insert(word.lowercased()).inserted {
                        words.append(word)
                    }
                }
            }
        }
        if words.isEmpty { englishEnabled = false }
        applyEnglishTable(userDir: userDir, enabled: englishEnabled, words: words)

        var grouped: [String: [SyncPin]] = [:]
        for pin in pins where !pin.word.trimmingCharacters(in: .whitespaces).isEmpty {
            let key = pin.code.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "'", with: "")
            grouped[key, default: []].append(pin)
        }
        var managed: [String] = []
        if !grouped.isEmpty {
            managed.append("pin_cand_filter:")
            for key in grouped.keys.sorted() {
                let list = (grouped[key] ?? []).sorted { a, b in
                    let pa = a.place == 0 ? 0 : a.place
                    let pb = b.place == 0 ? 0 : b.place
                    if pa != pb { return pa < pb }
                    return a.pinned_at < b.pinned_at
                }
                var uniq: [String] = []
                for pin in list where !uniq.contains(pin.word) { uniq.append(pin.word) }
                let rawValue = "\(key)\t\(uniq.joined(separator: " "))"
                let value = rawValue
                    .replacingOccurrences(of: "\\", with: "\\\\")
                    .replacingOccurrences(of: "\"", with: "\\\"")
                    .replacingOccurrences(of: "\t", with: "\\t")
                managed.append("  - \"\(value)\"")
            }
        }
        if hiddenCount > 0 {
            managed.append("engine/filters/+:")
            managed.append("  - lua_filter@*zime_hidden_filter")
        }
        let addEnglish = englishEnabled && !words.isEmpty
        let englishBlock = [
            "\"schema/dependencies/+\":",
            "  - user_zime_cells_en26",
            "\"engine/translators/+\":",
            "  - table_translator@zime_cells_en",
            "zime_cells_en:",
            "  dictionary: user_zime_cells_en26",
            "  enable_sentence: false",
            "  enable_user_dict: false",
            "  initial_quality: 1.15",
            "  comment_format:",
            "    - \"xform/.*//\""
        ]

        func hasMatch(_ pattern: String, _ text: String) -> Bool {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else { return false }
            let ns = NSRange(text.startIndex..<text.endIndex, in: text)
            return regex.firstMatch(in: text, range: ns) != nil
        }

        for schemaId in schemaIds {
            let path = (userDir as NSString).appendingPathComponent("\(schemaId).custom.yaml")
            let original = (try? String(contentsOfFile: path, encoding: .utf8)) ?? ""
            let withoutManaged = replaceManaged(in: original)
            let hasExistingPin = hasMatch("^[ \\t]*pin_cand_filter:", withoutManaged)
            let hasExistingFilters = hasMatch("^[ \\t]*\"?engine/filters/\\+\"?\\s*:", withoutManaged)
            var usable: [String] = []
            var i = 0
            while i < managed.count {
                let line = managed[i]
                if line == "pin_cand_filter:" && hasExistingPin {
                    while i + 1 < managed.count && managed[i + 1].hasPrefix("  - ") { i += 1 }
                    i += 1
                    continue
                }
                if line == "engine/filters/+:" && hasExistingFilters {
                    if i + 1 < managed.count && managed[i + 1].hasPrefix("  - ") { i += 1 }
                    i += 1
                    continue
                }
                usable.append(line)
                i += 1
            }
            if addEnglish && schemaId == "rime_ice" {
                let hasEnglishConflict = hasMatch(
                    "^[ \\t]*\"?schema/dependencies/\\+\"?\\s*:|^[ \\t]*\"?engine/translators/\\+\\\"?\\s*:|^[ \\t]*zime_cells_en\\s*:",
                    withoutManaged
                )
                if !hasEnglishConflict { usable.append(contentsOf: englishBlock) }
            }
            let patched = patchSchemaText(original, managedLines: usable)
            if patched == original { continue }
            if usable.isEmpty && original.isEmpty { continue }
            try? writeAtomic(path, patched)
        }
    }
}
