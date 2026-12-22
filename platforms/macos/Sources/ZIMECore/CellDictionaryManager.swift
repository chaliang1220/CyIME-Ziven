import Foundation

public struct CellDictionaryInfo: Identifiable, Equatable, Codable {
    public let id: String           // e.g. "cell_builtin_programming" or "cell_custom_xxx"
    public let name: String         // Display name, e.g. "编程开发"
    public let category: String     // e.g. "技术与学术", "文化与影视", "游戏与二次元", "自定义词库"
    public let isBuiltin: Bool
    public let entryCount: Int

    public init(id: String, name: String, category: String, isBuiltin: Bool, entryCount: Int) {
        self.id = id
        self.name = name
        self.category = category
        self.isBuiltin = isBuiltin
        self.entryCount = entryCount
    }
}

public struct SyncedCustomCellDict: Codable, Equatable {
    public let id: String
    public let name: String
    public let content: String      // Full Rime .dict.yaml text or tab-separated word\tcode\tweight lines

    public init(id: String, name: String, content: String) {
        self.id = id
        self.name = name
        self.content = content
    }
}

public enum CellDictionaryManager {
    public static let builtinCatalog: [(id: String, androidId: String, name: String, category: String)] = [
        ("cell_builtin_programming", "builtin_programming", "编程开发", "技术与学术"),
        ("cell_builtin_llm", "builtin_llm", "大模型与 AI", "技术与学术"),
        ("cell_builtin_ml", "builtin_ml", "机器学习", "技术与学术"),
        ("cell_builtin_math", "builtin_math", "数学术语", "技术与学术"),
        ("cell_builtin_wenshi", "builtin_wenshi", "文史诗词", "文化与影视"),
        ("cell_builtin_movie", "builtin_movie", "影视综艺", "文化与影视"),
        ("cell_builtin_anime", "builtin_anime", "二次元与动漫", "游戏与二次元"),
        ("cell_builtin_gacha", "builtin_gacha", "二游通用", "游戏与二次元"),
        ("cell_builtin_genshin", "builtin_genshin", "原神", "游戏与二次元"),
        ("cell_builtin_hsr", "builtin_hsr", "崩坏：星穹铁道", "游戏与二次元"),
        ("cell_builtin_zzz", "builtin_zzz", "绝区零", "游戏与二次元"),
        ("cell_builtin_wuwa", "builtin_wuwa", "鸣潮", "游戏与二次元"),
        ("cell_builtin_arknights", "builtin_arknights", "明日方舟", "游戏与二次元"),
        ("cell_builtin_endfield", "builtin_endfield", "明日方舟：终末地", "游戏与二次元"),
        ("cell_builtin_bluearchive", "builtin_bluearchive", "蔚蓝档案", "游戏与二次元"),
        ("cell_builtin_honkai3", "builtin_honkai3", "崩坏3", "游戏与二次元"),
        ("cell_builtin_onmyoji", "builtin_onmyoji", "阴阳师", "游戏与二次元"),
        ("cell_builtin_dota2", "builtin_dota2", "DOTA 2", "游戏与二次元"),
        ("cell_builtin_cs2", "builtin_cs2", "CS2 / 反恐精英", "游戏与二次元"),
    ]

    private struct ManifestEntry: Decodable {
        let mac_id: String
        let android_id: String
        let name: String
        let category: String
    }

    private struct ManifestFile: Decodable {
        let builtin_cell_dictionaries: [ManifestEntry]
    }

    private static var loadedCatalog: [(id: String, androidId: String, name: String, category: String)]?

    private static func resolveCatalog(sharedDataDir: String? = nil) -> [(id: String, androidId: String, name: String, category: String)] {
        if let cached = loadedCatalog { return cached }
        if let dir = sharedDataDir {
            let path = (dir as NSString).appendingPathComponent("manifest.json")
            if let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
               let manifest = try? JSONDecoder().decode(ManifestFile.self, from: data),
               !manifest.builtin_cell_dictionaries.isEmpty {
                let mapped = manifest.builtin_cell_dictionaries.map {
                    (id: $0.mac_id, androidId: $0.android_id, name: $0.name, category: $0.category)
                }
                loadedCatalog = mapped
                return mapped
            }
        }
        return builtinCatalog
    }

