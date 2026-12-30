import Foundation
import MomentEngine
import MomentServices
import Observation

/// The whole app: makes every service and model once, connects them, and knows what is on the screen.
///
/// Views take it from the environment and hand its models on. A model is made when something first asks for it.
@MainActor @Observable public final class AppModel {
    // MARK: What is on the screen

    public private(set) var section = AppSection.shoot
    /// Pages of the sections, for `NavigationStack(path:)`. Settings has its own: `settings.page`.
    private var pages: [AppSection: [AppPage]] = [:]
    public private(set) var sheet: AppSheet?
    public private(set) var cover: AppCover?
    /// Grows when the tab of the section in front is tapped at its first page: that page scrolls to the top.
    public private(set) var scrollsToTop = 0
    public private(set) var isOnline: Bool
    /// The cursor stands in a text field; the views set it (`@FocusState`).
    public var isTyping = false
    /// A link that came while photos were being taken. It opens when the last one is done.
    public private(set) var waitingLink: String?

    // MARK: Services and shared things

    @ObservationIgnored public let devices: Devices
    @ObservationIgnored public let announcements: Announcements
    @ObservationIgnored public let preferences: Preferences
    @ObservationIgnored public let session: AuthSession
    @ObservationIgnored public let api: APIClient
    @ObservationIgnored public let outbox: Outbox
    @ObservationIgnored public let library: Library
    @ObservationIgnored public let albumStore: AlbumStore
    @ObservationIgnored public let events: EventStore
    @ObservationIgnored public let frameStore: FrameStore
    @ObservationIgnored public let onlineAlbums: OnlineAlbumService
    @ObservationIgnored public let rooms: RoomService
    @ObservationIgnored public let relayService: RelayService
    @ObservationIgnored public let giftService: GiftService
    @ObservationIgnored public let messageService: MessageService
    @ObservationIgnored private let makers: Makers
    @ObservationIgnored private let clock: TogetherClock

    // MARK: Models

    @ObservationIgnored public private(set) lazy var account = AccountParts(
        api: api, store: devices.store, secrets: devices.secrets, appStore: devices.appStore, loginPage: devices.loginPage, system: devices.system, images: devices.images, announcer: announcements,
        language: preferences.language, platform: devices.platform)
    @ObservationIgnored public private(set) lazy var settings = SettingsModel(
        preferences: preferences, account: account, storage: storage, system: devices.system, announcer: announcements, version: devices.version, canVibrate: devices.canVibrate)
    @ObservationIgnored public private(set) lazy var header = HeaderModel(account: account, event: eventMode)
    @ObservationIgnored public private(set) lazy var ambience = AmbienceModel(device: devices.music, preferences: preferences)

    @ObservationIgnored public private(set) lazy var shooting: any ShootingPart = makers.shooting(self)
    /// 날짜·날씨 도장: 설정 › 사진과 저장 and 꾸미기 › 글자
    @ObservationIgnored public private(set) lazy var stamp: StampModel = makers.stamp(self)
    @ObservationIgnored public private(set) lazy var recovery = RecoveryModel(files: devices.files, events: events, tools: devices.images, announcer: announcements)

