import CZimeCore
import Foundation
import ZIMECore

/// 输入来源，与 Android `TypingStatsData.Source` 顺序完全一致，便于跨端同步合并。
public enum TypingSource: Int, CaseIterable, Identifiable {
    case t9 = 0
    case pinyin = 1
    case doublePinyin = 2
    case english = 3
    case voice = 4
    case handwriting = 5
    case other = 6

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .t9: return "九键"
        case .pinyin: return "全拼"
        case .doublePinyin: return "双拼"
        case .english: return "英文"
        case .voice: return "语音"
        case .handwriting: return "手写"
        case .other: return "其他"
        }
    }

    public static func fromRimeSchema(_ schemaId: String) -> TypingSource {
        let lower = schemaId.lowercased()
        if lower.contains("double_pinyin") || lower.contains("shuangpin") || lower.contains("flypy") {
            return .doublePinyin
        }
        if lower.contains("pinyin") || lower.contains("rime_ice") || lower.contains("luna") {
            return .pinyin
        }
        return .other
    }
}

/// 把 macOS 虚拟键码映射为键盘热力图使用的键标识（与 Android `TypingKeyIds` 一致）。
public enum TypingKeyId {
    public static func from(macKeyCode: UInt16, charactersIgnoringModifiers: String?, isDelete: Bool) -> String? {
        if isDelete { return "backspace" }
        if let mapped = keyCodeMap[macKeyCode] { return mapped }
        guard let raw = charactersIgnoringModifiers else { return nil }
        return normalize(raw)
    }

    public static func normalize(_ raw: String) -> String? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let first = s.first else { return nil }
        if s.count == 1 {
            if first.isASCII && (first.isLetter || first.isNumber) { return String(first) }
            switch first {
            case " ": return "space"
            case "-", "－", "—": return "minus"
            case "=", "＝": return "equal"
            case "[", "【": return "lbracket"
            case "]", "】": return "rbracket"
            case "\\", "、": return "backslash"
            case ";", "；", "：": return "semicolon"
            case "'", "\"", "“", "”": return "quote"
            case ",", "，", "《": return "comma"
            case ".", "。", "》": return "period"
            case "/", "？": return "slash"
            case "`", "·": return "grave"
            case "！": return "1"
            case "（": return "9"
            case "）": return "0"
            case "…": return "6"
            default: return nil
            }
        }
        switch s {
        case "delete", "backspace": return "backspace"
        case "enter", "return", "numpad_enter": return "enter"
        case "space", "spacebar": return "space"
        case "tab": return "tab"
        case "escape", "esc": return "esc"
        case "caps", "capslock", "caps_lock": return "caps"
        case "shift", "shift_left": return "shift_l"
        case "shift_right": return "shift_r"
        case "ctrl", "control", "ctrl_left": return "ctrl"
        case "ctrl_right": return "ctrl_r"
        case "alt", "option", "alt_left": return "alt"
        case "alt_right", "option_right": return "alt_r"
        case "meta", "win", "cmd", "command": return "meta"
        case "meta_right", "cmd_right", "win_right": return "meta_r"
        case "fn": return "fn"
        case "insert": return "insert"
        case "home": return "home"
        case "end": return "end"
        case "pageup", "page_up": return "pageup"
        case "pagedown", "page_down": return "pagedown"
        case "arrow_left", "left": return "left"
        case "arrow_right", "right": return "right"
        case "arrow_up", "up": return "up"
        case "arrow_down", "down": return "down"
        default: return nil
        }
    }

    private static let keyCodeMap: [UInt16: String] = [
        0: "a", 1: "s", 2: "d", 3: "f", 4: "h", 5: "g", 6: "z", 7: "x", 8: "c", 9: "v",
        11: "b", 12: "q", 13: "w", 14: "e", 15: "r", 16: "y", 17: "t",
        18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "equal",
        25: "9", 26: "7", 27: "minus", 28: "8", 29: "0",
        30: "rbracket", 31: "o", 32: "u", 33: "lbracket", 34: "i", 35: "p",
        36: "enter", 37: "l", 38: "j", 39: "quote", 40: "k", 41: "semicolon",
        42: "backslash", 43: "comma", 44: "slash", 45: "n", 46: "m", 47: "period",
        48: "tab", 49: "space", 50: "grave", 51: "backspace", 53: "esc",
        54: "meta_r", 55: "meta", 56: "shift_l", 57: "caps", 58: "alt", 59: "ctrl",
        60: "shift_r", 61: "alt_r", 62: "ctrl_r", 63: "fn",
        65: "numdot", 67: "nummul", 69: "numplus", 71: "numclear", 75: "numdiv",
        76: "numenter", 78: "numminus", 81: "numequal",
        82: "num0", 83: "num1", 84: "num2", 85: "num3", 86: "num4", 87: "num5",
        88: "num6", 89: "num7", 91: "num8", 92: "num9",
        96: "f5", 97: "f6", 98: "f7", 99: "f3", 100: "f8", 101: "f9",
        103: "f11", 105: "f13", 107: "f14", 109: "f10", 111: "f12", 113: "f15",
        114: "insert", 115: "home", 116: "pageup", 117: "del", 118: "f4",
        119: "end", 120: "f2", 121: "pagedown", 122: "f1",
        123: "left", 124: "right", 125: "down", 126: "up",
    ]
}

