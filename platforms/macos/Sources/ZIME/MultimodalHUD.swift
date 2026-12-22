import Cocoa
import SwiftUI
import ZIMECore

/// Rheinmetall (莱茵金属) 细长精密悬浮语音遥测条：
/// 自动适配系统日间（拉丝钛银）与夜间（阳极氧化枪灰）双色主题。
private struct VoiceHUDView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var voice = VoiceInputService.shared
    let onCommit: (String) -> Void
    let onClose: () -> Void

    @State private var appeared = false

    private var isCompactAudioDeck: Bool {
        voice.errorMessage == nil && (voice.isListening || voice.isProcessing || voice.committedFlash)
    }

    var body: some View {
        let m3 = M3Palette.forScheme(colorScheme)
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            if isCompactAudioDeck {
                slimAudioBar(m3: m3)
            } else {
                expandedReviewDeck(m3: m3)
            }
        }
        .scaleEffect(appeared ? 1.0 : 0.94)
        .opacity(appeared ? 1.0 : 0.0)
        .animation(.spring(response: 0.22, dampingFraction: 0.84), value: appeared)
        .animation(.easeOut(duration: 0.16), value: isCompactAudioDeck)
        .onAppear { appeared = true }
    }

    // MARK: - 1. 细长精密悬浮音频条（日夜双色适配）

    @ViewBuilder
    private func slimAudioBar(m3: M3Palette) -> some View {
        let isDark = colorScheme == .dark
        let railColor: Color = {
            if voice.committedFlash { return m3.success }
            if voice.isListening { return m3.error }
            return m3.primary
        }()
        let chassisTop = isDark ? Color(hex: 0x1A1F25) : Color(hex: 0xF8FAFC)
        let chassisBottom = isDark ? Color(hex: 0x121519) : Color(hex: 0xE6EBF1)
        let lcdBg = isDark ? Color(hex: 0x0B0D10) : Color(hex: 0xDCE2EA)
        let slotBg = isDark ? Color(hex: 0x242B33) : Color(hex: 0xCBD3DD)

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
                            RoundedRectangle(cornerRadius: 1.5)
                                .fill(m3.error.opacity(blink))
                                .frame(width: 7, height: 7)
                                .shadow(color: m3.error.opacity(0.6), radius: 3)
                        }
                    } else if voice.committedFlash {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .black))
                            .foregroundStyle(m3.success)
                    } else {
                        TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { ctx in
                            let blink = 0.35 + 0.65 * abs(sin(ctx.date.timeIntervalSinceReferenceDate * 4.5))
                            RoundedRectangle(cornerRadius: 1.5)
                                .fill(m3.primary.opacity(blink))
                                .frame(width: 7, height: 7)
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
                                    let barColor = (factor > 0.78 && voice.isListening)
                                        ? (isDark ? Color(hex: 0x93C5FD) : Color(hex: 0x1D4ED8))
                                        : m3.primary

                                    ZStack {
                                        RoundedRectangle(cornerRadius: 1)
                                            .fill(slotBg)
                                            .frame(width: 3, height: 16)
                                        RoundedRectangle(cornerRadius: 1)
                                            .fill(barColor.opacity(0.38 + 0.62 * factor))
                                            .frame(width: 3, height: CGFloat(barH))
                                    }
                                }
                            }
                            .frame(height: 18)
                        }

                        Spacer(minLength: 4)

                        // 紧凑遥测读数
                        Text(voice.isListening ? formatElapsed(voice.recordingSeconds) : (voice.statusText.contains("润色") ? "AI" : "ASR"))
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(voice.isListening ? m3.primary : m3.onSurfaceVariant)

                        if voice.aiPolishReady && voice.activePolishStyle != .raw {
                            Text(voice.activePolishStyle.title)
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(m3.onPrimaryContainer)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(RoundedRectangle(cornerRadius: 3).fill(m3.primaryContainer))
                        }
                    }

                    // 右侧紧凑按键：录音中支持「取消中断(×)」和「完成识别(■)」；识别/润色中支持随时「中断(×)」
                    if voice.isListening {
                        Button(action: onClose) {
                            Image(systemName: "xmark")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(m3.onSurfaceVariant)
                                .frame(width: 20, height: 20)
                                .background(RoundedRectangle(cornerRadius: 4).fill(m3.surfaceContainerHigh))
                        }
                        .buttonStyle(.plain)
                        .help("取消录音（Esc）")

                        Button {
                            voice.stopListening()
                        } label: {
                            Image(systemName: "stop.fill")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(m3.onPrimary)
                                .frame(width: 20, height: 20)
                                .background(RoundedRectangle(cornerRadius: 4).fill(m3.primary))
                        }
                        .buttonStyle(.plain)
                        .help("结束录音并识别")
                    } else if !voice.committedFlash {
                        Button(action: onClose) {
                            Image(systemName: "xmark")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(m3.error)
                                .frame(width: 20, height: 20)
                                .background(RoundedRectangle(cornerRadius: 4).fill(m3.error.opacity(0.14)))
                        }
                        .buttonStyle(.plain)
                        .help("中断识别（Esc）")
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
                        .background(RoundedRectangle(cornerRadius: 4).fill(lcdBg))
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
        }
        .frame(width: 296)
        .fixedSize(horizontal: false, vertical: true)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(LinearGradient(colors: [chassisTop, chassisBottom], startPoint: .top, endPoint: .bottom))
        )
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [m3.steelHighlight, m3.outlineVariant], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(isDark ? 0.5 : 0.18), radius: 14, x: 0, y: 6)
        .padding(12)
    }

    // MARK: - 2. 展开态卡片（日夜双色适配，紧凑宽度 348pt）

    @ViewBuilder
    private func expandedReviewDeck(m3: M3Palette) -> some View {
        let isDark = colorScheme == .dark
        let chassisTop = isDark ? Color(hex: 0x1A1F25) : Color(hex: 0xF8FAFC)
        let chassisBottom = isDark ? Color(hex: 0x121519) : Color(hex: 0xE6EBF1)
        let lcdBg = isDark ? Color(hex: 0x0B0D10) : Color(hex: 0xFFFFFF)

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Rectangle()
                    .fill(voice.errorMessage != nil ? m3.error : m3.primary)
                    .frame(width: 3, height: 13)
                Text(voice.isUsingOnlineASR ? "ZIME // ASR" : "ZIME // VOICE")
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(m3.onSurface)
                Spacer()
                Text(voice.statusText)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(m3.onSurfaceVariant)
                    .lineLimit(1)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(m3.onSurfaceVariant)
                        .frame(width: 20, height: 20)
                        .background(RoundedRectangle(cornerRadius: 4).fill(m3.surfaceContainerHigh))
                }
                .buttonStyle(.plain)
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
                        .buttonStyle(M3OutlinedButtonStyle())
                    }
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 5).fill(m3.error.opacity(0.10)))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(m3.error.opacity(0.45), lineWidth: 0.85))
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
                .background(RoundedRectangle(cornerRadius: 5).fill(lcdBg))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(m3.outlineVariant, lineWidth: 0.85))
            }

            HStack(spacing: 5) {
                ForEach(AIPolishStyle.allCases) { style in
                    let selected = voice.activePolishStyle == style
                    Button {
                        voice.selectStyleAndRepolish(style)
                    } label: {
                        Text(style.title)
                            .font(.system(size: 10.5, weight: selected ? .bold : .regular, design: .monospaced))
                            .foregroundStyle(selected ? m3.onPrimaryContainer : m3.onSurfaceVariant)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background(RoundedRectangle(cornerRadius: 4).fill(selected ? m3.primaryContainer : m3.surfaceContainerHigh))
                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(selected ? m3.primary.opacity(0.7) : m3.outlineVariant.opacity(0.6), lineWidth: 0.75))
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                Button("重说") {
                    voice.startListening()
                }
                .buttonStyle(M3TonalButtonStyle())
                Spacer()
                Button("复制") {
                    guard !voice.transcript.isEmpty else { return }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(voice.transcript, forType: .string)
                }
                .buttonStyle(M3OutlinedButtonStyle())
                .disabled(voice.transcript.isEmpty)

                Button("上屏") {
                    let text = voice.transcript
                    voice.cancelListening()
                    onCommit(text)
                }
                .keyboardShortcut(.return, modifiers: [])
                .buttonStyle(M3FilledButtonStyle())
                .disabled(voice.transcript.isEmpty)
            }
        }
        .padding(14)
        .frame(width: 348)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(LinearGradient(colors: [chassisTop, chassisBottom], startPoint: .top, endPoint: .bottom))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [m3.steelHighlight, m3.outlineVariant], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(isDark ? 0.5 : 0.18), radius: 14, x: 0, y: 6)
        .padding(12)
    }

    private func formatElapsed(_ sec: Double) -> String {
        let total = max(0, Int(sec))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

public final class VoiceHUDController {
    public static let shared = VoiceHUDController()

    private var panel: NSPanel?
    private var autoHideWorkItem: DispatchWorkItem?
    public var onCommitText: ((String) -> Void)?

    private init() {}

    public func showAndStartListening(autoCommitOnFinish: Bool = false) {
        autoHideWorkItem?.cancel()
        autoHideWorkItem = nil

        if panel == nil {
            let p = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 372, height: 220),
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
                onCommit: { [weak self] text in
                    self?.hide()
                    guard !text.isEmpty else { return }
                    self?.onCommitText?(text)
                },
                onClose: { [weak self] in
                    self?.hide()
                }
            )
            let hosting = NSHostingView(rootView: view)
            hosting.wantsLayer = true
            hosting.layer?.backgroundColor = NSColor.clear.cgColor
            p.contentView = hosting
            panel = p
        }

        positionBottomCenter()
        VoiceInputService.shared.autoCommitOnFinish = autoCommitOnFinish
        VoiceInputService.shared.onAutoCommit = { [weak self] text in
            guard let self else { return }
            self.onCommitText?(text)
            let work = DispatchWorkItem { [weak self] in
                self?.hide()
            }
            self.autoHideWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65, execute: work)
        }
        panel?.orderFrontRegardless()
        VoiceInputService.shared.startListening()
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

    public func hide() {
        autoHideWorkItem?.cancel()
        autoHideWorkItem = nil
        VoiceInputService.shared.cancelListening()
        panel?.orderOut(nil)
    }
}
