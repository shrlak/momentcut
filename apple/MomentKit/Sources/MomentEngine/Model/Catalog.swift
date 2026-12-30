import Foundation

/// The option lists of the frame editor (filters, fonts, decorations, borders, stickers) and the shape of a background and a preset.
/// Names are Korean, the key language of the app's text table. `edition` nil means: offered in every edition.

public protocol EditionItem {
    var edition: String? { get }
}

/// One choice in a decoration, date or border list.
public struct FrameOption: Identifiable, EditionItem, Sendable {
    public let id: String
    public let edition: String?
    public let name: String
    init(_ id: String, _ name: String, _ edition: String? = nil) {
        self.id = id
        self.name = name
        self.edition = edition
    }
}

/// A photo filter. `p` nil is the original picture.
public struct PhotoFilter: Identifiable, Sendable {
    /// Brightness, contrast, saturation, factors for red, green and blue, and how far black is lifted.
    public struct Params: Equatable, Sendable {
        public var b: Double
        public var c: Double
        public var s: Double
        public var rm: Double
        public var gm: Double
        public var bm: Double
        public var lift: Double
        public init(b: Double, c: Double, s: Double, rm: Double, gm: Double, bm: Double, lift: Double) {
            self.b = b
            self.c = c
            self.s = s
            self.rm = rm
            self.gm = gm
            self.bm = bm
            self.lift = lift
        }
    }
    public let id: String
    public let name: String
    public let p: Params?
}

/// A title font: `f` is the canvas font with "{s}" for the size, `m` evens out how big the font looks.
public struct TitleFont: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let f: String
    public let m: Double
}

/// A frame background. `title` and `text` are the text colours that go with it (nil for the free colour).
public struct Background: Identifiable, EditionItem {
    public let id: String
    public let edition: String?
    public let name: String
    public let title: String?
    public let text: String?
    /// false: usable in every edition, but not shown in the background pickers (official frames)
    public let listed: Bool
    /// true: only used through its own control ("my photo")
    public let hidden: Bool
    let draw: (Canvas2D, StripLayout, @escaping Rand, FrameConfig, (any CanvasImage)?) -> Void

    init(id: String, edition: String? = nil, name: String, title: String?, text: String?, listed: Bool = true, hidden: Bool = false,
         draw: @escaping (Canvas2D, StripLayout, @escaping Rand, FrameConfig, (any CanvasImage)?) -> Void) {
        self.id = id
        self.edition = edition
        self.name = name
        self.title = title
        self.text = text
        self.listed = listed
        self.hidden = hidden
        self.draw = draw
    }
}

/// A finished frame design.
public struct Preset: Identifiable, EditionItem, Sendable {
    public let id: String
    public let edition: String?
    /// true: one of the plain frames that are free and have no season
    public let basic: Bool
    public let name: String
    public let bg: String
    public let top: [String]
    public let corner: String
    public let bottom: String
    public let border: String
    public let borderColor: String
    public let titleFont: String

    init(id: String, edition: String? = nil, basic: Bool = false, name: String, bg: String, top: [String], corner: String, bottom: String,
         border: String, borderColor: String, titleFont: String) {
        self.id = id
        self.edition = edition
        self.basic = basic
        self.name = name
        self.bg = bg
        self.top = top
        self.corner = corner
        self.bottom = bottom
        self.border = border
        self.borderColor = borderColor
        self.titleFont = titleFont
    }
}

/// The items of a list that belong to an edition or to all of them.
public func forEd<T: EditionItem>(_ arr: [T], _ ed: String) -> [T] {
    arr.filter { $0.edition == nil || $0.edition == ed }
}

