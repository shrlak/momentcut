import Foundation

/// Checks a frame that comes from outside (file, share code, market, stored copy). Only known values pass: numbers are pulled into
/// their range, unknown choices go back to the edition's start frame, anything else is dropped. Same rules and results as
/// `sanitizeCfg` in js/studio.js, so a frame means the same on the website and in the app.

public let MAX_TEXTS = 5
public let MAX_PINS = 30
/// Longest texts, counted like in JavaScript.
public let TXT_LIM = ["titleText": 22, "message": 28, "brandText": 30]
/// Places for the logo: bottom middle, left and right, top middle.
public let POS_IDS = ["bc", "bl", "br", "tc"]
public let FX_IDS = ["solid", "grad", "dots", "stripes", "check"]
/// The own background a frame starts with.
public let DEF_FX: FrameConfig.BackgroundFx = {
    var f = FrameConfig.BackgroundFx()
    f.mode = "grad"
    f.c1 = "#ffd6e0"
    f.c2 = "#a9c8ff"
    f.angle = 180
    f.size = 28
    return f
}()

extension FrameConfig {
    /// The allowed frame in `json`: a JSON text (`String` or `Data`), what `JSONSerialization` returns, or a `FrameJSON`.
    /// nil when it is no object at all.
    public static func sanitized(_ json: Any) -> FrameConfig? {
        guard let raw = FrameJSON(any: json), case .object = raw else { return nil }
        return sanitizeCfg(raw)
    }

    /// This frame with everything replaced that is not allowed.
    public func sanitized() -> FrameConfig { sanitizeCfg(json) }
}

// MARK: JavaScript's view of values

/// `v` between a and b, or d when it is no number.
func clamp(_ v: Double, _ a: Double, _ b: Double, _ d: Double) -> Double { v.isFinite ? min(b, max(a, v)) : d }

/// `+v`: a number as text counts too, a missing value is not a number.
func jsNumber(_ v: FrameJSON?) -> Double {
    switch v {
    case .null: return 0
    case .bool(let b): return b ? 1 : 0
    case .number(let n): return n
    case .string(let s):
        let t = jsTrim(s)
        if t.isEmpty { return 0 }
        if t.hasPrefix("0x") || t.hasPrefix("0X") { return Int(t.dropFirst(2), radix: 16).map(Double.init) ?? .nan }
        let plain = t.utf8.allSatisfy { (0x30...0x39).contains($0) || "+-.eE".utf8.contains($0) }
        return plain ? Double(t) ?? .nan : .nan
    case .array(let a):
        if a.isEmpty { return 0 }
        if a.count > 1 { return .nan }
        if case .bool = a[0] { return .nan }
        return jsNumber(a[0])
    case .object, nil: return .nan
    }
}

/// `s.slice(0, n)`: at most n UTF-16 units. Half a character at the cut is dropped; the website keeps the unreadable half.
func jsSlice(_ s: String, _ n: Int) -> String {
    guard s.utf16.count > n else { return s }
    var units = Array(s.utf16.prefix(n))
    if let last = units.last, UTF16.isLeadSurrogate(last) { units.removeLast() }
    return String(decoding: units, as: UTF16.self)
}

/// Text without control characters (a run of them becomes one space), at most n long.
func cleanStr(_ v: FrameJSON?, _ n: Int) -> String {
    guard let s = v?.string else { return "" }
    var out = String.UnicodeScalarView()
    var inRun = false
    for u in s.unicodeScalars {
        let isControl = u.value < 0x20 || u.value == 0x7f
        if !isControl { out.append(u) } else if !inRun { out.append(" ") }
        inRun = isControl
    }
    return jsSlice(String(out), n)
}

/// "#rrggbb" in small letters, or d.
func hexOr(_ v: String?, _ d: String) -> String {
    guard let v, isHex6(v) else { return d }
    return v.lowercased()
}
private func isHex6(_ s: String) -> Bool {
    let b = Array(s.utf8)
    return b.count == 7 && b[0] == 0x23 && b.dropFirst().allSatisfy { UnicodeScalar($0).properties.isASCIIHexDigit }
}

