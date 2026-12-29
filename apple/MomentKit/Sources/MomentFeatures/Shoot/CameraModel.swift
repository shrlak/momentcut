import Foundation
import MomentEngine
import MomentServices
import Observation

/// The camera screen: opens the camera, counts, takes the shots and fills the strip.
///
/// The view calls `press()` for the ring button, `tapPicture()` for a tap on the picture, `AppModel.press` for keys, and reads the rest.
/// It speaks `count` for VoiceOver, plays a white flash when `flashes` changes, and shows `device.feed` with `look`.
@MainActor @Observable public final class CameraModel {
    public enum State: Equatable, Sendable {
        case off, opening, ready
        case failed(CameraProblem)
    }
    /// What the ring button does now.
    public enum Shutter: Equatable, Sendable {
        case start
        /// 수동: takes the waiting shot
        case take
        case stop
        /// No picture, or a friend's camera is awaited.
        case disabled
    }
    /// One place in the row of small photos.
    public struct Place: Identifiable {
        public let id: Int
        public let shot: Shot?
        /// This shot is being taken again.
        public let isRetaken: Bool
        /// The shot that comes next.
        public let isNext: Bool
    }
    /// A line on the camera screen. Other devices get the Korean one.
    struct Line: Equatable {
        let template: String, values: [String], wire: String
        init(_ template: String, _ values: CustomStringConvertible..., wire: String? = nil) {
            self.template = template; self.values = values.map(\.description)
            self.wire = wire ?? self.values.enumerated().reduce(template) { $0.replacingOccurrences(of: "{\($1.offset)}", with: $1.element) }
        }
        var text: String { Localizer.shared.text(template, values) }
    }

    // MARK: what the screen shows

    public private(set) var state = State.off
    /// The number of the countdown, nil without one.
    public private(set) var count: Int?
    /// 수동: the camera waits for the next press.
    public private(set) var isWaiting = false
    public private(set) var isShooting = false
    /// Goes up with every photo: white flash (450 ms), none with reduced motion.
    public private(set) var flashes = 0
    /// The shot that is taken again (from 0), nil for a normal shoot.
    public private(set) var retaking: Int?
    /// The pose or mission for the next shot; only while counting or waiting.
    public private(set) var pose: PoseModel.Card?
    public private(set) var cameras: [CameraInfo] = []
    public private(set) var camera: CameraInfo?
    /// 카메라 없이 해 보기
    public private(set) var isDemo = false
    /// A sheet (촬영 옵션, 프레임) lies over the camera: signs and words do not count.
    public var isCovered = false { didSet { updateHandsFree() } }
    private var line: Line?

    public let device: any CameraDevice
    public let handsFree: HandsFreeModel
    private let session: ShootSession, preferences: Preferences, plans: any PlanGate, announcer: any Announcer, sound: any SoundDevice, system: any SystemDevice
    private let poses: PoseModel, pets: PetModel, sleep: EventSleep
    private let usesTouch: Bool
    /// Pictures the last clip still misses.
    @ObservationIgnored private var missing = 0
    @ObservationIgnored weak var flow: ShootModel?
    private var friend: DuoModel? { flow?.friend() }
    /// A new number for every start and stop; work that was started under an old one ends.
    private var run = 0
    /// The same for opening the camera.
    private var attempt = 0
    private var waiting: CheckedContinuation<Void, Never>?
    private var wanted: CameraChoice?
    private var isAway = false
    /// The screen stays on while the camera runs.
    private var isAwake = false

    init(session: ShootSession, preferences: Preferences, device: any CameraDevice, handsFree: HandsFreeModel, poses: PoseModel, pets: PetModel, plans: any PlanGate, announcer: any Announcer,
         sound: any SoundDevice, system: any SystemDevice, usesTouch: Bool, sleep: @escaping EventSleep) {
        self.session = session; self.preferences = preferences; self.device = device; self.handsFree = handsFree; self.poses = poses; self.pets = pets; self.plans = plans
        self.announcer = announcer; self.sound = sound; self.system = system; self.usesTouch = usesTouch; self.sleep = sleep
        handsFree.press = { [weak self] in self?.pressFromAfar() ?? .busy }
        device.onEvent = { [weak self] in self?.heard($0) }
        device.sharedStage = { [weak self] in self?.sharedStage }
        watch()
    }

