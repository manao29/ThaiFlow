import AppKit
import ApplicationServices
import ThaiFlowCore

final class InsertionTarget {
    let pid: pid_t
    let element: AXUIElement
    let appName: String
    let originalValue: String?
    let originalRange: NSRange?
    var precedingText: String? {
        guard let value = originalValue, let range = originalRange, range.length == 0,
              range.location != NSNotFound, range.location <= (value as NSString).length,
              let boundary = Range(NSRange(location: range.location, length: 0), in: value)?.lowerBound else { return nil }
        return String(value[..<boundary])
    }
    private init(pid:pid_t, element:AXUIElement, appName:String) {
        self.pid = pid; self.element = element; self.appName = appName
        originalValue = Self.string(element, kAXValueAttribute)
        originalRange = Self.range(element)
    }
    static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        AXUIElementSetMessagingTimeout(element, 0.25)
        var value: CFTypeRef?; guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }; return value
    }
    static func string(_ element: AXUIElement, _ name: String) -> String? { attribute(element,name) as? String }
    static func range(_ element: AXUIElement) -> NSRange? {
        guard let value = attribute(element,kAXSelectedTextRangeAttribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var range = CFRange(); guard AXValueGetValue(unsafeBitCast(value, to:AXValue.self), .cfRange, &range) else { return nil }
        return NSRange(location:range.location, length:range.length)
    }
    static func capture() -> InsertionTarget? {
        guard AXIsProcessTrusted(), let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let focused = attribute(AXUIElementCreateApplication(app.processIdentifier),kAXFocusedUIElementAttribute), CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        let element = unsafeBitCast(focused,to:AXUIElement.self)
        let role = string(element,kAXRoleAttribute) ?? ""
        let subrole = string(element,kAXSubroleAttribute) ?? ""
        guard !subrole.localizedCaseInsensitiveContains("secure"), !role.localizedCaseInsensitiveContains("secure") else { return nil }
        // Require an actual text selection; never send a paste into arbitrary app controls.
        guard range(element) != nil else { return nil }
        return InsertionTarget(pid:app.processIdentifier, element:element, appName:app.localizedName ?? "当前应用")
    }
    func unchanged() -> Bool {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
              let current = Self.attribute(AXUIElementCreateApplication(pid), kAXFocusedUIElementAttribute), CFEqual(current,element) else { return false }
        return TextPolicy.matchesSnapshot(original:originalValue, current:Self.string(element,kAXValueAttribute), originalRange:originalRange, currentRange:Self.range(element))
    }
    /// Returns whether a direct write completed or a guarded paste was dispatched.
    func insert(_ text: String, pasteFallback: Bool) -> String? {
        guard unchanged() else { return nil }
        var settable: DarwinBoolean = false
        if AXUIElementIsAttributeSettable(element,kAXSelectedTextAttribute as CFString,&settable) == .success && settable.boolValue,
           AXUIElementSetAttributeValue(element,kAXSelectedTextAttribute as CFString,text as CFString) == .success { return "已写入 \(appName)" }
        guard pasteFallback, unchanged(), let source = CGEventSource(stateID:.privateState),
              let down = CGEvent(keyboardEventSource:source,virtualKey:9,keyDown:true),
              let up = CGEvent(keyboardEventSource:source,virtualKey:9,keyDown:false) else { return nil }
        guard ClipboardBridge.shared.prepare(text) else { return nil }
        down.flags = .maskCommand; up.flags = .maskCommand
        down.post(tap:.cghidEventTap); up.post(tap:.cghidEventTap)
        ClipboardBridge.shared.scheduleRestore()
        return "已向 \(appName) 发送粘贴；请确认文字已出现"
    }
}

/// A pending clipboard transaction is restored on normal exit as well as after paste.
final class ClipboardBridge {
    static let shared = ClipboardBridge()
    private let board: NSPasteboard
    init(board: NSPasteboard = .general) { self.board = board }
    private var saved: [[NSPasteboard.PasteboardType:Data]]?
    private var ownChange: Int?
    private var work: DispatchWorkItem?
    func prepare(_ text:String) -> Bool {
        restore()
        saved = (board.pasteboardItems ?? []).map { item in
            var values: [NSPasteboard.PasteboardType:Data] = [:]
            for type in item.types { if let data = item.data(forType:type) { values[type] = data } }
            return values
        }
        board.clearContents()
        let succeeded = board.setString(text,forType:.string)
        ownChange = board.changeCount
        if !succeeded { restore() }
        return succeeded
    }
    func scheduleRestore() {
        let task = DispatchWorkItem { [weak self] in self?.restore() }
        work = task; DispatchQueue.main.asyncAfter(deadline:.now()+1,execute:task)
    }
    func restore() {
        work?.cancel(); work = nil
        defer { saved = nil; ownChange = nil }
        guard let saved, let ownChange, board.changeCount == ownChange else { return }
        board.clearContents()
        let items = saved.map { values -> NSPasteboardItem in
            let item = NSPasteboardItem(); for (type,data) in values { item.setData(data,forType:type) }; return item
        }
        if !items.isEmpty { board.writeObjects(items) }
    }
}
