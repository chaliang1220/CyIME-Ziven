import Cocoa
import InputMethodKit
import ZIMECore

public enum AppPaths {
    public static var sharedDataDir: String {
        if let resourcePath = Bundle.main.resourcePath {
            let bundled = (resourcePath as NSString).appendingPathComponent("SharedSupport")
            if FileManager.default.fileExists(atPath: bundled) {
                return bundled
            }
        }
        return (NSHomeDirectory() as NSString).appendingPathComponent("Library/ZIME/SharedSupport")
    }

    public static var userDataDir: String {
        (NSHomeDirectory() as NSString).appendingPathComponent("Library/ZIME")
    }

    public static var logDir: String {
        (NSHomeDirectory() as NSString).appendingPathComponent("Library/Logs/ZIME")
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var server: IMKServer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let frameworksPath = Bundle.main.privateFrameworksPath {
            let pluginsDir = (frameworksPath as NSString).appendingPathComponent("rime-plugins")
            setenv("RIME_PLUGINS_DIR", pluginsDir, 1)
        }

        // Start Rime engine on background queue so main run loop & IMK menu stay instant
        DispatchQueue.global(qos: .userInitiated).async {
            RimeEngine.shared.start(
                sharedDataDir: AppPaths.sharedDataDir,
                userDataDir: AppPaths.userDataDir,
                logDir: AppPaths.logDir,
                waitForDeploy: true
            )
            DispatchQueue.main.async {
                ClipboardSyncManager.shared.applyPreferences()
                LocalSendService.shared.applyPreferences()
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindowController.shared.show(userDataDir: AppPaths.userDataDir)
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        ClipboardSyncManager.shared.stop()
        LocalSendService.shared.stop()
        RimeEngine.shared.shutdown()
    }
}
