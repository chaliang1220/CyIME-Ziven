import Cocoa
import SwiftUI
import ZIMECore

/// 莱茵金属风格「全局 AI 改写 / 翻译」悬浮面板：
/// 自动读取当前剪贴板文本（或手工粘贴），一键按风格润色或中英互译，支持直接复制或上屏。
public final class TextRewriteHUDController: ObservableObject {
    public static let shared = TextRewriteHUDController()

    @Published var sourceText: String = ""
    @Published var resultText: String = ""
    @Published var selectedStyle: AIPolishStyle = .smooth
    @Published var isLoading: Bool = false
    @Published var statusText: String = ""

    private var window: NSWindow?
    private var commitHandler: ((String) -> Void)?

    private init() {}

    public func show(initialText: String? = nil, onCommit: ((String) -> Void)? = nil) {
        self.commitHandler = onCommit
        let seed = (initialText ?? NSPasteboard.general.string(forType: .string) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.sourceText = seed
        self.resultText = ""
        self.statusText = seed.isEmpty ? "粘贴或输入需要改写 / 翻译的文字" : "已载入当前剪贴板文本，点击风格即可改写"
        self.selectedStyle = AIPolishStyle(rawValue: ZIMEPreferences.shared.aiPolishStyle) ?? .smooth

        if window == nil {
            let hosting = NSHostingView(rootView: TextRewriteHUDView(controller: self))
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 500, height: 436),
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            win.title = "ZIME AI 改写与翻译"
            win.titleVisibility = .hidden
            win.titlebarAppearsTransparent = true
            win.titlebarSeparatorStyle = .none
            win.backgroundColor = .clear
            win.isOpaque = false
            win.hasShadow = true
            win.isReleasedWhenClosed = false
            win.level = .floating
            win.contentView = hosting
            win.center()
            self.window = win
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        if !seed.isEmpty {
            runRewrite()
        }
    }

    public func runRewrite() {
        let input = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else {
            statusText = "请先输入或复制要处理的文字"
            return
        }
        isLoading = true
        statusText = "正在调用 AI（\(selectedStyle.title)）..."
        OnlineAIServices.polishText(input, style: selectedStyle) { [weak self] res in
            guard let self else { return }
            self.isLoading = false
            switch res {
            case .success(let out):
                self.resultText = out
                self.statusText = "改写完成（\(self.selectedStyle.title)）"
            case .failure(let err):
                self.statusText = "失败：\(err.localizedDescription)"
            }
        }
    }

    public func copyResult() {
        guard !resultText.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(resultText, forType: .string)
        statusText = "已复制到剪贴板"
    }

    public func commitResult() {
        guard !resultText.isEmpty else { return }
        copyResult()
        commitHandler?(resultText)
        window?.orderOut(nil)
    }
}

private struct TextRewriteHUDView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var controller: TextRewriteHUDController

    private func statusMeta(_ m3: M3Palette) -> (text: String, color: Color) {
        if controller.isLoading { return ("PROCESSING", m3.amber) }
        if controller.statusText.hasPrefix("失败") { return ("ERROR", m3.error) }
        if !controller.resultText.isEmpty { return ("READY", m3.success) }
        return ("STANDBY", m3.primary)
    }

    private func sectionLabel(_ title: String, code: String, accent: Color, m3: M3Palette) -> some View {
        HStack(spacing: 6) {
            VStack(spacing: 1) {
                Rectangle()
                    .fill(m3.amber.opacity(0.9))
                    .frame(width: 2, height: 4)
                Rectangle()
                    .fill(accent)
                    .frame(width: 2, height: 8)
            }
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(0.5)
                .foregroundStyle(m3.onSurface)
            Text(code)
                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                .tracking(1.1)
                .foregroundStyle(m3.onSurfaceVariant.opacity(0.85))
        }
    }

    var body: some View {
        let m3 = M3Palette.forScheme(colorScheme)
        let meta = statusMeta(m3)

        ZStack(alignment: .topLeading) {
            RheinmetallBackdrop(m3: m3)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    RheinmetallLogoMark(m3: m3, size: 24)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("ZIME // AI STUDIO")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(m3.onSurface)
                        Text("GLOBAL REWRITE & TRANSLATION")
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .tracking(1.2)
                            .foregroundStyle(m3.onSurfaceVariant)
                    }
                    Spacer(minLength: 8)
                    RheinmetallStatusBadge(m3: m3, text: meta.text, color: meta.color)
                }
                .padding(.top, 32)
                .padding(.leading, 78)
                .padding(.trailing, 18)
                .padding(.bottom, 12)

