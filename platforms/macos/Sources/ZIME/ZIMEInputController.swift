import Cocoa
import Carbon.HIToolbox
import InputMethodKit
import os
import ZIMECore

private let zimeLog = Logger(subsystem: "com.ziven.inputmethod.ZIME", category: "Controller")

@objc(ZIMEInputController)
public final class ZIMEInputController: IMKInputController {
    private let preedit = ClientPreedit()
    private var sessionId: UInt = 0
    private var shiftPressedAlone = false
    private var voiceHoldWorkItem: DispatchWorkItem?
    private var voiceHoldActive = false
    private var schemaObserver: NSObjectProtocol?
    private var optionsObserver: NSObjectProtocol?
    private var appSwitchObserver: NSObjectProtocol?
    private var appliedAppSwitchBundleId: String?
    private static var lastActivatedAppBundleId: String?
    private var retainedMenu: NSMenu?

    override public init!(server: IMKServer!, delegate: Any!, client inputClient: Any!) {
        super.init(server: server, delegate: delegate, client: inputClient)
        _ = VoiceMemory.live
        schemaObserver = NotificationCenter.default.addObserver(
            forName: .zimeSchemaDidChange,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self, let schemaId = note.object as? String else { return }
            self.ensureActiveSession()
            _ = RimeEngine.shared.selectSchema(sessionId: self.sessionId, schemaId: schemaId)
            self.applyRuntimeOptions()
        }
        optionsObserver = NotificationCenter.default.addObserver(
            forName: .zimeOptionsDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.ensureActiveSession()
            self?.applyRuntimeOptions()
        }
        appSwitchObserver = NotificationCenter.default.addObserver(
            forName: .zimeAppSwitchRulesDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.appliedAppSwitchBundleId = nil
            self.ensureActiveSession()
            self.applyAppAutoSwitchIfNeeded(client: self.client())
        }
    }

    deinit {
        if let obs = schemaObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        if let obs = optionsObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        if let obs = appSwitchObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        if sessionId != 0 {
            RimeEngine.shared.destroySession(sessionId)
            sessionId = 0
        }
    }

    private func ensureActiveSession() {
        let prev = sessionId
        let ensured = RimeEngine.shared.ensureSession(sessionId)
        guard ensured != 0 else {
            sessionId = 0
            return
        }
        let created = ensured != prev
        sessionId = ensured
        if created {
            appliedAppSwitchBundleId = nil
            let saved = ZIMEPreferences.shared.activeSchemaId
            if !saved.isEmpty {
                _ = RimeEngine.shared.selectSchema(sessionId: sessionId, schemaId: saved)
            }
            applyRuntimeOptions()
        }
    }

    private func resolvedClientBundleId(_ client: IMKTextInput?) -> String? {
        let candidates: [String?] = [
            client?.bundleIdentifier(),
            self.client()?.bundleIdentifier(),
            NSWorkspace.shared.frontmostApplication?.bundleIdentifier,
        ]
        for candidate in candidates {
            guard let raw = candidate?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !raw.isEmpty else { continue }
            return raw
        }
        return nil
    }

    private func applyAppAutoSwitchIfNeeded(client: IMKTextInput?) {
        let prefs = ZIMEPreferences.shared
        guard prefs.appSwitchEnabled else {
            if appliedAppSwitchBundleId != nil {
                appliedAppSwitchBundleId = nil
                Self.lastActivatedAppBundleId = nil
            }
            return
        }
        guard let bundleId = resolvedClientBundleId(client) else { return }
        if appliedAppSwitchBundleId == bundleId && Self.lastActivatedAppBundleId == bundleId {
            return
        }
        guard sessionId != 0, RimeEngine.shared.status(sessionId: sessionId) != nil else {
            return
        }
        appliedAppSwitchBundleId = bundleId
        Self.lastActivatedAppBundleId = bundleId
        guard let mode = prefs.appSwitchMode(forBundleId: bundleId) else { return }
        let desiredAscii = mode.isAsciiMode
        let currentAscii = RimeEngine.shared.getOption(sessionId: sessionId, name: "ascii_mode")
        guard currentAscii != desiredAscii else { return }
        RimeEngine.shared.setOption(sessionId: sessionId, name: "ascii_mode", value: desiredAscii)
        zimeLog.notice("appSwitch bundle=\(bundleId, privacy: .public) ascii=\(desiredAscii, privacy: .public)")
    }

