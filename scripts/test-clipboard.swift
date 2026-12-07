import AppKit
var checks = 0
func check(_ value: @autoclosure () -> Bool,_ name:String) { checks += 1; if !value() { fputs("FAIL: \(name)\n",stderr); exit(1) } }
let board = NSPasteboard(name:NSPasteboard.Name("app.thaiflow.tests.\(UUID().uuidString)"))
defer { board.releaseGlobally() }
let bridge = ClipboardBridge(board:board)
let original = NSPasteboardItem(); original.setString("original",forType:.string); let binary = Data([0,1,2,255]); let custom = NSPasteboard.PasteboardType("app.thaiflow.test.binary"); original.setData(binary,forType:custom)
board.writeObjects([original])
check(bridge.prepare("ภาษาไทย"),"prepare Thai paste")
check(board.string(forType:.string) == "ภาษาไทย","Thai copied intact")
bridge.restore()
check(board.string(forType:.string) == "original","plain text restored")
check(board.data(forType:custom) == binary,"binary clipboard representation restored")
_ = bridge.prepare("ThaiFlow")
board.clearContents(); board.setString("user copied something newer",forType:.string)
bridge.restore()
check(board.string(forType:.string) == "user copied something newer","never clobber newer clipboard")
_ = bridge.prepare("first"); _ = bridge.prepare("second"); bridge.restore()
check(board.string(forType:.string) == "user copied something newer","overlapping transactions restore original")
board.clearContents(); _ = bridge.prepare("temporary"); bridge.restore()
check(board.pasteboardItems?.isEmpty != false,"empty clipboard restored")
board.setString("before quit",forType:.string); _ = bridge.prepare("temporary"); bridge.scheduleRestore(); bridge.restore()
check(board.string(forType:.string) == "before quit","shutdown restores pending clipboard")
print("PASS: \(checks) isolated clipboard integration checks (system clipboard untouched)")