    @ObservationIgnored public private(set) lazy var keeper = GalleryKeeper(library: library, images: devices.images, announcer: announcements, isEvent: { self.events.mode.on })
    @ObservationIgnored public private(set) lazy var saver = PhotoSaver(photos: devices.photos, system: devices.system, announcer: announcements)
    @ObservationIgnored public private(set) lazy var gallery = GalleryModel(library: library, albums: albumStore, sharing: devices.sharing, saver: saver, outbox: outbox, announcer: announcements)
    @ObservationIgnored public private(set) lazy var albums = AlbumsModel(library: library, store: albumStore, plan: account.plans, announcer: announcements)
    @ObservationIgnored public private(set) lazy var capsules = CapsulesModel(
        store: CapsuleStore(files: devices.files), library: library, keeper: keeper, images: devices.images, drawing: devices.keepsakeDrawing, device: devices.reminders,
        sharing: devices.sharing, system: devices.system, saver: saver, outbox: outbox, announcer: announcements, isEvent: { self.events.mode.on }, clock: clock.now, useFrame: { self.use($0) })
    /// 사진 속 메시지. It outlives the photo it was made for, so there is one for the app.
    @ObservationIgnored public private(set) lazy var maker = MessageMakerModel(
        messages: messageService, recorder: devices.recorder, player: devices.player, sharing: devices.sharing, system: devices.system, images: devices.images, store: devices.store, files: devices.files,
        announcer: announcements, isEvent: { self.events.mode.on })
    @ObservationIgnored public private(set) lazy var gifts = GiftsModel(gifts: giftService, messages: messageService, capsules: capsules, maker: maker, sharing: devices.sharing, system: devices.system, announcer: announcements)

    @ObservationIgnored public private(set) lazy var frames = FramesModel(
        store: frameStore, memory: marketMemory, values: devices.store, drawing: devices.frameDrawing, images: devices.images,
        live: LiveFrame(config: { self.shooting.frame }, use: { self.shooting.use($0, photo: $0.bg == "image" ? self.shooting.framePhoto : nil) }, hasStickers: { self.shooting.hasStickers }),
        places: FramePlaces(bought: { self.account.plans.framesBought }, buy: { _ = await self.account.plans.requireFramePlace() }, price: { self.account.plans.framePrice ?? "" }),
        sharing: devices.sharing, system: devices.system, outbox: outbox, plan: account.plans, talk: announcements)
    @ObservationIgnored private lazy var marketMemory = MarketMemory(values: devices.store)
    @ObservationIgnored public private(set) lazy var market = MarketModel(
        service: MarketService(api: api), memory: marketMemory, frames: frames,
        account: MarketAccount(isSignedIn: { self.account.account.isSignedIn }, signIn: { await self.account.account.requireLogin(reason: $0) }, balance: { self.account.moments.state.value?.balance },
                               refreshBalance: { await self.account.moments.load() }, openWallet: { self.show(.setting(.account)) }), talk: announcements)
    @ObservationIgnored public private(set) lazy var sales = SalesModel(market: market)
    @ObservationIgnored public private(set) lazy var ownedFrames = OwnedFramesModel(market: market)

    @ObservationIgnored private lazy var eventBridge = EventBridge(self)
    @ObservationIgnored public private(set) lazy var uploader = EventUploader(store: events, service: onlineAlbums, tools: devices.images, announcer: announcements, isSignedIn: { self.account.account.isSignedIn })
    /// The finish screen sets `collector.strip` and calls it.
    @ObservationIgnored public private(set) lazy var collector = EventCollector(store: events, uploader: uploader, tools: devices.images, announcer: announcements)
    @ObservationIgnored public private(set) lazy var eventMode = EventModeModel(
        store: events, plans: account.plans, announcer: announcements, kiosk: devices.kiosk, system: devices.system, stage: eventBridge, collector: collector, recovery: recovery,
        isSignedIn: { self.account.account.isSignedIn }, signIn: { await self.account.account.requireLogin() })
    @ObservationIgnored public private(set) lazy var eventKit = EventKitModel(
        store: events, service: onlineAlbums, shelf: ShelfBridge(frameStore, sanitize: devices.frameDrawing.sanitize), drawing: devices.eventDrawing, tools: devices.images, plans: account.plans,
        announcer: announcements, stage: eventBridge, mode: eventMode, isSignedIn: { self.account.account.isSignedIn })
    @ObservationIgnored public private(set) lazy var eventAlbums = EventHubModel(store: events)
    @ObservationIgnored public private(set) lazy var stripPrint = StripPrintModel(printer: devices.printer, store: events, announcer: announcements)

