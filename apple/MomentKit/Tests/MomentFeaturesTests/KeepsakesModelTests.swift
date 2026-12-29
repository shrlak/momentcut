import Foundation
import MomentEngine
import MomentServices
import Testing
@testable import MomentFeatures
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private let id22 = "AAAAAAAAAAAAAAAAAAAAAA", other22 = "BBBBBBBBBBBBBBBBBBBBBB"

/// Answers by the end of the path; a call without an answer is "no network".
private final class Server: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var answers: [String: (Int, String)] = ["accounts:signUp": (200, #"{"idToken":"T","refreshToken":"R","expiresIn":"3600","localId":"u1"}"#)]
    private var asked: [URLRequest] = []
    /// Holds back the answer of a call until `release()`.
    var held: String?
    private var waiting: CheckedContinuation<Void, Never>?
    func on(_ path: String, _ status: Int = 200, _ body: String) { lock.withLock { answers[path] = (status, body) } }
    func off(_ path: String) { lock.withLock { answers[path] = nil } }
    func release() { lock.withLock { held = nil; waiting?.resume(); waiting = nil } }
    var isWaiting: Bool { lock.withLock { waiting != nil } }
    func calls(_ path: String) -> [URLRequest] { lock.withLock { asked.filter { $0.url!.path.hasSuffix(path) } } }
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let path = request.url!.path
        let hold = lock.withLock { asked.append(request); return held.map(path.hasSuffix) == true }
        if hold { await withCheckedContinuation { c in lock.withLock { waiting = c } } }
        guard let hit = lock.withLock({ answers.first { path.hasSuffix($0.key) }?.value }) else { throw APIError("network") }
        return (Data(hit.1.utf8), HTTPURLResponse(url: request.url!, statusCode: hit.0, httpVersion: nil, headerFields: nil)!)
    }
}

/// JPEGs of a chosen size, to follow the steps that make a picture smaller.
private struct HeavyImages: ImageTools {
    let bytes: @Sendable (Double, Double) -> Int
    func decode(_ data: Data) -> (any CanvasImage)? { StubImage("x", 1, 1) }
    func jpeg(_ image: any CanvasImage, quality: Double) -> Data? { Data(count: bytes(image.pixelWidth, quality)) }
    func png(_ image: any CanvasImage) -> Data? { nil }
    func fitted(_ image: any CanvasImage, side: Int) -> any CanvasImage {
        let k = min(1, Double(side) / max(image.pixelWidth, image.pixelHeight))
        return StubImage("small", (image.pixelWidth * k).rounded(), (image.pixelHeight * k).rounded())
    }
    func pixels(_ image: any CanvasImage) -> PixelData { PixelData(width: 1, height: 1) }
    func image(_ pixels: PixelData) -> any CanvasImage { StubImage("x", 1, 1) }
}

private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date { Day.calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))! }

/// Everything the models need, with stand-ins.
@MainActor private final class Desk {
    let server = Server(), talk = PreviewAnnouncer(), plan = PreviewPlanGate(), store = MemoryStore(), sharing = PreviewSharing(), system = PreviewSystem(), photos = PreviewPhotos()
    let recorder = PreviewRecorder(), player = PreviewPlayer(), reminders = PreviewReminders(), drawing = PreviewKeepsakeDrawing(), printer = PreviewPrinter(), chime = PreviewSound()
    let images = PreviewImageTools(), files: FileStore, api: APIClient, library: Library, albumStore: AlbumStore, outbox: Outbox
    var isEvent = false, now = date(2026, 12, 29), used: [CapsulesModel.Frame] = []
    lazy var saver = PhotoSaver(photos: photos, system: system, announcer: talk)
    lazy var keeper = GalleryKeeper(library: library, images: images, announcer: talk, isEvent: { [unowned self] in isEvent })
    lazy var gallery = GalleryModel(library: library, albums: albumStore, sharing: sharing, saver: saver, outbox: outbox, announcer: talk)
    lazy var albums = AlbumsModel(library: library, store: albumStore, plan: plan, announcer: talk)
    lazy var messages = MessageService(api: api)
    lazy var gifts = GiftService(api: api)
    lazy var maker = newMaker()
    lazy var capsules = CapsulesModel(store: CapsuleStore(files: files), library: library, keeper: keeper, images: images, drawing: drawing, device: reminders, sharing: sharing, system: system, saver: saver, outbox: outbox,
                                      announcer: talk, isEvent: { [unowned self] in isEvent }, clock: { [unowned self] in now }, useFrame: { [unowned self] in used.append($0) })
    init() {
        files = FileStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("ks-" + UUID().uuidString))
        api = APIClient(transport: server, session: AuthSession(transport: server, secrets: MemoryStore()))
        library = Library(files: files); albumStore = AlbumStore(store: store, library: library); outbox = Outbox(files: files)
    }
    func newMaker() -> MessageMakerModel { MessageMakerModel(messages: messages, recorder: recorder, player: player, sharing: sharing, system: system, images: images, store: store, files: files, announcer: talk, isEvent: { [unowned self] in isEvent }) }
    func photo(_ signature: String = "a") -> FinishedPhoto { FinishedPhoto(image: StubImage("strip " + signature, 1200, 3600), frame: FrameConfig(), layout: "strip", edition: "basic", pictures: ["own": Data("O".utf8)], signature: signature) }
    @discardableResult func add(_ n: Int = 1) -> [GalleryPhoto] { (0..<n).map { _ in try! library.add(Data("full".utf8), thumbnail: Data("small".utf8), width: 1200, height: 3600, layout: "strip", edition: "basic", via: "save") } }
    func signIn() async { _ = try? await api.session.token() }
    func waitFor(_ done: () -> Bool) async { for _ in 0..<2000 where !done() { try? await Task.sleep(for: .milliseconds(1)) } }
}

