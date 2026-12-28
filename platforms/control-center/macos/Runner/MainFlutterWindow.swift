import Speech
import Cocoa
import Carbon
import FlutterMacOS

private final class WindowDragAreaView: NSView {
  override var mouseDownCanMoveWindow: Bool { true }

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func mouseDown(with event: NSEvent) {
    if event.clickCount == 2 {
      window?.performZoom(nil)
    } else {
      window?.performDrag(with: event)
    }
  }
}

class MainFlutterWindow: NSWindow {
  private let titlebarHeight: CGFloat = 36
  private var dragAreaView: NSView?
  private var statusItem: NSStatusItem?
  private var hotKeyRef: EventHotKeyRef?
  private var hotKeyHandlerRef: EventHandlerRef?
  private var hideOnClose = true
  private static let menuBarOnlyKey = "HubMenuBarOnly"
  private var menuBarOnly = true

  override func awakeFromNib() {
    self.styleMask.insert(.fullSizeContentView)
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    if #available(macOS 11.0, *) {
      self.titlebarSeparatorStyle = .none
    }
    self.backgroundColor = NSColor(
      srgbRed: 0.039,
      green: 0.051,
      blue: 0.067,
      alpha: 1.0
    )

    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    self.minSize = NSSize(width: 920, height: 620)
    let preferred = NSSize(width: 1220, height: 800)
    if let visible = (self.screen ?? NSScreen.main)?.visibleFrame {
      let width = min(preferred.width, max(self.minSize.width, visible.width - 80))
      let height = min(preferred.height, max(self.minSize.height, visible.height - 80))
      self.setContentSize(NSSize(width: width, height: height))
      self.center()
    } else {
      self.setContentSize(preferred)
    }

