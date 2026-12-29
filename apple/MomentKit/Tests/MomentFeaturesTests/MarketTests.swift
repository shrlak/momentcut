import Foundation
import MomentEngine
import Testing
@testable import MomentFeatures
@testable import MomentServices
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The market server for tests: answers by call name and keeps what was sent.
final class MarketServer: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var answers: [String: [(Int, String)]] = [:]
    private(set) var calls: [(name: String, body: [String: Any])] = []
    /// Adds an answer for a call. Several are given one after the other; the last one stays. Status 0 means no connection.
    func on(_ name: String, _ json: String, _ status: Int = 200) { lock.withLock { answers[name, default: []].append((status, json)) } }
    func reset(_ name: String) { lock.withLock { answers[name] = nil } }
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let url = request.url!, login = #"{"idToken":"T","refreshToken":"R","expiresIn":"3600","localId":"u"}"#
        let hit: (Int, String)? = lock.withLock {
            if url.host == "identitytoolkit.googleapis.com" { return (200, login) }
            let name = url.lastPathComponent
            calls.append((name, (request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]) ?? [:]))
            guard var list = answers[name], let first = list.first else { return nil }
            if list.count > 1 { list.removeFirst(); answers[name] = list }
            return first
        }
        guard let hit, hit.0 > 0 else { throw APIError("network") }
        return (Data(hit.1.utf8), HTTPURLResponse(url: url, statusCode: hit.0, httpVersion: nil, headerFields: nil)!)
    }
    func bodies(_ name: String) -> [[String: Any]] { lock.withLock { calls.filter { $0.name == name }.map(\.body) } }
}

/// Everything the frame and market models need, with stand-ins.
@MainActor final class MarketStage {
    let server = MarketServer(), values = MemoryStore(), talk = PreviewAnnouncer(), sharing = PreviewSharing(), system = PreviewSystem()
    var plan = PreviewPlanGate()
    var live = FrameConfig(), stickers = false
    var bought: Int?, buys = 0, boughtBySheet = 0
    var signedIn = true, signsIn = true, balance: Int? = 5, wallet = 0, asked: [String] = []
    let files = FileStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("frames-" + UUID().uuidString))
    lazy var store = FrameStore(files: files, values: values)
    lazy var memory = MarketMemory(values: values)
    lazy var drawing = FrameDrawing(
        sanitize: { $0 }, start: { var c = FrameConfig(); c.edition = $0; return c }, mood: { _ in "calm" },
        preview: { StubImage("preview:" + $0.layout, 600 * $1, 1800 * $1) }, full: { StubImage($1 ? "photos" : "empty:" + $0.layout, 1200, 3600) })
    lazy var frames = FramesModel(
        store: store, memory: memory, values: values, drawing: drawing, images: TestImages(), live: LiveFrame(config: { self.live }, use: { self.live = $0 }, hasStickers: { self.stickers }),
        places: FramePlaces(bought: { self.bought }, buy: { self.buys += 1; self.bought! += self.boughtBySheet }, price: { "₩4,900" }), sharing: sharing, system: system, outbox: Outbox(files: files), plan: plan, talk: talk)
    lazy var market = MarketModel(
        service: MarketService(api: APIClient(transport: server, session: AuthSession(transport: server, secrets: MemoryStore()))), memory: memory, frames: frames,
        account: MarketAccount(isSignedIn: { self.signedIn }, signIn: { self.asked.append($0); self.signedIn = self.signsIn; return self.signsIn }, balance: { self.balance },
                               refreshBalance: {}, openWallet: { self.wallet += 1 }), talk: talk, pause: .milliseconds(5))

    nonisolated static let png = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")!
    static var pictureURL: String { "data:image/png;base64," + png.base64EncodedString() }

    @discardableResult func save(_ name: String, _ edit: (inout FrameConfig) -> Void = { _ in }) -> SavedFrame {
        var cfg = FrameConfig()
        cfg.titleText = name
        edit(&cfg)
        let frame = SavedFrame(name: name, cfg: cfg)
        try! store.add(frame)
        return frame
    }
    /// A frame with a picture for the given shapes.
    func saveWithPicture(_ name: String, _ shapes: [String] = ["strip"]) throws -> SavedFrame {
        let id = try store.addPicture(PictureURL(bytes: Self.png)!)
        return save(name) { $0.overlay = .init(); for s in shapes { $0.overlay!.pictures[s] = id } }
    }
    static func item(_ id: String, title: String = "겨울", price: Int = 0, seller: String = "s1", status: String = "live", mine: Bool = false, owned: Bool = false, liked: Bool = false, pictures: Int = 0) -> String {
        #"{"id":"\#(id)","title":"\#(title)","description":"눈","tags":["겨울","가족"],"edition":"bday","layout":"strip","price":\#(price),"sellerName":"민지","sellerKey":"\#(seller)","sales":3,"likes":2,"rating":4.5,"ratingN":2,"pictures":\#(pictures),"status":"\#(status)","version":2,"mine":\#(mine),"thumb":"/market/\#(id)/thumb.jpg?v=2","owned":\#(owned),"liked":\#(liked)}"#
    }
    static func page(_ items: [String], next: Int? = nil) -> String { #"{"items":[\#(items.joined(separator: ","))],"next":\#(next.map(String.init) ?? "null"),"commissionBps":0,"test":false}"# }
    static func detail(_ item: String, reviews: String = "", admin: Bool = false) -> String {
        #"{"item":\#(item),"previewCfg":{"layout":"strip","edition":"bday"},"reviews":[\#(reviews)],"commissionBps":0,"test":false,"admin":\#(admin)}"#
    }
    static func download(_ name: String = "겨울 프레임") throws -> String {
        var file = FrameFile(name: name, cfg: FrameConfig())
        file.version = 2
        let text = String(decoding: try JSONEncoder().encode(try file.json()), as: UTF8.self)
        return #"{"id":"a","name":"겨울","file":\#(text),"version":2}"#
    }
    var lastSaid: String { talk.said.last ?? "" }
}

