import Foundation

var checks = 0
func check(_ value: Bool, _ message: String) {
    checks += 1
    if !value { fatalError(message) }
}
let samples = [
    "วันนี้ฉันอยากไปซื้อของที่ตลาดกับเพื่อนแล้วกลับมาทำอาหารที่บ้าน",
    "คณะกรรมการพิจารณาคะแนนและสถานะของโครงการ",
    "สวัสดีครับผม",
    "ได้เลยครับผม",
    "ในวันนี้ฉันจะไป",
    "อากาศวันนี้ดีมาก",
    "ถ้าฝนตกเราจะอยู่บ้าน เพราะเดินทางไม่สะดวก",
    "ราคา 1,250.50 บาท วันที่ 16/09/2026",
    "ภาษาไทยและ English ใช้ด้วยกันได้",
    "ประโยคแรก\nประโยคที่สอง"
]
for sample in samples {
    check(ThaiTextFormatter.format(sample, enabled: true) == sample,
          "Must preserve words, natural spacing, punctuation and line breaks: \(sample)")
}
check(ThaiTextFormatter.format("  ไทย  ", enabled: false) == "  ไทย  ", "Disabled means unchanged")
check(ThaiTextFormatter.format("  ไทย  ", enabled: true) == "ไทย", "Only trim outer whitespace")
func joined(_ left: String, _ right: String, pause: Double, enabled: Bool = true) -> String {
    ThaiTextFormatter.format(left + right, enabled: enabled, segments: [
        .init(range: NSRange(location: 0, length: (left as NSString).length), timestamp: 0, duration: 1),
        .init(range: NSRange(location: (left as NSString).length, length: (right as NSString).length), timestamp: 1 + pause, duration: 1)
    ])
}
let first = "วันนี้อากาศดี"
let second = "พรุ่งนี้เราจะไปทะเล"
check(joined(first, second, pause: 0.85) == first + " " + second, "Long clause pause adds one space")
check(joined(first, second, pause: 0.12) == first + second, "Continuous speech is not broken by length")
check(joined(first, second, pause: 0.55) == first + " " + second, "Moderate sentence pause adds spacing")
check(joined("สวัสดีค่ะ", "วันนี้อากาศดี", pause: 0.22) == "สวัสดีค่ะ วันนี้อากาศดี", "Quick polite sentence ending adds spacing")
check(joined(first, second, pause: 0.85, enabled: false) == first + second, "Switch disables timing edits")
check(joined("สวัสดีครับ", "วันนี้อากาศดี", pause: 0.35) == "สวัสดีครับ วันนี้อากาศดี", "Full polite ending plus pause supports clause break")
check(joined("ครับ", "ผม", pause: 0.08) == "ครับผม", "Do not split continuous ครับผม")
check(joined("คณะ", "กรรมการ", pause: 1.5) == "คณะกรรมการ", "Do not cut a compound even with a long hesitation")
check(joined(first + " ", second, pause: 1.5) == first + " " + second, "No duplicate spaces")
check(joined(first + "\n", second, pause: 1.5) == first + "\n" + second, "Keep paragraph boundaries")
check(joined("ราคา 1,", "250.50 บาท", pause: 1.5) == "ราคา 1,250.50 บาท", "No breaks in numbers")
let validText = first + second
let invalid: [ThaiTextFormatter.Segment] = [
    .init(range: NSRange(location: 0, length: 3), timestamp: 0, duration: 0.2),
    .init(range: NSRange(location: NSNotFound, length: 2), timestamp: 2, duration: 1)
]
check(ThaiTextFormatter.format(validText, enabled: true, segments: invalid) == validText, "Malformed ranges safely preserve text")
check(joined(first, second, pause: -0.5) == first + second, "Overlapping audio segments cannot create a pause")
check(joined("อืม", "วันนี้อากาศดี", pause: 0.1) == "อืมวันนี้อากาศดี", "Do not silently delete potential affirmations or fillers")
check(ThaiTextFormatter.joining("วันนี้อากาศดี", after: "สวัสดีค่ะ", enabled: true) == " วันนี้อากาศดี", "Separate consecutive Thai dictations")
check(ThaiTextFormatter.joining("วันนี้", after: "สวัสดีค่ะ ", enabled: true) == "วันนี้", "Do not duplicate existing space")
check(ThaiTextFormatter.joining("วันนี้", after: "ไทย\n", enabled: true) == "วันนี้", "Preserve paragraph boundary")
check(ThaiTextFormatter.joining("วันนี้", after: nil, enabled: true) == "วันนี้", "Unknown cursor context never guesses")
check(ThaiTextFormatter.joining("วันนี้", after: "ไทย", enabled: false) == "วันนี้", "Consecutive spacing can be disabled")
// Filler & stutter cleaning
check(ThaiTextFormatter.format("เอ่อ วันนี้อากาศดี", enabled: true, removeFillers: true) == "วันนี้อากาศดี", "Strip leading filler")
check(ThaiTextFormatter.format("เอิ่ม วันนี้แบบว่าอากาศดีมาก", enabled: true, removeFillers: true) == "วันนี้อากาศดีมาก", "Strip multi-token filler แบบว่า")
check(ThaiTextFormatter.format("อ่าา พรุ่งนี้คือแบบจะไปทะเล", enabled: true, removeFillers: true) == "พรุ่งนี้จะไปทะเล", "Strip อ่าา and คือแบบ")
check(ThaiTextFormatter.format("ก็แบบว่าฉันไม่ไป", enabled: true, removeFillers: true) == "ฉันไม่ไป", "Strip ก็แบบว่า")
check(ThaiTextFormatter.format("อ่านหนังสือดีกว่า", enabled: true, removeFillers: true) == "อ่านหนังสือดีกว่า", "Never strip อ่า inside อ่าน")
check(ThaiTextFormatter.format("รูปแบบว่าไม่ชัดเจน", enabled: true, removeFillers: true) == "รูปแบบว่าไม่ชัดเจน", "Never strip แบบว่า inside รูปแบบ")
check(ThaiTextFormatter.format("อืมวันนี้อากาศดี", enabled: true, removeFillers: true) == "อืมวันนี้อากาศดี", "Preserve short affirmation อืม")
check(ThaiTextFormatter.format("ผม ผมจะไปตลาด", enabled: true, removeFillers: true) == "ผมจะไปตลาด", "Collapse stuttered repetition")
check(ThaiTextFormatter.format("คือ คือ คือฉันคิดว่า", enabled: true, removeFillers: true) == "คือฉันคิดว่า", "Collapse triple stutter")
check(ThaiTextFormatter.format("ดีๆ ค่อยๆ จริงๆ", enabled: true, removeFillers: true) == "ดีๆ ค่อยๆ จริงๆ", "Preserve Thai reduplication ๆ")
// Thai punctuation removal (spaces instead of Western/Chinese punctuation)
check(ThaiTextFormatter.format("สวัสดีครับ, วันนี้ไปไหน.", enabled: true, removeFillers: true) == "สวัสดีครับ วันนี้ไปไหน", "Convert mid-sentence Thai comma to space and drop trailing period")
check(ThaiTextFormatter.format("วันนี้อากาศดี。พรุ่งนี้ไปทะเล", enabled: true, removeFillers: true) == "วันนี้อากาศดี พรุ่งนี้ไปทะเล", "Convert fullwidth period between Thai clauses to space")
// Syntactic spacing without audio segments
check(ThaiTextFormatter.format("วันนี้อากาศดีครับพรุ่งนี้ไปทะเล", enabled: true) == "วันนี้อากาศดีครับ พรุ่งนี้ไปทะเล", "Insert space after ครับ between clauses")
check(ThaiTextFormatter.format("วันนี้อากาศดีค่ะพรุ่งนี้ไปทะเล", enabled: true) == "วันนี้อากาศดีค่ะ พรุ่งนี้ไปทะเล", "Insert space after ค่ะ between clauses")
check(ThaiTextFormatter.format("สวัสดีนะคะวันนี้เป็นยังไงบ้าง", enabled: true) == "สวัสดีนะคะ วันนี้เป็นยังไงบ้าง", "Insert space after นะคะ between clauses")
check(ThaiTextFormatter.format("วันนี้อากาศดีมากแต่ว่าฝนอาจจะตก", enabled: true) == "วันนี้อากาศดีมาก แต่ว่าฝนอาจจะตก", "Insert space before strong conjunction แต่ว่า")
check(ThaiTextFormatter.format("คะแนนเยอะมาก", enabled: true) == "คะแนนเยอะมาก", "Never split คะ inside คะแนน")
// Streaming pipeline
check(ThaiTextFormatter.formatStreaming("เอ่อ สวัสดีครับวันนี้ผม ผมไปตลาด", enabled: true, removeFillers: true) == "สวัสดีครับ วันนี้ผมไปตลาด", "Streaming formats fillers, stutters, and polite clause breaks")
// User multi-clause regression checks: ครับ + ผม clause boundary & topic starters
check(ThaiTextFormatter.format("สวัสดีครับผมชื่อสมชาย", enabled: true) == "สวัสดีครับ ผมชื่อสมชาย", "Split ครับ followed by subject ผม clause")
check(ThaiTextFormatter.format("สวัสดีครับ คุณชื่ออะไรครับผมมาจากกรุงเทพมหานครปีนี้มีอายุ 22 แล้วครับ", enabled: true) == "สวัสดีครับ คุณชื่ออะไรครับ ผมมาจากกรุงเทพมหานคร ปีนี้มีอายุ 22 แล้วครับ", "Segment user's multi-clause Thai utterance without segments")
let u1 = "สวัสดีครับ คุณชื่ออะไรครับ"
let u2 = "ผมมาจากกรุงเทพมหานคร"
let u3 = "ปีนี้มีอายุ 22 แล้วครับ"
check(ThaiTextFormatter.format(u1 + u2 + u3, enabled: true, segments: [
    .init(range: NSRange(location: 0, length: (u1 as NSString).length), timestamp: 0, duration: 1),
    .init(range: NSRange(location: (u1 as NSString).length, length: (u2 as NSString).length), timestamp: 1.05, duration: 1),
    .init(range: NSRange(location: ((u1 + u2) as NSString).length, length: (u3 as NSString).length), timestamp: 2.1, duration: 1)
]) == "สวัสดีครับ คุณชื่ออะไรครับ ผมมาจากกรุงเทพมหานคร ปีนี้มีอายุ 22 แล้วครับ", "Syntactic spacing still applies even when prosodic segments have short pauses")
check(ThaiTextFormatter.format("22 22 แล้วครับ", enabled: true, removeFillers: true) == "22 แล้วครับ", "Collapse duplicate numeric stutter")
print("PASS: \(checks) Thai boundary regression checks")
