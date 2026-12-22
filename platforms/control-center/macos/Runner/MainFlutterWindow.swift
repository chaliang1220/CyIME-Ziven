import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.title = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "ZIME Hub"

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

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
