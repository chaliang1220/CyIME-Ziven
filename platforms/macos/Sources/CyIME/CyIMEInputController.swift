import Cocoa
import InputMethodKit
import CyIMECore

@objc(CyIMEInputController)
public final class CyIMEInputController: IMKInputController {
    private var sessionId: UInt = 0
    private var shiftPressedAlone = false
    private var schemaObserver: NSObjectProtocol?
    private var optionsObserver: NSObjectProtocol?
    private var retainedMenu: NSMenu?

    override public init!(server: IMKServer!, delegate: Any!, client inputClient: Any!) {
        super.init(server: server, delegate: delegate, client: inputClient)
        schemaObserver = NotificationCenter.default.addObserver(
            forName: .cyimeSchemaDidChange,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self, let schemaId = note.object as? String else { return }
            self.ensureActiveSession()
            _ = RimeEngine.shared.selectSchema(sessionId: self.sessionId, schemaId: schemaId)
            self.applyRuntimeOptions()
        }
        optionsObserver = NotificationCenter.default.addObserver(
            forName: .cyimeOptionsDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.ensureActiveSession()
            self?.applyRuntimeOptions()
        }
    }

    deinit {
        if let obs = schemaObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        if let obs = optionsObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        if sessionId != 0 {
            RimeEngine.shared.destroySession(sessionId)
            sessionId = 0
        }
    }

    private func ensureActiveSession() {
        let prev = sessionId
        sessionId = RimeEngine.shared.ensureSession(sessionId)
        if prev == 0 && sessionId != 0 {
            let saved = CyIMEPreferences.shared.activeSchemaId
            if !saved.isEmpty {
                _ = RimeEngine.shared.selectSchema(sessionId: sessionId, schemaId: saved)
            }
            applyRuntimeOptions()
        }
    }

    private func applyRuntimeOptions() {
        guard sessionId != 0 else { return }
        let prefs = CyIMEPreferences.shared
        RimeEngine.shared.setOption(sessionId: sessionId, name: "traditionalize", value: prefs.traditionalOutput)
        RimeEngine.shared.setOption(sessionId: sessionId, name: "ascii_punct", value: !prefs.chinesePunctuation)
    }

    override public func activateServer(_ sender: Any!) {
        super.activateServer(sender)
        ensureActiveSession()
        CandidateWindowController.shared.onSelectCandidate = { [weak self] index in
            guard let self, let client = self.client() else { return }
            self.ensureActiveSession()
            if RimeEngine.shared.selectCandidateOnCurrentPage(sessionId: self.sessionId, index: index) {
                self.syncStateToClient(client)
            }
        }
        CandidateWindowController.shared.onChangePage = { [weak self] backward in
            guard let self, let client = self.client() else { return }
            self.ensureActiveSession()
            if RimeEngine.shared.changePage(sessionId: self.sessionId, backward: backward) {
                self.syncStateToClient(client)
            }
        }
    }

    override public func deactivateServer(_ sender: Any!) {
        CandidateWindowController.shared.hide()
        super.deactivateServer(sender)
    }

