import Foundation
import MomentEngine
import MomentServices
import Observation

/// 멀리 있는 친구와 찍기: two devices, two cameras, one picture. The person who makes the room (host) shoots; the friend (guest) joins
/// with a code or link, for free. Afterwards both have all shots and decorate on their own.
///
/// The shooting code tells the model what happens on the host's camera screen: `showCount`, `showLabel`, `tookShot`, `cameraOpened`,
/// `choosingOpened`, `cameraChanged`. For each shot it takes `takePhoto()` instead of the plain camera picture while `isConnected`.
@MainActor @Observable public final class DuoModel {
    public enum Role: Sendable { case host, guest }
    public enum State: Equatable, Sendable {
        case off
        // host
        case makingRoom
        case waiting
        // guest
        case searching, waitingForFrame, startingCamera
        // both
        case connected
    }

    public private(set) var role: Role?
    public private(set) var state = State.off
    /// Why it did not work; the sheet stays open with it.
    public private(set) var problem: String?
    /// The room code of the host, six digits. Empty while there is none.
    public private(set) var code = ""
    /// The sheet with the code. The room stays open when it is closed.
    public var showsCode = false
    /// The code field of the friend; a pasted link becomes its code.
    public var typedCode = "" { didSet { let clean = TogetherLink.code(in: typedCode); if clean != typedCode { typedCode = clean } } }
    /// The code came with a link. It waits for a tap on 연결하기, because the camera turns on after it.
    public private(set) var cameWithLink = false

    public private(set) var myCamera: (any VideoFeed)?
    public private(set) var friendCamera: (any VideoFeed)?

    /// Mode, places and background both see.
    public private(set) var arrangement: DuoArrangement
    /// The own photo behind both people, when `arrangement.background` is `.photo`.
    public private(set) var stagePhoto: (any CanvasImage)?
    /// The other device knows `DuoArrangement`. The website does not: it shows the live picture side by side, but gets the finished photos.
    public private(set) var friendArranges = false

    /// Friend's side: what the host's screen shows now.
    public private(set) var count = ""
    public private(set) var isManual = false
    public private(set) var label = ""
    /// Rises with every shot of the host; the screen flashes when it changes.
    public private(set) var flashes = 0
    /// Friend's side: shots that have arrived, of how many. nil when nothing is coming.
    public private(set) var receiving: (done: Int, total: Int)?
    /// The connection ended without being closed here: the screen offers to connect again until something new begins.
    public private(set) var lostAs: Role?

    @ObservationIgnored private let rooms: RoomService
    @ObservationIgnored private let network: any PeerNetwork
    @ObservationIgnored private let plans: any PlanGate
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private let images: any ImageTools
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let sound: any SoundDevice
    @ObservationIgnored private let booth: any DuoBooth
    @ObservationIgnored private let painter: any DuoPainter
    @ObservationIgnored private let store: any KeyValueStore
    @ObservationIgnored private let clock: TogetherClock
    @ObservationIgnored private let timers: TogetherTimers

    @ObservationIgnored private var room: Room?
    @ObservationIgnored private var host: (any PeerHost)?
    @ObservationIgnored private var link: (any PeerLink)?
    /// Second friends, until they have heard that the room is taken.
    @ObservationIgnored private var refused: [any PeerLink] = []
    /// Changes with every start and end, so that an answer that comes too late is recognised.
    @ObservationIgnored private var attempt = 0
    @ObservationIgnored private var heard = Date.distantPast
    @ObservationIgnored private var sentSettings: DuoSettings?
    @ObservationIgnored private var sentFramePhoto: ObjectIdentifier?
    @ObservationIgnored private var sentStagePhoto: ObjectIdentifier?
    @ObservationIgnored private var changedShots: Set<Int> = []
    @ObservationIgnored private var isNewSession = true
    @ObservationIgnored private var sending: Task<Void, Never>?
    @ObservationIgnored private var intake: (kind: DuoMessage.Files, numbers: [Int], full: Bool, files: FileIntake)?
    @ObservationIgnored private var hostMirror = true
    @ObservationIgnored private var hasShots = false
    @ObservationIgnored private var isAway = false
    /// The place the friend has just asked for; the host's answer must not pull it back while the finger moves.
    @ObservationIgnored private var wish: (place: DuoPlace, until: Date)?