/// 与 Android `TypingStatsData` 线格式（`v=1`）完全兼容的统计数据结构。
/// 只保存计数与时间统计，不保存任何用户输入的原文。
public struct TypingStatsRecord {
    public enum DayField {
        public static let chars = 0
        public static let pasted = 1
        public static let keys = 2
        public static let deletes = 3
        public static let picks = 4
        public static let firstPicks = 5
        public static let assocChars = 6
        public static let corrections = 7
        public static let activeMs = 8
        public static let activeChars = 9
        public static let keyChars = 10
        public static let typeMs = 11
        public static let typeChars = 12
        public static let bulk = 13
        public static let size = 14
    }

    public struct ComboRecord {
        public var id: String
        public var label: String
        public var counts: [Int64] // 12 elements
    }

    public var days: [Int: [Int64]] = [:]
    public var keyDays: [Int: [String: Int64]] = [:]
    public var total: [Int64] = Array(repeating: 0, count: DayField.size)
    public var hours: [Int64] = Array(repeating: 0, count: 24)
    public var sources: [Int64] = Array(repeating: 0, count: TypingSource.allCases.count)
    public var fixes: [Int64] = Array(repeating: 0, count: 4)
    public var wrongPairs: [Int: Int64] = [:]
    public var bestSpeed: Int64 = 0
    public var legacyBestSpeed: Int64 = 0
    public var bestDayChars: Int64 = 0
    public var bestDay: Int = 0
    public var lineage: String = ""
    public var mergedLineages: [String] = []
    public var combos: [String: ComboRecord] = [:]

    public static let keepDays = 400

    public init() {}

    public var isEmpty: Bool {
        total.allSatisfy { $0 == 0 } && combos.isEmpty
    }

    public var totalChars: Int64 { total[DayField.chars] }
    public var totalKeys: Int64 { total[DayField.keys] }
    public var totalDeletes: Int64 { total[DayField.deletes] }
    public var totalPicks: Int64 { total[DayField.picks] }
    public var totalFirstPicks: Int64 { total[DayField.firstPicks] }
    public var typingMs: Int64 { total[DayField.activeMs] + total[DayField.typeMs] }

    public func chars(on dayIndex: Int) -> Int64 {
        days[dayIndex]?[DayField.chars] ?? 0
    }

    public func keys(on dayIndex: Int) -> Int64 {
        days[dayIndex]?[DayField.keys] ?? 0
    }

    public mutating func add(dayIndex: Int, field: Int, amount: Int64) {
        guard amount != 0, field >= 0, field < DayField.size else { return }
        var d = days[dayIndex] ?? Array(repeating: 0, count: DayField.size)
        d[field] += amount
        days[dayIndex] = d
        total[field] += amount
        if field == DayField.chars && d[field] > bestDayChars {
            bestDayChars = d[field]
            bestDay = dayIndex
        }
    }

