import Foundation
import MomentEngine
import MomentServices
import Observation

/// 손님 폰으로 찍기, on a guest's phone: gets the host's frame, and sends the finished strip to the host's screen. Free, without an account.
@MainActor @Observable public final class GuestModel {
    /// Why the gallery is out of reach.
    public enum Trouble: Equatable, Sendable { case notFound, tooOften, slow, failed, lost }
    public enum State: Equatable, Sendable {
        /// Not a guest.
        case off
        case connecting
        case connected
        case apart(Trouble)
    }
    public enum Sending: Equatable, Sendable {
        case idle
        case making, connecting, reconnecting
        /// 0…1
        case sending(Double)
        case confirming
        case sent
        case failed(String)
    }
    public private(set) var state = State.off
    public private(set) var sending = Sending.idle
    /// The host's frame, without its background photo (that is `framePhoto`). nil until it has come.
    public private(set) var frame: FrameConfig?
    public private(set) var framePhoto: (any CanvasImage)?
    /// The edition of the link, used until the frame has come.
    public private(set) var edition = "xmas"
    public var isGuest: Bool { state != .off }
    public var isBusy: Bool { switch sending { case .idle, .sent, .failed: false; default: true } }

    @ObservationIgnored private let rooms: RoomService
    @ObservationIgnored private let network: any PeerNetwork
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private let images: any ImageTools
    /// Puts the frame on the camera and in the editor of this phone.
    @ObservationIgnored private let use: @MainActor (FrameConfig, (any CanvasImage)?) -> Void
    @ObservationIgnored private let clock: TogetherClock
    @ObservationIgnored private let timers: TogetherTimers
    @ObservationIgnored private var code: String?
    @ObservationIgnored private var peer: String?
    @ObservationIgnored private var link: (any PeerLink)?
    @ObservationIgnored private var inbox = FileInbox()
    @ObservationIgnored private var inboxEdition = ""
    @ObservationIgnored private var last: GuestFrame?
    @ObservationIgnored private var connecting: Task<(any PeerLink)?, Never>?
    @ObservationIgnored private var opened: ((Trouble?) -> Void)?
    @ObservationIgnored private var acknowledged: ((Bool) -> Void)?
    @ObservationIgnored private var isRoundRunning = false
    /// Changes with every `open` and `leave`: work of an earlier visit ends silently.
    @ObservationIgnored private var visit = 0

    static let connectTime = 20.0, answerTime = 25.0

    /// `use`: called with the host's frame when it may replace the one on this phone.
    public init(rooms: RoomService, network: any PeerNetwork, announcer: any Announcer, images: any ImageTools, use: @escaping @MainActor (FrameConfig, (any CanvasImage)?) -> Void, clock: TogetherClock = .real) {
        self.rooms = rooms; self.network = network; self.announcer = announcer; self.images = images; self.use = use; self.clock = clock
        timers = TogetherTimers(clock)
    }

    // MARK: what a view shows

    public var banner: String {
        switch state {
        case .off: ""
        case .connecting: L("행사 갤러리에 연결하는 중이에요…")
        case .connected: L("행사 갤러리에 연결됐어요. 다 꾸미고 보내 주세요")
        case .apart(.notFound): L("행사 갤러리를 찾지 못했어요. 호스트 화면에 갤러리가 열려 있는지 확인해 주세요.")
        case .apart(.tooOften): L("시도가 너무 많아요. 잠시 뒤 다시 시도해 주세요.")
        case .apart(.slow): L("연결이 오래 걸려요. 와이파이나 데이터를 확인하고 다시 시도해 주세요.")
        case .apart(.failed): L("행사 갤러리에 연결하지 못했어요. 사진을 보낼 때 다시 시도해요.")
        case .apart(.lost): L("연결이 잠시 끊겼어요. 사진을 보낼 때 다시 연결해요")
        }
    }
    /// The line at the send button.
    public var sendingText: String {
        switch sending {
        case .idle: L("다 꾸몄으면 눌러서 보내 주세요")
        case .making: L("사진을 만드는 중이에요…")
        case .connecting: L("행사 갤러리에 연결하는 중이에요…")
        case .reconnecting: L("다시 연결하는 중이에요…")
        case .sending(let part): L("보내는 중이에요… {0}%", Int((part * 100).rounded()))
        case .confirming: L("받았는지 확인하는 중이에요…")
        case .sent: L("보냈어요. 다시 꾸며서 또 보낼 수 있어요")
        case .failed(let text): text
        }
    }
    public var sendButton: String { sending == .sent ? L("한 번 더 보내기") : L("행사 갤러리로 보내기") }

