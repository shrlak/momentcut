import Foundation
@testable import MomentEngine

/// Shows bytes as 400 coloured squares, so that the comparison of pictures also compares files and numbers.
private func show(_ ctx: Canvas2D, _ bytes: [UInt8]) {
    let n = bytes.count, part = max(1, (n + 399) / 400)
    for i in 0..<400 {
        var h = UInt32(2166136261) ^ UInt32(n)
        for j in min(n, i * part)..<min(n, (i + 1) * part) { h = (h ^ UInt32(bytes[j])) &* 16777619 }
        let s = String((h ^ h >> 8) & 0xffffff, radix: 16)
        ctx.fillStyle = "#" + String(repeating: "0", count: 6 - s.count) + s
        ctx.fillRect(Double(i % 20 * 30), Double(i / 20 * 30), 30, 30)
    }
}
private func say(_ ctx: Canvas2D, _ text: String) { show(ctx, Array(text.utf8)) }

/// A moving picture without a canvas.
private func frame(_ w: Int, _ h: Int, _ t: Int, _ seed: Int) -> [UInt8] {
    let R = mulberry32(seed)
    var d: [UInt8] = []
    for y in 0..<h {
        for x in 0..<w {
            let dx = x - 20 - t * 3, dy = y - 25
            let inside = dx * dx + dy * dy < 300
            d.append(UInt8(inside ? 220 : x * 5 & 255))
            d.append(UInt8(inside ? 60 + t * 4 : y * 7 & 255))
            d.append(UInt8(inside ? Int(R() * 256) : (x + y) * 3 & 255))
            d.append(x == 3 ? 20 : 255)
        }
    }
    return d
}
private func gif(_ frames: [[UInt8]], _ w: Int, _ h: Int, _ palette: [UInt8], loop: Int? = 0, tolerance: Double = 10, delay: Double = 100) -> [UInt8] {
    let e = GifEncoder(width: w, height: h, palette: palette, loop: loop, tolerance: tolerance)
    for f in frames { e.addFrame(f, delay: delay) }
    return [UInt8](e.finish())
}

private let strokes: [DoodleStroke] = [
    .init(t: .pen, c: "#e0344a", s: 6, p: [50, 60, 1, 120, 200, 1, 300, 90, 1, 420, 300, 1], lw: 600, lh: 1800),
    .init(t: .pen, c: "#3d5afe", s: 11, p: [80, 400, 0.6, 200, 420, 0.9, 310, 520, 1.4, 500, 470, 0.4], lw: 600, lh: 1800),
    .init(t: .brush, c: "#1b1b22", s: 9.5, p: [30, 700, 0.5, 200, 640, 1.2], lw: 600, lh: 1800),
    .init(t: .highlighter, c: "#ffe14d", s: 11, p: [60, 150, 1, 300, 160, 1, 520, 140, 1], lw: 600, lh: 1800),
    .init(t: .eraser, c: "#000000", s: 6, p: [250, 0, 1, 260, 300, 1, 240, 800, 1], lw: 600, lh: 1800),
    .init(t: .pen, c: "#3fb27f", s: 11, p: [300, 900, 1.3], lw: 600, lh: 1800),
    .init(t: .highlighter, c: "#ff8fb1", s: 6, p: [100, 100, 1, 900, 500, 1], lw: 1800, lh: 600),
]

/// Cases of Sources/MomentEngine/Makers. The same calls are in apple/tools/engine-parity/helpers-makers.mjs.
func registerMakersHelpers() {
    registerFileHelpers()
    registerDoodleHelpers()
    registerMotionHelpers()
    registerFlipbookHelpers()
    registerCardHelpers()
    registerEventHelpers()
}