    /// Photos of the plan: 8, 10 or 12, and what is in the strip.
    public var total: Int { session.total }
    public var taken: Int { session.shots.count }
    public var shutter: Shutter {
        if isShooting { return isWaiting ? .take : .stop }
        return state == .ready && friend?.isShutterReady ?? true ? .start : .disabled
    }
    /// "준비되면 버튼을 눌러요", "3 / 8", "2번 컷을 다시 찍어요"
    public var label: String { shownLine.text }
    private var shownLine: Line {
        if let line { return line }
        if let retaking { return Line("{0}번 컷을 다시 찍어요", retaking + 1) }
        if taken > 0, taken < total { return Line("{0} / {1} · 이어서 찍어요", taken + 1, total) }
        return Line("준비되면 촬영 버튼을 눌러요")
    }
    /// The button's spoken name.
    public var shutterName: String {
        switch shutter {
        case .stop: L("멈추기")
        case .take: L("찍기")
        case .start, .disabled: retaking.map { L("{0}번 컷 다시 찍기", $0 + 1) } ?? (taken > 0 && taken < total ? L("이어서 찍기") : L("촬영 시작"))
        }
    }
    /// In the middle of the picture while 수동 waits.
    public var prompt: String? { isWaiting ? usesTouch ? L("화면을 눌러 찍어요") : L("화면을 누르거나 Space") : nil }
    /// One line for people who are here for the first time.
    public var hint: String {
        if timer == 0 { return usesTouch ? L("화면을 한 번 누를 때마다 한 장씩 찍어요.") : L("한 장씩 Space나 화면을 눌러 찍어요. Esc로 멈춰요.") }
        let text = L("{0}장을 이어서 찍고 마음에 드는 {1}장을 골라요.", total, session.needed)
        return usesTouch ? text : text + " " + L("Space로 시작하고 Esc로 멈춰요.")
    }
    /// The row of small photos: as many places as photos are taken.
    public var places: [Place] {
        let next = retaking ?? taken
        return (0..<max(total, taken)).map { Place(id: $0, shot: session.shots.indices.contains($0) ? session.shots[$0] : nil, isRetaken: retaking == $0, isNext: $0 == next) }
    }
    /// The strip that fills up while shooting: the first photos in the order they were taken.
    public func strip(scale: Double = 0.3) -> any CanvasImage { session.strip(Array(session.shots.prefix(session.needed)), scale: scale) }
    /// There are enough photos to go on, for example after 멈추기.
    public var canChoose: Bool { !isShooting && retaking == nil && taken >= session.needed }

    // MARK: failure

    public var problemTitle: String { L("카메라를 켤 수 없어요") }
    public var problemText: String {
        guard case .failed(let problem) = state else { return "" }
        switch problem {
        case .denied: return L("설정에서 카메라 사용을 허용해 주세요.")
        case .missing: return L("연결된 카메라를 찾지 못했어요.")
        case .busy: return L("다른 앱이 카메라를 쓰고 있어요. 그 앱을 닫고 다시 시도해 주세요.")
        case .failed: return L("잠시 뒤 다시 시도해 주세요.")
        }
    }
    /// "설정 열기" or "다시 시도"
    public var problemAction: String { state == .failed(.denied) ? L("설정 열기") : L("다시 시도") }
    public func solveProblem() async { if state == .failed(.denied) { system.openAppSettings() } else { await open() } }
    /// 카메라 없이 해 보기
    public func openDemo() async { isDemo = true; await open(again: true) }

    // MARK: opening