    public mutating func addKey(dayIndex: Int, key: String, amount: Int64 = 1) {
        guard amount > 0, !key.isEmpty else { return }
        var map = keyDays[dayIndex] ?? [:]
        map[key, default: 0] += amount
        keyDays[dayIndex] = map
    }

    public mutating func prune(today: Int) {
        days = days.filter { $0.key > today - Self.keepDays && $0.key <= today + 1 }
        keyDays = keyDays.filter { $0.key > today - Self.keepDays && $0.key <= today + 1 }
    }

    /// 连续输入天数（今天或昨天打过字即算延续）。
    public func streak(today: Int) -> Int {
        var d = chars(on: today) > 0 ? today : (today - 1)
        var count = 0
        while chars(on: d) > 0 {
            count += 1
            d -= 1
        }
        return count
    }

    /// 整体平均打字速度（字/分钟）。
    public func overallSpeed() -> Int64? {
        let ms = total[DayField.typeMs]
        let c = total[DayField.typeChars]
        guard ms >= 15_000, c > 0 else { return nil }
        return c * 60_000 / ms
    }

    /// 某天平均速度（字/分钟）。
    public func speed(on dayIndex: Int) -> Int64? {
        guard let d = days[dayIndex] else { return nil }
        let ms = d[DayField.typeMs]
        let c = d[DayField.typeChars]
        guard ms >= 15_000, c > 0 else { return nil }
        return c * 60_000 / ms
    }

    /// 首选率（0~1）。
    public func firstPickRate() -> Double? {
        guard totalPicks >= 10 else { return nil }
        return Double(totalFirstPicks) / Double(totalPicks)
    }

    /// 退格/删除率（0~1）。
    public func deleteRate() -> Double? {
        guard totalKeys >= 50 else { return nil }
        return Double(totalDeletes) / Double(totalKeys)
    }

    /// 最近 N 天的字数趋势（从早到晚）。
    public func dailySeries(lastDays: Int, today: Int) -> [(dayIndex: Int, shortDate: String, chars: Int64)] {
        let df = DateFormatter()
        df.dateFormat = "M/d"
        let start = today - max(1, lastDays) + 1
        return (start...today).map { idx in
            let date = Self.date(fromDayIndex: idx)
            return (idx, df.string(from: date), chars(on: idx))
        }
    }

    // MARK: - JSON mapping (v=1 codec & G-Counter merge live in shared Rust core)

    public init(json: [String: Any]) {
        func longs(_ value: Any?, count: Int) -> [Int64] {
            var out = [Int64](repeating: 0, count: count)
            guard let list = value as? [Any] else { return out }
            for (i, item) in list.prefix(count).enumerated() {
                if let n = item as? NSNumber { out[i] = n.int64Value }
            }
            return out
        }
        func number(_ value: Any?) -> Int64 {
            (value as? NSNumber)?.int64Value ?? 0
        }
        self.init()
        total = longs(json["total"], count: DayField.size)
        hours = longs(json["hours"], count: 24)
        sources = longs(json["sources"], count: TypingSource.allCases.count)
        fixes = longs(json["fixes"], count: 4)
        if let pairs = json["wrongPairs"] as? [String: Any] {
            for (key, value) in pairs {
                if let idx = Int(key), number(value) > 0 { wrongPairs[idx] = number(value) }
            }
        }
        if let map = json["combos"] as? [String: Any] {
            for (id, value) in map {
                guard let obj = value as? [String: Any] else { continue }
                combos[id] = ComboRecord(
                    id: id,
                    label: obj["label"] as? String ?? "",
                    counts: longs(obj["counts"], count: 12)
                )
            }
        }
        bestSpeed = number(json["bestSpeed"])
        bestDayChars = number(json["bestDayChars"])
        bestDay = Int(number(json["bestDay"]))
        legacyBestSpeed = number(json["legacyBestSpeed"])
        if let map = json["days"] as? [String: Any] {
            for (key, value) in map {
                if let day = Int(key) {
                    days[day] = longs(value, count: DayField.size)
                }
            }
        }
        if let map = json["keyDays"] as? [String: Any] {
            for (key, value) in map {
                guard let day = Int(key), let entries = value as? [String: Any] else { continue }
                var keys: [String: Int64] = [:]
                for (keyId, count) in entries {
                    let n = number(count)
                    if n > 0 { keys[keyId] = n }
                }
                if !keys.isEmpty { keyDays[day] = keys }
            }
        }
        lineage = json["lineage"] as? String ?? ""
        if let merged = json["mergedLineages"] as? [Any] {
            mergedLineages = merged.compactMap { $0 as? String }
        }
    }

