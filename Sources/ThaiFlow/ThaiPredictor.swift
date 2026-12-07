import AppKit
import Foundation
import NaturalLanguage

struct ThaiCandidate: Identifiable, Equatable {
    let id: String
    let word: String
    let matchedPrefix: String
    let replacementSuffix: String
    let isNextWord: Bool
}

/// Three-layer hybrid Thai word predictor:
/// 1) User hotwords & adaptive personal word frequencies
/// 2) Curated conversational Thai lexicon & next-word bigrams
/// 3) macOS native `NSSpellChecker(language: "th")` dictionary completions
final class ThaiPredictor {
    static let shared = ThaiPredictor()

    private let defaults: UserDefaults?
    private let useSystemSpellChecker: Bool
    private let countsKey = "learnedWordCounts"
    private let maxLearnedEntries = 400
    private var learnedCounts: [String: Int]

    init(defaults: UserDefaults? = UserDefaults(suiteName: "app.thaiflow.mac"), useSystemSpellChecker: Bool = true) {
        self.defaults = defaults
        self.useSystemSpellChecker = useSystemSpellChecker
        self.learnedCounts = (defaults?.dictionary(forKey: countsKey) as? [String: Int]) ?? [:]
    }

    func recordAcceptedWord(_ word: String) {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 40 else { return }
        learnedCounts[trimmed, default: 0] += 1
        if learnedCounts.count > maxLearnedEntries {
            let kept = learnedCounts.sorted { $0.value > $1.value }.prefix(maxLearnedEntries)
            learnedCounts = Dictionary(uniqueKeysWithValues: kept.map { ($0.key, $0.value) })
        }
        defaults?.set(learnedCounts, forKey: countsKey)
    }

    func predictPrefix(forTypingContext context: String, customTerms: [String] = [], limit: Int = 5) -> [ThaiCandidate] {
        let thaiRun = trailingThaiSubstring(in: context, maxLength: 24)
        let scalarCount = thaiRun.unicodeScalars.count
        guard scalarCount >= 1 else { return [] }

        if scalarCount == 1 {
            guard isTriggerableSingleThaiChar(thaiRun) else { return [] }
            return completions(for: thaiRun, customTerms: customTerms, limit: limit)
        }

        let prefixes = candidatePrefixes(from: thaiRun)
        for prefix in prefixes {
            let matches = completions(for: prefix, customTerms: customTerms, limit: limit)
            if !matches.isEmpty {
                return matches
            }
        }
        return []
    }

    func predictNextWord(afterWord word: String, customTerms: [String] = [], limit: Int = 5) -> [ThaiCandidate] {
        let clean = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return [] }

        var nextWords: [String] = []
        if let direct = Self.nextWordBigrams[clean] {
            nextWords = direct
        } else {
            let sortedKeys = Self.nextWordBigrams.keys.sorted { $0.count > $1.count }
            if let suffixKey = sortedKeys.first(where: { clean.hasSuffix($0) }),
               let hits = Self.nextWordBigrams[suffixKey] {
                nextWords = hits
            }
        }

        if nextWords.isEmpty {
            return []
        }

