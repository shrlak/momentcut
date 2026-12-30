import Foundation

// 포즈 가이드 and 포즈 미션: the figures of the countdown card, and which pose or mission comes with which shot.

/// One pose: a figure in a box of 200 × 200, made of simple lines.
public struct Pose: Identifiable, Sendable {
    /// A line through points (x, y, x, y …), or a path.
    enum Arm: Sendable { case points([Double]), path(String) }
    typealias Dot = (x: Double, y: Double, r: Double)
    public let id: String
    public let name: String
    public let cap: String
    /// nil: fits every edition
    public var ed: String?
    var head = (x: 100.0, y: 68.0)
    var arms: [Arm] = []
    var hands: [Dot] = []
    var fingers: [(Double, Double, Double, Double)] = []
    /// shapes behind the arms (a hat)
    var fill: [String] = []
    /// shapes in front of them (a gift box)
    var front: [String] = []
    /// golden lines that show movement
    var deco: String?
    var spark: [Dot] = []
    var bubbles: [Dot] = []
    var balls: [Dot] = []
    var ring: Dot?
}

/// One part of a drawn figure, in the order of drawing. Colours are CSS colours.
public struct PoseShape: Sendable {
    public enum Kind: Sendable {
        case circle(x: Double, y: Double, r: Double)
        /// path data like in SVG
        case path(String)
        case polyline([Double])
        case line(Double, Double, Double, Double)
    }
    public let kind: Kind
    public var fill: String?
    public var stroke: String?
    public var width = 0.0
    public var roundCap = false
    public var roundJoin = false
}

extension Pose {
    static let white = "#ffffff", ink = "rgba(11,18,48,.82)", gold = "#f2c14e"

    /// Everything that is drawn: the figure with a white outline, so that it can be seen on any camera picture.
    public var shapes: [PoseShape] {
        var out = body(Self.white, 3) + body(Self.ink, 0)
        for arm in arms {   // every arm has its own outline, so that arms in front of the body can still be seen
            for (color, width) in [(Self.white, 22.0), (Self.ink, 15)] {
                let kind: PoseShape.Kind = switch arm {
                case let .points(p): .polyline(p)
                case let .path(d): .path(d)
                }
                out.append(PoseShape(kind: kind, stroke: color, width: width, roundCap: true, roundJoin: true))
            }
        }
        for f in fingers {
            for (color, width) in [(Self.white, 11.0), (Self.ink, 6)] {
                out.append(PoseShape(kind: .line(f.0, f.1, f.2, f.3), stroke: color, width: width, roundCap: true))
            }
        }
        for h in hands + balls {
            out.append(PoseShape(kind: .circle(x: h.x, y: h.y, r: h.r + 3), fill: Self.white))
            out.append(PoseShape(kind: .circle(x: h.x, y: h.y, r: h.r), fill: Self.ink))
        }
        out += front.map { PoseShape(kind: .path($0), fill: Self.ink, stroke: Self.white, width: 3, roundJoin: true) }
        if let deco { out.append(PoseShape(kind: .path(deco), stroke: Self.gold, width: 4, roundCap: true)) }
        out += spark.map { PoseShape(kind: .path(sparkle($0.x, $0.y, $0.r)), fill: Self.gold) }
        out += (bubbles + (ring.map { [$0] } ?? [])).map { PoseShape(kind: .circle(x: $0.x, y: $0.y, r: $0.r), stroke: Self.gold, width: 3) }
        return out
    }

    private func body(_ color: String, _ pad: Double) -> [PoseShape] {
        [PoseShape(kind: .circle(x: head.x, y: head.y, r: 26 + pad), fill: color)]
            + (["M56 202C56 152 66 130 100 128C134 130 144 152 144 202Z"] + fill).map {
                PoseShape(kind: .path($0), fill: color, stroke: color, width: pad * 2, roundJoin: true)
            }
    }

    private func sparkle(_ x: Double, _ y: Double, _ s: Double) -> String {
        let q = s * 0.25
        let points = [(x, y - s), (x + q, y - q), (x + s, y), (x + q, y + q), (x, y + s), (x - q, y + q), (x - s, y), (x - q, y - q)]
        return "M" + points.map { js($0.0) + " " + js($0.1) }.joined(separator: "L") + "Z"
    }

    /// The figure as an SVG picture.
    public var svg: String {
        "<svg viewBox=\"0 0 200 200\" aria-hidden=\"true\" focusable=\"false\" xmlns=\"http://www.w3.org/2000/svg\">" + shapes.map(\.svg).joined() + "</svg>"
    }

