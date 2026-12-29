import Foundation
import MomentEngine
import MomentServices
import Observation

/// 촬영 (home): the strip in the chosen frame, 일반 or 생일, number of photos and shape. Everything chosen here is there again next time.
@MainActor @Observable public final class HomeModel {
    /// One frame to swipe to, and one tile in 전체 보기.
    public struct Choice: Identifiable, Equatable {
        public enum Kind: Equatable {
            case theme(String)
            /// From 내 프레임
            case mine(SavedFrame)
            /// The one the person changed in 꾸미기 and did not save
            case own
        }
        public let id: String
        public let kind: Kind
        public let name: String
        /// How it looks: with the texts of now for the large picture.
        public let frame: FrameConfig
        /// Needs a plan. It can be looked at; 촬영 시작 or a tap in 전체 보기 shows the plans.
        public let isLocked: Bool
    }
    /// The home screen offers these two; the other editions come in through 프레임.
    public static let editions = ["basic", "bday"]
    public static let counts = PHOTO_COUNTS

    private let session: ShootSession, preferences: Preferences, saved: FrameStore, frames: () -> FramesModel, plans: any PlanGate
    /// A locked frame the person is looking at. It is not used until it is unlocked.
    private var looking: String?
    /// The own unsaved design; swiping on and back must not lose it.
    private var own: [String: FrameConfig] = [:]

    public init(session: ShootSession, preferences: Preferences, saved: FrameStore, frames: @escaping () -> FramesModel, plans: any PlanGate) {
        self.session = session; self.preferences = preferences; self.saved = saved; self.frames = frames; self.plans = plans
        keepOwn()
    }

    // MARK: edition

    public var edition: String { session.edition }
    public static func name(edition: String) -> String { L(MomentEngine.edition(edition).name) }
    /// "아이보리": the website writes "기본 · 아이보리".
    static func name(of preset: Preset) -> String { let name = L(preset.name); return preset.basic ? name.components(separatedBy: " · ").last ?? name : name }
    /// 일반 · 생일: with the frame that edition had last.
    public func choose(edition: String) {
        guard edition != session.edition else { return }
        keepOwn()
        looking = nil
        session.open(edition)
        keepOwn()
    }

    // MARK: frame

    /// Themes of the edition, plain ones first as on the website.
    public var themes: [Choice] {
        forEd(PRESETS, edition).map { Choice(id: $0.id, kind: .theme($0.id), name: Self.name(of: $0), frame: preview($0.id), isLocked: Self.isLocked($0, plans)) }
    }
    /// 내 프레임. One with a logo or an own picture needs 만들기 of a plan.
    public var mine: [Choice] {
        saved.frames.map {
            var frame = $0.cfg
            frame.layout = session.frame.layout
            return Choice(id: "my:" + $0.id, kind: .mine($0), name: $0.name, frame: frame, isLocked: (frame.logo != nil || frame.overlay != nil) && !plans.isOpen(.studio))
        }
    }
    /// Everything one can swipe through: the own design first, when there is one.
    public var choices: [Choice] {
        let mine = mine
        // Compared here too: the frame can have changed in 프레임 or 꾸미기 since `keepOwn`.
        let unsaved = isOwn(session.frame, mine) ? session.frame : own[edition]
        return (unsaved.map { [Choice(id: "own", kind: .own, name: L("내가 꾸민 프레임"), frame: $0.with(layout: session.frame.layout), isLocked: false)] } ?? []) + themes + mine
    }
    /// The frame that is used.
    private func chosen(in all: [Choice]) -> Choice {
        let frame = session.frame
        return all.first { if case .theme(let id) = $0.kind { id == frame.preset } else { false } }
            ?? all.first { if case .mine(let s) = $0.kind { s.cfg.isSameDesign(as: frame) } else { false } }
            ?? all[0]
    }
    /// The frame on the screen, large.
    public var shown: Choice { let all = choices; return all.first { $0.id == looking } ?? chosen(in: all) }
    /// What the large strip draws. The frame that is used shows the texts, the filter and the photo of now.
    public var shownFrame: FrameConfig { looking == nil ? session.frame : shown.frame }
    public func picture(scale: Double = 0.6) -> any CanvasImage {
        guard looking != nil else { return session.strip([], scale: scale) }
        return Self.picture(shownFrame, scale: scale)
    }
    /// The small picture of a tile, without line, date and brand (`buildTiles`, index.html:2749).
    public func tile(_ choice: Choice) -> any CanvasImage {
        var frame = choice.frame
        frame.message = ""; frame.dateOn = false; frame.brandOn = false
        return Self.picture(frame, scale: frame.layout == "strip" ? 0.1 : 0.07, background: choice.kind == .own ? session.background : nil)
    }
    private static func picture(_ frame: FrameConfig, scale: Double, background: (any CanvasImage)? = nil) -> any CanvasImage {
        let canvas = Engine.makeCanvas(1, 1)
        compose(canvas, frame, [], scale: scale, bgImage: background, layers: [StudioLayer()])
        return canvas
    }