    @ObservationIgnored private lazy var togetherBridge = TogetherBridge(self)
    @ObservationIgnored public private(set) lazy var together = TogetherModel(plans: account.plans, guests: guestsHost, isEventMode: { self.events.mode.on })
    @ObservationIgnored public private(set) lazy var duo = DuoModel(
        rooms: rooms, network: devices.network, plans: account.plans, announcer: announcements, images: devices.images, system: devices.system, sound: devices.sound, booth: shooting.duoBooth,
        painter: devices.duoPainter, store: devices.store, clock: clock)
    @ObservationIgnored public private(set) lazy var relays = RelayModel(service: relayService, plans: account.plans, images: devices.images, exits: togetherBridge, store: devices.store, drawing: devices.relayDrawing, clock: clock)
    @ObservationIgnored public private(set) lazy var passAround = PassAroundModel(announcer: announcements, saver: saver, outbox: outbox, sound: devices.sound, images: devices.images, exits: togetherBridge, camera: devices.cutCamera, drawing: devices.relayDrawing, clock: clock)
    @ObservationIgnored public private(set) lazy var remoteHost = RemoteHostModel(rooms: rooms, network: devices.network, plans: account.plans, announcer: announcements, system: devices.system, booth: shooting.remoteBooth, clock: clock)
    @ObservationIgnored private lazy var remote = RemoteModel(rooms: rooms, network: devices.network, plans: account.plans, announcer: announcements, system: devices.system, clock: clock)
    @ObservationIgnored public private(set) lazy var guestsHost = GuestsHostModel(
        rooms: rooms, network: devices.network, plans: account.plans, announcer: announcements, system: devices.system, saver: saver, images: devices.images, exits: togetherBridge, files: devices.files,
        addToEvent: { data, _ in self.collector.guestPhoto(data, edition: self.shooting.edition); return true }, clock: clock)
    /// This phone is a guest of someone else's event.
    @ObservationIgnored public private(set) lazy var guest = GuestModel(rooms: rooms, network: devices.network, announcer: announcements, images: devices.images, use: { self.shooting.use($0, photo: $1) }, clock: clock)

    public init(devices: Devices, makers: Makers, clock: TogetherClock = .real, announcements: Announcements? = nil) {
        self.devices = devices; self.makers = makers; self.clock = clock
        self.announcements = announcements ?? Announcements()
        preferences = Preferences(store: devices.store, deviceLanguages: devices.deviceLanguages)
        session = AuthSession(transport: devices.transport, secrets: devices.secrets)
        api = APIClient(transport: devices.transport, session: session)
        outbox = Outbox(files: devices.files); library = Library(files: devices.files); albumStore = AlbumStore(store: devices.store, library: library)
        events = EventStore(store: devices.store, secrets: devices.secrets, files: devices.files); frameStore = FrameStore(files: devices.files, values: devices.store)
        onlineAlbums = OnlineAlbumService(api: api); rooms = RoomService(api: api, clock: clock); relayService = RelayService(api: api)
        giftService = GiftService(api: api); messageService = MessageService(api: api)
        isOnline = devices.connection.isOnline
        connect()
    }
    /// The app with stand-ins and sample content.
    public static var preview: AppModel { AppModel(devices: .preview, makers: .preview) }

    // MARK: Connecting the parts

