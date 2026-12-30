import Foundation
import MomentEngine
import MomentServices
import Observation

/// The way through a shoot: home → camera → 고르기 → 꾸미기 → 완성. It owns the models of the first three screens and is `ShootingPart` for the app.
///
/// The app makes it with `ShootModel.maker`; views get it from `app.shooting as? ShootModel` and show the screen for `place`.
@MainActor @Observable public final class ShootModel {
    public typealias Place = EventModeModel.Place
    public private(set) var place = Place.start
    /// 꾸미기 or 완성, for keys and undo. The one that opens sets it.
    public var work: (any WorkModel)?
    /// 꾸미기 and 완성 keep it up to date, for the page colours.
    public var finishedStrip: (any CanvasImage)?

    public let session: ShootSession
    public let home: HomeModel, camera: CameraModel, pick: PickModel, poses: PoseModel, pets: PetModel
    private let announcer: any Announcer, recovery: RecoveryModel, images: any ImageTools

    /// The other parts, asked only when they are needed: they need this model themselves.
    @ObservationIgnored var friend: () -> DuoModel? = { nil }
    @ObservationIgnored var remote: () -> RemoteHostModel? = { nil }
    @ObservationIgnored var event: () -> EventModeModel? = { nil }
    /// This phone, when it is a guest of someone else's event.
    @ObservationIgnored var guest: () -> GuestModel? = { nil }
    /// A new shoot has begun: its first finished photo is a new one for the gallery.
    @ObservationIgnored var begins: () -> Void = {}
    @ObservationIgnored private lazy var booth = ShootBooth(self)
    /// 다시 찍기 was pressed in 꾸미기, so the camera leads back there and not to 고르기.
    private var returnsToEditor = false
    /// The shot that was taken last, for "마지막 컷 다시" of the remote control.
    private var lastShot: Int?

    /// `usesTouch`: iPhone and iPad.
    public init(session: ShootSession, preferences: Preferences, store: any KeyValueStore, saved: FrameStore, frames: @escaping () -> FramesModel, plans: any PlanGate, announcer: any Announcer,
                images: any ImageTools, recovery: RecoveryModel, system: any SystemDevice, sound: any SoundDevice, camera: any CameraDevice, hand: any HandDevice, voice: any VoiceDevice,
                usesTouch: Bool, now: @escaping () -> Date = Date.init, sleep: @escaping EventSleep = eventSleep) {
        self.session = session; self.announcer = announcer; self.recovery = recovery; self.images = images
        home = HomeModel(session: session, preferences: preferences, saved: saved, frames: frames, plans: plans)
        poses = PoseModel(preferences: preferences, session: session, store: store)
        pets = PetModel(preferences: preferences, session: session, store: store, device: sound, frames: saved, announcer: announcer)
        pick = PickModel(session: session, announcer: announcer)
        let handsFree = HandsFreeModel(preferences: preferences, hand: hand, voice: voice, announcer: announcer, now: now, sleep: sleep)
        self.camera = CameraModel(session: session, preferences: preferences, device: camera, handsFree: handsFree, poses: poses, pets: pets, plans: plans, announcer: announcer,
                                  sound: sound, system: system, usesTouch: usesTouch, sleep: sleep)
        self.camera.flow = self; pick.flow = self
        // Pictures of every edition's frame must survive cleaning up 내 프레임, not only those of the frame that is open.
        let memory = session.memory
        saved.picturesInUse = { [weak session] in memory.pictures.union(session?.frame.pictureIDs ?? []) }
    }
    /// For `Makers.shooting`. The three devices are only used by the camera.
    public static func maker(camera: any CameraDevice, hand: any HandDevice, voice: any VoiceDevice, usesTouch: Bool, sleep: @escaping EventSleep = eventSleep) -> (AppModel) -> any ShootingPart {
        { app in
            let session = ShootSession(memory: FrameMemory(store: app.devices.store), preferences: app.preferences, images: app.devices.images)
            let model = ShootModel(session: session, preferences: app.preferences, store: app.devices.store, saved: app.frameStore, frames: { [unowned app] in app.frames }, plans: app.account.plans,
                                   announcer: app.announcements, images: app.devices.images, recovery: app.recovery, system: app.devices.system, sound: app.devices.sound, camera: camera, hand: hand,
                                   voice: voice, usesTouch: usesTouch, sleep: sleep)
            model.friend = { [unowned app] in app.duo }
            model.remote = { [unowned app] in app.remoteHost }
            model.event = { [unowned app] in app.eventMode }
            model.guest = { [unowned app] in app.guest.isGuest ? app.guest : nil }
            model.begins = { [unowned app] in app.keeper.startSession() }
            return model
        }
    }

