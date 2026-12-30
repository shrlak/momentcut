import Foundation
@testable import MomentEngine

/// The calls of apple/tools/engine-parity/helpers-core.mjs in Swift. Values that are no picture (texts, layouts, configurations)
/// become one coloured square each: the colour is a hash of the value, so a different value is a different picture.
private func paintValues(_ ctx: Canvas2D, _ values: [String]) {
    for (i, v) in values.enumerated() {
        var h: UInt32 = 2_166_136_261
        for byte in v.utf8 { h = (h ^ UInt32(byte)) &* 16_777_619 }
        let hex = String((h ^ (h >> 24)) & 0xFFFFFF, radix: 16)
        ctx.fillStyle = "#" + String(repeating: "0", count: 6 - hex.count) + hex
        ctx.fillRect(Double(i % 100 * 6), Double(i / 100 * 6), 6, 6)
    }
}

private let english = [
    "우리의 크리스마스": "Our Christmas", "새해 복 많이 받으세요": "Happy Lunar New Year", "우리의 발렌타인데이": "Our Valentine's Day",
    "오늘의 주인공": "Today's star", "크리스마스 D-{0}": "Christmas D-{0}", "설날 D-{0}": "Lunar New Year D-{0}",
    "설날 · 새해 복 많이 받으세요": "Lunar New Year · Happy New Year", "발렌타인 D-{0}": "Valentine's D-{0}",
]
private func inEnglish(_ body: () -> Void) {
    let (language, translate) = (Engine.language, Engine.translate)
    Engine.language = "en"
    Engine.translate = { english[$0] ?? $0 }
    body()
    (Engine.language, Engine.translate) = (language, translate)
}

private func describe(_ c: FrameConfig) -> String {
    let parts: [String] = [
        c.layout, c.preset, c.bg, c.bgColor, c.top.joined(separator: ","), c.corner, c.bottom, c.border, c.borderColor, c.titleText, c.titleFont,
        c.titleColor, c.textColor, c.message, "\(c.dateOn)", c.dateFmt, "\(c.brandOn)", c.brandText, c.filter, c.edition, c.mood,
        c.v.map { "\($0)" } ?? "-", c.bdayName ?? "-", c.bdayAge ?? "-",
    ]
    return parts.joined(separator: "|")
}
private func describe(_ L: StripLayout) -> String {
    let numbers = [L.k] + L.ty + [L.W, L.H, L.footer.y, L.footer.h, Double(L.n), Double(L.cols), Double(L.rows)]
    let slots = L.slots.flatMap { [$0.x, $0.y, $0.w, $0.h] }
    return L.type + ":" + (numbers + slots).map(js).joined(separator: ",")
}

/// Noon in Seoul on every third day from 2025-12-20, 330 times, and each day of the weeks around the special dates.
private let days: [Double] = (0..<330).map { 1_766_199_600 + Double($0) * 3 * 86400 } + (0..<150).map { 1_797_303_600 + Double($0) * 86400 }

private func dateValues(_ language: String) -> [String] {
    let now = Engine.now
    var out: [String] = []
    for t in days {
        Engine.now = { Date(timeIntervalSince1970: t) }
        out += ["dot", "en", "ko", "xmas", "seollal", "val", "classof", "bday"].map(dateStr)
        out.append("\(gradYear())|\(nextYear())|\(gradMessage())|\(nyMessage(nextYear()))")
        out.append(edOrder().map { "\($0.ed),\($0.now),\($0.endIn),\($0.startIn),\($0.i)" }.joined(separator: ";"))
    }
    Engine.now = now
    return out
}

