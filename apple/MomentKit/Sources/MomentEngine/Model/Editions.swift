import Foundation

/// The editions (seasons) with their texts, start frames and default configurations, and the rules for opening a stored frame.

public struct Edition: Identifiable {
    public let id: String
    public let logo: String
    public let small: String
    public let sub: String
    /// printed at the bottom of the strip when the brand text is empty
    public let brand: String
    /// the preset a new frame starts with
    public let first: String
    public let stickers: [String]
    public let name: String
    public let emoji: String
    public let demo: String
    public let done: String
    /// strips on the start screen: preset, layout, angle in degrees
    public let intro: [(preset: String, layout: String, angle: Double)]
}

public let ED: [String: Edition] = [
    "xmas": Edition(
        id: "xmas", logo: "Moment Cut", small: "크리스마스 네컷", sub: "우리만의 크리스마스 네컷 ❄️", brand: "M O M E N T   C U T", first: "snownight",
        stickers: STICKERS_XMAS, name: "크리스마스", emoji: "🎄", demo: "⛄", done: "🎄",
        intro: [("snownight", "strip", -5), ("tartan", "square", 2), ("pastel", "strip", 4), ("candy", "strip", -3)]
    ),
    "ny": Edition(
        id: "ny", logo: "Moment Cut", small: "설날 네컷", sub: "우리만의 설날 네컷 🪁", brand: "M O M E N T   C U T", first: "hanji",
        stickers: STICKERS_NY, name: "설날", emoji: "🪁", demo: "🙇", done: "🎆",
        intro: [("hanji", "strip", -5), ("hanbok", "square", 2), ("saekdong", "strip", 4), ("moonnight", "strip", -3)]
    ),
    "val": Edition(
        id: "val", logo: "Moment Cut", small: "발렌타인 네컷", sub: "우리만의 발렌타인 네컷 💘", brand: "M O M E N T   C U T", first: "v_blush",
        stickers: STICKERS_VAL, name: "발렌타인", emoji: "💘", demo: "💘", done: "💝",
        intro: [("v_blush", "strip", -5), ("v_wine", "square", 2), ("v_letter", "strip", 4), ("v_candy", "strip", -3)]
    ),
    "grad": Edition(
        id: "grad", logo: "Moment Cut", small: "졸업 네컷", sub: "우리만의 졸업 네컷 🎓", brand: "M O M E N T   C U T", first: "g_navy",
        stickers: STICKERS_GRAD, name: "졸업", emoji: "🎓", demo: "🎓", done: "🎓",
        intro: [("g_navy", "strip", -5), ("g_paper", "square", 2), ("g_confetti", "strip", 4), ("g_chalk", "strip", -3)]
    ),
    "bday": Edition(
        id: "bday", logo: "Moment Cut", small: "생일 네컷", sub: "우리만의 생일 네컷 🎂", brand: "M O M E N T   C U T", first: "b_pink",
        stickers: STICKERS_BDAY, name: "생일", emoji: "🎂", demo: "🎂", done: "🎂",
        intro: [("b_pink", "strip", -5), ("b_night", "square", 2), ("b_frosting", "strip", 4), ("b_confetti", "strip", -3)]
    ),
    "basic": Edition(
        id: "basic", logo: "Moment Cut", small: "일반 네컷", sub: "오늘의 순간을 네 컷에", brand: "M O M E N T   C U T", first: "mc_ivory",
        stickers: STICKERS_BASIC, name: "일반", emoji: "📸", demo: "📸", done: "✨",
        intro: [("mc_ivory", "strip", -5), ("mc_sage", "square", 2), ("mc_blush", "strip", 4), ("mc_ink", "strip", -3)]
    ),
]
public let EDS = ["xmas", "ny", "val", "grad", "bday", "basic"]
public func edOk(_ e: String) -> String { EDS.contains(e) ? e : "xmas" }
/// The edition, "xmas" if there is none with this name.
public func edition(_ e: String) -> Edition { ED[edOk(e)]! }
public func edName(_ e: String) -> String {
    let E = edition(e)
    return E.emoji + " " + E.name
}

/// Backgrounds on which dark decorations and texts are readable.
let LIGHT_BGS: Set<String> = Set(officialLights() + [
    "mcb_ivory", "mcb_sage", "mcb_sky", "mcb_white", "mcb_blush", "mcb_butter",
    "candy", "cream", "whitesnow", "pastel", "hanji", "plum", "kitesky", "saekdong", "munsal", "minhwa",
    "v_blush", "v_letter", "v_gingham", "v_petals", "v_lace", "v_candy",
    "g_paper", "g_confetti", "g_notebook", "g_sky", "g_kraft", "g_bloom",
    "b_pink", "b_confetti", "b_stripe", "b_dots", "b_frosting", "b_mint", "b_rainbow",
])
public func isLight(_ cfg: FrameConfig) -> Bool {
    LIGHT_BGS.contains(cfg.bg) || (cfg.bg == "custom" && lum(cfg.bgColor) > 0.6) || (cfg.bg == "studio" && isLightFx(cfg))
}

