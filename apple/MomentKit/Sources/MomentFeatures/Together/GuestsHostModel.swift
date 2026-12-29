import Foundation
import MomentEngine
import MomentServices
import Observation

/// A picture a guest has sent. The file lies in the app's storage.
public struct GuestPhoto: Codable, Equatable, Identifiable, Sendable {
    /// 1, 2, 3 … in the order of arrival
    public var id: Int
    /// "momentcut-guest-001-20261225-193000.png"
    public var name: String
    public var type: String
    public var arrived: Date
}

/// 손님 폰으로 찍기, on the host's screen: guests scan the QR code, take a strip on their own phones, and it appears here.
/// Every picture is on the disk before the guest hears that it has arrived, so a crash or a closed app loses nothing.
@MainActor @Observable public final class GuestsHostModel {
    public enum State: Equatable, Sendable { case closed, opening, ready, repairing }
    public private(set) var state = State.closed
    /// The line under the QR code.
    public private(set) var status = ""
    /// What the QR code holds; nil while there is none.
    public private(set) var link: URL?
    public private(set) var guestCount = 0
    /// Newest first.
    public private(set) var photos: [GuestPhoto] = []
    /// Arrived in the last 15 seconds.
    public private(set) var new: Set<Int> = []
    /// The picture in the large view.
    public private(set) var viewed: GuestPhoto?
    /// The picture of the running slideshow.
    public private(set) var slide: GuestPhoto?
    public private(set) var isSaving = false

    @ObservationIgnored private let rooms: RoomService
    @ObservationIgnored private let network: any PeerNetwork
    @ObservationIgnored private let plans: any PlanGate
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let saver: PhotoSaver
    @ObservationIgnored private let images: any ImageTools
    @ObservationIgnored private let exits: any TogetherExits
    @ObservationIgnored private let files: FileStore
    /// Puts a guest's picture into the album of the running event as well (`via: "guest"`). Answers false when the album is full,
    /// true otherwise, also without an event.
    @ObservationIgnored private let addToEvent: @MainActor (Data, GuestPhoto) async -> Bool
    @ObservationIgnored private let clock: TogetherClock
    @ObservationIgnored private let timers: TogetherTimers
    @ObservationIgnored private var room: Room?
    @ObservationIgnored private var host: (any PeerHost)?
    @ObservationIgnored private var guests: [ObjectIdentifier: Guest] = [:]
    @ObservationIgnored private var attempt = 0
    @ObservationIgnored private var fails = 0
    @ObservationIgnored private var isOnline = false
    @ObservationIgnored private var nextSlides: [Int] = []
    @ObservationIgnored private var lastNumber = 0

    private struct Guest { let link: any PeerLink; var inbox = FileInbox(); var type = "image/png"; var isOpen = false; var sending: Task<Void, Never>? }
    private struct Index: Codable { var last: Int; var photos: [GuestPhoto] }
    static let slideTime = 5.0, newTime = 15.0, folder = "guests", index = "guests/index.json", backgroundSide = 1400

    public init(rooms: RoomService, network: any PeerNetwork, plans: any PlanGate, announcer: any Announcer, system: any SystemDevice, saver: PhotoSaver, images: any ImageTools,
                exits: any TogetherExits, files: FileStore, addToEvent: @escaping @MainActor (Data, GuestPhoto) async -> Bool = { _, _ in true }, clock: TogetherClock = .real) {
        self.rooms = rooms; self.network = network; self.plans = plans; self.announcer = announcer; self.system = system; self.saver = saver; self.images = images
        self.exits = exits; self.files = files; self.addToEvent = addToEvent; self.clock = clock
        timers = TogetherTimers(clock)
        if let saved = files.read(Self.index).flatMap({ try? JSONDecoder().decode(Index.self, from: $0) }) {
            lastNumber = saved.last
            photos = saved.photos.filter { files.exists(Self.folder + "/" + $0.name) }
        }
    }

    // MARK: what a view shows

    public var isOpen: Bool { state != .closed }
    public var photoCountText: String { L("받은 사진 {0}장", photos.count) }
    public var guestCountText: String { L("연결된 손님 {0}명", guestCount) }
    public func file(_ photo: GuestPhoto) -> URL { files.url(Self.folder + "/" + photo.name) }
    public var viewedCaption: String { viewed.map { L("#{0} · {1}장 중", $0.id, photos.count) } ?? "" }
    public var slideCaption: String { slide.map { L("#{0} · 받은 사진 {1}장 · 눌러서 닫기", $0.id, photos.count) } ?? "" }

    // MARK: opening

    /// Opens the gallery, or shows it again when it is open. False: no plan.
    public func open() async -> Bool {
        guard await plans.require(.gallery) else { return false }
        if state == .closed { state = .opening; await start() }
        return true
    }
    /// The screen is visible: it stays on.
    public func appeared() { system.keepAwake(true, reason: "guests") }
    public func disappeared() { system.keepAwake(false, reason: "guests"); endSlideshow() }
    public func appIsBack() { if isOpen { host?.reconnect() } }

