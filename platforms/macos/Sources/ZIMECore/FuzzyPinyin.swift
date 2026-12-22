import Foundation

public enum FuzzyPinyinGroup: String, CaseIterable, Identifiable {
    case zZh = "z_zh"
    case cCh = "c_ch"
    case sSh = "s_sh"
    case nL = "n_l"
    case fH = "f_h"
    case rL = "r_l"
    case anAng = "an_ang"
    case enEng = "en_eng"
    case inIng = "in_ing"
    case ianIang = "ian_iang"
    case uanUang = "uan_uang"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .zZh: return "z 和 zh"
        case .cCh: return "c 和 ch"
        case .sSh: return "s 和 sh"
        case .nL: return "n 和 l"
        case .fH: return "f 和 h"
        case .rL: return "r 和 l"
        case .anAng: return "an 和 ang"
        case .enEng: return "en 和 eng"
        case .inIng: return "in 和 ing"
        case .ianIang: return "ian 和 iang"
        case .uanUang: return "uan 和 uang"
        }
    }

    public var example: String {
        switch self {
        case .zZh: return "zi 也出“知”，zhi 也出“字”"
        case .cCh: return "ci 也出“吃”，chi 也出“次”"
        case .sSh: return "si 也出“是”，shi 也出“四”"
        case .nL: return "nan 也出“蓝”，lan 也出“南”"
        case .fH: return "fu 也出“湖”，hu 也出“福”"
        case .rL: return "ruo 也出“落”，luo 也出“弱”"
        case .anAng: return "fan 也出“方”，fang 也出“饭”"
        case .enEng: return "chen 也出“成”，cheng 也出“陈”"
        case .inIng: return "xin 也出“星”，xing 也出“新”"
        case .ianIang: return "xian 也出“想”，xiang 也出“先”"
        case .uanUang: return "zhuan 也出“装”，zhuang 也出“专”"
        }
    }

    public var rules: [String] {
        switch self {
        case .zZh: return ["derive/^zh/z/", "derive/^z([^h])/zh$1/"]
        case .cCh: return ["derive/^ch/c/", "derive/^c([^h])/ch$1/"]
        case .sSh: return ["derive/^sh/s/", "derive/^s([^h])/sh$1/"]
        case .nL: return ["derive/^n/l/", "derive/^l/n/"]
        case .fH: return ["derive/^f/h/", "derive/^h/f/"]
        case .rL: return ["derive/^r/l/", "derive/^l/r/"]
        case .anAng: return ["derive/(^|[^iu])ang$/$1an/", "derive/(^|[^iu])an$/$1ang/"]
        case .enEng: return ["derive/eng$/en/", "derive/en$/eng/"]
        case .inIng: return ["derive/ing$/in/", "derive/in$/ing/"]
        case .ianIang: return ["derive/iang$/ian/", "derive/ian$/iang/"]
        case .uanUang: return ["derive/uang$/uan/", "derive/uan$/uang/"]
        }
    }

    public var penalizedRules: [String] {
        rules.map { rule in
            guard rule.hasPrefix("derive/") else { return rule }
            return "fuzz/" + rule.dropFirst("derive/".count)
        }
    }
}

public enum FuzzyPinyin {
    public static func normalize(_ ids: [String]) -> [String] {
        let selected = Set(ids)
        return FuzzyPinyinGroup.allCases.filter { selected.contains($0.rawValue) }.map(\.rawValue)
    }

    public static func groups(for ids: [String]) -> [FuzzyPinyinGroup] {
        let selected = Set(ids)
        return FuzzyPinyinGroup.allCases.filter { selected.contains($0.rawValue) }
    }

    public static func rules(for ids: [String]) -> [String] {
        groups(for: ids).flatMap(\.penalizedRules)
    }
}

public enum FuzzyPinyinPatcher {
    public static let startMarker = "# BEGIN ZIME SPELLING"
    public static let endMarker = "# END ZIME SPELLING"
    public static let algebraKey = "speller/algebra"