    public static func macId(fromAndroidId androidId: String) -> String? {
        if androidId.hasPrefix("cell_builtin_") { return androidId }
        return resolveCatalog().first(where: { $0.androidId == androidId })?.id
    }

    public static func androidId(fromMacId macId: String) -> String? {
        return resolveCatalog().first(where: { $0.id == macId })?.androidId
    }

    public static func listAvailable(sharedDataDir: String, userDataDir: String) -> [CellDictionaryInfo] {
        let fm = FileManager.default
        var items: [CellDictionaryInfo] = []

        // 1. Built-in topic cell dictionaries bundled in SharedSupport (loaded from SSOT manifest.json)
        for entry in resolveCatalog(sharedDataDir: sharedDataDir) {
            let path = (sharedDataDir as NSString).appendingPathComponent("\(entry.id).dict.yaml")
            guard fm.fileExists(atPath: path) else { continue }
            let count = countEntries(atPath: path)
            items.append(CellDictionaryInfo(
                id: entry.id,
                name: entry.name,
                category: entry.category,
                isBuiltin: true,
                entryCount: count
            ))
        }

        // 2. User-imported or phone-synced custom cell dictionaries in ~/Library/ZIME/cell_custom_*.dict.yaml
        if let files = try? fm.contentsOfDirectory(atPath: userDataDir) {
            for file in files.sorted() where file.hasPrefix("cell_custom_") && file.hasSuffix(".dict.yaml") {
                let id = String(file.dropLast(".dict.yaml".count))
                let path = (userDataDir as NSString).appendingPathComponent(file)
                let displayName = extractDisplayName(atPath: path) ?? id.replacingOccurrences(of: "cell_custom_", with: "")
                let count = countEntries(atPath: path)
                items.append(CellDictionaryInfo(
                    id: id,
                    name: displayName,
                    category: "自定义与同步词库",
                    isBuiltin: false,
                    entryCount: count
                ))
            }
        }
        return items
    }

    /// Import a local `.dict.yaml` or `.txt` file into `~/Library/ZIME/cell_custom_<slug>.dict.yaml`.
    @discardableResult
    public static func importCustomDictionary(from url: URL, userDataDir: String) throws -> CellDictionaryInfo {
        let raw = try String(contentsOf: url, encoding: .utf8)
        let baseName = url.deletingPathExtension().lastPathComponent
        let safeSlug = sanitizeSlug(baseName)
        let id = "cell_custom_\(safeSlug)"
        let normalized = normalizeToRimeDictYaml(id: id, displayName: baseName, content: raw)
        let dest = (userDataDir as NSString).appendingPathComponent("\(id).dict.yaml")
        try FileManager.default.createDirectory(atPath: userDataDir, withIntermediateDirectories: true)
        try normalized.write(toFile: dest, atomically: true, encoding: .utf8)
        return CellDictionaryInfo(
            id: id,
            name: baseName,
            category: "自定义与同步词库",
            isBuiltin: false,
            entryCount: countEntries(atPath: dest)
        )
    }

    /// Saves a custom cell dictionary synced from Android into `~/Library/ZIME/cell_custom_<slug>.dict.yaml`.
    @discardableResult
    public static func saveSyncedCustomDictionary(_ cell: SyncedCustomCellDict, userDataDir: String) throws -> String {
        let slug = sanitizeSlug(cell.id.replacingOccurrences(of: "cell_custom_", with: ""))
        let id = "cell_custom_\(slug)"
        let normalized = normalizeToRimeDictYaml(id: id, displayName: cell.name, content: cell.content)
        let dest = (userDataDir as NSString).appendingPathComponent("\(id).dict.yaml")
        try FileManager.default.createDirectory(atPath: userDataDir, withIntermediateDirectories: true)
        try normalized.write(toFile: dest, atomically: true, encoding: .utf8)
        return id
    }

