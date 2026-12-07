import Foundation

var checks = 0
func check(_ value: Bool, _ message: String) {
    checks += 1
    if !value { fatalError(message) }
}
func response(_ text: String, finish: String = "stop") -> Data {
    let content = String(data: try! JSONSerialization.data(withJSONObject: ["text": text]), encoding: .utf8)!
    return try! JSONSerialization.data(withJSONObject: ["choices": [["message": ["content": content], "finish_reason": finish]]])
}
func rejected(_ data: Data, original: String) -> Bool {
    do { _ = try TextCorrector.decode(data, original: original); return false } catch { return true }
}
let original = "สวัสดีค่ะวันนี้ราคา 1,250.50 บาท"
let corrected = "สวัสดีค่ะ วันนี้ราคา 1,250.50 บาท"
check((try? TextCorrector.decode(response(corrected), original: original)) == corrected, "Accept valid Thai JSON result")
check(rejected(response(""), original: original), "Reject empty correction")
check(rejected(response(corrected, finish: "length"), original: original), "Reject truncated response")
check(rejected(response("Hello, price is 1,250.50"), original: original), "Reject translation removing Thai")
check(rejected(response("สวัสดีค่ะ ราคา 2,250.50 บาท"), original: original), "Protect amounts")
check(rejected(response(String(repeating: "ก", count: 500)), original: "ไทย"), "Reject excessive expansion")
check(rejected(Data("not json".utf8), original: original), "Reject malformed envelope")
check(rejected(response("ไทย\u{0000}"), original: "ไทย"), "Reject control characters")
for endpoint in ["http://example.com/chat/completions", "https://user:secret@example.com/api", "https://example.com/api?key=secret", "https://example.com/api#fragment"] {
    check((try? CorrectionConfiguration(endpoint: endpoint, model: "test", key: "test").url()) == nil, "Reject unsafe or ambiguous endpoint")
}
check((try? CorrectionConfiguration(endpoint: "https://example.com/v1/chat/completions", model: "test", key: "test").url()) != nil, "Accept explicit HTTPS endpoint")
// Provider presets & fenced JSON resilience
for preset in AIProviderPreset.allCases where preset != .custom {
    check((try? CorrectionConfiguration(endpoint: preset.defaultEndpoint, model: "model-x", key: "key-x").url()) != nil, "Preset \(preset.rawValue) has valid HTTPS endpoint")
}
let fencedContent = "```json\n{\"text\":\"\(corrected)\"}\n```"
let fencedEnvelope = try! JSONSerialization.data(withJSONObject: ["choices": [["message": ["content": fencedContent], "finish_reason": "stop"]]])
check((try? TextCorrector.decode(fencedEnvelope, original: original)) == corrected, "Accept JSON wrapped in markdown code fences")
// Spoken self-correction & decade merge checks
check((try? TextCorrector.decode(response("สวัสดีครับ ปีนี้มีอายุ 22 แล้วครับ"), original: "สวัสดีครับ ปีนี้มีอายุ 20 22 แล้วครับ")) == "สวัสดีครับ ปีนี้มีอายุ 22 แล้วครับ", "Accept spoken number self-correction (20 22 -> 22)")
check((try? TextCorrector.decode(response("ปีนี้มีอายุ 22 แล้วครับ"), original: "ปีนี้มีอายุ 20 2 แล้วครับ")) == "ปีนี้มีอายุ 22 แล้วครับ", "Accept decade+unit merge (20 2 -> 22)")
check((try? TextCorrector.decode(response(corrected, finish: "end_turn"), original: original)) == corrected, "Accept end_turn finish_reason")
let groqAudioURL = try? CorrectionConfiguration(endpoint: AIProviderPreset.groq.defaultEndpoint, model: "llama-3.3-70b-versatile", key: "key-x", audioModel: "whisper-large-v3-turbo").audioTranscriptionURL()
check(groqAudioURL?.absoluteString == "https://api.groq.com/openai/v1/audio/transcriptions", "Derive Groq audio transcription endpoint")
print("PASS: \(checks) correction response and configuration checks (no network or keychain writes)")