    public func toJSONObject() -> [String: Any] {
        var wrongMap: [String: Any] = [:]
        for (k, v) in wrongPairs where v > 0 { wrongMap[String(k)] = v }
        var comboMap: [String: Any] = [:]
        for (id, combo) in combos {
            comboMap[id] = ["label": combo.label, "counts": combo.counts]
        }
        var daysMap: [String: Any] = [:]
        for (day, values) in days { daysMap[String(day)] = values }
        var keyDaysMap: [String: Any] = [:]
        for (day, keys) in keyDays {
            let filtered = keys.filter { $0.value > 0 }
            if !filtered.isEmpty { keyDaysMap[String(day)] = filtered }
        }
        return [
            "total": total,
            "hours": hours,
            "sources": sources,
            "fixes": fixes,
            "wrongPairs": wrongMap,
            "combos": comboMap,
            "bestSpeed": bestSpeed,
            "bestDayChars": bestDayChars,
            "bestDay": bestDay,
            "legacyBestSpeed": legacyBestSpeed,
            "days": daysMap,
            "keyDays": keyDaysMap,
            "lineage": lineage,
            "mergedLineages": mergedLineages,
        ]
    }

    private func jsonString() -> String? {
        guard JSONSerialization.isValidJSONObject(toJSONObject()),
              let data = try? JSONSerialization.data(withJSONObject: toJSONObject(), options: []),
              let text = String(data: data, encoding: .utf8) else { return nil }
        return text
    }

    private static func takeRustString(_ ptr: UnsafeMutablePointer<CChar>?) -> String? {
        guard let ptr else { return nil }
        defer { zime_string_free(ptr) }
        return String(cString: ptr)
    }

    private static func record(fromJSON text: String) -> TypingStatsRecord? {
        guard let data = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return TypingStatsRecord(json: obj)
    }

    /// 合并两份不同设备的独立计数（G-Counter 规则由 Rust 共享核心统一实现）。
    public func plus(_ other: TypingStatsRecord) -> TypingStatsRecord {
        let records: [[String: Any]] = [toJSONObject(), other.toJSONObject()]
        guard JSONSerialization.isValidJSONObject(records),
              let data = try? JSONSerialization.data(withJSONObject: records, options: []),
              let input = String(data: data, encoding: .utf8) else { return self }
        let output = input.withCString { TypingStatsRecord.takeRustString(zime_typing_stats_merge_records_json($0)) }
        guard let output, let record = TypingStatsRecord.record(fromJSON: output) else { return self }
        return record
    }

    public func encode() -> String {
        guard let input = jsonString() else { return "" }
        return input.withCString { TypingStatsRecord.takeRustString(zime_typing_stats_encode_text($0)) } ?? ""
    }

    public static func decode(_ text: String) -> TypingStatsRecord {
        let output = text.withCString { takeRustString(zime_typing_stats_decode_json($0)) }
        guard let output, let obj = output.data(using: .utf8).flatMap({
            try? JSONSerialization.jsonObject(with: $0) as? [String: Any]
        }) else { return TypingStatsRecord() }
        return TypingStatsRecord(json: obj)
    }

    // MARK: - Date / DayIndex helpers (matches Android Math.floorDiv(localMillis, 86_400_000))