    /// Swiping and arrow keys: 1 is the next frame, -1 the one before. The ends are connected.
    public func move(_ step: Int) async {
        let all = choices, at = all.firstIndex { $0.id == shown.id } ?? 0
        await show(all[((at + step) % all.count + all.count) % all.count])
    }
    /// Looks at a frame, and uses it when it is open.
    public func show(_ choice: Choice) async {
        if choice.isLocked { keepOwn(); looking = choice.id } else { await use(choice) }
    }
    /// A tap in 전체 보기: a locked frame shows the plans, and is used as soon as it is open. False: nothing changed.
    @discardableResult public func choose(_ choice: Choice) async -> Bool {
        if choice.isLocked {
            var feature = Feature.frames
            if case .mine = choice.kind { feature = .studio }
            guard await plans.require(feature) else { return false }
        }
        return await use(choice)
    }
    @discardableResult private func use(_ choice: Choice) async -> Bool {
        keepOwn()
        switch choice.kind {
        case .theme(let id): if session.frame.preset != id { session.use(preset: id) }
        case .mine(let frame): guard await frames().use(frame) else { return false }
        case .own: if let own = own[edition] { session.frame = own.with(layout: session.frame.layout) }
        }
        looking = nil
        return true
    }
    /// Before 촬영 시작: a locked frame on the screen has to be opened first.
    func confirmFrame() async -> Bool {
        guard looking != nil else { return true }
        return await choose(shown)
    }

    private func preview(_ id: String) -> FrameConfig {
        var frame = cfgFromPreset(id, nil, edition: edition)
        frame.layout = session.frame.layout
        return frame
    }
    private func isOwn(_ frame: FrameConfig, _ mine: [Choice]) -> Bool {
        !PRESETS.contains { $0.id == frame.preset } && !mine.contains { if case .mine(let s) = $0.kind { s.cfg.isSameDesign(as: frame) } else { false } }
    }
    private func keepOwn() { if isOwn(session.frame, mine) { own[edition] = session.frame } }

    /// Free: the plain frames, the edition's first one, and the first half of the rest (`presetLocked`, js/billing.js).
    public static func isLocked(_ preset: Preset, _ plans: any PlanGate) -> Bool {
        guard !preset.basic, !plans.isOpen(.frames) else { return false }
        if let edition = preset.edition, MomentEngine.edition(edition).first == preset.id { return false }
        let list = PRESETS.filter { !$0.basic && ($0.edition == nil || $0.edition == preset.edition) }
        return list.firstIndex { $0.id == preset.id }! >= (list.count + 1) / 2
    }

    // MARK: number and shape

    public var count: Int { session.needed }
    public func choose(count: Int) { session.use(count: count) }
    /// "4컷"
    public static func name(count: Int) -> String { L("{0}컷", count) }
    /// "8장을 찍고 마음에 드는 4장을 골라요"
    public static func note(count: Int) -> String { L("{0}장을 찍고 마음에 드는 {1}장을 골라요", SHOT_PLAN[count] ?? SHOTS, count) }
    public var shape: LayoutOption { layInfo(session.frame.layout) }
    /// The shapes of this number: 4컷 세로·가로·사각형, 6컷 세로·가로, 9컷 사각형. With one alone there is nothing to choose.
    public var shapes: [LayoutOption] { layoutsFor(count) }
    public func choose(shape: LayoutOption) { session.use(layout: shape.id) }
    /// "세로", and for VoiceOver "세로 (1×4)"
    public static func name(shape: LayoutOption, spoken: Bool = false) -> String { spoken ? "\(L(shape.name)) (\(shape.grid))" : L(shape.name) }
}

extension FrameConfig {
    func with(layout: String) -> FrameConfig { var frame = self; frame.layout = layout; return frame }
}
