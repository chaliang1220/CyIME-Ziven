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
                contentRect: NSRect(x: 0, y: 0, width: 460, height: 340),
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            win.title = "ZIME AI 改写与翻译"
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

    var body: some View {
        let m3 = M3Palette.forScheme(colorScheme)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                ForEach(AIPolishStyle.allCases.filter { $0 != .raw }) { style in
                    let active = controller.selectedStyle == style
                    Button(style.title) {
                        controller.selectedStyle = style
                        controller.runRewrite()
                    }
                    .font(.system(size: 11.5, weight: active ? .semibold : .regular))
                    .foregroundStyle(active ? m3.onPrimary : m3.onSurfaceVariant)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(active ? m3.primary : m3.surfaceContainerHigh)
                    )
                    .buttonStyle(.plain)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("原文")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(m3.onSurfaceVariant)
                TextEditor(text: $controller.sourceText)
                    .font(.system(size: 12.5))
                    .frame(height: 82)
                    .padding(4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(m3.surfaceContainerLow))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(m3.outlineVariant, lineWidth: 0.7))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("AI 结果")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(m3.primary)
                    Spacer()
                    if controller.isLoading {
                        ProgressView().scaleEffect(0.6)
                    }
                }
                TextEditor(text: $controller.resultText)
                    .font(.system(size: 13))
                    .frame(height: 92)
                    .padding(4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(m3.surfaceContainerLow))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(m3.primary.opacity(0.45), lineWidth: 0.8))
            }

            HStack(spacing: 8) {
                Text(controller.statusText)
                    .font(.system(size: 11))
                    .foregroundStyle(m3.onSurfaceVariant)
                    .lineLimit(1)
                Spacer()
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
        .padding(16)
        .frame(width: 460, height: 340)
        .background(m3.surface)
    }
}