    /// Draws the figure into the square (x, y, size).
    public func draw(_ ctx: Canvas2D, _ x: Double = 0, _ y: Double = 0, _ size: Double = 200) {
        ctx.save()
        ctx.translate(x, y)
        ctx.scale(size / 200, size / 200)
        for s in shapes { s.draw(ctx) }
        ctx.restore()
    }
}

extension PoseShape {
    var svg: String {
        var line = false
        var s = switch kind {
        case let .circle(x, y, r): "<circle cx=\"\(js(x))\" cy=\"\(js(y))\" r=\"\(js(r))\""
        case let .path(d): "<path d=\"\(d)\""
        case let .polyline(p): "<polyline points=\"\(p.map(js).joined(separator: " "))\""
        case let .line(a, b, c, d): "<line x1=\"\(js(a))\" y1=\"\(js(b))\" x2=\"\(js(c))\" y2=\"\(js(d))\""
        }
        if case .line = kind { line = true }
        if !line { s += " fill=\"\(fill ?? "none")\"" }
        if let stroke { s += " stroke=\"\(stroke)\" stroke-width=\"\(js(width))\"" }
        if roundCap { s += " stroke-linecap=\"round\"" }
        if roundJoin { s += " stroke-linejoin=\"round\"" }
        return s + "/>"
    }

    func draw(_ ctx: Canvas2D) {
        ctx.beginPath()
        switch kind {
        case let .circle(x, y, r): ctx.arc(x, y, r, 0, .pi * 2)
        case let .path(d): svgPath(ctx, d)
        case let .polyline(p):
            for i in stride(from: 0, to: p.count, by: 2) {
                if i == 0 { ctx.moveTo(p[0], p[1]) } else { ctx.lineTo(p[i], p[i + 1]) }
            }
        case let .line(a, b, c, d):
            ctx.moveTo(a, b)
            ctx.lineTo(c, d)
        }
        if let fill {
            ctx.fillStyle = fill
            ctx.fill()
        }
        if let stroke, width > 0 {
            ctx.strokeStyle = stroke
            ctx.lineWidth = width
            ctx.lineCap = roundCap ? "round" : "butt"
            ctx.lineJoin = roundJoin ? "round" : "miter"
            ctx.miterLimit = 4
            ctx.stroke()
        }
    }
}

/// Adds SVG path data to the current path. Knows M L H V C Q Z, big (absolute) and small (relative).
func svgPath(_ ctx: Canvas2D, _ d: String) {
    var tokens: [String] = []
    for ch in d {
        let last = tokens.last ?? ""
        if ch.isLetter { tokens.append(String(ch)) }
        else if ch == " " || ch == "," { tokens.append("") }
        else if ch == "-" || last.first?.isLetter == true || tokens.isEmpty || (ch == "." && last.contains(".")) { tokens.append(String(ch)) }
        else { tokens[tokens.count - 1].append(ch) }
    }
    tokens.removeAll { $0.isEmpty }
    var i = 0, command = "M"
    var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0
    func next() -> Double {
        i += 1
        return i <= tokens.count ? Double(tokens[i - 1]) ?? 0 : 0
    }
    while i < tokens.count {
        if tokens[i].first!.isLetter {
            command = tokens[i]
            i += 1
        }
        let relative = command == command.lowercased()
        let ox = relative ? x : 0, oy = relative ? y : 0
        switch command.uppercased() {
        case "M":
            x = ox + next()
            y = oy + next()
            (startX, startY) = (x, y)
            ctx.moveTo(x, y)
            command = relative ? "l" : "L"   // further pairs are lines
        case "L":
            x = ox + next()
            y = oy + next()
            ctx.lineTo(x, y)
        case "H":
            x = ox + next()
            ctx.lineTo(x, y)
        case "V":
            y = oy + next()
            ctx.lineTo(x, y)
        case "Q":
            let cx = ox + next(), cy = oy + next()
            x = ox + next()
            y = oy + next()
            ctx.quadraticCurveTo(cx, cy, x, y)
        case "C":
            let ax = ox + next(), ay = oy + next(), bx = ox + next(), by = oy + next()
            x = ox + next()
            y = oy + next()
            ctx.bezierCurveTo(ax, ay, bx, by, x, y)
        case "Z":
            ctx.closePath()
            (x, y) = (startX, startY)
        default: return
        }
    }
}

// MARK: the poses