    override public func commitComposition(_ sender: Any!) {
        guard sessionId != 0, let client = sender as? IMKTextInput ?? self.client() else {
            CandidateWindowController.shared.hide()
            return
        }
        if RimeEngine.shared.commitComposition(sessionId: sessionId),
           let committed = RimeEngine.shared.consumeCommitText(sessionId: sessionId),
           !committed.isEmpty {
            client.insertText(committed, replacementRange: NSRange(location: NSNotFound, length: 0))
        }
        RimeEngine.shared.clearComposition(sessionId: sessionId)
        client.setMarkedText("", selectionRange: NSRange(location: 0, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
        CandidateWindowController.shared.hide()
    }

    override public func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event, let client = sender as? IMKTextInput else { return false }

        if event.type == .flagsChanged {
            return handleFlagsChanged(event, client: client)
        }

        guard event.type == .keyDown else { return false }

        // Any key pressed while Shift is held cancels pure Shift-tap toggle
        shiftPressedAlone = false

        let flags = event.modifierFlags
        // Never intercept Command shortcuts (Cmd+C/V/Space/Tab, etc.)
        if flags.contains(.command) {
            return false
        }

        ensureActiveSession()
        guard sessionId != 0 else { return false }

        guard let keyCode = RimeKeyCodeMap.rimeKeyCode(
            macKeyCode: event.keyCode,
            characters: event.characters,
            charactersIgnoringModifiers: event.charactersIgnoringModifiers
        ) else {
            return false
        }

        let mask = RimeKeyCodeMap.rimeModifierMask(
            shift: flags.contains(.shift),
            capsLock: flags.contains(.capsLock),
            control: flags.contains(.control),
            option: flags.contains(.option),
            command: flags.contains(.command)
        )

        // When in ASCII mode and not composing, pass regular keys straight through
        // (still allow F4 / Ctrl+` to open Rime schema switcher)
        let isSwitcherHotkey = (keyCode == RimeKeyCodeMap.XK_F4) ||
            (flags.contains(.control) && keyCode == Int32(Character("`").asciiValue!))
        if !isSwitcherHotkey,
           let st = RimeEngine.shared.status(sessionId: sessionId),
           st.isAsciiMode && !st.isComposing {
            return false
        }

        let handled = RimeEngine.shared.processKey(sessionId: sessionId, keyCode: keyCode, mask: mask)
        syncStateToClient(client)
        return handled
    }

    private func handleFlagsChanged(_ event: NSEvent, client: IMKTextInput) -> Bool {
        guard CyIMEPreferences.shared.shiftToggleAscii else { return false }

        let relevantFlags = event.modifierFlags.intersection([.shift, .control, .option, .command])
        let isShiftKey = (event.keyCode == 56 || event.keyCode == 60) // Left or Right Shift

        if isShiftKey && relevantFlags == [.shift] {
            shiftPressedAlone = true
            return false
        }

        if isShiftKey && relevantFlags.isEmpty && shiftPressedAlone {
            shiftPressedAlone = false
            ensureActiveSession()
            guard sessionId != 0 else { return false }

            // Commit any ongoing preedit before switching mode
            if let ctx = RimeEngine.shared.context(sessionId: sessionId), !ctx.isEmpty {
                if RimeEngine.shared.commitComposition(sessionId: sessionId),
                   let committed = RimeEngine.shared.consumeCommitText(sessionId: sessionId),
                   !committed.isEmpty {
                    client.insertText(committed, replacementRange: NSRange(location: NSNotFound, length: 0))
                }
                RimeEngine.shared.clearComposition(sessionId: sessionId)
                client.setMarkedText("", selectionRange: NSRange(location: 0, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
                CandidateWindowController.shared.hide()
            }

            let currentlyAscii = RimeEngine.shared.getOption(sessionId: sessionId, name: "ascii_mode")
            let nextAscii = !currentlyAscii
            RimeEngine.shared.setOption(sessionId: sessionId, name: "ascii_mode", value: nextAscii)

            let caretRect = queryCaretRect(client: client)
            ModeToastController.shared.show(text: nextAscii ? "英" : "中", near: caretRect)
            return true
        }

        shiftPressedAlone = false
        return false
    }

    private func syncStateToClient(_ client: IMKTextInput) {
        if let committed = RimeEngine.shared.consumeCommitText(sessionId: sessionId), !committed.isEmpty {
            client.insertText(committed, replacementRange: NSRange(location: NSNotFound, length: 0))
        }

        let status = RimeEngine.shared.status(sessionId: sessionId)
        if let ctx = RimeEngine.shared.context(sessionId: sessionId), !ctx.isEmpty {
            if CyIMEPreferences.shared.preeditPosition == .inline {
                let displayPreedit = ctx.preedit
                let attrs: [NSAttributedString.Key: Any] = [
                    .underlineStyle: NSUnderlineStyle.single.rawValue
                ]
                let attrStr = NSAttributedString(string: displayPreedit, attributes: attrs)
                let cursorUtf16 = utf16Offset(in: displayPreedit, utf8ByteOffset: ctx.cursorPos)
                client.setMarkedText(
                    attrStr,
                    selectionRange: NSRange(location: cursorUtf16, length: 0),
                    replacementRange: NSRange(location: NSNotFound, length: 0)
                )
            } else {
                client.setMarkedText(
                    "",
                    selectionRange: NSRange(location: 0, length: 0),
                    replacementRange: NSRange(location: NSNotFound, length: 0)
                )
            }
            let caretRect = queryCaretRect(client: client)
            CandidateWindowController.shared.update(
                context: ctx,
                caretRect: caretRect,
                schemaName: status?.schemaName ?? ""
            )
        } else {
            client.setMarkedText(
                "",
                selectionRange: NSRange(location: 0, length: 0),
                replacementRange: NSRange(location: NSNotFound, length: 0)
            )
            CandidateWindowController.shared.hide()
        }
    }

    private func queryCaretRect(client: IMKTextInput) -> NSRect {
        var rect = NSRect.zero
        _ = client.attributes(forCharacterIndex: 0, lineHeightRectangle: &rect)
        if rect == .zero {
            let mouse = NSEvent.mouseLocation
            return NSRect(x: mouse.x, y: mouse.y, width: 1, height: 20)
        }
        return rect
    }

    private func utf16Offset(in string: String, utf8ByteOffset: Int) -> Int {
        let clamped = max(0, min(utf8ByteOffset, string.utf8.count))
        let utf8Index = string.utf8.index(string.utf8.startIndex, offsetBy: clamped)
        let charIndex = utf8Index.samePosition(in: string) ?? string.endIndex
        return string.utf16.distance(from: string.startIndex, to: charIndex)
    }

    // MARK: - Input Source Menu

    override public func showPreferences(_ sender: Any!) {
        SettingsWindowController.shared.show(userDataDir: AppPaths.userDataDir)
    }

    override public func menu() -> NSMenu! {
        let menu = NSMenu(title: "CyIME")

        let isReady = RimeEngine.shared.isReady
        let isAscii = (isReady && sessionId != 0) ? RimeEngine.shared.getOption(sessionId: sessionId, name: "ascii_mode") : false

        menu.addItem(withTitle: isAscii ? "切换到中文模式" : "切换到英文模式", action: #selector(toggleAsciiModeAction(_:)), keyEquivalent: "")
        menu.addItem(withTitle: CyIMEPreferences.shared.traditionalOutput ? "繁体输出：开" : "繁体输出：关", action: #selector(toggleTraditionalAction(_:)), keyEquivalent: "")
        menu.addItem(withTitle: CyIMEPreferences.shared.chinesePunctuation ? "中文标点：开" : "中文标点：关", action: #selector(togglePunctAction(_:)), keyEquivalent: "")

        let schemas = RimeEngine.shared.cachedSchemas
        let currentSchemaId = CyIMEPreferences.shared.activeSchemaId
        if !schemas.isEmpty {
            menu.addItem(.separator())
            for schema in schemas {
                let item = menu.addItem(withTitle: schema.name, action: #selector(selectSchemaAction(_:)), keyEquivalent: "")
                item.representedObject = schema.id
                item.state = (schema.id == currentSchemaId) ? .on : .off
            }
        }

        menu.addItem(.separator())
        menu.addItem(withTitle: "离线语音输入...", action: #selector(startVoiceInputAction(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "实时字幕浮窗", action: #selector(toggleLiveCaptionAction(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "截屏识字 (OCR)", action: #selector(triggerScreenOCRAction(_:)), keyEquivalent: "")

        menu.addItem(.separator())
        menu.addItem(withTitle: "偏好设置...", action: #selector(showPreferences(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "重新部署 Rime", action: #selector(redeployAction(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "打开用户配置目录", action: #selector(openUserDirAction(_:)), keyEquivalent: "")

        self.retainedMenu = menu
        NSLog("[CyIME] menu() returning %d items", menu.items.count)
        return menu
    }

    @objc public func toggleAsciiModeAction(_ sender: Any!) {
        ensureActiveSession()
        guard sessionId != 0 else { return }
        let cur = RimeEngine.shared.getOption(sessionId: sessionId, name: "ascii_mode")
        RimeEngine.shared.setOption(sessionId: sessionId, name: "ascii_mode", value: !cur)
    }

    @objc public func toggleTraditionalAction(_ sender: Any!) {
        CyIMEPreferences.shared.traditionalOutput.toggle()
        NotificationCenter.default.post(name: .cyimeOptionsDidChange, object: nil)
    }

    @objc public func togglePunctAction(_ sender: Any!) {
        CyIMEPreferences.shared.chinesePunctuation.toggle()
        NotificationCenter.default.post(name: .cyimeOptionsDidChange, object: nil)
    }

    @objc public func selectSchemaAction(_ sender: Any!) {
        let menuItem: NSMenuItem? = (sender as? NSDictionary)?[kIMKCommandMenuItemName] as? NSMenuItem
            ?? sender as? NSMenuItem
        guard let schemaId = menuItem?.representedObject as? String else { return }
        ensureActiveSession()
        CyIMEPreferences.shared.activeSchemaId = schemaId
        _ = RimeEngine.shared.selectSchema(sessionId: sessionId, schemaId: schemaId)
    }

    @objc public func redeployAction(_ sender: Any!) {
        RimeEngine.shared.redeploy()
    }

    @objc public func openUserDirAction(_ sender: Any!) {
        NSWorkspace.shared.open(URL(fileURLWithPath: AppPaths.userDataDir))
    }

    @objc public func startVoiceInputAction(_ sender: Any!) {
        VoiceHUDController.shared.onCommitText = { [weak self] text in
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            if let client = self?.client() {
                client.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
            }
        }
        VoiceHUDController.shared.showAndStartListening()
    }

    @objc public func toggleLiveCaptionAction(_ sender: Any!) {
        LiveCaptionWindowController.shared.toggle()
    }

    @objc public func triggerScreenOCRAction(_ sender: Any!) {
        let activeClient = self.client()
        ScreenOCRService.captureInteractiveAndRecognize { result in
            switch result {
            case .success(let text):
                let prefs = CyIMEPreferences.shared
                if prefs.ocrCopyToClipboard {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
                if prefs.ocrAutoInsert, let client = activeClient {
                    client.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
                }
                let mouse = NSEvent.mouseLocation
                ModeToastController.shared.show(text: "OCR", near: NSRect(x: mouse.x, y: mouse.y, width: 1, height: 20))
            case .failure(let err):
                if case ScreenOCRError.cancelled = err { return }
                NSLog("[CyIME OCR] \(err.localizedDescription)")
            }
        }
    }
}