    /// Turns the camera on, or does nothing when it runs. `again`: also when it runs.
    public func open(again: Bool = false) async {
        guard again || (state != .ready && state != .opening) else { if state == .ready { friend?.cameraOpened(); changed() }; return }
        attempt += 1
        let mine = attempt
        isAway = false
        state = .opening
        applyLook()
        do {
            let choice = isDemo ? CameraChoice.demo(edition: session.edition) : wanted ?? (preferences.values.frontCamera ? .front : .back)
            let camera = try await device.start(choice)
            guard mine == attempt else { return }
            self.camera = camera; cameras = device.cameras
            state = .ready
            applyLook()
            if let feed = device.feed { friend?.cameraChanged(feed) }
            friend?.cameraOpened()
        } catch {
            guard mine == attempt else { return }
            camera = nil; cameras = device.cameras
            // A camera that was chosen by name may be unplugged: the next try takes the usual one.
            wanted = nil
            state = .failed(error as? CameraProblem ?? .failed)
        }
        changed()
    }
    /// Turns the camera off. A running shoot stops, its photos stay.
    func close() {
        cancel()
        attempt += 1
        session.closeClips(); missing = 0
        device.sendsFrames = false
        if state != .off { device.stop() }
        state = .off; retaking = nil; line = nil
        changed()
    }
    private func heard(_ event: CameraEvent) {
        switch event {
        case .cameras(let list): cameras = list
        case .frame(let picture):
            guard preferences.values.motion else { return }
            session.motion.tick(picture, isShooting: isShooting)
            missing = max(0, missing - 1)
            updateFrames()
        case .interrupted(let problem):
            guard state == .ready || state == .opening else { return }
            attempt += 1
            if isShooting { cancel(); announcer.say(L("카메라가 멈춰서 촬영도 멈췄어요. 찍은 사진은 그대로 있어요.")) }
            state = .failed(problem)
            changed()
        case .resumed: if case .failed = state { state = .ready; changed() }
        }
    }
    /// Another section or app is in front: the shoot stops and the camera goes off.
    func leave() {
        guard state != .off, !isAway else { return }
        let was = isShooting, retake = retaking
        close()
        retaking = retake; isAway = true
        if was { announcer.say(L("촬영을 멈췄어요. 찍은 사진은 그대로 있어요.")) }
    }
    /// Back again, perhaps from the system settings where the camera was allowed.
    func comeBack() async { if isAway || state == .failed(.denied) { await open() } }

    // MARK: which camera

    /// Front and back can be changed with one button.
    public var canFlip: Bool { !isDemo && cameras.contains { $0.side == .front } && cameras.contains { $0.side == .back } }
    /// More than the two of a phone (Mac, iPad with another camera): a menu.
    public var showsCameras: Bool { !isDemo && cameras.count > (canFlip ? 2 : 1) }
    public func name(_ camera: CameraInfo) -> String { camera.name.isEmpty ? L("카메라 {0}", (cameras.firstIndex(of: camera) ?? 0) + 1) : camera.name }
    /// 카메라 바꾸기. Not while shooting. Remembered.
    public func flip() async {
        guard canFlip, !isShooting else { return }
        preferences.values.frontCamera = camera?.side == .back
        wanted = nil
        await open(again: true)
    }
    /// A camera from the menu, until the app ends.
    public func choose(_ camera: CameraInfo) async {
        guard !isShooting, camera != self.camera else { return }
        if camera.side != .other { preferences.values.frontCamera = camera.side == .front }
        wanted = .camera(camera.id)
        await open(again: true)
    }

    // MARK: options on the camera

    public var timer: Int { session.isFollowing ? session.followed!.timer : preferences.values.timer }
    /// 수동 · 3초 · 5초 · 10초
    public func choose(timer: Int) { if !isShooting, Preferences.timers.contains(timer) { preferences.values.timer = timer } }
    /// "거울처럼 보기" turns the picture of a front, Mac or other camera around. The back camera never: writing in the picture would be reversed.
    public var mirrors: Bool { session.isFollowing ? session.followed!.mirror : preferences.values.mirror && camera?.side != .back }
    /// Only on the screen, never in photo or film.
    public var showsFaceGuide: Bool { preferences.values.faceGuide }
    /// One line about what goes on beside the photos, "" when nothing does: "움직이는 네컷 · 포즈 가이드". The other options can be seen on the camera itself.
    public var summary: String {
        var parts = [OptionSwitch.motion, .pet].filter { preferences.values[keyPath: $0.path] }.map(\.name)
        if preferences.values.pose != .off { parts.insert(preferences.values.pose == .guide ? L("포즈 가이드") : SettingsModel.name(.mission), at: min(1, parts.count)) }
        return parts.joined(separator: " · ")
    }
    /// The live filter is also the filter of the finished strip; the photos themselves stay without it.
    public var filter: PhotoFilter { FILTERS.first { $0.id == session.frame.filter } ?? FILTERS[0] }
    public var filters: [PhotoFilter] { FILTERS }
    public func choose(_ filter: PhotoFilter) { session.frame.filter = filter.id }
    /// Swiping over the picture: 1 is the next filter, -1 the one before.
    public func moveFilter(_ step: Int) {
        let at = FILTERS.firstIndex { $0.id == filter.id } ?? 0
        choose(FILTERS[((at + step) % FILTERS.count + FILTERS.count) % FILTERS.count])
    }