    public static func apply(
        sharedDataDir: String,
        userDataDir: String,
        fuzzyIDs: [String],
        doublePinyin: Bool
    ) -> Bool {
        let fuzzy = FuzzyPinyin.rules(for: fuzzyIDs)
        let fm = FileManager.default
        let sharedURL = URL(fileURLWithPath: sharedDataDir, isDirectory: true)
        let userURL = URL(fileURLWithPath: userDataDir, isDirectory: true)
        var targets = ["rime_ice"]
        let files = (try? fm.contentsOfDirectory(atPath: sharedURL.path)) ?? []
        let doubles = files.compactMap { name -> String? in
            guard name.hasPrefix("double_pinyin"), name.hasSuffix(".schema.yaml") else { return nil }
            return String(name.dropLast(".schema.yaml".count))
        }.sorted()
        targets.append(contentsOf: doubles)

        var changed = false
        for id in targets {
            let schemaURL = sharedURL.appendingPathComponent("\(id).schema.yaml")
            guard fm.fileExists(atPath: schemaURL.path) else { continue }
            let active = !fuzzy.isEmpty && (id == "rime_ice" || doublePinyin)
            let lines: [String]
            if active {
                guard let schema = try? String(contentsOf: schemaURL, encoding: .utf8),
                      let algebra = algebraRules(from: schema) else { continue }
                let fuzzyStage = erasedFirst(algebra, fuzzy)
                lines = algebraLines(fuzzyStage + algebra)
            } else {
                lines = []
            }
            if writePatch(userDataDir: userURL, id: id, lines: lines) {
                changed = true
            }
        }
        return changed
    }