    static let ping = 3.0, dead = 20.0, slow = 20.0, watch = 0.7, largestSettings = 200_000
    private static let key = "momentcut:duo:stage"

    public init(rooms: RoomService, network: any PeerNetwork, plans: any PlanGate, announcer: any Announcer, images: any ImageTools, system: any SystemDevice, sound: any SoundDevice,
                booth: any DuoBooth, painter: any DuoPainter, store: any KeyValueStore, clock: TogetherClock = .real) {
        self.rooms = rooms; self.network = network; self.plans = plans; self.announcer = announcer; self.images = images; self.system = system; self.sound = sound
        self.booth = booth; self.painter = painter; self.store = store; self.clock = clock
        timers = TogetherTimers(clock)
        arrangement = Self.saved(store)
    }
    private static func saved(_ store: any KeyValueStore) -> DuoArrangement {
        var saved = store.value(DuoArrangement.self, key) ?? DuoArrangement()
        // The photo itself is not kept, so neither is the choice of it.
        if saved.background == .photo { saved.background = DuoArrangement().background }
        return saved
    }

    // MARK: what a view shows

    public var isConnected: Bool { state == .connected }
    /// "123 456"
    public var spacedCode: String { TogetherText.spaced(code) }
    public var inviteLink: URL? { code.isEmpty ? nil : TogetherLink.duo(code: code).url }
    /// The text that goes with the link in a message.
    public var inviteText: String { L("같이 네컷 찍어요. 코드 {0}", code) }
    /// The line in the code sheet, the join sheet and under the camera.
    public var status: String {
        if let problem { return problem }
        return switch state {
        case .off: cameWithLink ? L("친구가 보낸 코드예요. 연결하기를 눌러 주세요.") : ""
        case .makingRoom: L("방을 만드는 중…")
        case .waiting: L("친구를 기다리는 중이에요…")
        case .searching: L("친구의 방을 찾는 중…")
        case .waitingForFrame: L("연결됐어요. 프레임을 받는 중…")
        case .startingCamera: L("카메라를 켜는 중…")
        case .connected: role == .host ? L("친구와 연결됐어요. 촬영 시작을 누르면 같이 찍혀요") : labelText
        }
    }
    /// Friend's side: the line under the camera in the language of this system.
    public var labelText: String {
        if let receiving { return L("사진 받는 중… {0}/{1}", receiving.done, receiving.total) }
        if label.wholeMatch(of: #/\d+ / \d+/#) != nil { return label }
        if let shot = label.wholeMatch(of: #/(\d+)번 컷/#) { return L("{0}번 컷", String(shot.1)) }
        if label.contains("촬영 끝") { return L("촬영 끝") }
        return L("친구가 촬영을 시작하면 같이 찍혀요")
    }
    /// Friend's side: the big text over the picture.
    public var countText: String { isManual ? L("친구가 화면을 누르면 찍혀요") : count }
    /// What this device draws: the friend of a website sees it as the website does.
    public var shownArrangement: DuoArrangement { role == .guest && !friendArranges ? .website : arrangement }
    /// "거울처럼 보기" of the host counts for both.
    public var mirror: Bool { role == .guest ? hostMirror : booth.settings.mirror }
    /// Mode and background: only the host chooses, and not during a countdown.
    public var canChooseBackground: Bool { role == .host && count.isEmpty && !isManual }
    /// The host moves both people, the friend only the own one, and only when the host's app knows how.
    public func canMove(_ person: DuoPerson) -> Bool {
        guard count.isEmpty, !isManual, shownArrangement.mode != .split else { return false }
        return role == .host || (role == .guest && isConnected && friendArranges && person == .guest)
    }
    public var canSwap: Bool { count.isEmpty && !isManual && (role == .host || (role == .guest && isConnected && friendArranges)) }
    /// The friend uses the website and sees the live picture side by side until the photos arrive.
    public var friendSeesHalves: Bool { role == .host && isConnected && !friendArranges && arrangement.mode != .split }
    /// The own frame picture exists only here; the friend gets the frame without it.
    public var frameLosesPicture: Bool { role == .host && booth.settings.frame.overlay != nil }
    /// 나 or 친구
    public func name(_ person: DuoPerson) -> String { (person == .host) == (role == .host) ? L("나") : L("친구") }

    /// The shutter of this device may shoot now; otherwise says why not. Without a room it always may.
    public func mayShoot() -> Bool {
        switch role {
        case nil: return true
        case .guest: announcer.say(L("친구가 촬영을 시작하면 같이 찍혀요")); return false
        case .host:
            if friendCamera != nil { return true }
            announcer.say(L("친구 카메라가 들어오면 찍을 수 있어요"))
            return false
        }
    }
    public var isShutterReady: Bool { role == nil || (role == .host && friendCamera != nil) }

    // MARK: host

    /// 방 만들기
    public func create() async {
        guard state == .off else { return }
        attempt += 1
        let mine = attempt
        guard await plans.require(.duo), mine == attempt else { return }
        problem = nil; lostAs = nil
        role = .host
        state = .makingRoom
        guard let camera = await booth.openCamera() else { if mine == attempt { reset() }; return }
        guard mine == attempt else { return }
        myCamera = camera
        showsCode = true
        await openRoom(try: 0)
    }

    private func openRoom(try number: Int) async {
        let mine = attempt
        do {
            let room = try await rooms.create(.duo)
            guard mine == attempt else { await rooms.close(room); return }
            self.room = room
            let servers = await rooms.iceServers()
            guard mine == attempt else { return }
            listen(room, servers, try: number)
        } catch {
            guard mine == attempt else { return }
            let needsPlan = (error as? APIError)?.code == "entitlement_required"
            finish()
            if needsPlan { showsCode = false; _ = await plans.require(.duo) } else { problem = TogetherText.room(error, making: true) }
        }
    }
    private func listen(_ room: Room, _ servers: [IceServer], try number: Int) {
        let host = network.host(room.peerId, servers: servers)
        self.host = host
        host.onEvent = { [weak self, weak host] event in
            guard let self, let host, self.host === host else { return }
            switch event {
            case .open:
                code = room.code
                if state == .makingRoom { state = .waiting }
            case .link(let link): accept(link)
            case .lost: timers.after(1.5, "reconnect") { [weak host] in host?.reconnect() }
            case .failed(let failure):
                if !code.isEmpty {
                    // The code is with the friend already: keep it and register the same id again.
                    if !isConnected { timers.after(4, "reconnect") { [weak self] in if let self, !self.isConnected, self.room == room { host.close(); self.listen(room, servers, try: number) } } }
                } else if failure == .idTaken, number < 5 {
                    host.close(); self.host = nil; self.room = nil
                    Task { await self.rooms.close(room); await self.openRoom(try: number + 1) }
                } else {
                    finish()
                    problem = L("연결 서버에 닿지 못했어요. 잠시 뒤 다시 시도해 주세요.")
                }
            }
        }
    }

    /// 링크 복사: text and link.
    public func copyInvite() {
        guard let inviteLink else { return }
        announcer.say(system.copy(inviteText + "\n" + inviteLink.absoluteString) ? L("링크를 복사했어요") : L("코드 {0}를 친구에게 알려 주세요", code))
    }

    private func accept(_ link: any PeerLink) {
        if let old = self.link {
            if isConnected || old.isOpen {
                refused.append(link)
                link.onEvent = { [weak self, weak link] event in
                    guard let self, let link else { return }
                    if case .open = event { link.send(DuoMessage.busy.text) } else { return }
                    timers.after(0.3, "refuse \(ObjectIdentifier(link))") { [weak self] in link.close(); self?.refused.removeAll { $0 === link } }
                }
                return
            }
            old.close()   // an earlier attempt that never opened
        }
        attach(link)
    }

    // MARK: guest

    /// Opened from a link: the code is filled in and waits for the tap.
    public func open(code: String) { guard state == .off else { return }; typedCode = code; cameWithLink = true; problem = nil }

    /// 연결하기
    public func join() async {
        guard state == .off else { return }
        guard TogetherLink.isCode(typedCode) else { problem = L("6자리 숫자 코드를 입력해 주세요."); return }
        attempt += 1
        let mine = attempt
        problem = nil; lostAs = nil
        role = .guest
        state = .searching
        do {
            let peer = try await rooms.join(typedCode, .duo)
            let servers = await rooms.iceServers()
            guard mine == attempt else { return }
            attach(network.join(peer, servers: servers))
            timers.after(Self.slow, "slow") { [weak self] in self?.failJoin(L("연결이 오래 걸려요. 코드를 확인하고 다시 시도해 주세요.")) }
        } catch { if mine == attempt { failJoin(TogetherText.room(error, making: false)) } }
    }
    private func failJoin(_ text: String) { finish(); problem = text }
    /// The join sheet was closed. Before the connection stands this ends the attempt without a word.
    public func cancelJoin() { if role == .guest, !isConnected { finish() }; problem = nil; cameWithLink = false }

    private func enter(_ settings: DuoSettings) async {
        let mine = attempt
        state = .startingCamera
        guard let camera = await booth.openCamera() else { if mine == attempt { finish() }; return }
        guard mine == attempt, let link else { return }
        myCamera = camera
        state = .connected
        cameWithLink = false
        link.show(camera)
        announcer.say(L("친구와 연결됐어요"))
    }

    // MARK: ending

    /// 연결 끊기, and leaving the camera for the home screen. Shots that have arrived stay.
    public func leave() { lostAs = nil; if role != nil { let active = isConnected || role == .host && !code.isEmpty; finish(active ? L("같이 찍기를 끝냈어요") : nil) } }
    private func lost(tell: Bool = true) {
        guard role != nil else { return }
        let shooting = role == .host && booth.isShooting, active = role == .host || isConnected, was = role
        if shooting { booth.cancelShooting() }
        finish(active ? (shooting ? L("친구와 연결이 끊겼어요. 다시 찍어 주세요") : L("친구와 연결이 끊겼어요")) : nil, tell: tell)
        if active { lostAs = was }
    }
    /// The person goes on alone.
    public func forgetLoss() { lostAs = nil }
    /// The camera screen shows both people, or is about to.
    public var isOnStage: Bool { role != nil || lostAs != nil }
    private func finish(_ message: String? = nil, tell: Bool = true) {
        if tell { send(.bye) }
        let old = (link, host, room), wasGuest = role == .guest && sentSettings != nil
        reset()
        old.0?.onEvent = nil; old.1?.onEvent = nil
        // A short pause lets "bye" go out first.
        Task { [clock, rooms] in
            try? await clock.sleep(0.2)
            old.0?.close(); old.1?.close()
            if let room = old.2 { await rooms.close(room) }
        }
        if wasGuest { booth.stopFollowing() }
        if let message { announcer.say(message) }
    }
    private func reset() {
        attempt += 1
        timers.stop(); sending?.cancel()
        refused.forEach { $0.close() }
        role = nil; state = .off; code = ""; problem = nil
        myCamera = nil; friendCamera = nil; friendArranges = false; stagePhoto = nil
        count = ""; isManual = false; label = ""; receiving = nil
        room = nil; host = nil; link = nil; refused = []
        sentSettings = nil; sentFramePhoto = nil; sentStagePhoto = nil; changedShots = []; isNewSession = true; sending = nil; intake = nil
        hasShots = false; isAway = false; wish = nil
        arrangement = Self.saved(store)
    }
    /// The app is in front again. Phones drop the line to the connection server while the host sends the code from another app.
    public func appIsBack() { if role == .host { host?.reconnect() } }

    // MARK: the connection

    private func attach(_ link: any PeerLink) {
        self.link = link
        link.onEvent = { [weak self, weak link] event in
            guard let self, let link, self.link === link else { return }
            heard = clock.now()
            switch event {
            case .open:
                timers.every(Self.ping, "ping") { [weak self] in self?.beat() }
                if role == .guest { timers.stop("slow"); state = .waitingForFrame; send(.hello(arranges: true)) }
            case .text(let text): if let message = DuoMessage(text) { role == .host ? hostHears(message) : guestHears(message) }
            case .bytes(let bytes): receive(bytes)
            case .video(let feed): friendCamera = feed
            case .closed(let failure):
                if role == .host || isConnected { lost() } else {
                    failJoin(failure == .unavailable ? L("방을 찾지 못했어요. 코드를 다시 확인해 주세요.")
                             : failure == nil ? L("연결이 끊겼어요. 다시 시도해 주세요.") : L("연결하지 못했어요. 잠시 뒤 다시 시도해 주세요."))
                }
            }
        }
    }
    private func beat() {
        if clock.now().timeIntervalSince(heard) > Self.dead { lost() } else { send(.ping) }
    }
    private func send(_ message: DuoMessage) { if let link, link.isOpen { link.send(message.text) } }

    private func hostHears(_ message: DuoMessage) {
        switch message {
        case .hello(let arranges):
            friendArranges = arranges
            let isNew = state != .connected
            state = .connected
            showsCode = false
            if let camera = booth.camera ?? myCamera { myCamera = camera; link?.show(camera) }
            sentSettings = nil
            syncSettings()
            timers.every(Self.watch, "watch") { [weak self] in self?.syncSettings() }
            if isNew { announcer.say(L("친구가 들어왔어요")) }
        case .place(let place):
            if canMove(.guest) { arrangement.guest = place }
            // Also without a change (a countdown runs): the friend must see where everyone really stands.
            arrangementChanged()
        case .swap:
            if canSwap { arrangement.swap() }
            arrangementChanged()
        case .got: announcer.say(L("친구에게도 사진이 도착했어요"))
        case .bye: lost(tell: false)
        default: break
        }
    }

    private func guestHears(_ message: DuoMessage) {
        switch message {
        case .settings(let settings):
            let isFirst = sentSettings == nil
            sentSettings = settings
            hostMirror = settings.mirror
            friendArranges = settings.arrangement != nil
            if let arrangement = settings.arrangement { take(arrangement) }
            booth.follow(settings)
            if isFirst { Task { await enter(settings) } }
        case .stage(let arrangement): friendArranges = true; take(arrangement)
        case .busy: failJoin(L("이미 다른 친구가 들어와 있어요."))
        case .count(let text, let manual):
            count = manual ? "" : text
            isManual = manual
            if !manual, Int(text) != nil { sound.beep(last: text == "1") }
        case .label(let text):
            label = text
            // "1 / 8": the host began a new session.
            if text.wholeMatch(of: #/1 / \d+/#) != nil { hasShots = false; booth.beginFriendsSession() }
        case .flash: flashes += 1
        case .camera:
            guard isConnected, isAway else { break }
            isAway = false
            Task { _ = await booth.openCamera() }
            announcer.say(L("친구가 다시 찍으려고 해요"))
        case .files(let kind, let numbers, let sizes, let full, _):
            intake = FileIntake(sizes: sizes, limit: 40_000_000).map { (kind, numbers, full, $0) }
            receiving = kind == .shots && intake != nil ? (0, sizes.count) : nil
        case .done(let kind):
            receiving = nil
            guard let done = intake, done.kind == kind else { break }
            intake = nil
            if done.files.isComplete { take(done.kind, done.numbers, done.files.files, all: done.full) }
        case .bye: lost(tell: false)
        default: break
        }
    }

    // MARK: files

    private func receive(_ bytes: Data) {
        guard role == .guest, intake != nil else { return }
        if intake!.files.add(bytes) > 0, intake!.kind == .shots { receiving = (intake!.files.files.count, intake!.files.sizes.count) }
    }
    private func take(_ kind: DuoMessage.Files, _ numbers: [Int], _ files: [Data], all: Bool) {
        let pictures = files.compactMap(images.decode)
        guard pictures.count == files.count, pictures.count == numbers.count, !pictures.isEmpty else {
            if kind == .shots { announcer.say(L("사진을 받지 못했어요")) }
            return
        }
        switch kind {
        case .background: booth.followBackground(pictures[0])
        case .stage: stagePhoto = pictures[0]
        case .shots:
            guard isConnected else { return }
            let all = all || !hasShots
            hasShots = true
            isAway = true
            booth.receive(Dictionary(zip(numbers, pictures)) { $1 }, all: all)
            if !all { announcer.say(L("친구가 다시 찍은 사진이 왔어요")) }
            send(.got)
        }
    }
    /// Transfers go one after another; two mixed ones would destroy both.
    private func queue(_ kind: DuoMessage.Files, _ numbers: [Int], _ pictures: [any CanvasImage], full: Bool = false, total: Int? = nil) {
        let before = sending, link = link
        sending = Task { [weak self, images, clock] in
            await before?.value
            let files = pictures.compactMap { images.jpeg($0, quality: 0.9) }
            guard files.count == numbers.count, let self, let link, self.link === link, link.isOpen else { return }
            link.send(DuoMessage.files(kind, numbers: numbers, sizes: files.map(\.count), full: full, total: total).text)
            for file in files { guard await link.push(file, clock) else { return } }
            link.send(DuoMessage.done(kind).text)
        }
    }

    // MARK: what the host's camera screen reports

    /// Every change of the big number; "" clears it. `manual`: 수동 waits for the shutter.
    public func showCount(_ text: String, manual: Bool = false) {
        guard role == .host else { return }
        count = manual ? "" : text
        isManual = manual
        send(.count(text, manual: manual))
    }
    /// The line under the camera, always the Korean original: "1 / 8", "3번 컷", "촬영 끝!".
    public func showLabel(_ korean: String) {
        guard role == .host else { return }
        if korean.wholeMatch(of: #/1 / \d+/#) != nil { isNewSession = true; changedShots = [] }
        send(.label(korean))
    }
    /// Shot `number` (from 0) has been taken.
    public func tookShot(_ number: Int) { if role == .host { changedShots.insert(number); send(.flash(number)) } }
    /// The camera screen is in front again.
    public func cameraOpened() { if role == .host, isConnected { send(.camera) } }
    /// 고르기 opened: the friend gets every shot that is new.
    public func choosingOpened(_ shots: [any CanvasImage]) {
        guard role == .host, isConnected else { return }
        let numbers = changedShots.sorted().filter { shots.indices.contains($0) }, full = isNewSession
        guard !numbers.isEmpty else { return }
        changedShots = []; isNewSession = false
        announcer.say(L("친구에게 사진을 보내고 있어요…"))
        queue(.shots, numbers, numbers.map { shots[$0] }, full: full, total: shots.count)
    }
    /// The front or back camera was changed; the connection stays.
    public func cameraChanged(_ camera: any VideoFeed) { guard role != nil else { return }; myCamera = camera; if isConnected { link?.show(camera) } }

    /// The picture of both people for a shot, 1600×1200. nil without a friend: take the normal camera picture.
    public func takePhoto() async -> (any CanvasImage)? {
        guard role == .host, let myCamera, let friendCamera else { return nil }
        return await painter.photo(host: myCamera, guest: friendCamera, arrangement: arrangement, background: arrangement.background == .photo ? stagePhoto : nil, mirror: mirror)
    }

    /// Frame, timer, mirror and arrangement go to the friend when one of them has changed.
    private func syncSettings() {
        guard role == .host, isConnected else { return }
        var now = booth.settings
        now.arrangement = friendArranges ? arrangement : nil
        if now != sentSettings {
            sentSettings = now
            // A message above about 256 KB would close the connection of a browser.
            now.frame = FrameTravel.light(now.frame, limit: Self.largestSettings, images: images) { frame in
                var s = now; s.frame = frame
                return DuoMessage.settings(s).text.utf8.count
            }
            send(.settings(now))
        }
        if now.frame.bg == "image", let photo = booth.backgroundPhoto, sentFramePhoto != ObjectIdentifier(photo) {
            sentFramePhoto = ObjectIdentifier(photo)
            queue(.background, [0], [images.fitted(photo, side: 1600)])
        }
        if friendArranges, arrangement.background == .photo, let stagePhoto, sentStagePhoto != ObjectIdentifier(stagePhoto) {
            sentStagePhoto = ObjectIdentifier(stagePhoto)
            queue(.stage, [0], [stagePhoto])
        }
    }

    // MARK: one picture out of two

    /// 한 배경 · 자연스럽게 잇기 · 나란히
    public func choose(_ mode: DuoMode) { guard canChooseBackground else { return }; arrangement.mode = mode; arrangementChanged() }
    /// A colour or a drawn background of the app.
    public func choose(_ background: DuoBackground) {
        guard canChooseBackground, background != .photo else { return }
        arrangement.background = background
        stagePhoto = nil; sentStagePhoto = nil
        arrangementChanged()
    }
    /// An own photo behind both people.
    public func choose(photo: any CanvasImage) {
        guard canChooseBackground else { return }
        stagePhoto = images.fitted(photo, side: 1600)
        sentStagePhoto = nil
        arrangement.background = .photo
        arrangementChanged()
    }
    /// Moves a person while the finger is down. Returns true when a magnet has just caught the person.
    /// `start`: the place when the drag began; `dx` and `width` in the same unit; `zoom` from pinching.
    @discardableResult public func move(_ person: DuoPerson, from start: DuoPlace, dx: Double, zoom: Double = 1, width: Double) -> Bool {
        guard canMove(person) else { return false }
        let (place, snapped) = DuoStage.moved(start, dx: dx, zoom: zoom, width: width), old = self.place(person)
        guard place != old else { return false }
        if person == .host { arrangement.host = place } else { arrangement.guest = place }
        if role == .guest {
            wish = (place, clock.now().addingTimeInterval(0.6))
            timers.soon(0.05, "place") { [weak self] in if let self { send(.place(arrangement.guest)) } }
        } else { arrangementChanged() }
        return snapped && place.x != old.x
    }
    public func place(_ person: DuoPerson) -> DuoPlace { person == .host ? arrangement.host : arrangement.guest }
    /// 자리 바꾸기. The friend asks, the host's app does it.
    public func swap() {
        guard canSwap else { return }
        if role == .guest { send(.swap) } else { arrangement.swap(); arrangementChanged() }
    }
    private func arrangementChanged() {
        store.store(arrangement, Self.key)
        guard isConnected, friendArranges else { return }
        // Small steps of a drag are gathered; the frame is not sent again.
        timers.soon(0.05, "stage") { [weak self] in
            guard let self else { return }
            send(.stage(arrangement))
            sentSettings?.arrangement = arrangement
            syncSettings()
        }
    }
    private func take(_ new: DuoArrangement) {
        arrangement = new
        if new.background != .photo { stagePhoto = nil }
        if let wish, wish.until > clock.now() { arrangement.guest = wish.place }
    }
}