public let FILTERS: [PhotoFilter] = [
    PhotoFilter(id: "none", name: "원본", p: nil),
    PhotoFilter(id: "soft", name: "뽀샤시", p: .init(b: 16, c: 0.88, s: 1.06, rm: 1.02, gm: 1, bm: 1.01, lift: 10)),
    PhotoFilter(id: "warm", name: "따뜻하게", p: .init(b: 6, c: 1.02, s: 1.1, rm: 1.08, gm: 1.02, bm: 0.9, lift: 4)),
    PhotoFilter(id: "winter", name: "겨울빛", p: .init(b: 8, c: 1.04, s: 0.9, rm: 0.94, gm: 1, bm: 1.1, lift: 6)),
    PhotoFilter(id: "film", name: "필름", p: .init(b: 0, c: 1.08, s: 0.82, rm: 1.03, gm: 1, bm: 0.95, lift: 22)),
    PhotoFilter(id: "mono", name: "흑백", p: .init(b: 4, c: 1.12, s: 0, rm: 1, gm: 1, bm: 1, lift: 6)),
    PhotoFilter(id: "vintage", name: "빈티지", p: .init(b: -2, c: 0.94, s: 0.68, rm: 1.08, gm: 1, bm: 0.82, lift: 26)),
    PhotoFilter(id: "clear", name: "맑게", p: .init(b: 12, c: 1, s: 1.04, rm: 0.99, gm: 1.01, bm: 1.04, lift: 4)),
    PhotoFilter(id: "cool", name: "차갑게", p: .init(b: 2, c: 1.03, s: 0.95, rm: 0.9, gm: 0.99, bm: 1.12, lift: 4)),
    PhotoFilter(id: "vivid", name: "선명하게", p: .init(b: 0, c: 1.14, s: 1.28, rm: 1, gm: 1, bm: 1, lift: 0)),
]

public let TITLE_FONTS: [TitleFont] = [
    TitleFont(id: "brush", name: "붓글씨", f: "{s}px 'Nanum Brush Script', 'Gaegu', cursive", m: 1.3),
    TitleFont(id: "myeongjo", name: "명조", f: "{s}px 'Song Myung', 'Apple SD Gothic Neo', serif", m: 0.85),
    TitleFont(id: "xmas", name: "장식체", f: "700 {s}px 'Mountains of Christmas', 'Dancing Script', cursive", m: 1.05),
    TitleFont(id: "script", name: "필기체", f: "700 {s}px 'Dancing Script', 'Brush Script MT', cursive", m: 1),
    TitleFont(id: "serif", name: "클래식", f: "italic 700 {s}px 'Playfair Display', Georgia, serif", m: 0.82),
    TitleFont(id: "jua", name: "동글", f: "{s}px 'Jua', 'Apple SD Gothic Neo', sans-serif", m: 0.8),
    TitleFont(id: "gaegu", name: "손글씨", f: "700 {s}px 'Gaegu', 'Apple SD Gothic Neo', sans-serif", m: 0.95),
]

public let TOPS: [FrameOption] = [
    FrameOption("lights", "💡 전구", "xmas"),
    FrameOption("garland", "🌿 가랜드", "xmas"),
    FrameOption("bow", "🎀 리본", "xmas"),
    FrameOption("knit", "🧶 니트 띠", "xmas"),
    FrameOption("moon", "🌙 달", "xmas"),
    FrameOption("obang", "🚩 오방색 깃발", "ny"),
    FrameOption("clouds", "☁️ 구름무늬", "ny"),
    FrameOption("lanterns", "🏮 청사초롱", "ny"),
    FrameOption("kites", "🪁 방패연", "ny"),
    FrameOption("plum", "🌸 매화 가지", "ny"),
    FrameOption("jogakbo", "🧵 조각보 띠", "ny"),
    FrameOption("giwa", "🏠 기와지붕", "ny"),
    FrameOption("norigae", "🎐 노리개", "ny"),
    FrameOption("magpie", "🐦 까치", "ny"),
    FrameOption("v_hearts", "💕 하트 줄", "val"),
    FrameOption("v_lights", "✨ 하트 전구", "val"),
    FrameOption("v_roses", "🌹 장미", "val"),
    FrameOption("v_bunting", "🎀 러브 깃발", "val"),
    FrameOption("v_cupid", "💘 큐피드", "val"),
    FrameOption("g_caps", "🎓 학사모 던지기", "grad"),
    FrameOption("g_pennants", "🚩 학교 깃발", "grad"),
    FrameOption("g_laurel", "🌿 월계수", "grad"),
    FrameOption("g_banner", "🎗️ CLASS OF 리본", "grad"),
    FrameOption("g_confetti", "🎊 꽃가루", "grad"),
    FrameOption("b_balloons", "🎈 풍선", "bday"),
    FrameOption("b_bunting", "🚩 파티 깃발", "bday"),
    FrameOption("b_banner", "🎉 HAPPY BIRTHDAY", "bday"),
    FrameOption("b_streamers", "🎊 리본 줄", "bday"),
    FrameOption("b_candles", "🕯️ 생일 초", "bday"),
    FrameOption("stars", "⭐ 별"),
]

