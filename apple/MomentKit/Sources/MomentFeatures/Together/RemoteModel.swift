import Foundation
import MomentServices
import Observation

/// 폰을 리모컨으로, on the phone: a large shutter for the device with the camera.
@MainActor @Observable public final class RemoteModel {
    public enum State: Equatable, Sendable {
        /// Nothing connected yet: code field and QR scanner.
        case entry
        case connecting
        case connected
        /// The connection is gone. `retries`: it tries again by itself.
        case lost(retries: Bool)
    }
    public private(set) var state = State.entry
    /// The word at the top: 연결됨, 연결 중…, or why not.
    public private(set) var pill = ""
    /// What the camera device shows; nil until it has told.
    public private(set) var camera: RemoteStatus?
    /// A code typed by hand; a pasted link connects like a scanned one.
    public var typedCode = "" { didSet { codeProblem = "" } }
    public private(set) var codeProblem = ""
    public private(set) var isLookingUp = false
    /// Rises with every photo; the screen flashes when it changes.
    public private(set) var flashes = 0

    @ObservationIgnored private let rooms: RoomService
    @ObservationIgnored private let network: any PeerNetwork
    @ObservationIgnored private let plans: any PlanGate
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let clock: TogetherClock
    @ObservationIgnored private let timers: TogetherTimers
    @ObservationIgnored private var link: (any PeerLink)?
    @ObservationIgnored private var target = ""
    @ObservationIgnored private var tries = 0
    @ObservationIgnored private var heard = Date.distantPast
    @ObservationIgnored private var isInFront = true
    @ObservationIgnored private var attempt = 0

    static let ping = 3.0, dead = 12.0, wait = 1.5, automaticTries = 3

    public init(rooms: RoomService, network: any PeerNetwork, plans: any PlanGate, announcer: any Announcer, system: any SystemDevice, clock: TogetherClock = .real) {
        self.rooms = rooms; self.network = network; self.plans = plans; self.announcer = announcer; self.system = system; self.clock = clock
        timers = TogetherTimers(clock)
        pill = L("대기")
    }

    // MARK: getting in

    /// The card in 함께; needs the plan. False: the page does not open.
    public func open() async -> Bool { guard await plans.require(.remote) else { return false }; end(); return true }
    /// A scanned or opened link; free, because the device with the camera has the plan.
    public func open(link text: String) {
        end()
        guard case .remote(let id)? = TogetherLink(text), TogetherLink.isRemoteID(id) else { pill = L("주소가 올바르지 않아요"); return }
        connect(id)
    }
    /// 연결하기 with the code of the other screen.
    public func join() async {
        if case .remote? = TogetherLink(typedCode) { open(link: typedCode); return }
        let code = typedCode.filter { $0.isASCII && $0.isNumber }
        guard code.count == 6 else { codeProblem = L("6자리 코드를 입력해 주세요."); return }
        guard !isLookingUp else { return }
        isLookingUp = true; codeProblem = ""
        attempt += 1
        let mine = attempt
        do {
            let id = try await rooms.join(code, .remote)
            guard mine == attempt else { return }
            isLookingUp = false
            guard TogetherLink.isRemoteID(id) else { throw APIError("server") }
            connect(id)
        } catch {
            guard mine == attempt else { return }
            isLookingUp = false
            codeProblem = (error as? APIError)?.code == "bad_request" ? L("코드 연결은 아직 쓸 수 없어요. QR을 찍어 연결해 주세요.") : TogetherText.room(error, making: false)
        }
    }

    private func connect(_ id: String) {
        target = id
        attempt += 1
        let mine = attempt
        state = .connecting
        pill = L("연결 중…")
        Task {
            let servers = await rooms.iceServers()
            guard mine == attempt else { return }
            attach(network.join(id, servers: servers))
        }
        // The website waits forever here.
        timers.after(20, "slow") { [weak self] in self?.lose(L("연결하지 못했어요")) }
    }
    private func attach(_ link: any PeerLink) {
        self.link = link
        link.onEvent = { [weak self, weak link] event in
            guard let self, let link, self.link === link else { return }
            heard = clock.now()
            switch event {
            case .open:
                tries = 0
                timers.stop("slow")
                state = .connected
                pill = L("연결됨")
                system.keepAwake(true, reason: "remote")
                send(.hello)
                timers.every(Self.ping, "ping") { [weak self] in
                    guard let self else { return }
                    send(.ping)
                    if clock.now().timeIntervalSince(heard) > Self.dead { lose(L("연결이 끊겼어요")) }
                }
            case .text(let text): if let event = RemoteEvent(text) { hear(event) }
            case .bytes(let bytes): if let event = RemoteEvent(String(decoding: bytes, as: UTF8.self)) { hear(event) }
            case .video: break
            case .closed(.unavailable): lose(L("촬영 기기를 찾지 못했어요"), final: true)
            case .closed(nil): lose(L("연결이 끊겼어요"))
            case .closed: lose(L("연결하지 못했어요"))
            }
        }
    }
    private func hear(_ event: RemoteEvent) {
        switch event {
        case .status(let new):
            if new.count > 0, new.count != camera?.count { system.tap(.count) }
            camera = new
        case .shot: system.tap(.shot); flashes += 1
        case .say(let text): announcer.say(L(text))
        case .busy: lose(L("다른 폰이 이미 연결돼 있어요"), final: true)
        case .bye: lose(L("촬영 기기에서 연결을 끊었어요"), final: true)
        }
    }
    private func lose(_ why: String, final: Bool = false) {
        drop()
        pill = why
        let again = !final && isInFront && tries < Self.automaticTries
        state = .lost(retries: again)
        guard again else { return }
        tries += 1
        timers.after(Self.wait * Double(tries), "again") { [weak self] in if let self { connect(target) } }
    }
    private func drop() {
        attempt += 1
        timers.stop()
        link?.onEvent = nil
        link?.close()
        link = nil; camera = nil; isLookingUp = false
        system.keepAwake(false, reason: "remote")
    }