                RheinmetallHazardStripe(color: m3.amber, height: 2)
                    .padding(.horizontal, 18)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text("MODE")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundStyle(m3.onSurfaceVariant)
                        Rectangle()
                            .fill(m3.outlineVariant.opacity(0.7))
                            .frame(width: 1, height: 12)
                        ForEach(AIPolishStyle.allCases.filter { $0 != .raw }) { style in
                            let active = controller.selectedStyle == style
                            Button(style.title) {
                                controller.selectedStyle = style
                                controller.runRewrite()
                            }
                            .font(.system(size: 10.5, weight: active ? .bold : .regular, design: .monospaced))
                            .foregroundStyle(active ? m3.amberInk : m3.onSurfaceVariant)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                ChamferShape(cut: 3)
                                    .fill(
                                        active
                                            ? m3.amber.opacity(m3.isDark ? 0.18 : 0.15)
                                            : m3.surfaceContainerHigh
                                    )
                            )
                            .overlay(
                                ChamferShape(cut: 3)
                                    .strokeBorder(
                                        active ? m3.amber.opacity(0.7) : m3.outlineVariant.opacity(0.7),
                                        lineWidth: 0.8
                                    )
                            )
                            .overlay(alignment: .topLeading) {
                                if active {
                                    Rectangle()
                                        .fill(m3.amber)
                                        .frame(width: 4, height: 4)
                                        .offset(x: 3, y: 3)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer(minLength: 0)
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        sectionLabel("原文", code: "SOURCE // INPUT", accent: m3.primary, m3: m3)
                        IndustrialTextEditor(
                            text: $controller.sourceText,
                            fontSize: 12.5,
                            textColor: m3.onSurface
                        )
                        .padding(5)
                        .frame(height: 94)
                            .background(ChamferShape(cut: 4).fill(m3.panelWell))
                            .clipShape(ChamferShape(cut: 4))
                            .overlay(
                                ChamferShape(cut: 4)
                                    .strokeBorder(m3.outlineVariant.opacity(0.85), lineWidth: 0.85)
                            )
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            sectionLabel("AI 结果", code: "RESULT // OUTPUT", accent: m3.primary, m3: m3)
                            Spacer(minLength: 8)
                            if controller.isLoading {
                                HStack(spacing: 5) {
                                    ProgressView()
                                        .controlSize(.mini)
                                        .scaleEffect(0.72)
                                        .tint(m3.amber)
                                    Text("AI")
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .tracking(1.0)
                                        .foregroundStyle(m3.amberInk)
                                }
                            }
                        }
                        IndustrialTextEditor(
                            text: $controller.resultText,
                            fontSize: 13,
                            textColor: m3.onSurface
                        )
                        .padding(5)
                        .frame(height: 104)
                            .background(
                                ChamferShape(cut: 4)
                                    .fill(
                                        LinearGradient(
                                            colors: [m3.panelWell, m3.chassisBottom],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                            )
                            .clipShape(ChamferShape(cut: 4))
                            .overlay(
                                ChamferShape(cut: 4)
                                    .strokeBorder(m3.primary.opacity(0.55), lineWidth: 0.9)
                            )
                    }

                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(meta.color)
                            .frame(width: 5, height: 5)
                        Text(controller.statusText)
                            .font(.system(size: 11))
                            .foregroundStyle(m3.onSurfaceVariant)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Button("重新生成") { controller.runRewrite() }
                            .buttonStyle(M3OutlinedButtonStyle())
                            .disabled(controller.isLoading)
                        Button("复制") { controller.copyResult() }
                            .buttonStyle(M3TonalButtonStyle())
                            .disabled(controller.resultText.isEmpty)
                        Button("上屏 / 替换") { controller.commitResult() }
                            .buttonStyle(M3FilledButtonStyle())
                            .disabled(controller.resultText.isEmpty)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 16)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea()
    }
}
