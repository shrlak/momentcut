import Foundation

/// The six kinds of events. The raw values are also the server's `eventType`.
public enum EventKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case wedding, church, company, birthday, club, other

    /// Background and accent colour, "#rrggbb".
    public struct Colors: Equatable, Hashable, Sendable {
        public var background: String
        public var accent: String
        public init(_ background: String, _ accent: String) { self.background = background; self.accent = accent }
    }

    public var id: String { rawValue }

    /// The Korean name, also the name of an event without one.
    var korean: String {
        switch self {
        case .wedding: "결혼식"
        case .church: "교회"
        case .company: "회사 행사"
        case .birthday: "생일 파티"
        case .club: "동아리"
        case .other: "기타"
        }
    }
    public var name: String { L(korean) }

    /// Example name in the empty field and in the preview.
    public var placeholder: String {
        switch self {
        case .wedding: L("민지 ♥ 준호")
        case .church: L("청년부 겨울 수련회")
        case .company: L("2027 신년회")
        case .birthday: L("지우의 열 번째 생일")
        case .club: L("사진 동아리 정기전")
        case .other: L("우리들의 모임")
        }
    }

    /// Three phrases to pick from, as Korean keys; the first one fills the field.
    static let phraseKeys: [EventKind: [String]] = [
        .wedding: ["오래오래 행복하게", "두 사람의 첫 페이지", "함께라서 좋은 날"],
        .church: ["감사와 기쁨으로", "함께 예배하는 기쁨", "사랑으로 하나 되어"],
        .company: ["함께 만든 한 해", "다음 목표를 향해", "우리 팀 최고"],
        .birthday: ["생일 축하해요", "오늘의 주인공", "행복한 하루"],
        .club: ["우리 동아리 파이팅", "함께라서 즐거운 날", "오늘을 기억해요"],
        .other: ["오늘을 기억해요", "함께한 순간", "반가운 얼굴들"],
    ]
    public var phrases: [String] { Self.phraseKeys[self]!.map { L($0) } }
    /// True for a phrase the app put there itself, in either language: it may be replaced when the kind changes.
    public func suggested(_ phrase: String) -> Bool { phrases.contains(phrase) || Self.phraseKeys[self]!.contains(phrase) }

    /// Four colour pairs; the first one is the kind's own.
    public var swatches: [Colors] {
        switch self {
        case .wedding: [Colors("#f8f3e9", "#a9843a"), Colors("#ffffff", "#8c7a5b"), Colors("#f3ecef", "#9b5a6c"), Colors("#1f2a44", "#d9b873")]
        case .church: [Colors("#f7f5ef", "#4a5f8f"), Colors("#fbf8f1", "#7a6a3c"), Colors("#eef3f0", "#3f6b57"), Colors("#20264a", "#e7d9a8")]
        case .company: [Colors("#ffffff", "#1f4ea8"), Colors("#f4f5f7", "#111827"), Colors("#ffffff", "#c8202f"), Colors("#0f172a", "#38bdf8")]
        case .birthday: [Colors("#fff0f4", "#d0457a"), Colors("#fff8e6", "#e0782a"), Colors("#eef6ff", "#4b6fd6"), Colors("#2a1840", "#ffb3d1")]
        case .club: [Colors("#eef5ff", "#2a6f9e"), Colors("#f1fbf4", "#2a7a5a"), Colors("#fff6e8", "#c0581f"), Colors("#151a3a", "#f2c14e")]
        case .other: [Colors("#1c2147", "#f2c14e"), Colors("#ffffff", "#5a2558"), Colors("#f7f1e6", "#c0283a"), Colors("#0b1230", "#8fd3ff")]
        }
    }
    public var colors: Colors { swatches[0] }

    /// Title font of the frame.
    var font: String {
        switch self {
        case .wedding, .other: "serif"
        case .church, .company: "myeongjo"
        case .birthday: "gaegu"
        case .club: "jua"
        }
    }
    /// Background music that fits the event (the frame carries it as `mood`).
    public var mood: String {
        switch self {
        case .wedding: "elegant"
        case .church: "calm"
        case .company, .club: "bright"
        case .birthday: "party"
        case .other: "cozy"
        }
    }
}

/// Cleans what people type. Lengths count UTF-16 units like the website and the server do.
public enum EventText {
    /// Control characters and < > become a space, spaces are joined, the ends are trimmed, at most `limit` long. A character is never cut in half.
    public static func clean(_ text: String, _ limit: Int) -> String {
        let plain = String(String.UnicodeScalarView(text.unicodeScalars.map { $0.value < 32 || $0.value == 127 || $0 == "<" || $0 == ">" ? " " : $0 }))
        return cut(plain.split(whereSeparator: \.isWhitespace).joined(separator: " "), limit)
    }
    /// The beginning of a text, at most `limit` long.
    public static func cut(_ text: String, _ limit: Int) -> String {
        var out = "", used = 0
        for character in text {
            used += character.utf16.count
            if used > limit { break }
            out.append(character)
        }
        return out
    }
    /// Without the # in front and without spaces, at most 20 long.
    public static func hashtag(_ text: String) -> String {
        cut(String(clean(text, 21).drop { $0 == "#" }).filter { !$0.isWhitespace }, 20)
    }
    /// "2026-12-25", or "" when it is not a date in this form.
    public static func date(_ text: String) -> String { text.wholeMatch(of: #/[0-9]{4}-[0-9]{2}-[0-9]{2}/#) == nil ? "" : text }
    /// "2026-12-25" → "2026.12.25"
    public static func dotted(_ date: String) -> String { Self.date(date).replacingOccurrences(of: "-", with: ".") }
    /// "#rrggbb" in small letters, or the other colour when it is not one.
    public static func hex(_ text: String, or other: String) -> String { text.wholeMatch(of: #/\#[0-9a-fA-F]{6}/#) == nil ? other : text.lowercased() }
    /// A name that is safe in a file: "민지 준호" → "민지-준호".
    public static func fileName(_ text: String) -> String {
        let plain = String(String.UnicodeScalarView(text.unicodeScalars.filter { $0.value > 31 && !"\\/:*?\"<>|".unicodeScalars.contains($0) }))
        var out = "", gap = false
        for character in plain {
            if !character.isWhitespace { out.append(character) } else if !gap { out.append("-") }
            gap = character.isWhitespace
        }
        let name = cut(out, 40)
        return name.isEmpty ? "momentcut" : name
    }
    /// A new id: time and chance in base 36, the form the website uses ("mb2k9x1z4f7a0c").
    static func newID() -> String {
        String(Int(Date().timeIntervalSince1970 * 1000), radix: 36) + (0..<6).map { _ in String("0123456789abcdefghijklmnopqrstuvwxyz".randomElement()!) }.joined()
    }
}