    /// 다시 연결
    public func reconnect() { guard !target.isEmpty else { return }; drop(); tries = 0; connect(target) }
    /// 리모컨 끝내기, and leaving the page
    public func end() { drop(); target = ""; tries = 0; state = .entry; pill = L("대기"); typedCode = "" }
    public func appWentBack() { isInFront = false }
    public func appIsBack() {
        isInFront = true
        if !target.isEmpty, link?.isOpen != true, state != .connecting { reconnect() }
    }

    // MARK: the buttons

    private func send(_ command: RemoteCommand) { if let link, link.isOpen { link.send(command.text) } }
    /// 셔터
    public func shoot() { guard canShoot else { return }; send(.shoot); system.tap(.press) }
    /// 멈추기
    public func stop() { if canStop { send(.stop) } }
    /// 마지막 컷 다시
    public func retake() { if canRetake { send(.retake) } }
    /// 타이머: 0 (수동), 3, 5, 10
    public func setTimer(_ seconds: Int) { if canSetTimer { send(.timer(seconds)) } }

    // MARK: what a view shows

    private var face: (line: String, shutter: String, isOn: Bool, count: Int) {
        guard state == .connected, let s = camera else {
            return switch state {
            case .entry: ("", L("촬영 시작"), false, 0)
            case .connecting, .connected: (L("연결하는 중이에요…"), L("촬영 시작"), false, 0)
            case .lost: (L("연결이 끊겼어요."), L("촬영 시작"), false, 0)
            }
        }
        if s.isLedByFriend { return (L("같이 찍기 중에는 친구 쪽에서 찍어요."), L("촬영 시작"), false, 0) }
        // On these screens the shutter stays usable; the other device answers with what to do.
        switch s.screen {
        case .select: return (L("찍기가 끝났어요. 화면에서 사진을 골라요."), L("촬영 시작"), true, 0)
        case .edit: return (L("꾸미는 중이에요."), L("촬영 시작"), true, 0)
        case .other: return (L("촬영 화면을 열면 찍을 수 있어요."), L("촬영 시작"), true, 0)
        case .cam: break
        }
        if s.isShooting, s.count > 0 { return (s.label.isEmpty ? L("카운트다운") : L(s.label), L("카운트다운 중"), false, s.count) }
        if s.isWaiting { return (L("{0} · 셔터를 눌러 찍어요", s.label), L("찰칵"), true, 0) }
        if s.isShooting { return (s.label.isEmpty ? L("찍는 중…") : L(s.label), L("찍는 중…"), false, 0) }
        if let shot = s.retake { return (L("{0}번 컷을 다시 찍어요", shot + 1), L("다시 찍기"), s.canStart, 0) }
        return (L("준비되면 셔터를 눌러요"), L("촬영 시작"), s.canStart, 0)
    }
    public var line: String { face.line }
    /// `line`, or how long the camera waits after the shutter was pressed.
    public var hint: String {
        guard canShoot, let s = camera, s.screen == .cam, !s.isWaiting, s.retake == nil, s.timer > 0 else { return line }
        return L("누르면 {0}초 뒤에 찍어요", s.timer)
    }
    public var shutterText: String { face.shutter }
    public var canShoot: Bool { face.isOn }
    /// The big number, 0 without a countdown.
    public var count: Int { face.count }
    public var taken: Int { camera?.taken ?? 0 }
    public var total: Int { camera?.total ?? 8 }
    public var timer: Int? { camera?.timer }
    public var canStop: Bool { camera?.isShooting == true }
    public var canRetake: Bool { camera?.canRetake == true }
    public var canSetTimer: Bool { camera?.isShooting == false }
}
