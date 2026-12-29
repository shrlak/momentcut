import Foundation

/// 엽서 · 초대장 · 감사 카드 (js/cards.js).
public enum CardKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case postcard, invite, thanks
    public var id: Self { self }
    public var name: String { switch self { case .postcard: L("엽서"); case .invite: L("초대장"); case .thanks: L("감사 카드") } }
    /// Size of one side in inches.
    public var inches: (width: Double, height: Double) { self == .postcard ? (6, 4) : (5, 7) }
    public var isFolded: Bool { self != .postcard }
    public var sides: [CardPage] { isFolded ? [.cover, .inside] : [.front, .back] }
    /// What goes on paper: the two sides of a postcard, or two sheets of double width that are folded in the middle.
    public var sheets: [CardPage] { isFolded ? [.sheetOut, .sheetIn] : [.front, .back] }
    public var fields: [CardField] {
        switch self {
        case .postcard: [.title, .line, .to, .message, .from]
        case .invite: [.title, .line, .message, .when, .where, .memo, .from]
        case .thanks: [.title, .to, .message, .from]
        }
    }
    public var sizeText: String { isFolded ? L("5×7인치 접는 카드 · 펼치면 10×7인치") : L("6×4인치 엽서") }
}

/// A side of a card or a print sheet. The raw values are the names in the drawing code and in file names.
public enum CardPage: String, Sendable, Identifiable {
    case front, back, cover, inside, sheetOut = "sheet-out", sheetIn = "sheet-in"
    public var id: Self { self }
    public var name: String {
        switch self { case .front: L("앞면"); case .back: L("뒷면"); case .cover, .sheetOut: L("겉면"); case .inside, .sheetIn: L("안쪽") }
    }
    /// Pixels at 300 dots per inch.
    public func pixels(_ kind: CardKind) -> (width: Int, height: Int) {
        let w = Int(kind.inches.width * 300), h = Int(kind.inches.height * 300)
        return (self == .sheetOut || self == .sheetIn ? w * 2 : w, h)
    }
}

public enum CardField: String, Codable, CaseIterable, Sendable, Identifiable {
    case title, line, to, from, message, when, `where`, memo
    public var id: Self { self }
    public var label: String {
        switch self {
        case .title: L("제목"); case .line: L("작은 글"); case .to: L("받는 사람"); case .from: L("보내는 사람")
        case .message: L("메시지"); case .when: L("언제"); case .where: L("어디서"); case .memo: L("메모")
        }
    }
    public var length: Int {
        switch self { case .title: 24; case .line, .when: 40; case .to, .from: 20; case .message: 240; case .where: 50; case .memo: 60 }
    }
    /// An example for fields without a ready-made text.
    public var example: String {
        switch self {
        case .when: L("예: 1월 11일 토요일 저녁 6시")
        case .where: L("예: 우리 집 / ○○카페 2층")
        case .memo: L("예: 오는지 1월 5일까지 알려 주세요")
        default: ""
        }
    }
    /// The side that shows this field.
    public var side: Int { self == .title || self == .line ? 0 : 1 }
}

/// Colours, decoration and texts of one occasion. The colours are printed on the card; they are not colours of the app.
public struct CardTemplate: Identifiable, Equatable, Sendable {
    public let id: String
    let korean: String
    public let paper, ink, accent: String
    /// Decoration along the edges: snow, knots, hearts, dots, waves, confetti, stars, leaves or ribbon.
    public let motif: String
    let title, line, message: String
    public var name: String { L(korean) }
    /// The ready-made text of a field in the app's language.
    public func text(_ field: CardField) -> String {
        let korean = switch field { case .title: title; case .line: line; case .message: message; default: "" }
        return korean.isEmpty ? "" : Localizer.shared.text(korean, [])
    }

