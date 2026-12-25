import Cocoa

/// Keep the host's composition alive even when the actual preedit is drawn in ZIME.
/// Empty marked text ends composition in some clients and can let the raw key through.
final class ClientPreedit {
    enum Mode { case idle, inline, floating }
    private(set) var mode: Mode = .idle
    private let anchor = NSAttributedString(string: "\u{200B}", attributes: [.underlineStyle: 0])
    private let replacement = NSRange(location: NSNotFound, length: 0)

    func float(_ mark: (NSAttributedString, NSRange, NSRange) -> Void) {
        mode = .floating
        mark(anchor, NSRange(location: anchor.length, length: 0), replacement)
    }

    func inline(_ text: NSAttributedString, cursor: Int,
                _ mark: (NSAttributedString, NSRange, NSRange) -> Void) {
        mode = .inline
        mark(text, NSRange(location: cursor, length: 0), replacement)
    }

    func commit(_ text: String, _ insert: (String, NSRange) -> Void) {
        // insertText replaces the marked range. Do not send a second empty edit.
        mode = .idle
        insert(text, replacement)
    }

    func cancel(_ mark: (NSAttributedString, NSRange, NSRange) -> Void) {
        guard mode != .idle else { return }
        mode = .idle
        mark(NSAttributedString(string: ""), NSRange(location: 0, length: 0), replacement)
    }
}