    private func connect() {
        account.isBusy = { self.isBusy }
        account.onPersonChange = { user in
            self.gallery.userChanged(user)
            self.gifts.userChanged()
            Task { await self.market.accountChanged(); await self.uploader.resume() }
        }
        account.account.keepPhotos = {
            self.gallery.accountDeleted($0)
            // The server has deleted the online albums together with the account.
            self.events.forgetOnlineAlbums()
        }
        account.plans.usedFramePlaces = { self.frameStore.paidFrames.count }
        frameStore.picturesInUse = { Set(self.shooting.frame.overlay.map { Array($0.pictures.values) } ?? []) }
        // The engine draws from any thread, so it gets the files and the decoder, not the models.
        let pictures = FramePictures(files: devices.files, images: devices.images)
        Engine.picture = { pictures.picture($0) }
        devices.connection.onChange = { self.connectionChanged() }

        watch({ self.look }) { look in
            self.ambience.show(look.page, frame: look.frame, edition: look.edition, photo: self.shooting.framePhoto, strip: self.shooting.finishedStrip, isHome: look.isHome)
        }
        watch({ self.shooting.frame }) { _ in self.guestsHost.frameChanged() }
        watch({ self.shooting.place }) { self.eventMode.moved(to: $0) }
        watch({ self.shooting.isShooting ? nil : self.waitingLink }) { if let link = $0 { self.waitingLink = nil; Task { await self.open(link) } } }
        watch({ self.preferences.values.music }) { _ in self.ambience.update() }
        watch({ [.starting, .recording].contains(self.maker.step) }) { self.ambience.quiet(.recording, $0) }
        watch({ self.maker.playback.isPlaying }) { self.ambience.quiet(.playback, $0) }
        watch({ self.frames.studio }) { if let request = $0 { self.cover = .studio(self.makers.studio(self, request)) } }
        watch({ self.received }) { self.keep($0) }
        // The friend is connected or gone: the window with the code has done its work.
        watch({ self.duo.isConnected }) { if $0, self.sheet == .duo { self.sheet = nil } }
        watch({ self.isGuestPage }) { self.ambience.quiet(.guestPage, $0) }
    }
    /// Calls `change` now and after every change of `value`.
    private func watch<Value: Equatable>(_ value: @escaping () -> Value, _ change: @escaping (Value) -> Void) {
        var last: Value?
        func look() {
            let new = withObservationTracking(value) { Task { @MainActor in look() } }
            if new != last { last = new; change(new) }
        }
        look()
    }
    private struct Look: Equatable { var page: AmbienceModel.Page, frame: FrameConfig, edition: String, isHome: Bool, photo: ObjectIdentifier?, strip: ObjectIdentifier? }
    private var look: Look {
        let page: AmbienceModel.Page = switch section {
        case .shoot: shooting.place == .edit || shooting.place == .finish ? .strip : .frame
        case .frame: .frame
        default: .plain
        }
        return Look(page: page, frame: shooting.frame, edition: shooting.edition, isHome: section == .shoot && shooting.place == .start && cover == nil,
                    photo: shooting.framePhoto.map { ObjectIdentifier($0) }, strip: shooting.finishedStrip.map { ObjectIdentifier($0) })
    }
    private var storage: LocalStorage {
        LocalStorage(photoCount: { self.library.all.count }, bytes: { self.library.bytes + self.frameStore.size }, frameCount: { self.frameStore.frames.count },
                     boughtFrames: { self.frames.paidNames }, clearGallery: { try self.gallery.clear() }, clearFrames: { try self.frameStore.delete(Set(self.frameStore.frames.map(\.id))) },
                     frameBytes: { self.frameStore.size })
    }
    /// The frame of an opened time capsule, with its own pictures: they get new ids here, because the old ones may belong to deleted frames.
    private func use(_ kept: CapsulesModel.Frame) {
        var frame = kept.frame
        for (shape, id) in frame.overlay?.pictures ?? [:] {
            frame.overlay?.pictures[shape] = kept.pictures[id].flatMap(PictureURL.init(bytes:)).flatMap { try? frameStore.addPicture($0) }
        }
        frame.edition = kept.edition
        shooting.use(devices.frameDrawing.sanitize(frame), photo: kept.pictures[Self.backgroundPicture].flatMap(devices.images.decode))
        showHome()
    }
    /// Key in `FinishedPhoto.pictures` for the own photo behind a frame (`frame.bg == "image"`).
    public static let backgroundPicture = "background"

    // MARK: Received photos

    private var received: Int { if case .receive(let model) = cover { model.files.count } else { 0 } }
    @ObservationIgnored fileprivate var keptCount = 0
    /// Photos that came by QR also go into the gallery of the app, as its empty page promises. Films and moving pictures stay on the page.
    private func keep(_ count: Int) {
        guard case .receive(let model) = cover, count > keptCount else { return }
        for file in model.files[keptCount...] where model.kind(file) == .photo { keeper.keep(received: file.data, type: file.type) }
        keptCount = count
    }
}

