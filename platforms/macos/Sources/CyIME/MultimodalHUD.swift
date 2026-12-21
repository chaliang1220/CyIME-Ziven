import Cocoa
import SwiftUI
import CyIMECore

private struct VoiceHUDView: View {
    @ObservedObject var voice = VoiceInputService.shared
    let onCommit: (String) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(voice.isListening ? Color.red : Color.secondary.opacity(0.4))
                    .frame(width: 9, height: 9)
                Text("CyIME 离线语音输入")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(voice.statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            // Live waveform level indicator
            HStack(spacing: 3) {
                ForEach(0..<18, id: \.self) { idx in
                    let threshold = Float(idx) / 18.0
                    let active = voice.isListening && voice.audioLevel > threshold
                    RoundedRectangle(cornerRadius: 2)
                        .fill(active ? Color.accentColor : Color.primary.opacity(0.12))
                        .frame(width: 12, height: active ? CGFloat(8 + idx % 5 * 2) : 6)
                        .animation(.easeOut(duration: 0.08), value: voice.audioLevel)
                }
            }
            .frame(height: 18)

            if let err = voice.errorMessage {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView {
                    Text(voice.transcript.isEmpty ? "请开始说话..." : voice.transcript)
                        .font(.system(size: 15))
                        .foregroundStyle(voice.transcript.isEmpty ? .tertiary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .frame(height: 58)
            }

            HStack {
                if voice.isListening {
                    Button("停止录音") {
                        voice.stopListening()
                    }
                } else {
                    Button("重新说话") {
                        voice.startListening()
                    }
                }
                Spacer()
                Button("复制") {
                    guard !voice.transcript.isEmpty else { return }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(voice.transcript, forType: .string)
                }
                .disabled(voice.transcript.isEmpty)

                Button("上屏") {
                    let text = voice.transcript
                    voice.stopListening()
                    onCommit(text)
                }
                .keyboardShortcut(.return, modifiers: [])
                .buttonStyle(.borderedProminent)
                .disabled(voice.transcript.isEmpty)
            }
        }
        .padding(14)
        .frame(width: 360)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.8)
        )
    }
}

public final class VoiceHUDController {
    public static let shared = VoiceHUDController()

    private var panel: NSPanel?
    public var onCommitText: ((String) -> Void)?

    private init() {}

    public func showAndStartListening() {
        if panel == nil {
            let p = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 360, height: 185),
                styleMask: [.titled, .closable, .fullSizeContentView, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.titleVisibility = .hidden
            p.titlebarAppearsTransparent = true
            p.isMovableByWindowBackground = true
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = true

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
            p.contentView = NSHostingView(rootView: view)
            p.center()
            panel = p
        }

        panel?.orderFrontRegardless()
        VoiceInputService.shared.startListening()
    }

    public func hide() {
        VoiceInputService.shared.stopListening()
        panel?.orderOut(nil)
    }
}

// MARK: - Live Caption Floating Window (Accessibility Real-Time Subtitles)

private struct LiveCaptionView: View {
    @ObservedObject var voice = VoiceInputService.shared
    @State private var captionFontSize: Double = 20
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(voice.isListening ? Color.green : Color.orange)
                    .frame(width: 8, height: 8)
                Text("CyIME 实时字幕")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                Spacer()
                Button(voice.isListening ? "暂停" : "继续") {
                    if voice.isListening {
                        voice.stopListening()
                    } else {
                        voice.startListening()
                    }
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.white)

                Button("复制") {
                    guard !voice.transcript.isEmpty else { return }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(voice.transcript, forType: .string)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.white)

                Button("清空") {
                    voice.clearTranscript()
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.white)

                Button(action: { captionFontSize = max(14, captionFontSize - 2) }) {
                    Text("A-")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.white.opacity(0.85))

                Button(action: { captionFontSize = min(32, captionFontSize + 2) }) {
                    Text("A+")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.white.opacity(0.85))

                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.white.opacity(0.75))
                }
                .buttonStyle(.plain)
            }

            if let err = voice.errorMessage {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        Text(voice.transcript.isEmpty ? "正在等待语音输入..." : voice.transcript)
                            .font(.system(size: captionFontSize, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .id("captionBottom")
                    }
                    .onChange(of: voice.transcript) { _ in
                        proxy.scrollTo("captionBottom", anchor: .bottom)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(width: 640, height: 120)
        .background(Color.black.opacity(0.78))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        )
    }
}

public final class LiveCaptionWindowController {
    public static let shared = LiveCaptionWindowController()
    private var panel: NSPanel?

    private init() {}

    public func toggle() {
        if let p = panel, p.isVisible {
            hide()
            return
        }
        show()
    }

    public func show() {
        if panel == nil {
            let p = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 640, height: 120),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.isMovableByWindowBackground = true
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = true

            let view = LiveCaptionView(onClose: { [weak self] in
                self?.hide()
            })
            p.contentView = NSHostingView(rootView: view)

            if let screen = NSScreen.main {
                let x = screen.visibleFrame.midX - 320
                let y = screen.visibleFrame.minY + 48
                p.setFrameOrigin(NSPoint(x: x, y: y))
            }
            panel = p
        }
        panel?.orderFrontRegardless()
        VoiceInputService.shared.startListening()
    }

    public func hide() {
        VoiceInputService.shared.stopListening()
        panel?.orderOut(nil)
    }
}
