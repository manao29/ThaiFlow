import AppKit
import InputMethodKit
import Carbon
import ApplicationServices
import ThaiFlowCore

/// The IMK server and settings UI share one process and one audio session.
final class InputMethodBridge {
    static let shared = InputMethodBridge()
    weak var model: AppModel?
    weak var controller: ThaiFlowInputController?
    var server: IMKServer?
    static let sourceID = "app.thaiflow.inputmethod.ThaiFlow"
    static let modeID = "app.thaiflow.inputmethod.ThaiFlow.th"
    static let connection = "app.thaiflow.inputmethod.ThaiFlow_Connection"
    
    func start() {
        let bundleID = Bundle.main.bundleIdentifier ?? Self.sourceID
        server = IMKServer(name: Self.connection, bundleIdentifier: bundleID)
        if server == nil {
            NSLog("ThaiFlow: IMKServer(name:bundleIdentifier:) returned nil, fallback to controllerClass")
            server = IMKServer(name: Self.connection, controllerClass: ThaiFlowInputController.self, delegateClass: ThaiFlowInputController.self)
        }
    }
    
    static func sources() -> [TISInputSource] {
        let list = TISCreateInputSourceList(nil, true)?.takeRetainedValue() as? [TISInputSource] ?? []
        return list.filter { source in
            let id = (stringProperty(source, kTISPropertyInputSourceID) ?? "").lowercased()
            let bundle = (stringProperty(source, kTISPropertyBundleID) ?? "").lowercased()
            return id.contains("thaiflow") || bundle.contains("thaiflow")
        }
    }
    
    static func stringProperty(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
    }
    
