// Test doubles: lifecycle tests never open a microphone or intercept system keys.
import AppKit
import Combine
import ThaiFlowCore

enum Page { case general, permissions }
final class Settings {
    @Published var shortcut: Shortcut = .rightOption
    @Published var globalHotkey = false
    @Published var offline = true
    @Published var removeFillers = true
    @Published var deviceUID = ""
    @Published var enabled = true
    var holdDelay = 0.1
    var sounds = false
    var silenceStop = false
    var punctuation = true
    var terms = ""
    var autoInsert = true
    var separateDictations = true
    var pasteFallback = false
    @Published var correctionEnabled = false
    @Published var correctionEndpoint = ""
    @Published var correctionModel = ""
    @Published var correctionKey = ""
    @Published var whisperEnabled = false
    @Published var whisperModel = ""
    @Published var keyboardPrediction = true
    @Published var connectionTestStatus = ""
    @Published var isTestingConnection = false
    var correctionConfiguration: CorrectionConfiguration { CorrectionConfiguration() }
}
struct CorrectionConfiguration {
    let audioModel = ""
    func url() throws -> URL { URL(string: "https://example.invalid")! }
}
final class TextCorrector {
    static var delay: UInt64 = 80_000_000
    static var fail = false
    func transcribeAudio(_ wavData: Data, terms: [String], configuration: CorrectionConfiguration) async throws -> String {
        ""
    }
    func correct(_ text: String, terms: [String], configuration: CorrectionConfiguration) async throws -> String {
        try? await Task.sleep(nanoseconds: Self.delay)
        if Self.fail { throw NSError(domain: "test", code: 1) }
        return text + " วันนี้อากาศดี"
    }
    func testConnection(configuration: CorrectionConfiguration) async throws -> String {
        "สวัสดีครับ วันนี้อากาศดีมาก"
    }
}
final class Permissions {
    enum Status { case authorized, notDetermined }
    var microphone: Status = .authorized
    var speech: Status = .authorized
    var accessibility = false
    var ready: Bool { microphone == .authorized && speech == .authorized }
    func refresh() {}
    func requestMicrophone() {}
    func requestSpeech() {}
}
final class HotkeyMonitor {
    var onDown: (() -> Void)?; var onUp: (() -> Void)?; var onCancel: (() -> Void)?
    var onFailure: (() -> Void)?; var isSessionActive: (() -> Bool)?
    var shouldHandleGlobalEvent: (() -> Bool)?
    var shortcut: Shortcut = .rightOption
    var enabled = true; var installed = false
    func install() -> Bool { installed = true; return true }
    func stop() { installed = false }
}
final class SpeechEngine {
    static var latest: SpeechEngine!
    var starts = 0; var cancellations = 0; var ends = 0
    var onLevel: ((Float) -> Void)?; var onBands: (([Float]) -> Void)?; var onResult: ((String, Bool) -> Void)?; var onError: ((String) -> Void)?
    init() { Self.latest = self }
    func start(settings: Settings) { starts += 1 }
    func cancel() { cancellations += 1 }
    func endAudio() { ends += 1 }
    func consumeCapturedWAV() -> Data? { nil }
}
struct Microphone { static func all() -> [Microphone] { [] } }
final class InputMethodBridge {
    static var selected = true
    static func isSelected() -> Bool { selected }
    static func selectInputSource() -> Bool { selected = true; return true }
    static func repairInstalled() -> String { "" }
}
final class IMEDestination {
    var precedingText: String? { nil }
    static var ready = false
    static var commits = 0
    static var marked = ""
    init?() { if !Self.ready { return nil } }
    func updateMarkedText(_ text: String) { Self.marked = text }
    func clearMarkedText() { Self.marked = "" }
    func freezeSelection() {}
    func commit(_ text: String) -> Bool { Self.commits += 1; Self.marked = ""; return true }
}
final class InsertionTarget {
    var precedingText: String? { nil }
    var appName = "test"
    static func capture() -> InsertionTarget? { nil }
    func unchanged() -> Bool { true }
    func insert(_ text: String, pasteFallback: Bool) -> String? { nil }
}
final class ClipboardBridge {
    static let shared = ClipboardBridge()
    func restore() {}
}