// MARK: - Start, front and back

extension AppModel {
    /// Once at the start, before the first screen shows. `link`: the address that opened the app. Asks for no permission.
    public func start(openedBy link: String? = nil) async {
        outbox.empty()
        saver.refresh()
        eventMode.resumeAfterLaunch()
        recovery.check(openedByLink: link != nil, isBusy: shooting.isShooting || shooting.shotCount > 0)
        capsules.refresh()
        if let link { await open(link) }
        await capsules.scheduleReminders()
    }
    /// Everything that goes on while the app is open; the root view runs it in its `.task`.
    public func run() async {
        async let account: Void = account.start()
        async let event: Void = eventMode.run()
        async let uploads: Void = uploader.resume()
        async let capsules: Void = lookForCapsules()
        _ = await (account, event, uploads, capsules)
    }
    /// A time capsule can open at midnight while the app stays on.
    private func lookForCapsules() async {
        while !Task.isCancelled {
            capsules.refresh()
            do { try await clock.sleep(600) } catch { return }
        }
    }
    /// The app left the screen (`scenePhase` `.background`). Give it a background task until this returns.
    public func wentToBack() async {
        ambience.quiet(.background, true)
        shooting.left(keepsCamera: false)
        if shooting.shotCount > 0 { shooting.keepForLater() }
        keeper.flush()
        if case .remote(let model) = cover { model.appWentBack() }
        await recovery.written(); await collector.written()
    }
    public func cameToFront() async {
        ambience.quiet(.background, false)
        saver.refresh(); capsules.refresh()
        if section == .shoot { shooting.returned() }
        reconnect()
        await account.returned()
    }
    /// ⌘Q or closing the window on the Mac. True: it may close.
    public func mayQuit() async -> Bool {
        if eventMode.isOn { return await eventMode.askToQuit() }
        if case .studio(let work) = cover, !(await work.mayClose()) { return false }
        guard shooting.shotCount > 0 else { return true }
        let quits = await announcements.ask(Question(L("찍은 사진이 남아 있어요"), message: L("지금 닫아도 3시간 안에 다시 열면 이어서 할 수 있어요."), action: L("닫기"), destructive: false))
        if quits { shooting.keepForLater(); await recovery.written() }
        return quits
    }

    private func connectionChanged() {
        guard isOnline != devices.connection.isOnline else { return }
        isOnline = devices.connection.isOnline
        guard isOnline else { return }
        reconnect()
        Task { await account.returned(); await uploader.resume() }
    }
    private func reconnect() {
        duo.appIsBack(); remoteHost.appIsBack(); guestsHost.appIsBack()
        if case .remote(let model) = cover { model.appIsBack() }
    }
    /// Said by functions that need the server. Shooting, decorating, saving, gallery and own frames work without a network.
    public var offlineNote: String? { isOnline ? nil : L("인터넷에 연결되어 있지 않아요. 촬영, 꾸미기와 저장은 그대로 할 수 있어요.") }
}

// MARK: - Moving around

extension AppModel {
    /// This phone is a guest: it sees one page, without tabs, login and music.
    public var isGuestPage: Bool {
        switch cover {
        case .receive, .remote, .gift, .message, .sharedAlbum: true
        case .relay(let model): !model.isHost
        case .capsule, .studio, nil: guest.isGuest
        }
    }
    public var showsTabs: Bool {
        guard !eventMode.isOn, !guest.isGuest, cover == nil else { return false }
        return section != .shoot || shooting.place != .camera && shooting.place != .edit && duo.role == nil
    }
    /// Not the moment for a window that nobody asked for (소식 받기, 생일 선물).
    var isBusy: Bool { section == .shoot && shooting.place != .start || cover != nil || sheet != nil || eventMode.isOn || guest.isGuest || recovery.offer != nil }
    /// The window that shows now.
    public var prompt: AppPrompt? {
        if eventMode.pinPrompt != nil { return .eventPin }
        if account.account.showsLogin { return .login }
        if account.account.deletion != nil { return .accountDeletion }
        if account.plans.asking != nil { return .plans }
        if eventMode.setup != nil { return .eventSetup }
        if recovery.offer != nil { return .recovery }
        if account.news.isAsking { return .news }
        return nil
    }