    static func boolProperty(_ source: TISInputSource, _ key: CFString) -> Bool {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return false }
        return Unmanaged<CFBoolean>.fromOpaque(pointer).takeUnretainedValue() == kCFBooleanTrue
    }
    
    static func modeSources() -> [TISInputSource] {
        sources().filter { stringProperty($0, kTISPropertyInputSourceID) == modeID }
    }
    
    static func modeSource() -> TISInputSource? {
        modeSources().first
    }
    
    static func duplicateModeCount() -> Int {
        sources().filter {
            boolProperty($0, kTISPropertyInputSourceIsEnabled)
                && boolProperty($0, kTISPropertyInputSourceIsSelectCapable)
        }.count
    }
    
    /// Turn off leftover copies (old mode IDs, extra clones) so the menu keeps one ThaiFlow.
    @discardableResult
    static func dedupeEnabled() -> Bool {
        var changed = false
        var keptFirstMode = false
        for source in sources() {
            let id = stringProperty(source, kTISPropertyInputSourceID) ?? ""
            let selectable = boolProperty(source, kTISPropertyInputSourceIsSelectCapable)
            let enabled = boolProperty(source, kTISPropertyInputSourceIsEnabled)
            guard selectable && enabled else { continue }
            
            if id == modeID {
                if !keptFirstMode {
                    keptFirstMode = true
                } else {
                    if TISDisableInputSource(source) == noErr { changed = true }
                }
            } else {
                if TISDisableInputSource(source) == noErr { changed = true }
            }
        }
        _ = ensureParentEnabled()
        if let mode = modeSource(), !boolProperty(mode, kTISPropertyInputSourceIsEnabled) {
            if TISEnableInputSource(mode) == noErr { changed = true }
        }
        return changed
    }
    
    static func isSelected() -> Bool {
        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return false }
        if let id = stringProperty(current, kTISPropertyInputSourceID), id == modeID || id == sourceID {
            return true
        }
        if let bundleID = stringProperty(current, kTISPropertyBundleID), bundleID == sourceID {
            return true
        }
        return false
    }
    
    private static let modePlistEntry: [String: Any] = [
        "Bundle ID": sourceID,
        "Input Mode": modeID,
        "InputSourceKind": "Input Mode"
    ]
    
    private static let parentPlistEntry: [String: Any] = [
        "Bundle ID": sourceID,
        "InputSourceKind": "Keyboard Input Method"
    ]
    
    private static func isThaiFlowPlistEntry(_ item: Any) -> Bool {
        guard let dict = item as? [String: Any] else { return false }
        let bundle = (dict["Bundle ID"] as? String ?? "").lowercased()
        let mode = (dict["Input Mode"] as? String ?? "").lowercased()
        return bundle.contains("thaiflow") || mode.contains("thaiflow")
    }
    
    /// Keep at most one ThaiFlow Input Mode in HIToolbox arrays.
    /// NEVER insert third-party input sources into HIToolbox's AppleEnabledInputSources,
    /// as macOS automatically loads third-party input sources from com.apple.inputsources.
    @discardableResult
    static func normalizeHIToolbox(keepEnabled: Bool) -> Bool {
        guard let defaults = UserDefaults(suiteName: "com.apple.HIToolbox") else { return false }
        var changed = false
        
        func rewrite(_ key: String, insert: Bool) {
            guard let items = defaults.array(forKey: key) else { return }
            let others = items.filter { !isThaiFlowPlistEntry($0) }
            var next = others
            if insert { next.append(modePlistEntry) }
            if NSArray(array: next) != NSArray(array: items) {
                defaults.set(next, forKey: key)
                changed = true
            }
        }
        
        // Remove from AppleEnabledInputSources to prevent duplicate entries alongside com.apple.inputsources
        rewrite("AppleEnabledInputSources", insert: false)
        rewrite("AppleInputSourceHistory", insert: keepEnabled)
        if let selected = defaults.array(forKey: "AppleSelectedInputSources") {
            let wasSelected = selected.contains(where: isThaiFlowPlistEntry)
            rewrite("AppleSelectedInputSources", insert: wasSelected && keepEnabled)
        }
        if changed { defaults.synchronize() }
        return changed
    }
    
    /// Keep exactly one parent and one input mode entry in com.apple.inputsources.
    @discardableResult
    static func normalizeThirdPartyInputSources() -> Bool {
        guard let defaults = UserDefaults(suiteName: "com.apple.inputsources") else { return false }
        guard let items = defaults.array(forKey: "AppleEnabledThirdPartyInputSources") else { return false }
        let others = items.filter { !isThaiFlowPlistEntry($0) }
        var next = others
        next.append(parentPlistEntry)
        next.append(modePlistEntry)
        if NSArray(array: next) != NSArray(array: items) {
            defaults.set(next, forKey: "AppleEnabledThirdPartyInputSources")
            defaults.synchronize()
            return true
        }
        return false
    }
    
    /// Ensure the parent container is enabled so macOS System Settings recognizes the input method and its modes.
    @discardableResult
    static func ensureParentEnabled() -> Bool {
        var changed = false
        for source in sources() {
            guard stringProperty(source, kTISPropertyInputSourceID) == sourceID else { continue }
            let enabled = boolProperty(source, kTISPropertyInputSourceIsEnabled)
            if !enabled {
                if TISEnableInputSource(source) == noErr { changed = true }
            }
        }
        return changed
    }
    
    static func restartTextInputMenu() {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        task.arguments = ["TextInputMenuAgent", "TextInputSwitcher", "CursorUIViewService"]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try? task.run()
        task.waitUntilExit()
    }
    
    static func selectInputSource() -> Bool {
        _ = normalizeHIToolbox(keepEnabled: true)
        _ = dedupeEnabled()
        guard let target = modeSource() else { return false }
        _ = TISEnableInputSource(target)
        return TISSelectInputSource(target) == noErr
    }
    
    static func registerInstalled() -> String {
        repairInstalled()
    }
    
    /// Rebuild a single Input Mode entry and drop stale TIS / HIToolbox duplicates.
    static func repairInstalled() -> String {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Input Methods/ThaiFlow.app")
        guard FileManager.default.fileExists(atPath: url.path) else {
            return "请先运行安装脚本，将应用安装到用户的 Library/Input Methods。"
        }
        
        _ = normalizeHIToolbox(keepEnabled: true)
        _ = normalizeThirdPartyInputSources()
        
        // Register only when no ThaiFlow source exists in TIS. Calling TISRegister
        // while sources already exist creates extra ghost clones in the system.
        if sources().isEmpty {
            let result = TISRegisterInputSource(url as CFURL)
            guard result == noErr else { return "输入法注册失败（\(result)）。" }
        }
        
        _ = dedupeEnabled()
        _ = ensureParentEnabled()
        if let mode = modeSource() {
            _ = TISEnableInputSource(mode)
        }
        restartTextInputMenu()
        
        let visible = duplicateModeCount()
        if visible > 1 {
            return "已停用旧版输入源。若菜单仍显示 \(visible) 项，注销当前用户或再运行一次安装脚本即可。"
        }
        return "ThaiFlow 已注册为单一输入源，请在右上角输入法菜单中选用。"
    }
}

