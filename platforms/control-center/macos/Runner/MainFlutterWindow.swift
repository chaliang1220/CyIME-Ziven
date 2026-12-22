import Cocoa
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