    /// A tab or an entry of the sidebar. The section in front goes back to its first page, or scrolls to the top.
    public func select(_ new: AppSection) {
        guard !eventMode.isOn, !shooting.isShooting, !guest.isGuest else { return }
        if new == section { if path(new).isEmpty { scrollsToTop += 1 } else { setPath([], of: new) }; return }
        go(to: new)
    }
    private func go(to new: AppSection) {
        guard new != section else { return }
        // With a friend connected the camera stays on, so that the friend keeps seeing something.
        if section == .shoot { shooting.left(keepsCamera: duo.role != nil) }
        section = new
        if new == .shoot { shooting.returned() }
        if new == .gallery { saver.refresh(); capsules.refresh() }
    }
    public func path(_ section: AppSection) -> [AppPage] { section == .settings ? settings.isBesideList ? [] : settings.page.map { [.setting($0)] } ?? [] : pages[section] ?? [] }
    /// For `NavigationStack(path:)`: swiping back takes pages away.
    public func setPath(_ path: [AppPage], of section: AppSection) {
        guard section == .settings else { pages[section] = path; return }
        if case .setting(let page)? = path.last { settings.page = page } else if !settings.isBesideList { settings.page = nil }
    }
    /// Opens a page in its section.
    public func show(_ page: AppPage) {
        guard !eventMode.isOn else { return eventMode.blockedBack() }
        guard !shooting.isShooting else { return }
        sheet = nil
        go(to: page.section)
        if page.section == .settings { return setPath([page], of: .settings) }
        if path(page.section).last != page { pages[page.section, default: []].append(page) }
    }
    public func back() { setPath(path(section).dropLast(), of: section) }
    /// A page of 함께 or 갤러리 that has a model of its own for each thing.
    public func album(_ id: String) -> AlbumBookModel { AlbumBookModel(id, albums: albums, sharing: devices.sharing, images: devices.images, drawing: devices.keepsakeDrawing, outbox: outbox) }
    public func eventAlbum(_ id: String) -> EventAlbumModel { EventAlbumModel(event: id, store: events, uploader: uploader, collector: collector, announcer: announcements, sharing: devices.sharing, system: devices.system) }
    public func onlineAlbum(_ id: String) -> OnlineAlbumModel {
        OnlineAlbumModel(event: id, store: events, service: onlineAlbums, uploader: uploader, plans: account.plans, announcer: announcements, system: devices.system,
                         isSignedIn: { self.account.account.isSignedIn }, signIn: { await self.account.account.requireLogin() })
    }
    /// The models of 꾸미기 and 완성 for the photos in work.
    public func editModel() -> any WorkModel { makers.edit(self) }
    public func finishModel() -> any WorkModel { makers.finish(self) }

    public func open(_ new: AppSheet) { if !eventMode.isOn { sheet = new } }
    /// The sheet was closed by its button or a swipe.
    public func closeSheet() { if sheet == .duo { duo.cancelJoin() }; sheet = nil }

    /// Shows 촬영 as it is, from wherever the person was.
    func showHome() { sheet = nil; leaveCover(); go(to: .shoot) }

    /// The logo, "처음으로" and every other way to the first screen. Asks only when photos would be lost.
    public func goHome() async {
        if eventMode.isOn { return await eventMode.askToGoHome() }
        guard await mayLoseShots() else { return }
        startOver()
        showHome()
    }
    private func startOver() {
        guest.leave(); duo.leave(); recovery.clear(); keeper.startSession()
        shooting.startOver(nil)
    }
    private func mayLoseShots() async -> Bool {
        guard shooting.shotCount > 0 else { return true }
        return await announcements.ask(Question(L("찍은 사진이 사라져요. 처음으로 갈까요?"), action: L("처음으로")))
    }

