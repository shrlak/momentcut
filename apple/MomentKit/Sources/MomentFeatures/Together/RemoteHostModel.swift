import Foundation
import MomentServices
import Observation

/// 폰으로 셔터, on the device with the camera: shows a QR code, and a phone that scans it becomes the shutter.
/// No picture ever goes to the phone.
@MainActor @Observable public final class RemoteHostModel {
    public enum State: Equatable, Sendable {
        case off
        case preparing
        case waiting
        case connected
        /// It did not work; `open()` tries again.
        case failed
    }
    public private(set) var state = State.off
    /// The line under the code.
    public private(set) var status = ""
    /// The sheet with the code. The connection stays when it is closed.
    public var isShown = false
    /// What the QR code holds.
    public private(set) var link: URL?
    /// Six digits for a phone that cannot scan; empty when the server gave none (the QR code still works).
    public private(set) var code = ""
    public var spacedCode: String { TogetherText.spaced(code) }
    public var isConnected: Bool { state == .connected }

    @ObservationIgnored private let rooms: RoomService
    @ObservationIgnored private let network: any PeerNetwork
    @ObservationIgnored private let plans: any PlanGate
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private let device: any TogetherDevice
    @ObservationIgnored private let booth: any RemoteBooth
    @ObservationIgnored private let clock: TogetherClock
    @ObservationIgnored private let timers: TogetherTimers
    @ObservationIgnored private var room: Room?
    @ObservationIgnored private var host: (any PeerHost)?
    @ObservationIgnored private var phone: (any PeerLink)?
    @ObservationIgnored private var refused: [any PeerLink] = []
    @ObservationIgnored private var heard = Date.distantPast
    @ObservationIgnored private var attempt = 0

    static let beat = 3.0, dead = 15.0, idle = 20.0 * 60

    public init(rooms: RoomService, network: any PeerNetwork, plans: any PlanGate, announcer: any Announcer, device: any TogetherDevice, booth: any RemoteBooth, clock: TogetherClock = .real) {
        self.rooms = rooms; self.network = network; self.plans = plans; self.announcer = announcer; self.device = device; self.booth = booth; self.clock = clock
        timers = TogetherTimers(clock)
    }

    /// 폰으로 셔터
    public func open() async {
        guard await plans.require(.remote) else { return }
        isShown = true
        if state == .connected { status = L("폰이 연결돼 있어요.") }
        if host == nil, state != .preparing { await start() }
    }

    private func start() async {
        attempt += 1
        let mine = attempt
        set(.preparing, L("연결을 준비하고 있어요…"))
        // Without the server there is no code, but an own secret id in the QR code works as well.
        let room = try? await rooms.create(.remote)
        let servers = await rooms.iceServers()
        guard mine == attempt else { if let room { await rooms.close(room) }; return }
        let usable = room.map { TogetherLink.isRemoteID($0.peerId) } ?? false
        if let room, !usable { await rooms.close(room) }
        self.room = usable ? room : nil
        let id = self.room?.peerId ?? TogetherLink.newRemoteID()
        let host = network.host(id, servers: servers)
        self.host = host
        host.onEvent = { [weak self, weak host] event in
            guard let self, let host, self.host === host else { return }
            switch event {
            case .open:
                link = TogetherLink.remote(peerID: id).url
                code = self.room?.code ?? ""
                if state == .preparing { set(.waiting, L("폰을 기다리고 있어요…")) }
            case .link(let link): accept(link)
            case .lost: timers.after(1.5, "reconnect") { [weak host] in host?.reconnect() }
            case .failed(.idTaken): close(.off, ""); Task { await self.start() }
            // A phone that is connected does not need the connection server.
            case .failed: if phone?.isOpen != true { close(.failed, L("연결 서버에 닿지 못했어요. 잠시 뒤 다시 시도해 주세요.")) }
            }
        }
        waitForPhone()
    }

    /// 링크 복사
    public func copyLink() {
        guard let link else { return }
        announcer.say(device.copy(link.absoluteString) ? L("링크를 복사했어요. 폰에서 열어 주세요") : L("복사하지 못했어요. QR을 찍어 주세요"))
    }
    /// 연결 끊기
    public func disconnect() {
        guard state != .off else { return }
        let was = isConnected
        close(.off, "")
        isShown = false
        if was { announcer.say(L("폰 리모컨 연결을 끊었어요")) }
    }
    public func appIsBack() { host?.reconnect() }