    private func move(to new: Place) {
        // A friend goes on seeing this camera while photos are chosen.
        if new != .camera, new != place { if friend()?.role == nil { camera.close() } else { camera.cancel() } }
        returnsToEditor = false
        if new != .edit, new != .finish { work = nil; finishedStrip = nil }
        let old = place
        place = new
        remote()?.cameraChanged()
        // A new frame of the host waits until the guest is back at the start.
        if old == .start, new != .start { guest()?.roundStarted() } else if old != .start, new == .start { guest()?.roundEnded() }
    }

    // MARK: forward

    /// 촬영 시작 (Enter): opens the camera with the frame on the screen. A locked frame shows the plans first.
    public func start() async {
        guard place == .start, await home.confirmFrame(), place == .start else { return }
        move(to: .camera)
        await camera.open()
    }
    /// A new shoot has begun with its first countdown: only now the old one is over.
    func shootBegins() { lastShot = nil; session.reset(); recovery.clear(); begins() }
    func shotTaken(_ index: Int) {
        lastShot = index
        recovery.shotTaken(index, session.shots[index].image, session: session.saved, background: session.background == nil ? nil : session.backgroundData)
        friend()?.tookShot(index); remote()?.tookShot(index); event()?.touched()
    }
    func cameraChanged() { remote()?.cameraChanged() }

    /// 고르기
    public func openChoosing() {
        guard !session.shots.isEmpty else { return }
        // The photo that was taken again belongs to a strip that is being decorated.
        if place == .camera, returnsToEditor, session.isComplete { return openEditor() }
        move(to: .choose)
        recovery.save(session.saved)
        friend()?.choosingOpened(session.shots.map(\.image))
    }
    /// 꾸미기
    public func openEditor() {
        guard session.isComplete else { return place == .choose ? () : openChoosing() }
        move(to: .edit)
        recovery.save(session.saved)
    }
    /// 완료 in the editor
    public func openFinish() { guard session.isComplete else { return }; move(to: .finish); recovery.save(session.saved) }

    // MARK: back

    /// From 고르기 to the camera: the photos stay, and only missing ones are taken.
    public func backToCamera() async { move(to: .camera); await camera.open() }
    /// 이 컷만 다시: only this photo, in its old place. The camera is always opened anew.
    public func retake(_ index: Int) async {
        guard session.shots.indices.contains(index) else { return }
        let fromEditor = place == .edit
        move(to: .camera)
        returnsToEditor = fromEditor
        camera.beginRetake(index)
        await camera.open()
    }
    /// 전부 다시 찍기: frame and stickers stay.
    public func retakeAll() async {
        guard await announcer.ask(Question(L("전부 다시 찍을까요?"), message: L("찍은 사진이 모두 지워져요."), action: L("다시 찍기"))) else { return }
        camera.cancel()
        shootBegins()
        move(to: .camera)
        await camera.open()
    }
    // Leaving for the home screen is `AppModel.goHome`: it asks, and ends what else is connected.

    /// 함께 › 포즈 미션: turns it on; the app then shows 촬영.
    public func startMissions() {
        poses.help = .mission
        announcer.say(L("포즈 미션을 켰어요. 촬영을 시작해 보세요"))
    }
}

// MARK: - for the app

extension ShootModel: ShootingPart {
    public var isShooting: Bool { camera.isShooting }
    public var shotCount: Int { session.shots.count }
    public var isComplete: Bool { session.isComplete }
    public var edition: String { session.edition }
    public var frame: FrameConfig { session.frame }
    public var framePhoto: (any CanvasImage)? { session.background }
    public var framePhotoData: Data? { session.backgroundData }
    public var hasStickers: Bool { !session.stickers.isEmpty }
    public var duoBooth: any DuoBooth { booth }
    public var remoteBooth: any RemoteBooth { self }

    public func use(_ frame: FrameConfig, photo: (any CanvasImage)?) {
        session.use(frame)
        if photo != nil || frame.bg == "image" { session.setBackground(photo) }
    }
    public func startOver(_ frame: EventStageFrame?) {
        camera.cancel()
        session.reset(); session.stickers = []; lastShot = nil
        if let frame {
            if session.edition != frame.edition { session.open(frame.edition) }
            var new = frame.cfg ?? cfgFromPreset(MomentEngine.edition(frame.edition).first, frame.edition)
            new.edition = frame.edition
            use(new, photo: frame.background.flatMap(images.decode))
        }
        move(to: .start)
    }
    /// False also while photos of another shoot are not finished: they would be lost without a question.
    public func decorate(_ pictures: [any CanvasImage], frame: FrameConfig) -> Bool {
        guard pictures.count == photoCount(frame.layout), !isShooting, session.shots.isEmpty || place == .finish else { return false }
        shootBegins()
        session.use(frame)
        session.fill(pictures)
        keepShots(session.shots.indices)
        openEditor()
        return true
    }
    public func resume(_ kept: RecoveryModel.Resumed) {
        // `CameraModel.start` goes on by itself after the photos that are here.
        recovery.stopContinuing()
        session.restore(kept)
        lastShot = session.shots.count - 1
        if kept.missing > 0 { openCamera(demo: false) } else { move(to: .choose) }
    }
    public func openCamera(demo: Bool) {
        move(to: .camera)
        Task { if demo { await camera.openDemo() } else { await camera.open() } }
    }
    public func left(keepsCamera: Bool) { if keepsCamera { camera.cancel() } else { camera.leave() } }
    public func returned() {
        // The number of photos can have been changed in 프레임.
        if place == .edit || place == .finish, !session.isComplete { openChoosing() }
        if place == .camera { Task { await camera.comeBack() } }
    }
    public func keepForLater() { if !session.shots.isEmpty { recovery.save(session.saved) } }

