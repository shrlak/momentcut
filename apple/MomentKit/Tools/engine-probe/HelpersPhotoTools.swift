import Foundation
@testable import MomentEngine

// The calls of apple/tools/engine-parity/helpers-phototools.mjs in Swift, with the same made-up pixels. Results that are no picture
// become one coloured square each (the colour is a hash of the value).

private func paintValues(_ ctx: Canvas2D, _ values: [String]) {
    for (i, v) in values.enumerated() {
        var h: UInt32 = 2_166_136_261
        for byte in v.utf8 { h = (h ^ UInt32(byte)) &* 16_777_619 }
        let hex = String((h ^ (h >> 24)) & 0xFFFFFF, radix: 16)
        ctx.fillStyle = "#" + String(repeating: "0", count: 6 - hex.count) + hex
        ctx.fillRect(Double(i % 100 * 6), Double(i / 100 * 6), 6, 6)
    }
}

private func n9(_ v: Double) -> String { String(format: "%.9f", v == 0 ? 0 : v) }
private func byte(_ v: Double) -> UInt8 { UInt8(max(0, min(255, v))) }

private func noise(_ w: Int, _ h: Int, _ seed: Int) -> [UInt8] {
    let R = mulberry32(seed)
    let base: [[Double]] = [[224, 172, 148], [40, 70, 150], [30, 26, 28], [236, 232, 226], [190, 60, 70], [205, 150, 120]]
    let cols = (w + 10) / 11
    let pick = (0..<cols * ((h + 10) / 11)).map { _ in base[Int(R() * 6)] }
    var d = [UInt8](repeating: 255, count: w * h * 4)
    for y in 0..<h {
        for x in 0..<w {
            let c = pick[y / 11 * cols + x / 11]
            for k in 0..<3 { d[(y * w + x) * 4 + k] = byte(c[k] + ((R() - 0.5) * 24).rounded(.down)) }
        }
    }
    return d
}

private func grey(_ w: Int, _ h: Int, _ seed: Int, _ turned: Bool = false) -> PixelData {
    let R = mulberry32(seed)
    var out = PixelData(width: w, height: h)
    for i in 0..<w * h {
        let dx = Double(i % w) / Double(w) - 0.5
        let dy = Double(i / w) / Double(h) - 0.55
        let far = (dx * dx * 9 + dy * dy * 4) * 1.6
        let v = UInt8((max(0, min(1, 1.5 - far + (R() - 0.5) * 0.3)) * 255).rounded(.down))
        for k in 0..<3 { out.data[i * 4 + k] = turned ? 255 - v : v }
        out.data[i * 4 + 3] = 255
    }
    return out
}

private func rows(_ d: [UInt8], _ w: Int) -> [String] {
    stride(from: 0, to: d.count, by: w).map { d[$0..<min(d.count, $0 + w)].map(String.init).joined(separator: ",") }
}

/// Gives made-up pixels and writes down what is put into it.
private final class PixelCanvas: Canvas2D {
    nonisolated(unsafe) static var make: (Int, Int, Int) -> [UInt8] = { noise($0, $1, 500 + $2) }
    nonisolated(unsafe) static var reads = 0
    nonisolated(unsafe) static var log: [String] = []
    override func getImageData(_ x: Int, _ y: Int, _ w: Int, _ h: Int) -> PixelData {
        defer { Self.reads += 1 }
        return PixelData(width: w, height: h, data: Self.make(w, h, Self.reads))
    }
    override func putImageData(_ pixels: PixelData, _ x: Int, _ y: Int) {
        Self.log.append([x, y, pixels.width, pixels.height].map(String.init).joined(separator: ","))
        Self.log += rows(pixels.data, pixels.width * 4)
    }
    static func run(_ make: @escaping (Int, Int, Int) -> [UInt8], _ body: () -> Void) -> [String] {
        let keep = Engine.makeCanvas
        (Self.make, reads, log) = (make, 0, [])
        Engine.makeCanvas = { PixelCanvas(width: $0, height: $1) }
        body()
        Engine.makeCanvas = keep
        return log
    }
}