@MainActor @Suite struct KeeperTests {
    @Test func keepsEachResultOnce() throws {
        let d = Desk()
        let one = d.keeper.keep(d.photo(), .save)
        #expect(d.keeper.keep(d.photo(), .qr)?.id == one?.id && d.library.photos.count == 1 && one?.w == 1200 && one?.via == "save" && one?.type == "image/jpeg")
        d.keeper.keep(d.photo("b"), .print)
        #expect(d.library.photos.count == 2)
        d.keeper.startSession()
        d.keeper.keep(d.photo("b"), .save)
        #expect(d.library.photos.count == 3)
        // Deleted meanwhile and saved again: it comes back.
        try d.library.removeAll()
        d.keeper.keep(d.photo("b"), .save)
        #expect(d.library.photos.count == 1)
    }
    @Test func waitsAMomentAndLosesNothing() async {
        let d = Desk()
        #expect(d.keeper.delay == .milliseconds(700))
        d.keeper.delay = .milliseconds(5)
        d.keeper.used(d.photo(), .save); d.keeper.used(d.photo(), .copy)
        #expect(d.library.photos.isEmpty)
        await d.waitFor { !d.library.photos.isEmpty }
        #expect(d.library.photos.map(\.via) == ["copy"])
        d.keeper.delay = .seconds(60)
        d.keeper.used(d.photo("b"), .save); d.keeper.used(d.photo("c"), .save); d.keeper.startSession()
        #expect(d.library.photos.count == 3)
    }
    @Test func neverKeepsGuestsAndSaysWhenItIsFull() throws {
        let d = Desk()
        d.isEvent = true
        #expect(d.keeper.keep(d.photo(), .save) == nil && d.library.all.isEmpty && d.talk.said.isEmpty)
        d.isEvent = false
        let one = d.add()[0]
        try d.files.write(JSONEncoder().encode((0..<600).map { _ in one }), "gallery/index.json"); d.library.reload()
        #expect(d.keeper.keep(d.photo(), .save) == nil && d.keeper.isFull)
        d.keeper.keep(d.photo(), .save)
        #expect(d.talk.said == ["갤러리는 600장까지 담겨요. 안 쓰는 사진을 지워 주세요"])
    }
    @Test func keepsAReceivedPhotoUnchanged() {
        let d = Desk()
        let got = d.keeper.keep(received: Data("PNG".utf8), type: "image/png")!
        #expect(d.library.data(got) == Data("PNG".utf8) && got.via == "receive" && d.library.url(got).pathExtension == "png")
    }
    @Test func savesToTheAlbumOrWithoutOrShowsTheWay() async throws {
        let d = Desk(), file = try d.outbox.only(Data(), name: "a.jpg", type: "image/jpeg")
        #expect(await d.saver.save([file]) == .saved(inAlbum: true))
        #expect(d.photos.added[0].album == "Moment Cut" && d.talk.said == ["사진을 ‘Moment Cut’ 앨범에 저장했어요"])
        d.photos.access = .notAsked; d.photos.answer = .limited
        #expect(await d.saver.save([file]) == .saved(inAlbum: false))
        #expect(d.photos.added[1].album == nil && d.talk.said.last == "사진을 사진첩에 저장했어요")
        d.photos.access = .denied
        #expect(await d.saver.save([file]) == .denied)
        #expect(d.system.settingsOpened == 1 && d.talk.asked.last?.action == "설정 열기")
        d.photos.access = .allowed; d.photos.fails = true
        #expect(await d.saver.save([file]) == .failed)
    }
}

@MainActor @Suite struct GalleryModelTests {
    @Test func groupsByDayAndShowsWhose() {
        let d = Desk(), g = d.gallery
        #expect(g.state == .empty)
        d.add(3)
        #expect(g.state == .ready && g.sections.flatMap(\.photos) == d.library.photos && g.sections[0].title == AppText.day(Date()) && g.countText == "3장")
        #expect(g.accountText == "로그인하지 않고 찍은 사진이에요")
        g.userChanged(User(id: "9", isAnonymous: false, name: "지민"))
        #expect(g.state == .empty && g.accountText == "지민 계정의 사진이에요" && g.localPhotoCount == 3)
        let album = d.albumStore.create(name: "x", cover: "📚")
        _ = album
        g.moveLocalPhotos()
        #expect(g.photos.count == 3 && g.localPhotoCount == 0 && d.talk.said == ["3장을 옮겼어요"])
        g.accountDeleted("9"); g.userChanged(nil)
        #expect(g.photos.count == 3 && d.albumStore.albums.count == 1)
    }
    @Test func choosesAndDeletesSeveral() async {
        let d = Desk(), g = d.gallery, photos = d.add(3)
        let album = d.albumStore.create(name: "x", cover: "📚", photos: [photos[0].id])
        g.startSelecting(); g.open(photos[0].id); g.toggle("nothing")
        #expect(g.openID == nil && g.selection == [photos[0].id] && g.countText == "1장 골랐어요")
        g.toggleAll(); #expect(g.isAllSelected); g.toggleAll(); #expect(g.selection.isEmpty)
        g.select([photos[0].id, photos[1].id], true)
        d.talk.answer = false; await g.deleteSelected()
        #expect(g.photos.count == 3 && g.isSelecting)
        d.talk.answer = true; await g.deleteSelected()
        #expect(g.photos.map(\.id) == [photos[2].id] && !g.isSelecting && d.talk.said == ["2장을 지웠어요"] && d.talk.asked[0].title == "사진 2장을 지울까요?")
        #expect(d.albumStore.photos(in: album.id).isEmpty)
        try? g.clear()
        #expect(g.state == .empty)
    }
    @Test func turnsInTheViewerAndDeletesOnward() async {
        let d = Desk(), g = d.gallery, photos = d.add(3)
        g.open(photos[2].id)
        #expect(g.caption.hasSuffix(" · 1 / 3") && g.hasNeighbours)
        g.turn(-1); #expect(g.openID == photos[0].id)
        g.turn(1); g.turn(1); #expect(g.openID == photos[1].id)
        await g.deleteOpen(); #expect(g.openID == photos[0].id && d.talk.said == ["지웠어요"])
        await g.deleteOpen(); #expect(g.openID == photos[2].id)
        await g.deleteOpen(); #expect(g.openID == nil)
    }
    @Test func sendsPhotosUnderTheirNames() async {
        let d = Desk(), g = d.gallery
        d.add(2); g.startSelecting(); g.toggleAll()
        await g.shareSelected()
        let names = d.sharing.shared[0].files.map(\.name)
        #expect(Set(names).count == 2 && names.allSatisfy { $0.hasPrefix("momentcut-") && $0.hasSuffix(".jpg") } && !g.isSelecting)
        g.open(g.photos[0].id)
        await g.saveOpen(); #expect(d.photos.added.count == 1)
        await g.exportOpen(); #expect(d.sharing.kept.count == 1)
        d.sharing.shareResult = .cancelled; await g.shareOpen()
        #expect(!d.talk.said.contains("공유하지 못했어요"))
        d.sharing.shareResult = .failed; await g.shareOpen()
        #expect(d.talk.said.last == "공유하지 못했어요")
    }
    @Test func anUnreadableListIsNotAnEmptyOne() throws {
        let d = Desk()
        try d.files.write(Data("broken".utf8), "gallery/index.json"); d.gallery.reload()
        #expect(d.gallery.state == .unreadable)
    }
}