    public func perform(_ command: KeyCommand) {
        switch (command, place) {
        case (.shoot, .camera): camera.space()
        case (.stop, .camera): camera.stop()
        case (.next, .start): Task { await start() }
        case (.next, .choose): pick.goOn()
        case (.previous, .start): Task { await home.move(-1) }
        case (.following, .start): Task { await home.move(1) }
        default: work?.perform(command)
        }
    }
    public var hasSelection: Bool { work?.hasSelection ?? false }
    public var canUndo: Bool { work?.canUndo ?? false }
    public var canRedo: Bool { work?.canRedo ?? false }

    private func keepShots(_ indices: some Sequence<Int>) {
        for i in indices { recovery.shotTaken(i, session.shots[i].image, session: session.saved, background: session.background == nil ? nil : session.backgroundData) }
    }
}

// MARK: - 같이 찍기

/// The camera screen as `DuoModel` needs it. A class of its own, because its `camera` is a picture, not the model.
@MainActor final class ShootBooth: DuoBooth {
    private unowned let shoot: ShootModel
    private var session: ShootSession { shoot.session }
    init(_ shoot: ShootModel) { self.shoot = shoot }

    var camera: (any VideoFeed)? { shoot.camera.state == .ready ? shoot.camera.device.feed : nil }
    func openCamera() async -> (any VideoFeed)? { await shoot.showCamera(); return camera }
    var settings: DuoSettings { DuoSettings(edition: session.edition, frame: session.frame, timer: shoot.camera.timer, mirror: shoot.camera.mirrors) }
    var isShooting: Bool { shoot.camera.isShooting }
    var backgroundPhoto: (any CanvasImage)? { session.background }
    func follow(_ settings: DuoSettings) { session.follow(settings) }
    func followBackground(_ photo: any CanvasImage) { session.followBackground(photo) }
    func stopFollowing() { session.stopFollowing() }
    func beginFriendsSession() { shoot.friendBegins() }
    func receive(_ shots: [Int: any CanvasImage], all: Bool) { shoot.receive(shots, all: all) }
    func cancelShooting() { shoot.cancelShooting() }
}

extension ShootModel {
    fileprivate func showCamera() async { if place != .camera { move(to: .camera) }; await camera.open() }
    fileprivate func friendBegins() {
        shootBegins()
        if place != .camera { move(to: .camera) }
        camera.beginFriendsVideo()
    }
    fileprivate func receive(_ shots: [Int: any CanvasImage], all: Bool) {
        session.receive(shots, all: all)
        keepShots(shots.keys.sorted().filter(session.shots.indices.contains))
        guard all else { return }
        Task {
            await camera.endFriendsVideo()
            if place != .edit, place != .finish { openChoosing() }
        }
    }
    /// Both sides lost each other in the middle: half of the photos would miss one person.
    fileprivate func cancelShooting() { camera.cancel(); session.reset(); recovery.clear(); lastShot = nil }
}

// MARK: - 폰을 리모컨으로

extension ShootModel: RemoteBooth {
    public var status: RemoteStatus {
        var s = camera.status
        s.screen = switch place { case .camera: .cam; case .choose: .select; case .edit, .finish: .edit; case .start: .other }
        s.canRetake = !camera.isShooting && !session.shots.isEmpty && (place == .camera || place == .choose)
        s.canStart = s.canStart && place == .camera
        return s
    }
    public func press() { camera.space() }
    public func stop() { camera.cancel() }
    public func setTimer(_ seconds: Int) { camera.choose(timer: seconds) }
    public func retakeLast() {
        guard status.canRetake else { return }
        let index = lastShot.flatMap { session.shots.indices.contains($0) ? $0 : nil } ?? session.shots.count - 1
        Task { await retake(index); camera.start() }
    }
}