    private func applyRuntimeOptions() {
        guard sessionId != 0 else { return }
        let prefs = ZIMEPreferences.shared
        RimeEngine.shared.setOption(sessionId: sessionId, name: "traditionalize", value: prefs.traditionalOutput)
        RimeEngine.shared.setOption(sessionId: sessionId, name: "ascii_punct", value: !prefs.chinesePunctuation)
        RimeEngine.shared.setOption(sessionId: sessionId, name: "_zime_datetime_off", value: !prefs.datetimeCandidates)
        RimeEngine.shared.setOption(sessionId: sessionId, name: "_zime_calc_off", value: !prefs.calculator)
        RimeEngine.shared.setOption(sessionId: sessionId, name: "_zime_cn_en_spacer_off", value: !prefs.cnEnAutoSpace)
    }

    override public func recognizedEvents(_ sender: Any!) -> Int {
        let mask: NSEvent.EventTypeMask = [.keyDown, .flagsChanged]
        return Int(mask.rawValue)
    }

    override public func activateServer(_ sender: Any!) {
        super.activateServer(sender)
        ensureActiveSession()
        applyAppAutoSwitchIfNeeded(client: (sender as? IMKTextInput) ?? self.client())
        zimeLog.notice("activateServer ready=\(RimeEngine.shared.isReady, privacy: .public) session=\(self.sessionId, privacy: .public)")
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
        cancelVoiceHoldTimer()
        finishVoiceHold()
        TypingStatsManager.shared.flush()
        CandidateWindowController.shared.hide()
        super.deactivateServer(sender)
        if preedit.mode == .floating {
            if let client = sender as? IMKTextInput ?? self.client() {
                cancelPreedit(client)
            }
            if sessionId != 0 { RimeEngine.shared.clearComposition(sessionId: sessionId) }
        }
    }

    override public func commitComposition(_ sender: Any!) {
        guard sessionId != 0, let client = sender as? IMKTextInput ?? self.client() else {
            CandidateWindowController.shared.hide()
            return
        }
        let schemaId = RimeEngine.shared.status(sessionId: sessionId)?.schemaId ?? ""
        if RimeEngine.shared.commitComposition(sessionId: sessionId),
           let committed = RimeEngine.shared.consumeCommitText(sessionId: sessionId),
           !committed.isEmpty {
            preedit.commit(committed) { client.insertText($0, replacementRange: $1) }
            TypingStatsManager.shared.recordCommit(text: committed, source: TypingSource.fromRimeSchema(schemaId))
        }
        RimeEngine.shared.clearComposition(sessionId: sessionId)
        cancelPreedit(client)
        CandidateWindowController.shared.hide()
    }

    override public func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event else { return false }
        guard let client = (sender as? IMKTextInput) ?? self.client() else {
            zimeLog.error("handle: nil client (sender type=\(String(describing: type(of: sender)), privacy: .public))")
            return false
        }

        if event.type == .flagsChanged {
            return handleFlagsChanged(event, client: client)
        }

        guard event.type == .keyDown else { return false }

        // Esc 键随时立即中断正在进行的语音录音、在线识别或 AI 润色
        let voice = VoiceInputService.shared
        if event.keyCode == 53 && (voice.isStarting || voice.isListening || voice.isProcessing || voice.polishPromptActive) {
            cancelVoiceHoldTimer()
            voiceHoldActive = false
            VoiceHUDController.shared.hide()
            return true
        }

        // 用户继续打字时立即收起「秒上屏后的润色询问条」，完全不打扰正常输入
        if VoiceInputService.shared.polishPromptActive {
            VoiceHUDController.shared.dismissPolishPromptIfActive()
        }

        // Any key pressed while Shift/VoiceHold is held cancels pure tap/hold trigger
        shiftPressedAlone = false
        cancelVoiceHoldTimer()

        let flags = event.modifierFlags
        // Never intercept Command shortcuts (Cmd+C/V/Space/Tab, etc.)
        if flags.contains(.command) {
            return false
        }

