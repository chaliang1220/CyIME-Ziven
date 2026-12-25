// Run from platforms/macos with swiftc Sources/ZIME/ClientPreedit.swift Tests/ClientPreedit/main.swift -o /tmp/zime-preedit-test && /tmp/zime-preedit-test
import Cocoa

_ = NSApplication.shared
let client = NSTextView(frame: NSRect(x: 0, y: 0, width: 600, height: 100))
let bridge = ClientPreedit()
var edits = 0
func mark(_ value: NSAttributedString, _ selection: NSRange, _ replacement: NSRange) {
    edits += 1
    client.setMarkedText(value, selectedRange: selection, replacementRange: replacement)
}
func insert(_ value: String, _ replacement: NSRange) {
    client.insertText(value, replacementRange: replacement)
}
func compose(_ keys: String) {
    for _ in keys {
        bridge.float(mark)
        precondition(client.hasMarkedText() && client.markedRange().length == 1)
    }
}
client.string = "前后"
client.setSelectedRange(NSRange(location: 1, length: 0))
for (keys, text) in [("xianzaiyijingshuangbei","现在已经双倍"), ("edu","额度"), ("le","了")] {
    compose(keys)
    bridge.commit(text, insert)
    let before = edits
    bridge.cancel(mark)
    precondition(before == edits && !client.hasMarkedText())
}
precondition(client.string == "前现在已经双倍额度了后")
compose("ceshi")
bridge.cancel(mark)
precondition(client.string == "前现在已经双倍额度了后" && !client.hasMarkedText())
client.setSelectedRange(NSRange(location: 1, length: 2))
compose("jinri")
bridge.commit("今日", insert)
precondition(client.string == "前今日已经双倍额度了后")
bridge.inline(NSAttributedString(string: "shu ru fa"), cursor: 9, mark)
bridge.commit("输入法", insert)
precondition(client.string == "前今日输入法已经双倍额度了后")
print("NSTextView composition, cancellation, selection replacement and inline checks passed")