private func photo(_ i: Int) -> StubImage { StubImage("photo\(i)", 1280, 960) }

private func strip(_ preset: String, _ ed: String, _ layout: String = "strip") -> (FrameConfig, StripLayout) {
    var cfg = cfgFromPreset(preset, ed)
    cfg.layout = layout
    return (cfg, getLayout(layout, cfg))
}

private func describe(_ c: FrameConfig) -> String {
    let f = c.bgFx!
    let fx = [f.mode, f.c1, f.c2, js(f.angle), js(f.size), "\(f.on!)"].joined(separator: ",")
    let pins = (c.frameStickers ?? []).map { [$0.a!, js($0.x), js($0.y), js($0.s), js($0.r)].joined(separator: ",") }.joined(separator: ";")
    let parts: [String] = [
        c.layout, c.preset, c.bg, c.top.joined(separator: ","), c.corner, c.bottom, c.border, c.borderColor, c.titleText, c.titleFont, c.titleColor,
        c.textColor, c.message, "\(c.dateOn)", c.dateFmt, c.brandText, c.filter, c.edition, c.mood, fx, pins,
    ]
    return parts.joined(separator: "|")
}

private func add(_ name: String, _ draw: @escaping (Canvas2D) -> Void) { helpers["phototools-" + name] = draw }

func registerPhotoToolsHelpers() {
    registerPhotoFx()
    registerTilt()
    registerStamp()
    registerOutfit()
    registerPoses()
    registerHandAndPets()
}

private func registerPhotoFx() {
    for scene in SCENES { add("scene-" + scene.id) { ctx in ctx.drawImage(sceneCanvas(scene.id, 600, 450)!, 0, 0) } }
    add("backgrounds") { ctx in
        paintValues(ctx, ["xmas", "ny", "val", "grad", "bday", "basic"].flatMap { photoBackgrounds($0).map { [$0.id, $0.name, $0.ed ?? "-"].joined(separator: "|") } })
    }
    add("mask") { ctx in
        paintValues(ctx, [(64, 48, 1, false), (64, 48, 2, true), (300, 40, 3, false)].flatMap { w, h, s, t in
            let m = PersonMask(grey(w, h, s, t))
            return ["\(m.w),\(m.h),\(m.inverted),\(n9(m.cover))"] + rows(m.a, w)
        })
    }
    add("blur") { ctx in
        paintValues(ctx, [1, 3, 7].flatMap { r -> [String] in
            let c = grey(61, 40, r)
            let f = blurF((0..<61 * 40).map { Float(c.data[$0 * 4]) / 255 }, 61, 40, r)
            let lines = stride(from: 0, to: f.count, by: 61).map { i in f[i..<i + 61].map { String(format: "%.6f", Double($0)) }.joined(separator: ",") }
            return lines + rows(boxBlurRGB(noise(61, 40, r), 61, 40, r), 244)
        })
    }
    add("adjust") { ctx in
        let cases: [(Double, Double, Double, Bool)] = [(0, 20, 0, false), (0, -35, 40, false), (40, 0, 0, false), (100, 10, -20, true), (70, 0, 50, true)]
        paintValues(ctx, cases.enumerated().flatMap { i, c -> [String] in
            var d = noise(96, 72, 40 + i)
            let prep = c.0 > 0 ? skinPrep(d, 96, 72, c.3 ? PersonMask(grey(48, 36, i)) : nil) : nil
            applyAdjust(&d, prep, c.0, c.1, c.2)
            return rows(d, 96 * 4) + (prep.map { rows($0.w, 96) } ?? []) + rows(bcLUT(c.1, c.2), 256)
        })
    }
    for id in ["blur", "upload", "sunset"] {
        add("cutout-" + id) { ctx in
            let person = Engine.makeCanvas(128, 96)
            person.fillStyle = "#fff"
            person.beginPath()
            person.ellipse(64, 60, 30, 44, 0, 0, 7)
            person.fill()
            ctx.drawImage(composite(photo(1), person, id, upload: photo(4)), 0, 0, 600, 450)
        }
    }
    add("process") { ctx in
        let mask = PersonMask(grey(64, 48, 9))
        let steps: [(Int, String, Double, Double, Double)] = [
            (0, "none", 0, 0, 0), (0, "none", 50, 0, 0), (0, "none", 60, 10, 0), (1, "blur", 0, 0, 0), (1, "blur", 80, 0, 20), (1, "blur", 80, 5, 20), (2, "none", 0, 30, 0),
        ]
        paintValues(ctx, PixelCanvas.run({ noise($0, $1, 500 + $2) }) {
            let editors = (0..<3).map { PhotoEditor(StubImage("photo", 160, 120), mask: $0 < 2 ? mask : nil) }
            for s in steps { _ = editors[s.0].picture(PhotoEdit(background: s.1, skin: s.2, bright: s.3, contrast: s.4)) }
        })
    }
}