@objc(ThaiFlowInputController)
final class ThaiFlowInputController: IMKInputController {
    private(set) var valid = false
    private var composingText = ""
    private var lastValidCaretRect: NSRect = .zero
    private let candidateController = CandidateWindowController()
    
    override func activateServer(_ sender: Any!) {
        valid = true
        NSLog("ThaiFlowE2E: activateServer client=%{public}@", String(describing: sender))
        InputMethodBridge.shared.controller = self
        InputMethodBridge.shared.model?.inputMethodActivated()
    }
    
    override func deactivateServer(_ sender: Any!) {
        flushComposition(client: (sender as? IMKTextInput) ?? self.client())
        disconnect()
    }
    
    override func inputControllerWillClose() {
        flushComposition(client: self.client())
        disconnect()
    }

    override func commitComposition(_ sender: Any!) {
        flushComposition(client: (sender as? IMKTextInput) ?? self.client())
        dismissCandidates(resetContext: true)
    }
    
    private func disconnect() {
        valid = false
        dismissCandidates(resetContext: true)
        if InputMethodBridge.shared.controller === self {
            InputMethodBridge.shared.controller = nil
            InputMethodBridge.shared.model?.inputMethodDeactivated()
        }
    }
    
    override func recognizedEvents(_ sender: Any!) -> Int {
        Int(NSEvent.EventTypeMask.keyDown.rawValue | NSEvent.EventTypeMask.keyUp.rawValue | NSEvent.EventTypeMask.flagsChanged.rawValue)
    }
    
    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event, let model = InputMethodBridge.shared.model else { return false }
        if InputMethodBridge.shared.controller !== self {
            valid = true
            InputMethodBridge.shared.controller = self
            model.inputMethodActivated()
        }
        if model.hotkey.processInputMethodEvent(event) {
            NSLog("ThaiFlowE2E: hotkey consumed event type=%ld", event.type.rawValue)
            return true
        }
        if model.active {
            let textClient = (sender as? IMKTextInput) ?? self.client()
            flushComposition(client: textClient)
            dismissCandidates(resetContext: true)
            if event.type == .keyDown {
                model.invalidateInputMethodTarget()
            }
            return false
        }

        guard event.type == .keyDown else { return false }

        let textClient = (sender as? IMKTextInput) ?? self.client()
        let mods = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if mods.contains(.command) || mods.contains(.control) {
            flushComposition(client: textClient)
            dismissCandidates(resetContext: true)
            return false
        }

        let keyCode = event.keyCode

        // Candidate bar shortcuts when visible
        if !candidateController.state.candidates.isEmpty {
            if keyCode == 53 { // Esc
                clearComposition(client: textClient)
                dismissCandidates(resetContext: true)
                return true
            }
            if keyCode == 48 && mods.isEmpty { // Tab accepts highlighted candidate
                acceptCandidate(at: candidateController.state.selectedIndex, client: textClient)
                return true
            }
            if mods == .option, let idx = ThaiKeyboardLayout.optionDigitIndex(forKeyCode: keyCode),
               idx < candidateController.state.candidates.count { // Option + 1..5
                acceptCandidate(at: idx, client: textClient)
                return true
            }
            if keyCode == 125 && mods.isEmpty { // Down arrow
                candidateController.moveSelection(delta: 1)
                return true
            }
            if keyCode == 126 && mods.isEmpty { // Up arrow
                candidateController.moveSelection(delta: -1)
                return true
            }
            if (keyCode == 36 || keyCode == 76) && mods.isEmpty { // Return
                if candidateController.state.hasNavigated {
                    acceptCandidate(at: candidateController.state.selectedIndex, client: textClient)
                    return true
                }
                if !composingText.isEmpty {
                    flushComposition(client: textClient)
                    dismissCandidates(resetContext: true)
                    return true
                }
                dismissCandidates(resetContext: true)
                return false
            }
            if keyCode == 49 && mods.isEmpty { // Space
                if candidateController.state.hasNavigated {
                    acceptCandidate(at: candidateController.state.selectedIndex, client: textClient)
                    return true
                }
                if !composingText.isEmpty {
                    flushComposition(client: textClient, append: " ")
                    dismissCandidates(resetContext: true)
                    return true
                }
                dismissCandidates(resetContext: true)
                return false
            }
        }

