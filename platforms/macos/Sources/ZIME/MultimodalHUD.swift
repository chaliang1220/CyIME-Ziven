import Cocoa
import Combine
import SwiftUI
import ZIMECore

private final class VoiceAppearance: ObservableObject {
    private let cache = CandidateSkinCache()
    @Published private(set) var skin: CandidateSkin?

    func refresh() {
        skin = cache.current()?.forVoice
    }
}

private extension View {
    @ViewBuilder func voicePlate(_ m3: M3Palette, cut: CGFloat, accent: Color) -> some View {
        if let skin = m3.skin, let shell = skin.shell {
            SculptedShell(skin: skin, shell: shell, palette: m3) { self }
        } else if let skin = m3.skin {
            self.background {
                ZStack {
                    LinearGradient(colors: [m3.chassisTop, m3.chassisBottom],
                                   startPoint: .top, endPoint: .bottom)
                    if let image = skin.images["background"] {
                        Image(nsImage: image)
                            .resizable()
                            .interpolation(skin.pixel ? .none : .medium)
                    }
                }.opacity(Double(skin.options.opacity ?? 100) / 100)
            }
            .clipShape(ChamferShape(cut: skin.cut))
            .overlay(SkinFrame(skin: skin))
        } else {
            self.rheinmetallPlate(m3, cut: cut, accent: accent)
        }
    }
}

private struct VoiceMeterBar: View {
    let palette: M3Palette
    let color: Color
    let height: CGFloat
    let level: Double

    var body: some View {
        if palette.skin?.pixel == true {
            VStack(spacing: 1) {
                ForEach(0..<5, id: \.self) { row in
                    Rectangle()
                        .fill(CGFloat(4 - row) * 3.2 < height ? color : palette.slot.opacity(0.65))
                        .frame(width: 3, height: 2.4)
                }
            }
        } else {
            ZStack {
                Rectangle().fill(palette.slot.opacity(0.88)).frame(width: 3, height: 16)
                Rectangle().fill(color.opacity(0.38 + 0.62 * level))
                    .frame(width: 3, height: height)
            }
        }
    }
}