private func isLowerOrDigit(_ c: UInt8) -> Bool { (0x61...0x7a).contains(c) || (0x30...0x39).contains(c) }
/// An id of a text or a sticker: 1 to 16 of a–z and 0–9.
private func isShortID(_ s: some StringProtocol) -> Bool { (1...16).contains(s.utf8.count) && s.utf8.allSatisfy(isLowerOrDigit) }
/// The id of a stored frame picture.
public func isOverlayID(_ s: String) -> Bool {
    s.hasPrefix("ov_") && (6...40).contains(s.utf8.count - 3) && s.utf8.dropFirst(3).allSatisfy(isLowerOrDigit)
}
/// A png, jpeg or webp as a base64 data URL.
public func isPictureURL(_ s: String) -> Bool {
    guard let type = ["png", "jpeg", "webp"].first(where: { s.hasPrefix("data:image/\($0);base64,") }) else { return false }
    let data = s.utf8.dropFirst("data:image/;base64,".utf8.count + type.utf8.count)
    let padding = data.suffix(2).filter { $0 == 0x3d }.count
    let body = data.dropLast(padding)
    return !body.isEmpty && body.allSatisfy { c in
        (0x41...0x5a).contains(c) || (0x61...0x7a).contains(c) || (0x2f...0x39).contains(c) || c == 0x2b
    }
}

private let idSigns = Array("0123456789abcdefghijklmnopqrstuvwxyz")
/// A new id for a text or a sticker.
func sid() -> String { String((0..<8).map { _ in idSigns.randomElement()! }) }

func fontOf(_ id: String?) -> TitleFont {
    TITLE_FONTS.first { $0.id == id } ?? TITLE_FONTS.first { $0.id == "jua" } ?? TITLE_FONTS[0]
}

// MARK: the parts of a frame

func fxOf(_ f: FrameJSON?) -> FrameConfig.BackgroundFx {
    var fx = DEF_FX
    if let mode = f?["mode"]?.string, FX_IDS.contains(mode) { fx.mode = mode }
    fx.c1 = hexOr(f?["c1"]?.string, DEF_FX.c1)
    fx.c2 = hexOr(f?["c2"]?.string, DEF_FX.c2)
    fx.angle = clamp(jsNumber(f?["angle"]), 0, 360, DEF_FX.angle)
    fx.size = clamp(jsNumber(f?["size"]), 8, 80, DEF_FX.size)
    return fx
}

func sanitizeLogo(_ l: FrameJSON?) -> FrameConfig.Logo? {
    guard let l, let src = l["src"]?.string, src.utf8.count <= 2_800_000, isPictureURL(src) else { return nil }
    var logo = FrameConfig.Logo(src: src)
    if let pos = l["pos"]?.string, POS_IDS.contains(pos) { logo.pos = pos }
    logo.size = clamp(jsNumber(l["size"]), 0.3, 1, 0.7)
    logo.opacity = clamp(jsNumber(l["opacity"]), 0.2, 1, 1)
    return logo
}

func sanitizeText(_ t: FrameJSON) -> FrameConfig.FreeText? {
    guard t.isObject else { return nil }
    var o = FrameConfig.FreeText(id: t["id"]?.string.flatMap { isShortID($0) ? $0 : nil } ?? sid(), t: cleanStr(t["t"], 40))
    o.font = fontOf(t["font"]?.string).id
    o.size = clamp(jsNumber(t["size"]), 6, 160, 24)
    o.c = hexOr(t["c"]?.string, "#ffffff")
    o.o = hexOr(t["o"]?.string, "#000000")
    o.ow = clamp(jsNumber(t["ow"]), 0, 12, 0)
    o.x = clamp(jsNumber(t["x"]), 0, 1, 0.5)
    o.y = clamp(jsNumber(t["y"]), 0, 1, 0.5)
    o.r = clamp(jsNumber(t["r"]), -180, 180, 0)
    return o
}

/// `i`: place in a stored list. Stickers saved before they had ids get a fixed one from it (p0, p1 …).
func sanitizePin(_ p: FrameJSON, _ i: Int? = nil) -> FrameConfig.Pin? {
    guard p.isObject else { return nil }
    var o = FrameConfig.Pin(id: p["id"]?.string.flatMap { isShortID($0) ? $0 : nil } ?? i.map { "p\($0)" } ?? sid())
    o.x = clamp(jsNumber(p["x"]), 0, 1, 0.5)
    o.y = clamp(jsNumber(p["y"]), 0, 1, 0.5)
    o.s = clamp(jsNumber(p["s"]), 8, 400, 70)
    o.r = clamp(jsNumber(p["r"]), -20, 20, 0)
    o.k = clamp(jsNumber(p["k"]), 0.5, 3, 1)
    if p["t"]?.string == "text" {
        let e = cleanStr(p["e"], 16)
        if jsTrim(e).isEmpty { return nil }
        o.t = "text"
        o.e = e
        o.c = hexOr(p["c"]?.string, "#ffffff")
        return o
    }
    if let a = p["a"]?.string, (1...24).contains(a.utf8.count), a.utf8.allSatisfy({ isLowerOrDigit($0) || $0 == 0x5f }) {
        o.a = a
        return o
    }
    if let e = p["e"]?.string, (1...12).contains(e.utf16.count), !e.unicodeScalars.contains(where: { $0 == "<" || $0 == ">" || $0.value < 0x20 }) {
        o.e = e
        return o
    }
    return nil
}