    // MARK: shooting

    /// The ring button: starts, takes the waiting shot of 수동, or stops.
    public func press() {
        switch shutter {
        case .start: start()
        case .take: takeWaiting()
        case .stop: stop()
        case .disabled: if state == .ready { _ = friend?.mayShoot() }
        }
    }
    /// A tap on the picture. With a finger it also starts; a mouse click only takes the shots of 수동.
    public func tapPicture() { if isWaiting { takeWaiting() } else if usesTouch, !isShooting { start() } }
    /// Space, also from a presenter's remote: never stops.
    public func space() { if isWaiting { takeWaiting() } else if !isShooting { start() } }
    /// 고르기, when enough photos are there
    public func chooseNow() { if canChoose { flow?.openChoosing() } }

    private func pressFromAfar() -> HandsFreeModel.Press {
        if isWaiting { takeWaiting(); return .shot }
        guard !isShooting else { return .busy }
        start()
        return isShooting ? .started : .busy
    }
    private func takeWaiting() {
        guard isWaiting else { return }
        isWaiting = false
        waiting?.resume(); waiting = nil
    }

    /// Takes the photos that are missing. After 멈추기 it goes on where it stopped, and with all photos taken it asks before it throws them away.
    func start() {
        guard state == .ready, !isShooting, friend?.mayShoot() ?? true else { return }
        if retaking == nil, taken >= total { Task { [weak self] in await self?.flow?.retakeAll() }; return }
        let isNew = retaking == nil && taken == 0
        if isNew { flow?.shootBegins() }
        run += 1
        isShooting = true
        if isNew { device.overlay = overlay; device.startVideo() }
        updateFrames(); changed()
        let mine = run
        Task { [weak self] in if let again = self?.retaking { await self?.retake(again, mine) } else { await self?.shoot(from: self?.taken ?? 0, isNew: isNew, mine) } }
    }
    private func shoot(from first: Int, isNew: Bool, _ mine: Int) async {
        for i in first..<max(first, total) {
            show(Line("{0} / {1}", i + 1, total))
            guard await take(i, mine) else { return }
            await sleep(timer == 0 ? 0.25 : 0.7)
            guard mine == run else { return }
        }
        show(Line("다 찍었어요", wire: "촬영 끝!"))
        await sleep(0.5)
        guard mine == run else { return }
        if isNew {
            let film = await device.finishVideo()
            guard mine == run else { return }
            session.setVideo(film)
        }
        finish()
        flow?.openChoosing()
    }
    private func retake(_ i: Int, _ mine: Int) async {
        show(Line("{0}번 컷", i + 1))
        guard await take(i, mine) else { return }
        await sleep(0.5)
        guard mine == run else { return }
        finish()
        retaking = nil
        flow?.openChoosing()
    }
    private func finish() { isShooting = false; line = nil; updateFrames(); changed() }

    /// Counts and takes one photo. False when the shoot was stopped.
    private func take(_ i: Int, _ mine: Int) async -> Bool {
        guard await countDown(i), mine == run else { return false }
        pose = nil
        flashes += 1
        device.flashVideo()
        if preferences.values.countdownSound { sound.shutter() }
        do {
            var image = friend?.role == .host ? await friend?.takePhoto() : nil
            if image == nil { image = try await device.take() }
            guard mine == run, let image else { return false }
            let shot = Shot(image: image)
            if session.shots.indices.contains(i) { session.replace(i, shot) } else { session.add(shot) }
            if preferences.values.motion { session.motion.shutter(i, shot: shot.id, now: nil); missing = Motion.POST }
            if preferences.values.haptics { system.tap(.shot) }
            flow?.shotTaken(i)
            changed()
            return true
        } catch {
            guard mine == run else { return false }
            cancel()
            announcer.say(L("사진을 찍지 못했어요. 다시 눌러 주세요."))
            return false
        }
    }
    private func countDown(_ i: Int) async -> Bool {
        let mine = run
        pose = poses.card(i)
        if timer == 0 {
            isWaiting = true
            pets.cue()
            friend?.showCount("화면을 눌러 찍어요", manual: true)
            changed()
            await withCheckedContinuation { waiting = $0 }
        } else {
            for number in (1...timer).reversed() {
                count = number
                if preferences.values.countdownSound { sound.beep(last: number == 1) }
                if number == 1 { pets.cue() }
                friend?.showCount("\(number)")
                changed()
                await sleep(1)
                guard mine == run else { return false }
            }
        }
        guard mine == run else { return false }
        count = nil
        friend?.showCount("")
        changed()
        return true
    }
    private func show(_ new: Line) { line = new; friend?.showLabel(new.wire); changed() }

