import Cocoa
import SwiftUI
import ZIMECore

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
    var skin: CandidateSkin?
    @Published var context: RimeContextSnapshot?
    @Published var schemaName: String = ""
}

private struct CandidateBarView: View {
    @Environment(\.colorScheme) private var envColorScheme
    @ObservedObject var state: CandidateState
    @ObservedObject var prefs: ZIMEPreferences
    let onSelect: (Int) -> Void
    let onPageChange: (Bool) -> Void

    private var colorSchemeOverride: ColorScheme? {
        if state.skin != nil { return .dark }
        switch prefs.theme {
        case .light: return .light
        case .dark: return .dark
        case .system, .glass: return nil
        }
    }

    private var effectivePalette: M3Palette {
        if let skin = state.skin { return M3Palette(isDark: true, skin: skin) }
        let isDark: Bool
        switch prefs.theme {
        case .light: isDark = false
        case .dark: isDark = true
        case .system, .glass: isDark = (envColorScheme == .dark)
        }
        return M3Palette(isDark: isDark)
    }

    var body: some View {
        let m3 = effectivePalette
        let cut = state.skin?.cut ?? 7
        let horizontal = state.skin?.options.orientation == "horizontal" ||
            (state.skin?.options.orientation != "vertical" && prefs.orientation == .horizontal)
        let showHeader = (state.skin?.options.floating == true || prefs.preeditPosition == .candidate) && !ctxPreeditIsEmpty
        Group {
            if let ctx = state.context, !ctx.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    if showHeader {
                        HStack(spacing: 7) {
                            Rectangle()
                                .fill(m3.amber)
                                .frame(width: 3, height: max(11, prefs.fontSize - 3))

                            preedit(ctx, palette: m3)

                            Spacer(minLength: 12)

                            if ctx.pageNo > 0 || !ctx.isLastPage {
                                pagerControl(ctx: ctx, m3: m3)
                            }
                        }
                        .padding(.horizontal, 6)

                        RheinmetallRule(m3: m3, accent: m3.amber, accentWidth: 26)
                            .padding(.horizontal, 2)
                    }

                    if !ctx.candidates.isEmpty {
                        if horizontal {
                            HStack(spacing: CGFloat(state.skin?.options.spacing ?? 4)) {
                                ForEach(ctx.candidates) { item in
                                    candidateCell(item, highlighted: item.index == ctx.highlightedIndex, m3: m3)
                                }
                                if !showHeader && (ctx.pageNo > 0 || !ctx.isLastPage) {
                                    Rectangle()
                                        .fill(m3.outlineVariant.opacity(0.45))
                                        .frame(width: 0.75, height: 16)
                                        .padding(.horizontal, 3)
                                    pagerControl(ctx: ctx, m3: m3)
                                }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: CGFloat(state.skin?.options.spacing ?? 3)) {
                                ForEach(ctx.candidates) { item in
                                    candidateCell(item, highlighted: item.index == ctx.highlightedIndex, m3: m3)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                if !showHeader && (ctx.pageNo > 0 || !ctx.isLastPage) {
                                    HStack {
                                        Spacer()
                                        pagerControl(ctx: ctx, m3: m3)
                                    }
                                    .padding(.top, 2)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .modifier(CandidateShell(skin: state.skin, palette: m3, cut: cut,
                    legacyBackground: backgroundView(m3: m3, cut: cut)))
                .fixedSize()
            }
        }
        .preferredColorScheme(colorSchemeOverride)
    }

    private struct CandidateShell<Background: View>: ViewModifier {
        let skin: CandidateSkin?
        let palette: M3Palette
        let cut: CGFloat
        let legacyBackground: Background

        func body(content: Content) -> some View {
            if let skin, let shell = skin.shell {
                SculptedShell(skin: skin, shell: shell, palette: palette) {
                    content.padding(.vertical, 7)
                }
            } else {
                content
                    .padding(.vertical, 6)
                    .background {
                        ZStack {
                            legacyBackground
                            if let image = skin?.images["background"] {
                                Image(nsImage: image)
                                    .resizable()
                                    .interpolation(skin?.pixel == true ? .none : .medium)
                            }
                        }.opacity(Double(skin?.options.opacity ?? 100) / 100)
                    }
                    .clipShape(ChamferShape(cut: cut))
                    .overlay {
                        if let skin = skin {
                            SkinFrame(skin: skin)
                        } else {
                            RheinmetallPlateBorder(m3: palette, cut: cut, accent: palette.primary)
                        }
                    }
            }
        }
    }

    private func preedit(_ ctx: RimeContextSnapshot, palette: M3Palette) -> some View {
        let text = ctx.preedit
        let bytes = text.utf8
        let index = bytes.index(bytes.startIndex, offsetBy: min(bytes.count, max(0, ctx.cursorPos)))
        let cursor = index.samePosition(in: text) ?? text.endIndex
        let size = max(12.5, prefs.fontSize - 1.5)
        let config = state.skin?.options
        return HStack(spacing: 0) {
            Text(String(text[..<cursor]))
            if config?.floating == true {
                Capsule().fill(palette.amber).frame(width: 1.5, height: size)
                    .padding(.horizontal, 1)
            }
            Text(String(text[cursor...]))
        }
        .font(config?.preeditFont.map { Font.custom($0, fixedSize: size) } ?? .system(size: size, weight: .medium))
        .foregroundStyle(palette.primary)
        .underline(config?.underline == true)
        .lineLimit(1)
        .fixedSize()
    }

    private var ctxPreeditIsEmpty: Bool {
        state.context?.preedit.isEmpty ?? true
    }

    @ViewBuilder
    private func pagerControl(ctx: RimeContextSnapshot, m3: M3Palette) -> some View {
        HStack(spacing: 3) {
            pagerButton(systemName: "chevron.left", disabled: ctx.pageNo == 0, m3: m3) {
                onPageChange(true)
            }
            Text("\(ctx.pageNo + 1)")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(m3.onSurfaceVariant)
                .frame(minWidth: 14)
            pagerButton(systemName: "chevron.right", disabled: ctx.isLastPage, m3: m3) {
                onPageChange(false)
            }
        }
    }

    @ViewBuilder
    private func backgroundView(m3: M3Palette, cut: CGFloat) -> some View {
        switch state.skin == nil ? prefs.theme : .dark {
        case .glass:
            ZStack {
                VisualEffectBackground(material: .underWindowBackground, blendingMode: .behindWindow)
                m3.chassisBottom.opacity(0.72)
            }
            .clipShape(ChamferShape(cut: cut))
        case .light, .dark, .system:
            LinearGradient(
                colors: [m3.chassisTop, m3.chassisBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .clipShape(ChamferShape(cut: cut))
        }
    }

    private func pagerButton(systemName: String, disabled: Bool, m3: M3Palette, action: @escaping () -> Void) -> some View {
        let shape = ChamferShape(cut: 3)
        return Button(action: action) {
            Group {
                if let image = state.skin?.images[systemName == "chevron.left" ? "previous" : "next"] {
                    Image(nsImage: image).resizable().interpolation(state.skin?.pixel == true ? .none : .medium).scaledToFit().padding(2).opacity(disabled ? 0.3 : 1)
                } else {
                    Image(systemName: systemName)
                }
            }
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(disabled ? m3.onSurfaceVariant.opacity(0.3) : m3.onSurfaceVariant)
                .frame(width: 20, height: 20)
                .background(
                    shape.fill(disabled ? Color.clear : m3.surfaceContainerHigh)
                )
                .overlay(
                    shape.strokeBorder(disabled ? Color.clear : m3.outlineVariant.opacity(0.8), lineWidth: 0.7)
                )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    private func candidateCell(_ item: RimeCandidateItem, highlighted: Bool, m3: M3Palette) -> some View {
        let plate = ChamferShape(cut: state.skin.map { min(6, $0.cut) } ?? 4)
        return HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(item.label)
                .font(.system(size: max(11, prefs.fontSize - 3), weight: .semibold, design: .monospaced))
                .foregroundStyle(highlighted ? m3.candidateHighlightFg.opacity(0.72) : m3.onSurfaceVariant.opacity(0.78))
                .lineLimit(1)
                .fixedSize()

            Text(item.text)
                .font(state.skin?.options.font.map { Font.custom($0, fixedSize: prefs.fontSize) } ?? .system(size: prefs.fontSize, weight: highlighted ? .medium : .regular, design: state.skin?.gothic == true ? .serif : .default))
                .foregroundStyle(highlighted ? m3.candidateHighlightFg : m3.onSurface)
                .lineLimit(1)
                .fixedSize()
                .overlay(alignment: .topTrailing) {
                    if item.isLearned {
                        Circle()
                            .fill(m3.amber)
                            .frame(width: 3.5, height: 3.5)
                            .offset(x: 4.5, y: 1)
                    }
                }
                .padding(.trailing, item.isLearned ? 4 : 0)

            if prefs.candidateComments != .hide, let comment = item.comment, !comment.isEmpty {
                Text(comment)
                    .font(.system(size: max(10.5, prefs.fontSize - 3.5), design: .monospaced))
                    .foregroundStyle(highlighted ? m3.candidateHighlightFg.opacity(0.68) : m3.onSurfaceVariant.opacity(0.75))
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .fixedSize()
        .padding(.horizontal, CGFloat(state.skin?.options.padding ?? 10))
        .padding(.vertical, 5)
        .background(
            Group {
                if highlighted {
                    plate.fill(
                        LinearGradient(
                            colors: [
                                m3.candidateHighlightBg,
                                state.skin?.colors["selectionEnd"] ?? m3.candidateHighlightBg.opacity(0.90)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay {
                        if let image = state.skin?.images["selection"] {
                            Image(nsImage: image).resizable().interpolation(state.skin?.pixel == true ? .none : .medium).clipShape(plate)
                        }
                    }
                    .overlay {
                        if state.skin?.options.glow == true {
                            EmberGlow(accent: m3.amber, cut: plate.cut)
                        }
                    }
                } else {
                    Color.clear
                }
            }
        )
        .overlay(
            Group {
                if highlighted {
                    plate.strokeBorder(m3.candidateHighlightBorder, lineWidth: 1)
                }
            }
        )
        .overlay(alignment: .leading) {
            if highlighted {
                Rectangle()
                    .fill(m3.amber)
                    .frame(width: 2)
                    .padding(.vertical, 4)
            }
        }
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
    private let skins = CandidateSkinCache()
    private let state = CandidateState()
    private var hostingView: NSHostingView<CandidateBarView>!

    public var onSelectCandidate: ((Int) -> Void)?
    public var onChangePage: ((Bool) -> Void)?

    private init() {
        panel = NonActivatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: 220, height: 48),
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
            prefs: ZIMEPreferences.shared,
            onSelect: { [weak self] idx in
                self?.onSelectCandidate?(idx)
            },
            onPageChange: { [weak self] backward in
                self?.onChangePage?(backward)
            }
        )
        hostingView = NSHostingView(rootView: rootView)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView = hostingView
    }

    func prepareComposition() -> Bool {
        if state.context == nil { state.skin = skins.current() }
        return state.skin?.options.floating == true || ZIMEPreferences.shared.preeditPosition == .candidate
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
        let width = max(size.width, 64)
        let height = max(size.height, 36)

        let origin = computeOrigin(caretRect: caretRect, panelSize: NSSize(width: width, height: height))
        panel.setFrame(NSRect(origin: origin, size: NSSize(width: width, height: height)), display: true)
        panel.invalidateShadow()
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

        let margin: CGFloat = 8
        var x = caretRect.minX
        var y = caretRect.minY - panelSize.height - margin

        if y < visible.minY + margin {
            y = caretRect.maxY + margin
        }
        if y + panelSize.height > visible.maxY - margin {
            y = visible.maxY - panelSize.height - margin
        }
        if x + panelSize.width > visible.maxX - margin {
            x = visible.maxX - panelSize.width - margin
        }
        if x < visible.minX + margin {
            x = visible.minX + margin
        }
        return NSPoint(x: x, y: y)
    }
}

private final class ToastState: ObservableObject {
    @Published var text: String = "中"
}

private struct M3ModeToastView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var state: ToastState

    var body: some View {
        let m3 = M3Palette.forScheme(colorScheme)
        HStack(spacing: 8) {
            Rectangle()
                .fill(m3.amber)
                .frame(width: 3, height: 14)
            Text(state.text)
                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                .tracking(0.4)
                .foregroundStyle(m3.onSurface)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .rheinmetallPlate(m3, cut: 6, accent: m3.amber)
        .fixedSize()
    }
}

public final class ModeToastController {
    public static let shared = ModeToastController()

    private let panel: NonActivatingPanel
    private let state = ToastState()
    private let hostingView: NSHostingView<M3ModeToastView>
    private var hideWorkItem: DispatchWorkItem?

    private init() {
        panel = NonActivatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: 48, height: 32),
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

        hostingView = NSHostingView(rootView: M3ModeToastView(state: state))
        panel.contentView = hostingView
    }

    public func show(text: String, near caretRect: NSRect) {
        hideWorkItem?.cancel()
        state.text = text
        hostingView.layoutSubtreeIfNeeded()
        let size = hostingView.fittingSize
        let x = caretRect.minX
        let y = max(20, caretRect.minY - size.height - 8)
        panel.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: size), display: true)
        panel.alphaValue = 1.0
        panel.orderFrontRegardless()

        let work = DispatchWorkItem { [weak self] in
            self?.panel.orderOut(nil)
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75, execute: work)
    }
}