        // Composing state shortcuts even if no candidate bar is shown
        if !composingText.isEmpty && mods.isEmpty {
            if keyCode == 53 { // Esc
                clearComposition(client: textClient)
                dismissCandidates(resetContext: true)
                return true
            }
            if keyCode == 36 || keyCode == 76 { // Return
                flushComposition(client: textClient)
                dismissCandidates(resetContext: true)
                return true
            }
            if keyCode == 49 { // Space
                flushComposition(client: textClient, append: " ")
                dismissCandidates(resetContext: true)
                return true
            }
        }

        if mods.contains(.option) {
            flushComposition(client: textClient)
            dismissCandidates(resetContext: true)
            return false
        }

        // Backspace: edit composition inline if active, otherwise let host delete natively
        if keyCode == 51 {
            if !composingText.isEmpty {
                composingText.removeLast()
                if composingText.isEmpty {
                    clearComposition(client: textClient)
                    dismissCandidates(resetContext: true)
                } else if let textClient {
                    updateMarkedComposition(client: textClient)
                    refreshPrefixPredictions(client: textClient)
                }
                return true
            }
            dismissCandidates(resetContext: true)
            return false
        }

        // Navigation, Space, Return: commit any active composition and clear candidate bar
        if [49, 36, 76, 123, 124, 125, 126, 117, 115, 119, 116, 121].contains(keyCode) {
            flushComposition(client: textClient)
            dismissCandidates(resetContext: true)
            return false
        }

        // Native Thai Kedmanee character mapping
        let shiftDown = mods.contains(.shift)
        guard let mapped = ThaiKeyboardLayout.character(forKeyCode: keyCode, shift: shiftDown) else {
            flushComposition(client: textClient)
            dismissCandidates(resetContext: true)
            return false
        }
        guard let textClient else { return false }