private func registerFileHelpers() {
    helpers["makers-gif"] = { ctx in
        let f = [0, 1, 2, 2, 5].map { frame(90, 70, $0, 5 + $0) }
        show(ctx, gif(f, 90, 70, GifEncoder.palette([f[0], f[2], f[4]]), tolerance: 8))
    }
    helpers["makers-gif-few-colours"] = { ctx in
        let f = [0, 9].map { frame(333, 210, $0, 3) }
        show(ctx, gif(f, 333, 210, GifEncoder.palette(f, 20), loop: nil, tolerance: 0, delay: 83))
    }
    helpers["makers-gif-noise"] = { ctx in
        let R = mulberry32(9)
        let f = (0..<2).map { _ in (0..<(400 * 350 * 4)).map { $0 % 4 == 3 ? UInt8(255) : UInt8(R() * 256) } }
        show(ctx, gif(f, 400, 350, GifEncoder.palette(f), loop: 2))
    }
    helpers["makers-gif-one-colour"] = { ctx in
        let f = [UInt8](repeating: 255, count: 700 * 500 * 4)
        show(ctx, gif([f, f], 700, 500, GifEncoder.palette([[UInt8](repeating: 0, count: 8)])))
    }
    helpers["makers-qr"] = { ctx in
        let text = String(repeating: "https://shrlak.github.io/momentcut/?msg=abcDEF0123456789~", count: 20)
        var s = ""
        for level in [QRCode.Correction.low, .medium, .quartile, .high] {
            for n in [1, 17, 40, 90, 130, 200, 300, 480, 900] {
                let q = QRCode(String(text.prefix(n)), correction: level)!
                s += "\(q.count)" + q.modules.map { $0 ? "1" : "0" }.joined()
            }
        }
        say(ctx, s)
    }
    for (layout, left, side, label) in [("strip", false, 150.0, "찍으면 목소리 메시지 ▶"), ("wide", true, 200, "찍으면 영상 편지 ▶"), ("square", false, 200, "찍으면 영상 편지 ▶")] {
        helpers["makers-plate-" + layout] = { ctx in
            let L = getLayout(layout)
            ctx.resize(width: Int(L.W), height: Int(L.H))
            MessageQRPlate("https://shrlak.github.io/momentcut/?msg=Ab3dE6gH9jK2mN5pQ8sT1v", label: label, left: left, side: side)!.draw(ctx, L)
        }
    }
}

private func registerDoodleHelpers() {
    for layout in ["strip", "wide", "square"] {
        helpers["makers-doodle-" + layout] = { ctx in
            let L = getLayout(layout), W = Int(jsRound(L.W * 0.7)), H = Int(jsRound(L.H * 0.7))
            ctx.resize(width: W, height: H)
            ctx.drawImage(DoodleLayer(strokes).picture(W, H, L), 0, 0)
        }
    }
    helpers["makers-doodle-points"] = { ctx in
        let R = mulberry32(4)
        var s = ""
        for tool in [DoodleStroke.Tool.pen, .brush, .highlighter, .eraser] {
            for isPencil in [false, true] {
                for layout in ["strip", "wide"] {
                    var pen = DoodlePen(tool: tool, color: "#e0344a", size: 7, layout: getLayout(layout))
                    var t = 1000.0
                    for i in 0..<60 {
                        t += R() * 30
                        let x = R() * 0.1 + Double(i) / 70
                        let y = 0.4 + R() * (i % 9 != 0 ? 0.01 : 0.2)
                        let pressure = i % 13 != 0 ? R() : 0
                        pen.add(x, y, time: t, pressure: isPencil ? pressure : nil)
                    }
                    s += ([pen.stroke.s] + pen.stroke.p).map(js).joined(separator: ",") + ";"
                }
            }
        }
        say(ctx, s)
    }
    helpers["makers-doodle-undo"] = { ctx in
        var d = Doodle(), s = "", n = 0
        for c in "aaauuarruccuuauraacuurrrraucr" {
            switch c {
            case "a":
                d.add(.init(t: .pen, c: "#\(n)", s: 1, p: [1, 1, 1], lw: 1, lh: 1))
                n += 1
            case "u": d.undo()
            case "r": d.redo()
            default: d.clear()
            }
            s += d.strokes.map(\.c).joined() + "\(d.canUndo)\(d.canRedo);"
        }
        say(ctx, s)
    }
}

private func photo(_ i: Int, _ w: Int, _ h: Int) -> Canvas2D {
    let c = Engine.makeCanvas(w, h)
    c.drawImage(StubImage("photo\(i)", 1280, 960), 0, 0, Double(w), Double(h))
    return c
}
/// Shows a finished canvas as the result.
private func present(_ ctx: Canvas2D, _ c: Canvas2D) {
    ctx.resize(width: c.width, height: c.height)
    ctx.drawImage(c, 0, 0)
}
private func config(_ change: (inout FrameConfig) -> Void = { _ in }) -> FrameConfig {
    let json = ##"{"layout":"strip","bg":"mcb_ivory","titleText":"우리 사진","message":"오늘","dateOn":true,"dateFmt":"dot","brandOn":true,"brandText":"MOMENT CUT","filter":"none","titleFont":"serif","titleColor":"#8a2433","textColor":"#444444","top":[],"corner":"none","bottom":"none","border":"none","borderColor":"#ffffff","bgColor":"#2a4d7a","edition":"basic","preset":"","mood":""}"##
    var cfg = try! JSONDecoder().decode(FrameConfig.self, from: Data(json.utf8))
    change(&cfg)
    return cfg
}
private func joined(_ bytes: Data) -> String { bytes.map(String.init).joined(separator: ",") }

