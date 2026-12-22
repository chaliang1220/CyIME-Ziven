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

    public mutating func prune(today: Int) {
        days = days.filter { $0.key > today - Self.keepDays && $0.key <= today + 1 }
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

    /// 合并两份不同设备的独立计数（G-Counter 相加，不重复计算、不丢增量）。
    public func plus(_ other: TypingStatsRecord) -> TypingStatsRecord {
        if other.isEmpty { return self }
        if self.isEmpty { return other }
        var out = self
        for (dayIdx, vals) in other.days {
            var target = out.days[dayIdx] ?? Array(repeating: 0, count: DayField.size)
            for i in 0..<min(target.count, vals.count) {
                target[i] += vals[i]
            }
            out.days[dayIdx] = target
        }
        for i in 0..<min(out.total.count, other.total.count) {
            out.total[i] += other.total[i]
        }
        for i in 0..<min(out.hours.count, other.hours.count) {
            out.hours[i] += other.hours[i]
        }
        for i in 0..<min(out.sources.count, other.sources.count) {
            out.sources[i] += other.sources[i]
        }
        for i in 0..<min(out.fixes.count, other.fixes.count) {
            out.fixes[i] += other.fixes[i]
        }
        for (k, v) in other.wrongPairs {
            out.wrongPairs[k, default: 0] += v
        }
        for (id, b) in other.combos {
            if var a = out.combos[id] {
                let sameDay = a.counts.count > 9 && b.counts.count > 9 && a.counts[8] > 0 && b.counts[8] > 0 && a.counts[9] == b.counts[9]
                for i in 0..<min(a.counts.count, b.counts.count) {
                    if i == 8 {
                        a.counts[i] += b.counts[i] - (sameDay ? 1 : 0)
                    } else if i == 9 {
                        a.counts[i] = max(a.counts[i], b.counts[i])
                    } else {
                        a.counts[i] += b.counts[i]
                    }
                }
                out.combos[id] = a
            } else {
                out.combos[id] = b
            }
        }
        out.bestSpeed = max(out.bestSpeed, other.bestSpeed)
        out.legacyBestSpeed = max(out.legacyBestSpeed, other.legacyBestSpeed)
        out.bestDayChars = max(out.bestDayChars, other.bestDayChars)
        if other.bestDayChars > self.bestDayChars {
            out.bestDay = other.bestDay
        }
        for (k, v) in out.days {
            if v[DayField.chars] > out.bestDayChars {
                out.bestDayChars = v[DayField.chars]
                out.bestDay = k
            }
        }
        return out
    }

    // MARK: - Encode / Decode (compatible with Android TypingStatsData v=1)

    public func encode() -> String {
        var lines: [String] = []
        lines.append("v=1")
        lines.append("total=" + total.map(String.init).joined(separator: ","))
        lines.append("hours=" + hours.map(String.init).joined(separator: ","))
        lines.append("sources=" + sources.map(String.init).joined(separator: ","))
        lines.append("fixes=" + fixes.map(String.init).joined(separator: ","))
        let pairsStr = wrongPairs.keys.sorted().compactMap { k -> String? in
            guard let v = wrongPairs[k], v > 0 else { return nil }
            return "\(k):\(v)"
        }.joined(separator: ",")
        lines.append("pairs=" + pairsStr)
        lines.append("best=\(legacyBestSpeed),\(bestDayChars),\(bestDay)")
        lines.append("best2=\(bestSpeed)")
        if !lineage.isEmpty {
            lines.append("id=\(lineage)")
        }
        if !mergedLineages.isEmpty {
            lines.append("merged=" + mergedLineages.joined(separator: ","))
        }
        for id in combos.keys.sorted() {
            guard let c = combos[id] else { continue }
            let cleanLabel = c.label.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\r", with: " ")
            lines.append("c/\(id)=" + c.counts.map(String.init).joined(separator: ",") + ";" + cleanLabel)
        }
        for dayIdx in days.keys.sorted() {
            guard let vals = days[dayIdx] else { continue }
            lines.append("d\(dayIdx)=" + vals.map(String.init).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    public static func decode(_ text: String) -> TypingStatsRecord {
        var out = TypingStatsRecord()
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = String(rawLine)
            guard let eqIdx = line.firstIndex(of: "=") else { continue }
            let key = String(line[..<eqIdx])
            let value = String(line[line.index(after: eqIdx)...])
            switch key {
            case "total":
                fill(&out.total, from: value)
            case "hours":
                fill(&out.hours, from: value)
            case "sources":
                fill(&out.sources, from: value)
            case "fixes":
                fill(&out.fixes, from: value)
            case "pairs":
                for token in value.split(separator: ",") {
                    let parts = token.split(separator: ":")
                    if parts.count == 2, let idx = Int(parts[0]), let cnt = Int64(parts[1]), cnt > 0 {
                        out.wrongPairs[idx] = cnt
                    }
                }
            case "best":
                let parts = value.split(separator: ",")
                if parts.count >= 1 { out.legacyBestSpeed = Int64(parts[0]) ?? 0 }
                if parts.count >= 2 { out.bestDayChars = Int64(parts[1]) ?? 0 }
                if parts.count >= 3 { out.bestDay = Int(parts[2]) ?? 0 }
            case "best2":
                out.bestSpeed = Int64(value.trimmingCharacters(in: .whitespaces)) ?? 0
            case "id":
                out.lineage = value.trimmingCharacters(in: .whitespaces)
            case "merged":
                out.mergedLineages = value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            default:
                if key.hasPrefix("c/") {
                    let id = String(key.dropFirst(2))
                    if let semi = value.firstIndex(of: ";") {
                        let nums = String(value[..<semi])
                        let label = String(value[value.index(after: semi)...])
                        var counts = Array(repeating: Int64(0), count: 12)
                        fill(&counts, from: nums)
                        out.combos[id] = ComboRecord(id: id, label: label, counts: counts)
                    }
                } else if key.hasPrefix("d"), let dayIdx = Int(key.dropFirst()) {
                    var arr = Array(repeating: Int64(0), count: DayField.size)
                    fill(&arr, from: value)
                    out.days[dayIdx] = arr
                }
            }
        }
        return out
    }

    private static func fill(_ target: inout [Int64], from value: String) {
        let parts = value.split(separator: ",", omittingEmptySubsequences: false)
        for i in 0..<min(target.count, parts.count) {
            target[i] = Int64(parts[i].trimmingCharacters(in: .whitespaces)) ?? 0
        }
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
    public func recordKeyDown(isDelete: Bool) {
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