func registerCoreHelpers() {
    for f in FILTERS {
        helpers["core-filter-" + f.id] = { ctx in
            var pixels = PixelData(width: 60, height: 60)
            for i in 0..<3600 {
                pixels.data[i * 4] = UInt8(i * 37 % 256)
                pixels.data[i * 4 + 1] = UInt8(i * 101 % 251)
                pixels.data[i * 4 + 2] = UInt8(i * 7 % 256)
                pixels.data[i * 4 + 3] = 255
            }
            if let p = filterParams(f.id) { applyFilter(p, &pixels) }
            paintValues(ctx, (0..<3600).map { i in pixels.data[(i * 4)..<(i * 4 + 4)].map { "\($0)" }.joined(separator: ",") })
        }
    }
    helpers["core-dates-ko"] = { paintValues($0, dateValues("ko")) }
    helpers["core-dates-en"] = { ctx in inEnglish { paintValues(ctx, dateValues("en")) } }
    helpers["core-texts"] = { ctx in
        func texts() -> [String] {
            var out: [String] = []
            for name in ["", " 지우 ", "아주아주아주아주긴이름", "Mia", "a🎂b🎂c🎂d"] {
                for age in ["", "1", "2세", "3", "11", "12", "21", "103", "12345", "abc"] {
                    let t = bdayTexts(name, age)
                    out.append(t.titleText + "|" + t.message)
                }
            }
            out += (1990...2050).map { nyMessage($0) }
            out += EDS.map { describe(EDDEF($0)) }
            return out
        }
        var all = texts()
        inEnglish { all += texts() }
        all += ["MOMENT CUT", "HAPPY NEW YEAR 2027", "Hello", "TWO  SPACES", "한글", "A-1 & B", "X"].map(spacedBrand)
        all += EDS.map(edName) + [edName("nope")]
        all += (FILTERS.map { "\($0.id)|\($0.name)" })
        all += TITLE_FONTS.map { "\($0.id)|\($0.name)|\($0.f)|\(js($0.m))" }
        all += (TOPS + CORNERS + BOTTOMS + BORDERS + DATE_FMTS).map { "\($0.id)|\($0.name)|\($0.edition ?? "-")" }
        for ed in EDS {
            let E = edition(ed)
            all.append([E.logo, E.small, E.sub, E.brand, E.first, E.stickers.joined(), E.name, E.emoji, E.demo, E.done].joined(separator: "|"))
            all += E.intro.map { "\($0.preset)|\($0.layout)|\(js($0.angle))" }
        }
        paintValues(ctx, all)
    }
    helpers["core-layouts"] = { ctx in
        var out: [String] = []
        let gaps: [Double?] = [nil, 0, 12, 33.3, 90, 400, -5]
        let margins: [Double?] = [nil, 0, 8, 25.5, 200, -20, -300]
        for l in LAYOUTS.map(\.id) + ["nope"] {
            for g in gaps {
                for m in margins {
                    var c = FrameConfig()
                    c.slotGap = g
                    c.slotMargin = m
                    out.append(describe(getLayout(l, c)))
                }
            }
            out.append("\(layoutName(l))|\(photoCount(l))|\(shotCount(l))|\(isLayout(l))")
            out += PHOTO_COUNTS.map { layoutForCount($0, l) }
        }
        paintValues(ctx, out)
    }
    helpers["core-presets"] = { ctx in
        var out: [String] = []
        for ed in EDS { out += PRESETS.map { describe(cfgFromPreset($0.id, ed)) } }
        out.append(describe(cfgFromPreset("nope", "val")))
        out += BGS.filter { $0.id != "studio" }.map { isLight({ var c = FrameConfig(); c.bg = $0; return c }($0.id)) ? "light" : "dark" }
        for (ed, json) in storedFrames {
            out.append(loadCfg(ed, Data(json.utf8)).map(describe) ?? "null")
        }
        paintValues(ctx, out)
    }
    helpers["core-relang"] = { ctx in
        var out: [String] = []
        inEnglish {
            for ed in EDS {
                Engine.language = "ko"
                var a = EDDEF(ed)
                var b = a
                b.message = "직접 쓴 문구"
                if ed == "bday" { a.bdayName = "Mia"; a.message = bdayTexts("Mia", nil).message }
                Engine.language = "en"
                out.append("\(relangDefaults(&a, ed))|\(a.titleText)|\(a.message)")
                out.append("\(relangDefaults(&b, ed))|\(b.titleText)|\(b.message)")
            }
        }
        paintValues(ctx, out)
    }
    helpers["core-placeholder"] = { ctx in
        for i in 0..<9 { ctx.drawImage(placeholder(i), Double(i % 3) * 200, Double(i / 3) * 160, 190, 142.5) }
    }
    helpers["core-mark"] = { ctx in
        drawMcMark(ctx, 150, 200, 300, "#1f1c2b", "#fbf6ec", "#8a2433")
        drawMcMark(ctx, 420, 300, 91.7, "#fbf6ec", "#7e2230", "#f3c7c9")
    }
    helpers["core-fitfont"] = { ctx in
        ctx.fillStyle = "#123456"
        var y = 60.0
        for f in TITLE_FONTS {
            let s = fitFont(ctx, f.f, 60 * f.m, "제목 Title 글자를 줄여요", 380)
            ctx.fillText("제목 Title 글자를 줄여요", 10, y)
            ctx.fillRect(500, y, s, 4)
            y += 70
        }
    }
    helpers["core-photo"] = { ctx in
        ctx.fillStyle = "#c8d8c0"
        ctx.fillRect(0, 0, 600, 600)
        var i = 0
        for b in ["none", "line", "white", "round", "card", "dash"] {
            for (r, s, w) in [(nil, nil, nil), (18.0, nil, nil), (0, 0.333, 5), (nil, 0.625, nil), (nil, nil, 40)] as [(Double?, Double?, Double?)] {
                var c = FrameConfig()
                c.border = b
                c.borderColor = "#f4c2c2"
                c.slotRadius = r
                c.slotShadow = s
                c.slotBorder = w.map { .init(w: $0, c: "#8A2433") }
                var L = baseLayout("strip")
                L.k = i % 2 == 0 ? 1 : 0.6
                let slot = StripLayout.Slot(x: Double(i % 5) * 118 + 16, y: Double(i / 5) * 98 + 14, w: 88, h: 66)
                drawPhoto(ctx, placeholder(i), slot, c, L)
                i += 1
            }
        }
    }
    helpers["core-active-sticker"] = { ctx in
        var c = cfgFromPreset("mc_ivory", "basic")
        c.layout = "square"
        let list = [
            Sticker(x: 0.3, y: 0.3, s: 90, r: 0.2, a: "v_heart"), Sticker(x: 0.7, y: 0.3, s: 90, r: -0.2, e: "❤️"),
            Sticker(x: 0.5, y: 0.6, s: 60, r: 0.1, t: "text", e: "생일 축하해", c: "#ffffff"),
        ]
        for i in 0..<3 {
            let one = Engine.makeCanvas(10, 10)
            compose(one, c, [], scale: 0.25, stickers: list, active: i)
            ctx.drawImage(one, Double(i % 2) * 300, Double(i / 2) * 300)
        }
    }
    helpers["core-english-strips"] = { ctx in
        inEnglish {
            for (i, ed) in EDS.enumerated() {
                let one = Engine.makeCanvas(10, 10)
                var c = cfgFromPreset(edition(ed).first, ed)
                c.dateFmt = ["xmas", "seollal", "val", "classof", "bday", "ko"][i]
                compose(one, c, [], scale: 0.3)
                ctx.drawImage(one, Double(i) * 100, 0, 98, 294)
            }
        }
    }
}

private let storedFrames: [(String, String)] = [
    ("xmas", #"{"bg":"hanji","top":["moon","v_hearts","stars"],"corner":"pouch","bottom":"candy","dateFmt":"val","layout":"nope","brandText":"MERRY CUT"}"#),
    ("ny", #"{"v":2,"bg":"plum","titleText":"안녕","top":"moon"}"#),
    ("ny", #"{"bg":"plum"}"#),
    ("val", #"{"bg":"image","dateOn":false,"layout":"grid9","message":"하이"}"#),
    ("bday", ##"{"bg":"custom","bgColor":"#112233","bdayName":"Mia","bdayAge":"7","edition":"xmas"}"##),
    ("basic", #"{"bg":"b_pink","border":"dash"}"#),
    ("grad", #"{}"#),
    ("grad", "null"),
    ("grad", "{broken"),
    ("nope", "{}"),
]
