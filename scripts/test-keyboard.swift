import Foundation

var checks = 0
func check(_ value: @autoclosure () -> Bool, _ message: String) {
    checks += 1
    if !value() { fatalError(message) }
}

// 1. Apple Thai Kedmanee layout verification (normal + Shift across all 4 rows)
check(ThaiKeyboardLayout.character(forKeyCode: 2, shift: false) == "ก", "D -> ก")
check(ThaiKeyboardLayout.character(forKeyCode: 2, shift: true) == "ฏ", "Shift+D -> ฏ")
check(ThaiKeyboardLayout.character(forKeyCode: 3, shift: true) == "โ", "Shift+F -> โ")
check(ThaiKeyboardLayout.character(forKeyCode: 37, shift: false) == "ส", "L -> ส")
check(ThaiKeyboardLayout.character(forKeyCode: 41, shift: false) == "ว", "; -> ว")
check(ThaiKeyboardLayout.character(forKeyCode: 16, shift: false) == "\u{0E31}", "Y -> ั")
check(ThaiKeyboardLayout.character(forKeyCode: 1, shift: false) == "ห", "S -> ห")
check(ThaiKeyboardLayout.character(forKeyCode: 21, shift: false) == "ภ", "4 -> ภ")
check(ThaiKeyboardLayout.character(forKeyCode: 23, shift: false) == "ถ", "5 -> ถ")
check(ThaiKeyboardLayout.character(forKeyCode: 22, shift: false) == "\u{0E38}", "6 -> ุ")
check(ThaiKeyboardLayout.character(forKeyCode: 18, shift: true) == "+", "Shift+1 -> +")
check(ThaiKeyboardLayout.character(forKeyCode: 46, shift: true) == "?", "Shift+M -> ?")
check(ThaiKeyboardLayout.optionDigitIndex(forKeyCode: 18) == 0, "Option+1 index 0")
check(ThaiKeyboardLayout.optionDigitIndex(forKeyCode: 23) == 4, "Option+5 index 4")

// 2. Three-layer Thai word prediction (isolated UserDefaults)
let suiteName = "app.thaiflow.test.predictor.\(UUID().uuidString)"
let defaults = UserDefaults(suiteName: suiteName)!
defer { defaults.removePersistentDomain(forName: suiteName) }
let predictor = ThaiPredictor(defaults: defaults, useSystemSpellChecker: true)

let sawa = predictor.predictPrefix(forTypingContext: "สวั")
check(sawa.contains(where: { $0.word == "สวัสดี" && $0.replacementSuffix == "สดี" }), "Predict สวัสดี from สวั")

let khop = predictor.predictPrefix(forTypingContext: "ขอบ")
check(khop.contains(where: { $0.word == "ขอบคุณ" && $0.replacementSuffix == "คุณ" }), "Predict ขอบคุณ from ขอบ")

// Spaceless mid-sentence suffix prediction
let midSentence = predictor.predictPrefix(forTypingContext: "ผมมาจากกรุง")
check(midSentence.first?.word == "กรุงเทพมหานคร" && midSentence.first?.replacementSuffix == "เทพมหานคร", "Predict กรุงเทพมหานคร mid-sentence without spaces")

// Next-word bigram prediction
let nextAfterSawa = predictor.predictNextWord(afterWord: "สวัสดี")
check(nextAfterSawa.contains(where: { $0.word == "ครับ" && $0.isNextWord }), "Bigram สวัสดี -> ครับ")

// Custom hotwords take priority
let hotwordHits = predictor.predictPrefix(forTypingContext: "สม", customTerms: ["สมชายวัฒนา"])
check(hotwordHits.first?.word == "สมชายวัฒนา" && hotwordHits.first?.replacementSuffix == "ชายวัฒนา", "Custom hotword prioritized first")

// Adaptive learning elevates accepted words
predictor.recordAcceptedWord("สวัสดีตอนบ่าย")
predictor.recordAcceptedWord("สวัสดีตอนบ่าย")
predictor.recordAcceptedWord("สวัสดีตอนบ่าย")
let learned = predictor.predictPrefix(forTypingContext: "สวัสดีตอน")
check(learned.first?.word == "สวัสดีตอนบ่าย", "Adaptive frequency ranks accepted phrase first")

// Single consonant & leading vowel immediate prediction (Chinese-IME style)
let singleKo = predictor.predictPrefix(forTypingContext: "ก")
check(singleKo.contains(where: { $0.word == "กับ" && $0.replacementSuffix == "\u{0E31}บ" }), "Single consonant ก triggers immediate candidates")
check(singleKo.contains(where: { $0.word == "กรุงเทพมหานคร" }), "Single consonant ก includes กรุงเทพมหานคร")

let singleSo = predictor.predictPrefix(forTypingContext: "ส")
check(singleSo.contains(where: { $0.word == "สวัสดี" }), "Single consonant ส triggers สวัสดี")

let singleKho = predictor.predictPrefix(forTypingContext: "ค")
check(singleKho.contains(where: { $0.word == "ครับ" }), "Single consonant ค triggers ครับ")

let singleMai = predictor.predictPrefix(forTypingContext: "ไ")
check(singleMai.contains(where: { $0.word == "ไม่" }), "Single leading vowel ไ triggers ไม่")

check(predictor.predictPrefix(forTypingContext: "\u{0E48}").isEmpty, "Orphan tone mark does not trigger candidates")

// Caret coordinate validation (must reject degenerate corner coordinates)
let fakeScreens = [NSRect(x: 0, y: 0, width: 1728, height: 1117)]
check(!CandidateWindowController.isValidCaretRect(.zero, screens: fakeScreens), "Reject zero caret rect")
check(!CandidateWindowController.isValidCaretRect(NSRect(x: 0, y: 0, width: 0, height: 18), screens: fakeScreens), "Reject bottom-left (0, 0, 0, 18) caret rect")
check(!CandidateWindowController.isValidCaretRect(NSRect(x: 0, y: 900, width: 0, height: 0), screens: fakeScreens), "Reject top-left (0, 900, 0, 0) caret rect")
check(!CandidateWindowController.isValidCaretRect(NSRect(x: -500, y: 400, width: 1, height: 18), screens: fakeScreens), "Reject off-screen caret rect")
check(CandidateWindowController.isValidCaretRect(NSRect(x: 420, y: 620, width: 2, height: 18), screens: fakeScreens), "Accept valid on-screen caret rect")

print("PASS: \(checks) Thai Kedmanee keyboard and prediction checks")