    /// Something on the camera screen changed (shots, countdown, screen, timer); the phone hears it a moment later.
    public func cameraChanged() { if phone?.isOpen == true { timers.soon(0.06, "push") { [weak self] in self?.push() } } }
    /// Shot `number` (from 0) has been taken.
    public func tookShot(_ number: Int) { send(.shot(number + 1)); cameraChanged() }

    // MARK: the phone

    private func accept(_ link: any PeerLink) {
        if phone?.isOpen == true {   // one phone at a time
            refused.append(link)
            link.onEvent = { [weak self, weak link] event in
                guard let self, let link, case .open = event else { return }
                link.send(RemoteEvent.busy.text)
                timers.after(0.3, "refuse \(ObjectIdentifier(link))") { [weak self] in link.close(); self?.refused.removeAll { $0 === link } }
            }
            return
        }
        phone?.close()
        phone = link
        link.onEvent = { [weak self, weak link] event in
            guard let self, let link, phone === link else { return }
            heard = clock.now()
            switch event {
            case .open:
                set(.connected, L("폰이 연결됐어요. 이제 폰으로 찍을 수 있어요."))
                isShown = false
                announcer.say(L("폰 리모컨이 연결됐어요"))
                timers.stop("idle")
                push()
                timers.every(Self.beat, "beat") { [weak self] in
                    guard let self else { return }
                    if clock.now().timeIntervalSince(heard) > Self.dead { drop() } else { push() }
                }
            case .text(let text): if let command = RemoteCommand(text) { obey(command) }
            case .bytes(let bytes): if let command = RemoteCommand(String(decoding: bytes, as: UTF8.self)) { obey(command) }
            case .video: break
            case .closed: drop()
            }
        }
    }
    private func drop() {
        timers.stop("beat")
        let was = isConnected, old = phone
        phone = nil
        if let old, old.isOpen { old.send(RemoteEvent.bye.text); old.close() }
        set(.waiting, was ? L("폰과 연결이 끊겼어요. QR을 다시 찍으면 돼요.") : L("폰을 기다리고 있어요…"))
        if was { announcer.say(L("폰과 연결이 끊겼어요")) }
        waitForPhone()
    }
    private func waitForPhone() {
        timers.after(Self.idle, "idle") { [weak self] in if let self, phone?.isOpen != true { close(.off, L("오래 연결이 없어서 닫았어요.")) } }
    }
    private func close(_ state: State, _ status: String) {
        attempt += 1
        timers.stop()
        if let phone { if phone.isOpen { phone.send(RemoteEvent.bye.text) }; phone.onEvent = nil; phone.close() }
        host?.onEvent = nil
        let oldHost = host, oldRoom = room
        // "bye" leaves before the host goes.
        Task { [clock, rooms] in try? await clock.sleep(0.25); oldHost?.close(); if let oldRoom { await rooms.close(oldRoom) } }
        refused.forEach { $0.close() }
        phone = nil; host = nil; room = nil; refused = []; link = nil; code = ""
        set(state, status)
    }
    private func set(_ state: State, _ status: String) { self.state = state; self.status = status }
    private func send(_ event: RemoteEvent) { if let phone, phone.isOpen { phone.send(event.text) } }
    private func push() { send(.status(booth.status)) }

    /// The phone's button acts like a finger on this device; when it cannot, the phone hears why.
    private func obey(_ command: RemoteCommand) {
        let s = booth.status
        func say(_ korean: String) { send(.say(korean)) }
        switch command {
        case .hello, .ping: return push()
        case .shoot:
            if s.screen == .select { say("지금은 사진을 고르는 화면이에요.") }
            else if s.screen != .cam { say("먼저 촬영 화면을 열어 주세요.") }
            else if s.isLedByFriend { say("같이 찍기에서는 친구 쪽에서 찍어요.") }
            else if s.isWaiting || s.canStart { booth.press() }
            else { say("카운트다운 중이에요.") }
        case .stop: if s.isShooting { booth.stop(); announcer.say(L("촬영을 멈췄어요")) } else { say("찍는 중이 아니에요.") }
        case .timer(let seconds): if Preferences.timers.contains(seconds), !s.isShooting { booth.setTimer(seconds) } else { say("찍는 중에는 타이머를 바꿀 수 없어요.") }
        case .retake: if s.canRetake, !s.isShooting { booth.retakeLast() } else { say("다시 찍을 컷이 없어요.") }
        }
        cameraChanged()
    }
}
