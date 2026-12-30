import Foundation
import MomentEngine
import Testing
@testable import MomentFeatures
@testable import MomentServices

@MainActor @Suite struct ShellModelTests {
    let app: AppModel
    var shoot: PreviewShooting { app.shooting as! PreviewShooting }
    var music: PreviewMusic { app.devices.music as! PreviewMusic }
    init() { app = AppModel(devices: .preview, makers: .preview) }

    /// Answers the next question as soon as it is there.
    func answer(_ yes: Bool) { Task { await settle { app.announcements.question != nil }; app.announcements.answer(yes) } }
    func signIn() async { let run = Task { await app.account.start() }; await settle { app.account.account.isSignedIn && app.account.plans.isOpen(.event) }; run.cancel() }
    static let id = "AbCdEfGhIjKlMnOpQrSt_-"

    // MARK: Sections

    @Test func fiveSectionsInOrder() { #expect(AppSection.allCases.map(\.title) == ["촬영", "프레임", "갤러리", "함께", "설정"] && AppSection.barLabel == "주 메뉴") }

    @Test func leavingTheCameraTurnsItOffAndReturningKeepsTheStep() {
        shoot.place = .camera; shoot.shotCount = 3
        app.select(.gallery)
        #expect(app.section == .gallery && shoot.log == ["left"] && shoot.shotCount == 3)
        app.select(.shoot)
        #expect(shoot.log == ["left", "returned"] && shoot.place == .camera)
    }
    @Test func theSameTabGoesBackAndThenUp() {
        app.show(.sales)
        #expect(app.section == .frame && app.path(.frame) == [.sales])
        app.select(.frame)
        #expect(app.path(.frame).isEmpty && app.scrollsToTop == 0)
        app.select(.frame)
        #expect(app.scrollsToTop == 1)
        app.show(.setting(.storage))
        #expect(app.settings.page == .storage && app.path(.settings) == [.setting(.storage)])
        // Side by side nothing is pushed, and the page stays when the stack reports that it is empty.
        app.settings.isBesideList = true
        app.setPath([], of: .settings)
        #expect(app.path(.settings).isEmpty && app.settings.page == .storage)
        app.settings.isBesideList = false
        app.back()
        #expect(app.settings.page == nil)
        app.show(.album("a")); app.select(.together)
        #expect(app.path(.gallery) == [.album("a")], "a section keeps its place")
    }
    @Test func nothingMovesWhileShooting() {
        shoot.place = .camera; shoot.isShooting = true
        app.select(.gallery); app.show(.gifts)
        #expect(app.section == .shoot && app.path(.gallery).isEmpty)
    }
    @Test func tabsGoAwayWhereTheyDisturb() async {
        #expect(app.showsTabs)
        shoot.place = .camera
        #expect(!app.showsTabs)
        app.select(.together)
        #expect(app.showsTabs)
        await app.open("momentcut://open?gift=\(Self.id)")
        #expect(!app.showsTabs)
    }

    // MARK: Home

    @Test func homeAsksOnlyWhenPhotosWouldBeLost() async {
        shoot.place = .choose
        await app.goHome()
        #expect(shoot.place == .start && app.announcements.question == nil)
        shoot.place = .choose; shoot.shotCount = 8
        let asked = Task { await app.goHome() }
        await settle { app.announcements.question != nil }
        #expect(app.announcements.question?.title == "찍은 사진이 사라져요. 처음으로 갈까요?")
        app.announcements.answer(false); await asked.value
        #expect(shoot.place == .choose && shoot.shotCount == 8)
        answer(true); await app.goHome()
        #expect(shoot.place == .start && shoot.shotCount == 0)
    }
    @Test func quittingOffersToGoOnLater() async {
        #expect(await app.mayQuit())
        shoot.shotCount = 2
        answer(false)
        #expect(await !app.mayQuit() && !shoot.log.contains("kept"))
        answer(true)
        #expect(await app.mayQuit() && shoot.log.contains("kept"))
    }

    // MARK: Event mode

    @Test func anEventClosesTheRest() async {
        app.select(.settings)
        app.events.turnOn(pin: "1234", idle: 60, edition: "basic", cfg: nil, background: nil)
        #expect(!app.showsTabs && app.header.showsEventBadge && !app.header.showsAccount && app.header.plan == nil)
        app.select(.gallery); app.show(.gifts); app.open(.scanner)
        #expect(app.section == .settings && app.sheet == nil)
        await app.open("momentcut://open?gift=\(Self.id)")
        #expect(app.cover == nil && app.announcements.notice?.text == "행사 모드에서는 링크를 열 수 없어요")
        let off = Task { await app.tapEventBadge() }
        await settle { app.prompt == .eventPin }
        #expect(app.prompt == .eventPin && app.keys.isCovered)
        app.eventMode.pinPrompt?.pin = "1234"; app.eventMode.confirmPin(); await off.value
        #expect(!app.eventMode.isOn && app.prompt == nil)
    }
    @Test func turningAnEventOnShowsTheStart() async {
        await signIn()
        app.select(.settings); shoot.place = .finish; shoot.shotCount = 8
        await app.eventMode.open()
        #expect(app.prompt == .eventSetup)
        app.eventMode.setup?.pin = "1234"; app.eventMode.setup?.again = "1234"; app.eventMode.turnOn()
        #expect(app.eventMode.isOn && app.section == .shoot && shoot.place == .start && shoot.shotCount == 0)
        #expect(await { let t = Task { await app.mayQuit() }; await settle { app.prompt == .eventPin }; app.eventMode.cancelPin(); return await !t.value }())
    }

    // MARK: Links

    @Test func eachLinkOpensItsPage() async {
        func kind() -> String {
            switch app.cover {
            case .receive: "receive"; case .remote: "remote"; case .relay: "relay"; case .gift: "gift"; case .message: "message"
            case .capsule: "capsule"; case .sharedAlbum: "album"; case .studio: "studio"; case nil: "" }
        }
        for (link, expected) in [("get=mcx&ed=basic", "receive"), ("remote=mcrc" + String(repeating: "a", count: 32), "remote"), ("remote=x", "remote"), ("relay=\(Self.id)", "relay"),
                                 ("gift=\(Self.id)", "gift"), ("msg=\(Self.id)", "message"), ("album=\(Self.id)", "album")] {
            await app.open("https://shrlak.github.io/momentcut/?" + link)
            #expect(kind() == expected)
            #expect(app.isGuestPage || expected == "relay")
        }
        await app.closeCover()
        #expect(app.cover == nil && app.showsTabs)
        await app.open("momentcut://capsule/cap_nope")
        #expect(app.cover == nil && app.announcements.notice?.text.hasPrefix("이 기기에는 그 타임캡슐이 없어요") == true)
        await app.open("https://example.com")
        #expect(app.announcements.notice?.text == "Moment Cut에서 여는 링크가 아니에요")
    }
    @Test func aPageOverThePhotosKeepsThem() async {
        shoot.place = .edit; shoot.shotCount = 8
        await app.open("momentcut://open?gift=\(Self.id)")
        #expect(app.announcements.question == nil)
        await app.closeCover()
        #expect(shoot.shotCount == 8 && shoot.place == .edit && shoot.log == ["left", "returned"])
    }
    @Test func aFriendsCodeAsksBeforePhotosAreLost() async {
        shoot.place = .edit; shoot.shotCount = 8
        answer(false); await app.open("momentcut://open?duo=123456")
        #expect(app.sheet == nil && shoot.shotCount == 8)
        answer(true); await app.open("momentcut://open?duo=123456")
        #expect(app.sheet == .duo && app.duo.typedCode == "123456" && app.duo.cameWithLink && shoot.shotCount == 0)
        app.closeSheet()
        #expect(!app.duo.cameWithLink)
    }
    @Test func aGuestHasNothingButTheCamera() async {
        await app.open("momentcut://open?join=mchost&ed=basic")
        #expect(app.guest.isGuest && app.section == .shoot && !app.showsTabs && app.isGuestPage && app.keys.isKiosk)
        app.select(.settings)
        #expect(app.section == .shoot)
        await app.goHome()
        #expect(!app.guest.isGuest && app.showsTabs)
    }
    @Test func aLinkWaitsForTheLastPhoto() async {
        shoot.place = .camera; shoot.isShooting = true
        await app.open("momentcut://open?gift=\(Self.id)")
        #expect(app.cover == nil && app.waitingLink != nil && app.announcements.notice?.text == "촬영이 끝나면 링크를 열어요")
        shoot.isShooting = false
        await settle { app.cover != nil }
        #expect(app.cover != nil && app.waitingLink == nil)
    }
    @Test func otherLinks() async {
        await app.open("https://shrlak.github.io/momentcut/?mc_bill=done&order=w_AbCdEfGhIjKlMnOp")
        #expect(app.path(.settings) == [.setting(.plan)])
        await app.open("https://shrlak.github.io/momentcut/?mc_pay=done&order=o_AbCdEfGhIjKlMnOp")
        #expect(app.path(.settings) == [.setting(.account)])
        let code = ShareCode.make(name: "받은 프레임", cfg: cfgFromPreset(edition("basic").first, "basic"))!
        await app.open(code)
        #expect(app.section == .frame && app.frameStore.frames.count == 2)
        await app.open("momentcut://open?demo")
        #expect(app.section == .shoot && shoot.place == .camera && shoot.log.last == "demo")
        await app.open("https://shrlak.github.io/momentcut/?gift=\(Self.id)&invite=JUNHO77")
        #expect(app.cover != nil && app.account.invites.isWaiting)
    }

    // MARK: Start, front, back

    @Test func theStartOffersTheUnfinishedShoot() async {
        let store = RecoveryStore(files: app.devices.files)
        for i in 0..<3 { try! store.save(shot: i, Data("shot \(i)".utf8)) }
        try! store.save(RecoveryStore.Session(edition: "bday", cfg: cfgFromPreset(edition("bday").first, "bday"), selected: [], stickers: [], ts: Date().timeIntervalSince1970 * 1000 - 60000))
        await app.start()
        #expect(app.prompt == .recovery && app.isBusy)
        app.resumeShoot()
        #expect(app.prompt == nil && shoot.place == .camera && shoot.shotCount == 3 && shoot.edition == "bday")
    }
    @Test func aLinkAtTheStartComesFirst() async {
        try! RecoveryStore(files: app.devices.files).save(shot: 0, Data("shot".utf8))
        try! RecoveryStore(files: app.devices.files).save(RecoveryStore.Session(edition: "basic", cfg: shoot.frame, selected: [], stickers: [], ts: Date().timeIntervalSince1970 * 1000))
        await app.start(openedBy: "momentcut://open?gift=\(Self.id)")
        #expect(app.prompt == nil && app.cover != nil)
    }
    @Test func theBackgroundIsQuietAndKeepsThePhotos() async {
        app.ambience.touched()
        shoot.place = .camera; shoot.shotCount = 2
        await app.wentToBack()
        #expect(music.log.last == "stop" && shoot.log == ["left", "kept"])
        await app.cameToFront()
        #expect(music.log.last != "stop" && shoot.log.last == "returned")
    }
    @Test func theNetworkComesAndGoes() async {
        let connection = app.devices.connection as! PreviewConnection
        connection.isOnline = false
        #expect(!app.isOnline && app.offlineNote != nil)
        connection.isOnline = true
        #expect(app.isOnline && app.offlineNote == nil)
    }

    // MARK: Together with the other parts

    @Test func colourAndMusicFollowTheScreen() async {
        app.ambience.touched()
        shoot.use(cfgFromPreset(edition("bday").first, "bday"), photo: nil)
        await settle { app.ambience.colors == pageColors(for: shoot.frame) }
        #expect(app.ambience.particles != nil && app.ambience.colors == pageColors(for: shoot.frame))
        app.select(.gallery)
        await settle { app.ambience.colors == nil }
        #expect(app.ambience.colors == nil && app.ambience.particles == nil)
        await app.open("momentcut://open?gift=\(Self.id)")
        await settle { music.log.last == "stop" }
        #expect(music.log.last == "stop")
    }
    @Test func theAccountDecidesWhoseGalleryItIs() async {
        #expect(app.library.owner == Library.local)
        await signIn()
        #expect(app.library.owner == "u:preview" && app.library.photos.count == 3 && app.header.initial == "민")
        await app.account.account.keepPhotos("preview")
        #expect(app.library.photos(of: Library.local).count == 3 && app.events.events.allSatisfy { $0.album == nil })
    }
    @Test func theAccountButton() async {
        let guest = AppModel(devices: .preview(signedIn: false), makers: Makers(shooting: { _ in PreviewShooting() }, edit: { _ in PreviewWork() }, finish: { _ in PreviewWork() }, studio: { _, _ in PreviewWork() }))
        guest.tapAccount()
        #expect(guest.prompt == .login)
        guest.account.account.closeLogin()
        #expect(guest.prompt == nil)
        // Signed in: also in the first moment, while the app still starts.
        app.tapAccount()
        #expect(app.prompt == nil && app.path(.settings) == [.setting(.account)])
        await signIn()
        app.tapAccount()
        #expect(app.prompt == nil && app.path(.settings) == [.setting(.account)])
        app.tapPlan()
        #expect(app.path(.settings) == [.setting(.plan)] && app.header.plan != nil)
    }
    @Test func theStudioOpensOverTheFramesAndAsksBeforeItCloses() async {
        let work = PreviewWork()
        let app = AppModel(devices: .preview, makers: Makers(shooting: { _ in PreviewShooting() }, edit: { _ in PreviewWork() }, finish: { _ in PreviewWork() }, studio: { _, _ in work }))
        app.select(.frame)
        await app.frames.edit(app.frameStore.frames[0])
        await settle { app.cover != nil }
        #expect(app.cover?.id == ObjectIdentifier(work))
        work.canUndo = true
        #expect(app.press(.character("z"), command: true) && work.commands == [.undo])
        app.perform(.save); #expect(work.commands == [.undo, .save])
        app.perform(.print); #expect(work.commands.count == 2)
        work.closes = false; await app.closeCover()
        #expect(app.cover != nil)
        #expect(await !app.mayQuit())
        work.closes = true; await app.closeCover()
        #expect(app.cover == nil && work.isClosed && app.frames.studio == nil)
    }
    @Test func eventFramesReplaceTheOldestUnboughtOne() throws {
        let store = FrameStore(files: app.devices.files, values: MemoryStore()), shelf = ShelfBridge(store, sanitize: { $0 })
        try store.delete(Set(store.frames.map(\.id)))
        for i in 0..<FrameStore.limit { try store.add(SavedFrame(id: "f_\(1000000 + i)", name: "\(i)", at: Date(timeIntervalSince1970: Double(1000 + i)), cfg: shoot.frame)) }
        store.claimPlace(store.frames.min { $0.at < $1.at }!.id)
        #expect(shelf.oldestWhenFull?.name == "1")
        let new = try shelf.add(shoot.frame, name: "생일", replacing: shelf.oldestWhenFull!.id)
        #expect(store.frames.count == FrameStore.limit && shelf.frame(new) != nil && !store.frames.contains { $0.name == "1" })
    }
    @Test func keysReachTheRightPart() {
        shoot.place = .camera
        #expect(app.press(.space) && shoot.commands == [.shoot])
        app.isTyping = true
        #expect(!app.press(.space))
        app.isTyping = false
        app.select(.gallery)
        #expect(!app.press(.space) && app.press(.character(","), command: true) && app.section == .settings)
        #expect(app.press(.character("1"), command: true) && app.section == .shoot)
    }
    @Test func cardsOpenTheirPages() async {
        await signIn()
        await app.open(.relay)
        #expect(app.path(.together) == [.newRelay])
        await app.open(.remote)
        if case .remote = app.cover {} else { Issue.record("no remote") }
        await app.closeCover()
        await app.open(.guests)
        #expect(app.path(.together).last == .guests && app.guestsHost.isOpen)
    }
    @Test func offlineNothingBreaks() async {
        let app = AppModel(devices: .preview(server: PreviewServer(isOffline: true)), makers: .preview)
        await app.start()
        #expect(app.frameStore.frames.count == 1 && app.library.all.count == 3 && app.prompt == nil)
        await app.cameToFront()
    }
    /// The answers of the preview server fit the models: nothing in a preview shows an error.
    @Test func previewsHaveContent() async {
        await signIn()
        await app.gifts.load(); await app.market.load(); await app.account.load(); await app.account.invites.load()
        #expect(app.gifts.online == .ready && app.gifts.items.count == 2)
        #expect(app.market.state.value?.count == 9)
        #expect(app.account.moments.state.value?.balance == 12 && app.account.displayName == "민지" && app.account.invites.state.value != nil)
    }
}