        var seen = Set<String>()
        var result: [ThaiCandidate] = []
        for next in nextWords where seen.insert(next).inserted {
            result.append(ThaiCandidate(
                id: "next:\(next)",
                word: next,
                matchedPrefix: "",
                replacementSuffix: next,
                isNextWord: true
            ))
            if result.count >= limit { break }
        }
        return result
    }

    // MARK: - Prefix Extraction & Merging

    private func completions(for prefix: String, customTerms: [String], limit: Int) -> [ThaiCandidate] {
        let prefixScalars = Array(prefix.unicodeScalars)
        let prefixScalarCount = prefixScalars.count
        var orderedWords: [String] = []
        var seen = Set<String>()

        func appendIfValid(_ candidate: String) {
            let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.unicodeScalars.starts(with: prefixScalars),
                  trimmed.unicodeScalars.count > prefixScalarCount,
                  trimmed.count <= 24,
                  seen.insert(trimmed).inserted else { return }
            orderedWords.append(trimmed)
        }

        // Layer 1a: Custom hotwords
        for term in customTerms {
            appendIfValid(term)
        }

        // Layer 1b: Learned personal words (highest frequency first)
        let learnedMatches = learnedCounts
            .filter { $0.key.unicodeScalars.starts(with: prefixScalars) && $0.key.unicodeScalars.count > prefixScalarCount }
            .sorted { $0.value > $1.value }
        for (word, _) in learnedMatches {
            appendIfValid(word)
        }

        // Layer 2: Curated conversational core lexicon
        for word in Self.coreLexicon where word.unicodeScalars.starts(with: prefixScalars) {
            appendIfValid(word)
        }

        // Layer 3: Native macOS Thai dictionary via NSSpellChecker
        if orderedWords.count < limit, useSystemSpellChecker {
            let nsPrefix = prefix as NSString
            let range = NSRange(location: 0, length: nsPrefix.length)
            if let systemCompletions = NSSpellChecker.shared.completions(
                forPartialWordRange: range,
                in: prefix,
                language: "th",
                inSpellDocumentWithTag: 0
            ) {
                let filtered = systemCompletions
                    .filter { $0.unicodeScalars.starts(with: prefixScalars) && $0.unicodeScalars.count > prefixScalarCount && $0.count <= 18 }
                    .sorted { $0.unicodeScalars.count < $1.unicodeScalars.count }
                for item in filtered {
                    appendIfValid(item)
                    if orderedWords.count >= limit * 2 { break }
                }
            }
        }

        return orderedWords.prefix(limit).map { word in
            let suffix = String(String.UnicodeScalarView(word.unicodeScalars.dropFirst(prefixScalarCount)))
            return ThaiCandidate(
                id: word,
                word: word,
                matchedPrefix: prefix,
                replacementSuffix: suffix,
                isNextWord: false
            )
        }
    }

    private func trailingThaiSubstring(in text: String, maxLength: Int) -> String {
        var collected: [Character] = []
        collected.reserveCapacity(maxLength)
        for ch in text.reversed() {
            guard isThaiCharacter(ch) else { break }
            collected.append(ch)
            if collected.count >= maxLength { break }
        }
        return String(collected.reversed())
    }

    private func candidatePrefixes(from thaiRun: String) -> [String] {
        var candidates: [String] = []
        var seen = Set<String>()

        func add(_ s: String) {
            guard s.unicodeScalars.count >= 2, seen.insert(s).inserted else { return }
            candidates.append(s)
        }

        // NLTokenizer word boundaries at the tail of the spaceless run
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.setLanguage(.thai)
        tokenizer.string = thaiRun
        var tokenRanges: [Range<String.Index>] = []
        tokenizer.enumerateTokens(in: thaiRun.startIndex..<thaiRun.endIndex) { range, _ in
            tokenRanges.append(range)
            return true
        }
        if let last = tokenRanges.last, last.upperBound == thaiRun.endIndex {
            if tokenRanges.count >= 2 {
                let prev = tokenRanges[tokenRanges.count - 2]
                if prev.upperBound == last.lowerBound {
                    add(String(thaiRun[prev.lowerBound..<thaiRun.endIndex]))
                }
            }
            add(String(thaiRun[last]))
        }

        let maxSlice = min(12, thaiRun.count)
        if maxSlice >= 2 {
            for length in stride(from: maxSlice, through: 2, by: -1) {
                add(String(thaiRun.suffix(length)))
            }
        }
        if thaiRun.count == 1 && thaiRun.unicodeScalars.count >= 2 {
            add(thaiRun)
        }

        var ordered = candidates.sorted { $0.unicodeScalars.count > $1.unicodeScalars.count }
        // Lowest-priority fallback: single trailing consonant or leading vowel when longer suffixes yield no match
        if let lastScalar = thaiRun.unicodeScalars.last {
            let tail = String(lastScalar)
            if isTriggerableSingleThaiChar(tail) {
                ordered.append(tail)
            }
        }
        return ordered
    }

    /// Consonants (ก–ฮ) and leading vowels (เ แ โ ใ ไ) trigger single-character predictions; orphan tone/combining marks do not.
    private func isTriggerableSingleThaiChar(_ single: String) -> Bool {
        guard single.count == 1, let scalar = single.unicodeScalars.first, single.unicodeScalars.count == 1 else {
            return false
        }
        return (0x0E01...0x0E2E).contains(scalar.value) || (0x0E40...0x0E44).contains(scalar.value)
    }

    private func isThaiCharacter(_ ch: Character) -> Bool {
        guard let first = ch.unicodeScalars.first else { return false }
        return (0x0E01...0x0E4E).contains(first.value)
    }

    // MARK: - Curated Everyday Thai Lexicon & Next-Word Bigrams

    private static let coreLexicon: [String] = [
        // ก
        "กับ", "กำลัง", "กินข้าว", "กรุงเทพมหานคร", "กาแฟ", "ก่อน", "กลับบ้าน", "กรุณา", "กระเป๋า", "กรุงเทพฯ", "กรุงเทพ",
        // ข
        "ขอบคุณ", "ขอบคุณครับ", "ขอบคุณค่ะ", "ขอบคุณมาก", "ขอโทษ", "ขอโทษครับ", "ขอโทษค่ะ", "ข้อมูล", "ของ", "ข่าว", "ขออภัย",
        // ค
        "ครับ", "คุณ", "ค่ะ", "ครับผม", "คนไทย", "คอมพิวเตอร์", "คิดถึง", "ความหมาย", "ครอบครัว", "คุณชื่ออะไร", "คุณสบายดีไหม",
        // ง
        "งาน", "ง่าย", "เงิน", "ง่วง", "งง",
        // จ
        "จริง", "จะ", "จ่ายเงิน", "จังหวัด", "จำได้", "เจอกัน", "จ้ะ", "จ้า",
        // ฉ ซ ญ
        "ฉัน", "ชื่อ", "ช่วย", "ชอบ", "ชั่วโมง", "เชียงใหม่", "ช่วงนี้", "ช่วยหน่อย", "ซื้อ", "ซ้าย", "ญี่ปุ่น",
        // ด
        "ดี", "ได้", "ด้วย", "ดูหนัง", "ดื่มกาแฟ", "เดินทาง", "ได้เลยครับ", "ได้เลยค่ะ", "ดิฉันชื่อ", "ดังนั้น", "ดอนเมือง",
        // ต
        "ตอนนี้", "ต้อง", "ต้องการ", "ตกลงครับ", "ตกลงค่ะ", "ตอนเช้า", "ตอนบ่าย", "ตอนเย็น", "ติดต่อ", "ตลาด", "ตัวเอง",
        // ถ
        "ถ้า", "ถึง", "ถาม", "ถ่ายรูป", "ถนน", "ถ้าหาก",
        // ท
        "ทำงาน", "ที่ไหน", "ทำไม", "ทุกคน", "เท่าไหร่", "ท่องเที่ยว", "ทองหล่อ", "ที่แล้ว",
        // ธ
        "ธรรมดา", "ธุรกิจ", "ธนาคาร",
        // น
        "นะครับ", "นะคะ", "น่าจะ", "นัดหมาย", "น่ารัก", "นาที", "นอกจากนี้", "นี่", "นี้",
        // บ
        "บ้าน", "บอก", "บริษัท", "บางที", "บริการดี", "บาท",
        // ป
        "ปีนี้", "ประเทศไทย", "ประชุม", "ปัญหา", "ปรับปรุง", "ปลอดภัย", "ปีหน้า", "ปีที่แล้ว",
        // ผ
        "ผม", "ผมชื่อ", "ผมมาจาก", "ผู้ใหญ่", "ผลไม้", "ผ่าน",
        // ฝ
        "ฝนตก", "ฝาก", "ฝึก",
        // พ
        "พรุ่งนี้", "พวกเรา", "พูด", "พักผ่อน", "พัฒนา", "พร้อมแล้ว", "พัทยา", "เพื่อนๆ",
        // ฟ
        "ฟังเพลง", "ฟรี", "ฟิตเนส", "ไฟฟ้า",
        // ภ
        "ภาษาไทย", "ภูเก็ต", "ภาพถ่าย", "ภูมิใจ", "ภายหลัง",
        // ม
        "มาก", "มาจาก", "มหาวิทยาลัย", "มีอายุ", "เมื่อวาน", "มื้อเที่ยง", "มี", "ไม่",
        // ย
        "ยินดีครับ", "ยินดีค่ะ", "ยินดีที่ได้รู้จัก", "ยัง", "อยาก", "ยืนยัน", "ยกเลิก", "ยาว", "ยังไง",
        // ร
        "ราคา", "ร้านอาหาร", "โรงพยาบาล", "โรงเรียน", "โรงแรม", "เรียบร้อย", "รอสักครู่", "ร้านกาแฟ", "รวดเร็ว", "รายละเอียด",
        // ล
        "ลอง", "ลงทะเบียน", "ลืม", "ลูกค้า", "ละเอียด", "ลาพักร้อน", "ลาดพร้าว",
        // ว
        "วันนี้", "เวลา", "ว่างไหม", "วันหยุด", "วิธี", "วางแผน", "วินาที",
        // ศ ส
        "สวัสดี", "สวัสดีครับ", "สวัสดีค่ะ", "สวัสดีตอนเช้า", "สบายดีไหม", "สบายดีครับ", "สอบถาม", "สนามบิน", "ส่งข้อความ", "สามารถ", "สุวรรณภูมิ", "สุขุมวิท", "สีลม", "สยาม", "สำหรับ",
        // ห
        "หรือ", "หน่อย", "หนังสือ", "ห้างสรรพสินค้า", "ห้องประชุม", "หมายถึง", "หลาย", "หาดใหญ่", "หลังจากนั้น",
        // อ
        "อะไร", "อาหาร", "อากาศดี", "อร่อยมาก", "อยากจะ", "อธิบาย", "อินเทอร์เน็ต", "อยู่", "อยุธยา", "อโศก", "อย่างไร", "อาหารไทย", "อันไหน",
        // ฮ
        "ฮะ", "ฮัลโหล",
        // เ (leading vowel)
        "เป็น", "เวลา", "เพื่อน", "เรียน", "เดิน", "เดินทาง", "เริ่มต้น", "เมื่อวาน", "เข้าใจแล้ว", "เชียงใหม่", "เดี๋ยวนี้", "เมื่อกี้", "เอกสาร", "เอกมัย", "เก็บ",
        // แ (leading vowel)
        "แต่", "แต่ว่า", "แนะนำ", "แล้วก็", "แก้ไข", "แอปพลิเคชัน", "แพง", "แน่นอน",
        // โ (leading vowel)
        "โรงพยาบาล", "โรงเรียน", "โรงแรม", "โทรศัพท์", "โอนเงิน", "โปรแกรม", "โดย",
        // ใ (leading vowel)
        "ใช่", "ใหญ่", "ใหม่", "ใกล้", "ใคร", "ใช้ได้", "ใจ",
        // ไ (leading vowel)
        "ไม่", "ไม่เป็นไร", "ไม่เป็นไรครับ", "ไป", "ได้", "ไทย", "ไปไหน", "ไปเที่ยว", "ได้เลยครับ", "ไหน", "ไหม"
    ]

    private static let nextWordBigrams: [String: [String]] = [
        "สวัสดี": ["ครับ", "ค่ะ", "ครับผม", "ตอนเช้า", "นะครับ"],
        "ขอบคุณ": ["ครับ", "ค่ะ", "มาก", "มากครับ", "นะครับ"],
        "ขอโทษ": ["ครับ", "ค่ะ", "นะครับ", "ด้วย", "จริงๆ"],
        "ไม่": ["เป็นไร", "ได้", "มี", "ใช่", "รู้"],
        "ผม": ["ชื่อ", "มาจาก", "อยาก", "จะ", "กำลัง"],
        "ดิฉัน": ["ชื่อ", "มาจาก", "อยาก", "จะ", "กำลัง"],
        "ฉัน": ["อยาก", "จะ", "กำลัง", "ชอบ", "ไม่"],
        "คุณ": ["ชื่อ", "สบายดี", "อยู่", "กำลัง", "ต้องการ"],
        "กรุงเทพ": ["มหานคร"],
        "ไป": ["ไหน", "ด้วย", "กัน", "กินข้าว", "ทำงาน"],
        "กำลัง": ["จะ", "ทำ", "ไป", "ดู", "คิด"],
        "ปีนี้": ["มีอายุ", "อายุ", "ผม", "เรา", "จะ"],
        "วันนี้": ["อากาศดี", "ว่างไหม", "จะไป", "มีประชุม", "เป็นยังไง"],
        "พรุ่งนี้": ["เจอกัน", "จะไป", "ว่างไหม", "ตอนเช้า", "มีประชุม"],
        "เมื่อวาน": ["นี้", "ไป", "ได้", "มี", "เห็น"],
        "ตอนนี้": ["อยู่", "กำลัง", "ว่าง", "เป็น", "มี"],
        "กิน": ["ข้าว", "อะไร", "ด้วยกัน", "แล้ว", "ไหม"],
        "อยาก": ["ไป", "กิน", "รู้", "จะ", "ได้"],
        "ช่วย": ["หน่อย", "ดูให้หน่อย", "ส่ง", "แนะนำ", "อธิบาย"],
        "สบายดี": ["ครับ", "ค่ะ", "ไหม", "ไหมครับ", "ไหมค่ะ"],
        "ยินดี": ["ครับ", "ค่ะ", "ที่ได้รู้จัก", "ต้อนรับ", "ด้วย"],
        "เข้าใจ": ["แล้ว", "แล้วครับ", "แล้วค่ะ", "ไหม", "ดี"],
        "ราคา": ["เท่าไหร่", "กี่บาท", "พิเศษ", "ถูก", "แพง"],
        "อยู่": ["ที่ไหน", "บ้าน", "กรุงเทพ", "ไทย", "ไหม"],
        "ทำงาน": ["อยู่", "ที่ไหน", "หนัก", "เสร็จ", "เรียบร้อย"],
        "ส่ง": ["ให้", "ข้อความ", "รูป", "ไฟล์", "แล้ว"],
        "รอ": ["สักครู่", "หน่อย", "ก่อน", "อยู่ที่", "ได้เลย"],
        "ติดต่อ": ["กลับ", "ได้", "สอบถาม", "ทาง", "เจ้าหน้าที่"],
        "สอบถาม": ["ข้อมูล", "เพิ่มเติม", "ราคา", "รายละเอียด", "หน่อย"]
    ]
}