/// Real PNG bytes, and only real pictures can be opened.
struct TestImages: ImageTools {
    let base = PreviewImageTools()
    func decode(_ data: Data) -> (any CanvasImage)? { PictureURL(bytes: data) == nil ? nil : StubImage("picture", 1200, 1200) }
    func jpeg(_ image: any CanvasImage, quality: Double) -> Data? { Data(repeating: 1, count: Int(image.pixelWidth * 1000 * quality)) }
    func png(_ image: any CanvasImage) -> Data? { MarketStage.png }
    func fitted(_ image: any CanvasImage, side: Int) -> any CanvasImage { image }
    func pixels(_ image: any CanvasImage) -> PixelData { base.pixels(image) }
    func image(_ pixels: PixelData) -> any CanvasImage { base.image(pixels) }
}

@MainActor @Suite struct FramesModelTests {
    let t = MarketStage()

    @Test func showsTheGrid() throws {
        let m = t.frames
        #expect(m.section == .mine && m.cards.isEmpty && m.placeText == nil && m.countText == "0/20개")
        t.save("하나") { $0.edition = "bday"; $0.logo = .init(src: "x"); $0.texts = [.init(id: "a", t: "b")] }
        t.live = t.save("둘").cfg
        t.live.layout = "wide"
        #expect(m.cards.map(\.isInUse) == [true, false])
        #expect(m.cards[1].tags == "생일 · 로고 · 글자 1" && m.cards[1].hasLogo && !m.cards[1].hasPicture)
        #expect(m.shape.id == "wide")
        m.show(count: 6); #expect(m.shape.id == "grid6w")
        m.show(count: 9); #expect(m.shape.id == "grid9")
        m.show(count: 6); #expect(m.shape.id == "grid6")
        #expect((m.preview(of: t.store.frames[0]) as? StubImage)?.name == "preview:grid6")
        m.show(.market)
        #expect(t.values.data("momentcut:market:v1") == Data(#"{"open":true}"#.utf8))
        t.bought = 1
        #expect(m.placeText == "저장할 수 있는 새 프레임 1개")
        t.bought = 0
        #expect(m.placeText == "기본 프레임은 무료, 직접 만든 프레임은 하나에 ₩4,900")
    }

