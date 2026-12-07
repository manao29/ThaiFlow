import AppKit
import ThaiFlowCore
var checks = 0
func check(_ value: @autoclosure () -> Bool, _ message: String) {
    checks += 1
    if !value() { fatalError(message) }
}
func advance(_ seconds: Double) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }
let model = AppModel()
let speech = SpeechEngine.latest!
var shows = 0, hides = 0
model.showOverlay = { shows += 1 }; model.hideOverlay = { hides += 1 }
model.arm()
check(shows == 1 && model.phase == .arming, "HUD appears before destination is ready")
advance(0.16)
check(speech.starts == 0, "Never open microphone before IMK client is ready")
IMEDestination.ready = true
advance(0.12)
check(model.phase == .listening && speech.starts == 1, "First press survives delayed activation")
model.release()
speech.onResult?("สวัสดีครับผม", true)
check(IMEDestination.commits == 1 && model.phase == .review, "Commit final once to first IMK client")
model.arm(); advance(0.15)
let hiddenBefore = hides
advance(0.25)
check(model.phase == .listening && hides == hiddenBefore, "Old completion cannot hide new recording")
model.cancel()
IMEDestination.ready = false
model.arm(); advance(1.05)
check(model.phase == .failed && speech.starts == 2, "Missing destination fails within deadline without microphone")
model.arm(); model.release(); advance(0.2)
check(model.phase == .idle && speech.starts == 2, "Short press cancels pending destination retry")
IMEDestination.ready = true
model.startPreview()
check(model.phase == .listening && speech.starts == 3, "Preview starts")
model.stopPreview(); speech.onResult?("ทดสอบ", true)
check(IMEDestination.commits == 1, "Preview never inserts into previous client")
model.startPreview(); model.stopPreview(); advance(4.1)
check(model.phase == .failed, "Preview timeout terminates session state")
model.startPreview()
check(model.phase == .listening && speech.starts == 5, "Preview can restart after timeout")
model.cancel()
model.settings.correctionEnabled = true
model.arm(); advance(0.15); model.release()
speech.onResult?("สวัสดีค่ะ", true)
check(model.isCorrecting && model.phase == .finishing, "Correction waits before delivery")
let commitsBeforeAI = IMEDestination.commits
speech.onResult?("ซ้ำ", true)
advance(0.15)
check(IMEDestination.commits == commitsBeforeAI + 1 && model.phase == .review, "Duplicate final cannot duplicate correction delivery")
check(model.originalTranscript == "สวัสดีค่ะ" && model.transcript.contains("วันนี้"), "Original survives correction")
model.arm(); advance(0.15); model.release(); speech.onResult?("ยกเลิก", true)
model.cancel(); advance(0.15)
check(IMEDestination.commits == commitsBeforeAI + 1 && model.transcript.isEmpty, "Cancelled AI cannot insert late results")
TextCorrector.fail = true
model.arm(); advance(0.15); model.release(); speech.onResult?("ต้นฉบับ", true); advance(0.15)
check(model.transcript == "ต้นฉบับ" && IMEDestination.commits == commitsBeforeAI + 2, "AI failure delivers original once")
TextCorrector.fail = false
model.arm(); advance(0.15); model.release(); speech.onResult?("ใช้ต้นฉบับ", true)
model.useOriginalNow(); advance(0.15)
check(model.transcript == "ใช้ต้นฉบับ" && IMEDestination.commits == commitsBeforeAI + 3, "Skip delivers original and fences late correction")
model.settings.correctionEnabled = false
model.settings.autoInsert = true
let commitsBeforeFastFinalize = IMEDestination.commits
model.arm(); advance(0.15)
speech.onResult?("เอ่อ สวัสดีครับผม", false)
model.release()
advance(1.4)
check(model.phase == .review && model.transcript == "สวัสดีครับผม" && IMEDestination.commits == commitsBeforeFastFinalize + 1, "Fast finalization strips fillers and delivers streaming draft if final callback stalls")
model.settings.autoInsert = false
model.arm(); advance(0.15); speech.onResult?("ทดสอบ", false)
check(IMEDestination.marked.isEmpty, "Auto-insert disabled never leaves marked text")
model.cancel()
InputMethodBridge.selected = false
model.arm()
check(model.phase == .idle, "Queued old hotkey cannot start after switching away")
model.shutdown()
print("PASS: \(checks) lifecycle regression checks (mock audio and IMK)")
