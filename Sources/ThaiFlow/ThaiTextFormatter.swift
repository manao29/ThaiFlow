import Foundation
import NaturalLanguage

/// Only final recognition timings are reliable enough for prosodic spacing.
/// Offsets refer to the original formattedString in UTF-16, before trimming.
enum ThaiTextFormatter {
    struct Segment {
        let range: NSRange
        let timestamp: TimeInterval
        let duration: TimeInterval
    }

    private static let singleWordFillers: Set<String> = [
        "เอ่อ", "เอ่ออ", "เอ่อะ", "เอิ่ม", "เอิ่มม", "อ่า", "อ่าา", "อืมม", "อึ้มม", "อื้ออ", "เอ่อคือ", "อะแฮ่ม"
    ]

    private static let multiTokenFillers: [[String]] = [
        ["ก็", "แบบ", "ว่า"],
        ["คือ", "แบบ", "ว่า"],
        ["ก็", "คือ", "ว่า"],
        ["คือ", "ว่า", "แบบ"],
        ["เอ่อ", "คือ"],
        ["คือ", "แบบ"],
        ["แบบ", "ว่า"],
        ["แบบ", "คือ"],
        ["ก็", "แบบ"],
        ["เอ่อ", "อ"],
        ["อื", "มม"],
        ["เอิ่", "มม"]
    ]

    private static let politeEndingTokens: Set<String> = [
        "ครับ", "ค่ะ", "คะ", "จ้ะ", "จ้า", "ฮะ"
    ]

    private static let trailingParticles: Set<String> = [
        "นะ", "เนี่ย", "ล่ะ", "สิ", "เหรอ", "ครับ", "ค่ะ", "คะ"
    ]

    private static let clauseConjunctions: Set<String> = [
        "แต่ว่า", "เพราะว่า", "ดังนั้น", "ฉะนั้น", "เพราะฉะนั้น",
        "หลังจากนั้น", "นอกจากนี้", "อย่างไรก็ตาม", "แล้วก็",
        "หรือว่า", "ถ้าหาก", "ถึงแม้ว่า", "อีกอย่าง"
    ]

    private static let topicStarters: Set<String> = [
        "ปีนี้", "วันนี้", "พรุ่งนี้", "เมื่อวาน", "ตอนนี้", "ปัจจุบัน", "ต่อไป", "ส่วน", "สำหรับ"
    ]

    private static let multiTokenTopicOrConjunctionStarters: [[String]] = [
        ["ปี", "นี้"],
        ["วัน", "นี้"],
        ["ตอน", "นี้"],
        ["พรุ่ง", "นี้"],
        ["เมื่อ", "วาน"],
        ["แต่", "ว่า"],
        ["เพราะ", "ว่า"],
        ["แล้ว", "ก็"],
        ["หลัง", "จาก", "นั้น"],
        ["นอก", "จาก", "นี้"]
    ]

    private static let topicStarterModifiers: Set<String> = [
        "ใน", "ของ", "ตั้งแต่", "จนถึง", "เมื่อ", "ทุก", "ช่วง", "ตอน",
        "วัน", "ปี", "เดือน", "สัปดาห์", "อาทิตย์", "เมื่อกี้", "สำหรับ", "ส่วน"
    ]

