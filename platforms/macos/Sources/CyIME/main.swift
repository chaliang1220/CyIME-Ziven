import Cocoa
import InputMethodKit

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate

let connectionName = Bundle.main.object(forInfoDictionaryKey: "InputMethodConnectionName") as? String
    ?? "CyIME_1_Connection"
let bundleId = Bundle.main.bundleIdentifier ?? "com.cyletix.inputmethod.CyIME"
delegate.server = IMKServer(name: connectionName, bundleIdentifier: bundleId)

app.run()
