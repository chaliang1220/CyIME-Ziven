import Cocoa
import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import UniformTypeIdentifiers
import ZIMECore

public extension Notification.Name {
    static let zimeSchemaDidChange = Notification.Name("com.ziven.zime.schemaDidChange")
    static let zimeOptionsDidChange = Notification.Name("com.ziven.zime.optionsDidChange")
}

private enum SettingsDestination: String, CaseIterable, Identifiable {
    case typing
    case stats
    case dictionaries
    case appearance
    case phrasesAndBackup
    case phoneSync
    case localSend
    case multimodal
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .typing: return "输入与方案"
        case .stats: return "输入统计"
        case .dictionaries: return "词库管理"
        case .appearance: return "外观"
        case .phrasesAndBackup: return "短语与备份"
        case .phoneSync: return "手机同步"
        case .localSend: return "局域网快传"
        case .multimodal: return "多模态"
        case .about: return "关于 ZIME"
        }
    }

    var icon: String {
        switch self {
        case .typing: return "keyboard"
        case .stats: return "chart.bar.xaxis"
        case .dictionaries: return "books.vertical"
        case .appearance: return "paintbrush"
        case .phrasesAndBackup: return "square.and.arrow.up.on.square"
        case .phoneSync: return "iphone.and.arrow.forward"
        case .localSend: return "paperplane"
        case .multimodal: return "waveform.and.mic"
        case .about: return "info.circle"
        }
    }
}

private enum StatsScope: String, CaseIterable, Identifiable {
    case merged = "合并统计"
    case macOnly = "仅 Mac"
    case phoneOnly = "仅手机"
    var id: String { rawValue }
}

