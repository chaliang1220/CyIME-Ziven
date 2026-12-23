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
    private var bridgeObservers: [NSObjectProtocol] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let frameworksPath = Bundle.main.privateFrameworksPath {
            let pluginsDir = (frameworksPath as NSString).appendingPathComponent("rime-plugins")
            setenv("RIME_PLUGINS_DIR", pluginsDir, 1)
        }

        installBridgeObservers()
        ZimeControlServer.shared.start()
        // 同步服务不依赖 Rime 引擎初始化，避免引擎异常时局域网同步一起失效。
        ClipboardSyncManager.shared.applyPreferences()
        // Ensure the resident app owns periodic WebDAV sync even when Hub is closed.
        _ = WebDAVSyncManager.shared
        WebDAVSyncManager.shared.scheduleAutoSyncIfEnabled()

        // Apply fuzzy pinyin patches from the current preferences before librime deploys.
        _ = FuzzyPinyinPatcher.apply(
            sharedDataDir: AppPaths.sharedDataDir,
            userDataDir: AppPaths.userDataDir,
            fuzzyIDs: ZIMEPreferences.shared.fuzzyPinyin,
            doublePinyin: ZIMEPreferences.shared.fuzzyDoublePinyin
        )

        // Start Rime engine on background queue so main run loop & IMK menu stay instant
        DispatchQueue.global(qos: .userInitiated).async {
            RimeEngine.shared.start(
                sharedDataDir: AppPaths.sharedDataDir,
                userDataDir: AppPaths.userDataDir,
                logDir: AppPaths.logDir,
                waitForDeploy: true
            )
            DispatchQueue.main.async {
                LocalSendService.shared.applyPreferences()
            }
        }
    }

    private func installBridgeObservers() {
        let center = DistributedNotificationCenter.default()
        let queue = OperationQueue.main
        bridgeObservers.append(center.addObserver(
            forName: Notification.Name("com.ziven.zime.preferencesChanged"),
            object: nil,
            queue: queue
        ) { [weak self] _ in
            self?.handlePreferencesChanged()
        })
        bridgeObservers.append(center.addObserver(
            forName: Notification.Name("com.ziven.zime.redeploy"),
            object: nil,
            queue: queue
        ) { _ in
            RimeEngine.shared.redeploy()
        })
        bridgeObservers.append(center.addObserver(
            forName: Notification.Name("com.ziven.zime.syncUserData"),
            object: nil,
            queue: queue
        ) { _ in
            _ = RimeEngine.shared.syncUserData()
            RimeEngine.shared.reloadLearnedWords()
        })
        bridgeObservers.append(center.addObserver(
            forName: Notification.Name("com.ziven.zime.voiceInput"),
            object: nil,
            queue: queue
        ) { _ in
            VoiceHUDController.shared.showAndStartListening()
        })
        bridgeObservers.append(center.addObserver(
            forName: Notification.Name("com.ziven.zime.textRewrite"),
            object: nil,
            queue: queue
        ) { _ in
            TextRewriteHUDController.shared.show()
        })
        bridgeObservers.append(center.addObserver(
            forName: Notification.Name("com.ziven.zime.screenOCR"),
            object: nil,
            queue: queue
        ) { _ in
            ScreenOCRService.captureInteractiveAndRecognize { result in
                if case .success(let text) = result {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(text, forType: .string)
                }
            }
        })
    }

    private func handlePreferencesChanged() {
        let oldSchema = ZIMEPreferences.shared.activeSchemaId
        let oldAppSwitchEnabled = ZIMEPreferences.shared.appSwitchEnabled
        let oldAppSwitchRules = ZIMEPreferences.shared.appSwitchRules
        let oldFuzzy = ZIMEPreferences.shared.fuzzyPinyin
        let oldFuzzyDouble = ZIMEPreferences.shared.fuzzyDoublePinyin
        ZIMEPreferences.shared.reloadFromDefaults()
        let newSchema = ZIMEPreferences.shared.activeSchemaId
        let prefs = ZIMEPreferences.shared
        ClipboardSyncManager.shared.applyPreferences()
        LocalSendService.shared.applyPreferences()
        WebDAVSyncManager.shared.scheduleAutoSyncIfEnabled()
        if oldFuzzy != prefs.fuzzyPinyin || oldFuzzyDouble != prefs.fuzzyDoublePinyin {
            let changed = FuzzyPinyinPatcher.apply(
                sharedDataDir: AppPaths.sharedDataDir,
                userDataDir: AppPaths.userDataDir,
                fuzzyIDs: prefs.fuzzyPinyin,
                doublePinyin: prefs.fuzzyDoublePinyin
            )
            if changed {
                RimeEngine.shared.redeploy()
            }
        }
        if oldSchema != newSchema {
            NotificationCenter.default.post(name: .zimeSchemaDidChange, object: newSchema)
        } else {
            NotificationCenter.default.post(name: .zimeOptionsDidChange, object: nil)
        }
        if oldSchema != newSchema
            || oldAppSwitchEnabled != prefs.appSwitchEnabled
            || oldAppSwitchRules != prefs.appSwitchRules {
            NotificationCenter.default.post(name: .zimeAppSwitchRulesDidChange, object: nil)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        ZIMEHubLauncher.shared.show()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        for observer in bridgeObservers {
            DistributedNotificationCenter.default().removeObserver(observer)
        }
        bridgeObservers.removeAll()
        ClipboardSyncManager.shared.stop()
        LocalSendService.shared.stop()
        ZimeControlServer.shared.stop()
        RimeEngine.shared.shutdown()
    }
}
