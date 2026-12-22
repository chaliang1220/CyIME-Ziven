import Foundation

public struct PairedSymbolPair: Equatable {
    public let open: String
    public let close: String

    public init(open: String, close: String) {
        self.open = open
        self.close = close
    }
}

public struct PairedSymbolKey: Equatable {
    public let pair: PairedSymbolPair
    public let isOpening: Bool

    public init(pair: PairedSymbolPair, isOpening: Bool) {
        self.pair = pair
        self.isOpening = isOpening
    }
}

public enum PairedSymbols {
    public static let pairs: [String: String] = [
        "“": "”",
        "‘": "’",
        "（": "）",
        "(": ")",
        "《": "》",
        "〈": "〉",
        "「": "」",
        "『": "』",
        "【": "】",
        "〔": "〕",
        "〖": "〗",
        "［": "］",
        "[": "]",
        "｛": "｝",
        "{": "}",
    ]

    public static let asciiPairs: [PairedSymbolPair] = [
        PairedSymbolPair(open: "(", close: ")"),
        PairedSymbolPair(open: "[", close: "]"),
        PairedSymbolPair(open: "{", close: "}"),
    ]

    public static let chinesePairs: [PairedSymbolPair] = [
        PairedSymbolPair(open: "（", close: "）"),
        PairedSymbolPair(open: "【", close: "】"),
        PairedSymbolPair(open: "「", close: "」"),
    ]

    private static let openKeys: Set<String> = ["(", "[", "{"]
    private static let closeKeys: Set<String> = [")", "]", "}"]

    /// Maps a physical bracket key to the pair that should be inserted.
    /// Full-width Chinese brackets are used only while Chinese punctuation is active.
    public static func key(for literal: String, chinesePunctuation: Bool) -> PairedSymbolKey? {
        guard literal.count == 1, openKeys.contains(literal) || closeKeys.contains(literal) else {
            return nil
        }
        let isOpening = openKeys.contains(literal)
        let index: Int
        switch literal {
        case "(", ")": index = 0
        case "[", "]": index = 1
        case "{", "}": index = 2
        default: return nil
        }
        let table = chinesePunctuation ? chinesePairs : asciiPairs
        return PairedSymbolKey(pair: table[index], isOpening: isOpening)
    }

    public static func isEmptyPairAround(before: String?, after: String?) -> Bool {
        guard let beforeChar = before?.last,
              let afterChar = after?.first,
              let close = pairs[String(beforeChar)] else { return false }
        return String(afterChar) == close
    }

    public static func closing(forOpen open: String) -> String? {
        pairs[open]
    }
}