    public static func algebraRules(from schema: String) -> [String]? {
        let lines = schema.components(separatedBy: .newlines)
        var inSpeller = false
        var algebraIndent = -1
        var rules: [String] = []
        var foundAlgebra = false

        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                continue
            }
            let indent = rawLine.prefix { $0 == " " || $0 == "\t" }.count
            if !inSpeller {
                if indent == 0 && trimmed == "speller:" {
                    inSpeller = true
                }
                continue
            }
            if indent == 0 {
                break
            }
            if algebraIndent < 0 {
                if trimmed == "algebra:" || trimmed.hasPrefix("algebra: #") {
                    algebraIndent = indent
                    foundAlgebra = true
                }
                continue
            }
            if indent <= algebraIndent {
                if trimmed.hasPrefix("- ") || trimmed == "-" {
                    // YAML permits list items at the same indentation as their key.
                } else {
                    break
                }
            }
            let item: String
            if let dashRange = rawLine.range(of: "- ", options: [], range: rawLine.index(rawLine.startIndex, offsetBy: 0)..<rawLine.endIndex),
               indent >= algebraIndent {
                let prefix = rawLine[..<dashRange.lowerBound]
                guard prefix.allSatisfy({ $0 == " " || $0 == "\t" }) else { continue }
                item = String(rawLine[dashRange.upperBound...])
            } else {
                continue
            }
            let value = stripComment(item).trimmingCharacters(in: .whitespaces)
            if !value.isEmpty {
                rules.append(unquoteScalar(value))
            }
        }
        return foundAlgebra ? rules : nil
    }

    private static func stripComment(_ raw: String) -> String {
        var result = ""
        var quote: Character?
        var escaped = false
        var previous: Character = " "
        for ch in raw {
            if escaped {
                result.append(ch)
                escaped = false
                previous = ch
                continue
            }
            if quote == "\"", ch == "\\" {
                result.append(ch)
                escaped = true
                previous = ch
                continue
            }
            if let q = quote {
                result.append(ch)
                if ch == q { quote = nil }
                previous = ch
                continue
            }
            if ch == "\"" || ch == "'" {
                quote = ch
                result.append(ch)
                previous = ch
                continue
            }
            if ch == "#" && (previous == " " || previous == "\t") {
                break
            }
            result.append(ch)
            previous = ch
        }
        return result
    }

    private static func unquoteScalar(_ value: String) -> String {
        if value.count >= 2, value.hasPrefix("\""), value.hasSuffix("\"") {
            let inner = String(value.dropFirst().dropLast())
            return inner
                .replacingOccurrences(of: "\\\"", with: "\"")
                .replacingOccurrences(of: "\\\\", with: "\\")
        }
        if value.count >= 2, value.hasPrefix("'"), value.hasSuffix("'") {
            return String(value.dropFirst().dropLast()).replacingOccurrences(of: "''", with: "'")
        }
        return value
    }

    public static func erasedFirst(_ algebra: [String], _ fuzzy: [String]) -> [String] {
        guard !fuzzy.isEmpty else { return [] }
        let pinyinStage = algebra.prefix { !$0.hasPrefix("xform/") && !$0.hasPrefix("xlit/") }
        return pinyinStage.filter { $0.hasPrefix("erase/") } + fuzzy
    }

    private static func quote(_ value: String) -> String {
        "\"" + value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    private static func algebraLines(_ rules: [String]) -> [String] {
        ["\"\(algebraKey)\":" ] + rules.map { "  - " + quote($0) }
    }

    private static func managedRegex(start: String, end: String) -> NSRegularExpression {
        let pattern = "(?m)^[ \\t]*\(NSRegularExpression.escapedPattern(for: start))\\r?\\n[\\s\\S]*?^[ \\t]*\(NSRegularExpression.escapedPattern(for: end))(?:\\r?\\n|$)"
        return try! NSRegularExpression(pattern: pattern)
    }

    public static func withoutBlock(_ original: String, start: String = startMarker, end: String = endMarker) -> String {
        let ns = original as NSString
        return managedRegex(start: start, end: end).stringByReplacingMatches(
            in: original,
            range: NSRange(location: 0, length: ns.length),
            withTemplate: ""
        )
    }

    public static func patch(_ original: String, lines: [String]) -> String? {
        let allLines = original.components(separatedBy: .newlines)
        let starts = allLines.filter { $0.trimmingCharacters(in: .whitespaces) == startMarker }.count
        let ends = allLines.filter { $0.trimmingCharacters(in: .whitespaces) == endMarker }.count
        if starts != ends || starts > 1 { return nil }

        let base = withoutBlock(original)
        if lines.isEmpty { return base }

        let newline = original.contains("\r\n") ? "\r\n" : "\n"
        let baseNS = base as NSString
        let patchRegex = try! NSRegularExpression(pattern: "(?m)^patch:[ \\t]*(?:#[^\\r\\n]*)?(?:\\r?\\n|$)")
        let patchMatch = patchRegex.firstMatch(in: base, range: NSRange(location: 0, length: baseNS.length))
        var indentation = "  "
        if let match = patchMatch {
            let tailStart = match.range.location + match.range.length
            if tailStart < baseNS.length {
                let tail = baseNS.substring(from: tailStart)
                let indentRegex = try! NSRegularExpression(pattern: "(?m)^([ ]+)\\S")
                if let m = indentRegex.firstMatch(in: tail, range: NSRange(location: 0, length: (tail as NSString).length)),
                   m.numberOfRanges > 1 {
                    indentation = (tail as NSString).substring(with: m.range(at: 1))
                }
            }
        }
        let block = indentation + startMarker + newline
            + lines.map { indentation + $0 + newline }.joined()
            + indentation + endMarker + newline
        if let match = patchMatch {
            let at = match.range.location + match.range.length
            let beforeRaw = baseNS.substring(to: at)
            let before = beforeRaw.hasSuffix("\n") ? beforeRaw : beforeRaw + newline
            return before + block + baseNS.substring(from: at)
        }
        var head = base.trimmingCharacters(in: .whitespacesAndNewlines)
        if head.hasSuffix("...") {
            head = String(head.dropLast(3)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return (head.isEmpty ? "" : head + newline) + "patch:" + newline + block
    }

    private static func writePatch(userDataDir: URL, id: String, lines: [String]) -> Bool {
        let fm = FileManager.default
        let customURL = userDataDir.appendingPathComponent("\(id).custom.yaml")
        let existed = fm.fileExists(atPath: customURL.path)
        let original = existed ? (try? String(contentsOf: customURL, encoding: .utf8)) ?? "" : ""
        let outside = withoutBlock(original)

        var wanted = lines
        if !wanted.isEmpty && outside.contains(algebraKey) {
            // Respect an explicit speller/algebra patch written outside our managed block.
            wanted = []
        }
        guard let updated = patch(original, lines: wanted) else { return false }
        if updated == original { return false }

        let meaningful = updated.components(separatedBy: .newlines).contains { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            return !trimmed.isEmpty && !trimmed.hasPrefix("#") && trimmed != "patch:"
        }
        if !meaningful {
            if existed {
                try? fm.removeItem(at: customURL)
                return true
            }
            return false
        }
        do {
            try fm.createDirectory(at: userDataDir, withIntermediateDirectories: true)
            try Data(updated.utf8).write(to: customURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