@MainActor @Suite struct AlbumModelTests {
    @Test func makesChangesAndDeletes() async {
        let d = Desk(), photos = d.add(3)
        await d.albums.newAlbum()
        let editor = d.albums.editor!
        editor.save(); #expect(editor.nameProblem == "앨범 이름을 적어 주세요" && d.albums.items.isEmpty)
        editor.name = String(repeating: "가", count: 25); #expect(editor.name.count == 20 && editor.nameProblem == nil)
        editor.name = "우리 가족"; editor.toggle(photos[0].id); editor.toggle(photos[1].id)
        #expect(editor.chosenText == "담을 사진 · 2장 골랐어요" && AlbumEditorModel.suggestions.count == 6)
        editor.save()
        let item = d.albums.items[0]
        #expect(item.count == 2 && item.first == photos[0] && editor.savedID == item.id && d.albums.editor == nil && d.talk.said == ["“우리 가족” 앨범을 만들었어요"])
        await d.albums.edit(item.id); let change = d.albums.editor!
        #expect(!change.hasChanges && change.title == "앨범 고치기"); change.toggle(photos[0].id)
        d.talk.answer = false; await change.close(); #expect(d.albums.editor != nil)
        change.save(); #expect(d.albums.items[0].count == 1)
        await d.albums.toggle(photos[2].id, in: item.id); #expect(d.talk.said.last == "“우리 가족”에 넣었어요")
        d.talk.answer = true; await d.albums.delete(item.id)
        #expect(d.albums.items.isEmpty && d.library.photos.count == 3)
    }
    @Test func withoutThePlanAlbumsStayOpenButDoNotGrow() async {
        let d = Desk(), photos = d.add(2), album = d.albumStore.create(name: "x", cover: "📚", photos: [photos[0].id])
        d.plan.open = []
        await d.albums.newAlbum(with: photos[1].id); await d.albums.edit(album.id); await d.albums.toggle(photos[1].id, in: album.id)
        #expect(d.albums.editor == nil && d.albumStore.photos(in: album.id).count == 1 && d.plan.required == [.album, .album, .album] && d.albums.isLocked)
        await d.albums.toggle(photos[0].id, in: album.id)
        #expect(d.albumStore.photos(in: album.id).isEmpty)
    }
    @Test func turnsPages() {
        let d = Desk(), photos = d.add(2), album = d.albumStore.create(name: "x", cover: "💛", photos: Set(photos.map(\.id)))
        let book = AlbumBookModel(album.id, albums: d.albums, sharing: d.sharing, images: d.images, drawing: d.drawing, outbox: d.outbox)
        #expect(book.counter == "표지" && !book.canGoBack && book.cover.count == "네컷 2장" && !book.cover.months.contains("–"))
        book.previous(); book.next(); #expect(book.counter == "1 / 2" && book.page == .photo(photos[0], number: 1))
        book.goToEnd(); #expect(book.counter == "끝" && !book.canGoOn); book.next(); #expect(book.position == 3)
        _ = try? d.library.remove([photos[1].id])
        #expect(book.position == 2 && book.page == .back)
        book.go(to: 0); #expect(book.page == .cover)
    }
    @Test func exportsEverything() async {
        let d = Desk(), photos = d.add(6), album = d.albumStore.create(name: "우리 가족", cover: "💛", photos: Set(photos.map(\.id)))
        let book = AlbumBookModel(album.id, albums: d.albums, sharing: d.sharing, images: d.images, drawing: d.drawing, outbox: d.outbox)
        await book.saveLongImage()
        #expect(d.sharing.shared[0].files.map(\.name) == ["momentcut-우리-가족-1.jpg", "momentcut-우리-가족-2.jpg"] && d.talk.said == ["긴 이미지 2장으로 나눠 저장했어요"])
        await book.savePDF()
        #expect(d.sharing.shared[1].files.map(\.name) == ["momentcut-우리-가족-앨범.pdf"] && d.talk.said.last == "7쪽 PDF를 만들었어요" && d.drawing.drawn.last == "page 6")
        d.sharing.shareResult = .cancelled; await book.savePDF()
        #expect(d.talk.said.count == 2 && book.export == .none)
        let empty = d.albumStore.create(name: "y", cover: "💛")
        let none = AlbumBookModel(empty.id, albums: d.albums, sharing: d.sharing, images: d.images, drawing: d.drawing, outbox: d.outbox)
        await none.savePDF(); #expect(none.exportText == "담긴 사진이 없어요." && none.pages == [.cover])
    }
}