    @Test func opensTheStudio() async throws {
        let m = t.frames, a = t.save("하나")
        m.show(count: 9)
        await m.edit(a)
        guard case .edit(let copy) = m.studio else { Issue.record("not open"); return }
        #expect(copy.id == a.id && copy.cfg.layout == "grid9" && t.store.frame(a.id)?.cfg.layout == "strip")
        m.studioClosed()
        t.live.titleText = "송년회"; t.live.bg = "image"
        await m.newFromCurrent()
        guard case .new(let cfg, let name) = m.studio else { Issue.record("not open"); return }
        #expect(name == "송년회 2" && cfg.bg == "custom" && cfg.mood == "calm")
        await m.newBlank()
        guard case .new(let blank, let blankName) = m.studio else { Issue.record("not open"); return }
        #expect(blankName == "새 프레임 2" && blank.bg == "studio" && blank.bgFx?.c1 == "#f7f1e6" && blank.titleText.isEmpty && !blank.dateOn && !blank.brandOn && blank.titleColor == "#3b2a1a")
        await m.new(from: PRESETS[0])
        guard case .new(let themed, _) = m.studio else { Issue.record("not open"); return }
        #expect(themed.preset == PRESETS[0].id && themed.bg == PRESETS[0].bg)
        m.studioClosed()
        try t.store.delete([a.id])
        await m.edit(a)
        #expect(m.studio == nil && t.lastSaid == "프레임을 찾을 수 없어요")
    }

    @Test func offersTheUnfinishedEdit() async {
        let m = t.frames, a = t.save("하나")
        #expect(m.draftText == nil)
        t.store.saveDraft(FrameDraft(name: "초안", cfg: FrameConfig()))
        #expect(m.draftText?.contains("초안") == true)
        t.talk.answer = false
        await m.edit(a)
        #expect(m.studio == nil && t.store.draft != nil)
        m.resumeDraft()
        guard case .resume = m.studio else { Issue.record("not open"); return }
        m.studioClosed()
        t.talk.answer = true
        await m.discardDraft()
        #expect(t.store.draft == nil)
    }

    @Test func savingTakesAPlace() async {
        let m = t.frames
        t.bought = 0
        #expect(await m.save(FrameConfig(), name: "하나") == nil && t.buys == 1 && t.store.frames.isEmpty)
        #expect(t.lastSaid == "프레임을 구매하면 저장할 수 있어요. 만든 내용은 그대로 있어요.")
        t.boughtBySheet = 1
        let saved = await m.save(FrameConfig(), name: "하나")
        #expect(saved != nil && m.placesLeft == 0 && m.highlighted == saved?.id && t.lastSaid == "\"하나\" 프레임을 저장했어요")
        // Changing it is free.
        var cfg = FrameConfig()
        cfg.titleText = "새 제목"
        #expect(await m.save(cfg, name: "하나", over: saved!.id)?.id == saved!.id && t.buys == 2 && t.store.frames.count == 1)
        t.boughtBySheet = 0
        await m.duplicate(t.store.frames[0])
        #expect(t.store.frames.count == 1 && t.buys == 3)
        await m.delete(t.store.frames[0])
        #expect(m.placesLeft == 1 && t.lastSaid == "지웠어요")
    }

    @Test func changingTheFrameInUseChangesTheNextShoot() async {
        let m = t.frames, a = t.save("하나")
        t.live = a.cfg
        t.live.layout = "square"
        var cfg = a.cfg
        cfg.titleText = "둘"
        _ = await m.save(cfg, name: "하나", over: a.id)
        #expect(t.live.titleText == "둘" && t.live.layout == "square" && t.lastSaid.hasSuffix("다음 촬영에 바로 쓰여요"))
        cfg.edition = "xmas"
        _ = await m.save(cfg, name: "하나", over: a.id)
        #expect(t.live.edition == "basic" && t.lastSaid.contains("그대로예요"))
        #expect(await m.saveAsNew(cfg, name: "하나", original: "하나")?.name == "하나 사본")
    }

