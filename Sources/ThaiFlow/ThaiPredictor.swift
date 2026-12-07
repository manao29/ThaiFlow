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
        guard thaiRun.count >= 2 else { return [] }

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
            // Check if the accepted phrase ends with a known bigram trigger
            let sortedKeys = Self.nextWordBigrams.keys.sorted { $0.count > $1.count }
            if let suffixKey = sortedKeys.first(where: { clean.hasSuffix($0) }),
               let hits = Self.nextWordBigrams[suffixKey] {
                nextWords = hits
            }
        }

        // Also offer any custom hotword that wasn't just typed if bigrams are empty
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
        var orderedWords: [String] = []
        var seen = Set<String>()

        func appendIfValid(_ candidate: String) {
            let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.hasPrefix(prefix),
                  trimmed.count > prefix.count,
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
            .filter { $0.key.hasPrefix(prefix) && $0.key.count > prefix.count }
            .sorted { $0.value > $1.value }
        for (word, _) in learnedMatches {
            appendIfValid(word)
        }

        // Layer 2: Curated conversational core lexicon
        for word in Self.coreLexicon where word.hasPrefix(prefix) {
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
                    .filter { $0.hasPrefix(prefix) && $0.count > prefix.count && $0.count <= 18 }
                    .sorted { $0.count < $1.count }
                for item in filtered {
                    appendIfValid(item)
                    if orderedWords.count >= limit * 2 { break }
                }
            }
        }

        return orderedWords.prefix(limit).map { word in
            ThaiCandidate(
                id: word,
                word: word,
                matchedPrefix: prefix,
                replacementSuffix: String(word.dropFirst(prefix.count)),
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
            guard s.count >= 2, seen.insert(s).inserted else { return }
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

        // Also try sliding suffix lengths (longest first, >= 2 chars) so partial words mid-typing match reliably
        let maxSlice = min(12, thaiRun.count)
        if maxSlice >= 2 {
            for length in stride(from: maxSlice, through: 2, by: -1) {
                add(String(thaiRun.suffix(length)))
            }
        }

        return candidates.sorted { $0.count > $1.count }
    }

    private func isThaiCharacter(_ ch: Character) -> Bool {
        guard let first = ch.unicodeScalars.first else { return false }
        return (0x0E01...0x0E4E).contains(first.value)
    }

    // MARK: - Curated Everyday Thai Lexicon & Next-Word Bigrams

    private static let coreLexicon: [String] = [
        // Greetings & polite essentials
        "สวัสดี", "สวัสดีครับ", "สวัสดีค่ะ", "สวัสดีตอนเช้า", "สวัสดีตอนบ่าย", "สวัสดีตอนเย็น",
        "ขอบคุณ", "ขอบคุณครับ", "ขอบคุณค่ะ", "ขอบคุณมาก", "ขอบคุณมากครับ", "ขอบคุณมากค่ะ",
        "ขอโทษ", "ขอโทษครับ", "ขอโทษค่ะ", "ขออภัย", "ไม่เป็นไร", "ไม่เป็นไรครับ", "ไม่เป็นไรค่ะ",
        "ยินดีครับ", "ยินดีค่ะ", "ยินดีที่ได้รู้จัก", "ยินดีต้อนรับ",
        "สบายดีไหม", "สบายดีครับ", "สบายดีค่ะ", "ได้เลยครับ", "ได้เลยค่ะ", "ได้เลยครับผม",
        "ครับผม", "นะครับ", "นะคะ", "ตกลงครับ", "ตกลงค่ะ", "เข้าใจแล้ว", "เข้าใจแล้วครับ",

        // Pronouns & common starters
        "ผมชื่อ", "ผมมาจาก", "ดิฉันชื่อ", "ดิฉันมาจาก", "คุณชื่ออะไร", "คุณสบายดีไหม",
        "พวกเรา", "ทุกคน", "ตัวเอง", "เพื่อนๆ", "ครอบครัว", "ผู้ใหญ่", "เด็กๆ",

        // Places & Thailand geography
        "กรุงเทพมหานคร", "กรุงเทพฯ", "กรุงเทพ", "ประเทศไทย", "ภาษาไทย", "คนไทย", "อาหารไทย",
        "เชียงใหม่", "ภูเก็ต", "พัทยา", "ชลบุรี", "ขอนแก่น", "หาดใหญ่", "อยุธยา", "สุขุมวิท",
        "สีลม", "สยาม", "อโศก", "ทองหล่อ", "เอกมัย", "รัชดา", "ลาดพร้าว", "ดอนเมือง", "สุวรรณภูมิ",

        // Time & numbers
        "วันนี้", "พรุ่งนี้", "เมื่อวาน", "มะรืนนี้", "ตอนนี้", "เดี๋ยวนี้", "เมื่อกี้", "สักครู่",
        "ปีนี้", "ปีหน้า", "ปีที่แล้ว", "เดือนนี้", "เดือนหน้า", "สัปดาห์นี้", "อาทิตย์หน้า",
        "ตอนเช้า", "ตอนเที่ยง", "ตอนบ่าย", "ตอนเย็น", "ตอนกลางคืน", "ทุกวัน", "ตลอดเวลา",
        "ชั่วโมง", "นาที", "วินาที", "เท่าไหร่", "กี่โมง", "กี่บาท", "มีอายุ",

        // Everyday verbs & conversation
        "ทำงาน", "ประชุม", "นัดหมาย", "เดินทาง", "กลับบ้าน", "ไปเที่ยว", "พักผ่อน", "ออกกำลังกาย",
        "กินข้าว", "รับประทาน", "ดื่มกาแฟ", "สั่งอาหาร", "จ่ายเงิน", "โอนเงิน", "สแกนจ่าย",
        "ติดต่อ", "สอบถาม", "แนะนำ", "ช่วยเหลือ", "อธิบาย", "ตรวจสอบ", "ยืนยัน", "ยกเลิก",
        "แก้ไข", "ปรับปรุง", "พัฒนา", "ออกแบบ", "ทดสอบ", "ส่งข้อความ", "โทรศัพท์",
        "อ่านหนังสือ", "เขียนโปรแกรม", "เรียนภาษาไทย", "ฟังเพลง", "ดูหนัง", "ถ่ายรูป",
        "ต้องการ", "อยากจะ", "กำลังจะ", "น่าจะ", "อาจจะ", "ควรจะ", "สามารถ", "เรียบร้อย",
        "สำเร็จ", "พร้อมแล้ว", "รอสักครู่", "ช่วยหน่อย", "ดูให้หน่อย", "ส่งให้หน่อย",

        // Question & connector words
        "อะไร", "ที่ไหน", "เมื่อไหร่", "ทำไม", "อย่างไร", "ยังไง", "ใคร", "อันไหน",
        "แต่ว่า", "เพราะว่า", "ดังนั้น", "ฉะนั้น", "เพราะฉะนั้น", "นอกจากนี้", "หลังจากนั้น",
        "อย่างไรก็ตาม", "แล้วก็", "หรือว่า", "ถ้าหาก", "ถึงแม้ว่า", "สำหรับ", "เกี่ยวกับ",

        // Nouns: daily life, tech, travel, work
        "มหาวิทยาลัย", "โรงเรียน", "โรงพยาบาล", "โรงแรม", "สนามบิน", "สถานีรถไฟ", "รถไฟฟ้า",
        "ร้านอาหาร", "ร้านกาแฟ", "ห้างสรรพสินค้า", "ตลาดนัด", "สำนักงาน", "บริษัท", "องค์กร",
        "คอมพิวเตอร์", "อินเทอร์เน็ต", "แอปพลิเคชัน", "โปรแกรม", "ซอฟต์แวร์", "คีย์บอร์ด",
        "เอกสาร", "รายละเอียด", "ข้อมูล", "ปัญหา", "คำถาม", "คำตอบ", "ความหมาย", "ความเห็น",
        "อากาศดี", "อากาศร้อน", "ฝนตก", "รถติด", "อร่อยมาก", "สวยงาม", "น่ารัก", "สำคัญมาก",
        "ราคาถูก", "ราคาแพง", "คุณภาพดี", "บริการดี", "ปลอดภัย", "สะดวกสบาย", "รวดเร็ว"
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