        ensureActiveSession()
        guard sessionId != 0 else {
            zimeLog.error("handle: sessionId==0 ready=\(RimeEngine.shared.isReady, privacy: .public)")
            return false
        }
        applyAppAutoSwitchIfNeeded(client: client)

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
        let isDeleteKey = (event.keyCode == 51 || event.keyCode == 117)
        let keyId = TypingKeyId.from(
            macKeyCode: event.keyCode,
            charactersIgnoringModifiers: event.charactersIgnoringModifiers,
            isDelete: isDeleteKey
        )
        let isSwitcherHotkey = (keyCode == RimeKeyCodeMap.XK_F4) ||
            (flags.contains(.control) && keyCode == Int32(Character("`").asciiValue!))
        if !isSwitcherHotkey,
           !flags.contains(.control),
           !flags.contains(.option),
           handlePairedSymbolKeyIfNeeded(event: event, client: client, keyId: keyId, isDeleteKey: isDeleteKey) {
            return true
        }
        if !isSwitcherHotkey,
           let st = RimeEngine.shared.status(sessionId: sessionId),
           st.isAsciiMode && !st.isComposing {
            if !flags.contains(.control) && !flags.contains(.option) {
                if isDeleteKey {
                    TypingStatsManager.shared.recordKeyDown(isDelete: true, keyId: keyId)
                } else if let chars = event.characters, TypingStatsRecord.countVisibleChars(chars) > 0 {
                    TypingStatsManager.shared.recordKeyDown(isDelete: false, keyId: keyId)
                    TypingStatsManager.shared.recordCommit(text: chars, source: .english)
                }
            }
            zimeLog.notice("handle: pass-through asciiMode=true schema=\(st.schemaId, privacy: .public)")
            return false
        }