    @Test func savesTheCurrentFrameWithoutThePhoto() async {
        t.live.bg = "image"; t.live.titleText = ""
        let saved = await t.frames.saveCurrent(name: " ")
        #expect(saved?.name == "내 프레임 1" && saved?.cfg.bg == "custom" && t.lastSaid == "배경 사진은 저장되지 않아서 단색 배경으로 저장했어요.")
        t.live.titleText = "제목"
        #expect(await t.frames.saveCurrent(name: "")?.name == "제목")
    }

    @Test func asksBeforeTheOldestOfTwentyGoes() async {
        for i in 1...20 { t.save("\(i)") }
        t.talk.answer = false
        #expect(await t.frames.save(FrameConfig(), name: "새것") == nil && t.store.frames.last?.name == "1")
        #expect(t.talk.asked.last?.title == "가장 오래된 \"1\" 프레임을 지우고 저장할까요?")
        t.talk.answer = true
        #expect(await t.frames.save(FrameConfig(), name: "새것") != nil && t.store.frames.count == 20 && t.store.frames.last?.name == "2")
        await t.frames.duplicate(t.store.frames[0])
        #expect(t.lastSaid.hasPrefix("내 프레임은 20개까지 저장돼요."))
    }

    @Test func renamesAndDeletes() async {
        let m = t.frames, a = t.save("하나")
        #expect(!m.rename(a, to: "  ") && t.lastSaid == "이름을 적어 주세요")
        #expect(m.rename(a, to: " 둘 ") && t.store.frames[0].name == "둘")
        await m.duplicate(a)
        #expect(t.store.frames.map(\.name) == ["둘", "둘 (2)"] && t.lastSaid == "복제했어요")
        t.memory.remember("x", frame: a.id, price: 1)
        t.talk.answer = false
        await m.delete(a)
        #expect(t.store.frames.count == 2 && m.paidNames == ["둘"])
        t.talk.answer = true
        await m.delete(a)
        #expect(t.store.frames.map(\.name) == ["둘 (2)"] && m.paidNames.isEmpty)
    }

    @Test func appliesAFrame() async throws {
        let m = t.frames, a = try t.saveWithPicture("그림", ["strip"])
        t.live.layout = "square"
        #expect(await m.use(a) && t.live.layout == "square" && t.live.overlay != nil)
        #expect(t.lastSaid == "\"그림\" 프레임을 적용했어요 (프레임 그림은 세로 모양에만 있어요)")
        t.plan.open = []
        #expect(await m.use(a) && t.live.overlay == nil && t.lastSaid == "로고와 프레임 그림 없이 적용했어요" && t.plan.required.last == .studio)
        let other = t.save("성탄") { $0.edition = "xmas" }
        t.stickers = true; t.talk.answer = false
        #expect(await !m.use(other) && t.live.edition == "basic")
    }

