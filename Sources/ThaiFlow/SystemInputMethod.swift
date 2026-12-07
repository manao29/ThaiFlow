import AppKit
import InputMethodKit
import Carbon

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
    
    override func activateServer(_ sender: Any!) {
        valid = true
        NSLog("ThaiFlowE2E: activateServer client=%{public}@", String(describing: sender))
        InputMethodBridge.shared.controller = self
        InputMethodBridge.shared.model?.inputMethodActivated()
    }
    
    override func deactivateServer(_ sender: Any!) {
        disconnect()
    }
    
    override func inputControllerWillClose() {
        disconnect()
    }
    
    private func disconnect() {
        valid = false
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
        if event.type == .keyDown, model.active {
            model.invalidateInputMethodTarget()
        }
        return false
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