// MARK: default configurations
// They are computed each time because their texts depend on the language and the year.

public var DEFAULT_CFG: FrameConfig {
    var c = FrameConfig()
    c.layout = "strip"
    c.preset = "snownight"
    c.bg = "snownight"
    c.bgColor = "#2a4d7a"
    c.top = ["moon"]
    c.corner = "none"
    c.bottom = "snowflakes"
    c.border = "line"
    c.borderColor = "#ffffff"
    c.titleText = "Merry Christmas"
    c.titleFont = "xmas"
    c.titleColor = "#ffffff"
    c.textColor = "#cfe0ff"
    c.message = _t("우리의 크리스마스")
    c.dateOn = true
    c.dateFmt = "dot"
    c.brandOn = true
    c.brandText = "MOMENT CUT"
    c.filter = "none"
    c.edition = "xmas"
    c.mood = ""
    return c
}

public var NY_DEFAULT: FrameConfig {
    var c = DEFAULT_CFG
    c.v = 2
    c.edition = "ny"
    c.preset = "hanji"
    c.bg = "hanji"
    c.top = ["clouds"]
    c.corner = "pouch"
    c.bottom = "pouch"
    c.border = "white"
    c.titleText = _t("새해 복 많이 받으세요")
    c.titleFont = "brush"
    c.titleColor = "#b3121f"
    c.textColor = "#5a4632"
    c.message = nyMessage(nextYear())
    c.brandText = "HAPPY NEW YEAR \(nextYear())"
    return c
}

public var VAL_DEFAULT: FrameConfig {
    var c = DEFAULT_CFG
    c.v = 3
    c.edition = "val"
    c.preset = "v_blush"
    c.bg = "v_blush"
    c.top = ["v_hearts"]
    c.bottom = "v_hearts"
    c.border = "white"
    c.titleText = "Be My Valentine"
    c.titleFont = "script"
    c.titleColor = "#c2185b"
    c.textColor = "#8a3a55"
    c.message = _t("우리의 발렌타인데이")
    c.brandText = "HAPPY VALENTINE'S DAY"
    return c
}

public var GRAD_DEFAULT: FrameConfig {
    var c = DEFAULT_CFG
    c.v = 3
    c.edition = "grad"
    c.preset = "g_navy"
    c.bg = "g_navy"
    c.top = ["g_caps"]
    c.corner = "g_cap"
    c.bottom = "g_diplomas"
    c.border = "line"
    c.borderColor = "#e8b03a"
    c.titleText = "Congratulations"
    c.titleFont = "serif"
    c.titleColor = "#f2c14e"
    c.textColor = "#dfe6f7"
    c.message = gradMessage()
    c.brandText = "CONGRATULATIONS GRADUATE \(gradYear())"
    return c
}

public var BDAY_DEFAULT: FrameConfig {
    var c = DEFAULT_CFG
    c.v = 3
    c.edition = "bday"
    c.preset = "b_pink"
    c.bg = "b_pink"
    c.top = ["b_bunting"]
    c.bottom = "b_cake"
    c.border = "white"
    c.titleText = "Happy Birthday"
    c.titleFont = "script"
    c.titleColor = "#d81b60"
    c.textColor = "#7a3a5a"
    c.message = _t("오늘의 주인공")
    c.brandText = "HAPPY BIRTHDAY"
    c.bdayName = ""
    c.bdayAge = ""
    return c
}

/// The plain ivory frame: its footer is the Moment Cut mark and the date, without title, line or season.
public var BASIC_DEFAULT: FrameConfig {
    var c = DEFAULT_CFG
    c.v = 3
    c.edition = "basic"
    c.preset = "mc_ivory"
    c.bg = "mcb_ivory"
    c.top = []
    c.bottom = "mcbrand"
    c.border = "none"
    c.titleText = ""
    c.titleFont = "serif"
    c.titleColor = "#1f1c2b"
    c.textColor = "#57505d"
    c.message = ""
    return c
}

/// The default configuration of an edition.
public func EDDEF(_ ed: String) -> FrameConfig {
    switch ed {
    case "ny": NY_DEFAULT
    case "val": VAL_DEFAULT
    case "grad": GRAD_DEFAULT
    case "bday": BDAY_DEFAULT
    case "basic": BASIC_DEFAULT
    default: DEFAULT_CFG
    }
}