    /// The round button: login, or the account page.
    public func tapAccount() {
        guard !eventMode.isOn else { return }
        if account.account.isSignedIn { show(.setting(.account)) } else { account.account.openLogin() }
    }
    public func tapPlan() { show(.setting(.plan)) }
    /// "행사 모드" in the toolbar: off, after the PIN.
    public func tapEventBadge() async { await eventMode.askToTurnOff() }

    /// The note about an opened time capsule: the capsule itself, or the list when there are several.
    public func openCapsuleNote() { if capsules.open.count > 1 { show(.gifts) } else if let one = capsules.open.first { open(capsule: one.id) } }
    /// 이어서 하기
    public func resumeShoot() {
        guard let kept = recovery.resume(plan: { (shotCount($0), photoCount($0)) }) else { return }
        shooting.resume(kept)
        showHome()
    }

    // MARK: 함께

    /// A card in 함께. Each asks for the plan it needs; when that is not bought, nothing opens.
    public func open(_ card: TogetherCard) async {
        guard !eventMode.isOn else { return }
        switch card {
        case .duo:
            // The sheet shows the code, and also where to enter a friend's.
            await duo.create()
            if duo.role == .host { sheet = .duo; go(to: .shoot) }
        case .relay: if await relays.open() { show(.newRelay) }
        case .remote: if await remote.open() { enter(.remote(remote)) }
        case .guests: if await guestsHost.open() { show(.guests) }
        }
    }
    /// 링크 만들기 in 릴레이 네컷: the page of the new relay opens with its link.
    public func createRelay() async { if let id = await relays.create() { open(relay: id, isNew: true) } }
    public func open(relay id: String, isNew: Bool = false) {
        enter(.relay(RelayPageModel(id: id, isNew: isNew, service: relayService, announcer: announcements, system: devices.system, saver: saver, outbox: outbox, sound: devices.sound, images: devices.images, exits: togetherBridge,
                                    camera: devices.cutCamera, store: devices.store, drawing: devices.relayDrawing, clock: clock)))
    }
    public func open(capsule id: String) { if let model = capsules.model(id) { enter(.capsule(model)) } }

    // MARK: Full screens

    private func enter(_ new: AppCover) {
        sheet = nil
        leaveCover()
        if section == .shoot { shooting.left(keepsCamera: duo.role != nil) }
        cover = new
    }
    private func leaveCover() {
        guard let old = cover else { return }
        cover = nil; keptCount = 0
        switch old {
        case .receive(let model): model.close()
        case .remote(let model): model.end()
        case .message(let model): model.close()
        case .studio(let work): work.closed(); frames.studioClosed()
        case .relay, .gift, .capsule, .sharedAlbum: break
        }
    }
    /// ×, Esc or "처음 화면으로" on a full screen. A studio with unsaved changes asks first. Behind it everything is as it was.
    public func closeCover() async {
        if case .studio(let work) = cover, !(await work.mayClose()) { return }
        leaveCover()
        if section == .shoot { shooting.returned() }
    }
}

// MARK: - Links