    public static func deleteCustomDictionary(id: String, userDataDir: String) {
        guard id.hasPrefix("cell_custom_") else { return }
        let path = (userDataDir as NSString).appendingPathComponent("\(id).dict.yaml")
        try? FileManager.default.removeItem(atPath: path)
    }

    /// Generates `~/Library/ZIME/rime_ice.dict.yaml` importing the core rime-ice tables + all enabled cell dictionaries.
    /// When no cell dictionaries are enabled, removes the user override so SharedSupport's default is used cleanly.
    public static func applyEnabledDictionaries(enabledIds: [String], sharedDataDir: String, userDataDir: String) throws {
        let fm = FileManager.default
        let overridePath = (userDataDir as NSString).appendingPathComponent("rime_ice.dict.yaml")
        let validIds = enabledIds.filter { id in
            let inShared = fm.fileExists(atPath: (sharedDataDir as NSString).appendingPathComponent("\(id).dict.yaml"))
            let inUser = fm.fileExists(atPath: (userDataDir as NSString).appendingPathComponent("\(id).dict.yaml"))
            return inShared || inUser
        }

        if validIds.isEmpty {
            if fm.fileExists(atPath: overridePath) {
                try? fm.removeItem(atPath: overridePath)
            }
            return
        }

        var lines: [String] = [
            "# Rime dictionary (managed by ZIME)",
            "# encoding: utf-8",
            "---",
            "name: rime_ice",
            "version: \"zime-cells\"",
            "import_tables:",
            "  - cn_dicts/8105",
            "  - cn_dicts/base",
            "  - cn_dicts/ext",
            "  - cn_dicts/tencent",
            "  - cn_dicts/others",
        ]
        for id in validIds {
            lines.append("  - \(id)")
        }
        lines.append("...")
        lines.append("")
        try fm.createDirectory(atPath: userDataDir, withIntermediateDirectories: true)
        try lines.joined(separator: "\n").write(toFile: overridePath, atomically: true, encoding: .utf8)
    }

    // MARK: - Helpers

    private static func sanitizeSlug(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
        let cleaned = raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let str = String(cleaned).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        if str.isEmpty {
            return String(abs(raw.hashValue) % 100000)
        }
        return String(str.prefix(40))
    }

    private static func normalizeToRimeDictYaml(id: String, displayName: String, content: String) -> String {
        let bodyLines: [String]
        if let endMarker = content.range(of: "\n...\n") {
            bodyLines = String(content[endMarker.upperBound...]).components(separatedBy: .newlines)
        } else {
            bodyLines = content.components(separatedBy: .newlines)
        }
        var out: [String] = [
            "# ZIME_DISPLAY_NAME: \(displayName)",
            "---",
            "name: \(id)",
            "version: \"1\"",
            "sort: by_weight",
            "use_preset_vocabulary: false",
            "...",
        ]
        for line in bodyLines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            out.append(trimmed)
        }
        out.append("")
        return out.joined(separator: "\n")
    }

    private static func extractDisplayName(atPath path: String) -> String? {
        guard let content = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
        for line in content.components(separatedBy: .newlines).prefix(5) {
            if line.hasPrefix("# ZIME_DISPLAY_NAME: ") {
                return String(line.dropFirst("# ZIME_DISPLAY_NAME: ".count)).trimmingCharacters(in: .whitespaces)
            }
        }
        return nil
    }

    private static func countEntries(atPath path: String) -> Int {
        guard let content = try? String(contentsOfFile: path, encoding: .utf8) else { return 0 }
        var inBody = false
        var count = 0
        for line in content.components(separatedBy: .newlines) {
            if !inBody {
                if line.trimmingCharacters(in: .whitespaces) == "..." { inBody = true }
                continue
            }
            let t = line.trimmingCharacters(in: .whitespaces)
            if !t.isEmpty && !t.hasPrefix("#") && t.contains("\t") {
                count += 1
            }
        }
        return count
    }
}
