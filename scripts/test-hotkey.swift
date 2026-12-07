import AppKit
import ThaiFlowCore
var checks = 0
func check(_ condition: @autoclosure () -> Bool,_ message:String) { checks += 1; if !condition() { fputs("FAIL: \(message)\n",stderr); exit(1) } }
let monitor = HotkeyMonitor()
var downs=0,ups=0,cancels=0
monitor.onDown = { downs += 1 }; monitor.onUp = { ups += 1 }; monitor.onCancel = { cancels += 1 }
func event(_ type:CGEventType,_ code:CGKeyCode,_ flags:CGEventFlags) {
    let cg = CGEvent(keyboardEventSource:nil,virtualKey:code,keyDown:type == .keyDown)!
    cg.type = type; cg.flags = flags
    let ns = NSEvent(cgEvent:cg)!
    _ = monitor.processInputMethodEvent(ns)
    RunLoop.main.run(until:Date().addingTimeInterval(0.01))
}
monitor.shortcut = .rightOption
event(.flagsChanged,61,CGEventFlags(rawValue:CGEventFlags.maskAlternate.rawValue | 0x40))
check(downs == 1,"right Option down comes from event flags, no permission-dependent keyState query")
event(.flagsChanged,61,[])
check(ups == 1,"right Option release")
event(.flagsChanged,58,CGEventFlags(rawValue:CGEventFlags.maskAlternate.rawValue | 0x20))
check(downs == 1,"left Option must not trigger")
event(.flagsChanged,61,CGEventFlags(rawValue:CGEventFlags.maskAlternate.rawValue | 0x40))
event(.keyDown,0,.maskAlternate)
check(cancels == 1,"Option typing cancels voice chord")
monitor.stop(); monitor.shortcut = .rightControl
event(.flagsChanged,62,CGEventFlags(rawValue:CGEventFlags.maskControl.rawValue | 0x2000))
event(.flagsChanged,62,[])
check(downs == 3 && ups == 2,"right Control press and release")
monitor.enabled = false
event(.flagsChanged,62,CGEventFlags(rawValue:CGEventFlags.maskControl.rawValue | 0x2000))
check(downs == 3,"paused mode ignores key")
monitor.enabled = true; monitor.stop(); monitor.shortcut = .f6
event(.keyDown,97,[]); event(.keyUp,97,[])
check(downs == 4 && ups == 3,"function-key press and release")
monitor.stop(); monitor.shortcut = .rightOption
let beforeUp = ups
// Holding left Option must not conceal release of the right Option key.
event(.flagsChanged,61,CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x60))
event(.flagsChanged,61,CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x20))
check(ups == beforeUp + 1, "right Option release is detected while left Option remains held")
monitor.stop(); monitor.shortcut = .rightControl
let beforeControlUp = ups
event(.flagsChanged,62,CGEventFlags(rawValue: CGEventFlags.maskControl.rawValue | 0x2001))
event(.flagsChanged,62,CGEventFlags(rawValue: CGEventFlags.maskControl.rawValue | 0x1))
check(ups == beforeControlUp + 1, "right Control release is detected while left Control remains held")
print("PASS: \(checks) IMK hotkey event tests (no events posted to the system)")