    public static func dayIndex(for date: Date = Date()) -> Int {
        let offset = TimeZone.current.secondsFromGMT(for: date)
        let localSecs = Int64(floor(date.timeIntervalSince1970)) + Int64(offset)
        let daySecs: Int64 = 86_400
        let q = localSecs >= 0 ? (localSecs / daySecs) : ((localSecs - daySecs + 1) / daySecs)
        return Int(q)
    }

    public static func hourOfDay(for date: Date = Date()) -> Int {
        Calendar.current.component(.hour, from: date)
    }

    public static func date(fromDayIndex index: Int) -> Date {
        let approx = Date(timeIntervalSince1970: Double(index) * 86_400.0 + 43_200.0)
        let offset = TimeZone.current.secondsFromGMT(for: approx)
        return Date(timeIntervalSince1970: Double(index) * 86_400.0 + 43_200.0 - Double(offset))
    }

    public static func countVisibleChars(_ text: String) -> Int64 {
        var count: Int64 = 0
        for scalar in text.unicodeScalars {
            if !CharacterSet.whitespacesAndNewlines.contains(scalar) && !CharacterSet.controlCharacters.contains(scalar) {
                count += 1
            }
        }
        return count
    }
}

/// macOS 端打字统计管理器：
/// - 实时记录 Mac 端字数、按键、删除、首选率、打字速度与 24 小时输入频率；
/// - 本地持久化 `typing_stats_mac.txt` 与最近一次手机同步来的 `typing_stats_phone.txt`；
/// - 合并展示 `macStats + phoneStats`，未同步时以 Mac 端为准，同步后以合并结果为准。
public final class TypingStatsManager: ObservableObject {
    public static let shared = TypingStatsManager()

    @Published public private(set) var macStats: TypingStatsRecord = TypingStatsRecord()
    @Published public private(set) var phoneStats: TypingStatsRecord = TypingStatsRecord()
    @Published public private(set) var mergedStats: TypingStatsRecord = TypingStatsRecord()
    @Published public private(set) var lastPhoneSyncText: String = "尚未同步其他设备统计"
    @Published public private(set) var hasPhoneStats: Bool = false
    @Published public private(set) var syncedPeerCount: Int = 0

    private let lock = NSLock()
    private let ioQueue = DispatchQueue(label: "com.ziven.zime.typingStats", qos: .utility)
    private var peerStatsById: [String: TypingStatsRecord] = [:]

    // Speed tracking (5-second active typing window, matching Android TypingSpeedClock)
    private var lastActivityTime: TimeInterval = 0
    private var burstStartTime: TimeInterval = 0
    private var burstChars: Int64 = 0
    private var lastSaveTime: TimeInterval = 0
    private var dirty: Bool = false

    private var macFilePath: String {
        (AppPaths.userDataDir as NSString).appendingPathComponent("typing_stats_mac.txt")
    }

    private var phoneFilePath: String {
        (AppPaths.userDataDir as NSString).appendingPathComponent("typing_stats_phone.txt")
    }

    private var peersDirPath: String {
        (AppPaths.userDataDir as NSString).appendingPathComponent("typing_stats_peers")
    }