public let CORNERS: [FrameOption] = [
    FrameOption("none", "없음"),
    FrameOption("holly", "🌿 호랑가시", "xmas"),
    FrameOption("snowflake", "❄️ 눈꽃", "xmas"),
    FrameOption("ornament", "🔴 오너먼트", "xmas"),
    FrameOption("bell", "🔔 종", "xmas"),
    FrameOption("pouch", "👛 복주머니", "ny"),
    FrameOption("knot", "🎗️ 매듭", "ny"),
    FrameOption("plum", "🌸 매화", "ny"),
    FrameOption("cloud", "☁️ 구름", "ny"),
    FrameOption("coin", "🪙 엽전", "ny"),
    FrameOption("fan", "🪭 부채", "ny"),
    FrameOption("tal", "🎭 탈", "ny"),
    FrameOption("v_heart", "❤️ 하트", "val"),
    FrameOption("v_rose", "🌹 장미", "val"),
    FrameOption("v_arrow", "💘 하트 화살", "val"),
    FrameOption("v_lock", "🔒 자물쇠", "val"),
    FrameOption("v_wings", "🪽 날개 하트", "val"),
    FrameOption("g_cap", "🎓 학사모", "grad"),
    FrameOption("g_laurel", "🌿 월계관", "grad"),
    FrameOption("g_medal", "🥇 메달", "grad"),
    FrameOption("g_diploma", "📜 졸업장", "grad"),
    FrameOption("g_rosette", "🎖️ 리본 배지", "grad"),
    FrameOption("b_balloon", "🎈 풍선", "bday"),
    FrameOption("b_hat", "🥳 고깔모자", "bday"),
    FrameOption("b_gift", "🎁 선물", "bday"),
    FrameOption("b_cupcake", "🧁 컵케이크", "bday"),
    FrameOption("b_popper", "🎉 폭죽", "bday"),
    FrameOption("star", "⭐ 별"),
]

public let BOTTOMS: [FrameOption] = [
    FrameOption("none", "없음"),
    FrameOption("mcbrand", "Moment Cut 로고·날짜만"),
    FrameOption("snowflakes", "❄️ 눈꽃", "xmas"),
    FrameOption("trees", "🎄 트리", "xmas"),
    FrameOption("candy", "🍭 캔디케인", "xmas"),
    FrameOption("ginger", "🍪 진저맨", "xmas"),
    FrameOption("holly", "🌿 호랑가시", "xmas"),
    FrameOption("gifts", "🎁 선물", "xmas"),
    FrameOption("snowman", "⛄ 눈사람", "xmas"),
    FrameOption("pouch", "👛 복주머니", "ny"),
    FrameOption("saekdong", "🌈 색동 띠", "ny"),
    FrameOption("yut", "🎲 윷", "ny"),
    FrameOption("tteokguk", "🍲 떡국", "ny"),
    FrameOption("plum", "🌸 매화", "ny"),
    FrameOption("kites", "🪁 연", "ny"),
    FrameOption("sheep", "🐑 양띠", "ny"),
    FrameOption("jegi", "🪶 제기", "ny"),
    FrameOption("paengi", "🌀 팽이", "ny"),
    FrameOption("coins", "🪙 엽전", "ny"),
    FrameOption("yakgwa", "🍪 약과", "ny"),
    FrameOption("hanbok", "👘 한복", "ny"),
    FrameOption("magpie", "🐦 까치", "ny"),
    FrameOption("envelope", "✉️ 세뱃돈", "ny"),
    FrameOption("folkgames", "🎲 민속놀이", "ny"),
    FrameOption("v_hearts", "❤️ 하트", "val"),
    FrameOption("v_choco", "🍫 초콜릿", "val"),
    FrameOption("v_roses", "🌹 장미", "val"),
    FrameOption("v_letters", "💌 러브레터", "val"),
    FrameOption("v_teddy", "🧸 곰돌이", "val"),
    FrameOption("v_macaron", "🍬 마카롱", "val"),
    FrameOption("v_candy", "💬 캔디 하트", "val"),
    FrameOption("v_kiss", "💋 입술", "val"),
    FrameOption("g_diplomas", "📜 졸업장", "grad"),
    FrameOption("g_bouquets", "💐 꽃다발", "grad"),
    FrameOption("g_caps", "🎓 학사모", "grad"),
    FrameOption("g_books", "📚 책", "grad"),
    FrameOption("g_medals", "🥇 메달", "grad"),
    FrameOption("g_bells", "🔔 학교 종", "grad"),
    FrameOption("g_trophy", "🏆 트로피", "grad"),
    FrameOption("g_owls", "🦉 부엉이", "grad"),
    FrameOption("g_gowns", "👘 졸업 가운", "grad"),
    FrameOption("b_cake", "🎂 케이크", "bday"),
    FrameOption("b_gifts", "🎁 선물", "bday"),
    FrameOption("b_balloons", "🎈 풍선", "bday"),
    FrameOption("b_cupcakes", "🧁 컵케이크", "bday"),
    FrameOption("b_popper", "🎉 폭죽", "bday"),
    FrameOption("b_ice", "🍦 아이스크림", "bday"),
    FrameOption("b_hats", "🥳 고깔모자", "bday"),
    FrameOption("b_confetti", "🎊 꽃가루", "bday"),
    FrameOption("b_sparkler", "✨ 불꽃", "bday"),
]

