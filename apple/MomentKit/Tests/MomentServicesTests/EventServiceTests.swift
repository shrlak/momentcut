import Foundation
import MomentEngine
import Testing
@testable import MomentServices
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private let albumID = "AbCdEfGhIjKlMnOpQrSt_-", photoID = "0123456789abcDE_"
private func folder() -> FileStore { FileStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("event-\(UUID())")) }

@Suite struct EventWireTests {
    /// A server where the person is logged in.
    private func setUp() async throws -> (FakeServer, OnlineAlbumService) {
        let server = FakeServer()
        server.on("accounts:signUp", 200, #"{"idToken":"T1","refreshToken":"R1","expiresIn":"3600","localId":"u1"}"#)
        return (server, OnlineAlbumService(api: APIClient(transport: server, session: AuthSession(transport: server, secrets: MemoryStore()))))
    }
    private func body(_ request: URLRequest?) -> [String: String]? { request?.httpBody.flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } }

    @Test func createsAnAlbum() async throws {
        let (server, service) = try await setUp()
        server.on("/v1/album-create", 200, #"{"albumId":"\#(albumID)","expiresAt":1806300000000,"viewUrl":null,"maxPhotos":300}"#)
        let album = try await service.create(title: "우리", kind: .wedding, date: "2026-12-25", phrase: "문구")
        #expect(album.id == albumID && album.expiresAt == 1806300000000)
        #expect(album.viewUrl == "https://shrlak.github.io/momentcut/?album=" + albumID)
        let sent = server.requests.last
        #expect(sent?.httpMethod == "POST" && sent?.url?.absoluteString == AppConfig.apiBase.absoluteString + "/v1/album-create")
        #expect(body(sent) == ["title": "우리", "eventType": "wedding", "date": "2026-12-25", "phrase": "문구"])
        #expect(sent?.value(forHTTPHeaderField: "Authorization") == "Bearer T1")
    }

    @Test func uploadsWithMoreTime() async throws {
        let (server, service) = try await setUp()
        server.on("/v1/album-upload", 200, #"{"photoId":"\#(photoID)","w":1,"h":1,"count":1}"#)
        #expect(try await service.upload(Data([0xff, 0xd8, 0xff]), to: albumID) == photoID)
        let sent = server.requests.last
        #expect(sent?.url?.absoluteString.hasSuffix("/v1/album-upload?album=" + albumID) == true && sent?.timeoutInterval == 60)
        #expect(sent?.value(forHTTPHeaderField: "Content-Type") == "image/jpeg" && sent?.httpBody == Data([0xff, 0xd8, 0xff]))
    }

    @Test(arguments: [("bad_request", 400), ("auth", 401), ("account_required", 403), ("not_found", 404), ("album_full", 409), ("too_many_albums", 409), ("expired", 410), ("too_large", 413),
                      ("rate_limited", 429), ("daily_limit", 429), ("storage_busy", 503), ("not_configured", 503), ("storage_full", 507)])
    func passesErrorsOn(code: String, status: Int) async throws {
        let (server, service) = try await setUp()
        server.on("securetoken", 200, #"{"id_token":"T2","refresh_token":"R2","expires_in":"3600"}"#)
        server.on("/v1/album-", status, #"{"error":"\#(code)","message":"x","retryAfter":7}"#)
        await #expect { try await service.create(title: "", kind: .other, date: "", phrase: "") } throws: { ($0 as? APIError)?.code == code }
        await #expect { try await service.upload(Data([0xff]), to: albumID) } throws: { ($0 as? APIError)?.code == code && ($0 as? APIError)?.retryAfter == 7 }
        await #expect { _ = try await service.view(albumID) } throws: { ($0 as? APIError)?.status == status }
        await #expect { _ = try await service.mine() } throws: { ($0 as? APIError)?.code == code }
        if code == "not_found" { try await service.delete(album: albumID) } else {
            await #expect { try await service.delete(album: albumID) } throws: { ($0 as? APIError)?.code == code }
        }
    }

    @Test func deletesAlbumsAndSinglePhotos() async throws {
        let (server, service) = try await setUp()
        server.on("/v1/album-delete", 200, #"{"ok":true}"#)
        try await service.delete(album: albumID)
        #expect(body(server.requests.last) == ["albumId": albumID])
        try await service.delete(album: albumID, photo: photoID)
        #expect(body(server.requests.last) == ["albumId": albumID, "photoId": photoID])
    }

    /// Nobody is told that a public album is gone when that is not certain.
    @Test(arguments: [(200, "not_owner"), (500, "server"), (404, "")]) func notFoundIsCheckedBeforeAnAlbumCountsAsDeleted(_ status: Int, _ code: String) async throws {
        let (server, service) = try await setUp()
        server.on("/v1/album-delete", 404, #"{"error":"not_found"}"#)
        server.on("/v1/album-view", status, status == 200 ? #"{"album":{"id":"\#(albumID)"},"photos":[]}"# : "{}")
        do { try await service.delete(album: albumID); #expect(code.isEmpty) } catch { #expect((error as? APIError)?.code == code) }
    }

    @Test func listsTheAccountsAlbums() async throws {
        let (server, service) = try await setUp()
        server.on("/v1/album-mine", 200, #"{"albums":[{"id":"\#(albumID)","title":"가","eventType":"club","date":"","phrase":"","count":3,"createdAt":1,"expiresAt":2000,"viewUrl":"https://x.y/?album=1"}]}"#)
        let album = try #require(try await service.mine().first)
        #expect(album.kind == .club && album.count == 3 && album.expiresAt == Date(timeIntervalSince1970: 2) && album.link == "https://x.y/?album=1")
    }

    @Test func guestsNeedNoLogin() async throws {
        let (server, service) = try await setUp()
        server.on("/v1/album-view", 200, #"{"album":{"id":"\#(albumID)","title":"가","eventType":"wedding","date":"2026-12-25","phrase":"나","count":1,"createdAt":1,"expiresAt":2},"photos":[{"id":"\#(photoID)","w":10,"h":20,"ts":3000,"path":"/album/x/y.jpg"},{"id":"bad"}],"owner":false}"#)
        server.on("/album/\(albumID)/\(photoID).jpg", 200, "jpeg")
        let (album, photos) = try await service.view(albumID)
        #expect(album.title == "가" && photos == [.init(id: photoID, width: 10, height: 20, date: Date(timeIntervalSince1970: 3))])
        #expect(try await service.picture(photoID, of: albumID) == Data("jpeg".utf8))
        #expect(server.count("accounts") == 0 && server.requests.allSatisfy { $0.value(forHTTPHeaderField: "Authorization") == nil })
    }

    @Test func readsAlbumLinks() {
        let link = OnlineAlbumService.link(albumID)
        #expect(OnlineAlbumService.albumID(in: " " + link + "\n") == albumID)
        #expect(OnlineAlbumService.albumID(in: link + "&get=1") == nil && OnlineAlbumService.albumID(in: link + "&join=1") == nil)
        #expect(OnlineAlbumService.albumID(in: "https://shrlak.github.io/momentcut/?album=short") == nil)
        #expect(OnlineAlbumService.link("x", server: "http://no") == "https://shrlak.github.io/momentcut/?album=x")
    }

    @Test func shrinksPicturesInTheWebsitesSteps() throws {
        let small = Data([0xff, 0xd8, 0xff]) + Data(count: 100)
        #expect(try OnlineAlbumService.jpeg(from: small, sides: (9, 9)) { _, _ in nil } == small)
        var tries: [(Int, Double)] = []
        #expect(throws: APIError("too_large")) { try OnlineAlbumService.jpeg(from: Data([0x89]), sides: (1200, 3600)) { tries.append(($0, $1)); return Data(count: 700_000) } }
        #expect(tries.map(\.0) == [2400, 2400, 2400, 2400, 1968, 1614, 1323, 1085])
        #expect(tries.map { ($0.1 * 100).rounded() } == [90, 82, 74, 66, 66, 66, 66, 66])
    }
}

extension FrameTextTests {
@Suite struct EventFrameTests {
    private struct Case: Decodable {
        struct Spec: Decodable { let type, name, date, phrase, hashtag, monogram, bg, accent: String; let logo: String? }
        let ed: String, spec: Spec, layout: String, cfg: FrameConfig
    }
    @Test func makesTheWebsitesFrames() throws {
        var data = Data(eventWebFrames.utf8)
        if let all = ProcessInfo.processInfo.environment["EVENT_FRAMES"] { data = try Data(contentsOf: URL(fileURLWithPath: all)) }
        for c in try JSONDecoder().decode([Case].self, from: data) {
            var spec = EventSpec(kind: EventKind(rawValue: c.spec.type)!, name: c.spec.name)
            spec.date = c.spec.date; spec.phrase = c.spec.phrase; spec.hashtag = c.spec.hashtag; spec.monogram = c.spec.monogram
            spec.background = c.spec.bg; spec.accent = c.spec.accent; spec.logo = c.spec.logo
            #expect(EventFrame.config(spec, edition: c.ed, layout: c.layout) == c.cfg)
        }
    }
    /// The website makes a 크리스마스 frame here.
    @Test func otherEditionsGetAPlainFrame() {
        for edition in ["bday", "val", "grad", "xmas"] { #expect(EventFrame.config(EventSpec(kind: .club, name: "가"), edition: edition, layout: "wide").edition == "basic") }
    }
    @Test func cleansTextsLikeTheWebsite() {
        #expect(("  <b>가  나</b>\n").oneLine(22) == "b 가 나 /b" && String(repeating: "x", count: 40).oneLine(28).count == 28)
        #expect(EventText.hashtag("##우리 의날") == "우리의날")
        #expect(EventText.date("2026-1-2").isEmpty && EventText.dotted("2026-12-25") == "2026.12.25")
        #expect(EventText.hex("#ABCDEF", or: "#000000") == "#abcdef" && EventText.hex("red", or: "#000000") == "#000000")
        #expect(EventText.fileName("민지 / 준호: 1") == "민지-준호-1" && EventText.fileName("??") == "momentcut")
    }
}
}

@Suite struct EventZipTests {
    @Test func writesTheWebsitesBytes() throws {
        let files = folder(), url = files.url("a.zip")
        try files.write(Data(), "a.zip")
        let zip = try ZipWriter(url), calendar = Calendar(identifier: .gregorian)
        try zip.add("민지-001.jpg", Data([1, 2, 3]), date: calendar.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 13, minute: 5, second: 7))!)
        try zip.add("b.jpg", Data(repeating: 7, count: 300), date: calendar.date(from: DateComponents(year: 1970, month: 1, day: 2, hour: 3, minute: 4, second: 5))!)
        try zip.finish()
        #expect(try Data(contentsOf: url).map { String(format: "%02x", $0) }.joined() == eventWebZip)
    }
}

@MainActor @Suite struct EventStoreTests {
    private let values = MemoryStore(), secrets = MemoryStore(), files = folder()
    private func make(_ now: @escaping () -> Date = Date.init) -> EventStore { EventStore(store: values, secrets: secrets, files: files, now: now) }
    private func event(_ name: String = "가") -> EventRecord { EventRecord(EventSpec(kind: .wedding, name: name), frameID: "f") }

    @Test func modeSurvivesARestart() {
        let store = make()
        store.turnOn(pin: "0427", idle: 30, edition: "bday", cfg: FrameConfig(), background: Data([1]))
        let again = make()
        #expect(again.mode == store.mode && again.mode.on && again.mode.lock && again.mode.idle == 30 && again.mode.edition == "bday" && again.lockedBackground == Data([1]))
        #expect(String(decoding: values.data("momentcut:event")!, as: UTF8.self).contains("fnv") == false)
        again.usePrinter("p"); again.turnOff()
        let off = make().mode
        #expect(!off.on && off.idle == 30 && off.lock && off.cfg == nil && off.printer == "p" && again.lockedBackground == nil)
        #expect(again.check(pin: "0427") == .wrong)
    }
    @Test func withoutAPinTheModeIsOff() {
        make().turnOn(pin: "1111", idle: 45, edition: "basic", cfg: nil)
        #expect(make().mode.idle == 60)
        secrets.setSecret(nil, for: "momentcut:event-pin")
        #expect(!make().mode.on)
    }
    @Test func fiveWrongPinsLockFor30Seconds() {
        var time = Date(timeIntervalSince1970: 1000)
        let store = make { time }
        store.turnOn(pin: "1234", idle: 60, edition: "basic", cfg: nil)
        for _ in 0..<4 { #expect(store.check(pin: "0000") == .wrong) }
        // A restart does not reset the count.
        let again = make { time }
        #expect(again.check(pin: "0000") == .locked && again.check(pin: "1234") == .locked)
        time += 31
        #expect(again.check(pin: "0000") == .wrong && again.check(pin: "1234") == .right)
        #expect(EventStore.isPin("0427") && !EventStore.isPin("42") && !EventStore.isPin("12a4"))
    }
    @Test func onlyOneEventCollects() {
        let store = make(), a = event("a"), b = event("b")
        store.add(a); store.add(b)
        store.setCollecting(a.id, true); store.setCollecting(b.id, true)
        #expect(store.collecting?.id == b.id && make().collecting?.id == b.id && make().events.map(\.name) == ["b", "a"])
        store.setCollecting(a.id, false)
        #expect(store.collecting?.id == b.id)
        store.setCollecting(b.id, false)
        #expect(store.collecting == nil)
    }
    @Test func readsDamagedEvents() {
        values.set(Data(#"{"events":[{"id":"abcd1234","type":"nope","name":"","bg":"red","album":{"id":"\#(albumID)","expiresAt":9,"viewUrl":"http://x"},"uploaded":{"p_1":"\#(photoID)","p_2":"bad"}},{"id":"!"},3]}"#.utf8), for: "momentcut:eventkit")
        let events = make().events
        #expect(events.count == 1 && events[0].type == .other && events[0].name == "기타" && events[0].bg == "#1c2147" && events[0].autoUpload)
        #expect(events[0].album == .init(id: albumID, expiresAt: 9, viewUrl: "") && events[0].uploaded == ["p_1": photoID])
    }
    @Test func keepsPhotosAsFiles() async throws {
        let store = make(), e = event()
        store.add(e)
        let one = try #require(try await store.addPhoto(Data([0xff, 0xd8, 0xff]), thumbnail: Data([1]), width: 1, height: 2, edition: "basic", via: .event, to: e.id))
        let two = try #require(try await store.addPhoto(Data([0x89, 0x50, 0x4e, 0x47]), thumbnail: nil, width: 1, height: 2, edition: "basic", via: .guest, to: e.id))
        #expect(make().photos(e.id) == [two, one] && store.url(two, of: e.id).pathExtension == "png")
        store.update(e.id) { $0.uploaded[one.id] = photoID }
        store.removePhoto(one.id, of: e.id)
        #expect(store.photos(e.id) == [two] && store.event(e.id)?.toDelete == [photoID] && store.event(e.id)?.uploaded.isEmpty == true)
        #expect(!FileManager.default.fileExists(atPath: store.url(one, of: e.id).path))
        store.remove(e.id)
        #expect(files.names(in: "events").isEmpty)
        #expect(try await store.addPhoto(Data([1]), thumbnail: nil, width: 1, height: 1, edition: "", via: .event, to: e.id) == nil)
    }
    @Test func recoveryKeepsShotsUpToAGap() throws {
        let store = RecoveryStore(files: files)
        #expect(store.load() == nil)
        let session = RecoveryStore.Session(edition: "basic", cfg: FrameConfig(), selected: [1], stickers: [Sticker(x: 0.5, y: 0.5, s: 70)], ts: 5)
        try store.save(session)
        for i in [0, 1, 3] { try store.save(shot: i, Data([UInt8(i)])) }
        let loaded = try #require(store.load())
        #expect(loaded.count == 2 && loaded.session.selected == [1] && loaded.session.stickers.count == 1 && store.shot(1) == Data([1]))
        store.clear()
        #expect(store.load() == nil && store.shot(0) == nil)
    }
}
