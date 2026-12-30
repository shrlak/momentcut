import Foundation
import MomentServices
import Observation

/// 사진 받기: opened by the QR code of QR로 보내기 (`?get=…`), also of the website. Shows every file as soon as it is complete.
@MainActor @Observable public final class ReceiveModel {
    public enum State: Equatable, Sendable {
        case connecting
        case receiving
        case done
        /// With 다시 시도하기.
        case failed(String)
    }
    public private(set) var state = State.connecting
    /// 0…1
    public private(set) var progress = 0.0
    public private(set) var files: [SendFile] = []
    /// Files that have been saved, by name.
    public private(set) var saved: Set<String> = []
    public var status: String {
        switch state {
        case .connecting: L("보내는 기기와 연결하고 있어요…")
        case .receiving: L("받는 중…")
        case .done: L("다 받았어요. 아래 버튼으로 저장해 주세요")
        case .failed(let text): text
        }
    }

    @ObservationIgnored private let rooms: RoomService
    @ObservationIgnored private let network: any PeerNetwork
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let sharing: any SharingDevice
    @ObservationIgnored private let saver: PhotoSaver
    @ObservationIgnored private let outbox: Outbox
    @ObservationIgnored private let timers: TogetherTimers
    @ObservationIgnored private var peer = ""
    @ObservationIgnored private var link: (any PeerLink)?
    @ObservationIgnored private var coming: [TransferMessage.File] = []
    @ObservationIgnored private var intake: FileIntake?
    @ObservationIgnored private var attempt = 0
    static let wait = 25.0

    public init(rooms: RoomService, network: any PeerNetwork, announcer: any Announcer, system: any SystemDevice, sharing: any SharingDevice, saver: PhotoSaver, outbox: Outbox, clock: TogetherClock = .real) {
        self.rooms = rooms; self.network = network; self.announcer = announcer; self.system = system; self.sharing = sharing; self.saver = saver; self.outbox = outbox
        timers = TogetherTimers(clock)
    }

    /// A scanned or opened link. False: it is not such a link.
    public func open(_ text: String) -> Bool {
        guard case .receive(let id, _)? = TogetherLink(text) else { return false }
        peer = id
        connect()
        return true
    }
    /// 다시 시도하기
    public func retry() { if case .failed = state, !peer.isEmpty { connect() } }
    /// The page closed.
    public func close() { attempt += 1; timers.stop(); link?.onEvent = nil; link?.close(); link = nil; system.keepAwake(false, reason: "receive") }

    private func connect() {
        close()
        state = .connecting; progress = 0; files = []; saved = []; coming = []; intake = nil
        system.keepAwake(true, reason: "receive")
        let mine = attempt
        timers.after(Self.wait, "slow") { [weak self] in self?.fail(L("연결이 오래 걸려요. 보내는 기기의 QR 창이 열려 있는지 확인하고 다시 시도해 주세요.")) }
        Task {
            let servers = await rooms.iceServers()
            guard mine == attempt else { return }
            attach(network.join(peer, servers: servers))
        }
    }
    private func attach(_ link: any PeerLink) {
        self.link = link
        link.onEvent = { [weak self, weak link] event in
            guard let self, let link, self.link === link else { return }
            switch event {
            case .open: timers.stop("slow"); state = .receiving
            case .text(let text): hear(text)
            case .bytes(let bytes): take(bytes)
            case .video: break
            case .closed(let failure):
                if state == .done { self.link = nil; return }
                fail(state == .receiving ? L("연결이 끊겼어요. QR을 다시 찍어 주세요.")
                     : failure == .unavailable ? L("QR이 만료됐어요. 보내는 기기에서 QR을 다시 열고 찍어 주세요.") : L("연결하지 못했어요. 잠시 뒤 다시 시도해 주세요."))
            }
        }
    }
    /// Files that are complete already stay on the page.
    private func fail(_ text: String) { close(); state = .failed(text) }

    private func hear(_ text: String) {
        switch TransferMessage(text) {
        case .files(let list):
            coming = list; files = []
            intake = FileIntake(sizes: list.map(\.size))
            if intake == nil { fail(L("연결하지 못했어요. 잠시 뒤 다시 시도해 주세요.")) } else { show() }
        case .done:
            guard intake?.isComplete == true else { fail(L("연결이 끊겼어요. QR을 다시 찍어 주세요.")); return }
            progress = 1
            state = .done
            system.keepAwake(false, reason: "receive")
        case nil: break
        }
    }
    private func take(_ bytes: Data) { if (intake?.add(bytes) ?? 0) > 0 { show() }; progress = intake?.progress ?? 0 }
    private func show() {
        guard let intake else { return }
        for i in files.count..<intake.files.count { files.append(SendFile(name: coming[i].name, type: coming[i].type, data: intake.files[i])) }
    }

    // MARK: saving

    public enum Kind: Sendable { case photo, film, moving }
    public func kind(_ file: SendFile) -> Kind { file.type.hasPrefix("video") ? .film : file.type == "image/gif" ? .moving : .photo }
    /// Photos on iPhone and Mac cannot hold WebM (older browsers record it): it is kept as a file through the share sheet instead.
    public func canSaveToPhotos(_ file: SendFile) -> Bool { !(file.type.contains("webm") || file.name.lowercased().hasSuffix(".webm")) }
    public func note(_ file: SendFile) -> String { canSaveToPhotos(file) ? "" : L("이 영상 형식은 사진 앱에 넣을 수 없어요. 파일로 저장해 주세요.") }
    /// 저장: into Photos, or as a file when Photos cannot hold it.
    public func save(_ file: SendFile) async {
        guard let out = try? outbox.only(file.data, name: file.name, type: file.type) else { announcer.say(L("저장하지 못했어요")); return }
        if canSaveToPhotos(file) {
            if case .saved = await saver.save([out]) { saved.insert(file.name) }
        } else {
            switch await sharing.deliver([out]) {
            case .shared: saved.insert(file.name)
            case .cancelled: break
            case .failed: announcer.say(L("저장하지 못했어요"))
            }
        }
    }
}