struct SettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var prefs = ZIMEPreferences.shared
    @ObservedObject var syncManager = ClipboardSyncManager.shared
    @ObservedObject var statsManager = TypingStatsManager.shared
    @ObservedObject var webdavManager = WebDAVSyncManager.shared
    @ObservedObject var localSend = LocalSendService.shared
    @State private var localSendFeedback: String = ""

    @State private var selectedTab: SettingsDestination = .typing
    @State private var statsScope: StatsScope = .merged
    @State private var schemas: [RimeSchemaItem] = []
    @State private var deployMessage: String = ""
    @State private var isDeploying: Bool = false

    @State private var phrases: [ZIMEBackupPhrase] = []
    @State private var newPhraseCode: String = ""
    @State private var newPhraseText: String = ""
    @State private var backupStatus: String = ""

    @State private var cellDicts: [CellDictionaryInfo] = []
    @State private var dictStatus: String = ""
    @State private var learnedWords: [RimeEngine.LearnedWordEntry] = []
    @State private var learnedSearch: String = ""
    @State private var aiTestResult: String = ""
    @State private var aiTesting: Bool = false

    let userDataDir: String

    var body: some View {
        let m3 = M3Palette.forScheme(colorScheme)
        HStack(spacing: 0) {
            // Material 3 Navigation Rail
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    if let iconImg = NSApp.applicationIconImage {
                        Image(nsImage: iconImg)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 34, height: 34)
                    } else {
                        Text("Z")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(m3.onPrimaryContainer)
                            .frame(width: 34, height: 34)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(m3.primaryContainer)
                            )
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text("ZIME")
                            .font(.system(size: 15, weight: .bold, design: .monospaced))
                            .tracking(1.0)
                            .foregroundStyle(m3.onSurface)
                        Text("RHEINMETALL // MAC")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(m3.primary)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 18)
                .padding(.bottom, 14)

                ForEach(SettingsDestination.allCases) { item in
                    let isSelected = (item == selectedTab)
                    Button {
                        withAnimation(.easeInOut(duration: 0.12)) {
                            selectedTab = item
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Rectangle()
                                .fill(isSelected ? m3.primary : Color.clear)
                                .frame(width: 3, height: 16)
                            Image(systemName: item.icon)
                                .font(.system(size: 13.5, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(isSelected ? m3.primary : m3.onSurfaceVariant)
                                .frame(width: 18)
                            Text(item.title)
                                .font(.system(size: 13, weight: isSelected ? .semibold : .regular, design: .monospaced))
                            Spacer()
                        }
                        .foregroundStyle(isSelected ? m3.onSurface : m3.onSurfaceVariant)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isSelected ? m3.surfaceContainerHigh : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(isSelected ? m3.outlineVariant : Color.clear, lineWidth: 0.75)
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 10)
                }

                Spacer()

                Text("CORE \(RustCoreInfo.version) · STEEL UI")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(m3.onSurfaceVariant.opacity(0.65))
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
            }
            .frame(width: 184)
            .background(m3.surfaceContainerLowest)

            Rectangle()
                .fill(m3.outlineVariant.opacity(0.4))
                .frame(width: 1)

            // Main M3 Content Canvas
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(selectedTab.title)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(m3.onSurface)
                        .padding(.bottom, 2)

                    switch selectedTab {
                    case .typing:
                        typingContent(m3: m3)
                    case .stats:
                        statsContent(m3: m3)
                    case .dictionaries:
                        dictionariesContent(m3: m3)
                    case .appearance:
                        appearanceContent(m3: m3)
                    case .phrasesAndBackup:
                        phrasesAndBackupContent(m3: m3)
                    case .phoneSync:
                        phoneSyncContent(m3: m3)
                    case .localSend:
                        localSendContent(m3: m3)
                    case .multimodal:
                        multimodalContent(m3: m3)
                    case .about:
                        aboutContent(m3: m3)
                    }
                }
                .padding(22)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(m3.surface)
        }
        .tint(m3.primary)
        .frame(width: 720, height: 530)
        .onAppear {
            schemas = RimeEngine.shared.availableSchemas()
            if !schemas.isEmpty && !schemas.contains(where: { $0.id == prefs.activeSchemaId }) {
                prefs.activeSchemaId = schemas[0].id
            }
            phrases = CustomPhraseStore.load(userDataDir: userDataDir)
            cellDicts = CellDictionaryManager.listAvailable(sharedDataDir: AppPaths.sharedDataDir, userDataDir: userDataDir)
            learnedWords = RimeEngine.shared.listLearnedWords(limit: 120)
        }
    }

    // MARK: - Tab 1: Typing & Schemas

    @ViewBuilder
    private func typingContent(m3: M3Palette) -> some View {
        M3Card("输入方案") {
            if schemas.isEmpty {
                Text("正在加载 Rime 方案...")
                    .font(.system(size: 13))
                    .foregroundStyle(m3.onSurfaceVariant)
            } else {
                Picker("当前方案", selection: $prefs.activeSchemaId) {
                    ForEach(schemas) { schema in
                        Text("\(schema.name) (\(schema.id))").tag(schema.id)
                    }
                }
                .onChange(of: prefs.activeSchemaId) { newId in
                    NotificationCenter.default.post(name: .zimeSchemaDidChange, object: newId)
                }
            }
        }

        M3Card("输入行为") {
            Toggle("单按 Shift 切换中 / 英文模式", isOn: $prefs.shiftToggleAscii)

            Toggle("繁体输出（OpenCC 转换）", isOn: $prefs.traditionalOutput)
                .onChange(of: prefs.traditionalOutput) { _ in
                    NotificationCenter.default.post(name: .zimeOptionsDidChange, object: nil)
                }

            Toggle("中文模式下使用中文标点", isOn: $prefs.chinesePunctuation)
                .onChange(of: prefs.chinesePunctuation) { _ in
                    NotificationCenter.default.post(name: .zimeOptionsDidChange, object: nil)
                }

            Toggle("启用 26 键拼写容错（跨端备份同步项）", isOn: $prefs.neighborCorrection)
        }

        M3Card("Rime 维护") {
            HStack(spacing: 10) {
                Button(isDeploying ? "正在部署..." : "重新部署 Rime") {
                    triggerRedeploy()
                }
                .buttonStyle(M3FilledButtonStyle())
                .disabled(isDeploying)

                Button("打开配置目录") {
                    NSWorkspace.shared.open(URL(fileURLWithPath: userDataDir))
                }
                .buttonStyle(M3TonalButtonStyle())
            }
            if !deployMessage.isEmpty {
                Text(deployMessage)
                    .font(.caption)
                    .foregroundStyle(m3.onSurfaceVariant)
            }
            Text("用户配置目录：\(userDataDir)")
                .font(.caption2)
                .foregroundStyle(m3.onSurfaceVariant.opacity(0.75))
                .textSelection(.enabled)
        }
    }

    // MARK: - Tab 1.5: Dictionaries (Built-in & Cell Dictionaries)

    @ViewBuilder
    private func dictionariesContent(m3: M3Palette) -> some View {
        M3Card("内置基础词库（雾凇拼音全套 · 约 46 MB）") {
            let baseItems: [(String, String)] = [
                ("雾凇基础与扩展词库 (base + ext)", "常用汉字与高频词组"),
                ("腾讯词向量大词库 (tencent)", "海量现代流行词与专业短语"),
                ("规范汉字表 (8105) + 英文词库 (melt_eng)", "中英混输与精准单字"),
            ]
            ForEach(baseItems, id: \.0) { title, desc in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(m3.onSurface)
                        Text(desc)
                            .font(.caption)
                            .foregroundStyle(m3.onSurfaceVariant)
                    }
                    Spacer()
                    Text("已启用")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(m3.success)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(m3.success.opacity(0.14)))
                }
            }
        }

        let enabledSet = Set(prefs.enabledCellDictionaries)
        let categories = ["技术与学术", "文化与影视", "游戏与二次元", "自定义与同步词库"]

        M3Card("分类细胞词库（已启用 \(prefs.enabledCellDictionaries.count) / \(cellDicts.count) 套 · 与 Android ZIME 同步）") {
            HStack(spacing: 10) {
                Button("导入词库 (.dict.yaml / .txt)") {
                    importCustomCellDict()
                }
                .buttonStyle(M3TonalButtonStyle())

                Button(isDeploying ? "正在重新部署..." : "应用并重新部署") {
                    applyCellDictsAndRedeploy()
                }
                .buttonStyle(M3FilledButtonStyle())
                .disabled(isDeploying)
            }

            if !dictStatus.isEmpty {
                Text(dictStatus)
                    .font(.caption)
                    .foregroundStyle(m3.onSurfaceVariant)
            }

            ForEach(categories, id: \.self) { category in
                let group = cellDicts.filter { $0.category == category }
                if !group.isEmpty {
                    Text(category)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(m3.primary)
                        .padding(.top, 6)

                    ForEach(group) { dict in
                        HStack(spacing: 10) {
                            Toggle(isOn: Binding(
                                get: { enabledSet.contains(dict.id) },
                                set: { on in toggleCellDict(dict.id, enabled: on) }
                            )) {
                                HStack(spacing: 6) {
                                    Text(dict.name)
                                        .font(.system(size: 13))
                                        .foregroundStyle(m3.onSurface)
                                    if dict.entryCount > 0 {
                                        Text("\(dict.entryCount) 词")
                                            .font(.caption2)
                                            .foregroundStyle(m3.onSurfaceVariant)
                                    }
                                }
                            }
                            Spacer()
                            if !dict.isBuiltin {
                                Button {
                                    deleteCustomCellDict(dict.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12))
                                        .foregroundStyle(m3.error)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(m3.surfaceContainer)
                        )
                    }
                }
            }
        }

        M3Card("我的输入记忆（已学习个人词 · 删脏词 / 置顶）") {
            HStack(spacing: 8) {
                TextField("搜索已学词条或拼音编码...", text: $learnedSearch)
                    .textFieldStyle(.roundedBorder)
                Button("刷新") {
                    _ = RimeEngine.shared.syncUserData()
                    learnedWords = RimeEngine.shared.listLearnedWords(limit: 120)
                }
                .buttonStyle(M3OutlinedButtonStyle())
            }

            let query = learnedSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let filtered = query.isEmpty
                ? Array(learnedWords.prefix(40))
                : learnedWords.filter { $0.word.lowercased().contains(query) || $0.code.lowercased().contains(query) }.prefix(40).map { $0 }

            if filtered.isEmpty {
                Text("暂无匹配的个人养成词，打字选词后点击「刷新」即可查看。")
                    .font(.caption)
                    .foregroundStyle(m3.onSurfaceVariant)
            } else {
                VStack(spacing: 4) {
                    ForEach(filtered) { entry in
                        HStack(spacing: 8) {
                            Text(entry.word)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(m3.onSurface)
                            Text(entry.code)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(m3.onSurfaceVariant)
                            Spacer()
                            Text("×\(entry.commits)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(m3.primary)
                            Button("置顶") {
                                let cleanCode = entry.code.replacingOccurrences(of: " ", with: "").lowercased()
                                if CustomPhraseStore.isValidCode(cleanCode) {
                                    var list = CustomPhraseStore.load(userDataDir: userDataDir)
                                    list.append(ZIMEBackupPhrase(Code: cleanCode, Text: entry.word, Weight: 100))
                                    try? CustomPhraseStore.save(list, userDataDir: userDataDir)
                                    phrases = list
                                    dictStatus = "已将「\(entry.word)」置顶到自定义短语（重新部署后生效）"
                                }
                            }
                            .buttonStyle(M3OutlinedButtonStyle())
                            Button {
                                if RimeEngine.shared.deleteLearnedWord(code: entry.code, word: entry.word) {
                                    learnedWords.removeAll { $0.id == entry.id }
                                    dictStatus = "已删除误学词「\(entry.word)」"
                                }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(m3.error)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(m3.surfaceContainer)
                        )
                    }
                }
            }
        }
    }

    // MARK: - Tab 2: Appearance

    @ViewBuilder
    private func appearanceContent(m3: M3Palette) -> some View {
        M3Card("候选窗布局") {
            VStack(alignment: .leading, spacing: 8) {
                Text("排列方向")
                    .font(.system(size: 12.5))
                    .foregroundStyle(m3.onSurfaceVariant)
                M3SegmentedChips(options: CandidateOrientation.allCases, selection: $prefs.orientation) { $0.displayName }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("主题风格")
                    .font(.system(size: 12.5))
                    .foregroundStyle(m3.onSurfaceVariant)
                M3SegmentedChips(options: CandidateTheme.allCases, selection: $prefs.theme) { $0.displayName }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("字体大小")
                        .font(.system(size: 13))
                        .foregroundStyle(m3.onSurface)
                    Spacer()
                    Text("\(Int(prefs.fontSize)) pt")
                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(m3.primary)
                }
                Slider(value: $prefs.fontSize, in: 12...24, step: 1)
            }
        }

        M3Card("编码与注释") {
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

    // MARK: - Tab 3: Custom Phrases & Portable Backup v1

    @ViewBuilder
    private func phrasesAndBackupContent(m3: M3Palette) -> some View {
        M3Card("ZIME 跨端备份（兼容 Android ZIME JSON v1）") {
            HStack(spacing: 10) {
                Button("导入跨端 JSON...") {
                    importPortableJSON()
                }
                .buttonStyle(M3FilledButtonStyle())

                Button("导出跨端 JSON...") {
                    exportPortableJSON()
                }
                .buttonStyle(M3TonalButtonStyle())
            }
            if !backupStatus.isEmpty {
                Text(backupStatus)
                    .font(.caption)
                    .foregroundStyle(m3.onSurfaceVariant)
            }
        }

        M3Card("自定义短语（共 \(phrases.count) 条 · custom_phrase.txt）") {
            HStack(spacing: 8) {
                TextField("编码（如 dz）", text: $newPhraseCode)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 110)
                TextField("短语内容（如 北京市朝阳区...）", text: $newPhraseText)
                    .textFieldStyle(.roundedBorder)
                Button("添加") {
                    addPhrase()
                }
                .buttonStyle(M3FilledButtonStyle())
                .disabled(newPhraseCode.isEmpty || newPhraseText.isEmpty)
            }

            if phrases.isEmpty {
                Text("暂无自定义短语，可直接添加或从 Android ZIME 备份导入。")
                    .font(.caption)
                    .foregroundStyle(m3.onSurfaceVariant)
            } else {
                VStack(spacing: 4) {
                    ForEach(phrases) { p in
                        HStack {
                            Text(p.Code)
                                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(m3.primary)
                                .frame(width: 80, alignment: .leading)
                            Text(p.Text)
                                .font(.system(size: 13))
                                .foregroundStyle(m3.onSurface)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                deletePhrase(p)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 12))
                                    .foregroundStyle(m3.error)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(m3.surfaceContainer)
                        )
                    }
                }
            }
        }
    }

    // MARK: - Tab 4: Phone LAN Clipboard Sync

    @ViewBuilder
    private func phoneSyncContent(m3: M3Palette) -> some View {
        M3Card("多端节点角色（根服务器 / 跟随节点）") {
            HStack {
                Text("本机角色")
                    .font(.system(size: 13))
                Spacer()
                Picker("", selection: $prefs.syncDeviceRole) {
                    ForEach(SyncDeviceRole.allCases) { role in
                        Text(role.displayName).tag(role)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 240)
            }

            HStack(spacing: 8) {
                Text("设备名称")
                    .font(.system(size: 12))
                    .foregroundStyle(m3.onSurfaceVariant)
                    .frame(width: 56, alignment: .leading)
                TextField("Mac", text: $prefs.syncDeviceName)
                    .textFieldStyle(.roundedBorder)
                Text(prefs.syncDeviceId)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(m3.onSurfaceVariant)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(m3.surfaceContainer)
                    )
            }

            HStack(spacing: 8) {
                Circle()
                    .fill(prefs.syncDeviceRole == .hub ? m3.primary : m3.success)
                    .frame(width: 7, height: 7)
                Text(
                    prefs.syncDeviceRole == .hub
                        ? "当前为根服务器：在线语音/AI 模型与细胞词库配置以本机为权威，自动下发给所有关联设备。"
                        : (prefs.syncLastHubName.isEmpty
                            ? "当前为跟随节点：同步时自动采纳根服务器的模型与词库配置，仅合并本机词频记忆与统计。"
                            : "当前为跟随节点 · 根服务器：\(prefs.syncLastHubName)")
                )
                .font(.caption2)
                .foregroundStyle(m3.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Text("已合并关联设备")
                    .font(.system(size: 12))
                    .foregroundStyle(m3.onSurfaceVariant)
                Spacer()
                Text("\(statsManager.syncedPeerCount) 台（N 端独立快照协议 v2）")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(m3.onSurface)
            }
        }

        M3Card("局域网剪贴板同步（兼容 Android ZIME）") {
            Toggle("启动局域网剪贴板同步服务", isOn: $prefs.clipboardSyncEnabled)
                .onChange(of: prefs.clipboardSyncEnabled) { _ in
                    syncManager.applyPreferences()
                }

            HStack {
                Text("运行状态")
                    .font(.system(size: 13))
                Spacer()
                HStack(spacing: 6) {
                    Circle()
                        .fill(syncManager.isRunning ? m3.success : m3.onSurfaceVariant.opacity(0.35))
                        .frame(width: 8, height: 8)
                    Text(syncManager.statusText)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(syncManager.isRunning ? m3.success : m3.onSurfaceVariant)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(m3.surfaceContainer))
            }

            Toggle("允许手机拉取电脑剪贴板（电脑 → 手机）", isOn: $prefs.clipboardAllowSend)
                .onChange(of: prefs.clipboardAllowSend) { _ in syncManager.applyPreferences() }

            Toggle("允许手机推送到电脑剪贴板（手机 → 电脑）", isOn: $prefs.clipboardAllowReceive)
                .onChange(of: prefs.clipboardAllowReceive) { _ in syncManager.applyPreferences() }

            HStack {
                Text("词库与选词记忆同步")
                    .font(.system(size: 13))
                Spacer()
                Text(syncManager.lastUserDbSyncText)
                    .font(.system(size: 12))
                    .foregroundStyle(m3.onSurfaceVariant)
            }
        }

        M3Card("扫码配对（Android ZIME → 剪贴板同步 → 扫码连接）") {
            HStack(alignment: .center, spacing: 18) {
                if let qrImage = generateSyncQRCode(url: syncManager.serverURLDisplay, code: prefs.clipboardPairingCode) {
                    Image(nsImage: qrImage)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 148, height: 148)
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.white)
                        )
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("手机端打开 ZIME → 剪贴板同步 → 扫码连接，对准此二维码即可自动填入地址、配对码并开启同步。")
                        .font(.system(size: 12.5))
                        .foregroundStyle(m3.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 8) {
                        Text("电脑地址")
                            .font(.system(size: 12))
                            .foregroundStyle(m3.onSurfaceVariant)
                        Text(syncManager.serverURLDisplay)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .textSelection(.enabled)
                        Spacer()
                        Button("复制") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(syncManager.serverURLDisplay, forType: .string)
                        }
                        .buttonStyle(M3OutlinedButtonStyle())
                    }

                    HStack(spacing: 8) {
                        Text("配对码")
                            .font(.system(size: 12))
                            .foregroundStyle(m3.onSurfaceVariant)
                        Text(prefs.clipboardPairingCode)
                            .font(.system(size: 11.5, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                        Spacer()
                        Button("复制") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(prefs.clipboardPairingCode, forType: .string)
                        }
                        .buttonStyle(M3OutlinedButtonStyle())
                        Button("重置") {
                            prefs.clipboardPairingCode = ClipboardSyncServer.generatePairingCode(length: 24)
                            syncManager.applyPreferences()
                        }
                        .buttonStyle(M3TonalButtonStyle())
                    }
                }
            }

            Text("说明：HTTP 明文协议仅用于可信局域网，手机端无需填写用户名（自动使用 zime）。")
                .font(.caption2)
                .foregroundStyle(m3.onSurfaceVariant.opacity(0.75))
        }

        M3Card("跨网络 WebDAV 云同步（坚果云 / Nextcloud / 群晖）") {
            Toggle("启用 WebDAV 跨网络自动合并（每 30 分钟）", isOn: $prefs.webdavEnabled)
                .onChange(of: prefs.webdavEnabled) { _ in
                    webdavManager.scheduleAutoSyncIfEnabled()
                }

            HStack(spacing: 8) {
                Button("坚果云预设") {
                    prefs.webdavURL = "https://dav.jianguoyun.com/dav/"
                    if prefs.webdavFolder.isEmpty { prefs.webdavFolder = "ZIME" }
                }
                .buttonStyle(M3OutlinedButtonStyle())

                Text("不在同一 Wi-Fi 时，自动经你的私人网盘双向合并词库记忆、短语与输入统计。")
                    .font(.caption2)
                    .foregroundStyle(m3.onSurfaceVariant.opacity(0.8))
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("服务器").font(.system(size: 12)).foregroundStyle(m3.onSurfaceVariant).frame(width: 56, alignment: .leading)
                    TextField("https://dav.jianguoyun.com/dav/", text: $prefs.webdavURL)
                        .textFieldStyle(.roundedBorder)
                }
                HStack {
                    Text("目录名").font(.system(size: 12)).foregroundStyle(m3.onSurfaceVariant).frame(width: 56, alignment: .leading)
                    TextField("ZIME", text: $prefs.webdavFolder)
                        .textFieldStyle(.roundedBorder)
                }
                HStack {
                    Text("账号").font(.system(size: 12)).foregroundStyle(m3.onSurfaceVariant).frame(width: 56, alignment: .leading)
                    TextField("邮箱或 WebDAV 用户名", text: $prefs.webdavUser)
                        .textFieldStyle(.roundedBorder)
                }
                HStack {
                    Text("应用密码").font(.system(size: 12)).foregroundStyle(m3.onSurfaceVariant).frame(width: 56, alignment: .leading)
                    SecureField("坚果云请填第三方应用密码", text: $prefs.webdavPassword)
                        .textFieldStyle(.roundedBorder)
                }
                HStack {
                    Text("加密口令").font(.system(size: 12)).foregroundStyle(m3.onSurfaceVariant).frame(width: 56, alignment: .leading)
                    SecureField("可选：填写后启用 AES-256-GCM 端到端加密（各端需一致）", text: $prefs.webdavPassphrase)
                        .textFieldStyle(.roundedBorder)
                }
            }

            HStack(spacing: 8) {
                Button(webdavManager.isSyncing ? "同步中..." : "立即同步合并") {
                    webdavManager.syncNow()
                }
                .buttonStyle(M3FilledButtonStyle())
                .disabled(webdavManager.isSyncing)

                Button("测试连接") {
                    webdavManager.testConnection()
                }
                .buttonStyle(M3TonalButtonStyle())
                .disabled(webdavManager.isSyncing)

                Button("上传跨端备份") {
                    webdavManager.uploadPortableBackup()
                }
                .buttonStyle(M3OutlinedButtonStyle())
                .disabled(webdavManager.isSyncing)
            }

            HStack(spacing: 6) {
                Circle()
                    .fill(webdavManager.lastSyncSuccess == true ? m3.success : (webdavManager.lastSyncSuccess == false ? m3.error : m3.onSurfaceVariant.opacity(0.5)))
                    .frame(width: 7, height: 7)
                Text(webdavManager.statusText)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(webdavManager.lastSyncSuccess == false ? m3.error : m3.onSurfaceVariant)
            }
        }
    }

    // MARK: - Tab 4.5: Built-in LocalSend v2.1 LAN Transfer

    @ViewBuilder
    private func localSendContent(m3: M3Palette) -> some View {
        M3Card("LocalSend v2.1 局域网快传（兼容官方 LocalSend）") {
            Toggle("启用内置 LocalSend 服务（可被官方 LocalSend 直接发现）", isOn: $prefs.localSendEnabled)
                .onChange(of: prefs.localSendEnabled) { _ in
                    localSend.applyPreferences()
                }

            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(localSend.isRunning ? m3.success : m3.onSurfaceVariant.opacity(0.4))
                        .frame(width: 8, height: 8)
                    Text(localSend.statusText)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(localSend.isRunning ? m3.onSurface : m3.onSurfaceVariant)
                }
                Spacer()
                Text("本机名：\(localSend.localAlias)")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(m3.onSurfaceVariant)
            }

            HStack(spacing: 8) {
                Button("扫描附近设备") {
                    localSend.scanNearby()
                }
                .buttonStyle(M3FilledButtonStyle())

                Button("打开接收目录") {
                    try? FileManager.default.createDirectory(at: localSend.downloadsDir, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(localSend.downloadsDir)
                }
                .buttonStyle(M3TonalButtonStyle())
            }

            if !localSendFeedback.isEmpty {
                Text(localSendFeedback)
                    .font(.caption)
                    .foregroundStyle(m3.primary)
            }

            Text("说明：支持与官方 LocalSend（Windows / iOS / Android / Linux）及 ZIME 手机端互传文本、图片与任意文件。收到文本自动写入剪贴板，收到图片存盘并写入剪贴板，文件存至 ~/Downloads/ZIME-LocalSend/。")
                .font(.caption2)
                .foregroundStyle(m3.onSurfaceVariant.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }

        M3Card("附近设备（共 \(localSend.peers.count) 台）") {
            if localSend.peers.isEmpty {
                Text("暂未发现附近设备，请确保目标设备在同一 Wi-Fi 并已打开 ZIME 或官方 LocalSend，然后点击「扫描附近设备」。")
                    .font(.caption)
                    .foregroundStyle(m3.onSurfaceVariant)
            } else {
                VStack(spacing: 6) {
                    ForEach(localSend.peers) { peer in
                        HStack(spacing: 10) {
                            Image(systemName: peer.deviceType == "desktop" ? "desktopcomputer" : "iphone")
                                .font(.system(size: 15))
                                .foregroundStyle(m3.primary)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(peer.alias)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(m3.onSurface)
                                Text("\(peer.ip):\(peer.port) · \(peer.protocolName.uppercased()) · \(peer.deviceModel)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(m3.onSurfaceVariant)
                            }
                            Spacer()
                            Button("发剪贴板") {
                                if let text = NSPasteboard.general.string(forType: .string), !text.isEmpty {
                                    localSendFeedback = "正在发送剪贴板文本至 \(peer.alias)..."
                                    localSend.sendText(text, to: peer) { res in
                                        switch res {
                                        case .success(let msg): localSendFeedback = "✅ \(msg)"
                                        case .failure(let err): localSendFeedback = "❌ \(err.localizedDescription)"
                                        }
                                    }
                                } else {
                                    localSendFeedback = "当前剪贴板没有文本内容"
                                }
                            }
                            .buttonStyle(M3TonalButtonStyle())

                            Button("发文件...") {
                                let panel = NSOpenPanel()
                                panel.allowsMultipleSelection = false
                                panel.canChooseDirectories = false
                                if panel.runModal() == .OK, let url = panel.url {
                                    localSendFeedback = "正在发送「\(url.lastPathComponent)」至 \(peer.alias)..."
                                    localSend.sendFile(url: url, to: peer) { res in
                                        switch res {
                                        case .success(let msg): localSendFeedback = "✅ \(msg)"
                                        case .failure(let err): localSendFeedback = "❌ \(err.localizedDescription)"
                                        }
                                    }
                                }
                            }
                            .buttonStyle(M3FilledButtonStyle())
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(m3.surfaceContainer)
                        )
                    }
                }
            }
        }

        if !localSend.recentLogs.isEmpty {
            M3Card("最近传输记录") {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(localSend.recentLogs.prefix(8), id: \.self) { log in
                        Text(log)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(m3.onSurfaceVariant)
                    }
                }
            }
        }
    }

    // MARK: - Tab 5: Multimodal (Online ASR / AI Polish / Offline Voice / Screen OCR)

    @ViewBuilder
    private func multimodalContent(m3: M3Palette) -> some View {
        M3Card("长按快捷键语音输入（Push-to-Talk）") {
            Picker("长按触发按键", selection: $prefs.voiceHoldKey) {
                ForEach(VoiceHoldKey.allCases) { key in
                    Text(key.displayName).tag(key)
                }
            }

            Toggle("松开按键后自动识别并直接上屏", isOn: $prefs.voiceHoldAutoCommit)

            Text("用法：在任意输入框中按住该键约 0.3 秒开始说话，松开后自动识别（若开启 AI 润色会自动整理表述）并直接插入光标处。")
                .font(.caption2)
                .foregroundStyle(m3.onSurfaceVariant.opacity(0.8))
        }

        M3Card("在线语音识别大模型（Online ASR）") {
            Toggle("优先使用在线语音大模型（免系统听写限制）", isOn: $prefs.onlineAsrEnabled)

            HStack(spacing: 6) {
                ForEach(OnlineAIServices.asrPresets) { preset in
                    let active = prefs.onlineAsrBaseURL == preset.baseURL
                    Button(preset.name) {
                        prefs.onlineAsrBaseURL = preset.baseURL
                        prefs.onlineAsrModel = preset.model
                    }
                    .font(.system(size: 11.5, weight: active ? .semibold : .regular))
                    .foregroundStyle(active ? m3.onPrimaryContainer : m3.onSurfaceVariant)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(active ? m3.primaryContainer : m3.surfaceContainerHigh))
                    .buttonStyle(.plain)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("接口地址").font(.system(size: 12)).foregroundStyle(m3.onSurfaceVariant).frame(width: 60, alignment: .leading)
                    TextField("https://api.siliconflow.cn/v1", text: $prefs.onlineAsrBaseURL)
                        .textFieldStyle(.roundedBorder)
                }
                HStack {
                    Text("API Key").font(.system(size: 12)).foregroundStyle(m3.onSurfaceVariant).frame(width: 60, alignment: .leading)
                    SecureField("sk-...", text: $prefs.onlineAsrApiKey)
                        .textFieldStyle(.roundedBorder)
                }
                HStack {
                    Text("模型名称").font(.system(size: 12)).foregroundStyle(m3.onSurfaceVariant).frame(width: 60, alignment: .leading)
                    TextField("FunAudioLLM/SenseVoiceSmall", text: $prefs.onlineAsrModel)
                        .textFieldStyle(.roundedBorder)
                }
            }

            HStack(spacing: 10) {
                Button("打开语音输入") {
                    VoiceHUDController.shared.showAndStartListening()
                }
                .buttonStyle(M3FilledButtonStyle())

                Text("支持 OpenAI 兼容 / 硅基流动 / 阿里百炼 / Groq / DeepSeek，配对后可同步给手机端。")
                    .font(.caption2)
                    .foregroundStyle(m3.onSurfaceVariant.opacity(0.8))
            }
        }

        M3Card("AI 自动调整表述与润色（LLM）") {
            Toggle("语音识别后自动 AI 去口水词、加标点并润色", isOn: $prefs.aiPolishEnabled)

            HStack(spacing: 6) {
                ForEach(OnlineAIServices.llmPresets) { preset in
                    let active = prefs.aiApiBaseURL == preset.baseURL
                    Button(preset.name) {
                        prefs.aiApiBaseURL = preset.baseURL
                        prefs.aiModel = preset.model
                    }
                    .font(.system(size: 11.5, weight: active ? .semibold : .regular))
                    .foregroundStyle(active ? m3.onPrimaryContainer : m3.onSurfaceVariant)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(active ? m3.primaryContainer : m3.surfaceContainerHigh))
                    .buttonStyle(.plain)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("默认风格").font(.system(size: 12)).foregroundStyle(m3.onSurfaceVariant).frame(width: 60, alignment: .leading)
                    Picker("", selection: $prefs.aiPolishStyle) {
                        ForEach(AIPolishStyle.allCases.filter { $0 != .raw }) { style in
                            Text(style.title).tag(style.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                HStack {
                    Text("接口地址").font(.system(size: 12)).foregroundStyle(m3.onSurfaceVariant).frame(width: 60, alignment: .leading)
                    TextField("https://api.deepseek.com/v1", text: $prefs.aiApiBaseURL)
                        .textFieldStyle(.roundedBorder)
                }
                HStack {
                    Text("API Key").font(.system(size: 12)).foregroundStyle(m3.onSurfaceVariant).frame(width: 60, alignment: .leading)
                    SecureField("sk-...", text: $prefs.aiApiKey)
                        .textFieldStyle(.roundedBorder)
                }
                HStack {
                    Text("模型名称").font(.system(size: 12)).foregroundStyle(m3.onSurfaceVariant).frame(width: 60, alignment: .leading)
                    TextField("deepseek-chat", text: $prefs.aiModel)
                        .textFieldStyle(.roundedBorder)
                }
            }

            HStack(spacing: 10) {
                Button(aiTesting ? "测试中..." : "测试 AI 润色") {
                    aiTesting = true
                    aiTestResult = ""
                    let sample = "嗯那个就是说我觉得咱们明天下午三点开个会吧，呃把那个方案再过一遍"
                    let style = AIPolishStyle(rawValue: prefs.aiPolishStyle) ?? .smooth
                    OnlineAIServices.polishText(sample, style: style) { result in
                        aiTesting = false
                        switch result {
                        case .success(let polished):
                            aiTestResult = "✅ 润色成功：\(polished)"
                        case .failure(let err):
                            aiTestResult = "❌ \(err.localizedDescription)"
                        }
                    }
                }
                .buttonStyle(M3TonalButtonStyle())
                .disabled(aiTesting)

                Button("打开 AI 改写 / 翻译浮窗") {
                    TextRewriteHUDController.shared.show()
                }
                .buttonStyle(M3FilledButtonStyle())

                if !aiTestResult.isEmpty {
                    Text(aiTestResult)
                        .font(.system(size: 11.5))
                        .foregroundStyle(aiTestResult.hasPrefix("✅") ? m3.primary : m3.error)
                        .lineLimit(2)
                }
            }
        }

        M3Card("本地离线语音兜底（Apple Speech）") {
            Picker("识别语言", selection: $prefs.voiceLocale) {
                Text("简体中文 (zh-CN)").tag("zh-CN")
                Text("繁體中文 (zh-TW)").tag("zh-TW")
                Text("English (en-US)").tag("en-US")
                Text("日本語 (ja-JP)").tag("ja-JP")
            }

            Toggle("优先强制本地离线识别（Apple 神经网络引擎）", isOn: $prefs.voiceOnDeviceOnly)
        }

        M3Card("截屏离线识字（Vision OCR）") {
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
            .buttonStyle(M3TonalButtonStyle())

            Text("说明：截屏 OCR 基于 macOS Vision 神经网络引擎完全本地离线运行，支持中英繁混排。")
                .font(.caption2)
                .foregroundStyle(m3.onSurfaceVariant.opacity(0.75))
        }
    }

    // MARK: - Tab 6: About ZIME

    @ViewBuilder
    private func aboutContent(m3: M3Palette) -> some View {
        let shortVer = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let buildVer = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"

        M3Card("ZIME · 多端协同输入法") {
            HStack(alignment: .center, spacing: 14) {
                if let iconImg = NSApp.applicationIconImage {
                    Image(nsImage: iconImg)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text("ZIME for macOS")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(m3.onSurface)
                        Text("v\(shortVer) (\(buildVer))")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(m3.primary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(m3.primaryContainer)
                            )
                    }
                    Text("基于 Rust zime-core + Rime 引擎与雾凇词库打造，与 Android 端共享 N 端无冲突同步协议（根服务器 / 跟随节点）、在线语音大模型与 AI 实时润色。")
                        .font(.system(size: 12))
                        .foregroundStyle(m3.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Text("隐私边界：核心拼音与候选打字完全本地离线运行；在线语音识别、AI 润色及 WebDAV / 局域网同步仅在你主动配置并开启时联网。")
                .font(.caption2)
                .foregroundStyle(m3.onSurfaceVariant.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }

        M3Card("运行环境与本机数据") {
            VStack(spacing: 8) {
                aboutInfoRow("共享核心", value: "Rust zime-core \(RustCoreInfo.version) + librime", m3: m3)
                aboutInfoRow("同步协议", value: "N 端独立快照 v2（\(prefs.syncDeviceRole.displayName)）", m3: m3)
                aboutInfoRow("本机节点 ID", value: prefs.syncDeviceId, m3: m3)
                aboutInfoRow("系统版本", value: ProcessInfo.processInfo.operatingSystemVersionString, m3: m3)
                aboutInfoRow("用户数据目录", value: userDataDir, m3: m3)
            }

            HStack(spacing: 8) {
                Button("在 Finder 中打开数据目录") {
                    NSWorkspace.shared.open(URL(fileURLWithPath: userDataDir))
                }
                .buttonStyle(M3TonalButtonStyle())

                Button("访问开源仓库 (GitHub)") {
                    if let url = URL(string: "https://github.com/chaliang1220/CyIME-Ziven") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(M3OutlinedButtonStyle())
            }
        }

        M3Card("开源协议与致谢（GNU GPLv3）") {
            VStack(alignment: .leading, spacing: 6) {
                aboutInfoRow("ZIME（本分支）", value: "GNU GPL-3.0", m3: m3)
                aboutInfoRow("CyIME / Xime（上游）", value: "GNU GPL-3.0", m3: m3)
                aboutInfoRow("Rime / librime", value: "BSD-3-Clause", m3: m3)
                aboutInfoRow("雾凇拼音 (rime-ice)", value: "GPL-3.0", m3: m3)
                aboutInfoRow("OpenCC", value: "Apache-2.0", m3: m3)
            }
        }
    }

    @ViewBuilder
    private func aboutInfoRow(_ label: String, value: String, m3: M3Palette) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(m3.onSurfaceVariant)
            Spacer()
            Text(value)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(m3.onSurface)
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
        }
    }

    private func generateSyncQRCode(url: String, code: String) -> NSImage? {
        var comps = URLComponents()
        comps.scheme = "zime"
        comps.host = "lan-sync"
        comps.queryItems = [
            URLQueryItem(name: "v", value: "1"),
            URLQueryItem(name: "url", value: url),
            URLQueryItem(name: "code", value: code),
        ]
        guard let payload = comps.string, let data = payload.data(using: .utf8) else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = data
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        let ctx = CIContext()
        guard let cgImage = ctx.createCGImage(scaled, from: scaled.extent) else { return nil }
        return NSImage(cgImage: cgImage, size: NSSize(width: scaled.extent.width, height: scaled.extent.height))
    }

    // MARK: - Actions

    private func toggleCellDict(_ id: String, enabled: Bool) {
        var list = prefs.enabledCellDictionaries
        if enabled {
            if !list.contains(id) { list.append(id) }
        } else {
            list.removeAll { $0 == id }
        }
        prefs.enabledCellDictionaries = list
        dictStatus = "已修改词库选择，点击「应用并重新部署」后生效"
    }

    private func applyCellDictsAndRedeploy() {
        do {
            try CellDictionaryManager.applyEnabledDictionaries(
                enabledIds: prefs.enabledCellDictionaries,
                sharedDataDir: AppPaths.sharedDataDir,
                userDataDir: userDataDir
            )
            dictStatus = "正在应用 \(prefs.enabledCellDictionaries.count) 套细胞词库并重新编译..."
            triggerRedeploy()
        } catch {
            dictStatus = "应用词库失败：\(error.localizedDescription)"
        }
    }

    private func importCustomCellDict() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.plainText, .yaml]
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let info = try CellDictionaryManager.importCustomDictionary(from: url, userDataDir: userDataDir)
                cellDicts = CellDictionaryManager.listAvailable(sharedDataDir: AppPaths.sharedDataDir, userDataDir: userDataDir)
                toggleCellDict(info.id, enabled: true)
                dictStatus = "已导入「\(info.name)」（\(info.entryCount) 词），请点击「应用并重新部署」生效"
            } catch {
                dictStatus = "导入词库失败：\(error.localizedDescription)"
            }
        }
    }

    private func deleteCustomCellDict(_ id: String) {
        CellDictionaryManager.deleteCustomDictionary(id: id, userDataDir: userDataDir)
        toggleCellDict(id, enabled: false)
        cellDicts = CellDictionaryManager.listAvailable(sharedDataDir: AppPaths.sharedDataDir, userDataDir: userDataDir)
        dictStatus = "已删除自定义词库，请点击「应用并重新部署」生效"
    }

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
        phrases.append(ZIMEBackupPhrase(Code: code, Text: text, Weight: 1))
        do {
            try CustomPhraseStore.save(phrases, userDataDir: userDataDir)
            newPhraseCode = ""
            newPhraseText = ""
            backupStatus = "已保存短语，重新部署后生效"
        } catch {
            backupStatus = "保存失败：\(error.localizedDescription)"
        }
    }

    private func deletePhrase(_ target: ZIMEBackupPhrase) {
        phrases.removeAll { $0.id == target.id }
        try? CustomPhraseStore.save(phrases, userDataDir: userDataDir)
        backupStatus = "已删除短语，重新部署后生效"
    }

    private func exportPortableJSON() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "zime-portable-backup.json"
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

    // MARK: - Tab: Input Statistics

    @ViewBuilder
    private func statsContent(m3: M3Palette) -> some View {
        let activeStats: TypingStatsRecord = {
            switch statsScope {
            case .merged: return statsManager.mergedStats
            case .macOnly: return statsManager.macStats
            case .phoneOnly: return statsManager.phoneStats
            }
        }()
        let today = TypingStatsRecord.dayIndex()
        let todayChars = activeStats.chars(on: today)
        let streakDays = activeStats.streak(today: today)
        let avgSpeed = activeStats.overallSpeed()
        let dailyData = activeStats.dailySeries(lastDays: 14, today: today)
        let maxDaily = max(dailyData.map(\.chars).max() ?? 0, 1)
        let maxHour = max(activeStats.hours.max() ?? 0, 1)
        let peakHourIndex = activeStats.hours.enumerated().max(by: { $0.element < $1.element })?.offset ?? 0
        let peakHourVal = activeStats.hours[peakHourIndex]

        // Top scope selector & sync pill
        HStack(spacing: 10) {
            Picker("", selection: $statsScope) {
                ForEach(StatsScope.allCases) { scope in
                    Text(scope.rawValue).tag(scope)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 230)

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(statsManager.hasPhoneStats ? Color.green : m3.outlineVariant)
                    .frame(width: 7, height: 7)
                Text(statsManager.hasPhoneStats ? "已合并移动端" : "仅本机统计")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(m3.onSurfaceVariant)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(m3.surfaceContainerHigh))
        }

        // 4 Hero KPI cards
        HStack(spacing: 10) {
            statKpiTile(
                title: "累计字数",
                value: formatStatCount(activeStats.totalChars),
                sub: statsScope == .merged && statsManager.hasPhoneStats
                    ? "Mac \(formatStatCount(statsManager.macStats.totalChars)) · 手机 \(formatStatCount(statsManager.phoneStats.totalChars))"
                    : "总按键 \(formatStatCount(activeStats.totalKeys))",
                m3: m3
            )
            statKpiTile(
                title: "今日输入",
                value: formatStatCount(todayChars),
                sub: "单日最高 \(formatStatCount(activeStats.bestDayChars)) 字",
                m3: m3
            )
            statKpiTile(
                title: "平均速度",
                value: avgSpeed.map { "\($0) 字/分" } ?? "—",
                sub: activeStats.bestSpeed > 0 ? "最快 \(activeStats.bestSpeed) 字/分" : "持续打字后统计",
                m3: m3
            )
            statKpiTile(
                title: "连续输入",
                value: "\(streakDays) 天",
                sub: formatEfficiencySummary(activeStats),
                m3: m3
            )
        }

        // 14-Day Trend Bar Chart
        M3Card("近 14 天输入字数趋势") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(dailyData, id: \.dayIndex) { item in
                        let isToday = item.dayIndex == today
                        let ratio = Double(item.chars) / Double(maxDaily)
                        VStack(spacing: 4) {
                            Text(item.chars > 0 ? formatCompactCount(item.chars) : "")
                                .font(.system(size: 9, weight: .medium, design: .rounded))
                                .foregroundStyle(isToday ? m3.primary : m3.onSurfaceVariant)
                                .lineLimit(1)
                                .frame(height: 12)

                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(m3.surfaceContainerHigh)
                                    .frame(height: 76)
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(isToday ? m3.primary : m3.primary.opacity(item.chars > 0 ? 0.55 : 0.08))
                                    .frame(height: max(item.chars > 0 ? 6 : 2, CGFloat(ratio) * 76))
                            }

                            Text(item.shortDate)
                                .font(.system(size: 9.5))
                                .foregroundStyle(isToday ? m3.onSurface : m3.onSurfaceVariant)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }

        // 24-Hour Frequency Distribution
        M3Card("24 小时输入频率分布") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(peakHourVal > 0
                         ? "最活跃时段：\(String(format: "%02d:00–%02d:00", peakHourIndex, (peakHourIndex + 1) % 24))（\(formatStatCount(peakHourVal)) 字）"
                         : "开始打字后将自动绘制各时段输入频率")
                        .font(.system(size: 12))
                        .foregroundStyle(m3.onSurfaceVariant)
                    Spacer()
                }

                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(0..<24, id: \.self) { hour in
                        let count = activeStats.hours[hour]
                        let ratio = Double(count) / Double(maxHour)
                        let isPeak = (hour == peakHourIndex && peakHourVal > 0)
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(isPeak ? m3.primary : m3.primary.opacity(count > 0 ? 0.45 : 0.10))
                                .frame(height: max(count > 0 ? 5 : 2, CGFloat(ratio) * 56))
                            Text(hour % 4 == 0 ? "\(hour)" : "")
                                .font(.system(size: 9))
                                .foregroundStyle(m3.onSurfaceVariant)
                                .frame(height: 11)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }

        // Input Source Breakdown & Sync Info
        M3Card("输入方式分布与跨端同步") {
            let totalSourceChars = max(activeStats.sources.reduce(0, +), 1)
            let nonZeroSources = TypingSource.allCases
                .map { ($0, activeStats.sources[$0.rawValue]) }
                .filter { $0.1 > 0 }
                .sorted { $0.1 > $1.1 }

            if nonZeroSources.isEmpty {
                Text("暂无分方式统计，正常输入后会自动记录全拼、双拼、英文、语音等来源占比。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(m3.onSurfaceVariant)
            } else {
                VStack(spacing: 8) {
                    ForEach(nonZeroSources, id: \.0.id) { source, count in
                        let pct = Double(count) / Double(totalSourceChars)
                        HStack(spacing: 10) {
                            Text(source.label)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(m3.onSurface)
                                .frame(width: 44, alignment: .leading)

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(m3.surfaceContainerHigh)
                                        .frame(height: 8)
                                    Capsule()
                                        .fill(m3.primary)
                                        .frame(width: max(8, geo.size.width * CGFloat(pct)), height: 8)
                                }
                                .frame(maxHeight: .infinity, alignment: .center)
                            }
                            .frame(height: 14)

                            Text("\(formatStatCount(count)) 字 (\(Int((pct * 100).rounded()))%)")
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(m3.onSurfaceVariant)
                                .frame(width: 116, alignment: .trailing)
                        }
                    }
                }
            }

            Divider().overlay(m3.outlineVariant.opacity(0.35)).padding(.vertical, 4)

            HStack {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 12))
                    .foregroundStyle(m3.primary)
                Text(statsManager.lastPhoneSyncText)
                    .font(.system(size: 12))
                    .foregroundStyle(m3.onSurfaceVariant)
                Spacer()
                Text("仅记录计数，不保存任何输入文本")
                    .font(.system(size: 11))
                    .foregroundStyle(m3.onSurfaceVariant.opacity(0.75))
            }
        }
    }

    @ViewBuilder
    private func statKpiTile(title: String, value: String, sub: String, m3: M3Palette) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(m3.onSurfaceVariant)
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(m3.onSurface)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub)
                .font(.system(size: 10.5))
                .foregroundStyle(m3.onSurfaceVariant.opacity(0.85))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(m3.surfaceContainer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(m3.outlineVariant.opacity(0.35), lineWidth: 1)
        )
    }

    private func formatStatCount(_ n: Int64) -> String {
        if n >= 100_000 {
            return String(format: "%.1f万", Double(n) / 10_000.0)
        }
        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        return fmt.string(from: NSNumber(value: n)) ?? "\(n)"
    }

    private func formatCompactCount(_ n: Int64) -> String {
        if n >= 10_000 { return String(format: "%.1fw", Double(n) / 10_000.0) }
        if n >= 1_000 { return String(format: "%.1fk", Double(n) / 1_000.0) }
        return "\(n)"
    }

    private func formatEfficiencySummary(_ stats: TypingStatsRecord) -> String {
        if let first = stats.firstPickRate() {
            return "首选率 \(Int((first * 100).rounded()))%"
        }
        if let del = stats.deleteRate() {
            return "退格率 \(Int((del * 100).rounded()))%"
        }
        let mins = stats.typingMs / 60_000
        return mins > 0 ? "累计输入 \(mins) 分钟" : "统计持续累计中"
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
                NotificationCenter.default.post(name: .zimeOptionsDidChange, object: nil)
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
        win.title = "ZIME 偏好设置"
        win.styleMask = [.titled, .closable, .miniaturizable]
        win.center()
        win.isReleasedWhenClosed = false
        window = win

        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
