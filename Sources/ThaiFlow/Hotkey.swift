import AppKit
import ThaiFlowCore

final class HotkeyMonitor {
    var shortcut: Shortcut = .rightOption
    var enabled = true
    var shouldHandleGlobalEvent: (() -> Bool)?
    var onDown: (() -> Void)?
    var onUp: (() -> Void)?
    var onCancel: (() -> Void)?
    var isSessionActive: (() -> Bool)?
    var onFailure: (() -> Void)?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var held = false
    var installed: Bool { tap != nil }
    
    func install() -> Bool {
        if installed { return true }
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: CGEventMask(mask), callback: { _, type, event, info in
            guard let info else { return Unmanaged.passUnretained(event) }
            let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(info).takeUnretainedValue()
            // IMK owns events once connected, including consumed function keys.
            // Never swallow the first key that initializes the selected IMK client.
            if type != .tapDisabledByTimeout && type != .tapDisabledByUserInput,
               monitor.shouldHandleGlobalEvent?() == false { return Unmanaged.passUnretained(event) }
            return monitor.handle(type, event) ? nil : Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return false }
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }
    
    func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        tap = nil
        source = nil
        held = false
    }
    
    private static func rightModifierDown(_ flags: UInt, right: UInt, left: UInt, aggregate: UInt) -> Bool {
        if flags & (right | left) != 0 { return flags & right != 0 }
        return flags & aggregate != 0
    }

    private func enqueue(_ action: (() -> Void)?) {
        if let action {
            DispatchQueue.main.async(execute: action)
        }
    }
    
    func processInputMethodEvent(_ event: NSEvent) -> Bool {
        guard enabled else { return false }
        
        // Esc cancels active dictation
        if event.type == .keyDown && event.keyCode == 53 && isSessionActive?() == true {
            held = false
            enqueue(onCancel)
            return true
        }
        
        if shortcut.isModifier {
            if event.type == .flagsChanged && event.keyCode == shortcut.keyCode {
                let isDown: Bool
                if shortcut == .rightOption {
                    isDown = Self.rightModifierDown(event.modifierFlags.rawValue, right: 0x40, left: 0x20, aggregate: NSEvent.ModifierFlags.option.rawValue)
                } else {
                    isDown = Self.rightModifierDown(event.modifierFlags.rawValue, right: 0x2000, left: 0x1, aggregate: NSEvent.ModifierFlags.control.rawValue)
                }
                if isDown && !held {
                    held = true
                    enqueue(onDown)
                } else if !isDown && held {
                    held = false
                    enqueue(onUp)
                }
            } else if event.type == .keyDown && held {
                held = false
                enqueue(onCancel)
            }
            return false
        }
        
        // Non-modifier shortcut keys
        guard let cg = event.cgEvent else { return false }
        return handle(cg.type, cg)
    }
    
    func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            held = false
            enqueue(onCancel)
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            enqueue(onFailure)
            return false
        }
        guard enabled else { return false }
        let code = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        
        // Esc cancels active dictation
        if type == .keyDown && code == 53 && isSessionActive?() == true {
            held = false
            enqueue(onCancel)
            return true
        }
        
        if shortcut.isModifier {
            if type == .flagsChanged && code == shortcut.keyCode {
                let isDown: Bool
                if shortcut == .rightOption {
                    isDown = Self.rightModifierDown(UInt(event.flags.rawValue), right: 0x40, left: 0x20, aggregate: UInt(CGEventFlags.maskAlternate.rawValue))
                } else {
                    isDown = Self.rightModifierDown(UInt(event.flags.rawValue), right: 0x2000, left: 0x1, aggregate: UInt(CGEventFlags.maskControl.rawValue))
                }
                if isDown && !held {
                    held = true
                    enqueue(onDown)
                } else if !isDown && held {
                    held = false
                    enqueue(onUp)
                }
            } else if type == .keyDown && held {
                held = false
                enqueue(onCancel)
            }
            return false
        }
        
        if type == .keyDown && code == shortcut.keyCode {
            let modifiers = event.flags.intersection([.maskControl, .maskAlternate, .maskCommand, .maskShift])
            let expected: CGEventFlags = shortcut == .controlOptionSpace ? [.maskControl, .maskAlternate] : []
            guard modifiers == expected else { return false }
            if !held && event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                held = true
                enqueue(onDown)
            }
            return held
        }
        
        if type == .keyUp && code == shortcut.keyCode && held {
            held = false
            enqueue(onUp)
            return true
        }
        
        if type == .keyDown && held {
            held = false
            enqueue(onCancel)
        }
        
        return false
    }
    
    deinit {
        stop()
    }
}