extension AppModel {
    /// An address that opened the app, a scanned QR code or a pasted text.
    public func open(_ text: String) async {
        guard let link = AppLink(text) else { announcements.say(L("Moment Cut에서 여는 링크가 아니에요")); return }
        // The login window waits for its answer whatever else is going on.
        if case .login(let url) = link { _ = await account.open(url); return }
        if eventMode.isOn { announcements.say(L("행사 모드에서는 링크를 열 수 없어요")); return }
        if shooting.isShooting { waitingLink = text; announcements.say(L("촬영이 끝나면 링크를 열어요")); return }
        sheet = nil
        if case .invite = link {} else if let code = AppLink.invite(in: text) { _ = await account.invites.accept(code) }
        switch link {
        case .login: break
        case .together(let link): await open(link)
        case .album(let id): enter(.sharedAlbum(SharedAlbumModel(id: id, service: onlineAlbums, cache: devices.cache, announcer: announcements, sharing: devices.sharing, saver: saver, system: devices.system)))
        case .keepsake(.gift(let id)): enter(.gift(GiftOpenModel(id, gifts: giftService, store: devices.store, sound: devices.sound, saver: saver, outbox: outbox)))
        case .keepsake(.message(let id)): enter(.message(MessageOpenModel(id, messages: messageService, player: devices.player, sharing: devices.sharing, outbox: outbox)))
        case .keepsake(.capsule(let id)): open(capsule: id)
        case .payment(.plans): show(.setting(.plan)); await account.returned()
        case .payment(.moments): show(.setting(.account)); await account.moments.load()
        case .invite(let code): _ = await account.invites.accept(code)
        case .frameCode(let code): leaveCover(); go(to: .frame); _ = await frames.importCode(code)
        case .demo: guard await mayLoseShots() else { return }; startOver(); showHome(); shooting.openCamera(demo: true)
        }
    }
    private func open(_ link: TogetherLink) async {
        let text = link.url.absoluteString
        switch link {
        case .receive:
            let model = ReceiveModel(rooms: rooms, network: devices.network, announcer: announcements, system: devices.system, sharing: devices.sharing, saver: saver, outbox: outbox, clock: clock)
            enter(.receive(model))
            _ = model.open(text)
        case .remote: enter(.remote(remote)); remote.open(link: text)
        case .relay(let id): open(relay: id)
        // These two need the camera and the photos of this phone.
        case .gallery: guard await mayLoseShots() else { return }; startOver(); showHome(); guest.open(text)
        case .duo(let code): guard await mayLoseShots() else { return }; startOver(); showHome(); duo.open(code: code); sheet = .duo
        }
    }
}

// MARK: - Keyboard

extension AppModel {
    public var keys: KeyState {
        var state = KeyState()
        state.section = section; state.place = shooting.place; state.isTyping = isTyping; state.isShooting = shooting.isShooting; state.isComplete = shooting.isComplete
        state.isCovered = sheet != nil || prompt != nil || announcements.question != nil || cover != nil
        state.isKiosk = eventMode.isOn || guest.isGuest
        state.mayShoot = duo.isShutterReady
        state.hasOpenPhoto = section == .gallery && gallery.openPhoto != nil
        if case .studio(let work) = cover {
            state.isCovered = sheet != nil || prompt != nil || announcements.question != nil
            state.section = .frame; state.isStudio = true; state.hasSelection = work.hasSelection; state.canUndo = work.canUndo; state.canRedo = work.canRedo
        } else if section == .shoot { state.hasSelection = shooting.hasSelection; state.canUndo = shooting.canUndo; state.canRedo = shooting.canRedo }
        return state
    }
    /// A key was pressed. False: hand it on to the system.
    @discardableResult public func press(_ key: KeyCommand.Key, command: Bool = false, shift: Bool = false, option: Bool = false) -> Bool {
        guard let found = KeyCommand.from(key, command: command, shift: shift, option: option, in: keys) else { return false }
        perform(found)
        return true
    }
    /// A key, or an entry of the Mac's menus; does nothing when it is not allowed now.
    public func perform(_ command: KeyCommand) {
        guard keys.allows(command) else { return }
        switch command {
        case .section(let section): select(section)
        case .settings: go(to: .settings)
        case .previous where section == .gallery: gallery.turn(-1)
        case .following where section == .gallery: gallery.turn(1)
        case .cancel where section == .gallery && gallery.openPhoto != nil: gallery.close()
        case .stop where !shooting.isShooting: Task { await goHome() }
        default: if case .studio(let work) = cover { work.perform(command) } else { shooting.perform(command) }
        }
    }
}
