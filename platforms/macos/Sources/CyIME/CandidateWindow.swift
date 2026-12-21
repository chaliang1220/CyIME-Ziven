import Cocoa
import SwiftUI
import CyIMECore

private struct VisualEffectBackground: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    init(material: NSVisualEffectView.Material = .popover, blendingMode: NSVisualEffectView.BlendingMode = .behindWindow) {
        self.material = material
        self.blendingMode = blendingMode
    }

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

private final class CandidateState: ObservableObject {
    @Published var context: RimeContextSnapshot?
    @Published var schemaName: String = ""
}

private struct CandidateBarView: View {
    @ObservedObject var state: CandidateState
    @ObservedObject var prefs: CyIMEPreferences
    let onSelect: (Int) -> Void
    let onPageChange: (Bool) -> Void

    private var colorSchemeOverride: ColorScheme? {
        switch prefs.theme {
        case .light: return .light
        case .dark: return .dark
        case .system, .glass: return nil
        }
    }

    var body: some View {
        Group {
            if let ctx = state.context, !ctx.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    if (prefs.showPreeditInCandidate || prefs.preeditPosition == .candidate) && !ctx.preedit.isEmpty {
                        HStack(spacing: 6) {
                            Text(ctx.preedit)
                                .font(.system(size: max(12, prefs.fontSize - 2), weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            if ctx.pageNo > 0 || !ctx.isLastPage {
                                HStack(spacing: 2) {
                                    Button(action: { onPageChange(true) }) {
                                        Image(systemName: "chevron.left")
                                            .font(.system(size: 10, weight: .semibold))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(ctx.pageNo == 0)
                                    .opacity(ctx.pageNo == 0 ? 0.3 : 0.8)

                                    Text("\(ctx.pageNo + 1)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(.secondary)

                                    Button(action: { onPageChange(false) }) {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 10, weight: .semibold))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(ctx.isLastPage)
                                    .opacity(ctx.isLastPage ? 0.3 : 0.8)
                                }
                            }
                        }
                        .padding(.horizontal, 4)

                        Divider().opacity(0.35)
                    }

                    if !ctx.candidates.isEmpty {
                        if prefs.orientation == .horizontal {
                            HStack(spacing: 4) {
                                ForEach(ctx.candidates) { item in
                                    candidateCell(item, highlighted: item.index == ctx.highlightedIndex)
                                }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 2) {
                                ForEach(ctx.candidates) { item in
                                    candidateCell(item, highlighted: item.index == ctx.highlightedIndex)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(backgroundView)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.8)
                )
                .fixedSize()
            }
        }
        .preferredColorScheme(colorSchemeOverride)
    }

    @ViewBuilder
    private var backgroundView: some View {
        switch prefs.theme {
        case .glass:
            VisualEffectBackground(material: .popover, blendingMode: .behindWindow)
        case .light:
            Color(nsColor: .windowBackgroundColor)
        case .dark:
            Color(nsColor: .windowBackgroundColor)
        case .system:
            Color(nsColor: .windowBackgroundColor)
        }
    }

    private func candidateCell(_ item: RimeCandidateItem, highlighted: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(item.label)
                .font(.system(size: max(11, prefs.fontSize - 3), weight: .medium, design: .monospaced))
                .foregroundStyle(highlighted ? Color.white.opacity(0.9) : Color.secondary)

            Text(item.text)
                .font(.system(size: prefs.fontSize, weight: highlighted ? .semibold : .regular))
                .foregroundStyle(highlighted ? Color.white : Color.primary)

            if prefs.candidateComments != .hide, let comment = item.comment, !comment.isEmpty {
                Text(comment)
                    .font(.system(size: max(10, prefs.fontSize - 4)))
                    .foregroundStyle(highlighted ? Color.white.opacity(0.78) : Color.secondary.opacity(0.8))
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(highlighted ? Color.accentColor : Color.clear)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect(item.index)
        }
    }
}

private final class NonActivatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

public final class CandidateWindowController {
    public static let shared = CandidateWindowController()

    private let panel: NonActivatingPanel
    private let state = CandidateState()
    private var hostingView: NSHostingView<CandidateBarView>!

    public var onSelectCandidate: ((Int) -> Void)?
    public var onChangePage: ((Bool) -> Void)?

    private init() {
        panel = NonActivatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 44),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.popUpMenuWindow)))
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = false
        panel.hidesOnDeactivate = false

        let rootView = CandidateBarView(
            state: state,
            prefs: CyIMEPreferences.shared,
            onSelect: { [weak self] idx in
                self?.onSelectCandidate?(idx)
            },
            onPageChange: { [weak self] backward in
                self?.onChangePage?(backward)
            }
        )
        hostingView = NSHostingView(rootView: rootView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView = hostingView
    }

    public func update(context: RimeContextSnapshot, caretRect: NSRect, schemaName: String) {
        if context.isEmpty {
            hide()
            return
        }
        state.context = context
        state.schemaName = schemaName

        hostingView.layoutSubtreeIfNeeded()
        let size = hostingView.fittingSize
        let width = max(size.width, 60)
        let height = max(size.height, 34)

        let origin = computeOrigin(caretRect: caretRect, panelSize: NSSize(width: width, height: height))
        panel.setFrame(NSRect(origin: origin, size: NSSize(width: width, height: height)), display: true)
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    public func hide() {
        state.context = nil
        if panel.isVisible {
            panel.orderOut(nil)
        }
    }

    private func computeOrigin(caretRect: NSRect, panelSize: NSSize) -> NSPoint {
        let screen = NSScreen.screens.first(where: { $0.frame.contains(caretRect.origin) }) ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let margin: CGFloat = 6
        var x = caretRect.minX
        var y = caretRect.minY - panelSize.height - margin

        // Flip above caret if overflowing bottom
        if y < visible.minY + margin {
            y = caretRect.maxY + margin
        }
        // Clamp vertically
        if y + panelSize.height > visible.maxY - margin {
            y = visible.maxY - panelSize.height - margin
        }
        // Clamp horizontally
        if x + panelSize.width > visible.maxX - margin {
            x = visible.maxX - panelSize.width - margin
        }
        if x < visible.minX + margin {
            x = visible.minX + margin
        }
        return NSPoint(x: x, y: y)
    }
}

public final class ModeToastController {
    public static let shared = ModeToastController()

    private let panel: NonActivatingPanel
    private let label: NSTextField
    private var hideWorkItem: DispatchWorkItem?

    private init() {
        panel = NonActivatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: 38, height: 32),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.popUpMenuWindow)))
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true

        let container = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 38, height: 32))
        container.material = .hudWindow
        container.blendingMode = .behindWindow
        container.state = .active
        container.wantsLayer = true
        container.layer?.cornerRadius = 8
        container.layer?.masksToBounds = true

        label = NSTextField(labelWithString: "中")
        label.font = NSFont.systemFont(ofSize: 15, weight: .semibold)
        label.alignment = .center
        label.frame = NSRect(x: 0, y: 6, width: 38, height: 20)
        container.addSubview(label)
        panel.contentView = container
    }

    public func show(text: String, near caretRect: NSRect) {
        hideWorkItem?.cancel()
        label.stringValue = text
        let x = caretRect.minX
        let y = max(20, caretRect.minY - 38)
        panel.setFrameOrigin(NSPoint(x: x, y: y))
        panel.alphaValue = 1.0
        panel.orderFrontRegardless()

        let work = DispatchWorkItem { [weak self] in
            self?.panel.orderOut(nil)
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75, execute: work)
    }
}