    private func peerFilePath(deviceId: String) -> String {
        let safe = deviceId.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "_", options: .regularExpression)
        return (peersDirPath as NSString).appendingPathComponent("\(safe).txt")
    }

    private func combinedPeersLocked() -> TypingStatsRecord {
        var combined = TypingStatsRecord()
        for key in peerStatsById.keys.sorted() {
            if let rec = peerStatsById[key], !rec.isEmpty {
                combined = combined.plus(rec)
            }
        }
        return combined
    }

    private init() {
        loadFromDisk()
    }

    private func loadFromDisk() {
        let fm = FileManager.default
        var mac = TypingStatsRecord()
        if fm.fileExists(atPath: macFilePath),
           let content = try? String(contentsOfFile: macFilePath, encoding: .utf8) {
            mac = TypingStatsRecord.decode(content)
        }
        if mac.lineage.isEmpty {
            mac.lineage = "mac-" + UUID().uuidString.lowercased()
        }

        var peers: [String: TypingStatsRecord] = [:]
        if let files = try? fm.contentsOfDirectory(atPath: peersDirPath) {
            for f in files where f.hasSuffix(".txt") {
                let id = String(f.dropLast(4))
                let full = (peersDirPath as NSString).appendingPathComponent(f)
                if let content = try? String(contentsOfFile: full, encoding: .utf8) {
                    let rec = TypingStatsRecord.decode(content)
                    if !rec.isEmpty { peers[id] = rec }
                }
            }
        }
        // Backward compatibility: migrate legacy single-phone snapshot if peers dir is empty
        if peers.isEmpty, fm.fileExists(atPath: phoneFilePath),
           let content = try? String(contentsOfFile: phoneFilePath, encoding: .utf8) {
            let legacy = TypingStatsRecord.decode(content)
            if !legacy.isEmpty {
                peers["legacy-phone"] = legacy
            }
        }

        lock.lock()
        self.macStats = mac
        self.peerStatsById = peers
        let combinedPeers = self.combinedPeersLocked()
        let merged = mac.plus(combinedPeers)
        self.phoneStats = combinedPeers
        self.mergedStats = merged
        self.syncedPeerCount = peers.count
        self.hasPhoneStats = !combinedPeers.isEmpty
        if !combinedPeers.isEmpty {
            self.lastPhoneSyncText = "已合并 \(peers.count) 台关联设备统计（其他端累计 \(combinedPeers.totalChars) 字）"
        }
        lock.unlock()
    }

    /// 记录一次按键（含退格/删除键）。
    public func recordKeyDown(isDelete: Bool, keyId: String? = nil) {
        let now = ProcessInfo.processInfo.systemUptime
        let today = TypingStatsRecord.dayIndex()

        lock.lock()
        if lastActivityTime > 0 && (now - lastActivityTime) > 5.0 {
            burstStartTime = now
            burstChars = 0
        } else if burstStartTime == 0 {
            burstStartTime = now
        }
        lastActivityTime = now
        macStats.add(dayIndex: today, field: TypingStatsRecord.DayField.keys, amount: 1)
        if let keyId, !keyId.isEmpty {
            macStats.addKey(dayIndex: today, key: keyId, amount: 1)
        }
        if isDelete {
            macStats.add(dayIndex: today, field: TypingStatsRecord.DayField.deletes, amount: 1)
        }
        dirty = true
        let updatedMerged = macStats.plus(phoneStats)
        let shouldSave = (now - lastSaveTime) > 20.0
        if shouldSave { lastSaveTime = now }
        let snapshot = shouldSave ? macStats.encode() : nil
        lock.unlock()

        DispatchQueue.main.async {
            self.mergedStats = updatedMerged
        }
        if let snapshot {
            writeFileAsync(snapshot, to: macFilePath)
        }
    }

    /// 记录一次文字上屏（中文候选、英文、语音等）。
    public func recordCommit(text: String, source: TypingSource, isFirstPick: Bool? = nil) {
        let chars = TypingStatsRecord.countVisibleChars(text)
        guard chars > 0 else { return }

        let date = Date()
        let today = TypingStatsRecord.dayIndex(for: date)
        let hour = TypingStatsRecord.hourOfDay(for: date)
        let now = ProcessInfo.processInfo.systemUptime

        lock.lock()
        macStats.add(dayIndex: today, field: TypingStatsRecord.DayField.chars, amount: chars)
        if hour >= 0 && hour < 24 {
            macStats.hours[hour] += chars
        }
        if source.rawValue >= 0 && source.rawValue < macStats.sources.count {
            macStats.sources[source.rawValue] += chars
        }
        if let first = isFirstPick {
            macStats.add(dayIndex: today, field: TypingStatsRecord.DayField.picks, amount: 1)
            if first {
                macStats.add(dayIndex: today, field: TypingStatsRecord.DayField.firstPicks, amount: 1)
            }
        }
        if source != .voice {
            macStats.add(dayIndex: today, field: TypingStatsRecord.DayField.keyChars, amount: chars)
            if lastActivityTime > 0 && (now - lastActivityTime) <= 5.0 {
                let deltaMs = Int64(max(100.0, (now - lastActivityTime) * 1000.0))
                macStats.add(dayIndex: today, field: TypingStatsRecord.DayField.typeMs, amount: deltaMs)
                macStats.add(dayIndex: today, field: TypingStatsRecord.DayField.typeChars, amount: chars)
            }
            if burstStartTime == 0 || (now - lastActivityTime) > 5.0 {
                burstStartTime = now
                burstChars = chars
            } else {
                burstChars += chars
                let burstElapsed = now - burstStartTime
                if burstElapsed >= 15.0 && burstChars >= 15 {
                    let cpm = Int64(Double(burstChars) * 60.0 / burstElapsed)
                    if cpm > macStats.bestSpeed && cpm < 400 {
                        macStats.bestSpeed = cpm
                    }
                }
            }
            lastActivityTime = now
        }

        dirty = true
        let updatedMac = macStats
        let updatedMerged = macStats.plus(phoneStats)
        let shouldSave = (now - lastSaveTime) > 15.0
        if shouldSave { lastSaveTime = now }
        let snapshot = shouldSave ? macStats.encode() : nil
        lock.unlock()

        DispatchQueue.main.async {
            self.macStats = updatedMac
            self.mergedStats = updatedMerged
        }
        if let snapshot {
            writeFileAsync(snapshot, to: macFilePath)
        }
    }

    /// 失焦或退出前落盘保存。
    public func flush() {
        lock.lock()
        guard dirty else {
            lock.unlock()
            return
        }
        dirty = false
        lastSaveTime = ProcessInfo.processInfo.systemUptime
        macStats.prune(today: TypingStatsRecord.dayIndex())
        let snapshot = macStats.encode()
        lock.unlock()
        writeFileAsync(snapshot, to: macFilePath)
    }

    /// N 端同步入口：按 deviceId 更新某台关联设备的纯本地统计，返回本机纯本地统计 + 其他所有节点统计字典。
    public func syncWithPeer(deviceId: String, incomingText: String?) -> (localText: String, allPeers: [String: String]) {
        lock.lock()
        if let incoming = incomingText, !incoming.isEmpty, !deviceId.isEmpty {
            let decoded = TypingStatsRecord.decode(incoming)
            if !decoded.isEmpty {
                peerStatsById.removeValue(forKey: "legacy-phone")
                peerStatsById[deviceId] = decoded
                writeFileAsync(decoded.encode(), to: peerFilePath(deviceId: deviceId))
            }
        }
        let macText = macStats.encode()
        let updatedMac = macStats
        let combinedPeers = combinedPeersLocked()
        let updatedMerged = macStats.plus(combinedPeers)
        let peerCount = peerStatsById.count
        let peerHasData = !combinedPeers.isEmpty
        var encodedPeers: [String: String] = [:]
        for (pid, rec) in peerStatsById where pid != deviceId && !rec.isEmpty {
            encodedPeers[pid] = rec.encode()
        }
        lock.unlock()

        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        let timeStr = df.string(from: Date())
        DispatchQueue.main.async {
            self.macStats = updatedMac
            self.phoneStats = combinedPeers
            self.mergedStats = updatedMerged
            self.syncedPeerCount = peerCount
            self.hasPhoneStats = peerHasData
            self.lastPhoneSyncText = peerHasData
                ? "已合并 \(peerCount) 台设备统计（\(timeStr) · 其他端 \(combinedPeers.totalChars) 字）"
                : "已同步（\(timeStr) · 关联设备暂无新记录）"
        }
        return (macText, encodedPeers)
    }

    /// 兼容旧调用：默认以 "android-default" 作为对端 ID。
    public func syncWithPhone(incomingPhoneText: String?) -> String {
        syncWithPeer(deviceId: "android-default", incomingText: incomingPhoneText).localText
    }

    private func writeFileAsync(_ text: String, to path: String) {
        ioQueue.async {
            let dir = (path as NSString).deletingLastPathComponent
            try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            try? text.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }
}
