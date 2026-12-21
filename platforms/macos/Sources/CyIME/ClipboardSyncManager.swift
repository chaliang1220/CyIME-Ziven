import Cocoa
import CyIMECore

final class SystemClipboardStorage: ClipboardStorage {
    func readText() -> String? {
        if Thread.isMainThread {
            return NSPasteboard.general.string(forType: .string)
        }
        return DispatchQueue.main.sync {
            NSPasteboard.general.string(forType: .string)
        }
    }

    func writeText(_ text: String) -> Bool {
        let work: () -> Bool = {
            let pb = NSPasteboard.general
            pb.clearContents()
            return pb.setString(text, forType: .string)
        }
        if Thread.isMainThread {
            return work()
        }
        return DispatchQueue.main.sync(execute: work)
    }
}

public final class ClipboardSyncManager: ObservableObject {
    public static let shared = ClipboardSyncManager()

    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var statusText: String = "未启动"

    private var server: ClipboardSyncServer?
    private let storage = SystemClipboardStorage()

    private init() {}

    public func applyPreferences() {
        let prefs = CyIMEPreferences.shared
        if !prefs.clipboardSyncEnabled {
            stop()
            return
        }
        start(
            port: UInt16(clamping: prefs.clipboardSyncPort),
            pairingCode: prefs.clipboardPairingCode,
            allowSend: prefs.clipboardAllowSend,
            allowReceive: prefs.clipboardAllowReceive
        )
    }

    public func start(port: UInt16, pairingCode: String, allowSend: Bool, allowReceive: Bool) {
        stop()
        let config = ClipboardSyncServer.Config(
            port: port,
            pairingCode: pairingCode,
            allowSendToPhone: allowSend,
            allowReceiveFromPhone: allowReceive,
            bindLocalhostOnly: false
        )
        let srv = ClipboardSyncServer(storage: storage, config: config)
        srv.onStatusChanged = { [weak self] running, msg in
            self?.isRunning = running
            self?.statusText = msg
        }
        do {
            try srv.start()
            self.server = srv
        } catch {
            self.isRunning = false
            self.statusText = "启动失败：\(error.localizedDescription)"
        }
    }

    public func stop() {
        server?.stop()
        server = nil
        isRunning = false
        statusText = "未启动"
    }

    public var serverURLDisplay: String {
        let ip = ClipboardSyncServer.localLANAddress() ?? "127.0.0.1"
        return "http://\(ip):\(CyIMEPreferences.shared.clipboardSyncPort)"
    }
}
