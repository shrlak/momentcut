import Foundation

// 날짜·날씨 도장: a small round postmark with the date, the city and the weather in a free corner of the strip.

/// The sky on the stamp.
public enum Sky: String, Codable, CaseIterable, Sendable {
    case clear, partly, cloudy, rain, snow, fog, thunder

    public var name: String {
        switch self {
        case .clear: "맑음"
        case .partly: "구름 조금"
        case .cloudy: "흐림"
        case .rain: "비"
        case .snow: "눈"
        case .fog: "안개"
        case .thunder: "천둥"
        }
    }

    /// From a symbol code of MET Norway ("partlycloudy_day"); nil when there is none.
    public init?(met code: String) {
        var c = code
        for end in ["_day", "_night", "_polartwilight"] where c.hasSuffix(end) { c = String(c.dropLast(end.count)); break }
        if c.isEmpty { return nil }
        if c.contains("thunder") { self = .thunder }
        else if c.contains("snow") || c.contains("sleet") { self = .snow }
        else if c.contains("rain") || c.contains("drizzle") { self = .rain }
        else if c == "fog" { self = .fog }
        else if c == "partlycloudy" || c == "fair" { self = .partly }
        else if c == "clearsky" { self = .clear }
        else { self = .cloudy }
    }

    /// From a WMO weather code (Open-Meteo).
    public init(wmo n: Int) {
        switch n {
        case 0: self = .clear
        case ...2: self = .partly
        case 3: self = .cloudy
        case 45, 48: self = .fog
        case 95...: self = .thunder
        case 71...77, 85, 86: self = .snow
        case 51...67, 80...82: self = .rain
        default: self = .cloudy
        }
    }
}

/// The stamp as it is printed.
public struct DateStamp: Codable, Equatable, Sendable {
    public enum Place: String, Codable, CaseIterable, Sendable {
        case auto
        case bottomLeft = "bl"
        case bottomRight = "br"
        /// over the corner of the first photo
        case photo

        public var name: String {
            switch self {
            case .auto: "자동"
            case .bottomLeft: "왼쪽 아래"
            case .bottomRight: "오른쪽 아래"
            case .photo: "사진 위"
            }
        }
    }
    /// "2026.12.29", empty when it is not shown
    public var date: String
    /// up to 20 characters, empty when it is not shown
    public var city: String
    public var sky: Sky?
    /// degrees Celsius
    public var temperature: Int?
    public var place: Place

    public init(date: String = stampDate(), city: String = "", sky: Sky? = nil, temperature: Int? = nil, place: Place = .auto) {
        self.date = date
        self.city = Self.cleanCity(city)
        self.sky = sky
        self.temperature = temperature
        self.place = place
    }
    public var isEmpty: Bool { date.isEmpty && city.isEmpty && sky == nil && temperature == nil }

    /// A typed or looked-up city: no control characters or angle brackets, at most 20 characters.
    public static func cleanCity(_ s: String) -> String {
        let kept = s.unicodeScalars.filter { $0.value > 0x1F && $0 != "<" && $0 != ">" }
        return String(decoding: String(String.UnicodeScalarView(kept)).utf16.prefix(20), as: UTF16.self)
    }
}

/// Today as it is printed on the stamp: "2026.12.29".
public func stampDate(_ date: Date? = nil) -> String {
    let d = Engine.calendar.dateComponents([.year, .month, .day], from: date ?? Engine.now())
    return "\(d.year!).\(pad2(d.month!)).\(pad2(d.day!))"
}

/// Puts the stamp on the strip, under the stickers.
public final class StampLayer: StripLayer {
    public let stamp: DateStamp
    /// The corner of the QR code of a message ("br", "bl"), "" when there is none. The automatic place keeps away from it.
    public let messageCorner: String
    /// The stamp is drawn once per size and colour.
    private var drawn: (key: String, picture: Canvas2D)?

    public init(_ stamp: DateStamp, messageCorner: String = "") {
        self.stamp = stamp
        self.messageCorner = messageCorner
    }

    public func draw(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig, scale: Double, stage: LayerStage) {
        guard stage == .compose, !stamp.isEmpty else { return }
        let p = stampPlace(stamp.place, L, cfg, messageCorner)
        let ink = stampInk(cfg)
        let key = stampKey(stamp, p.d * scale, ink)
        if drawn?.key != key { drawn = (key, stampCanvas(stamp, p.d * scale, ink)) }
        ctx.save()
        ctx.translate(p.x, p.y)
        ctx.rotate(p.rot)
        ctx.globalAlpha = 0.86
        ctx.drawImage(drawn!.picture, -p.d / 2, -p.d / 2, p.d, p.d)
        ctx.restore()
    }
}