// MARK: language

/// The default texts of an edition in the current language; nil means the edition has no such text.
func defTexts(_ ed: String, _ c: FrameConfig? = nil) -> (titleText: String?, message: String?) {
    switch ed {
    case "xmas": (nil, _t("우리의 크리스마스"))
    case "ny": (_t("새해 복 많이 받으세요"), nyMessage(nextYear()))
    case "val": (nil, _t("우리의 발렌타인데이"))
    case "grad": (nil, gradMessage())
    case "bday": (nil, bdayTexts(c?.bdayName, c?.bdayAge).message)
    default: (nil, nil)
    }
}

/// After the app language changed: a frame that still shows the default title or line of the other language gets the new one.
/// Text the user typed is never touched. Returns whether something changed. Call it for the open and every stored frame.
@discardableResult
public func relangDefaults(_ c: inout FrameConfig, _ ed: String) -> Bool {
    let now = Engine.language
    let new = defTexts(ed, c)
    Engine.language = now == "en" ? "ko" : "en"
    let old = defTexts(ed, c)
    Engine.language = now
    var changed = false
    if let to = new.titleText, let from = old.titleText, c.titleText == from, from != to {
        c.titleText = to
        changed = true
    }
    if let to = new.message, let from = old.message, c.message == from, from != to {
        c.message = to
        changed = true
    }
    return changed
}

// MARK: presets and stored frames

/// The preset as a configuration, built on `base` (default: the edition's own default).
/// `ed` is the edition in use; it counts for presets that belong to no edition, and when there is no preset with this id.
public func cfgFromPreset(_ id: String, _ base: FrameConfig? = nil, edition ed: String = "xmas") -> FrameConfig {
    let P = PRESETS.first { $0.id == id }
        ?? PRESETS.first { $0.id == edition(ed).first }
        ?? PRESETS.first { $0.edition != nil }!
    let baseEdition = base.map { $0.edition.isEmpty ? ed : $0.edition }
    let pe = P.edition ?? edOk(baseEdition ?? ed)
    var c = base ?? EDDEF(pe)
    c.edition = pe
    c.preset = P.id
    c.bg = P.bg
    c.top = P.top
    c.corner = P.corner
    c.bottom = P.bottom
    c.border = P.border
    c.borderColor = P.borderColor
    c.titleFont = P.titleFont
    if let BG = BGS.first(where: { $0.id == P.bg }) {
        c.titleColor = BG.title ?? c.titleColor
        c.textColor = BG.text ?? c.textColor
    }
    return c
}

/// The same, built on the default configuration of the edition `base`.
public func cfgFromPreset(_ id: String, _ base: String) -> FrameConfig {
    cfgFromPreset(id, EDDEF(edOk(base)), edition: base)
}

/// Opens the frame that was last used in an edition (its stored JSON). Missing values come from the edition's default,
/// choices that no longer exist or belong to another edition are replaced. nil: start with the edition's first preset.
public func loadCfg(_ ed: String, _ json: Data?) -> FrameConfig? {
    guard EDS.contains(ed), let json,
          let stored = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
          let start = try? JSONEncoder().encode(EDDEF(ed)),
          var merged = try? JSONSerialization.jsonObject(with: start) as? [String: Any] else { return nil }
    if ed == "ny" && stored["v"] as? Int != 2 { return nil }
    for (k, v) in stored where !(v is NSNull) { merged[k] = v }
    guard let data = try? JSONSerialization.data(withJSONObject: merged),
          var c = try? JSONDecoder().decode(FrameConfig.self, from: data) else { return nil }
    c.edition = ed
    if c.brandText == "MERRY CUT" { c.brandText = "MOMENT CUT" }
    if !forEd(BGS, ed).contains(where: { $0.id == c.bg && !$0.hidden }) {
        c.bg = PRESETS.first { $0.id == edition(ed).first }?.bg ?? c.bg
    }
    let tops = forEd(TOPS, ed)
    c.top = c.top.filter { t in tops.contains { $0.id == t } }
    if !forEd(CORNERS, ed).contains(where: { $0.id == c.corner }) { c.corner = "none" }
    if !forEd(BOTTOMS, ed).contains(where: { $0.id == c.bottom }) { c.bottom = "none" }
    if !forEd(DATE_FMTS, ed).contains(where: { $0.id == c.dateFmt }) { c.dateFmt = "dot" }
    if !isLayout(c.layout) { c.layout = "strip" }
    return c
}