    /// 멈추기: the photos so far stay, `start` goes on after them.
    public func stop() { if isShooting { cancel(); announcer.say(L("촬영을 멈췄어요")) } }
    /// Stops without a word. Only a film of a whole session is kept.
    func cancel() {
        guard isShooting else { return }
        run += 1
        isShooting = false; isWaiting = false; count = nil; pose = nil; line = nil
        waiting?.resume(); waiting = nil
        if retaking == nil { device.discardVideo() }
        friend?.showCount("")
        updateFrames(); changed()
    }

    /// Guest of 같이 찍기: the film runs from the host's first number until the photos come.
    func beginFriendsVideo() { applyLook(); device.startVideo() }
    func endFriendsVideo() async { session.setVideo(await device.finishVideo()) }

    // MARK: one shot again

    func beginRetake(_ index: Int) { cancel(); retaking = index; changed() }
    /// 취소: back to 고르기 with the old photo.
    public func cancelRetake() {
        guard retaking != nil else { return }
        cancel()
        retaking = nil
        changed()
        flow?.openChoosing()
    }

    // MARK: clips and look

    /// Pictures are only made while a clip needs them.
    private func updateFrames() { device.sendsFrames = preferences.values.motion && (isShooting || missing > 0) }
    private var sharedStage: SharedStage? {
        guard let friend, let role = friend.role, friend.isConnected, let mine = friend.myCamera, let theirs = friend.friendCamera else { return nil }
        let arrangement = friend.shownArrangement
        // The friend's film and clips show both people too, as on the website.
        return SharedStage(host: role == .host ? mine : theirs, guest: role == .host ? theirs : mine, arrangement: arrangement, background: arrangement.background == .photo ? friend.stagePhoto : nil, mirror: mirrors)
    }
    private var overlay: VideoOverlay {
        if let friend, friend.role == .guest { return VideoOverlay(count: friend.count, label: friend.labelText, mark: !plans.isOpen(.nomark)) }
        return VideoOverlay(count: count.map(String.init) ?? "", label: line?.text ?? "", mark: !plans.isOpen(.nomark))
    }
    private func applyLook() {
        let look = CameraLook(mirror: mirrors, filter: filterParams(session.frame.filter))
        if look != device.look { device.look = look }
        if overlay != device.overlay { device.overlay = overlay }
    }
    /// Options are changed in 설정 and in the options sheet too, the filter in 꾸미기.
    private func watch() {
        withObservationTracking {
            applyLook()
            _ = (preferences.values, session.isFollowing)
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if !preferences.values.motion { session.motion.stop(); missing = 0 }
                updateFrames(); updateHandsFree()
                watch()
                flow?.cameraChanged()
            }
        }
    }
    private func changed() {
        let runs = state == .ready
        if runs != isAwake { isAwake = runs; system.keepAwake(runs, reason: "camera") }
        applyLook(); updateHandsFree(); flow?.cameraChanged()
    }
    private func updateHandsFree() {
        let isOpen = state == .ready && flow?.place == .camera && friend?.role != .guest
        handsFree.update(isOpen: isOpen, isReady: isOpen && !isCovered && (!isShooting || isWaiting))
    }

    /// For the phone that is the remote control.
    var status: RemoteStatus {
        var s = RemoteStatus()
        s.isShooting = isShooting; s.taken = taken; s.total = total; s.count = count ?? 0; s.isWaiting = isWaiting; s.timer = timer; s.retake = retaking
        s.label = shownLine.wire; s.canStart = shutter == .start; s.isLedByFriend = friend?.role == .guest
        return s
    }
}