private func registerMotionHelpers() {
    helpers["makers-motion-recorder"] = { ctx in
        var m = MotionRecorder<Int>(), n = 0, cam = true, shooting = true, s = ""
        var shots = (0..<4).map { _ in UUID() }
        func frame() -> Int? {
            if !cam { return nil }
            n += 1
            return n
        }
        func tick(_ k: Int) {
            // the web app takes no picture while nothing is going on
            for _ in 0..<k { m.tick(shooting || isWaiting() ? frame() : nil, isShooting: shooting) }
        }
        var openUntil = 0
        func isWaiting() -> Bool {
            openUntil -= 1
            return openUntil >= 0
        }
        func shoot(_ i: Int) {
            shots[i] = UUID()
            m.shutter(i, shot: shots[i], now: frame())
            openUntil = Motion.POST
        }
        func note(_ chosen: [Int]) {
            openUntil = 0
            let clips = m.clips(for: chosen.map { ($0, shots[$0]) })
            s += (clips.map { $0.map { "\($0.id):" + $0.frames.map(String.init).joined(separator: ",") }.joined(separator: "|") } ?? "none") + ";"
        }
        tick(5); shoot(0); tick(30); shoot(1); tick(3); shoot(2)
        cam = false; tick(2); cam = true; tick(20); shoot(3); note([0, 1, 2, 3])
        shoot(1); tick(2); shoot(1); shooting = false; tick(12); note([3, 1, 0, 2]); tick(3)
        cam = false; shoot(2); note([0, 1, 2, 3]); cam = true; shoot(2); note([2, 2, 0, 1])
        shots[0] = UUID(); note([0, 1, 2, 3])
        say(ctx, s + Motion.seqOf().map(String.init).joined(separator: ","))
    }
    for (name, w, h, mirror) in [("wide", 1280, 720, true), ("tall", 480, 640, false)] {
        helpers["makers-motion-grab-" + name] = { ctx in
            let c = Engine.makeCanvas(Motion.FW, Motion.FH)
            Motion.grab(c, photo(2, w, h), mirror: mirror)
            ctx.drawImage(c, 0, 0)
        }
    }
    for layout in ["strip", "wide"] {
        helpers["makers-motion-strip-" + layout] = { ctx in
            let sticker = Sticker(x: 0.5, y: 0.2, s: 60, r: 0.2, t: "text", e: "안녕", c: "#ffffff")
            let strip = MotionStrip([], config { $0.layout = layout }, stickers: [sticker])
            strip.draw((0..<4).map { photo(($0 + 5) % 12, Motion.FW, Motion.FH) }, ctx, scale: Motion.gifScale(strip.layout, 0.8))
        }
    }
    helpers["makers-motion-gif"] = { ctx in
        var log = ""
        for limit in [90000, 1_000_000_000] {
            let L = getLayout("strip", config())
            let note = { (p: Double, a: Int) -> Bool in
                log += "\(a):\(js(p)) "
                return true
            }
            let data = MotionStrip.makeGif(L, limit: limit, zoom: 0.15, progress: note) { t, scale in
                let size = MotionStrip.size(L, scale)
                return frame(size.w, size.h, t, 5 + t)
            }
            log += joined(data!)
        }
        say(ctx, log)
    }
}

