import Foundation

public enum SessionPhase: String { case idle, arming, listening, finishing, review, failed }
/// Only a final result from the current session may be automatically delivered.
public struct Session {
    public private(set) var id = UUID()
    public private(set) var phase: SessionPhase = .idle
    public private(set) var text = ""
    public private(set) var finalized = false
    public init() {}
    @discardableResult public mutating func arm() -> UUID? {
        guard phase != .listening && phase != .finishing && phase != .arming else { return nil }
        id = UUID(); phase = .arming; text = ""; finalized = false; return id
    }
    public mutating func begin(_ token: UUID) -> Bool {
        guard token == id && phase == .arming else { return false }
        phase = .listening; return true
    }
    public mutating func result(_ value: String, final: Bool, token: UUID) -> Bool {
        guard token == id && (phase == .listening || phase == .finishing) else { return false }
        text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        finalized = final
        return true
    }
    public mutating func finish() -> Bool {
        guard phase == .listening else { return false }; phase = .finishing; return true
    }
    public mutating func review() { phase = .review }
    public mutating func fail() { phase = .failed; finalized = false }
    public mutating func cancel() { id = UUID(); phase = .idle; text = ""; finalized = false }
    public var canDeliver: Bool { finalized && !text.isEmpty && (phase == .listening || phase == .finishing) }
}

public enum Shortcut: String, CaseIterable, Identifiable {
    case rightOption, rightControl, f6, f8, controlOptionSpace
    public var id: String { rawValue }
    public var label: String {
        switch self { case .rightOption: return "右侧 ⌥ Option"; case .rightControl: return "右侧 ⌃ Control"; case .f6: return "F6"; case .f8: return "F8"; case .controlOptionSpace: return "⌃ ⌥ Space" }
    }
    public var keyCode: UInt16 {
        switch self { case .rightOption: return 61; case .rightControl: return 62; case .f6: return 97; case .f8: return 100; case .controlOptionSpace: return 49 }
    }
    public var isModifier: Bool { self == .rightOption || self == .rightControl }
}

public enum TextPolicy {
    public static func terms(_ raw: String) -> [String] {
        var seen = Set<String>()
        return raw.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && $0.count <= 100 && seen.insert($0).inserted }.prefix(100).map { $0 }
    }
    public static func matchesSnapshot(original: String?, current: String?, originalRange: NSRange?, currentRange: NSRange?) -> Bool {
        original == current && originalRange == currentRange
    }
}
