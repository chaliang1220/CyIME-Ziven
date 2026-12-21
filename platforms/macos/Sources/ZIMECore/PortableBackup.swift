import Foundation
import CZimeCore

// MARK: - ZIME Portable Backup JSON v1 (powered by Rust shared/core zime-core)

public struct ZIMEPortableBackup: Codable {
    public var schema: Int = 1
    public var source: String? = "macos"
    public var preferences: [String: String]? = [:]
    public var typing: ZIMETypingSection?
    public var shared: ZIMESharedSection?
    public var phrases: [ZIMEBackupPhrase] = []
}

public struct ZIMETypingSection: Codable, Equatable {
    public var Prediction: Bool
    public var Continuous: Bool
    public var MixedInput: Bool
    public var NeighborCorrection: Bool

    public init(Prediction: Bool = true, Continuous: Bool = true, MixedInput: Bool = true, NeighborCorrection: Bool = false) {
        self.Prediction = Prediction
        self.Continuous = Continuous
        self.MixedInput = MixedInput
        self.NeighborCorrection = NeighborCorrection
    }
}

public struct ZIMESharedSection: Codable, Equatable {
    public var Theme: String?
    public var FontSize: Int?
    public var CandidateComments: String?
    public var PreeditPosition: String?
    public var TraditionalOutput: Bool?
    public var ChinesePunctuation: Bool?
    public var NeighborCorrection: Bool?
    public var Prediction: Bool?
    public var MixedInput: Bool?
}

public struct ZIMEBackupPhrase: Codable, Equatable, Identifiable {
    public var Code: String
    public var Text: String
    public var Weight: Int?

    public var id: String { "\(Code)\t\(Text)" }

    public init(Code: String, Text: String, Weight: Int? = nil) {
        self.Code = Code
        self.Text = Text
        self.Weight = Weight
    }
}

public struct PortableImportSummary: Codable, Equatable {
    public let applied_preferences: Bool
    public let imported_phrases: Int
    public let imported_dictionaries: Int

    public var appliedPreferences: Bool { applied_preferences }
    public var importedPhrases: Int { imported_phrases }
    public var importedDictionaries: Int { imported_dictionaries }
}

private struct RustImportResult: Codable {
    let ok: Bool
    let error: String?
    let summary: PortableImportSummary?
    let shared: ZIMESharedSection?
    let typing: ZIMETypingSection?
}

private struct RustExportPrefsInput: Codable {
    let source: String
    let preferences: [String: String]
    let shared: ZIMESharedSection
    let typing: ZIMETypingSection
}

public enum PortableBackupError: LocalizedError {
    case rustError(String)
    case encodingError

    public var errorDescription: String? {
        switch self {
        case .rustError(let msg): return msg
        case .encodingError: return "UTF-8 编码错误"
        }
    }
}

public enum RustCoreInfo {
    public static var version: String {
        guard let ptr = zime_core_version() else { return "unknown" }
        defer { zime_string_free(ptr) }
        return String(cString: ptr)
    }
}

// MARK: - Custom Phrase Store (backed by Rust zime-core)

public enum CustomPhraseStore {
    public static func load(userDataDir: String) -> [ZIMEBackupPhrase] {
        let jsonPtr: UnsafeMutablePointer<CChar>? = userDataDir.withCString { cDir in
            zime_phrases_load_json(cDir)
        }
        guard let ptr = jsonPtr else { return [] }
        defer { zime_string_free(ptr) }
        let json = String(cString: ptr)
        return (try? JSONDecoder().decode([ZIMEBackupPhrase].self, from: Data(json.utf8))) ?? []
    }

    public static func save(_ phrases: [ZIMEBackupPhrase], userDataDir: String) throws {
        let data = try JSONEncoder().encode(phrases)
        guard let json = String(data: data, encoding: .utf8) else {
            throw PortableBackupError.encodingError
        }
        let code: Int32 = userDataDir.withCString { cDir in
            json.withCString { cJson in
                zime_phrases_save_json(cDir, cJson)
            }
        }
        if code != 0 {
            throw PortableBackupError.rustError("Rust 保存短语失败（code=\(code)）")
        }
    }