    private func start() async {
        attempt += 1
        let mine = attempt
        isOnline = false
        if link == nil { status = L("QR을 만드는 중이에요…") }
        if room == nil {
            do {
                let new = try await rooms.create(.gallery)
                guard mine == attempt, isOpen else { await rooms.close(new); return }
                room = new
            } catch {
                guard mine == attempt, isOpen else { return }
                status = TogetherText.room(error, making: true)
                let error = error as? APIError
                if error?.code == "entitlement_required" { end(); _ = await plans.require(.gallery); return }
                state = .repairing
                let wait = error?.code == "rate_limited" ? max(15, error?.retryAfter ?? 60) : 15
                timers.after(wait, "repair") { [weak self] in Task { await self?.start() } }
                return
            }
        }
        let servers = await rooms.iceServers()
        guard mine == attempt, isOpen, let room else { return }
        let host = network.host(room.peerId, servers: servers)
        self.host = host
        host.onEvent = { [weak self, weak host] event in
            guard let self, let host, self.host === host else { return }
            switch event {
            case .open:
                fails = 0
                isOnline = true
                timers.stop("repair")
                link = TogetherLink.gallery(host: room.code, edition: exits.frame.edition).url
                state = .ready
                status = L("QR을 찍으면 손님 폰이 연결돼요")
            case .link(let link): welcome(link)
            case .lost:
                isOnline = false
                state = .repairing
                status = L("연결 서버에 다시 붙는 중이에요…")
                timers.after(1.5, "reconnect") { [weak host] in host?.reconnect() }
                rebuild(after: 8)
            case .failed(let failure):
                isOnline = false
                if failure == .idTaken { fails += 1 }
                state = .repairing
                status = L("연결 서버에 닿지 못했어요. 다시 시도하는 중이에요…")
                rebuild(after: 3)
            }
        }
    }
    /// Starts again with the same id, so the QR code on the screen (and on printed cards) keeps working; after more than three
    /// failures with a new room. The phones of guests connect again by themselves when they send.
    private func rebuild(after seconds: Double) {
        timers.after(seconds, "repair") { [weak self] in
            guard let self, isOpen, !isOnline else { return }
            fails += 1
            host?.onEvent = nil; host?.close(); host = nil
            guests.values.forEach { $0.sending?.cancel(); $0.link.onEvent = nil }
            guests = [:]; guestCount = 0
            if fails > 3, let old = room {
                fails = 0; room = nil; link = nil
                announcer.say(L("QR이 새로 바뀌었어요. 손님은 새 QR을 찍어 주세요"))
                Task { await self.rooms.close(old) }
            }
            Task { await self.start() }
        }
    }

    /// 링크 복사
    public func copyLink() {
        guard let link else { announcer.say(L("QR을 만드는 중이에요. 잠시만 기다려 주세요")); return }
        announcer.say(system.copy(link.absoluteString) ? L("링크를 복사했어요") : L("링크를 복사하지 못했어요"))
    }

    /// 닫기: guests cannot send any more. The pictures stay on this device until they are deleted.
    public func close() async {
        guard isOpen else { return }
        guard await announcer.ask(Question(L("손님 갤러리를 닫을까요?"), message: photos.isEmpty ? L("손님이 더 보낼 수 없어요.") : L("손님이 더 보낼 수 없어요. 받은 사진은 이 기기에 남아요."),
                                           action: L("닫기"), destructive: false)) else { return }
        end()
        announcer.say(L("손님 갤러리를 닫았어요"))
    }
    private func end() {
        attempt += 1
        timers.stop()
        guests.values.forEach { $0.sending?.cancel(); $0.link.onEvent = nil; $0.link.close() }
        host?.onEvent = nil; host?.close()
        if let room { Task { [rooms] in await rooms.close(room) } }
        guests = [:]; guestCount = 0; host = nil; room = nil; link = nil; fails = 0; isOnline = false; new = []
        endSlideshow()
        state = .closed
    }

    // MARK: guests

    private func welcome(_ link: any PeerLink) {
        let key = ObjectIdentifier(link)
        guests[key] = Guest(link: link)
        link.onEvent = { [weak self] event in
            guard let self, guests[key] != nil else { return }
            switch event {
            case .open: guests[key]?.isOpen = true; count(); sendFrame(key)
            case .text(let text):
                switch GalleryMessage(text) {
                case .photo(_, let size, let type):
                    guests[key]?.type = type
                    guests[key]?.inbox.start(size: size, limit: GalleryMessage.largestPhoto)
                case .end: if let data = guests[key]?.inbox.end() { receive(data, from: key) }
                default: break
                }
            case .bytes(let bytes): if let data = guests[key]?.inbox.add(bytes) { receive(data, from: key) }
            case .video: break
            case .closed: guests[key]?.sending?.cancel(); guests[key] = nil; count()
            }
        }
    }
    private func count() { guestCount = guests.values.filter(\.isOpen).count }