private func registerTilt() {
    func show(_ ctx: Canvas2D, _ cfg: FrameConfig, _ L: StripLayout, _ stickers: [Sticker]) {
        let Ls = tiltLayers(cfg, (0..<4).map(photo), scale: 600 / L.H, stickers: stickers)
        let p = tiltPath(0.4)
        drawTilt(ctx, Ls, p.tx, p.ty)
        let c = Engine.makeCanvas(Int(Ls.W), Int(Ls.H))
        drawTilt(c, Ls, -0.7, 0.2, depth: 0.05)
        ctx.setTransform(1, 0, 0, 1, 0, 0)
        ctx.drawImage(c, 300, 0)
    }
    add("tilt-none") { ctx in
        let (cfg, L) = strip("mc_ivory", "basic")
        show(ctx, cfg, L, [])
    }
    add("tilt-stickers") { ctx in
        let (cfg, L) = strip("snownight", "xmas", "square")
        show(ctx, cfg, L, [Sticker(x: 0.3, y: 0.4, s: 90, r: 0.3, a: ART_KEYS[0]), Sticker(x: 0.6, y: 0.7, s: 40, t: "text", e: "안녕", c: "#ffffff"), Sticker(x: 0.5, y: 0.2, s: 60, e: "🎂")])
    }
    add("tilt-cut") { ctx in
        let (cfg, _) = strip("mc_ivory", "basic")
        paintValues(ctx, PixelCanvas.run({ w, h, i in
            var d = noise(w, h, 70 + i / 2)
            if i % 2 == 1 {
                let R = mulberry32(i)
                for j in d.indices where R() < 0.3 { d[j] = byte(Double(d[j]) + (R() * 9).rounded(.down)) }
            }
            return d
        }) { _ = tiltLayers(cfg, [], scale: 0.25) })
    }
}

private func registerStamp() {
    add("stamp-sky") { ctx in
        for (i, sky) in Sky.allCases.enumerated() {
            ctx.strokeStyle = "#223a6b"
            ctx.fillStyle = "#223a6b"
            glyph(ctx, sky, 100 + Double(i % 3 * 190), 100 + Double(i / 3 * 190), 150)
        }
    }
    add("stamp-all") { ctx in
        let list: [(DateStamp, Double, String)] = [
            (DateStamp(date: "2026.12.29", city: "서울", sky: .snow, temperature: -3), 290, "#b3263a"),
            (DateStamp(date: "", city: "아주아주 긴 도시 이름 테스트용", temperature: 21), 280, "#2f5d8a"),
            (DateStamp(date: "2026.12.29"), 133.7, "#333333"), (DateStamp(date: "", sky: .fog), 270.4, "#1c1d21"),
        ]
        for (i, s) in list.enumerated() { ctx.drawImage(stampCanvas(s.0, s.1, s.2), Double(i % 2 * 300), Double(i / 2 * 300)) }
    }
    for (place, layout, logo) in [(DateStamp.Place.auto, "strip", ""), (.auto, "square", "br"), (.bottomLeft, "strip", ""), (.photo, "square", "")] {
        add("stamp-strip-\(place.rawValue)-\(layout)") { ctx in
            var (cfg, L) = strip("mc_ivory", "basic", layout)
            if !logo.isEmpty { cfg.logo = FrameConfig.Logo(src: "x"); cfg.logo!.pos = logo }
            let s = 600 / L.H
            ctx.scale(s, s)
            StampLayer(DateStamp(city: "부산", sky: .rain, temperature: 18, place: place)).draw(ctx, L, cfg, scale: s, stage: .compose)
        }
    }
    add("stamp-words") { ctx in
        let codes = ["clearsky_day", "fair_night", "partlycloudy_polartwilight", "cloudy", "fog", "lightrain", "heavyrainshowersandthunder_day", "sleet", "lightsnowshowers_night", "drizzle", "x", ""]
        let inks = [("#123456", "#abcdef"), ("red", "#abcdef"), ("red", "blue"), ("A1b2C3", "#fff")].map { t, x -> String in
            var c = FrameConfig()
            c.titleColor = t
            c.textColor = x
            return stampInk(c)
        }
        paintValues(ctx, codes.map { Sky(met: $0)?.rawValue ?? "-" } + (0...100).map { Sky(wmo: $0).rawValue } + [stampDate()] + inks)
    }
}

