import Cocoa
import SwiftUI
import UniformTypeIdentifiers
import CyIMECore

public extension Notification.Name {
    static let cyimeSchemaDidChange = Notification.Name("com.cyletix.cyime.schemaDidChange")
    static let cyimeOptionsDidChange = Notification.Name("com.cyletix.cyime.optionsDidChange")
}

struct SettingsView: View {
    @ObservedObject var prefs = CyIMEPreferences.shared
    @ObservedObject var syncManager = ClipboardSyncManager.shared
    @State private var schemas: [RimeSchemaItem] = []
    @State private var deployMessage: String = ""
    @State private var isDeploying: Bool = false

    @State private var phrases: [CyIMEBackupPhrase] = []
    @State private var newPhraseCode: String = ""
    @State private var newPhraseText: String = ""
    @State private var backupStatus: String = ""

    let userDataDir: String

    var body: some View {
        TabView {
            typingTab
                .tabItem { Label("输入与方案", systemImage: "keyboard") }

            appearanceTab
                .tabItem { Label("外观", systemImage: "paintbrush") }

            phrasesAndBackupTab
                .tabItem { Label("短语与备份", systemImage: "square.and.arrow.up.on.square") }

            phoneSyncTab
                .tabItem { Label("手机同步", systemImage: "iphone.and.arrow.forward") }

            multimodalTab
                .tabItem { Label("多模态", systemImage: "waveform.and.mic") }
        }
        .frame(width: 580, height: 480)
        .onAppear {
            schemas = RimeEngine.shared.availableSchemas()
            if !schemas.isEmpty && !schemas.contains(where: { $0.id == prefs.activeSchemaId }) {
                prefs.activeSchemaId = schemas[0].id
            }
            phrases = CustomPhraseStore.load(userDataDir: userDataDir)
        }
    }

    // MARK: - Tab 1: Typing & Schemas