    /// The frame on the home screen has changed: guests that are connected get it for their next round.
    public func frameChanged() {
        if let room, link != nil { link = TogetherLink.gallery(host: room.code, edition: exits.frame.edition).url }
        guests.filter { $0.value.isOpen }.keys.forEach(sendFrame)
    }
    private func sendFrame(_ key: ObjectIdentifier) {
        guard let link = guests[key]?.link else { return }
        var frame = exits.frame, photo: String?
        if frame.bg == "image", let picture = exits.framePhoto, let jpeg = images.jpeg(images.fitted(picture, side: Self.backgroundSide), quality: 0.85) {
            photo = "data:image/jpeg;base64," + jpeg.base64EncodedString()
        }
        // A guest refuses more than 3 MB, and a long text would break the message of a browser.
        frame = FrameTravel.light(frame, limit: GuestFrame.limit, logoLimit: 400_000, images: images) { (GuestFrame(edition: $0.edition, frame: $0, backgroundPhoto: photo).packed.bytes?.count) ?? 0 }
        let packed = GuestFrame(edition: frame.edition, frame: frame, backgroundPhoto: photo).packed, before = guests[key]?.sending
        guests[key]?.sending = Task { [clock] in
            await before?.value
            guard link.isOpen, !Task.isCancelled else { return }
            link.send(packed.head)
            if let bytes = packed.bytes, await link.push(bytes, clock) { link.send(GalleryMessage.end.text) }
        }
    }

    private func receive(_ data: Data, from key: ObjectIdentifier) {
        // Without "ok" the guest is told to look at this screen and send again.
        guard images.decode(data) != nil else { return }
        let type = guests[key]?.type ?? "image/png", now = clock.now(), number = lastNumber + 1
        let ending = type == "image/jpeg" ? "jpg" : type == "image/webp" ? "webp" : "png"
        let photo = GuestPhoto(id: number, name: "momentcut-guest-\(String(format: "%03d", number))-\(AppText.stamp(now)).\(ending)", type: type, arrived: now)
        do {
            try files.write(data, Self.folder + "/" + photo.name)
            lastNumber = number
            photos.insert(photo, at: 0)
            try saveIndex()
        } catch {
            announcer.say(L("저장 공간이 부족해서 손님 사진을 받지 못했어요"))
            files.remove(Self.folder + "/" + photo.name)
            photos.removeAll { $0.id == number }
            return
        }
        guests[key]?.link.send(GalleryMessage.ok.text)
        new.insert(number)
        timers.after(Self.newTime, "new \(number)") { [weak self] in self?.new.remove(number) }
        if slide != nil { nextSlides.append(number) }
        announcer.say(L("새 사진이 왔어요"))
        Task { if await !addToEvent(data, photo) { announcer.say(L("보관함이 가득 차서 손님 사진을 행사 앨범에 담지 못했어요")) } }
    }
    private func saveIndex() throws { try files.write(JSONEncoder().encode(Index(last: lastNumber, photos: photos)), Self.index) }

    // MARK: large view

    public func view(_ photo: GuestPhoto) { viewed = photo }
    public func closeViewer() { viewed = nil }
    /// ◀ newer, ▶ older; both go around.
    public func viewNewer() { step(-1) }
    public func viewOlder() { step(1) }
    private func step(_ by: Int) {
        guard let viewed, let i = photos.firstIndex(of: viewed) else { return }
        self.viewed = photos[(i + by + photos.count) % photos.count]
    }
    /// 저장
    public func save(_ photo: GuestPhoto) async { await saver.save([outgoing(photo)]) }
    private func outgoing(_ photo: GuestPhoto) -> OutgoingFile { OutgoingFile(name: photo.name, type: photo.type, url: file(photo)) }
    /// 모두 저장, oldest first
    public func saveAll() async {
        guard !photos.isEmpty, !isSaving else { return }
        isSaving = true
        announcer.say(L("{0}장을 저장하고 있어요", photos.count))
        await saver.save(photos.reversed().map(outgoing))
        isSaving = false
    }
    /// 받은 사진 모두 지우기
    public func deleteAll() async {
        guard !photos.isEmpty, await announcer.ask(Question(L("받은 사진 {0}장을 모두 지울까요?", photos.count), message: L("저장하지 않은 사진은 되돌릴 수 없어요."), action: L("모두 지우기"))) else { return }
        photos.forEach { files.remove(Self.folder + "/" + $0.name) }
        photos = []; new = []; viewed = nil
        endSlideshow()
        try? saveIndex()
    }

    // MARK: slideshow

    /// 슬라이드쇼: the newest first, then from the oldest to the newest and around. New arrivals come next.
    public func startSlideshow() { guard let first = photos.first else { return }; nextSlides = []; show(first) }
    public func nextSlide() {
        guard let slide else { return }
        while let number = nextSlides.first {
            nextSlides.removeFirst()
            if let photo = photos.first(where: { $0.id == number }) { show(photo); return }
        }
        let i = photos.firstIndex(of: slide) ?? 0
        show(photos[(i - 1 + photos.count) % photos.count])
    }
    public func endSlideshow() { slide = nil; nextSlides = []; timers.stop("slide") }
    private func show(_ photo: GuestPhoto) { slide = photo; timers.after(Self.slideTime, "slide") { [weak self] in self?.nextSlide() } }
}