public let POSES: [Pose] = [
    Pose(id: "v", name: "브이!", cap: "손가락 두 개를 얼굴 옆에 대요", arms: [.points([128, 138, 154, 148, 140, 98])], hands: [(137, 92, 9)],
         fingers: [(134, 86, 126, 62), (141, 86, 148, 63)], spark: [(164, 54, 7)]),
    Pose(id: "heart", name: "머리 위 큰 하트", cap: "두 팔로 하트를 만들어요", head: (100, 80),
         arms: [.path("M72 140C40 114 34 58 66 36C82 26 96 34 100 46"), .path("M128 140C160 114 166 58 134 36C118 26 104 34 100 46")]),
    Pose(id: "wave", name: "안녕~", cap: "카메라에 손을 흔들어요", arms: [.points([128, 138, 158, 124, 164, 76])], hands: [(164, 66, 11)],
         fingers: [(157, 58, 153, 45), (164, 56, 164, 42), (171, 58, 175, 45)], deco: "M184 50Q192 66 184 82M146 44Q140 54 144 64"),
    Pose(id: "cheek", name: "볼 꾹", cap: "검지로 양 볼을 콕 눌러요", arms: [.points([72, 138, 50, 128, 78, 92]), .points([128, 138, 150, 128, 122, 92])],
         hands: [(79, 90, 8), (121, 90, 8)], fingers: [(82, 85, 89, 79), (118, 85, 111, 79)], spark: [(60, 62, 6), (140, 62, 6)]),
    Pose(id: "jump", name: "만세 점프!", cap: "하나 둘 셋에 두 팔을 번쩍", arms: [.points([72, 138, 56, 96, 50, 42]), .points([128, 138, 144, 96, 150, 42])],
         hands: [(50, 33, 10), (150, 33, 10)], deco: "M28 150v26M40 162v24M172 150v26M160 162v24"),
    Pose(id: "flower", name: "꽃받침", cap: "두 손으로 얼굴을 받쳐요", arms: [.points([72, 138, 60, 122, 86, 104]), .points([128, 138, 140, 122, 114, 104])],
         hands: [(88, 101, 9), (112, 101, 9)], deco: "M80 106q-15 5-20-8M120 106q15 5 20-8M90 112q-6 13-17 11M110 112q6 13 17 11"),
    Pose(id: "surprise", name: "깜짝!", cap: "두 손을 볼에 대고 놀라요", arms: [.points([72, 138, 44, 122, 70, 92]), .points([128, 138, 156, 122, 130, 92])],
         hands: [(71, 89, 11), (129, 89, 11)], deco: "M40 26v22M40 56v2M160 26v22M160 56v2", ring: (100, 84, 6)),
    Pose(id: "think", name: "음… 생각 중", cap: "턱에 손을 살짝 대요", arms: [.points([128, 138, 148, 130, 113, 98]), .points([72, 138, 80, 164, 124, 152])],
         hands: [(111, 95, 9)], bubbles: [(162, 32, 12), (147, 52, 5), (139, 63, 3)]),
    Pose(id: "hoho", name: "호호호", cap: "산타처럼 배를 잡고 웃어요", ed: "xmas",
         arms: [.points([72, 138, 58, 168, 92, 182]), .points([128, 138, 142, 168, 108, 182])], hands: [(94, 180, 9), (106, 180, 9)],
         fill: ["M72 60Q94 16 136 32L131 56Q100 46 72 60Z"], deco: "M152 92l10-4M154 104h12M48 92l-10-4M46 104h-12", balls: [(139, 33, 7)]),
    Pose(id: "gift", name: "선물 받았다!", cap: "두 손으로 선물을 내밀어요", ed: "xmas",
         arms: [.points([72, 138, 60, 168, 76, 166]), .points([128, 138, 140, 168, 124, 166])], hands: [(76, 166, 8), (124, 166, 8)],
         front: ["M78 146h44v38h-44Z"], deco: "M100 148v36M76 164h48M100 148q-10-13-17-3q7 7 17 3q10-13 17-3q-7 7-17 3"),
    Pose(id: "sebae", name: "새해 인사", cap: "두 손을 모으고 꾸벅 인사해요", ed: "ny", head: (100, 76),
         arms: [.points([72, 138, 76, 170, 98, 160]), .points([128, 138, 124, 170, 102, 160])], hands: [(100, 160, 11)], deco: "M76 36q24-14 48 0"),
    Pose(id: "bok", name: "복 받으세요!", cap: "두 주먹을 불끈 쥐어요", ed: "ny", arms: [.points([72, 138, 46, 146, 50, 106]), .points([128, 138, 154, 146, 150, 106])],
         hands: [(50, 97, 11), (150, 97, 11)], spark: [(30, 78, 7), (170, 78, 7), (100, 22, 6)]),
]