private func registerFlipbookHelpers() {
    helpers["makers-flipbook-grain"] = { show($0, Flipbook.paperGrain(mulberry32(1229)).data) }
    let cases: [(String, Int, Int, Double, Bool, Int)] = [
        ("cover", 720, 18, 0.2, false, 5), ("turn-cover", 720, 18, 1.3, false, 5), ("turn-start", 720, 18, 1.97, false, 5), ("photo", 500, 18, 3.0, false, 5),
        ("turn-late", 360, 12, 2.17, false, 5), ("motion", 360, 12, 3.33, true, 64), ("last", 288, 12, 99.5, true, 7), ("final", 720, 18, 5.1, false, 4)]
    for (i, (name, side, strips, t, isMotion, n)) in cases.enumerated() {
        helpers["makers-flipbook-" + name] = { ctx in
            let cfg = config {
                if i % 2 == 0 { return }
                $0.bg = "studio"
                var fx = FrameConfig.BackgroundFx()
                fx.c1 = "#a04060"
                $0.bgFx = fx
                $0.titleText = " 아주 긴 제목을 넣어도 줄어들어요 정말로 길어요 "
                $0.message = ""
            }
            let pages = Flipbook.Pages(isMotion: isMotion, list: (0..<n).map { StubImage("photo\($0 % 12)", 1280, 960) })
            let page = i > 3 ? PageColors(top: "#f4e8d2", bottom: "#d0c0e0", glowA: "", glowB: "", glowC: "", tint: [], check: .init(faint: 0, muted: 0, text: 0)) : nil
            let final = name == "last" ? nil : i % 3 != 0 ? photo(3, 300, 900) : photo(3, 900, 300)
            ctx.resize(width: side, height: side)
            FlipbookScene(side, pages, cfg, final: final, page: page, strips: strips)!.draw(ctx, t)
        }
    }
    helpers["makers-flipbook-pages"] = { ctx in
        say(ctx, [1, 20, 64, 65, 80, 120, 180].map { Flipbook.thinned(Array(0..<$0)).map(String.init).joined(separator: ",") + ";" }.joined())
    }
    helpers["makers-flipbook-gif"] = { ctx in
        var log = ""
        for (limit, duration) in [(150000, 1.53), (1_000_000_000, 1.1)] {
            let data = Flipbook.makeGif(limit: limit, progress: { _, _ in true }, zoom: 0.25) { size in
                (duration, { t in
                    log += js(t) + " "
                    return frame(size, size, Int(jsRound(t * 20)), 7)
                })
            }
            log += "\(data!.count):" + joined(data!)
        }
        say(ctx, log)
    }
}

private func registerCardHelpers() {
    let full = ["to": "지우에게", "from": "민지", "title": "새해 복 많이 받으세요", "line": "올해도 잘 부탁해요 언제나 고마워",
                "message": "새해에는 늘 건강하고 좋은 일만 가득하길 바라요.\n\n띄어쓰기없이아주길게이어지는글도칸에맞게나누어져야해요정말로그래요 Thank you so much for everything!",
                "when": "1월 11일 토요일 저녁 6시", "where": "우리 집 거실 그리고 옥상까지 전부 다 빌린 아주 넓은 ○○카페 2층", "memo": "오는지 1월 5일까지 알려 주세요"]
    let few = ["title": "Hi 🎉", "message": "짧은 글"]
    let looks: [String: (String, String, String, String)] = [
        "xmas": ("#fbf6ec", "#7d1220", "#1f7048", "snow"), "ny": ("#f7efe0", "#9b1b25", "#c48c28", "knots"), "love": ("#fff1f4", "#a3194f", "#e8487a", "hearts"),
        "daily": ("#f4f7fb", "#22345f", "#5a8fd0", "dots"), "travel": ("#eef8f6", "#145a5a", "#e39a3b", "waves"), "party": ("#fff6ea", "#8a2a5a", "#e8487a", "confetti"),
        "gather": ("#f3f6fb", "#22345f", "#f2a93b", "stars"), "wedding": ("#fbf8f2", "#5b4a33", "#b9975b", "leaves"), "event": ("#f2f5f0", "#1f4f36", "#3a8f62", "ribbon"),
        "thanks": ("#fdf7ee", "#6b3a1e", "#e39a3b", "dots"), "congrats": ("#f4f1fb", "#3a1f78", "#f2c14e", "confetti"), "teacher": ("#f3f8f1", "#24553a", "#c8202f", "leaves"),
        "family": ("#fff3f1", "#8a1f2e", "#e8627c", "hearts")]
    let sizes = ["strip": (600, 1800), "wide": (1800, 600), "square": (1200, 1200)]
    let cases: [(CardArt.Kind, String, String, Bool, String, Double)] = [
        (.postcard, "xmas", "front", true, "strip", 0.4), (.postcard, "ny", "front", false, "wide", 0.4), (.postcard, "love", "front", true, "square", 0.4),
        (.postcard, "daily", "back", true, "strip", 0.4), (.postcard, "travel", "back", false, "wide", 1), (.postcard, "travel", "front", true, "strip", 0.3),
        (.invite, "party", "cover", true, "strip", 0.4), (.invite, "gather", "inside", true, "square", 0.4), (.invite, "wedding", "inside", false, "strip", 0.4),
        (.invite, "wedding", "sheet-out", true, "wide", 0.3), (.invite, "event", "sheet-in", true, "strip", 0.3), (.thanks, "thanks", "cover", true, "strip", 0.4),
        (.thanks, "congrats", "cover", false, "wide", 0.4), (.thanks, "teacher", "inside", true, "strip", 0.4), (.thanks, "family", "sheet-out", false, "square", 0.3)]
    for (kind, id, page, isFull, layout, scale) in cases {
        helpers["makers-card-\(id)-\(page)"] = { ctx in
            let look = looks[id]!, size = sizes[layout]!
            var art = CardArt(kind: kind, id: id, paper: look.0, ink: look.1, accent: look.2, motif: look.3, texts: isFull ? full : few)
            art.cutsHoles = true
            present(ctx, Cards.render(page, art, photo: photo(4, size.0, size.1), layout: getLayout(layout), scale: scale))
        }
    }
    helpers["makers-card-pdf"] = { ctx in
        let j = frame(30, 20, 1, 3)
        show(ctx, [UInt8](Cards.buildPDF([(Data(j), 1800, 1200), (Data(j[..<77]), 3001, 2111)])))
    }
}

