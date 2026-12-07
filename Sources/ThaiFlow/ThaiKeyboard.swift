import Foundation

/// Native Apple macOS Thai Kedmanee (เกษมณี) hardware keyCode -> character layout.
/// Verified against `com.apple.keylayout.Thai`.
enum ThaiKeyboardLayout {
    struct KeyPair {
        let normal: String
        let shifted: String
    }

    static let keyMap: [UInt16: KeyPair] = [
        // Row 1: Number row (` 1 2 3 4 5 6 7 8 9 0 - =)
        50: KeyPair(normal: "-", shifted: "%"),
        18: KeyPair(normal: "ๅ", shifted: "+"),
        19: KeyPair(normal: "/", shifted: "๑"),
        20: KeyPair(normal: "_", shifted: "๒"),
        21: KeyPair(normal: "ภ", shifted: "๓"),
        23: KeyPair(normal: "ถ", shifted: "๔"),
        22: KeyPair(normal: "\u{0E38}", shifted: "\u{0E39}"), // ุ / ู
        26: KeyPair(normal: "\u{0E36}", shifted: "฿"),        // ึ / ฿
        28: KeyPair(normal: "ค", shifted: "๕"),
        25: KeyPair(normal: "ต", shifted: "๖"),
        29: KeyPair(normal: "จ", shifted: "๗"),
        27: KeyPair(normal: "ข", shifted: "๘"),
        24: KeyPair(normal: "ช", shifted: "๙"),

        // Row 2: Top letter row (Q W E R T Y U I O P [ ] \)
        12: KeyPair(normal: "ๆ", shifted: "๐"),
        13: KeyPair(normal: "ไ", shifted: "\""),
        14: KeyPair(normal: "\u{0E33}", shifted: "ฎ"),        // ำ / ฎ
        15: KeyPair(normal: "พ", shifted: "ฑ"),
        17: KeyPair(normal: "ะ", shifted: "ธ"),
        16: KeyPair(normal: "\u{0E31}", shifted: "\u{0E4D}"), // ั / ํ
        32: KeyPair(normal: "\u{0E35}", shifted: "\u{0E4A}"), // ี / ๊
        34: KeyPair(normal: "ร", shifted: "ณ"),
        31: KeyPair(normal: "น", shifted: "ฯ"),
        35: KeyPair(normal: "ย", shifted: "ญ"),
        33: KeyPair(normal: "บ", shifted: "ฐ"),
        30: KeyPair(normal: "ล", shifted: ","),
        42: KeyPair(normal: "ฃ", shifted: "ฅ"),

        // Row 3: Home letter row (A S D F G H J K L ; ')
        0:  KeyPair(normal: "ฟ", shifted: "ฤ"),
        1:  KeyPair(normal: "ห", shifted: "ฆ"),
        2:  KeyPair(normal: "ก", shifted: "ฏ"),
        3:  KeyPair(normal: "ด", shifted: "โ"),
        5:  KeyPair(normal: "เ", shifted: "ฌ"),
        4:  KeyPair(normal: "\u{0E49}", shifted: "\u{0E47}"), // ้ / ็
        38: KeyPair(normal: "\u{0E48}", shifted: "\u{0E4B}"), // ่ / ๋
        40: KeyPair(normal: "า", shifted: "ษ"),
        37: KeyPair(normal: "ส", shifted: "ศ"),
        41: KeyPair(normal: "ว", shifted: "ซ"),
        39: KeyPair(normal: "ง", shifted: "."),

        // Row 4: Bottom letter row (Z X C V B N M , . /)
        6:  KeyPair(normal: "ผ", shifted: "("),
        7:  KeyPair(normal: "ป", shifted: ")"),
        8:  KeyPair(normal: "แ", shifted: "ฉ"),
        9:  KeyPair(normal: "อ", shifted: "ฮ"),
        11: KeyPair(normal: "\u{0E34}", shifted: "\u{0E3A}"), // ิ / ฺ
        45: KeyPair(normal: "\u{0E37}", shifted: "\u{0E4C}"), // ื / ์
        46: KeyPair(normal: "ท", shifted: "?"),
        43: KeyPair(normal: "ม", shifted: "ฒ"),
        47: KeyPair(normal: "ใ", shifted: "ฬ"),
        44: KeyPair(normal: "ฝ", shifted: "ฦ")
    ]

    static func character(forKeyCode keyCode: UInt16, shift: Bool) -> String? {
        guard let pair = keyMap[keyCode] else { return nil }
        return shift ? pair.shifted : pair.normal
    }

    /// Maps hardware digit keys 1..5 to candidate indices 0..4 when pressed with Option (⌥1–⌥5).
    static func optionDigitIndex(forKeyCode keyCode: UInt16) -> Int? {
        switch keyCode {
        case 18: return 0 // 1
        case 19: return 1 // 2
        case 20: return 2 // 3
        case 21: return 3 // 4
        case 23: return 4 // 5
        default: return nil
        }
    }
}