    public static func all(_ kind: CardKind) -> [CardTemplate] {
        func t(_ id: String, _ name: String, _ paper: String, _ ink: String, _ accent: String, _ motif: String, _ title: String, _ line: String, _ message: String) -> CardTemplate {
            CardTemplate(id: id, korean: name, paper: paper, ink: ink, accent: accent, motif: motif, title: title, line: line, message: message)
        }
        switch kind {
        case .postcard: return [
            t("xmas", "크리스마스", "#fbf6ec", "#7d1220", "#1f7048", "snow", "Merry Christmas", "따뜻한 크리스마스 보내요", "올해도 고마웠어요. 행복한 크리스마스 보내요!"),
            t("ny", "새해 인사", "#f7efe0", "#9b1b25", "#c48c28", "knots", "새해 복 많이 받으세요", "올해도 잘 부탁해요", "새해에는 늘 건강하고 좋은 일만 가득하길 바라요."),
            t("love", "사랑해요", "#fff1f4", "#a3194f", "#e8487a", "hearts", "With Love", "함께라서 좋아요", "같이 찍은 오늘, 오래오래 기억할게요."),
            t("daily", "안부", "#f4f7fb", "#22345f", "#5a8fd0", "dots", "잘 지내요?", "오늘의 우리", "문득 생각나서 엽서를 보내요. 곧 또 봐요!"),
            t("travel", "여행", "#eef8f6", "#145a5a", "#e39a3b", "waves", "Greetings from", "여기서 인사를 보내요", "여기는 날씨가 정말 좋아요. 다음엔 같이 와요!")]
        case .invite: return [
            t("party", "생일 파티", "#fff6ea", "#8a2a5a", "#e8487a", "confetti", "생일 파티에 초대해요", "함께 축하해 주세요", "맛있는 것 먹고 사진도 찍어요. 꼭 와 주세요!"),
            t("gather", "모임", "#f3f6fb", "#22345f", "#f2a93b", "stars", "우리 모여요", "편하게 놀러 오세요", "오랜만에 다 같이 얼굴 봐요."),
            t("wedding", "결혼식", "#fbf8f2", "#5b4a33", "#b9975b", "leaves", "저희 결혼합니다", "소중한 날에 함께해 주세요", "서로를 아끼며 살아가겠습니다. 오셔서 축복해 주세요."),
            t("event", "행사", "#f2f5f0", "#1f4f36", "#3a8f62", "ribbon", "초대합니다", "함께해 주세요", "즐거운 시간을 준비했어요.")]
        case .thanks: return [
            t("thanks", "고마워요", "#fdf7ee", "#6b3a1e", "#e39a3b", "dots", "Thank You", "정말 고마워요", "덕분에 행복한 하루였어요. 진심으로 고마워요."),
            t("congrats", "축하해요", "#f4f1fb", "#3a1f78", "#f2c14e", "confetti", "축하해요!", "", "정말 수고 많았어요. 앞으로도 응원할게요!"),
            t("teacher", "감사합니다", "#f3f8f1", "#24553a", "#c8202f", "leaves", "감사합니다", "", "늘 따뜻하게 가르쳐 주셔서 감사합니다."),
            t("family", "사랑해요", "#fff3f1", "#8a1f2e", "#e8627c", "hearts", "사랑해요", "", "늘 곁에 있어 줘서 고마워요. 사랑해요.")]
        }
    }
}

/// What a card says: kind, occasion and the person's own texts. The own texts belong to the kind, so they stay when the occasion changes.
public struct CardDesign: Codable, Equatable, Sendable {
    public var kind: CardKind
    /// Always a template of `kind`; see `template`.
    public var tpl: String
    /// Own texts: kind → field → text.
    public private(set) var f: [String: [String: String]] = [:]

    public init(kind: CardKind = .postcard, template: String? = nil) {
        self.kind = kind; tpl = template ?? CardTemplate.all(kind)[0].id
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = (try? c.decode(CardKind.self, forKey: .kind)) ?? .postcard
        tpl = (try? c.decode(String.self, forKey: .tpl)) ?? ""
        f = (try? c.decode([String: [String: String]].self, forKey: .f)) ?? [:]
    }
    /// The card that fits an edition when nobody has chosen one yet.
    public init(edition: String) {
        switch edition {
        case "xmas": self.init(kind: .postcard, template: "xmas")
        case "ny": self.init(kind: .postcard, template: "ny")
        case "val": self.init(kind: .postcard, template: "love")
        case "grad": self.init(kind: .thanks, template: "congrats")
        case "bday": self.init(kind: .invite, template: "party")
        default: self.init(kind: .postcard, template: "daily")
        }
    }

    public var template: CardTemplate { let all = CardTemplate.all(kind); return all.first { $0.id == tpl } ?? all[0] }
    public func own(_ field: CardField) -> String { f[kind.rawValue]?[field.rawValue] ?? "" }
    public mutating func setOwn(_ field: CardField, _ text: String) {
        // Line breaks stay, other control characters go.
        let clean = String(String.UnicodeScalarView(text.unicodeScalars.filter { $0 == "\n" || ($0.value >= 32 && $0.value != 127) }))
        f[kind.rawValue, default: [:]][field.rawValue] = KeepsakeText.limited(clean, field.length)
    }
    /// What is printed: the own text, or the ready-made one while the field is empty.
    public func text(_ field: CardField) -> String { let own = own(field); return own.isEmpty ? template.text(field) : own }
}