private func registerEventHelpers() {
    let covers: [(ScratchCover.Look, Double, Double)] = [(.gold, 600, 1800), (.snow, 1800, 600), (.hanji, 1200, 1200), (.rose, 600, 1800)]
    for (cover, w, h) in covers {
        helpers["makers-scratch-" + cover.rawValue] = { ctx in
            let width = min(440, 720 * 0.66 * w / h)   // the window of the browser is 1280 × 720
            let card = ScratchCover(width: width, height: width * h / w, photo: (w, h), scale: 3, cover: cover, title: "긁어서 열어 보세요")
            card.scratch(from: (20, 30), to: (20, 30))
            card.scratch(from: (20, 60), to: (130, 210))
            card.scratch(from: (140, 90), to: (-5, 150))
            present(ctx, card.canvas)
            let s = String(Int(jsRound(card.progress * 1e6)), radix: 16)
            ctx.fillStyle = "#" + String(repeating: "0", count: 6 - s.count) + s
            ctx.fillRect(0, 0, 20, 20)
        }
    }
    helpers["makers-confetti"] = { ctx in
        var burst = ConfettiBurst(300, 200)
        for i in 0..<12 { burst.step(ctx, Double(i + 1) * 0.05) }
    }
    let pairs: [(String, (Int, Int), (Int, Int), String)] = [("tall", (600, 1800), (600, 1800), "첫 여행"), ("mixed", (1800, 600), (1200, 1200), ""), ("wide", (1800, 600), (1500, 1000), "")]
    for (name, a, b, title) in pairs {
        helpers["makers-capsule-" + name] = { ctx in
            present(ctx, combineCapsule(photo(1, a.0, a.1), photo(6, b.0, b.1), title: title, created: Date(timeIntervalSince1970: 1_767_063_600)))
        }
    }
    let events: [(EventOverlay, FrameConfig.SlotBorder?)] = [
        (.init(type: .wedding, name: "민지 ♥ 준호", bg: "#f8f3e9", accent: "#a9843a", monogram: "M & J"), .init(w: 2, c: "#a9843a")),
        (.init(type: .wedding, name: "밤 결혼식", bg: "#1f2a44", accent: "#d9b873", monogram: "민지준호WW"), nil),
        (.init(type: .church, name: "청년부", bg: "#f7f5ef", accent: "#4a5f8f"), nil),
        (.init(type: .church, name: "성탄", bg: "#20264a", accent: "#e7d9a8"), nil),
        (.init(type: .company, name: "2027 신년회", bg: "#ffffff", accent: "#1f4ea8"), nil),
        (.init(type: .birthday, name: "지우의 열 번째 생일 🎂", bg: "#fff0f4", accent: "#d0457a"), .init(w: 3, c: "#ffffff")),
        (.init(type: .birthday, name: "밤", bg: "#2a1840", accent: "#ffb3d1"), nil),
        (.init(type: .club, name: "사진 동아리", bg: "#eef5ff", accent: "#2a6f9e"), .init(w: 2, c: "#2a6f9e")),
        (.init(type: .club, name: "밤", bg: "#151a3a", accent: "#f2c14e"), nil),
        (.init(type: .other, name: "우리들의 모임", bg: "#1c2147", accent: "#f2c14e"), nil)]
    for (i, (event, border)) in events.enumerated() {
        for layout in i % 2 != 0 ? ["wide", "grid9"] : ["strip", "square", "grid6"] {
            helpers["makers-event-\(i)-\(layout)"] = { ctx in
                var cfg = FrameConfig()
                cfg.slotBorder = border
                present(ctx, event.picture(layout, cfg, scale: i % 3 != 0 ? 1 : 2))
            }
        }
    }
}
