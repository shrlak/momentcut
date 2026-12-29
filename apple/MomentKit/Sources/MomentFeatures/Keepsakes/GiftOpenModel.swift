import Foundation
import MomentServices
import Observation

/// The rules of the scratch card (js/gift.js `mountScratch`), without a picture. All places are shares of the card, 0…1 from the top left.
public struct ScratchCard: Equatable, Sendable {
    public struct Point: Equatable, Sendable { public var x, y: Double; public init(x: Double, y: Double) { self.x = x; self.y = y } }
    /// Width of the brush as a share of the card's width.
    public static let brush = 0.15
    /// The card opens when this much is uncovered.
    public static let openAt = 0.55
    /// One movement of a finger; the view rubs the cover away along these points.
    public private(set) var strokes: [[Point]] = []
    public let columns = 16
    public let rows: Int
    /// Height divided by width.
    public let ratio: Double
    private var cells: [Bool]
    private var cleared = 0
    private var isDown = false

    public init(width: Double, height: Double) {
        ratio = max(0.01, height / max(1, width))
        rows = max(4, Int((Double(columns) * ratio + 0.5).rounded(.down)))
        cells = Array(repeating: false, count: columns * rows)
    }
    /// Share that is uncovered.
    public var progress: Double { Double(cleared) / Double(cells.count) }
    public var isDone: Bool { progress >= Self.openAt }

    /// The finger touches the card or moves on it.
    public mutating func rub(_ p: Point) {
        let from = isDown ? strokes[strokes.count - 1].last! : p
        if isDown { strokes[strokes.count - 1].append(p) } else { strokes.append([p]); isDown = true }
        let steps = max(1, Int((hypot(p.x - from.x, (p.y - from.y) * ratio) / 0.03).rounded(.up)))
        for i in 0...steps { let t = Double(i) / Double(steps); mark(from.x + (p.x - from.x) * t, from.y + (p.y - from.y) * t) }
    }
    public mutating func lift() { isDown = false }
    /// Uncovers the cells whose middle is under the brush. Lengths here are in card widths.
    private mutating func mark(_ x: Double, _ yShare: Double) {
        let r = Self.brush / 2, y = yShare * ratio, w = 1 / Double(columns), h = ratio / Double(rows)
        let left = max(0, Int(((x - r) / w).rounded(.down))), right = min(columns - 1, Int(((x + r) / w).rounded(.down)))
        let top = max(0, Int(((y - r) / h).rounded(.down))), bottom = min(rows - 1, Int(((y + r) / h).rounded(.down)))
        guard left <= right, top <= bottom else { return }
        for row in top...bottom { for column in left...right {
            let dx = (Double(column) + 0.5) * w - x, dy = (Double(row) + 0.5) * h - y, cell = row * columns + column
            if dx * dx + dy * dy <= r * r, !cells[cell] { cells[cell] = true; cleared += 1 }
        } }
    }
}

/// A gift that arrived by link: scratch the card, see the photo, keep it.
@MainActor @Observable public final class GiftOpenModel: Identifiable {
    public enum State: Equatable {
        case loading
        case covered, revealed
        /// `canRetry` is false when the link itself is wrong or the gift is gone.
        case failed(title: String, text: String, canRetry: Bool)
    }
    public let id: String
    public private(set) var state = State.loading
    public private(set) var gift: Gift?
    /// The photo as JPEG bytes.
    public private(set) var picture: Data?
    public private(set) var card = ScratchCard(width: 600, height: 1800)
    public private(set) var isSaved = false
    /// 소리 켬 / 끔; the same setting for every gift.
    public var sound: Bool { didSet { remember() } }
    @ObservationIgnored private let gifts: GiftService
    @ObservationIgnored private let store: any KeyValueStore
    @ObservationIgnored private let device: any GiftSoundDevice
    @ObservationIgnored private let saver: PhotoSaver
    @ObservationIgnored private let outbox: Outbox

    public init(_ id: String, gifts: GiftService, store: any KeyValueStore, sound device: any GiftSoundDevice, saver: PhotoSaver, outbox: Outbox) {
        self.id = id; self.gifts = gifts; self.store = store; self.device = device; self.saver = saver; self.outbox = outbox
        sound = GiftOptions(store).sound
    }

    public var titleText: String { L("선물이 도착했어요") }
    public var fromText: String { gift.map { $0.from.isEmpty ? L("누군가 네컷을 보냈어요") : L("{0}님이 보낸 네컷이에요", $0.from) } ?? "" }
    public var untilText: String { gift.map { L("{0}까지 열 수 있어요. Moment Cut으로 만든 선물이에요.", KeepsakeText.day($0.expiresAt)) } ?? "" }
    /// Empty until the card is open, so that VoiceOver does not tell the surprise.
    public var note: String { state == .revealed ? gift?.note ?? "" : "" }
    public var signature: String { state == .revealed && gift?.from.isEmpty == false ? "— " + gift!.from : "" }

    public func load() async {
        guard KeepsakeLink.isServerID(id) else { state = .failed(title: L("선물을 찾지 못했어요"), text: L("링크 주소가 올바르지 않아요."), canRetry: false); return }
        state = .loading
        do { gift = try await gifts.view(id) } catch {
            if (error as? APIError)?.code == "not_found" { state = .failed(title: L("선물을 찾지 못했어요"), text: L("기간이 지났거나 보낸 분이 지웠을 수 있어요."), canRetry: false) } else { state = .failed(title: L("선물을 불러오지 못했어요"), text: GiftService.text(for: error), canRetry: true) }
            return
        }
        do { picture = try await gifts.picture(id) } catch { state = .failed(title: L("선물을 불러오지 못했어요"), text: L("인터넷 연결을 확인하고 다시 열어 주세요."), canRetry: true); return }
        card = ScratchCard(width: Double(gift!.w), height: Double(gift!.h))
        state = .covered
    }

    /// The finger rubs at this place of the card (0…1 in both directions).
    public func rub(x: Double, y: Double) {
        guard state == .covered else { return }
        card.rub(.init(x: x, y: y))
        if card.isDone { reveal() }
    }
    public func lift() { card.lift() }
    /// 한 번에 열기, for everyone who cannot or does not want to rub.
    public func reveal() {
        guard state == .covered else { return }
        state = .revealed
        if sound { device.chime() }
        // Tells the sender that it was opened. It does not matter when this fails.
        Task { [gifts, id] in _ = try? await gifts.view(id, opened: true) }
    }
    public func savePhoto() async {
        guard state == .revealed, let picture, let file = try? outbox.only(picture, name: "momentcut-gift.jpg", type: "image/jpeg") else { return }
        if case .saved = await saver.save([file]) { isSaved = true }
    }

    private func remember() {
        var options = GiftOptions(store)
        options.sound = sound
        options.save(store)
    }
}