    static func format(_ text: String, enabled: Bool, removeFillers: Bool = false, segments: [Segment] = []) -> String {
        guard enabled || removeFillers else { return text }

        var working = text

        if enabled, segments.count > 1 {
            let source = text as NSString
            var previousEnd = 0
            var previousTime = -Double.infinity
            var valid = true
            for segment in segments {
                let range = segment.range
                guard range.location != NSNotFound, range.location >= previousEnd,
                      range.length > 0, range.location <= source.length,
                      range.length <= source.length - range.location,
                      segment.timestamp.isFinite, segment.duration.isFinite,
                      segment.timestamp >= 0, segment.duration > 0,
                      segment.timestamp >= previousTime,
                      Range(range, in: text) != nil else {
                    valid = false
                    break
                }
                previousEnd = NSMaxRange(range)
                previousTime = segment.timestamp
            }

            if valid {
                let tokenizer = NLTokenizer(unit: .word)
                tokenizer.setLanguage(.thai)
                tokenizer.string = text
                var wordStarts = Set<Int>()
                var wordEnds = Set<Int>()
                tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
                    let nsRange = NSRange(range, in: text)
                    wordStarts.insert(nsRange.location)
                    wordEnds.insert(NSMaxRange(nsRange))
                    return true
                }

                // Accommodate slower speakers: ordinary hesitation should not split every word.
                let pauses = zip(segments, segments.dropFirst()).map {
                    max(0, $1.timestamp - ($0.timestamp + $0.duration))
                }
                let ordinaryPauses = pauses.filter { $0 < 0.5 }.sorted()
                let typicalPause = ordinaryPauses.isEmpty ? 0 : ordinaryPauses[ordinaryPauses.count / 2]
                let strongPause = min(0.85, max(0.42, typicalPause * 2.8))
                let particles: Set<String> = ["ครับ", "ค่ะ", "คะ", "จ้ะ", "จ้า", "ฮะ", "นะครับ", "นะคะ"]
                var insertions = Set<Int>()
                for (index, pair) in zip(segments, segments.dropFirst()).enumerated() {
                    let (left, right) = pair
                    let offset = right.range.location
                    let end = NSMaxRange(left.range)
                    guard end == offset,
                          let boundary = Range(NSRange(location: offset, length: 0), in: text)?.lowerBound,
                          text.indices.contains(boundary), boundary != text.startIndex,
                          isThaiLetter(text[text.index(before: boundary)]), isThaiLetter(text[boundary]) else { continue }
                    let pause = pauses[index]
                    let leftText = source.substring(to: end)
                    let endsClause = particles.contains { leftText.hasSuffix($0) }
                    let rightText = source.substring(from: offset)
                    let continuousEnding = leftText.hasSuffix("ครับ") && isStandalonePolitePhom(followingText: rightText)
                    let wordBoundary = wordEnds.contains(end) && wordStarts.contains(offset)
                    guard !continuousEnding,
                          (endsClause && pause >= 0.16) || (wordBoundary && pause >= strongPause) else { continue }
                    insertions.insert(offset)
                }
                if !insertions.isEmpty {
                    let output = NSMutableString(string: text)
                    for offset in insertions.sorted(by: >) { output.insert(" ", at: offset) }
                    working = output as String
                }
            }
        }

        if removeFillers {
            working = stripFillersAndStutters(working)
        }

        if enabled {
            working = sanitizeThaiPunctuation(working)
            working = applySyntacticSpacing(working)
        }