        let preCtx = RimeEngine.shared.context(sessionId: sessionId)
        if !flags.contains(.control) && !flags.contains(.option) {
            TypingStatsManager.shared.recordKeyDown(isDelete: isDeleteKey, keyId: keyId)
        }
        let handled = RimeEngine.shared.processKey(sessionId: sessionId, keyCode: keyCode, mask: mask)
        let ctx = RimeEngine.shared.context(sessionId: sessionId)
        zimeLog.notice("handle: macKey=\(event.keyCode, privacy: .public) handled=\(handled, privacy: .public) cands=\(ctx?.candidates.count ?? 0, privacy: .public)")
        let pickedFirst: Bool? = {
            guard let pre = preCtx, !pre.candidates.isEmpty else { return nil }
            if event.keyCode == 49 { // Space selects highlighted candidate
                return pre.highlightedIndex == 0
            }
            if let ch = event.charactersIgnoringModifiers?.first, ch >= "1" && ch <= "9" {
                return ch == "1"
            }
            return nil
        }()
        syncStateToClient(client, isFirstPick: pickedFirst)
        // Suppress fallback typing only when the engine actually advanced composition.
        let advanced = preedit.mode == .floating && ctx != preCtx && ctx?.isEmpty == false
        return handled || advanced
    }


    // MARK: - Paired Symbols

    private func handlePairedSymbolKeyIfNeeded(
        event: NSEvent,
        client: IMKTextInput,
        keyId: String?,
        isDeleteKey: Bool
    ) -> Bool {
        let prefs = ZIMEPreferences.shared
        guard prefs.pairedSymbols else { return false }
        guard let status = RimeEngine.shared.status(sessionId: sessionId) else { return false }
        if let ctx = RimeEngine.shared.context(sessionId: sessionId), !ctx.isEmpty {
            return false
        }
        if isDeleteKey {
            guard event.keyCode == 51, deleteEmptyPairedSymbolIfNeeded(client: client) else {
                return false
            }
            TypingStatsManager.shared.recordKeyDown(isDelete: true, keyId: keyId)
            return true
        }
        guard let chars = event.characters, chars.count == 1 else { return false }
        let literal = String(chars)
        let useChinesePunctuation = !status.isAsciiMode && prefs.chinesePunctuation
        guard let key = PairedSymbols.key(for: literal, chinesePunctuation: useChinesePunctuation) else {
            return false
        }
        TypingStatsManager.shared.recordKeyDown(isDelete: false, keyId: keyId)
        let source: TypingSource = status.isAsciiMode
            ? .english
            : TypingSource.fromRimeSchema(status.schemaId)
        let selection = client.selectedRange()
        let caret: Int? = (selection.location != NSNotFound && selection.length == 0)
            ? selection.location
            : nil
        let openLength = (key.pair.open as NSString).length
        let closeLength = (key.pair.close as NSString).length

        if key.isOpening {
            let text = key.pair.open + key.pair.close
            client.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
            _ = moveCaret(
                client: client,
                absolute: caret.map { $0 + openLength },
                delta: openLength,
                arrowLeft: closeLength,
                arrowRight: 0
            )
            TypingStatsManager.shared.recordCommit(text: text, source: source)
            return true
        }

        let close = key.pair.close
        if let caret = caret,
           let after = textAfterCaret(client: client, caret: caret, length: closeLength),
           after == close {
            let moved = moveCaret(
                client: client,
                absolute: caret + closeLength,
                delta: closeLength,
                arrowLeft: 0,
                arrowRight: closeLength
            )
            if moved { return true }
        }
        client.insertText(close, replacementRange: NSRange(location: NSNotFound, length: 0))
        TypingStatsManager.shared.recordCommit(text: close, source: source)
        return true
    }

    private func deleteEmptyPairedSymbolIfNeeded(client: IMKTextInput) -> Bool {
        let selection = client.selectedRange()
        guard selection.location != NSNotFound,
              selection.length == 0,
              selection.location > 0 else { return false }
        guard let before = textBeforeCaret(client: client, caret: selection.location, length: 1),
              let after = textAfterCaret(client: client, caret: selection.location, length: 1),
              PairedSymbols.isEmptyPairAround(before: before, after: after) else { return false }
        client.insertText(
            "",
            replacementRange: NSRange(location: selection.location - 1, length: 2)
        )
        return true
    }

    private func textAfterCaret(client: IMKTextInput, caret: Int, length: Int) -> String? {
        guard caret >= 0, length > 0 else { return nil }
        let docLength = client.length()
        if docLength != NSNotFound, caret + length > docLength { return nil }
        let range = NSRange(location: caret, length: length)
        return client.attributedSubstring(from: range)?.string
    }

    private func textBeforeCaret(client: IMKTextInput, caret: Int, length: Int) -> String? {
        guard caret >= length, length > 0 else { return nil }
        let range = NSRange(location: caret - length, length: length)
        return client.attributedSubstring(from: range)?.string
    }

    @discardableResult
    private func moveCaret(
        client: IMKTextInput,
        absolute: Int?,
        delta: Int,
        arrowLeft: Int,
        arrowRight: Int
    ) -> Bool {
        if let absolute = absolute,
           setSelectedRangeViaSelector(client: client, range: NSRange(location: absolute, length: 0)) {
            return true
        }
        if setSelectedRangeViaAccessibility(absolute: absolute, delta: delta) {
            return true
        }
        guard arrowLeft > 0 || arrowRight > 0 else { return false }
        for _ in 0..<arrowLeft {
            sendArrowKey(keyCode: 123)
        }
        for _ in 0..<arrowRight {
            sendArrowKey(keyCode: 124)
        }
        return true
    }

    private func setSelectedRangeViaSelector(client: IMKTextInput, range: NSRange) -> Bool {
        let selector = NSSelectorFromString("setSelectedRange:")
        guard let object = client as? NSObject, object.responds(to: selector) else { return false }
        typealias SetRangeIMP = @convention(c) (NSObject, Selector, NSRange) -> Void
        guard let imp = object.method(for: selector) else { return false }
        let fn = unsafeBitCast(imp, to: SetRangeIMP.self)
        fn(object, selector, range)
        return true
    }

    private func setSelectedRangeViaAccessibility(absolute: Int?, delta: Int) -> Bool {
        guard AXIsProcessTrusted(),
              let app = NSWorkspace.shared.frontmostApplication else { return false }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            appElement,
            kAXFocusedUIElementAttribute as CFString,
            &focusedRef
        ) == .success, let focusedRef else { return false }
        let element = focusedRef as! AXUIElement
        var target = absolute
        if target == nil {
            var rangeRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(
                element,
                kAXSelectedTextRangeAttribute as CFString,
                &rangeRef
            ) == .success, let rangeRef, CFGetTypeID(rangeRef) == AXValueGetTypeID() else {
                return false
            }
            var current = CFRange()
            guard AXValueGetValue(rangeRef as! AXValue, .cfRange, &current),
                  current.length == 0 else { return false }
            target = current.location + delta
        }
        guard let location = target, location >= 0 else { return false }
        var newRange = CFRange(location: location, length: 0)
        guard let value = AXValueCreate(.cfRange, &newRange) else { return false }
        return AXUIElementSetAttributeValue(
            element,
            kAXSelectedTextRangeAttribute as CFString,
            value
        ) == .success
    }

    private func sendArrowKey(keyCode: CGKeyCode) {
        CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true)?.post(tap: .cghidEventTap)
        CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false)?.post(tap: .cghidEventTap)
    }

    private func cancelVoiceHoldTimer() {
        voiceHoldWorkItem?.cancel()
        voiceHoldWorkItem = nil
    }

    private func finishVoiceHold() {
        guard voiceHoldActive else { return }
        voiceHoldActive = false
        if VoiceInputService.shared.isStarting {
            VoiceHUDController.shared.hide()
        } else {
            VoiceInputService.shared.stopListening()
        }
    }

    private func handleVoiceHoldFlagsChanged(_ event: NSEvent, client: IMKTextInput) -> Bool {
        let holdKey = ZIMEPreferences.shared.voiceHoldKey
        guard let targetKeyCode = holdKey.macKeyCode else { return false }

        let relevantFlags = event.modifierFlags.intersection([.shift, .control, .option, .command, .function])
        let isTargetKey = (event.keyCode == targetKeyCode)

        let expectedFlag: NSEvent.ModifierFlags = {
            switch holdKey {
            case .rightOption, .leftOption: return .option
            case .rightCommand: return .command
            case .fn: return .function
            case .off: return []
            }
        }()

        // Check release first because the other key of the same modifier can keep its flag set.
        if voiceHoldActive && (!relevantFlags.contains(expectedFlag) || isTargetKey) {
            finishVoiceHold()
            return true
        }

        // Target key pressed alone -> start 0.28s hold timer
        if isTargetKey && relevantFlags == expectedFlag {
            cancelVoiceHoldTimer()
            let item = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.voiceHoldWorkItem = nil
                self.voiceHoldActive = true
                VoiceHUDController.shared.onCommitText = { [weak self] text in
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    if let activeClient = self?.client() ?? (client as IMKTextInput?) {
                        activeClient.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
                        self?.observeVoice(text, client: activeClient)
                        TypingStatsManager.shared.recordCommit(text: text, source: .voice)
                    }
                }
                VoiceHUDController.shared.onReplaceCommittedText = { [weak self] oldText, newText in
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(newText, forType: .string)
                    guard let activeClient = self?.client() ?? (client as IMKTextInput?) else { return }
                    let oldLen = (oldText as NSString).length
                    let sel = activeClient.selectedRange()
                    if sel.location != NSNotFound && sel.location >= oldLen {
                        let range = NSRange(location: sel.location - oldLen, length: oldLen)
                        activeClient.insertText(newText, replacementRange: range)
                    } else {
                        // 某些不支持 selectedRange 的应用：发退格删掉旧字再插入润色文本
                        let charCount = oldText.count
                        if let src = CGEventSource(stateID: .hidSystemState) {
                            for _ in 0..<charCount {
                                CGEvent(keyboardEventSource: src, virtualKey: 51, keyDown: true)?.post(tap: .cghidEventTap)
                                CGEvent(keyboardEventSource: src, virtualKey: 51, keyDown: false)?.post(tap: .cghidEventTap)
                            }
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                            activeClient.insertText(newText, replacementRange: NSRange(location: NSNotFound, length: 0))
                        }
                    }
                }
                VoiceHUDController.shared.showAndStartListening(
                    autoCommitOnFinish: ZIMEPreferences.shared.voiceHoldAutoCommit,
                    waitForRelease: true
                )
            }
            voiceHoldWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28, execute: item)
            return false
        }

        cancelVoiceHoldTimer()
        return false
    }

    private func handleFlagsChanged(_ event: NSEvent, client: IMKTextInput) -> Bool {
        if handleVoiceHoldFlagsChanged(event, client: client) {
            return true
        }
        guard ZIMEPreferences.shared.shiftToggleAscii else { return false }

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
                let schemaId = RimeEngine.shared.status(sessionId: sessionId)?.schemaId ?? ""
                if RimeEngine.shared.commitComposition(sessionId: sessionId),
                   let committed = RimeEngine.shared.consumeCommitText(sessionId: sessionId),
                   !committed.isEmpty {
                    preedit.commit(committed) { client.insertText($0, replacementRange: $1) }
                    TypingStatsManager.shared.recordCommit(text: committed, source: TypingSource.fromRimeSchema(schemaId))
                }
                RimeEngine.shared.clearComposition(sessionId: sessionId)
                cancelPreedit(client)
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

    private func cancelPreedit(_ client: IMKTextInput) {
        preedit.cancel { client.setMarkedText($0, selectionRange: $1, replacementRange: $2) }
    }

    private func syncStateToClient(_ client: IMKTextInput, isFirstPick: Bool? = nil) {
        let status = RimeEngine.shared.status(sessionId: sessionId)
        if let committed = RimeEngine.shared.consumeCommitText(sessionId: sessionId), !committed.isEmpty {
            preedit.commit(committed) { client.insertText($0, replacementRange: $1) }
            let source: TypingSource = (status?.isAsciiMode == true)
                ? .english
                : TypingSource.fromRimeSchema(status?.schemaId ?? "")
            TypingStatsManager.shared.recordCommit(text: committed, source: source, isFirstPick: isFirstPick)
        }
        if let ctx = RimeEngine.shared.context(sessionId: sessionId), !ctx.isEmpty {
            if !CandidateWindowController.shared.prepareComposition() {
                let displayPreedit = ctx.preedit
                let attrs: [NSAttributedString.Key: Any] = [
                    .underlineStyle: NSUnderlineStyle.single.rawValue
                ]
                let attrStr = NSAttributedString(string: displayPreedit, attributes: attrs)
                let cursorUtf16 = utf16Offset(in: displayPreedit, utf8ByteOffset: ctx.cursorPos)
                preedit.inline(attrStr, cursor: cursorUtf16) {
                    client.setMarkedText($0, selectionRange: $1, replacementRange: $2)
                }
            } else {
                preedit.float { client.setMarkedText($0, selectionRange: $1, replacementRange: $2) }
            }
            let caretRect = queryCaretRect(client: client)
            CandidateWindowController.shared.update(
                context: ctx,
                caretRect: caretRect,
                schemaName: status?.schemaName ?? ""
            )
        } else {
            cancelPreedit(client)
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
        ZIMEHubLauncher.shared.show()
    }

    override public func menu() -> NSMenu! {
        let menu = NSMenu(title: "ZIME")

        let isReady = RimeEngine.shared.isReady
        let isAscii = (isReady && sessionId != 0) ? RimeEngine.shared.getOption(sessionId: sessionId, name: "ascii_mode") : false

        menu.addItem(withTitle: isAscii ? "切换到中文模式" : "切换到英文模式", action: #selector(toggleAsciiModeAction(_:)), keyEquivalent: "")
        menu.addItem(withTitle: ZIMEPreferences.shared.traditionalOutput ? "繁体输出：开" : "繁体输出：关", action: #selector(toggleTraditionalAction(_:)), keyEquivalent: "")
        menu.addItem(withTitle: ZIMEPreferences.shared.chinesePunctuation ? "中文标点：开" : "中文标点：关", action: #selector(togglePunctAction(_:)), keyEquivalent: "")

        let schemas = RimeEngine.shared.cachedSchemas
        let currentSchemaId = ZIMEPreferences.shared.activeSchemaId
        if !schemas.isEmpty {
            menu.addItem(.separator())
            for schema in schemas {
                let item = menu.addItem(withTitle: schema.name, action: #selector(selectSchemaAction(_:)), keyEquivalent: "")
                item.representedObject = schema.id
                item.state = (schema.id == currentSchemaId) ? .on : .off
            }
        }

        menu.addItem(.separator())
        menu.addItem(withTitle: "语音输入...", action: #selector(startVoiceInputAction(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "AI 改写 / 翻译文本...", action: #selector(openTextRewriteAction(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "截屏识字 (OCR)", action: #selector(triggerScreenOCRAction(_:)), keyEquivalent: "")

        menu.addItem(.separator())
        menu.addItem(withTitle: "偏好设置...", action: #selector(showPreferences(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "重新部署 Rime", action: #selector(redeployAction(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "打开用户配置目录", action: #selector(openUserDirAction(_:)), keyEquivalent: "")

        self.retainedMenu = menu
        NSLog("[ZIME] menu() returning %d items", menu.items.count)
        return menu
    }

    @objc public func toggleAsciiModeAction(_ sender: Any!) {
        ensureActiveSession()
        guard sessionId != 0 else { return }
        let cur = RimeEngine.shared.getOption(sessionId: sessionId, name: "ascii_mode")
        RimeEngine.shared.setOption(sessionId: sessionId, name: "ascii_mode", value: !cur)
    }

    @objc public func toggleTraditionalAction(_ sender: Any!) {
        ZIMEPreferences.shared.traditionalOutput.toggle()
        NotificationCenter.default.post(name: .zimeOptionsDidChange, object: nil)
    }

    @objc public func openTextRewriteAction(_ sender: Any!) {
        TextRewriteHUDController.shared.show { [weak self] text in
            guard let self, let client = self.client() else { return }
            client.insertText(text, replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
        }
    }

    @objc public func togglePunctAction(_ sender: Any!) {
        ZIMEPreferences.shared.chinesePunctuation.toggle()
        NotificationCenter.default.post(name: .zimeOptionsDidChange, object: nil)
    }

    @objc public func selectSchemaAction(_ sender: Any!) {
        let menuItem: NSMenuItem? = (sender as? NSDictionary)?[kIMKCommandMenuItemName] as? NSMenuItem
            ?? sender as? NSMenuItem
        guard let schemaId = menuItem?.representedObject as? String else { return }
        ensureActiveSession()
        ZIMEPreferences.shared.activeSchemaId = schemaId
        _ = RimeEngine.shared.selectSchema(sessionId: sessionId, schemaId: schemaId)
    }

    @objc public func redeployAction(_ sender: Any!) {
        RimeEngine.shared.redeploy()
    }

    @objc public func openUserDirAction(_ sender: Any!) {
        NSWorkspace.shared.open(URL(fileURLWithPath: AppPaths.userDataDir))
    }

    private func observeVoice(_ text: String, client: IMKTextInput) {
        let voice = VoiceInputService.shared
        guard !IsSecureEventInputEnabled(), !voice.generatedTranscript,
              !voice.rawTranscript.isEmpty,
              voice.rawTranscript.trimmingCharacters(in:.whitespacesAndNewlines) == text.trimmingCharacters(in:.whitespacesAndNewlines),
              !["com.apple.Terminal","com.googlecode.iterm2"].contains(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "")
        else { return }
        let end = client.selectedRange().location
        let size = text.utf16.count
        let target = ObjectIdentifier(client as AnyObject)
        let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let validSpan = end != NSNotFound && end >= size && size <= 256
        let range = NSRange(location:validSpan ? end-size : 0,length:size)
        let canVerify = validSpan && client.attributedSubstring(from:range)?.string == text
        DispatchQueue.main.asyncAfter(deadline:.now()+4) { [weak self] in
            guard !IsSecureEventInputEnabled() else { return }
            if canVerify, let current = self?.client(), ObjectIdentifier(current as AnyObject) == target,
               NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
               let edited = current.attributedSubstring(from:range)?.string, edited != text {
                guard !voice.inPlacePolishApplied, edited.utf16.count == size else { return }
                DispatchQueue.global(qos:.utility).async {
                    _ = VoiceMemory.live.command(["op":"edit","before":text,"after":edited])
                }
                return
            }
            VoiceMemory.live.hear(text)
        }
    }

    @objc public func startVoiceInputAction(_ sender: Any!) {
        VoiceHUDController.shared.onCommitText = { [weak self] text in
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            if let client = self?.client() {
                client.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
                self?.observeVoice(text, client: client)
                TypingStatsManager.shared.recordCommit(text: text, source: .voice)
            }
        }
        VoiceHUDController.shared.showAndStartListening()
    }

    @objc public func triggerScreenOCRAction(_ sender: Any!) {
        let activeClient = self.client()
        ScreenOCRService.captureInteractiveAndRecognize { result in
            switch result {
            case .success(let text):
                let prefs = ZIMEPreferences.shared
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
                NSLog("[ZIME OCR] \(err.localizedDescription)")
            }
        }
    }
}