    // MARK: getting in

    /// The link of the QR code (`?join=…&ed=…`), scanned or opened. A bare code works as well.
    public func open(_ text: String) {
        let link = TogetherLink(text) ?? (TogetherLink.isCode(text) ? .gallery(host: text, edition: "xmas") : nil)
        guard case .gallery(let host, let edition)? = link else { return }
        leave()
        self.edition = edition
        if TogetherLink.isCode(host) { code = host } else { peer = host }
        state = .connecting
        Task { _ = await connection() }
    }
    /// The guest part is over: the phone is a normal one again.
    public func leave() {
        visit += 1
        timers.stop()
        connecting?.cancel(); connecting = nil
        link?.onEvent = nil; link?.close(); link = nil
        opened?(.failed); acknowledged?(false)
        code = nil; peer = nil; frame = nil; framePhoto = nil; last = nil; isRoundRunning = false
        state = .off; sending = .idle
    }
    /// 다시 시도
    public func retry() { if case .apart = state { Task { _ = await connection() } } }

    /// The open connection, or a new one; nil sets `state` to the reason.
    private func connection() async -> (any PeerLink)? {
        if let link, link.isOpen { return link }
        if let connecting { return await connecting.value }
        let task = Task { await connect() }, mine = visit
        connecting = task
        let result = await task.value
        if mine == visit { connecting = nil }
        return result
    }
    private func connect() async -> (any PeerLink)? {
        state = .connecting
        if peer == nil, let code {
            do { peer = try await rooms.join(code, .gallery) } catch {
                guard !Task.isCancelled else { return nil }
                state = .apart((error as? APIError)?.code == "not_found" ? .notFound : (error as? APIError)?.code == "rate_limited" ? .tooOften : (error as? APIError)?.code == "timeout" ? .slow : .failed)
                return nil
            }
        }
        var trouble = Trouble.failed
        for _ in 0..<2 {   // the first way may be broken: once more by itself
            let servers = await rooms.iceServers()
            guard !Task.isCancelled, let peer else { return nil }
            let new = network.join(peer, servers: servers)
            link = new
            let answer: Trouble? = await withCheckedContinuation { wake in
                opened = { [weak self] in self?.opened = nil; self?.timers.stop("connect"); wake.resume(returning: $0) }
                timers.after(Self.connectTime, "connect") { [weak self] in self?.opened?(.slow) }
                listen(new)
            }
            guard !Task.isCancelled else { return nil }
            guard let answer else { state = .connected; return new }
            new.onEvent = nil; new.close()
            link = nil
            trouble = answer
            if answer == .notFound { break }
        }
        state = .apart(trouble)
        return nil
    }
    private func listen(_ link: any PeerLink) {
        inbox = FileInbox()
        link.onEvent = { [weak self, weak link] event in
            guard let self, let link, self.link === link else { return }
            switch event {
            case .open: opened?(nil)
            case .text(let text): hear(text)
            case .bytes(let bytes): if let data = inbox.add(bytes) { take(GuestFrame(edition: inboxEdition, bytes: data)) }
            case .video: break
            case .closed(let failure):
                if let opened { opened(failure == .unavailable ? .notFound : .failed); return }
                self.link = nil
                state = .apart(.lost)
                acknowledged?(false)
            }
        }
    }
    private func hear(_ text: String) {
        switch GalleryMessage(text) {
        case .frame(let frame): take(frame)
        case .largeFrame(let edition, let size): inboxEdition = edition; inbox.start(size: size, limit: GuestFrame.limit)
        case .end: if let data = inbox.end() { take(GuestFrame(edition: inboxEdition, bytes: data)) }
        case .ok: acknowledged?(true)
        default: break
        }
    }

