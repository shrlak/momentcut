import Foundation
import MomentEngine
import MomentServices

extension EditModel {
    /// A sticker to choose from.
    public struct StickerChoice: Identifiable, Equatable, Sendable {
        public enum Kind: Equatable, Sendable { case art, emoji }
        /// The name of the drawing, or the emoji
        public let id: String
        public let kind: Kind
        public let name: String
        public let isLocked: Bool
    }
    public static let stickerSizes = 14.0...320, stickerTextLength = 16

    /// The drawn stickers of this edition, then the pets while 반려동물 is on.
    public var stickerArt: [StickerChoice] {
        choices(art.list(session.edition), .art) + (shoot.pets.showsStickers ? PET_STICKERS.map { StickerChoice(id: $0.key, kind: .art, name: L($0.name), isLocked: false) } : [])
    }
    public var stickerEmoji: [StickerChoice] { choices(edition(session.edition).stickers.map { ($0, $0) }, .emoji) }
    /// The first half of each list is free (js/billing.js).
    private func choices(_ list: [(id: String, name: String)], _ kind: StickerChoice.Kind) -> [StickerChoice] {
        let open = plans.isOpen(.stickers), free = (list.count + 1) / 2
        return list.enumerated().map { StickerChoice(id: $1.id, kind: kind, name: L($1.name), isLocked: !open && $0 >= free) }
    }
    /// A drawn sticker on its own, transparent.
    public func tile(sticker id: String, side: Double = 120) -> any CanvasImage {
        let canvas = Engine.makeCanvas(Int(side), Int(side))
        canvas.translate(side / 2, side / 2)
        art.draw(canvas, id, side * 0.8)
        return canvas
    }

    public var stickers: [Sticker] { session.stickers }
    public var sticker: Sticker? { session.stickers.first { $0.id == selectedSticker } }

    /// Puts a sticker near the middle and chooses it. Asks for the plan when it is locked.
    public func add(_ choice: StickerChoice) async {
        if choice.isLocked { guard await plans.require(.stickers) else { return } }
        choice.kind == .art ? put(Sticker(x: 0, y: 0, s: 110 * layout.k, a: choice.id)) : put(Sticker(x: 0, y: 0, s: 70 * layout.k, e: choice.id))
    }
    /// Text as a sticker, at most 16 characters; free for everyone.
    public func add(text: String, color: String = "#ffffff") {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines).limited(Self.stickerTextLength)
        guard !text.isEmpty else { return }
        put(Sticker(x: 0, y: 0, s: 46 * layout.k, t: "text", e: text, c: color))
    }
    private func put(_ sticker: Sticker) {
        var new = sticker
        new.x = 0.3 + random() * 0.4; new.y = 0.2 + random() * 0.5
        work.change { session.stickers.append(new) }
        selectedSticker = new.id
    }

    // MARK: choosing

    /// The frame around a sticker, in parts of the picture's width: middle, half sizes and turn in degrees. The view draws it with its handles;
    /// it is never part of the picture.
    public struct StickerBox: Equatable, Sendable { public var x, y, halfWidth, halfHeight, angle: Double }
    public func box(_ s: Sticker) -> StickerBox {
        let L = layout
        return StickerBox(x: s.x, y: s.y * L.H / L.W, halfWidth: stickerHalfW(s) / L.W, halfHeight: s.s * 0.62 / L.W, angle: s.r * 180 / .pi)
    }
    /// The topmost sticker at a place of the picture (0…1).
    public func sticker(at x: Double, _ y: Double) -> Sticker? {
        let L = layout
        return session.stickers.last { s in
            let dx = (x - s.x) * L.W, dy = (y - s.y) * L.H, c = cos(-s.r), n = sin(-s.r)
            return abs(dx * c - dy * n) <= stickerHalfW(s) && abs(dx * n + dy * c) <= s.s * 0.62
        }
    }
    /// A tap on the picture: chooses the sticker there and opens its tool, or lets go.
    public func tap(at x: Double, _ y: Double) {
        guard tool != .doodle else { return }
        let hit = sticker(at: x, y)
        if hit != nil { tool = .sticker }
        selectedSticker = hit?.id
    }

    // MARK: with fingers

    private func change(_ key: String? = nil, pause: Double = .infinity, _ body: (inout Sticker) -> Void) {
        guard let i = session.stickers.firstIndex(where: { $0.id == selectedSticker }) else { return }
        work.change(key, pause: pause) {
            var s = session.stickers[i]
            body(&s)
            s.x = min(1, max(0, s.x)); s.y = min(1, max(0, s.y))
            s.s = min(Self.stickerSizes.upperBound, max(Self.stickerSizes.lowerBound, s.s))
            session.stickers[i] = s
        }
    }
    /// A finger went down at this place of the picture. True when there is a sticker, which then follows `drag`. `endStep()` when it leaves.
    @discardableResult public func startDrag(at x: Double, _ y: Double) -> Bool {
        tap(at: x, y)
        guard let sticker else { grip = nil; return false }
        grip = (sticker, x, y)
        return true
    }
    public func drag(to x: Double, _ y: Double) {
        guard let grip, grip.start.id == selectedSticker else { return }
        change("drag") { $0.x = grip.start.x + x - grip.x; $0.y = grip.start.y + y - grip.y }
    }
    /// Two fingers, or the handle at the corner: how much bigger and how far turned (degrees) since the gesture began.
    public func startTransform() { if let sticker { grip = (sticker, 0, 0) } }
    public func transform(scale: Double, turn: Double) {
        guard let grip, grip.start.id == selectedSticker, scale.isFinite, turn.isFinite else { return }
        change("transform") { $0.s = grip.start.s * scale; $0.r = grip.start.r + turn * .pi / 180 }
    }
    /// The Mac's wheel: bigger or smaller, with Shift turning.
    public func wheel(up: Bool, turns: Bool) { change("wheel", pause: 1) { if turns { $0.r += up ? 0.08 : -0.08 } else { $0.s *= up ? 1.08 : 1 / 1.08 } } }

    // MARK: with buttons

    public func enlarge() { change { $0.s *= 1.15 } }
    public func shrink() { change { $0.s /= 1.15 } }
    /// 15 degrees
    public func turn(left: Bool) { change { $0.r += (left ? -15 : 15) * .pi / 180 } }
    public func nudge(_ direction: KeyCommand.Direction, far: Bool) { change("arrows", pause: 1) { ($0.x, $0.y) = KeyCommand.moved($0.x, $0.y, direction, far: far) } }
    /// 맨 앞으로
    public func bringToFront() {
        guard let i = session.stickers.firstIndex(where: { $0.id == selectedSticker }) else { return }
        work.change { session.stickers.append(session.stickers.remove(at: i)) }
    }
    public func duplicateSticker() {
        guard var copy = sticker else { return }
        copy.id = UUID(); copy.x = min(1, copy.x + 0.04); copy.y = min(1, copy.y + 0.03)
        work.change { session.stickers.append(copy) }
        selectedSticker = copy.id
    }
    public func deleteSticker() {
        guard let id = selectedSticker else { return }
        work.change { session.stickers.removeAll { $0.id == id } }
        selectedSticker = nil
    }
    /// 모두 지우기. No question: undo brings them back.
    public func clearStickers() { work.change { session.stickers = [] }; selectedSticker = nil }
}