    private var typingTab: some View {
        Form {
            Section("输入方案") {
                if schemas.isEmpty {
                    Text("正在加载 Rime 方案...")
                        .foregroundStyle(.secondary)
                } else {
                    Picker("当前方案", selection: $prefs.activeSchemaId) {
                        ForEach(schemas) { schema in
                            Text("\(schema.name) (\(schema.id))").tag(schema.id)
                        }
                    }
                    .onChange(of: prefs.activeSchemaId) { newId in
                        NotificationCenter.default.post(name: .cyimeSchemaDidChange, object: newId)
                    }
                }
            }

            Section("输入行为") {
                Toggle("单按 Shift 切换中 / 英文模式", isOn: $prefs.shiftToggleAscii)

                Toggle("繁体输出（OpenCC 转换）", isOn: $prefs.traditionalOutput)
                    .onChange(of: prefs.traditionalOutput) { _ in
                        NotificationCenter.default.post(name: .cyimeOptionsDidChange, object: nil)
                    }

                Toggle("中文模式下使用中文标点", isOn: $prefs.chinesePunctuation)
                    .onChange(of: prefs.chinesePunctuation) { _ in
                        NotificationCenter.default.post(name: .cyimeOptionsDidChange, object: nil)
                    }

                Toggle("启用 26 键拼写容错（跨端备份同步项）", isOn: $prefs.neighborCorrection)
            }

            Section("Rime 维护") {
                HStack {
                    Button(isDeploying ? "正在部署..." : "重新部署 Rime") {
                        triggerRedeploy()
                    }
                    .disabled(isDeploying)

                    Button("打开配置目录") {
                        NSWorkspace.shared.open(URL(fileURLWithPath: userDataDir))
                    }
                }
                if !deployMessage.isEmpty {
                    Text(deployMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text("用户配置目录：\(userDataDir)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .textSelection(.enabled)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Tab 2: Appearance

    private var appearanceTab: some View {
        Form {
            Section("候选窗布局") {
                Picker("排列方向", selection: $prefs.orientation) {
                    ForEach(CandidateOrientation.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Picker("主题风格", selection: $prefs.theme) {
                    ForEach(CandidateTheme.allCases) { theme in
                        Text(theme.displayName).tag(theme)
                    }
                }

                HStack {
                    Text("字体大小：\(Int(prefs.fontSize)) pt")
                    Slider(value: $prefs.fontSize, in: 12...24, step: 1)
                }
            }

            Section("编码与注释") {
                Picker("预编辑位置", selection: $prefs.preeditPosition) {
                    ForEach(PreeditPositionMode.allCases) { pos in
                        Text(pos.displayName).tag(pos)
                    }
                }

                Picker("候选注释（拼音 / 释义）", selection: $prefs.candidateComments) {
                    ForEach(CandidateCommentMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }

                Toggle("在候选窗顶部显示拼音编码", isOn: $prefs.showPreeditInCandidate)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Tab 3: Custom Phrases & Portable Backup v1

    private var phrasesAndBackupTab: some View {
        Form {
            Section("CyIME 跨端备份（兼容 Android CyIME JSON v1）") {
                HStack {
                    Button("导入跨端 JSON...") {
                        importPortableJSON()
                    }
                    Button("导出跨端 JSON...") {
                        exportPortableJSON()
                    }
                }
                if !backupStatus.isEmpty {
                    Text(backupStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("自定义短语（共 \(phrases.count) 条，保存至 custom_phrase.txt）") {
                HStack {
                    TextField("编码（如 dz）", text: $newPhraseCode)
                        .frame(width: 110)
                    TextField("短语内容（如 北京市朝阳区...）", text: $newPhraseText)
                    Button("添加") {
                        addPhrase()
                    }
                    .disabled(newPhraseCode.isEmpty || newPhraseText.isEmpty)
                }

                if phrases.isEmpty {
                    Text("暂无自定义短语，可直接添加或从 Android CyIME 备份导入。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    List {
                        ForEach(phrases) { p in
                            HStack {
                                Text(p.Code)
                                    .font(.system(.body, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 90, alignment: .leading)
                                Text(p.Text)
                                Spacer()
                                Button(role: .destructive) {
                                    deletePhrase(p)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                    .frame(height: 155)
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Tab 4: Phone LAN Clipboard Sync (protocol/clipboard-v1)

    private var phoneSyncTab: some View {
        Form {
            Section("局域网剪贴板同步（兼容 Android CyIME）") {
                Toggle("启动局域网剪贴板同步服务", isOn: $prefs.clipboardSyncEnabled)
                    .onChange(of: prefs.clipboardSyncEnabled) { _ in
                        syncManager.applyPreferences()
                    }

                HStack {
                    Text("运行状态")
                    Spacer()
                    HStack(spacing: 6) {
                        Circle()
                            .fill(syncManager.isRunning ? Color.green : Color.secondary.opacity(0.4))
                            .frame(width: 8, height: 8)
                        Text(syncManager.statusText)
                            .foregroundStyle(.secondary)
                    }
                }

                Toggle("允许手机拉取电脑剪贴板（电脑 → 手机）", isOn: $prefs.clipboardAllowSend)
                    .onChange(of: prefs.clipboardAllowSend) { _ in syncManager.applyPreferences() }

                Toggle("允许手机推送到电脑剪贴板（手机 → 电脑）", isOn: $prefs.clipboardAllowReceive)
                    .onChange(of: prefs.clipboardAllowReceive) { _ in syncManager.applyPreferences() }
            }

            Section("手机端填写信息（CyIME → 剪贴板同步 → 内置同步服务）") {
                HStack {
                    Text("电脑地址")
                    Spacer()
                    Text(syncManager.serverURLDisplay)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                    Button("复制") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(syncManager.serverURLDisplay, forType: .string)
                    }
                }

                HStack {
                    Text("配对码")
                    Spacer()
                    Text(prefs.clipboardPairingCode)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                    Button("复制") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(prefs.clipboardPairingCode, forType: .string)
                    }
                    Button("重置") {
                        prefs.clipboardPairingCode = ClipboardSyncServer.generatePairingCode(length: 24)
                        syncManager.applyPreferences()
                    }
                }

                Text("说明：HTTP 明文协议仅用于可信局域网，手机端无需填写用户名（自动使用 cyime）。")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Tab 5: Multimodal (Offline Voice / Live Captions / Screen OCR)

    private var multimodalTab: some View {
        Form {
            Section("本地离线语音输入与实时字幕") {
                Picker("识别语言", selection: $prefs.voiceLocale) {
                    Text("简体中文 (zh-CN)").tag("zh-CN")
                    Text("繁體中文 (zh-TW)").tag("zh-TW")
                    Text("English (en-US)").tag("en-US")
                    Text("日本語 (ja-JP)").tag("ja-JP")
                }

                Toggle("优先强制本地离线识别（Apple 神经网络引擎）", isOn: $prefs.voiceOnDeviceOnly)

                HStack {
                    Button("打开离线语音输入") {
                        VoiceHUDController.shared.showAndStartListening()
                    }
                    Button("打开 / 关闭实时字幕浮窗") {
                        LiveCaptionWindowController.shared.toggle()
                    }
                }
            }

            Section("截屏离线识字（Vision OCR）") {
                Toggle("识别完成后自动写入剪贴板", isOn: $prefs.ocrCopyToClipboard)
                Toggle("识别完成后尝试直接上屏到当前光标", isOn: $prefs.ocrAutoInsert)

                Button("立即截屏识字 (OCR)") {
                    ScreenOCRService.captureInteractiveAndRecognize { result in
                        if case .success(let text) = result {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(text, forType: .string)
                        }
                    }
                }

                Text("说明：截屏 OCR 基于 macOS Vision 神经网络引擎完全本地离线运行，支持中英繁混排。")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Actions

    private func triggerRedeploy() {
        isDeploying = true
        deployMessage = "正在重新编译方案与词库..."
        RimeEngine.shared.redeploy {
            isDeploying = false
            schemas = RimeEngine.shared.availableSchemas()
            deployMessage = "部署完成（共 \(schemas.count) 个方案）"
        }
    }

    private func addPhrase() {
        let code = newPhraseCode.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let text = newPhraseText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard CustomPhraseStore.isValidCode(code), !text.isEmpty else {
            backupStatus = "编码需为 1-32 位小写英文字母"
            return
        }
        phrases.append(CyIMEBackupPhrase(Code: code, Text: text, Weight: 1))
        do {
            try CustomPhraseStore.save(phrases, userDataDir: userDataDir)
            newPhraseCode = ""
            newPhraseText = ""
            backupStatus = "已保存短语，重新部署后生效"
        } catch {
            backupStatus = "保存失败：\(error.localizedDescription)"
        }
    }

    private func deletePhrase(_ target: CyIMEBackupPhrase) {
        phrases.removeAll { $0.id == target.id }
        try? CustomPhraseStore.save(phrases, userDataDir: userDataDir)
        backupStatus = "已删除短语，重新部署后生效"
    }

    private func exportPortableJSON() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "cyime-portable-backup.json"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let data = try PortableBackupManager.exportJSONData(prefs: prefs, userDataDir: userDataDir)
                try data.write(to: url, options: .atomic)
                backupStatus = "已导出跨端备份：\(url.lastPathComponent)"
            } catch {
                backupStatus = "导出失败：\(error.localizedDescription)"
            }
        }
    }

    private func importPortableJSON() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let data = try Data(contentsOf: url)
                let summary = try PortableBackupManager.importJSONData(data, into: prefs, userDataDir: userDataDir)
                phrases = CustomPhraseStore.load(userDataDir: userDataDir)
                NotificationCenter.default.post(name: .cyimeOptionsDidChange, object: nil)
                backupStatus = "导入成功：新增 \(summary.importedPhrases) 条短语，\(summary.importedDictionaries) 个词库"
                if summary.importedPhrases > 0 || summary.importedDictionaries > 0 {
                    triggerRedeploy()
                }
            } catch {
                backupStatus = "导入失败：\(error.localizedDescription)"
            }
        }
    }
}

public final class SettingsWindowController {
    public static let shared = SettingsWindowController()
    private var window: NSWindow?

    private init() {}

    public func show(userDataDir: String) {
        if let existing = window {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let view = SettingsView(userDataDir: userDataDir)
        let hosting = NSHostingController(rootView: view)
        let win = NSWindow(contentViewController: hosting)
        win.title = "CyIME 偏好设置"
        win.styleMask = [.titled, .closable, .miniaturizable]
        win.center()
        win.isReleasedWhenClosed = false
        window = win

        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