/// The fixed order of the poses during a session.
let SEQ: [String: [String]] = [
    "xmas": ["v", "heart", "hoho", "cheek", "wave", "flower", "gift", "surprise"],
    "ny": ["v", "sebae", "heart", "cheek", "bok", "flower", "jump", "think"],
    "basic": ["v", "heart", "cheek", "wave", "flower", "jump", "surprise", "think"],
]

private func poseEd(_ ed: String) -> String { ed == "ny" || ed == "basic" ? ed : "xmas" }

public func pose(_ id: String) -> Pose? { POSES.first { $0.id == id } }

/// All poses that fit an edition.
public func poses(_ ed: String) -> [Pose] { POSES.filter { $0.ed == nil || $0.ed == poseEd(ed) } }

// MARK: missions

/// A small task for one shot of the mission game.
public struct Mission: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let cap: String
    /// an emoji, when there is no figure
    public var icon: String?
    /// the id of a pose whose figure is shown
    public var pose: String?
    public var ed: String?
}

public let MISSIONS: [Mission] = [
    Mission(id: "pinch", name: "볼 꼬집기", cap: "옆 사람 볼을 살짝 꼬집어요", icon: "🤏"),
    Mission(id: "heart", name: "하트 만들기", cap: "손가락이든 팔이든 하트!", pose: "heart"),
    Mission(id: "back", name: "서로 등 대기", cap: "등을 맞대고 멋있게 서요", icon: "🧍"),
    Mission(id: "same", name: "같은 표정", cap: "다 같이 똑같은 표정을 지어요", icon: "🪞"),
    Mission(id: "v3", name: "브이 세 개", cap: "화면 속 브이를 세 개 만들어요", pose: "v"),
    Mission(id: "wow", name: "깜짝 놀라기", cap: "방금 유령을 본 것처럼!", pose: "surprise"),
    Mission(id: "wink", name: "윙크", cap: "한쪽 눈을 찡긋해요", icon: "😉"),
    Mission(id: "flower", name: "손 꽃받침", cap: "두 손으로 얼굴을 받쳐요", pose: "flower"),
    Mission(id: "puff", name: "볼 빵빵", cap: "볼에 바람을 가득 넣어요", icon: "🐡"),
    Mission(id: "point", name: "서로 가리키기", cap: "\"너 때문이야!\" 하고 가리켜요", icon: "👉"),
    Mission(id: "glasses", name: "손가락 안경", cap: "손가락으로 동그란 안경을 만들어요", icon: "👓"),
    Mission(id: "tall", name: "키 바꾸기", cap: "작은 사람은 크게, 큰 사람은 작게", icon: "📏"),
    Mission(id: "cat", name: "고양이 손", cap: "주먹을 쥐고 냐옹~", icon: "🐱"),
    Mission(id: "shh", name: "쉿, 비밀", cap: "검지를 입에 대고 비밀스럽게", icon: "🤫"),
    Mission(id: "think", name: "명탐정", cap: "턱을 짚고 범인을 찾아요", pose: "think"),
    Mission(id: "jump", name: "만세!", cap: "두 팔을 번쩍 들어요", pose: "jump"),
    Mission(id: "rudolph", name: "루돌프 뿔", cap: "손가락으로 머리 위에 뿔을 만들어요", icon: "🦌", ed: "xmas"),
    Mission(id: "hoho", name: "산타 웃음", cap: "배를 잡고 호호호!", pose: "hoho", ed: "xmas"),
    Mission(id: "cold", name: "추워서 덜덜", cap: "서로 꼭 붙어서 덜덜 떨어요", icon: "🥶", ed: "xmas"),
    Mission(id: "gift", name: "선물 받은 표정", cap: "세상에서 제일 기쁜 얼굴!", pose: "gift", ed: "xmas"),
    Mission(id: "sebae", name: "세배하기", cap: "두 손 모아 꾸벅 인사해요", pose: "sebae", ed: "ny"),
    Mission(id: "bok", name: "복 받아라!", cap: "두 주먹 불끈, 새해 기운 가득", pose: "bok", ed: "ny"),
    Mission(id: "yut", name: "윷 던지기", cap: "윷을 던지는 척! 모가 나와라", icon: "🪵", ed: "ny"),
    Mission(id: "tteok", name: "떡국 냠냠", cap: "떡국을 맛있게 먹는 척해요", icon: "🥣", ed: "ny"),
    Mission(id: "kiss", name: "손 키스", cap: "카메라에 쪽! 하고 날려요", icon: "💋", ed: "val"),
    Mission(id: "choco", name: "초콜릿 건네기", cap: "수줍게 초콜릿을 내밀어요", icon: "🍫", ed: "val"),
    Mission(id: "cap", name: "학사모 던지기", cap: "모자를 하늘로 던지는 척!", icon: "🎓", ed: "grad"),
    Mission(id: "diploma", name: "졸업장 자랑", cap: "두 손으로 자랑스럽게 들어요", icon: "📜", ed: "grad"),
    Mission(id: "candle", name: "촛불 후~", cap: "생일 초를 부는 척해요", icon: "🎂", ed: "bday"),
    Mission(id: "party", name: "폭죽 팡!", cap: "손으로 폭죽을 터뜨려요", icon: "🎉", ed: "bday"),
]