public let BORDERS: [FrameOption] = [
    FrameOption("none", "없음"),
    FrameOption("line", "얇은 선"),
    FrameOption("white", "두꺼운 테두리"),
    FrameOption("round", "둥근 모서리"),
    FrameOption("card", "그림자 카드"),
    FrameOption("dash", "스티치"),
]

// Emoji stickers by edition. The last list has no season in it.
public let STICKERS_XMAS: [String] = [
    "🎄", "⭐", "🎅", "🤶", "🦌", "☃️", "⛄", "❄️", "🎁", "🔔", "🍪", "🧦", "🕯️", "🎀", "🍭", "🧣",
    "🧤", "☕", "🍰", "🎉", "💝", "❤️", "🥰", "😘", "😎", "🤍", "✨", "🌟", "💫", "🐻", "🐧", "🦊",
]
public let STICKERS_NY: [String] = [
    "🪁", "🙇", "💰", "🐑", "🐐", "🌸", "🌕", "☀️", "🥟", "🍚", "🥢", "🍊", "🍵", "🎴", "🎲", "🧡",
    "❤️", "💛", "💚", "💙", "✨", "🌟", "🙏", "💪", "🍀", "🥰", "😘", "😎", "😊", "🤍", "🎶", "🎉",
]
public let STICKERS_VAL: [String] = [
    "💘", "💝", "💖", "💗", "💓", "💕", "💞", "❤️", "💟", "🤍", "🌹", "🍫", "💌", "💋", "🧸", "💍",
    "🍓", "🍰", "🥂", "🎀", "💐", "✨", "🌟", "🥰", "😍", "😘", "😚", "🐰", "💑", "🐻", "🦢", "🍒",
]
public let STICKERS_GRAD: [String] = [
    "🎓", "📜", "🏆", "🥇", "🎖️", "🏅", "💐", "🌷", "🌸", "🎉", "🎊", "🥳", "📚", "✏️", "🎒", "🏫",
    "🔔", "⭐", "🌟", "✨", "👏", "💪", "🙌", "🍀", "🎈", "📸", "😎", "🥰", "😊", "🤍", "🦉", "🚀",
]
public let STICKERS_BDAY: [String] = [
    "🎂", "🍰", "🧁", "🎈", "🎉", "🎊", "🥳", "🎁", "🎀", "🕯️", "👑", "🍭", "🍬", "🍦", "🍓", "🍕",
    "🥤", "🎵", "🎶", "⭐", "🌟", "✨", "💖", "💝", "🥰", "😘", "😎", "🐻", "🐶", "🐱", "🦄", "🌈",
]
public let STICKERS_BASIC: [String] = [
    "❤️", "🧡", "💛", "💚", "💙", "💜", "🤍", "🖤", "💖", "💕", "✨", "⭐", "🌟", "💫", "☀️", "🌙",
    "☁️", "🌈", "🌸", "🌷", "🍀", "🎵", "🎶", "📸", "😊", "🥰", "😎", "😘", "🤭", "👍", "✌️", "💯",
]