        if model.settings.keyboardPrediction && containsThaiInputScalar(mapped) {
            if composingText.count >= 28 {
                flushComposition(client: textClient)
            }
            composingText.append(mapped)
            updateMarkedComposition(client: textClient)
            refreshPrefixPredictions(client: textClient)
        } else {
            flushComposition(client: textClient)
            dismissCandidates(resetContext: true)
            textClient.insertText(mapped, replacementRange: NSRange(location: NSNotFound, length: 0))
        }
        return true
    }

    private func updateMarkedComposition(client: IMKTextInput) {
        let attributes: [NSAttributedString.Key: Any] = [
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .underlineColor: NSColor.secondaryLabelColor,
            .markedClauseSegment: 0
        ]
        let length = (composingText as NSString).length
        let attrString = NSAttributedString(string: composingText, attributes: attributes)
        client.setMarkedText(attrString, selectionRange: NSRange(location: length, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    private func flushComposition(client: IMKTextInput?, append suffix: String = "") {
        let output = composingText + suffix
        composingText = ""
        guard !output.isEmpty, let client else { return }
        client.insertText(output, replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    private func clearComposition(client: IMKTextInput?) {
        composingText = ""
        client?.setMarkedText("", selectionRange: NSRange(location: 0, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    private func refreshPrefixPredictions(client: IMKTextInput) {
        guard let model = InputMethodBridge.shared.model, model.settings.keyboardPrediction else {
            candidateController.hide()
            return
        }
        let terms = TextPolicy.terms(model.settings.terms)
        let predictions = ThaiPredictor.shared.predictPrefix(forTypingContext: composingText, customTerms: terms, limit: 5)
        guard !predictions.isEmpty else {
            candidateController.hide()
            return
        }
        let rect = resolveCaretRect(for: client)
        candidateController.show(candidates: predictions, caretRect: rect) { [weak self] idx in
            self?.acceptCandidate(at: idx, client: client)
        }
    }

    private func acceptCandidate(at index: Int, client sender: Any?) {
        let items = candidateController.state.candidates
        guard index >= 0 && index < items.count else { return }
        let candidate = items[index]
        guard let textClient = (sender as? IMKTextInput) ?? self.client() else {
            dismissCandidates(resetContext: true)
            return
        }

        if candidate.isNextWord {
            textClient.insertText(candidate.word, replacementRange: NSRange(location: NSNotFound, length: 0))
        } else {
            let committed = composingText + candidate.replacementSuffix
            composingText = ""
            textClient.insertText(committed, replacementRange: NSRange(location: NSNotFound, length: 0))
        }
        ThaiPredictor.shared.recordAcceptedWord(candidate.word)

        let terms = InputMethodBridge.shared.model.map { TextPolicy.terms($0.settings.terms) } ?? []
        let nextWords = ThaiPredictor.shared.predictNextWord(afterWord: candidate.word, customTerms: terms, limit: 5)
        if !nextWords.isEmpty {
            let rect = resolveCaretRect(for: textClient)
            candidateController.show(candidates: nextWords, caretRect: rect) { [weak self] nextIdx in
                self?.acceptCandidate(at: nextIdx, client: textClient)
            }
        } else {
            dismissCandidates(resetContext: true)
        }
    }

    private func dismissCandidates(resetContext: Bool) {
        if resetContext {
            composingText = ""
            lastValidCaretRect = .zero
        }
        candidateController.hide()
    }

    /// 4-tier caret rectangle resolution:
    /// 1) IMK `attributes(forCharacterIndex:lineHeightRectangle:)`
    /// 2) IMK `firstRect(forCharacterRange:actualRange:)`
    /// 3) Accessibility `kAXBoundsForRangeParameterizedAttribute`
    /// 4) Cached `lastValidCaretRect`
    private func resolveCaretRect(for client: IMKTextInput) -> NSRect {
        // Tier 1: IMK lineHeightRectangle (most reliable across native Cocoa, browsers, and Electron with marked text)
        var lineRect = NSRect.zero
        _ = client.attributes(forCharacterIndex: 0, lineHeightRectangle: &lineRect)
        if CandidateWindowController.isValidCaretRect(lineRect) {
            lastValidCaretRect = lineRect
            return lineRect
        }

        // Tier 2: IMK firstRect
        var actual = NSRange(location: NSNotFound, length: 0)
        let firstAtZero = client.firstRect(forCharacterRange: NSRange(location: 0, length: 0), actualRange: &actual)
        if CandidateWindowController.isValidCaretRect(firstAtZero) {
            lastValidCaretRect = firstAtZero
            return firstAtZero
        }
        let sel = client.selectedRange()
        if sel.location != NSNotFound {
            let firstAtSel = client.firstRect(forCharacterRange: NSRange(location: sel.location, length: 0), actualRange: &actual)
            if CandidateWindowController.isValidCaretRect(firstAtSel) {
                lastValidCaretRect = firstAtSel
                return firstAtSel
            }
        }

        // Tier 3: Accessibility caret bounds fallback
        if let axRect = axCaretRect(), CandidateWindowController.isValidCaretRect(axRect) {
            lastValidCaretRect = axRect
            return axRect
        }

        // Tier 4: Cached valid caret rect from active typing session
        if CandidateWindowController.isValidCaretRect(lastValidCaretRect) {
            return lastValidCaretRect
        }
        return .zero
    }

    private func axCaretRect() -> NSRect? {
        guard AXIsProcessTrusted(),
              let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return nil }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 0.15)
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focused = focusedRef,
              CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        let element = unsafeBitCast(focused, to: AXUIElement.self)
        AXUIElementSetMessagingTimeout(element, 0.15)

        var rangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let rangeVal = rangeRef,
              CFGetTypeID(rangeVal) == AXValueGetTypeID() else { return nil }
        var cfRange = CFRange()
        guard AXValueGetValue(unsafeBitCast(rangeVal, to: AXValue.self), .cfRange, &cfRange) else { return nil }

        var queryRange = CFRange(location: cfRange.location, length: 0)
        guard let queryAXRange = AXValueCreate(.cfRange, &queryRange) else { return nil }
        var boundsRef: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            queryAXRange,
            &boundsRef
        ) == .success,
              let boundsVal = boundsRef,
              CFGetTypeID(boundsVal) == AXValueGetTypeID() else { return nil }
        var axRect = CGRect.zero
        guard AXValueGetValue(unsafeBitCast(boundsVal, to: AXValue.self), .cgRect, &axRect) else { return nil }

        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        guard primaryHeight > 0 else { return nil }
        let cocoaY = primaryHeight - (axRect.origin.y + axRect.size.height)
        return NSRect(x: axRect.origin.x, y: cocoaY, width: axRect.size.width, height: max(16, axRect.size.height))
    }

    private func containsThaiInputScalar(_ text: String) -> Bool {
        text.unicodeScalars.contains {
            (0x0E01...0x0E3A).contains($0.value) || (0x0E40...0x0E4E).contains($0.value)
        }
    }
    
    override func menu() -> NSMenu! {
        let menu = NSMenu()
        let item = NSMenuItem(title: "ThaiFlow 设置…", action: #selector(showPreferences(_:)), keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return menu
    }
    
    override func showPreferences(_ sender: Any!) {
        InputMethodBridge.shared.model?.openSettings?()
    }
}

final class IMEDestination {
    weak var controller: ThaiFlowInputController?
    private(set) var precedingText: String?
    private var frozenSelection: NSRange?
    private var frozenContext: NSAttributedString?
    private var frozenContextRange: NSRange?

    func freezeSelection() {
        frozenSelection = controller?.client()?.selectedRange()
        if let range = frozenSelection, range.location != NSNotFound,
           range.location <= Int.max - range.length {
            let start = max(0, range.location - 48)
            let contextRange = NSRange(location: start, length: NSMaxRange(range) - start)
            frozenContextRange = contextRange
            frozenContext = controller?.client()?.attributedSubstring(from: contextRange)
        }
    }
    
    init?() {
        guard let controller = InputMethodBridge.shared.controller, controller.valid,
              controller.client() != nil else { return nil }
        self.controller = controller
        if let client = controller.client() {
            let range = client.selectedRange()
            if range.location != NSNotFound, range.length == 0 {
                let start = max(0, range.location - 32)
                precedingText = client.attributedSubstring(from: NSRange(location: start, length: range.location - start))?.string
            }
        }
    }
    
    func updateMarkedText(_ text: String) {
        guard let controller, controller.valid, InputMethodBridge.shared.controller === controller,
              let client = controller.client() else { return }
        let length = (text as NSString).length
        let selRange = NSRange(location: length, length: 0)
        let repRange = NSRange(location: NSNotFound, length: 0)
        
        let attributes: [NSAttributedString.Key: Any] = [
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .underlineColor: NSColor.secondaryLabelColor,
            .backgroundColor: NSColor.clear,
            .markedClauseSegment: 0
        ]
        let attrString = NSAttributedString(string: text, attributes: attributes)
        client.setMarkedText(attrString, selectionRange: selRange, replacementRange: repRange)
    }
    
    func commit(_ text: String) -> Bool {
        guard let controller, controller.valid, InputMethodBridge.shared.controller === controller,
              let client = controller.client() else { return false }
        if let frozenSelection, frozenSelection.location != NSNotFound {
            guard client.selectedRange() == frozenSelection else { return false }
            if let frozenContext, let frozenContextRange {
                guard client.attributedSubstring(from: frozenContextRange)?.string == frozenContext.string else { return false }
            }
        }
        let repRange = NSRange(location: NSNotFound, length: 0)
        client.insertText(text, replacementRange: repRange)
        return true
    }
    
    func clearMarkedText() {
        guard let controller, controller.valid, InputMethodBridge.shared.controller === controller,
              let client = controller.client() else { return }
        let notFound = NSRange(location: NSNotFound, length: 0)
        client.setMarkedText("", selectionRange: NSRange(location: 0, length: 0), replacementRange: notFound)
    }
}