    @Test func exportsAndBringsBack() async throws {
        let m = t.frames, a = try t.saveWithPicture("송년회")
        await m.exportPNG(a)
        let file = (name: try #require(t.sharing.kept.first?.first).name, data: t.sharing.contents[0])
        #expect(file.name == "송년회.momentcut.png" && t.lastSaid == "PNG로 저장했어요 (1200×3600) · 이 파일을 다시 불러오면 고칠 수 있어요")
        // The same frame is not added twice.
        await m.importFile(name: file.name, data: file.data)
        #expect(t.store.frames.count == 1 && t.talk.said.contains("\"송년회\" 프레임은 이미 내 프레임에 있어요") && m.studio != nil)
        m.studioClosed()
        try t.store.delete([a.id])
        await m.importFile(name: file.name, data: file.data, open: false)
        let back = t.store.frames[0]
        #expect(back.id != a.id && back.name == "송년회" && back.cfg.pictureIDs != a.cfg.pictureIDs && t.store.picture(back.cfg.pictureIDs[0]) != nil && m.studio == nil)
        #expect(t.lastSaid == "\"송년회\" 프레임을 불러왔어요")
        t.sharing.keeps = false
        let before = t.talk.said.count
        await m.exportPNG(a, preview: true)
        #expect(t.talk.said.count == before)
    }

    @Test func aNewFrameIsSavedBeforeItsExport() async {
        t.bought = 0; t.boughtBySheet = 1; t.talk.answer = false
        await t.frames.exportPNG(FrameConfig(), name: "새것", id: nil)
        #expect(t.sharing.kept.isEmpty && t.talk.asked.last?.title == "먼저 프레임을 저장해 주세요")
        t.talk.answer = true
        await t.frames.exportPNG(FrameConfig(), name: "새것", id: nil)
        #expect(t.sharing.kept.count == 1 && t.store.frames.count == 1)
        t.bought = 5
        await t.frames.exportCurrentPNG(name: "지금")
        #expect(t.sharing.kept.last?.first?.name == "지금.momentcut.png" && t.store.frames.count == 1)
    }

    @Test func importsOtherFiles() async throws {
        let m = t.frames
        await m.importFile(name: "a.png", data: MarketStage.png)
        guard case .picture(let cfg, _, let picture, nil) = m.studio else { Issue.record("no picture"); return }
        #expect(cfg.layout == "square" && picture == MarketStage.png)
        m.studioClosed()
        await m.importFile(name: "a.txt", data: Data("hello".utf8))
        #expect(m.studio == nil && t.lastSaid == "Moment Cut 프레임 PNG가 아니에요")
        await m.importFile(name: "a.json", data: Data("{}".utf8))
        #expect(t.lastSaid == "Moment Cut 프레임 파일이 아니에요")
        await m.importFile(name: "a.png", data: Data(MarketStage.png.prefix(20)))
        #expect(t.lastSaid == "PNG 파일이 손상돼서 열 수 없어요")
        await m.importFile(name: "a.png", data: Data(count: FramePNG.maxBytes + 1))
        #expect(t.lastSaid == "40MB보다 큰 파일은 불러올 수 없어요")
        await m.importFile(name: "a.json", data: Data(count: FrameFile.maxBytes + 1))
        #expect(t.lastSaid == "24MB보다 큰 파일은 불러올 수 없어요")
        m.importFailed()
        #expect(t.lastSaid == "파일을 읽지 못했어요")
        // Lost pictures are named, the rest comes in.
        await m.importFile(name: "a.json", data: Data(#"{"kind":"momentcut-frame","v":1,"name":"옛 것","cfg":{"titleText":"하나","logo":{"src":"x"},"overlay":{"strip":"ov_abcdef"}}}"#.utf8))
        #expect(t.lastSaid == "로고와 프레임 그림을 읽지 못해서 빼고 불러왔어요" && t.store.frames[0].cfg.titleText == "하나" && t.store.frames[0].cfg.overlay == nil && t.store.frames[0].cfg.logo == nil)
    }

    @Test func sharesACode() async throws {
        let m = t.frames, a = try t.saveWithPicture("송년회")
        let code = try #require(m.copyCode(of: a))
        #expect(t.system.copied == [code] && t.lastSaid == "공유 코드를 복사했어요 · 그림과 로고는 빠져요")
        #expect(await m.importCode(code)?.cfg.titleText == "송년회" && t.store.frames.count == 2 && m.highlighted == t.store.frames[0].id)
        #expect(await m.importCode(" ") == nil && t.lastSaid == "공유 코드를 붙여 넣어 주세요")
        #expect(await m.importCode("MC2.xx") == nil && t.lastSaid == "올바른 공유 코드가 아니에요")
        _ = m.copyCurrentCode(name: "")
        #expect(ShareCode.read(t.system.copied.last!)?.name == "공유 프레임")
    }
}