    installDragArea()
    RegisterGeneratedPlugins(registry: flutterViewController)
    super.awakeFromNib()
    self.title = "ZIME Hub"
    setupDesktopShell(binaryMessenger: flutterViewController.engine.binaryMessenger)
  }

  deinit {
    if let hotKeyRef {
      UnregisterEventHotKey(hotKeyRef)
    }
    if let hotKeyHandlerRef {
      RemoveEventHandler(hotKeyHandlerRef)
    }
  }

  override func close() {
    if hideOnClose {
      orderOut(nil)
      return
    }
    super.close()
  }

  func showHub() {
    if isMiniaturized {
      deminiaturize(nil)
    }
    makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  private func setupDesktopShell(binaryMessenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.ziven.zime/desktop_shell",
      binaryMessenger: binaryMessenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterError(code: "disposed", message: "Window closed", details: nil))
        return
      }
      switch call.method {
      case "modelInventory":
        let prefs = UserDefaults.standard.persistentDomain(forName: "com.ziven.inputmethod.ZIME") ?? [:]
        func text(_ key: String) -> String {
          (prefs[key] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let language = text("zime.multimodal.voiceLocale")
        let locale = language.isEmpty ? "zh-CN" : language
        let recognizer = SFSpeechRecognizer(locale: Locale(identifier: locale))
        let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/ZIME/build")
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder,
          includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey])) ?? []
        let tables = urls.sorted { $0.lastPathComponent < $1.lastPathComponent }.compactMap { url -> [String: Any]? in
          guard url.lastPathComponent.hasSuffix(".table.bin"),
                let info = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                info.isRegularFile == true, let bytes = info.fileSize, bytes > 0 else { return nil }
          return ["id": String(url.lastPathComponent.dropLast(10)), "bytes": bytes]
        }
        var report: [String: Any] = [
          "locale": locale, "tables": tables,
          "supported": recognizer?.supportsOnDeviceRecognition == true,
          "preferLocal": prefs["zime.multimodal.voiceOnDeviceOnly"] as? Bool ?? true,
          "online": prefs["zime.ai.onlineAsrEnabled"] as? Bool == true && !text("zime.ai.onlineAsrApiKey").isEmpty,
          "polish": prefs["zime.ai.polishEnabled"] as? Bool == true && !text("zime.ai.apiKey").isEmpty,
          "asr": text("zime.ai.onlineAsrModel"), "ai": text("zime.ai.model")
        ]
        for id in ["speech", "system", "rime"] {
          if let stamp = prefs["zime.usage." + id] as? NSNumber { report[id] = stamp }
        }
        result(report)
      case "showWindow":
        self.showHub()
        result(nil)
      case "hideWindow":
        self.orderOut(nil)
        result(nil)
      case "quit":
        self.hideOnClose = false
        NSApp.terminate(nil)
        result(nil)
      case "getCapabilities":
        result([
          "tray": true,
          "shortcut": "⌥⇧⌘Z"
        ])
      case "getMenuBarOnly":
        result(self.menuBarOnly)
      case "setMenuBarOnly":
        guard let enabled = call.arguments as? Bool else {
          result(FlutterError(code: "invalidArgument", message: "Expected a Boolean", details: nil))
          return
        }
        guard self.applyMenuBarOnly(enabled) else {
          result(FlutterError(code: "activationPolicy", message: "Could not change the Hub display mode", details: nil))
          return
        }
        UserDefaults.standard.set(enabled, forKey: Self.menuBarOnlyKey)
        if self.isVisible { self.showHub() }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    UserDefaults.standard.register(defaults: [Self.menuBarOnlyKey: true])
    if !applyMenuBarOnly(UserDefaults.standard.bool(forKey: Self.menuBarOnlyKey)) {
      setupStatusItem()
    }
    setupGlobalHotKey()
  }

  private func applyMenuBarOnly(_ enabled: Bool) -> Bool {
    let policy: NSApplication.ActivationPolicy = enabled ? .accessory : .regular
    guard NSApp.activationPolicy() == policy || NSApp.setActivationPolicy(policy) else { return false }
    menuBarOnly = enabled
    if enabled {
      if statusItem == nil { setupStatusItem() }
    } else if let statusItem {
      NSStatusBar.system.removeStatusItem(statusItem)
      self.statusItem = nil
    }
    return true
  }

  private func setupStatusItem() {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    if let button = item.button {
      button.title = "Z"
      button.toolTip = "ZIME Hub（⌥⇧⌘Z）"
    }
    let menu = NSMenu()
    let openItem = NSMenuItem(title: "打开 ZIME Hub", action: #selector(onOpenFromMenu), keyEquivalent: "")
    openItem.target = self
    menu.addItem(openItem)
    let hideItem = NSMenuItem(title: "隐藏窗口", action: #selector(onHideFromMenu), keyEquivalent: "")
    hideItem.target = self
    menu.addItem(hideItem)
    menu.addItem(NSMenuItem.separator())
    let quitItem = NSMenuItem(title: "退出 ZIME Hub", action: #selector(onQuitFromMenu), keyEquivalent: "q")
    quitItem.target = self
    menu.addItem(quitItem)
    item.menu = menu
    statusItem = item
  }

  private func setupGlobalHotKey() {
    var eventType = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard),
      eventKind: UInt32(kEventHotKeyPressed)
    )
    let userData = Unmanaged.passUnretained(self).toOpaque()
    let callback: EventHandlerUPP = { _, _, userData in
      guard let userData else { return noErr }
      let window = Unmanaged<MainFlutterWindow>.fromOpaque(userData).takeUnretainedValue()
      DispatchQueue.main.async {
        window.showHub()
      }
      return noErr
    }
    InstallEventHandler(
      GetApplicationEventTarget(),
      callback,
      1,
      &eventType,
      userData,
      &hotKeyHandlerRef
    )
    let hotKeyID = EventHotKeyID(signature: OSType(0x5A494D45), id: 1)
    let modifiers = UInt32(cmdKey | optionKey | shiftKey)
    RegisterEventHotKey(
      UInt32(kVK_ANSI_Z),
      modifiers,
      hotKeyID,
      GetApplicationEventTarget(),
      0,
      &hotKeyRef
    )
  }

  @objc private func onOpenFromMenu() {
    showHub()
  }

  @objc private func onHideFromMenu() {
    orderOut(nil)
  }

  @objc private func onQuitFromMenu() {
    hideOnClose = false
    NSApp.terminate(nil)
  }

  private func installDragArea() {
    guard let contentView = self.contentView else { return }
    let dragView = WindowDragAreaView()
    dragView.translatesAutoresizingMaskIntoConstraints = false
    contentView.addSubview(dragView, positioned: .above, relativeTo: nil)
    NSLayoutConstraint.activate([
      dragView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 80),
      dragView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
      dragView.topAnchor.constraint(equalTo: contentView.topAnchor),
      dragView.heightAnchor.constraint(equalToConstant: titlebarHeight),
    ])
    self.dragAreaView = dragView
  }
}