private func isHex(_ s: String) -> Bool {
    let digits = s.hasPrefix("#") ? s.dropFirst() : s[...]
    return digits.utf8.count == 6 && digits.utf8.allSatisfy { (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }
}

/// The title colour, else the text colour.
func stampInk(_ cfg: FrameConfig) -> String {
    if isHex(cfg.titleColor) { return cfg.titleColor }
    return isHex(cfg.textColor) ? cfg.textColor : "#b3263a"
}

/// Centre, diameter and turn of the stamp on the strip.
func stampPlace(_ place: DateStamp.Place, _ L: StripLayout, _ cfg: FrameConfig, _ messageCorner: String = "") -> (x: Double, y: Double, d: Double, rot: Double) {
    let f = L.footer
    let k = L.k
    let side = (L.W - L.W * 0.62) / 2
    let d = max(40 * k, min(f.h * 0.8, side * 0.8, 110 * k))
    var pos = place
    if pos == .auto {
        let taken = [cfg.logo?.pos ?? "", messageCorner]
        pos = !taken.contains("br") ? .bottomRight : !taken.contains("bl") ? .bottomLeft : .photo
    }
    if pos == .photo {
        let s = L.slots[0]
        let dp = min(130 * k, s.w * 0.3)
        return (s.x + s.w - dp * 0.62, s.y + dp * 0.38, dp, -0.2)
    }
    let inset = min(side / 2, d / 2 + 16 * k)
    let left = pos == .bottomLeft
    return (left ? inset : L.W - inset, f.y + f.h / 2 - 2 * k, d, left ? -0.16 : 0.14)
}

private func stampKey(_ D: DateStamp, _ px: Double, _ ink: String) -> String {
    [js(px), ink, D.date, D.city, D.sky?.rawValue ?? "", D.temperature.map(String.init) ?? ""].joined(separator: "|")
}

/// The stamp on its own, `px` wide.
func stampCanvas(_ D: DateStamp, _ px: Double, _ ink: String) -> Canvas2D {
    let size = max(16, Int(jsRound(px)))
    let x = Engine.makeCanvas(size, size)
    let S = Double(size)
    let R = S / 2
    x.translate(R, R)
    x.strokeStyle = ink
    x.fillStyle = ink
    for (width, radius) in [(0.035, 0.93), (0.014, 0.71)] {
        x.lineWidth = S * width
        x.beginPath()
        x.arc(0, 0, R * radius, 0, 7)
        x.stroke()
    }
    x.textAlign = "center"
    x.textBaseline = "middle"
    func font(_ size: Double, _ weight: Int) -> String {
        "\(weight) \(js(jsRound(size)))px 'IBM Plex Sans KR', 'Apple SD Gothic Neo', 'Malgun Gothic', sans-serif"
    }
    // around the edge: the city (or the brand) above, the brand below
    let top = D.city.isEmpty ? "MOMENT CUT" : D.city
    var fs = S * 0.115
    x.font = font(fs, 700)
    while x.measureText(top) > R * 2.2, fs > S * 0.07 {
        fs *= 0.92
        x.font = font(fs, 700)
    }
    arcText(x, top, R * 0.82, 0, false)
    x.font = font(S * 0.075, 600)
    arcText(x, D.city.isEmpty ? "· · ·" : "MOMENT CUT", R * 0.82, .pi, true)
    // in the middle: the date, then sky and temperature
    let hasWeather = D.sky != nil || D.temperature != nil
    if !D.date.isEmpty {
        x.font = font(S * 0.12, 700)
        x.fillText(D.date, 0, hasWeather ? -S * 0.1 : 0)
    }
    if hasWeather { stampWeather(x, D, S, font(S * 0.13, 700)) }
    wearStamp(x, S, stampKey(D, px, ink))
    return x
}

private func stampWeather(_ x: Canvas2D, _ D: DateStamp, _ S: Double, _ font: String) {
    let ty = D.date.isEmpty ? 0 : S * 0.12
    let text = D.temperature.map { "\($0)°" } ?? ""
    x.font = font
    let tw = text.isEmpty ? 0 : x.measureText(text)
    let gs = S * 0.2
    let gap = !text.isEmpty && D.sky != nil ? S * 0.03 : 0
    let icon = D.sky == nil ? 0 : gs
    let x0 = -(icon + gap + tw) / 2
    if let sky = D.sky { glyph(x, sky, x0 + gs / 2, ty, gs) }
    if !text.isEmpty {
        x.textAlign = "left"
        x.fillText(text, x0 + icon + gap, ty + S * 0.005)
    }
}

/// Tiny gaps where the stamp did not press.
private func wearStamp(_ x: Canvas2D, _ S: Double, _ key: String) {
    x.setTransform(1, 0, 0, 1, 0, 0)
    x.globalCompositeOperation = "destination-out"
    var seed: Int32 = 0
    for c in key.unicodeScalars { seed = seed &* 31 &+ Int32(String(c).utf16.first!) }
    func rnd() -> Double {
        // the product goes through a Double like in the web app, which drops the lowest bits
        seed = Int32(truncatingIfNeeded: Int64(Double(seed) * 1_103_515_245 + 12345))
        return Double(UInt32(bitPattern: seed) >> 16 & 0x7FFF) / 0x7FFF
    }
    var i = 0.0
    while i < S * 1.4 {
        x.globalAlpha = 0.25 + rnd() * 0.5
        x.beginPath()
        x.arc(rnd() * S, rnd() * S, S * (0.003 + rnd() * 0.01), 0, 7)
        x.fill()
        i += 1
    }
    x.globalAlpha = 1
    x.globalCompositeOperation = "source-over"
}

/// Letters around a circle, centred on the angle `center`; `inside`: the lower arc, read from left to right.
private func arcText(_ x: Canvas2D, _ text: String, _ r: Double, _ center: Double, _ inside: Bool) {
    let chars = text.unicodeScalars.map { String($0) }
    if chars.isEmpty { return }
    let ws = chars.map { x.measureText($0) }
    let tot = ws.reduce(0, +) + Double(chars.count - 1) * r * 0.02
    let dir = inside ? -1.0 : 1.0
    var a = center - dir * tot / r / 2
    for (c, w) in zip(chars, ws) {
        x.save()
        x.rotate(a + dir * w / 2 / r)
        x.translate(0, -r)
        if inside { x.rotate(.pi) }
        x.fillText(c, 0, 0)
        x.restore()
        a += dir * (w + r * 0.02) / r
    }
}

/// The sky as a line drawing of the size `s` around (cx, cy), in the current colours. Also used for the buttons.
public func glyph(_ x: Canvas2D, _ sky: Sky, _ cx: Double, _ cy: Double, _ s: Double) {
    x.save()
    x.translate(cx, cy)
    x.lineCap = "round"
    x.lineJoin = "round"
    x.lineWidth = s * 0.11
    switch sky {
    case .clear: glyphSun(x, 0, 0, s * 0.22)
    case .partly:
        glyphSun(x, -s * 0.14, -s * 0.12, s * 0.15)
        glyphCloud(x, s, s * 0.06, s * 0.1, 0.85)
    case .cloudy: glyphCloud(x, s, 0, 0, 1.05)
    case .rain:
        glyphCloud(x, s, 0, -s * 0.12, 0.9)
        for i in [-1.0, 0, 1] { glyphLine(x, [(i * s * 0.18, s * 0.18), (i * s * 0.18 - s * 0.06, s * 0.36)]) }
    case .snow:
        glyphCloud(x, s, 0, -s * 0.12, 0.9)
        for i in [-1.0, 0, 1] {
            x.beginPath()
            x.arc(i * s * 0.18, s * 0.28, s * 0.045, 0, 7)
            x.fill()
        }
    case .fog:
        for i in 0..<3 {
            let y = -s * 0.16 + Double(i) * s * 0.16
            let left = -s * 0.32 + Double(i % 2) * s * 0.06
            let right = s * 0.32 - Double((i + 1) % 2) * s * 0.06
            glyphLine(x, [(left, y), (right, y)])
        }
    case .thunder:
        glyphCloud(x, s, 0, -s * 0.14, 0.9)
        glyphLine(x, [(s * 0.04, s * 0.06), (-s * 0.08, s * 0.24), (s * 0.04, s * 0.24), (-s * 0.06, s * 0.42)])
    }
    x.restore()
}

private func glyphLine(_ x: Canvas2D, _ points: [(Double, Double)]) {
    x.beginPath()
    x.moveTo(points[0].0, points[0].1)
    for p in points.dropFirst() { x.lineTo(p.0, p.1) }
    x.stroke()
}

private func glyphCloud(_ x: Canvas2D, _ s: Double, _ ox: Double, _ oy: Double, _ k: Double) {
    x.beginPath()
    x.arc(ox - s * 0.22 * k, oy + s * 0.05 * k, s * 0.2 * k, .pi * 0.5, .pi * 1.5)
    x.arc(ox, oy - s * 0.1 * k, s * 0.27 * k, .pi * 1.1, .pi * 1.95)
    x.arc(ox + s * 0.25 * k, oy + s * 0.05 * k, s * 0.2 * k, .pi * 1.5, .pi * 0.5)
    x.closePath()
    x.stroke()
}

private func glyphSun(_ x: Canvas2D, _ ox: Double, _ oy: Double, _ r: Double) {
    x.beginPath()
    x.arc(ox, oy, r, 0, 7)
    x.stroke()
    for i in 0..<8 {
        let a = Double(i) * .pi / 4
        glyphLine(x, [(ox + cos(a) * r * 1.45, oy + sin(a) * r * 1.45), (ox + cos(a) * r * 1.9, oy + sin(a) * r * 1.9)])
    }
}