/// The studio's own fields of `raw`, checked, into `out`.
private func sanitizeStudio(_ raw: FrameJSON, _ out: inout FrameConfig) {
    if let f = raw["bgFx"], f.isObject {
        out.bgFx = fxOf(f)
        out.bgFx?.on = out.bg == "studio"
    } else if out.bg == "studio" {
        out.bgFx = DEF_FX
        out.bgFx?.on = true
    }
    func number(_ key: String, _ a: Double, _ b: Double) -> Double? { raw[key]?.finite.map { clamp($0, a, b, 0) } }
    out.slotRadius = number("slotRadius", 0, 60)
    out.slotGap = number("slotGap", 0, 60)
    out.slotMargin = number("slotMargin", -50, 60)
    out.slotShadow = number("slotShadow", 0, 1)
    if let border = raw["slotBorder"], let w = border["w"]?.finite, w > 0 {
        out.slotBorder = .init(w: clamp(w, 0, 12, 0), c: hexOr(border["c"]?.string, "#ffffff"))
    }
    out.texts = sanitizeTexts(raw["texts"]?.array ?? [])
    out.frameStickers = sanitizePins(raw["frameStickers"]?.array ?? [])

    if let ov = raw["overlay"] {
        var o = FrameConfig.Overlay()
        o.pos = ov["pos"]?.string == "under" ? "under" : "over"
        for L in LAYOUTS {
            if let id = ov[L.id]?.string, isOverlayID(id) { o.pictures[L.id] = id }
        }
        if !o.pictures.isEmpty { out.overlay = o }
    }
    out.logo = sanitizeLogo(raw["logo"])
    out.layers = sanitizeLayers(raw["layers"], out)
}

private func sanitizeTexts(_ raw: [FrameJSON]) -> [FrameConfig.FreeText]? {
    var list = Array(raw.compactMap(sanitizeText).prefix(MAX_TEXTS))
    var seen: Set<String> = []
    for i in list.indices {
        while seen.contains(list[i].id) { list[i].id = sid() }
        seen.insert(list[i].id)
    }
    return list.isEmpty ? nil : list
}

private func sanitizePins(_ raw: [FrameJSON]) -> [FrameConfig.Pin]? {
    var list: [FrameConfig.Pin] = []
    var seen: Set<String> = []
    for (i, x) in raw.enumerated() where list.count < MAX_PINS {
        guard var pin = sanitizePin(x, i) else { continue }
        while seen.contains(pin.id) { pin.id = sid() }
        seen.insert(pin.id)
        list.append(pin)
    }
    return list.isEmpty ? nil : list
}

// MARK: layers

/// Layers the person can move freely: the logo, free texts (t_…) and pinned stickers (p_…).
func isFreeKey(_ k: String) -> Bool {
    k == "logo" || ((k.hasPrefix("t_") || k.hasPrefix("p_")) && isShortID(k.dropFirst(2)))
}
/// Every layer key there is.
func isLayerKey(_ k: String) -> Bool {
    ["bg", "photos", "overlay", "deco", "title", "msg", "date", "brand"].contains(k) || isFreeKey(k)
}
/// Layers with their own eye and lock.
func canHideKey(_ k: String) -> Bool { k == "overlay" || isFreeKey(k) }

/// Only keys whose element is still there; nil when nothing is left.
private func sanitizeLayers(_ raw: FrameJSON?, _ out: FrameConfig) -> FrameConfig.Layers? {
    guard let raw, case .object = raw else { return nil }
    let free = Set(freeKeys(out))
    func known(_ v: FrameJSON?) -> String? {
        guard let k = v?.string, isLayerKey(k), !isFreeKey(k) || free.contains(k) else { return nil }
        return k
    }
    func list(_ key: String, _ allowed: (String) -> Bool) -> [String]? {
        var keys: [String] = []
        for v in (raw[key]?.array ?? []).prefix(80) {
            if let k = known(v), allowed(k), !keys.contains(k) { keys.append(k) }
        }
        return keys.isEmpty ? nil : keys
    }
    var o = FrameConfig.Layers()
    o.order = list("order", isFreeKey)
    o.hide = list("hide", canHideKey)
    o.lock = list("lock", canHideKey)

    var names: [FrameConfig.Layers.Name] = []
    for x in (raw["names"]?.array ?? []).prefix(80) {
        guard let k = known(x["k"]), !names.contains(where: { $0.k == k }) else { continue }
        let n = jsTrim(cleanStr(x["n"], 30))
        if !n.isEmpty { names.append(.init(k: k, n: n)) }
    }
    if !names.isEmpty { o.names = names }
    o.stash = sanitizeStash(raw["stash"])
    return o == FrameConfig.Layers() ? nil : o
}