private func registerOutfit() {
    add("outfit-colours") { ctx in
        let R = mulberry32(5)
        paintValues(ctx, (0..<1500).map { _ in
            let r = (R() * 256).rounded(.down), g = (R() * 256).rounded(.down), b = (R() * 256).rounded(.down)
            let a = Outfit.toHex(r, g, b), c = Outfit.hsl(R() * 800 - 300, R(), R()), v = Outfit.rgbHsl(r, g, b), lab = Outfit.rgbLab(r, g, b)
            let name = Outfit.Color(hex: a, share: 1, h: v.h, s: v.s, l: v.l).name
            let parts: [String] = [
                a, c, n9(v.h), n9(v.s), n9(v.l), n9(Outfit.contrast(a, c)), Outfit.ensure(a, c, 4.5), Outfit.mixHex(a, c, R()), "\(Outfit.isSkin(r, g, b))",
                [n9(lab.0), n9(lab.1), n9(lab.2)].joined(separator: ","), name,
            ]
            return parts.joined(separator: "|")
        })
    }
    for masked in [false, true] {
        add("outfit-analyse-\(masked ? 1 : 0)") { ctx in
            let tones: [[Double]?] = [nil, [20, 20, 24], [225, 225, 222], [180, 40, 60], [40, 120, 90], [240, 200, 60]]
            let base = cfgFromPreset("mc_ivory", "basic")
            var out: [String] = []
            for (k, tone) in tones.enumerated() {
                _ = PixelCanvas.run({ w, h, n in
                    var d = noise(w, h, 900 + k * 10 + n)
                    if let tone {
                        let R = mulberry32(k * 10 + n + 1)
                        for i in 0..<w * h where k < 3 || R() < 0.8 {
                            let g = (R() * 14).rounded(.down)
                            for j in 0..<3 { d[i * 4 + j] = byte(tone[j] + g) }
                        }
                    }
                    return d
                }) {
                    let photos = (0..<4).map { _ in StubImage("photo", 640, 480) }
                    let r = Outfit.analyse(photos, masks: masked ? photos.map { _ in grey(40, 30, 3) } : [])!
                    out.append("\(r.neutral)|\(r.masked)|\(r.main.hex)|\(r.accent?.hex ?? "")")
                    out += r.colors.map { [$0.hex, n9($0.share), n9($0.h), n9($0.s), n9($0.l)].joined(separator: "|") }
                    out += Outfit.schemes(r).map { [$0.id, $0.name, $0.why, describe($0.applied(to: base))].joined(separator: "|") }
                }
            }
            paintValues(ctx, out)
        }
    }
}

