import Cocoa

public extension Notification.Name {
    static let zimeSchemaDidChange = Notification.Name("com.ziven.zime.schemaDidChange")
    static let zimeOptionsDidChange = Notification.Name("com.ziven.zime.optionsDidChange")
    static let zimeAppSwitchRulesDidChange = Notification.Name("com.ziven.zime.appSwitchRulesDidChange")
}

/// Launches or activates the bundled Flutter Hub, which replaces the former
/// native SwiftUI preferences window on macOS.
final class ZIMEHubLauncher {
    static let shared = ZIMEHubLauncher()

    private let hubBundleId = "com.ziven.zime.zimeControlCenter"

    private init() {}

    func show() {
        if activateRunningHub() { return }
        guard let url = locateHubApp() else {
            showMissingAlert()
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        config.createsNewApplicationInstance = false
        NSWorkspace.shared.openApplication(at: url, configuration: config) { [weak self] app, error in
            DispatchQueue.main.async {
                if let error {
                    self?.showLaunchErrorAlert(error)
                } else {
                    app?.activate(options: [.activateAllWindows])
                }
            }
        }
    }

    private func locateHubApp() -> URL? {
        let fm = FileManager.default
        let env = ProcessInfo.processInfo.environment["ZIME_HUB_APP_PATH"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !env.isEmpty, fm.fileExists(atPath: env) {
            return URL(fileURLWithPath: env)
        }

        let bundled = Bundle.main.bundleURL
            .appendingPathComponent("Contents")
            .appendingPathComponent("Helpers")
            .appendingPathComponent("ZIMEHub.app")
        if fm.fileExists(atPath: bundled.path) {
            return bundled
        }

        // Development fallback when running ZIME.app directly from platforms/macos/build.
        let repoHub = Bundle.main.bundleURL
            .deletingLastPathComponent() // build
            .deletingLastPathComponent() // macos
            .deletingLastPathComponent() // platforms
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("platforms/control-center/build/macos/Build/Products/Release/zime_control_center.app")
        if fm.fileExists(atPath: repoHub.path) {
            return repoHub
        }
        return nil
    }

    private func activateRunningHub() -> Bool {
        guard let app = NSRunningApplication
            .runningApplications(withBundleIdentifier: hubBundleId)
            .first(where: { !$0.isTerminated }) else {
            return false
        }
        app.unhide()
        app.activate(options: [.activateAllWindows])
        return true
    }

    private func showMissingAlert() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "未找到 ZIME Hub"
        alert.informativeText = "ZIME Hub 应随 ZIME.app 一起安装在 Contents/Helpers/ZIMEHub.app。请重新运行 platforms/macos/scripts/build.sh 与 install.sh，或设置 ZIME_HUB_APP_PATH 指向可用的 ZIME Hub 应用。"
        alert.addButton(withTitle: "好")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    private func showLaunchErrorAlert(_ error: Error) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "无法启动 ZIME Hub"
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: "好")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
