import Foundation
import MomentEngine
import MomentServices
import Observation

/// The strip in 꾸미기, as the collector needs it.
public struct EventStrip {
    /// The chosen shots.
    public var shots: [UUID]
    /// Changes whenever the picture changes: frame, order, stickers, drawing, retouching, background, own background photo.
    public var look: Int
    public var layout: String
    public var edition: String
    /// The finished strip at scale 2, on white.
    public var picture: () -> (any CanvasImage)?
    public init(shots: [UUID], look: Int, layout: String, edition: String, picture: @escaping () -> (any CanvasImage)?) {
        self.shots = shots; self.look = look; self.layout = layout; self.edition = edition; self.picture = picture
    }
}

/// Puts finished strips and guests' photos into the album of the event that collects. One instance for the whole app.
@MainActor @Observable public final class EventCollector {
    /// Something the host should know ("기기 저장 공간이 부족해서 …"). The album screen shows it; guests do not see it.
    public private(set) var notice: String?
    /// The strip now being decorated; nil when photos are missing, and in the frame maker, where the photos are samples. The app sets it.
    @ObservationIgnored public var strip: () -> EventStrip? = { nil }

    private struct Kept { var look: Int; var photo: String? }
    private let store: EventStore, uploader: EventUploader?, tools: any ImageTools, announcer: any Announcer, now: () -> Date, sleep: EventSleep
    /// Event + shots → the last version in the album.
    private var kept: [String: Kept] = [:]
    private var waiting: Task<Void, Never>?
    private var writing: Task<Void, Never>?

    public init(store: EventStore, uploader: EventUploader?, tools: any ImageTools, announcer: any Announcer, now: @escaping () -> Date = Date.init, sleep: @escaping EventSleep = eventSleep) {
        self.store = store; self.uploader = uploader; self.tools = tools; self.announcer = announcer; self.now = now; self.sleep = sleep
    }

    /// 꾸미기 opened.
    public func editorOpened() async {
        await askWhetherOver()
        schedule(1.2)
    }
    /// 저장, QR, 복사, 공유, 인쇄 or 영상 was tapped.
    public func sent() { schedule(0.7) }
    /// The person changed something; the picture is taken after a pause.
    public func changed() { schedule(2.5) }
    /// 꾸미기 closes, or the next guest comes: takes the last state now. Call it before the shots are deleted.
    public func finish() { waiting?.cancel(); waiting = nil; take() }
    private func schedule(_ seconds: Double) {
        guard store.collecting != nil else { return }
        waiting?.cancel()
        waiting = Task { [weak self, sleep] in
            await sleep(seconds)
            if !Task.isCancelled { self?.take() }
        }
    }

    /// The day after an event private strips would still go into its album, perhaps onto a public link: asks once a day.
    func askWhetherOver() async {
        guard let event = store.collecting, !store.mode.on else { return }
        let today = EventTexts.isoDay(now()), day = event.date.isEmpty ? EventTexts.isoDay(Date(timeIntervalSince1970: event.createdAt / 1000)) : event.date
        guard day < today, event.askedOver != today else { return }
        store.update(event.id) { $0.askedOver = today }
        let over = await announcer.ask(Question(L("\"{0}\" 행사가 끝났나요?", event.name), message: L("지금 찍는 네컷도 이 행사 앨범에 담겨요."), action: L("모으기 멈추기"), destructive: false))
        if over { store.setCollecting(event.id, false); announcer.say(L("앨범에 모으기를 멈췄어요")) }
    }
    /// Only the newest version of the same shots stays, also when their order changed.
    private func take() {
        guard let event = store.collecting, let strip = strip() else { return }
        let key = event.id + "|" + strip.shots.map(\.uuidString).sorted().joined(separator: ",")
        guard kept[key]?.look != strip.look, let picture = strip.picture() else { return }
        kept[key, default: Kept(look: 0)].look = strip.look
        add(to: event.id, layout: strip.layout, edition: strip.edition, via: .event, picture: picture, data: nil) { [weak self] photo in
            guard let self else { return }
            guard let photo else { kept[key]?.look = 0; return }
            let old = kept[key]?.photo
            kept[key]?.photo = photo.id
            if let old { store.removePhoto(old, of: event.id) }
        }
    }
    /// A photo from a guest's phone (손님 폰으로 찍기) goes in unchanged. Something that is no picture is left out.
    public func guestPhoto(_ data: Data, edition: String = "") {
        guard let event = store.collecting, let picture = tools.decode(data) else { return }
        add(to: event.id, layout: "", edition: edition, via: .guest, picture: picture, data: data) { _ in }
    }

    private struct Box: @unchecked Sendable { let image: any CanvasImage }
    private func add(to event: String, layout: String, edition: String, via: EventPhoto.Source, picture: any CanvasImage, data: Data?, then: @escaping (EventPhoto?) -> Void) {
        let before = writing, tools = tools, box = Box(image: picture), w = max(1, picture.pixelWidth), h = picture.pixelHeight
        writing = Task {
            await before?.value
            let (big, small) = await Task.detached { () -> (Data?, Data?) in
                // 360 wide, as on the website.
                (data ?? tools.jpeg(box.image, quality: 0.9), tools.jpeg(tools.fitted(box.image, side: Int(max(360, 360 * h / w).rounded())), quality: 0.82))
            }.value
            guard let big else { return then(nil) }
            do {
                then(try await store.addPhoto(big, thumbnail: small, width: Int(w), height: Int(h), layout: layout, edition: edition, via: via, to: event))
                notice = nil
                uploader?.photosChanged(event)
            } catch {
                then(nil)
                let text = L("기기 저장 공간이 부족해서 행사 앨범에 담지 못했어요")
                notice = text
                if !store.mode.on { announcer.say(text) }
            }
        }
    }
    /// Waits until every photo is in the album.
    public func written() async { await writing?.value }
}