private func registerPoses() {
    add("pose-svg") { ctx in
        var out = POSES.flatMap { [$0.id, $0.name, $0.cap, $0.ed ?? "-", $0.svg] }
        for e in ["xmas", "ny", "basic", "val"] {
            out += [poses(e).map(\.id).joined(separator: ","), missions(e).map(\.id).joined(separator: ","), (SEQ[e] ?? []).joined(separator: ",")]
        }
        out += MISSIONS.map { [$0.id, $0.name, $0.cap, $0.icon ?? "-", $0.pose ?? "-", $0.ed ?? "-"].joined(separator: "|") }
        out += [(0, 0), (0, 8), (1, 8), (4, 8), (6, 8), (8, 8)].map { missionCheer($0, $1) }.map { $0.isEmpty ? "-" : $0 }
        paintValues(ctx, out)
    }
    add("pose-draw") { ctx in
        for (i, p) in POSES.enumerated() { p.draw(ctx, Double(i % 4 * 150), Double(i / 4 * 150), 150) }
    }
    add("pose-plan") { ctx in
        var out: [String] = []
        for (k, ed) in ["xmas", "ny", "basic", "val", "grad", "bday"].enumerated() {
            var plan = PosePlan(random: mulberry32(77 + k))
            for n in 0...20 { out.append(plan.mission(n, ed).id) }
            for n in 0...14 { out.append(plan.pose(n, ed).id) }
            for n in 0...14 { out.append(plan.pose(n, ed, shuffled: true).id) }
        }
        paintValues(ctx, out)
    }
    add("pose-labels") { ctx in
        let (cfg, L) = strip("mc_ivory", "basic")
        let s = 600 / L.H
        ctx.scale(s, s)
        MissionLabels([(mission("v3")!, false), (mission("point")!, true), (mission("cat")!, false), nil]).draw(ctx, L, cfg, scale: s, stage: .photos)
    }
}

private func registerHandAndPets() {
    add("hand") { ctx in
        let R = mulberry32(8)
        var hold = SignHold(), t = 5000.0, sign: HandSign?, out: [String] = []
        for _ in 0..<700 {
            if R() < 0.18 { sign = [nil, nil, .victory, .openPalm, .victory][Int(R() * 5)] }
            switch hold.feed(sign, t) {
            case let .hold(s, p): out.append("\(s.label) 그대로…\(n9(p))")
            case .fire: out.append("fire")
            case .none, .lost: out.append("-" + hold.testState)
            }
            t += 100 + (R() * 120).rounded(.down)
        }
        let hands: [[(sign: HandSign, score: Double)]] = [[(.victory, 0.7), (.openPalm, 0.9)], [(.victory, 0.59)], [], [(.victory, 0.6), (.victory, 0.6)]]
        out += hands.map { SignHold.best($0)?.rawValue ?? "-" }
        out += ["김치", "하나 둘 김 치!", "CHEESE", "치즈요", "kim chi", "안녕"].map { "\(saidCheese($0))" }
        paintValues(ctx, out)
    }
    add("pet-art") { ctx in
        for (i, p) in PET_STICKERS.enumerated() {
            ctx.save()
            ctx.translate(110 + Double(i % 3 * 190), 110 + Double(i / 3 * 190))
            PET_ART[p.key]!(ctx, 180)
            ctx.restore()
        }
    }
    add("pet-sounds") { _ in   // for phototools-sounds.mjs: samples as Float32 in the folder PET_SOUNDS
        guard let folder = ProcessInfo.processInfo.environment["PET_SOUNDS"] else { return }
        for sound in PetSound.allCases.dropFirst() {
            let synth = MusicSynth(sampleRate: 44100, random: mulberry32(1))
            synth.play(sound)
            var left = [Float](repeating: 0, count: 57330), right = left
            synth.render(&left, &right, left.count)
            try? left.withUnsafeBytes { Data($0) }.write(to: URL(fileURLWithPath: folder).appendingPathComponent(sound.rawValue + ".f32"))
        }
    }
    add("pet-frames") { ctx in
        paintValues(ctx, ["xmas", "ny", "basic", "val"].flatMap { ed -> [String] in
            petFrames(edition: ed, layout: "square").flatMap { [$0.name, describe($0.cfg)] } + PET_STICKERS.map { "\($0.key)|\($0.name)" }
                + PetSound.allCases.map { $0.rawValue + $0.name }
        })
    }
}