        return normalizeSpacesAndTrim(working)
    }

    static func formatStreaming(_ text: String, enabled: Bool, removeFillers: Bool) -> String {
        format(text, enabled: enabled, removeFillers: removeFillers, segments: [])
    }

    /// Distinguishes standalone "ครับผม" / "ได้เลยครับผม" from "ครับ" followed by a new clause with subject "ผม..."
    private static func isStandalonePolitePhom(followingText: String) -> Bool {
        guard followingText.hasPrefix("ผม") else { return false }
        let afterPhom = followingText.dropFirst(2)
        guard let nextChar = afterPhom.first else {
            return true // end of string: "ครับผม"
        }
        if !isThaiLetter(nextChar) {
            return true // followed by space, newline, punctuation, etc.
        }
        let remainder = String(afterPhom)
        let tokens = tokenizeThai(remainder)
        if let firstToken = tokens.first, trailingParticles.contains(firstToken.text) {
            return true
        }
        return false
    }

    static func stripFillersAndStutters(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        var current = text
        // Repeat up to 3 passes in case removing a filler reveals adjacent stuttered words.
        for _ in 0..<3 {
            let tokens = tokenizeThai(current)
            guard !tokens.isEmpty else { break }

            var removals: [Range<String.Index>] = []
            var i = 0
            while i < tokens.count {
                var matchedMulti = false
                for pattern in multiTokenFillers {
                    guard i + pattern.count <= tokens.count else { continue }
                    var matches = true
                    for offset in 0..<pattern.count {
                        if tokens[i + offset].text != pattern[offset] {
                            matches = false
                            break
                        }
                        if offset > 0 {
                            let gap = current[tokens[i + offset - 1].range.upperBound..<tokens[i + offset].range.lowerBound]
                            if !gap.allSatisfy({ $0 == " " || $0 == "\t" }) {
                                matches = false
                                break
                            }
                        }
                    }
                    if matches {
                        let start = tokens[i].range.lowerBound
                        let end = tokens[i + pattern.count - 1].range.upperBound
                        removals.append(start..<end)
                        i += pattern.count
                        matchedMulti = true
                        break
                    }
                }
                if matchedMulti { continue }

                if singleWordFillers.contains(tokens[i].text) {
                    removals.append(tokens[i].range)
                    i += 1
                    continue
                }

                // Collapse accidental stutter repetitions separated only by spaces (e.g., "ผม ผม" -> "ผม", "22 22" -> "22").
                if i + 1 < tokens.count,
                   tokens[i].text == tokens[i + 1].text,
                   (isPureThaiWord(tokens[i].text) || isPureDigits(tokens[i].text)) {
                    let gap = current[tokens[i].range.upperBound..<tokens[i + 1].range.lowerBound]
                    if !gap.isEmpty && gap.allSatisfy({ $0 == " " || $0 == "\t" }) {
                        // Remove the duplicate token along with the space before it.
                        removals.append(tokens[i].range.upperBound..<tokens[i + 1].range.upperBound)
                        i += 1
                        continue
                    }
                }
                i += 1
            }

            guard !removals.isEmpty else { break }
            var updated = current
            for range in removals.reversed() {
                // Also consume one adjacent horizontal space if removing a standalone filler creates a double space or leading gap.
                var expandedEnd = range.upperBound
                let expandedStart = range.lowerBound
                if expandedEnd < updated.endIndex, updated[expandedEnd] == " ",
                   (expandedStart == updated.startIndex || updated[updated.index(before: expandedStart)] == " " || updated[updated.index(before: expandedStart)] == "\n") {
                    expandedEnd = updated.index(after: expandedEnd)
                }
                updated.removeSubrange(expandedStart..<expandedEnd)
            }
            if updated == current { break }
            current = updated
        }
        if let regex = try? NSRegularExpression(pattern: "(?<![0-9๐-๙.,/:\\-])([0-9๐-๙]+)(?:[ \\t]+\\1)+(?![0-9๐-๙.,/:\\-])") {
            let range = NSRange(current.startIndex..<current.endIndex, in: current)
            current = regex.stringByReplacingMatches(in: current, range: range, withTemplate: "$1")
        }
        return normalizeSpacesAndTrim(current)
    }

    static func sanitizeThaiPunctuation(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        let punctuations: Set<Character> = [".", "。", ",", "，", ";", "；", "!", "！", "?", "？"]
        var result = ""
        result.reserveCapacity(text.count)

        let chars = Array(text)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if punctuations.contains(ch), let prev = result.last, isThaiPunctuationAnchor(prev) {
                // Skip any consecutive punctuation marks attached to Thai text.
                var j = i + 1
                while j < chars.count && punctuations.contains(chars[j]) {
                    j += 1
                }
                // Check if non-newline content follows on the same line.
                var k = j
                while k < chars.count && (chars[k] == " " || chars[k] == "\t") {
                    k += 1
                }
                if k < chars.count && chars[k] != "\n" && chars[k] != "\r" {
                    if result.last != " " && result.last != "\n" {
                        result.append(" ")
                    }
                }
                i = k
                continue
            }
            result.append(ch)
            i += 1
        }
        return result
    }

    static func applySyntacticSpacing(_ text: String) -> String {
        let tokens = tokenizeThai(text)
        guard tokens.count > 1 else { return text }

        var insertionIndices = Set<String.Index>()
        for i in 0..<tokens.count {
            let token = tokens[i]

            // NLTokenizer often merges "ครับผม" into a single token; split after "ครับ" when "ผม" begins a new clause.
            if token.text == "ครับผม", i + 1 < tokens.count {
                let next = tokens[i + 1]
                if token.range.upperBound == next.range.lowerBound,
                   isThaiLetter(text[next.range.lowerBound]),
                   !trailingParticles.contains(next.text) {
                    let splitIndex = text.index(token.range.lowerBound, offsetBy: "ครับ".count)
                    insertionIndices.insert(splitIndex)
                }
            }

            // Insert space AFTER polite sentence-ending particles when another Thai clause follows directly.
            if i + 1 < tokens.count, politeEndingTokens.contains(token.text) {
                let next = tokens[i + 1]
                if token.range.upperBound == next.range.lowerBound,
                   isThaiLetter(text[text.index(before: token.range.upperBound)]),
                   isThaiLetter(text[next.range.lowerBound]) {
                    let following = String(text[next.range.lowerBound...])
                    let isContinuousPolite = (token.text == "ครับ" && isStandalonePolitePhom(followingText: following))
                        || (i > 0 && tokens[i - 1].text == "นะ" && next.text == "คุณ")
                    let isTrailingParticle = trailingParticles.contains(next.text)
                    if !isContinuousPolite && !isTrailingParticle {
                        insertionIndices.insert(token.range.upperBound)
                    }
                }
            }

            // Insert space BEFORE strong clause conjunctions or topic/temporal starters when preceded by enough Thai context.
            if i > 0, i + 1 < tokens.count {
                let boundary = token.range.lowerBound
                let isSingleConjunction = clauseConjunctions.contains(token.text)
                let isSingleTopicStarter = topicStarters.contains(token.text)

                var matchedMultiTopicOrConjunction = false
                for pattern in multiTokenTopicOrConjunctionStarters {
                    guard i + pattern.count <= tokens.count else { continue }
                    var matches = true
                    for offset in 0..<pattern.count {
                        if tokens[i + offset].text != pattern[offset] {
                            matches = false
                            break
                        }
                        if offset > 0 && tokens[i + offset - 1].range.upperBound != tokens[i + offset].range.lowerBound {
                            matches = false
                            break
                        }
                    }
                    if matches {
                        matchedMultiTopicOrConjunction = true
                        break
                    }
                }

                if (isSingleConjunction || isSingleTopicStarter || matchedMultiTopicOrConjunction),
                   boundary > text.startIndex,
                   isThaiLetter(text[text.index(before: boundary)]),
                   isThaiLetter(text[boundary]),
                   thaiCountInCurrentClause(before: boundary, in: text) >= 10 {
                    let prevTokenText = tokens[i - 1].text
                    let isModifierBound = !isSingleConjunction && topicStarterModifiers.contains(prevTokenText)
                    if !isModifierBound {
                        insertionIndices.insert(boundary)
                    }
                }
            }
        }

        guard !insertionIndices.isEmpty else { return text }
        var output = text
        for index in insertionIndices.sorted(by: >) {
            output.insert(" ", at: index)
        }
        return output
    }

    private static func tokenizeThai(_ text: String) -> [(range: Range<String.Index>, text: String)] {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.setLanguage(.thai)
        tokenizer.string = text
        var tokens: [(range: Range<String.Index>, text: String)] = []
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            tokens.append((range, String(text[range])))
            return true
        }
        return tokens
    }

    private static func thaiCountInCurrentClause(before index: String.Index, in text: String) -> Int {
        var count = 0
        var cursor = index
        while cursor > text.startIndex {
            cursor = text.index(before: cursor)
            let ch = text[cursor]
            if ch == " " || ch == "\t" || ch == "\n" || ch == "\r" { break }
            if isThaiLetter(ch) { count += 1 }
        }
        return count
    }

    private static func normalizeSpacesAndTrim(_ text: String) -> String {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            var collapsed = ""
            collapsed.reserveCapacity(line.count)
            var lastWasSpace = false
            for ch in line {
                if ch == " " || ch == "\t" {
                    if !lastWasSpace {
                        collapsed.append(" ")
                        lastWasSpace = true
                    }
                } else {
                    collapsed.append(ch)
                    lastWasSpace = false
                }
            }
            return collapsed.trimmingCharacters(in: .whitespaces)
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func isPureThaiWord(_ word: String) -> Bool {
        guard !word.isEmpty else { return false }
        return word.allSatisfy { ch in
            guard let first = ch.unicodeScalars.first else { return false }
            return (0x0E01...0x0E3A).contains(first.value) || (0x0E40...0x0E4E).contains(first.value)
        }
    }

    private static func isPureDigits(_ word: String) -> Bool {
        guard !word.isEmpty else { return false }
        return word.allSatisfy { ch in
            guard let first = ch.unicodeScalars.first else { return false }
            return (0x0030...0x0039).contains(first.value) || (0x0E50...0x0E59).contains(first.value)
        }
    }

    private static func isThaiPunctuationAnchor(_ character: Character) -> Bool {
        guard let first = character.unicodeScalars.first else { return false }
        return (0x0E01...0x0E4E).contains(first.value)
    }

    private static func isThaiLetter(_ character: Character) -> Bool {
        // Thai combining marks remain attached to their grapheme; digits and ๆ/ฯ
        // are not treated as independent clause starts or ends.
        guard let first = character.unicodeScalars.first else { return false }
        return (0x0E01...0x0E3A).contains(first.value) || (0x0E40...0x0E45).contains(first.value)
    }

    static func segmented(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func joining(_ text: String, after preceding: String?, enabled: Bool) -> String {
        guard enabled, let last = preceding?.last, let first = text.first,
              isThaiLetter(last), isThaiLetter(first) else { return text }
        return " " + text
    }
}