public func mission(_ id: String) -> Mission? { MISSIONS.first { $0.id == id } }

/// All missions that fit an edition.
public func missions(_ ed: String) -> [Mission] { MISSIONS.filter { $0.ed == nil || $0.ed == ed } }

/// The praise under "미션 성공 5/8".
public func missionCheer(_ done: Int, _ total: Int) -> String {
    if total == 0 { return "" }
    if done == total { return "완벽해요! 포즈 장인 인정 👑" }
    let share = Double(done) / Double(total)
    if share >= 0.75 { return "거의 다 성공! 👏" }
    if share >= 0.4 { return "좋아요, 웃음 가득 😆" }
    return done > 0 ? "시작이 반이에요 😉" : "성공한 컷을 눌러 표시해요"
}

/// Which pose or mission comes with which shot. A new plan for every session, so that it is shuffled anew.
public struct PosePlan {
    private let random: () -> Double
    private var poseOrder: (ed: String, ids: [String])?
    private var missionOrder: (ed: String, ids: [String])?

    public init(random: @escaping () -> Double = { Double.random(in: 0..<1) }) { self.random = random }

    private func shuffle<T>(_ list: [T]) -> [T] {
        var a = list
        for i in stride(from: a.count - 1, to: 0, by: -1) { a.swapAt(i, Int(random() * Double(i + 1))) }
        return a
    }

    /// The pose for shot `n`, counted from 1. `shuffled`: in random order instead of the fixed one.
    public mutating func pose(_ n: Int, _ ed: String, shuffled: Bool = false) -> Pose {
        let e = poseEd(ed)
        var ids = SEQ[e]!
        if shuffled {
            if poseOrder?.ed != e { poseOrder = (e, shuffle(poses(e).map(\.id))) }
            ids = poseOrder!.ids
        }
        return MomentEngine.pose(ids[(max(1, n) - 1) % ids.count])!
    }

    /// The mission for shot `n`, counted from 1. Up to two missions of the edition are among the first eight; no mission comes twice before all were there.
    public mutating func mission(_ n: Int, _ ed: String) -> Mission {
        if missionOrder?.ed != ed {
            let all = missions(ed)
            let special = shuffle(all.filter { $0.ed != nil })
            let rest = shuffle(all.filter { $0.ed == nil })
            let own = Array(special.prefix(2))
            let cut = 8 - own.count
            let first = shuffle(own + Array(rest.prefix(cut)))
            let later = shuffle(Array(rest.dropFirst(cut)) + Array(special.dropFirst(2)))
            missionOrder = (ed, (first + later).map(\.id))
        }
        let ids = missionOrder!.ids
        return MomentEngine.mission(ids[(max(1, n) - 1) % ids.count])!
    }
}

/// Prints the name of the mission into each photo.
public struct MissionLabels: StripLayer {
    /// One entry per photo place: the mission of that shot and whether it was done.
    public var labels: [(mission: Mission, done: Bool)?]
    public init(_ labels: [(mission: Mission, done: Bool)?]) { self.labels = labels }

    public func draw(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig, scale: Double, stage: LayerStage) {
        guard stage == .photos else { return }
        for case let (s, label?) in zip(L.slots, labels) {
            let fs = max(10, min(s.w, s.h) * 0.075)
            let pad = fs * 0.55
            let text = (label.done ? "✓ " : "") + Engine.translate(label.mission.name)
            ctx.save()
            ctx.font = "600 \(js(fs))px 'IBM Plex Sans KR','Apple SD Gothic Neo','Malgun Gothic',sans-serif"
            ctx.textBaseline = "middle"
            let bw = ctx.measureText(text) + pad * 2
            let bh = fs * 1.7
            let x = s.x + fs * 0.6
            let y = s.y + s.h - bh - fs * 0.6
            ctx.fillStyle = "rgba(6,10,28,.62)"
            rr(ctx, x, y, bw, bh, bh / 2)
            ctx.fill()
            ctx.fillStyle = "#ffffff"
            ctx.fillText(text, x + pad, y + bh / 2 + fs * 0.04)
            ctx.restore()
        }
    }
}