private struct VoiceHUDView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var appearance: VoiceAppearance
    private var pixel: Bool { appearance.skin?.pixel == true }
    @ObservedObject var voice = VoiceInputService.shared
    let onCommit: (String) -> Void
    let onClose: () -> Void
    let onInPlacePolish: (AIPolishStyle) -> Void

    @State private var appeared = false

    private var isCompactAudioDeck: Bool {
        voice.errorMessage == nil && (voice.isStarting || voice.isListening || voice.isProcessing || voice.committedFlash)
    }

    var body: some View {
        let m3 = appearance.skin.map { M3Palette(isDark: true, skin: $0) } ?? M3Palette.forScheme(colorScheme)
        VStack(spacing: 0) {
            if voice.polishPromptActive && !voice.isListening && voice.errorMessage == nil {
                inPlacePolishBar(m3: m3)
            } else if isCompactAudioDeck {
                slimAudioBar(m3: m3)
            } else {
                expandedReviewDeck(m3: m3)
            }
        }
        .environment(\.colorScheme, appearance.skin == nil ? colorScheme : .dark)
        .tint(m3.primary)
        .scaleEffect(appeared ? 1.0 : 0.94)
        .opacity(appeared ? 1.0 : 0.0)
        .animation(.spring(response: 0.22, dampingFraction: 0.84), value: appeared)
        .animation(.easeOut(duration: 0.16), value: isCompactAudioDeck)
        .onAppear { appeared = true }
    }

    private func slimAccent(m3: M3Palette) -> Color {
        if voice.committedFlash { return m3.success }
        if voice.isListening { return m3.amber }
        return m3.primary
    }

    private func iconButton(
        systemName: String,
        foreground: Color,
        fill: Color,
        border: Color,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        let shape = ChamferShape(cut: pixel ? 0 : 3)
        return Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 8.5, weight: .bold))
                .foregroundStyle(foreground)
                .frame(width: 20, height: 20)
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(border, lineWidth: 0.7))
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: - 1b. 方案 B：秒上屏后的轻量「原地润色」悬浮询问条

    @ViewBuilder
    private func inPlacePolishBar(m3: M3Palette) -> some View {
        let quickStyles: [AIPolishStyle] = [.smooth, .formal, .concise, .translate]
        HStack(spacing: 0) {
            Rectangle()
                .fill(voice.isProcessing ? m3.amber : m3.success)
                .frame(width: 3)

            HStack(spacing: 7) {
                if voice.isProcessing {
                    ProgressView()
                        .controlSize(.mini)
                        .scaleEffect(0.75)
                        .frame(width: 14, height: 14)
                    Text(voice.statusText)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(m3.amberInk)
                } else {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(m3.amber)
                    Text(voice.inPlacePolishApplied ? "已替换" : "润色?")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(m3.onSurface)

                    ForEach(quickStyles) { style in
                        let isPreferred = voice.activePolishStyle == style
                        Button {
                            onInPlacePolish(style)
                        } label: {
                            Text(style.title)
                                .font(.system(size: 10, weight: isPreferred ? .bold : .medium, design: .monospaced))
                                .lineLimit(1)
                                .fixedSize()
                                .foregroundStyle(isPreferred ? m3.amberInk : m3.onSurfaceVariant)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3.5)
                                .background(
                                    ChamferShape(cut: pixel ? 0 : 3).fill(
                                        isPreferred ? m3.amber.opacity(m3.isDark ? 0.22 : 0.16) : m3.surfaceContainerHigh
                                    )
                                )
                                .overlay(
                                    ChamferShape(cut: pixel ? 0 : 3).strokeBorder(
                                        isPreferred ? m3.amber.opacity(0.75) : m3.outlineVariant.opacity(0.65),
                                        lineWidth: 0.75
                                    )
                                )
                        }
                        .buttonStyle(.plain)
                    }

                    if voice.inPlacePolishApplied {
                        Button {
                            onInPlacePolish(.raw)
                        } label: {
                            Text("还原")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(m3.onSurfaceVariant)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 3.5)
                                .background(ChamferShape(cut: pixel ? 0 : 3).fill(m3.surfaceContainerHigh))
                                .overlay(ChamferShape(cut: pixel ? 0 : 3).strokeBorder(m3.outlineVariant.opacity(0.6), lineWidth: 0.7))
                        }
                        .buttonStyle(.plain)
                    }
                }

                iconButton(
                    systemName: "xmark",
                    foreground: m3.onSurfaceVariant,
                    fill: m3.surfaceContainerHigh,
                    border: m3.outlineVariant.opacity(0.7),
                    help: "关闭润色提示",
                    action: onClose
                )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
        }
        .fixedSize(horizontal: true, vertical: true)
        .voicePlate(m3, cut: 6, accent: voice.isProcessing ? m3.amber : m3.success)
        .shadow(color: Color.black.opacity(m3.isDark ? 0.45 : 0.16), radius: 10, x: 0, y: 4)
        .padding(10)
    }

    // MARK: - 1. 细长精密悬浮音频条（日夜双色适配）

    @ViewBuilder
    private func slimAudioBar(m3: M3Palette) -> some View {
        let railColor = slimAccent(m3: m3)

        HStack(spacing: 0) {
            // 左侧 3pt 战术状态灯带
            Rectangle()
                .fill(railColor)
                .frame(width: 3)

            VStack(alignment: .leading, spacing: 5) {
                // 单行细长主体：状态点 + 18 柱分段 LED 电平表 + 计时/风格 + 停止键
                HStack(spacing: 9) {
                    // 状态点
                    if voice.isListening {
                        TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { ctx in
                            let blink = 0.40 + 0.60 * sin(ctx.date.timeIntervalSinceReferenceDate * 6.0)
                            Rectangle()
                                .fill(m3.amber.opacity(blink))
                                .frame(width: 7, height: 7)
                                .shadow(color: m3.amber.opacity(0.6), radius: 3)
                        }
                    } else if voice.committedFlash {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .black))
                            .foregroundStyle(m3.success)
                    } else {
                        TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { ctx in
                            let blink = 0.35 + 0.65 * abs(sin(ctx.date.timeIntervalSinceReferenceDate * 4.5))
                            Rectangle()
                                .fill(m3.primary.opacity(blink))
                                .frame(width: 7, height: 7)
                                .shadow(color: m3.primary.opacity(0.5), radius: 2.5)
                        }
                    }

                    if voice.committedFlash {
                        Text(voice.transcript.isEmpty ? "已上屏" : voice.transcript)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(m3.onSurface)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        // 18 柱细长分段 LED 频谱
                        TimelineView(.animation(minimumInterval: 1.0 / 45.0)) { timeline in
                            let phase = timeline.date.timeIntervalSinceReferenceDate
                            HStack(alignment: .center, spacing: 2.5) {
                                ForEach(0..<18, id: \.self) { idx in
                                    let norm = Double(idx) / 17.0
                                    let envelope = 0.36 + 0.64 * sin(norm * .pi)
                                    let histIdx = min(voice.audioHistory.count - 1, Int(norm * Double(max(0, voice.audioHistory.count - 1))))
                                    let histVal = histIdx >= 0 ? Double(voice.audioHistory[histIdx]) : 0.0
                                    let factor: Double = {
                                        if voice.isProcessing {
                                            let sweep = fmod(phase * 1.45, 1.0)
                                            let dist = abs(norm - sweep)
                                            return 0.16 + 0.84 * max(0.0, 1.0 - dist * 4.8)
                                        } else {
                                            let idle = 0.14 + 0.12 * ((sin(phase * 4.0 + Double(idx) * 0.55) + 1.0) * 0.5)
                                            let live = (Double(voice.audioLevel) * 0.72 + histVal * 0.55) *
                                                (0.75 + 0.25 * ((sin(phase * 7.5 + Double(idx) * 0.9) + 1.0) * 0.5))
                                            return min(1.0, idle + live)
                                        }
                                    }()
                                    let barH = max(3.0, 16.0 * factor * envelope)
                                    let isPeak = voice.isListening && factor > 0.82
                                    let barColor = isPeak ? m3.amber : m3.primary

                                    VoiceMeterBar(palette: m3, color: barColor, height: barH, level: factor)
                                }
                            }
                            .frame(height: 18)
                        }

                        Spacer(minLength: 4)

                        // 紧凑遥测读数
                        Text(voice.isListening ? formatElapsed(voice.recordingSeconds) : (voice.statusText.contains("润色") ? "AI" : "ASR"))
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(voice.isListening ? m3.amber : m3.onSurfaceVariant)

                        if voice.aiPolishReady && voice.activePolishStyle != .raw {
                            Text(voice.activePolishStyle.title)
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(m3.amberInk)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(
                                    ChamferShape(cut: pixel ? 0 : 2)
                                        .fill(m3.amber.opacity(m3.isDark ? 0.18 : 0.15))
                                )
                                .overlay(
                                    ChamferShape(cut: pixel ? 0 : 2)
                                        .strokeBorder(m3.amber.opacity(0.55), lineWidth: 0.75)
                                )
                        }
                    }

                    // 右侧紧凑按键：录音中支持「取消中断(×)」和「完成识别(■)」；识别/润色中支持随时「中断(×)」
                    if voice.isListening {
                        iconButton(
                            systemName: "xmark",
                            foreground: m3.onSurfaceVariant,
                            fill: m3.surfaceContainerHigh,
                            border: m3.outlineVariant.opacity(0.7),
                            help: "取消录音（Esc）",
                            action: onClose
                        )

                        iconButton(
                            systemName: "stop.fill",
                            foreground: m3.onPrimary,
                            fill: m3.primary,
                            border: Color.white.opacity(0.22),
                            help: "结束录音并识别",
                            action: { voice.stopListening() }
                        )
                    } else if !voice.committedFlash {
                        iconButton(
                            systemName: "xmark",
                            foreground: m3.error,
                            fill: m3.error.opacity(0.14),
                            border: m3.error.opacity(0.35),
                            help: "中断识别（Esc）",
                            action: onClose
                        )
                    }
                }

                // 实时转写草稿（仅在有文字时显示单行紧凑 LCD 条）
                if !voice.committedFlash && !voice.transcript.isEmpty {
                    Text(voice.transcript)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(m3.onSurface)
                        .lineLimit(1)
                        .truncationMode(.head)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3.5)
                        .background(ChamferShape(cut: pixel ? 0 : 3).fill(m3.panelWell))
                        .overlay(
                            ChamferShape(cut: pixel ? 0 : 3)
                                .strokeBorder(m3.outlineVariant.opacity(0.7), lineWidth: 0.7)
                        )
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
        }
        .frame(width: 296)
        .fixedSize(horizontal: false, vertical: true)
        .voicePlate(m3, cut: 8, accent: railColor)
        .shadow(color: Color.black.opacity(m3.isDark ? 0.5 : 0.18), radius: 14, x: 0, y: 6)
        .padding(12)
    }

    // MARK: - 2. 展开态卡片（日夜双色适配，紧凑宽度 348pt）

    @ViewBuilder
    private func expandedReviewDeck(m3: M3Palette) -> some View {
        let accentColor = voice.errorMessage != nil ? m3.error : m3.primary

        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    RheinmetallTitleMarker(m3: m3, accent: accentColor)
                    Text(voice.isUsingOnlineASR ? "ZIME // ASR" : "ZIME // VOICE")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .tracking(0.5)
                        .foregroundStyle(m3.onSurface)
                    Spacer()
                    Text(voice.statusText)
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(m3.onSurfaceVariant)
                        .lineLimit(1)
                    iconButton(
                        systemName: "xmark",
                        foreground: m3.onSurfaceVariant,
                        fill: m3.surfaceContainerHigh,
                        border: m3.outlineVariant.opacity(0.7),
                        help: "关闭语音面板",
                        action: onClose
                    )
                }
                RheinmetallRule(m3: m3, accent: accentColor, accentWidth: 34)
            }

            if let err = voice.errorMessage {
                VStack(alignment: .leading, spacing: 8) {
                    Text(err)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(m3.error)
                        .fixedSize(horizontal: false, vertical: true)
                    if let action = voice.settingsAction {
                        Button(action.buttonTitle) {
                            if let url = action.systemSettingsURL {
                                NSWorkspace.shared.open(url)
                            }
                        }
                        .buttonStyle(M3OutlinedButtonStyle(palette: m3))
                    }
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(ChamferShape(cut: pixel ? 0 : 4).fill(m3.error.opacity(0.10)))
                .overlay(
                    ChamferShape(cut: pixel ? 0 : 4)
                        .strokeBorder(m3.error.opacity(0.45), lineWidth: 0.85)
                )
            } else {
                ScrollView {
                    Text(voice.transcript.isEmpty ? "等待语音输入..." : voice.transcript)
                        .font(.system(size: 13.5))
                        .foregroundStyle(voice.transcript.isEmpty ? m3.onSurfaceVariant.opacity(0.6) : m3.onSurface)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .padding(9)
                .frame(height: 68)
                .background(ChamferShape(cut: pixel ? 0 : 4).fill(m3.panelWell))
                .overlay(
                    ChamferShape(cut: pixel ? 0 : 4)
                        .strokeBorder(m3.outlineVariant.opacity(0.85), lineWidth: 0.85)
                )
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(AIPolishStyle.allCases) { style in
                        let selected = voice.activePolishStyle == style
                        Button {
                            voice.selectStyleAndRepolish(style)
                        } label: {
                            HStack(spacing: 3) {
                                if selected {
                                    Rectangle()
                                        .fill(m3.amber)
                                        .frame(width: 3, height: 3)
                                }
                                Text(style.title)
                                    .font(.system(size: 10, weight: selected ? .bold : .regular, design: .monospaced))
                                    .lineLimit(1)
                                    .fixedSize()
                            }
                            .foregroundStyle(selected ? m3.amberInk : m3.onSurfaceVariant)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 3.5)
                            .background(
                                ChamferShape(cut: pixel ? 0 : 3)
                                    .fill(
                                        selected
                                            ? m3.amber.opacity(m3.isDark ? 0.18 : 0.15)
                                            : m3.surfaceContainerHigh
                                    )
                            )
                            .overlay(
                                ChamferShape(cut: pixel ? 0 : 3)
                                    .strokeBorder(
                                        selected ? m3.amber.opacity(0.7) : m3.outlineVariant.opacity(0.6),
                                        lineWidth: 0.75
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 8) {
                Button("重说") {
                    voice.startListening()
                }
                .buttonStyle(M3TonalButtonStyle(palette: m3))
                Spacer()
                Button("复制") {
                    guard !voice.transcript.isEmpty else { return }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(voice.transcript, forType: .string)
                }
                .buttonStyle(M3OutlinedButtonStyle(palette: m3))
                .disabled(voice.transcript.isEmpty)

                Button("上屏") {
                    let text = voice.transcript
                    voice.cancelListening()
                    onCommit(text)
                }
                .keyboardShortcut(.return, modifiers: [])
                .buttonStyle(M3FilledButtonStyle(palette: m3))
                .disabled(voice.transcript.isEmpty)
            }
        }
        .padding(14)
        .frame(width: 404)
        .voicePlate(m3, cut: 8, accent: accentColor)
        .shadow(color: Color.black.opacity(m3.isDark ? 0.5 : 0.18), radius: 14, x: 0, y: 6)
        .padding(12)
    }

    private func formatElapsed(_ sec: Double) -> String {
        let total = max(0, Int(sec))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

public final class VoiceHUDController {
    public static let shared = VoiceHUDController()

    private let appearance = VoiceAppearance()
    private var panel: NSPanel?
    private var hostingView: NSView?
    private var autoHideWorkItem: DispatchWorkItem?
    private var stateCancellable: AnyCancellable?
    private var pendingAnchorFrame: NSRect?
    public var onCommitText: ((String) -> Void)?
    public var onReplaceCommittedText: ((String, String) -> Void)?

    private init() {
        stateCancellable = VoiceInputService.shared.objectWillChange.sink { [weak self] _ in
            guard let self else { return }
            if Thread.isMainThread {
                self.pendingAnchorFrame = self.panel?.frame
            }
            DispatchQueue.main.async {
                self.syncPanelToContent()
            }
        }
    }

    private func ensurePanel() {
        guard panel == nil else { return }
        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 96),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isMovableByWindowBackground = true
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false

        let view = VoiceHUDView(
            appearance: appearance,
            onCommit: { [weak self] text in
                self?.hide()
                guard !text.isEmpty else { return }
                self?.onCommitText?(text)
            },
            onClose: { [weak self] in
                self?.hide()
            },
            onInPlacePolish: { [weak self] style in
                guard let self else { return }
                self.autoHideWorkItem?.cancel()
                self.autoHideWorkItem = nil
                VoiceInputService.shared.polishCommittedInPlace(style)
                let work = DispatchWorkItem { [weak self] in
                    if !VoiceInputService.shared.isProcessing {
                        self?.hide()
                    }
                }
                self.autoHideWorkItem = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 5.0, execute: work)
            }
        )
        let hosting = NSHostingView(rootView: view)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        p.contentView = hosting
        panel = p
        hostingView = hosting
    }

    public func showAndStartListening(autoCommitOnFinish: Bool = false, waitForRelease: Bool = false) {
        autoHideWorkItem?.cancel()
        autoHideWorkItem = nil
        appearance.refresh()
        ensurePanel()
        if let panel {
            fitPanelToContent(keeping: panel.frame)
        }
        positionBottomCenter()
        VoiceInputService.shared.onReplaceCommittedText = { [weak self] oldText, newText in
            self?.onReplaceCommittedText?(oldText, newText)
        }
        VoiceInputService.shared.onAutoCommit = { [weak self] text in
            guard let self else { return }
            self.onCommitText?(text)
            let delay: TimeInterval = VoiceInputService.shared.polishPromptActive ? 4.5 : 0.65
            let work = DispatchWorkItem { [weak self] in
                if !VoiceInputService.shared.isProcessing {
                    self?.hide()
                }
            }
            self.autoHideWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }
        panel?.orderFrontRegardless()
        VoiceInputService.shared.startListening(autoCommitOnFinish: autoCommitOnFinish, waitForRelease: waitForRelease)
    }

    private func syncPanelToContent() {
        let anchor = pendingAnchorFrame
        pendingAnchorFrame = nil
        guard let panel, panel.isVisible else { return }
        fitPanelToContent(keeping: anchor ?? panel.frame)
    }

    private func fitPanelToContent(keeping anchorFrame: NSRect) {
        guard let panel, let hostingView else { return }
        hostingView.layoutSubtreeIfNeeded()
        let size = hostingView.fittingSize
        guard size.width > 1, size.height > 1 else { return }
        let target = NSRect(
            origin: NSPoint(x: anchorFrame.midX - size.width / 2.0, y: anchorFrame.minY),
            size: size
        )
        guard !panel.frame.equalTo(target) else { return }
        panel.setFrame(target, display: panel.isVisible)
        panel.invalidateShadow()
    }

    private func positionBottomCenter() {
        guard let panel else { return }
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        let w = panel.frame.width
        let x = visible.midX - w / 2.0
        let y = visible.minY + 22.0
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    public func dismissPolishPromptIfActive() {
        guard VoiceInputService.shared.polishPromptActive else { return }
        VoiceInputService.shared.dismissPolishPrompt()
        autoHideWorkItem?.cancel()
        autoHideWorkItem = nil
        panel?.orderOut(nil)
    }

    public func hide() {
        autoHideWorkItem?.cancel()
        autoHideWorkItem = nil
        VoiceInputService.shared.cancelListening()
        panel?.orderOut(nil)
    }
}