    // MARK: the frame

    private func take(_ new: GuestFrame?) {
        guard let new, new != last else { return }   // the same again after a reconnect
        last = new
        var frame = new.frame
        frame.edition = new.edition
        edition = new.edition
        framePhoto = nil
        if frame.bg == "image" {
            framePhoto = new.backgroundPhoto.flatMap { photo in photo.firstIndex(of: ",").flatMap { Data(base64Encoded: String(photo[photo.index(after: $0)...])) } }.flatMap(images.decode)
            if framePhoto == nil {
                // Without its photo the frame would be empty: the first background of the edition, with its text colours.
                let plain = cfgFromPreset(MomentEngine.edition(new.edition).first, edition: new.edition)
                frame.bg = plain.bg; frame.titleColor = plain.titleColor; frame.textColor = plain.textColor
            }
        }
        self.frame = frame
        if isRoundRunning { announcer.say(L("호스트가 프레임을 바꿨어요. 다음 촬영부터 적용돼요")) } else { use(frame, framePhoto) }
    }
    /// The camera opens: from now on until `roundEnded` a new frame waits.
    public func roundStarted() { isRoundRunning = true }
    /// Back on the start screen: the next round begins with the host's frame.
    public func roundEnded() {
        isRoundRunning = false
        if !isBusy { sending = .idle }
        if let frame { use(frame, framePhoto) }
    }

    // MARK: sending

    /// 행사 갤러리로 보내기. `picture` makes the finished strip as PNG.
    public func send(_ picture: @MainActor () async -> Data?) async {
        guard isGuest, !isBusy else { return }
        let mine = visit
        sending = .making
        let made = await picture()
        guard mine == visit else { return }
        guard let png = made, !png.isEmpty else { sending = .failed(L("사진을 만들지 못했어요. 다시 눌러 주세요")); return }
        for again in [false, true] {
            sending = again ? .reconnecting : .connecting
            guard let link = await connection() else {
                guard mine == visit else { return }
                if case .apart(.notFound) = state { sending = .failed(L("행사 갤러리를 찾지 못했어요. 호스트 화면에 갤러리가 열려 있는지 확인해 주세요")); return }
                continue
            }
            guard mine == visit else { return }
            sending = .sending(0)
            link.send(GalleryMessage.photo(name: "momentcut-\(TogetherText.stamp(clock.now())).png", size: png.count, type: "image/png").text)
            if await link.push(png, clock, progress: { [weak self] in if self?.visit == mine { self?.sending = .sending($0) } }) {
                sending = .confirming
                let arrived: Bool = await withCheckedContinuation { wake in
                    acknowledged = { [weak self] in self?.acknowledged = nil; self?.timers.stop("answer"); wake.resume(returning: $0) }
                    timers.after(Self.answerTime, "answer") { [weak self] in self?.acknowledged?(false) }
                    link.send(GalleryMessage.end.text)
                }
                guard mine == visit else { return }
                // Not sent again by itself: the host may have it, and then there would be two.
                sending = arrived ? .sent : .failed(L("보냈는지 확인하지 못했어요. 호스트 화면을 확인하고 필요하면 다시 보내 주세요"))
                if arrived { announcer.say(L("행사 갤러리로 보냈어요")) }
                return
            }
            guard mine == visit else { return }
            if self.link === link { link.onEvent = nil; link.close(); self.link = nil }
        }
        sending = .failed(L("보내다가 연결이 끊겼어요. 다시 눌러 주세요"))
    }
}