    public static func isValidCode(_ code: String) -> Bool {
        guard !code.isEmpty, code.count <= 32 else { return false }
        return code.unicodeScalars.allSatisfy { $0.value >= 97 && $0.value <= 122 }
    }
}

// MARK: - Portable Backup Importer / Exporter (backed by Rust zime-core)

public enum PortableBackupManager {
    public static func exportJSONData(prefs: ZIMEPreferences, userDataDir: String) throws -> Data {
        let themeString: String = {
            switch prefs.theme {
            case .light: return "light"
            case .dark: return "dark"
            case .system, .glass: return "system"
            }
        }()

        let input = RustExportPrefsInput(
            source: "macos",
            preferences: [
                "activeSchemaId": prefs.activeSchemaId,
                "orientation": prefs.orientation.rawValue,
                "theme": prefs.theme.rawValue
            ],
            shared: ZIMESharedSection(
                Theme: themeString,
                FontSize: max(12, min(44, Int(prefs.fontSize))),
                CandidateComments: prefs.candidateComments.rawValue,
                PreeditPosition: prefs.preeditPosition.rawValue,
                TraditionalOutput: prefs.traditionalOutput,
                ChinesePunctuation: prefs.chinesePunctuation,
                NeighborCorrection: prefs.neighborCorrection,
                Prediction: true,
                MixedInput: true
            ),
            typing: ZIMETypingSection(
                Prediction: true,
                Continuous: true,
                MixedInput: true,
                NeighborCorrection: prefs.neighborCorrection
            )
        )

        let prefsData = try JSONEncoder().encode(input)
        guard let prefsJSON = String(data: prefsData, encoding: .utf8) else {
            throw PortableBackupError.encodingError
        }

        let outPtr: UnsafeMutablePointer<CChar>? = prefsJSON.withCString { cPrefs in
            userDataDir.withCString { cDir in
                zime_backup_export_json(cPrefs, cDir)
            }
        }
        guard let ptr = outPtr else {
            throw PortableBackupError.rustError("Rust 导出跨端备份失败")
        }
        defer { zime_string_free(ptr) }
        return Data(String(cString: ptr).utf8)
    }

    public static func importJSONData(
        _ data: Data,
        into prefs: ZIMEPreferences,
        userDataDir: String,
        mergePreferences: Bool = true,
        mergePhrases: Bool = true,
        mergeDictionaries: Bool = true
    ) throws -> PortableImportSummary {
        guard let backupJSON = String(data: data, encoding: .utf8) else {
            throw PortableBackupError.encodingError
        }

        let resPtr: UnsafeMutablePointer<CChar>? = backupJSON.withCString { cJson in
            userDataDir.withCString { cDir in
                zime_backup_import_json(cJson, cDir, mergePhrases ? 1 : 0, mergeDictionaries ? 1 : 0)
            }
        }
        guard let ptr = resPtr else {
            throw PortableBackupError.rustError("Rust 导入调用返回空")
        }
        defer { zime_string_free(ptr) }

        let result = try JSONDecoder().decode(RustImportResult.self, from: Data(String(cString: ptr).utf8))
        guard result.ok, let summary = result.summary else {
            throw PortableBackupError.rustError(result.error ?? "导入失败")
        }

        if mergePreferences {
            if let shared = result.shared {
                if let t = shared.Theme {
                    switch t {
                    case "light": prefs.theme = .light
                    case "dark": prefs.theme = .dark
                    case "system": prefs.theme = .system
                    default: break
                    }
                }
                if let fs = shared.FontSize, fs >= 12 && fs <= 44 {
                    prefs.fontSize = Double(min(fs, 24))
                }
                if let cc = shared.CandidateComments, let mode = CandidateCommentMode(rawValue: cc) {
                    prefs.candidateComments = mode
                }
                if let pp = shared.PreeditPosition, let pos = PreeditPositionMode(rawValue: pp) {
                    prefs.preeditPosition = pos
                }
                if let trad = shared.TraditionalOutput {
                    prefs.traditionalOutput = trad
                }
                if let punct = shared.ChinesePunctuation {
                    prefs.chinesePunctuation = punct
                }
                if let corr = shared.NeighborCorrection {
                    prefs.neighborCorrection = corr
                }
            }
            if let typing = result.typing {
                prefs.neighborCorrection = typing.NeighborCorrection
            }
        }

        return summary
    }
}