@MainActor @Suite struct GiftModelTests {
    private func model(_ d: Desk) -> GiftMakerModel { GiftMakerModel(photo: d.photo(), gifts: d.gifts, store: d.store, images: d.images, sharing: d.sharing, system: d.system, outbox: d.outbox, announcer: d.talk) }
    @Test func makesALinkAndSharesIt() async {
        let d = Desk(), m = model(d)
        d.server.on("gift-create", 200, #"{"giftId":"\#(id22)","expiresAt":1801094400000,"viewUrl":"x"}"#)
        m.from = "아주아주아주아주아주긴이름이에요정말"; #expect(m.from.count == 16)
        m.from = "지민"; m.cover = .rose; m.note = "또 찍자"
        await m.createLink()
        #expect(m.link?.absoluteString == "https://shrlak.github.io/momentcut/?gift=" + id22 && m.infoText.hasPrefix("링크는 30일 동안 열려요"))
        await m.shareLink()
        #expect(d.sharing.shared[0].text == "지민님이 네컷 선물을 보냈어요. 긁어서 열어 보세요" && d.sharing.shared[0].url == m.link)
        d.sharing.shareResult = .failed; await m.shareLink()
        #expect(d.system.copied == [m.link!.absoluteString] && d.talk.said == ["링크를 복사했어요"])
        // The link shows the old note, so a changed note needs a new link.
        m.note = "다른 말"; #expect(m.state == .editing)
        let next = model(d); #expect(next.from == "지민" && next.cover == .rose && next.note.isEmpty)
    }
    @Test(arguments: ["not_configured", "rate_limited", "daily_limit", "storage_full", "too_large", "too_many", "storage_busy"]) func saysWhatWentWrong(code: String) async {
        let d = Desk(), m = model(d)
        d.server.on("gift-create", 429, #"{"error":"\#(code)"}"#)
        await m.createLink()
        #expect(m.state == .failed(GiftService.text(for: APIError(code))))
    }
    @Test func sendsAFileWithoutTheServer() async throws {
        let d = Desk(), m = model(d)
        await m.sendFile()
        let file = d.sharing.shared[0].files[0]
        #expect(file.name == "momentcut-선물.html" && m.state == .editing && d.server.calls("").isEmpty)
        #expect(try String(contentsOf: file.url, encoding: .utf8).contains("긁어서 열어 보세요"))
    }
    @Test func makesThePictureFit() {
        let strip = StubImage("s", 1200, 3600), tools = HeavyImages { width, quality in Int(width * 1000 * quality) }
        // 3600 high → 3520; .88 and .80 of 1173 wide are too big for 850 kB, .70 fits.
        #expect(tools.giftJPEG(strip, maxBytes: 850_000, width: 1600).map { [$0.width, $0.height] } == [1173, 3520])
        #expect(tools.giftJPEG(strip, maxBytes: 700_000, width: 1600)?.width == 939)
        #expect(tools.giftJPEG(strip, maxBytes: 1000, width: 1600) == nil)
        #expect(tools.messageJPEG(strip, maxBytes: 240_000)?.count == Int(267.0 * 1000 * 0.74) && tools.messageJPEG(strip, maxBytes: 1) == nil)
    }
    @Test func scratchingOpensTheCard() async {
        let d = Desk()
        d.server.on("gift-view", 200, #"{"gift":{"id":"\#(id22)","note":"안녕","from":"지민","cover":"snow","w":600,"h":1800,"createdAt":1,"expiresAt":2,"opened":false}}"#)
        d.server.on(id22 + ".jpg", 200, "JPEG")
        let m = GiftOpenModel(id22, gifts: d.gifts, store: d.store, sound: d.chime, saver: d.saver, outbox: d.outbox)
        await m.load()
        #expect(m.state == .covered && m.fromText == "지민님이 보낸 네컷이에요" && m.note.isEmpty && m.card.rows == 48)
        m.rub(x: 0.5, y: 0.1); m.rub(x: 0.5, y: 0.2); m.lift()
        #expect(m.card.progress > 0.01 && m.card.progress < 0.1 && m.card.strokes.count == 1)
        var y = 0.0
        while m.state == .covered, y < 1 { m.rub(x: 0, y: y); m.rub(x: 1, y: y); m.lift(); y += 0.03 }
        #expect(m.state == .revealed && m.card.progress >= 0.55 && y < 0.7 && m.note == "안녕" && m.signature == "— 지민" && d.chime.played == ["chime"])
        await d.waitFor { d.server.calls("gift-view").count == 2 }
        #expect(String(decoding: d.server.calls("gift-view").last!.httpBody!, as: UTF8.self).contains(#""opened":true"#))
        await m.savePhoto(); #expect(m.isSaved && d.photos.added[0].files[0].name == "momentcut-gift.jpg")
        m.sound = false
        let next = GiftOpenModel(id22, gifts: d.gifts, store: d.store, sound: d.chime, saver: d.saver, outbox: d.outbox)
        await next.load(); next.reveal(); #expect(!next.sound && d.chime.played == ["chime"] && next.state == .revealed)
    }
    @Test func progressIsTheWebsites() {
        var card = ScratchCard(width: 600, height: 1800)
        card.rub(.init(x: 0.2, y: 0.1)); card.rub(.init(x: 0.8, y: 0.5)); card.lift(); card.rub(.init(x: 0.5, y: 0.9))
        #expect(card.rows == 48 && Int((card.progress * Double(card.rows * 16)).rounded()) == 56)
    }
    @Test func aWrongOrLostGiftSaysSo() async {
        let d = Desk()
        func open(_ id: String) async -> GiftOpenModel.State { let m = GiftOpenModel(id, gifts: d.gifts, store: d.store, sound: d.chime, saver: d.saver, outbox: d.outbox); await m.load(); return m.state }
        #expect(await open("short") == .failed(title: "선물을 찾지 못했어요", text: "링크 주소가 올바르지 않아요.", canRetry: false))
        #expect(await open(id22) == .failed(title: "선물을 불러오지 못했어요", text: "인터넷 연결을 확인하고 다시 해 주세요.", canRetry: true))
        d.server.on("gift-view", 404, #"{"error":"not_found"}"#)
        #expect(await open(id22) == .failed(title: "선물을 찾지 못했어요", text: "기간이 지났거나 보낸 분이 지웠을 수 있어요.", canRetry: false))
        d.server.on("gift-view", 200, #"{"gift":{"id":"\#(id22)"}}"#)
        #expect(await open(id22) == .failed(title: "선물을 불러오지 못했어요", text: "인터넷 연결을 확인하고 다시 열어 주세요.", canRetry: true))
    }
}

@MainActor @Suite struct MessageModelTests {
    static let made = #"{"id":"\#(id22)","kind":"voice","mime":"audio/mp4","size":4000,"durationMs":5000,"createdAt":1,"expiresAt":2}"#
    private func recorded(_ d: Desk) async { await d.maker.startRecording(); await d.maker.stopRecording() }
    @Test func recordsUploadsAndPutsTheQROn() async {
        let d = Desk(), m = d.maker
        d.server.on("message-create", 200, Self.made)
        await m.startRecording(); #expect(m.step == .recording && d.recorder.started == [.voice])
        await m.stopRecording(); #expect(m.step == .review && m.summary == "목소리 메시지 · 0:05" && m.playback.timeText == "0:00 / 0:05")
        #expect(m.playback.toggle() && m.playback.isPlaying); d.player.onEnd?(); #expect(!m.playback.isPlaying)
        #expect(m.plate(width: 600, height: 1800) == nil)
        await m.attach()
        #expect(m.attached?.status == .uploaded && d.talk.said == ["QR을 사진에 넣었어요"] && m.link?.absoluteString.hasSuffix("?msg=" + id22) == true)
        #expect(d.server.calls("message-create")[0].url!.query == "kind=voice&dur=5000")
        #expect(m.plate(width: 600, height: 1800)?.x == 440); m.corner = .left; m.size = .large
        #expect(m.plate(width: 600, height: 1800)?.x == 10 && m.statusText == "QR이 사진 왼쪽 아래에 들어갔어요." && m.sizeText.contains("1.7cm"))
        // Both survive a restart.
        let again = d.newMaker(); #expect(again.corner == .left && again.plate(width: 600, height: 1800)?.qrSide == 200 && again.step == .attached)
        d.isEvent = true; #expect(m.plate(width: 600, height: 1800) == nil && !m.isAvailable)
    }
    @Test func stopsAtTheLimitAndChecksTheRecording() async {
        let d = Desk(), m = d.maker
        var time = Date(timeIntervalSince1970: 0); m.now = { time }
        d.recorder.recording = Recording(data: Data(count: 4000), mime: "audio/mp4", milliseconds: 60400)
        await m.startRecording(); time += 7; await m.tick(); #expect(m.clockText == "0:07 / 1:00" && m.level == 0.4)
        time += 60; await m.tick(); #expect(m.step == .review && m.recording?.milliseconds == 60000)
        for (made, text) in [(nil, "너무 짧아요. 다시 녹음해 주세요."), (Recording(data: Data(count: 4000), mime: "audio/mp4", milliseconds: 700), "너무 짧아요. 다시 녹음해 주세요."),
                             (Recording(data: Data(count: 1024 * 1024 + 1), mime: "audio/mp4", milliseconds: 5000), "파일이 너무 커요. 조금 더 짧게 녹음해 주세요.")] as [(Recording?, String)] {
            m.recordAgain(); d.recorder.recording = made; await recorded(d)
            #expect(m.problem == text && m.step == .choosing)
        }
        for (problem, text) in [(RecorderProblem.denied, "마이크를 쓸 수 있게 허용해 주세요."), (.noDevice, "마이크를 찾지 못했어요.")] {
            d.recorder.problem = problem; await m.startRecording(); #expect(m.problem == text && m.isDenied == (problem == .denied))
        }
    }
    @Test func closingKeepsTheRecordingAndChangingTheKindAsks() async {
        let d = Desk(), m = d.maker
        await m.startRecording(); await m.close(); #expect(m.step == .review)
        d.talk.answer = false; await m.choose(.video); #expect(m.kind == .voice && m.recording != nil)
        d.talk.answer = true; await m.choose(.video); #expect(m.kind == .video && m.recording == nil && m.step == .choosing && m.clockText == "0:00 / 0:15")
    }
    @Test(arguments: [("daily_cap", 429), ("rate_limited", 429), ("storage_full", 507), ("too_many", 409), ("too_large", 413), ("bad_type", 415), ("not_configured", 503)]) func aFailedUploadCanBeSentAgain(code: String, status: Int) async {
        let d = Desk(), m = d.maker
        d.server.on("message-create", status, #"{"error":"\#(code)"}"#)
        await recorded(d); await m.attach()
        #expect(m.attached?.status == .failed && m.statusText == MessageService.text(for: APIError(code)))
        let saves = await m.waitForUpload(); #expect(!saves)
        d.server.on("message-create", 200, Self.made); await m.retryUpload(); #expect(m.attached?.status == .uploaded)
    }
    @Test func savingWaitsForTheQR() async {
        let d = Desk(), m = d.maker
        d.server.on("message-create", 200, Self.made); await recorded(d)
        d.server.held = "message-create"
        let upload = Task { await m.attach() }
        await d.waitFor { d.server.isWaiting }
        #expect(m.attached?.status == .uploading)
        let wait = Task { await m.waitForUpload() }
        d.server.release()
        #expect(await wait.value); await upload.value
    }
    @Test func aMessageTakenOffDuringTheUploadIsNotLeftOnTheServer() async {
        let d = Desk(), m = d.maker
        d.server.on("message-create", 200, Self.made); d.server.on("message-delete", 200, #"{"ok":true}"#); await recorded(d)
        d.server.held = "message-create"
        let upload = Task { await m.attach() }
        await d.waitFor { d.server.isWaiting }
        await m.detach(); d.server.release(); await upload.value
        #expect(m.attached == nil && d.server.calls("message-delete").count == 1 && d.talk.said == ["메시지를 뺐어요"])
    }
    @Test func thePhotoOnThePageIsAChoice() async {
        let d = Desk(), m = d.maker
        d.server.on("message-create", 200, Self.made); d.server.on("message-photo", 200, #"{"ok":true,"photo":true}"#)
        await recorded(d); await m.attach()
        await m.photoWasSaved(d.photo()); #expect(!m.showsPhoto && d.server.calls("message-photo").isEmpty)
        await m.setShowsPhoto(true); await m.photoWasSaved(d.photo()); await m.photoWasSaved(d.photo())
        #expect(d.server.calls("message-photo").count == 1)
        await m.photoWasSaved(d.photo("b")); #expect(d.server.calls("message-photo").count == 2)
        d.server.off("message-photo"); await m.setShowsPhoto(false); #expect(m.showsPhoto)
        d.server.on("message-photo", 200, #"{"ok":true,"photo":false}"#); await m.setShowsPhoto(false)
        #expect(!m.showsPhoto && d.server.calls("message-photo").last?.httpBody?.isEmpty != false)
        m.startSession(); #expect(m.attached == nil)
    }
    @Test func aNewShootKeepsAnUnusedMessage() async {
        let d = Desk(), m = d.maker
        d.server.on("message-create", 200, Self.made); await recorded(d); await m.attach()
        m.startSession(); #expect(m.attached != nil)
        m.userChanged(User(id: "u1", isAnonymous: true)); #expect(m.attached?.status == .uploaded)
        m.userChanged(User(id: "u2", isAnonymous: false)); #expect(m.attached?.status == .local && m.link == nil && m.attached?.hasRecording == true)
    }
    @Test func deletesFromTheServerAndKeepsTheRecording() async {
        let d = Desk(), m = d.maker
        d.server.on("message-create", 200, Self.made); d.server.on("message-delete", 500, "{}"); await recorded(d); await m.attach()
        await m.deleteFromServer(); #expect(m.link != nil && d.talk.said.last == "지우지 못했어요. 잠시 뒤 다시 해 주세요.")
        d.server.on("message-delete", 404, #"{"error":"not_found"}"#)
        await m.deleteFromServer(); #expect(m.attached?.status == .local && d.talk.said.last == "이미 지워졌어요")
        await m.saveFile(); #expect(d.sharing.shared.last!.files[0].name.hasPrefix("MomentCut-voice-") && d.sharing.shared.last!.files[0].name.hasSuffix(".m4a"))
        await m.open(); await m.replace(); #expect(m.step == .choosing && m.attached != nil)
    }
    @Test func opensAReceivedMessage() async {
        let d = Desk()
        func open(_ id: String = id22) async -> MessageOpenModel { let m = MessageOpenModel(id, messages: d.messages, player: d.player, sharing: d.sharing, outbox: d.outbox); await m.load(); return m }
        #expect(await open("x").state == .failed(title: "메시지를 찾지 못했어요", text: "QR 주소가 올바르지 않아요.", canRetry: false))
        #expect(await open().state == .failed(title: "메시지를 불러오지 못했어요", text: "인터넷 연결을 확인하고 다시 열어 주세요.", canRetry: true))
        d.server.on("/info", 429, "{}"); #expect(await open().state == .failed(title: "메시지를 불러오지 못했어요", text: "잠시 뒤 다시 열어 주세요.", canRetry: true))
        d.server.on("/info", 404, "{}"); #expect(await open().state == .failed(title: "메시지를 찾지 못했어요", text: "기간이 지났거나 보낸 사람이 지웠을 수 있어요.", canRetry: false))
        d.server.on("/info", 200, #"{"id":"\#(id22)","kind":"video","mime":"video/webm","durationMs":12000,"createdAt":1,"expiresAt":2,"photo":true}"#)
        d.server.on("/photo", 200, "P"); d.server.on("/m/" + id22, 200, "V")
        let m = await open()
        #expect(m.state == .ready && m.photo == Data("P".utf8) && m.titleText == "영상 편지가 도착했어요" && m.playback.timeText == "0:00 / 0:12" && !d.player.isPlaying)
        d.player.plays = false; m.togglePlay(); #expect(m.problem == "재생하지 못했어요. 한 번 더 눌러 주세요.")
        d.player.plays = true; m.togglePlay(); #expect(m.problem == nil && m.playback.isPlaying); m.close()
        d.player.fails = true; let web = await open(); #expect(web.needsBrowser && web.webPage == KeepsakeLink.message(id22).url)
        await web.saveFile(); #expect(d.sharing.shared[0].files[0].name == "MomentCut-message.webm")
    }
}

/// What the lists and windows say; the wrong text here would be a wrong promise.
@MainActor @Suite struct KeepsakeTextTests {
    @Test func albumsAndGallery() async {
        let d = Desk(), g = d.gallery, photos = d.add(2)
        let album = d.albumStore.create(name: "여행", cover: "📚", photos: [photos[0].id])
        #expect(d.albums.contains(photos[0].id, in: album.id) && !d.albums.contains(photos[1].id, in: album.id))
        #expect(g.label(photos[0]) == AppText.dayAndTime(photos[0].date) + " 네컷 사진, 크게 보기" && g.thumbnailURL(photos[0]) == d.library.thumbnailURL(photos[0]))
        #expect(g.storageText.contains(AppText.size(d.library.bytes)) && g.emptyText.hasPrefix("아직 담긴 사진이 없어요"))
        // The editor deletes only after a yes, and closes then.
        await d.albums.edit(album.id)
        d.talk.answer = false; await d.albums.editor?.delete(); #expect(d.albumStore.albums.count == 1 && d.albums.editor != nil)
        d.talk.answer = true; await d.albums.editor?.delete(); #expect(d.albumStore.albums.isEmpty && d.albums.editor == nil && d.library.photos.count == 2)
    }
    @Test func theLinkOfAMessage() async {
        let d = Desk(), m = d.maker
        #expect(m.introText.contains("QR") && m.privacyText.contains("365일 뒤 저절로 지워지고"))
        m.copyLink(); await m.shareLink(); #expect(d.system.copied.isEmpty && d.sharing.shared.isEmpty, "there is no link yet")
        await d.signIn(); d.server.on("message-list", 200, #"{"messages":[{"id":"\#(other22)","kind":"voice","mime":"audio/mp4","size":1,"durationMs":12000,"createdAt":1000,"expiresAt":4000000000000,"photo":false}],"limits":{}}"#)
        d.server.on("gift-mine", 200, #"{"gifts":[]}"#)
        let g = GiftsModel(gifts: d.gifts, messages: d.messages, capsules: d.capsules, maker: m, sharing: d.sharing, system: d.system, announcer: d.talk)
        await g.load(); await g.use(g.messages[0])
        m.copyLink(); #expect(d.system.copied.last?.hasSuffix("?msg=" + other22) == true && d.talk.said.last == "링크를 복사했어요")
        d.sharing.shareResult = .failed; await m.shareLink(); #expect(d.sharing.shared.last?.url == m.link && d.system.copied.count == 2)
        d.system.copies = false; m.copyLink(); #expect(d.talk.said.last == "링크를 복사하지 못했어요")
    }
}

@MainActor @Suite struct CapsuleModelTests {
    @Test func aYearWithACapsule() async throws {
        let d = Desk(), c = d.capsules, maker = c.maker(for: d.photo())
        maker.title = "우리 가족"; maker.note = "안녕"
        #expect(maker.dateText == "2027년 12월 29일에 열려요")
        await maker.create(); await maker.create()
        let capsule = try #require(c.store.capsules.first)
        #expect(c.store.capsules.count == 1 && maker.willRemind && d.reminders.scheduled.map(\.day.description) == ["2027-12-29"] && d.library.photos[0].capsule?.id == capsule.id)
        await maker.addToCalendar(); #expect(d.reminders.events[0].url.absoluteString == "momentcut://capsule/" + capsule.id && d.reminders.events[0].day == capsule.due)
        var one = try #require(c.model(capsule.id))
        #expect(one.state == .closed && one.note.isEmpty && c.line(capsule) == "D-365 · 2027년 12월 29일" && c.note == nil && one.pictureURL == c.store.thumbnailURL(capsule))
        one.redo(); #expect(d.used.isEmpty)
        #expect(one.title == "우리 가족" && one.stateText == "D-365 · 2027년 12월 29일에 열려요" && one.keptText == "2026년 12월 29일에 담았어요. 그날까지는 흐리게 보여요.")
        await one.addToCalendar(); await one.shareCalendarFile()
        #expect(d.reminders.events.count == 2 && d.reminders.events[1] == d.reminders.events[0] && d.sharing.shared[0].files[0].name.hasSuffix(".ics"))
        d.now = date(2027, 12, 29, 0); c.refresh()
        #expect(c.note?.text == "1년 전 오늘 찍은 “우리 가족”, 같은 프레임으로 다시 찍어 봐요" && one.state == .open && one.note == "안녕")
        d.isEvent = true; #expect(c.note == nil); d.isEvent = false
        one.redo(); #expect(d.used[0].pictures == ["own": Data("O".utf8)] && d.used[0].edition == "basic")
        // The gallery photo may be gone; the capsule has its own.
        try d.library.removeAll()
        let both = try #require(c.comparison(with: d.photo("today"))); await both.draw()
        #expect(both.state == .ready && both.noteText == "작년의 메모: “안녕”" && both.title == "우리 가족 · 1년 전과 오늘")
        d.sharing.shareResult = .cancelled; await both.share(); #expect(c.store.capsule(capsule.id)?.state == .waiting && !both.isSaved)
        await both.save(); await both.save()
        #expect(both.isSaved && c.store.capsule(capsule.id)?.state == .done && d.library.photos.map(\.layout).sorted() == ["compare", "strip"] && c.redoing == nil && c.note == nil)
        #expect(both.again().title == "우리 가족")
        one = try #require(c.model(capsule.id)); #expect(one.redoText == "한 번 더 찍기"); one.redo(); #expect(c.redoing != nil)
        d.now += 13 * 3600; #expect(c.redoing != nil); c.refresh(); #expect(c.redoing == nil)
        #expect(await one.delete() && one.state == .gone && d.library.photos.count == 2)
        #expect(c.model(capsule.id) == nil && d.talk.said.last?.hasPrefix("이 기기에는") == true)
    }
    @Test func worksWithoutPermissionAndWithAFullGallery() async throws {
        let d = Desk(); d.reminders.allows = false; d.reminders.calendar = .denied
        let one = d.add()[0]
        try d.files.write(JSONEncoder().encode((0..<600).map { _ in one }), "gallery/index.json"); d.library.reload()
        let maker = d.capsules.maker(for: d.photo()); await maker.create()
        #expect(d.capsules.store.capsules[0].libId == nil && !maker.willRemind && maker.doneText.contains("캘린더"))
        await maker.addToCalendar(); #expect(d.system.settingsOpened == 1)
        await maker.shareCalendarFile(); #expect(d.sharing.shared[0].files[0].name == "momentcut-타임캡슐.ics")
    }
    @Test func oneListForEverything() async {
        let d = Desk(), g = GiftsModel(gifts: d.gifts, messages: d.messages, capsules: d.capsules, maker: d.maker, sharing: d.sharing, system: d.system, announcer: d.talk)
        await g.load(); #expect(g.isEmpty && d.server.calls("").isEmpty)
        await d.signIn(); let before = g.person; g.userChanged(); #expect(g.person != before && g.online == .loading); await d.capsules.maker(for: d.photo()).create()
        await g.load(); #expect(g.online == .failed("서버에 연결하지 못했어요.", offline: true) && g.items.count == 1)
        d.server.on("gift-mine", 200, #"{"gifts":[{"id":"\#(id22)","note":"","from":"","cover":"gold","w":1,"h":1,"createdAt":4000000000000,"expiresAt":4000000000000,"opened":true}]}"#)
        d.server.on("message-list", 200, #"{"messages":[{"id":"\#(other22)","kind":"voice","mime":"audio/mp4","size":1,"durationMs":12000,"createdAt":1000,"expiresAt":2000,"photo":false}],"limits":{"voiceSec":45}}"#)
        await g.load()
        #expect(g.items.map { g.title($0) } == ["메모 없는 선물", "우리 네컷", "목소리 메시지 · 0:12"] && g.detail(g.items[0]).contains(" · 열어 봤어요 · ") && d.maker.limitText(.voice) == "최대 45초")
        let calls = d.server.calls("gift-mine").count; await g.load(); #expect(d.server.calls("gift-mine").count == calls)
        g.copyLink(g.items[0]); #expect(d.system.copied[0].hasSuffix("?gift=" + id22))
        await g.use(g.messages[0]); #expect(d.maker.attached?.status == .uploaded && d.maker.attached?.hasRecording == false)
        d.server.on("message-delete", 200, #"{"ok":true}"#); await g.delete(g.items[2]); #expect(g.messages.isEmpty && d.maker.attached == nil)
        await g.delete(g.items[0]); #expect(g.gifts.count == 1 && d.talk.said.last == GiftService.text(for: APIError("network")))
        d.server.on("gift-delete", 200, #"{"ok":true}"#); await g.delete(g.items[0]); await g.delete(g.items[0]); #expect(g.isEmpty)
    }
}

@MainActor @Suite struct CardModelTests {
    @Test func makesCards() async {
        let d = Desk(), m = CardMakerModel(photo: d.photo(), drawing: d.drawing, images: d.images, sharing: d.sharing, printer: d.printer, store: d.store, outbox: d.outbox, announcer: d.talk)
        #expect(m.design.tpl == "daily" && m.page == .front && m.preview != nil && m.label(.title) == "제목 (비우면 기본 문구)" && m.label(.to) == "받는 사람")
        m.setText(.message, "안녕"); #expect(m.page == .back && m.text(.message) == "안녕")
        await m.savePNG()
        #expect(d.sharing.shared[0].files.count == 2 && d.sharing.shared[0].files[0].name.hasPrefix("momentcut-postcard-front-") && d.talk.said == ["엽서 2장을 저장했어요"])
        m.choose(.invite); #expect(m.page == .cover && m.design.tpl == "party" && m.placeholder(.when).hasPrefix("예:"))
        await m.print(); #expect(d.printer.jobs[0].width == 10 && d.printer.jobs[0].height == 7 && d.printer.jobs[0].isTwoSided && d.drawing.drawn.suffix(2) == ["card sheet-out", "card sheet-in"])
        d.sharing.savesWithDialog = true; await m.savePDF(); #expect(d.sharing.kept[0][0].name.hasSuffix(".pdf") && d.talk.said.last == "PDF를 저장했어요")
        let next = CardMakerModel(photo: d.photo(), drawing: d.drawing, images: d.images, sharing: d.sharing, printer: d.printer, store: d.store, outbox: d.outbox, announcer: d.talk)
        #expect(next.design.kind == .invite); next.choose(.postcard); #expect(next.text(.message) == "안녕")
    }
    @Test func templatesAndSides() {
        let d = Desk(), m = CardMakerModel(photo: d.photo(), drawing: d.drawing, images: d.images, sharing: d.sharing, printer: d.printer, store: d.store, outbox: d.outbox, announcer: d.talk)
        #expect(m.infoText.hasPrefix("300dpi로 만들어요") && m.kinds.count == CardKind.allCases.count && m.templates.contains(m.design.template) && m.templates.count > 1)
        let other = m.templates.first { $0.id != m.design.tpl }!
        m.choose(other)
        #expect(m.design.tpl == other.id && m.placeholder(.title) == other.text(.title))
        // A template of another kind of card is not taken.
        m.choose(CardTemplate.all(.invite)[0]); #expect(m.design.tpl == other.id)
        m.show(side: 1); #expect(m.side == 1 && m.page == .back)
        m.show(side: 2); #expect(m.side == 1)
        m.choose(.invite); m.show(side: 1); #expect(m.page == .inside)
    }
}