/// The hidden copies of decorations, title and line.
private func sanitizeStash(_ raw: FrameJSON?) -> FrameConfig.Layers.Stash? {
    guard let raw, case .object = raw else { return nil }
    var s = FrameConfig.Layers.Stash()
    if let d = raw["deco"], case .object = d {
        s.deco = .init(top: shortStrings(d["top"]?.array ?? []), corner: d["corner"]?.string.map { jsSlice($0, 40) } ?? "none",
                       bottom: d["bottom"]?.string.map { jsSlice($0, 40) } ?? "none")
    }
    func text(_ key: String, _ limit: Int) -> String? {
        guard let t = raw[key]?.string, !jsTrim(t).isEmpty else { return nil }
        return cleanStr(raw[key], limit)
    }
    s.title = text("title", 22)
    s.msg = text("msg", 28)
    return s == FrameConfig.Layers.Stash() ? nil : s
}

private func shortStrings(_ list: [FrameJSON]) -> [String] {
    Array(list.compactMap(\.string).filter { $0.utf16.count < 40 }.prefix(30))
}

// MARK: the whole frame

/// Builds the frame from the edition's start frame: only known members with the right type, known ids and hex colours are taken over.
func sanitizeCfg(_ raw: FrameJSON) -> FrameConfig {
    let ed = edOk(raw["edition"]?.string ?? "")
    let base = cfgFromPreset(edition(ed).first, ed)
    var out = base

    func text(_ key: String, _ path: WritableKeyPath<FrameConfig, String>) {
        if let v = raw[key]?.string { out[keyPath: path] = jsSlice(v, TXT_LIM[key] ?? 60) }
    }
    func color(_ key: String, _ path: WritableKeyPath<FrameConfig, String>) {
        if let v = raw[key]?.string, isHex6(v) { out[keyPath: path] = v }
    }
    text("layout", \.layout)
    text("preset", \.preset)
    text("bg", \.bg)
    text("corner", \.corner)
    text("bottom", \.bottom)
    text("border", \.border)
    text("titleText", \.titleText)
    text("titleFont", \.titleFont)
    text("message", \.message)
    text("dateFmt", \.dateFmt)
    text("brandText", \.brandText)
    text("filter", \.filter)
    text("mood", \.mood)
    color("bgColor", \.bgColor)
    color("borderColor", \.borderColor)
    color("titleColor", \.titleColor)
    color("textColor", \.textColor)
    if let v = raw["top"]?.array { out.top = shortStrings(v) }
    if let v = raw["dateOn"]?.bool { out.dateOn = v }
    if let v = raw["brandOn"]?.bool { out.brandOn = v }
    // Only the birthday edition has a name and an age.
    if base.bdayName != nil, let v = raw["bdayName"]?.string { out.bdayName = jsSlice(v, 60) }
    if base.bdayAge != nil, let v = raw["bdayAge"]?.string { out.bdayAge = jsSlice(v, 60) }

    if !isLayout(out.layout) { out.layout = "strip" }
    // The background photo itself is never stored.
    if out.bg == "image" { out.bg = "custom" }
    if out.bg != "studio" && !forEd(BGS, ed).contains(where: { $0.id == out.bg && !$0.hidden }) { out.bg = base.bg }
    if !PRESETS.contains(where: { $0.id == out.preset }) { out.preset = "" }
    if !TITLE_FONTS.contains(where: { $0.id == out.titleFont }) { out.titleFont = base.titleFont }
    if !FILTERS.contains(where: { $0.id == out.filter }) { out.filter = base.filter }
    func has(_ list: [FrameOption], _ id: String) -> Bool { forEd(list, ed).contains { $0.id == id } }
    out.top = out.top.filter { has(TOPS, $0) }
    if !has(CORNERS, out.corner) { out.corner = "none" }
    if !has(BOTTOMS, out.bottom) { out.bottom = "none" }
    if !has(BORDERS, out.border) { out.border = base.border }
    if !has(DATE_FMTS, out.dateFmt) { out.dateFmt = "dot" }
    out.edition = ed

    sanitizeStudio(raw, &out)
    if var deco = out.layers?.stash?.deco {
        deco.top = deco.top.filter { has(TOPS, $0) }
        if !has(CORNERS, deco.corner) { deco.corner = "none" }
        if !has(BOTTOMS, deco.bottom) { deco.bottom = "none" }
        out.layers?.stash?.deco = deco
    }
    return out
}
