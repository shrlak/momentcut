import Foundation
import MomentEngine
import Testing
@testable import MomentServices
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// The expected values with a hash or a list come from the website's own code, run in Node.

private let id22 = "AAAAAAAAAAAAAAAAAAAAAA"
private let jpeg = Data([255, 216, 1, 2, 3, 255, 217])
/// FNV-1a, to compare a whole file with the website's.
private func fnv(_ data: Data) -> String { String(data.reduce(UInt64(0xcbf29ce484222325)) { ($0 ^ UInt64($1)) &* 0x100000001b3 }, radix: 16) }
private func folder() -> FileStore { FileStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("ks-" + UUID().uuidString)) }
private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date { Day.calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))! }
private func json(_ request: URLRequest?) -> NSDictionary { ((try? JSONSerialization.jsonObject(with: request?.httpBody ?? Data())) as? NSDictionary) ?? [:] }

private func server(login: Bool = true) async throws -> (FakeServer, APIClient) {
    let server = FakeServer()
    server.on("accounts:signUp", 200, #"{"idToken":"T1","refreshToken":"R1","expiresIn":"3600","localId":"u1"}"#)
    let api = APIClient(transport: server, session: AuthSession(transport: server, secrets: MemoryStore()))
    if login { _ = try await api.session.token() }
    return (server, api)
}

@Suite struct KeepsakeFormatTests {
    @Test func cleansTextLikeTheWebsite() {
        #expect(("  a <b>  c\n\td ").oneLine(20) == "a b c d")
        #expect(("가\u{3000}나\u{a0}다").oneLine(10) == "가 나 다")
        #expect(("1234567 9").oneLine(8) == "1234567")
        // The website would keep 2 of 3 characters here as well.
        #expect(("𠮷𠮷𠮷").oneLine(4) == "𠮷𠮷")
        // An emoji that no longer fits goes as a whole; the website leaves half of it.
        #expect(("abc💛").oneLine(4) == "abc")
    }
    @Test func writesDatesInTheLanguageOfTheApp() {
        let d = date(2026, 12, 29, 15)
        #expect(AppText.day(d, language: .ko) == "2026년 12월 29일" && AppText.day(d, language: .en) == "Dec 29, 2026")
        #expect(AppText.stamp(d) == "20261229-150000" && AppText.clock(7400) == "0:07" && AppText.clock(59600) == "1:00")
        #expect(AppText.size(1_234_000_000) == "1.2GB" && AppText.size(34_400_000) == "34MB" && AppText.size(3) == "1KB")
    }
    @Test func linksAreTheWebsitesAndComeBack() {
        #expect(KeepsakeLink.message(id22).url.absoluteString == "https://shrlak.github.io/momentcut/?msg=" + id22)
        #expect(KeepsakeLink.gift(id22).url.absoluteString == "https://shrlak.github.io/momentcut/?gift=" + id22)
        for link in [KeepsakeLink.message(id22), .gift(id22), .capsule("tc_1")] { #expect(KeepsakeLink(link.url) == link) }
        #expect(KeepsakeLink(URL(string: "https://shrlak.github.io/momentcut/?capsule=tc_1")!) == .capsule("tc_1"))
        #expect(KeepsakeLink(URL(string: "https://example.com/momentcut/?msg=" + id22)!) == nil)
        #expect(KeepsakeLink.isServerID(id22) && !KeepsakeLink.isServerID("short") && !KeepsakeLink.isServerID(String(id22.dropLast()) + "/"))
    }
    @Test func capsuleDaysCountWholeDays() {
        #expect(Day.nextYear(after: date(2028, 2, 29)).description == "2029-02-28" && Day.nextYear(after: date(2026, 12, 29, 23)).description == "2027-12-29")
        let due = Day(date(2027, 12, 29))
        #expect(due.daysLeft(from: date(2027, 12, 28, 23)) == 1 && due.daysLeft(from: date(2027, 12, 29, 0)) == 0 && due.daysLeft(from: date(2028, 1, 2)) == -4)
    }
    @Test func giftFileIsTheWebsitesByteForByte() {
        let ko = GiftFile.html(jpeg: jpeg, width: 1200, height: 3600, cover: .snow, note: "%SRC% 또 찍자 💛 \\ </script>\n끝", from: "지민 & \"민수\"", english: false)
        let en = GiftFile.html(jpeg: jpeg, width: 600, height: 600, cover: .gold, note: "", from: "", english: true)
        try? ko.write(to: FileManager.default.temporaryDirectory.appendingPathComponent("ks-gift.html"))
        #expect(ko.count == 12609 && fnv(ko) == "1de9f3024454b28b" && en.count == 12469 && fnv(en) == "5926c9a9f8a1d6c0")
    }
    @Test func albumPDFIsTheWebsitesByteForByte() {
        let pdf = JPEGPDF.make([Data([1, 2, 3]), Data([200, 10])].map { .init(jpeg: $0, pixels: (1240, 1754), points: (420, 595)) }, title: "우리 💛 · Moment Cut")
        #expect(pdf.count == 1316 && fnv(pdf) == "7c2b5c242d8cc1f8")
        #expect(AlbumLayout.fileName("우리  가족/여행") == "우리-가족-여행" && AlbumLayout.fileName("a:b*c") == "a-b-c" && AlbumLayout.fileName(String(repeating: "가", count: 40)).count == 30)
    }
    @Test func calendarLinesFoldLikeTheWebsites() {
        let lines = ["SUMMARY:" + CalendarEvent.escaped("a,b;c\\d\n가나다"), "DESCRIPTION:" + CalendarEvent.escaped(String(repeating: "가", count: 60) + "💛끝")]
        #expect(fnv(Data(lines.map(CalendarEvent.folded).joined(separator: "\r\n").utf8)) == "47cf391988649e59")
        let event = CalendarEvent(uid: "tc_1@momentcut", title: "T", notes: "N", url: URL(string: "momentcut://capsule/tc_1")!, day: Day(date(2027, 12, 31)), alarmText: "A")
        let text = String(decoding: event.ics(now: Date(timeIntervalSince1970: 0)), as: UTF8.self)
        #expect(text.contains("DTSTAMP:19700101T000000Z\r\nDTSTART;VALUE=DATE:20271231\r\nDTEND;VALUE=DATE:20280101\r\n") && text.contains("TRIGGER:PT10H\r\nEND:VALARM\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n"))
    }
    @Test func messagePlateStandsWhereTheWebsitePutsIt() {
        let expected = """
        600 1800 right normal 440 1614 150 176
        600 1800 right large 390 1556 200 234
        600 1800 left normal 10 1614 150 176
        600 1800 left large 10 1556 200 234
        1820 505 right normal 1660 319 150 176
        1820 505 right large 1610 261 200 234
        1820 505 left normal 10 319 150 176
        1820 505 left large 10 261 200 234
        1200 1200 right normal 1036 1010 150 176
        1200 1200 right large 986 952 200 234
        1200 1200 left normal 14 1010 150 176
        1200 1200 left large 14 952 200 234
        1200 1600 right normal 1036 1410 150 176
        1200 1600 right large 986 1352 200 234
        1200 1600 left normal 14 1410 150 176
        1200 1600 left large 14 1352 200 234
        300 900 right normal 170 750 120 140
        300 900 right large 170 750 120 140
        300 900 left normal 10 750 120 140
        300 900 left large 10 750 120 140
        """
        var lines: [String] = []
        for (w, h) in [(600.0, 1800.0), (1820, 505), (1200, 1200), (1200, 1600), (300, 900)] {
            for corner in [MessagePlate.Corner.right, .left] { for size in MessagePlate.Size.allCases {
                let p = MessagePlate(width: w, height: h, corner: corner, size: size, url: KeepsakeLink.message(id22).url, kind: .voice)
                lines.append([w, h].map { "\(Int($0))" }.joined(separator: " ") + " \(corner.rawValue) \(size.rawValue) " + [p.x, p.y, p.w, p.h].map { "\(Int($0))" }.joined(separator: " "))
            } }
        }
        #expect(lines.joined(separator: "\n") == expected)
        #expect(abs(MessagePlate.Size.normal.centimetres - 1.27) < 0.001 && abs(MessagePlate.Size.large.centimetres - 1.693) < 0.001)
    }
    @Test func cardTemplatesAreTheWebsites() {
        let lines = CardKind.allCases.flatMap { k in CardTemplate.all(k).map { [k.rawValue, $0.id, $0.korean, $0.paper, $0.ink, $0.accent, $0.motif, $0.title, $0.line, $0.message].joined(separator: "|") } }
        #expect(lines.count == 13 && fnv(Data(lines.joined(separator: "\n").utf8)) == "b276e3927dec152d")
        var card = CardDesign(edition: "bday")
        #expect(card.kind == .invite && card.tpl == "party" && card.text(.title) == card.template.text(.title))
        card.setOwn(.title, String(repeating: "가", count: 30))
        #expect(card.own(.title).count == 24 && card.text(.title) == card.own(.title))
        #expect(CardPage.sheetOut.pixels(.invite) == (3000, 2100) && CardPage.front.pixels(.postcard) == (1800, 1200))
    }
    @Test func splitsLongAlbumPictures() {
        // 960 wide → a strip of 600×1800 becomes 2880 high; four fit (300 + 4·2990 + 140), the fifth starts a new picture.
        let parts = AlbumLayout.longImages(Array(repeating: (600, 1800), count: 6))
        #expect(parts.map(\.photos.count) == [4, 2] && parts[0].height == 300 + 4 * 2990 + 140 && parts[1].height == 160 + 2 * 2990 + 140)
        #expect(parts[1].photos[0].index == 4 && parts[1].photos[0].box == .init(x: 60, y: 160, w: 960, h: 2880))
        let page = AlbumLayout.pagePhoto(width: 600, height: 1800), width: Double = 1334.0 / 3
        #expect(page.w == width && page.h == 1334 && page.x == (1240 - width) / 2 && page.y == 120)
    }
}

@Suite struct KeepsakeServerTests {
    @Test func uploadsAMessage() async throws {
        let (server, api) = try await server(), messages = MessageService(api: api)
        server.on("message-create", 200, #"{"id":"\#(id22)","kind":"voice","mime":"audio/mp4","size":7,"durationMs":12000,"createdAt":1,"expiresAt":2}"#)
        server.on("message-photo", 200, #"{"ok":true,"photo":true}"#)
        server.on("message-delete", 200, #"{"ok":true}"#)
        let made = try await messages.create(.voice, durationMs: 12000, data: jpeg, mime: "audio/mp4")
        let sent = server.requests.last!
        #expect(made.id == id22 && made.isPlayableHere && made.fileExtension == "m4a" && made.expiresAt == 2)
        #expect(sent.url!.absoluteString.hasSuffix("/v1/message-create?kind=voice&dur=12000") && sent.httpMethod == "POST" && sent.httpBody == jpeg)
        #expect(sent.value(forHTTPHeaderField: "Content-Type") == "audio/mp4" && sent.value(forHTTPHeaderField: "Authorization") == "Bearer T1")
        try await messages.setPhoto(jpeg, for: id22)
        #expect(server.requests.last!.url!.absoluteString.hasSuffix("/v1/message-photo?id=" + id22) && server.requests.last!.value(forHTTPHeaderField: "Content-Type") == "image/jpeg")
        try await messages.setPhoto(nil, for: id22)
        #expect(server.requests.last!.httpBody?.isEmpty != false)
        try await messages.delete(id22)
        #expect(server.requests.last!.url!.path == "/v1/message-delete" && json(server.requests.last) == ["id": id22])
    }
    @Test func listsMessagesAndToleratesABrokenOne() async throws {
        let (server, api) = try await server()
        server.on("message-list", 200, #"{"messages":[{"id":"\#(id22)","kind":"video","mime":"video/webm","size":1,"durationMs":900,"createdAt":5,"expiresAt":6,"photo":false},{"id":3}],"limits":{"voiceSec":30}}"#)
        let answer = try await MessageService(api: api).list()
        #expect(answer.messages.count == 1 && !answer.messages[0].isPlayableHere && answer.messages[0].fileExtension == "webm")
        #expect(answer.limits.voiceSec == 30 && answer.limits.videoSec == 15 && answer.limits.bytes(.video) == 3072 * 1024)
    }
    @Test func lookingAtListsMakesNoAccount() async throws {
        let (server, api) = try await server(login: false)
        #expect(try await MessageService(api: api).list().messages.isEmpty)
        #expect(try await GiftService(api: api).mine().isEmpty && server.requests.isEmpty)
    }
    @Test func opensAMessageWithoutLogin() async throws {
        let (server, api) = try await server(login: false), messages = MessageService(api: api)
        server.on("/info", 200, #"{"id":"\#(id22)","kind":"voice","mime":"audio/webm","durationMs":900,"createdAt":5,"expiresAt":6,"photo":true}"#)
        server.on("/photo", 200, "P")
        server.on("/m/" + id22, 200, "SOUND")
        #expect(try await messages.open(id22).photo == true)
        #expect(try await messages.photo(id22) == Data("P".utf8))
        #expect(try await messages.recording(id22) == Data("SOUND".utf8))
        #expect(server.count("accounts") == 0 && server.requests.allSatisfy { $0.httpMethod == "GET" && $0.value(forHTTPHeaderField: "Authorization") == nil })
    }
    @Test func makesAndReadsGifts() async throws {
        let (server, api) = try await server(), gifts = GiftService(api: api)
        server.on("gift-create", 200, #"{"giftId":"\#(id22)","expiresAt":99,"viewUrl":"x"}"#)
        server.on("gift-view", 200, #"{"gift":{"id":"\#(id22)","note":"안녕","from":"지민","cover":"rose","w":600,"h":1800,"createdAt":1,"expiresAt":2,"opened":false},"path":"/gift/x.jpg","owner":true}"#)
        server.on("gift-mine", 200, #"{"gifts":[{"id":"\#(id22)","note":"","from":"","cover":"new","w":0,"h":0,"createdAt":1,"expiresAt":2,"opened":true,"viewUrl":"x"}]}"#)
        server.on("gift-delete", 200, #"{"ok":true}"#)
        let made = try await gifts.create(jpeg: jpeg, cover: .rose, note: "또 찍자 & 웃자", from: "")
        #expect(made.id == id22 && made.expiresAt == 99)
        #expect(server.requests.last!.url!.absoluteString.hasSuffix("/v1/gift-create?cover=rose&note=%EB%98%90%20%EC%B0%8D%EC%9E%90%20%26%20%EC%9B%83%EC%9E%90"))
        #expect(try await gifts.view(id22).cover == .rose && json(server.requests.last) == ["giftId": id22])
        _ = try await gifts.view(id22, opened: true)
        #expect(json(server.requests.last) == ["giftId": id22, "opened": true] && server.requests.last!.value(forHTTPHeaderField: "Authorization") == "Bearer T1")
        let mine = try await gifts.mine()
        #expect(mine[0].cover == .gold && mine[0].w == 1 && mine[0].opened)
        try await gifts.delete(id22)
        #expect(server.requests.last!.url!.path == "/v1/gift-delete" && json(server.requests.last) == ["giftId": id22])
    }
    @Test func opensAGiftWithoutMakingAnAccount() async throws {
        let (server, api) = try await server(login: false)
        server.on("gift-view", 200, #"{"gift":{"id":"\#(id22)"}}"#)
        server.on("gift/" + id22 + ".jpg", 200, "JPEG")
        #expect(try await GiftService(api: api).view(id22).id == id22)
        #expect(try await GiftService(api: api).picture(id22) == Data("JPEG".utf8) && server.count("accounts") == 0)
    }
    @Test func everyErrorHasItsWords() {
        for code in ["not_configured", "daily_cap", "rate_limited", "storage_full", "too_many", "too_large", "bad_type", "timeout", "network", "auth"] {
            #expect(MessageService.text(for: APIError(code)) != MessageService.text(for: APIError("server")))
        }
        for code in ["not_configured", "network", "timeout", "rate_limited", "daily_limit", "storage_full", "too_large", "too_many", "not_found", "auth"] {
            #expect(GiftService.text(for: APIError(code)) != GiftService.text(for: APIError("storage_busy")))
        }
        #expect(MessageService.text(for: APIError("timeout")) == MessageService.text(for: APIError("network")))
    }
}

@MainActor @Suite struct KeepsakeStoreTests {
    @discardableResult func add(_ library: Library, _ via: String = "save", owner: String? = nil) throws -> GalleryPhoto {
        try library.add(Data("photo".utf8), thumbnail: Data("t".utf8), width: 1200, height: 3600, layout: "strip", edition: "basic", via: via, owner: owner)
    }
    /// The names of received files come from another device.
    @Test func outgoingFilesNeverLeaveTheirFolder() throws {
        let files = folder(), outbox = Outbox(files: files)
        for (name, safe) in [("../../etc/x.png", "_.._etc_x.png"), ("..", "momentcut"), ("", "momentcut"), ("a/b\\c:d.jpg", "a_b_c_d.jpg"), ("우리 앨범.pdf", "우리 앨범.pdf"), (".hidden", "hidden")] {
            let file = try outbox.put(Data("x".utf8), name: name, type: "image/png")
            #expect(file.name == safe && files.names(in: "outbox").contains(safe) && file.url.deletingLastPathComponent().lastPathComponent == "outbox")
        }
        let long = try outbox.only(Data("x".utf8), name: String(repeating: "가", count: 300) + ".png", type: "image/png")
        #expect(long.name.utf8.count <= 200 && long.name.hasSuffix("가.png") && files.names(in: "outbox") == [long.name])
    }
    @Test func keepsPhotosAcrossARestart() throws {
        let files = folder(), library = Library(files: files)
        let a = try add(library), b = try add(library)
        #expect(library.photos.map(\.id) == [b.id, a.id] && b.ts > a.ts && a.id.hasPrefix("p_"))
        let again = Library(files: files)
        #expect(again.photos == library.photos && again.data(a) == Data("photo".utf8) && again.thumbnail(a) == Data("t".utf8) && again.bytes > 0)
        #expect(try again.remove([a.id]) == 1)
        #expect(again.data(a) == nil && again.photos.map(\.id) == [b.id])
    }
    @Test func everyAccountHasItsOwnGallery() throws {
        let library = Library(files: folder())
        try add(library); try add(library, owner: "ev:1")
        library.owner = Library.owner(of: User(id: "u9", isAnonymous: false))
        #expect(library.owner == "u:u9" && library.photos.isEmpty && Library.owner(of: User(id: "x", isAnonymous: true)) == "local" && Library.owner(of: nil) == "local")
        #expect(try library.move(from: "local", to: "u:u9") == 1)
        #expect(library.photos.count == 1 && library.all.count == 2)
        try library.removeAll()
        #expect(library.all.isEmpty)
    }
    @Test func stopsAt600AndNeverWritesOverAnUnreadableList() throws {
        let files = folder(), library = Library(files: files)
        for _ in 0..<3 { try add(library) }
        let one = library.all[0]
        try files.write(JSONEncoder().encode((0..<600).map { _ in one }), "gallery/index.json")
        library.reload()
        #expect(throws: LibraryError.full) { try add(library) }
        try files.write(Data("broken".utf8), "gallery/index.json")
        let broken = Library(files: files)
        #expect(!broken.isReadable)
        #expect(throws: LibraryError.unreadable) { try add(broken) }
        #expect(files.read("gallery/index.json") == Data("broken".utf8))
    }
    @Test func albumsFollowTheirPhotos() throws {
        let files = folder(), library = Library(files: files), store = MemoryStore(), albums = AlbumStore(store: store, library: library)
        let a = try add(library), b = try add(library)
        let trip = albums.create(name: "  우리\n여행 ", cover: "✈️", photos: [a.id, b.id]), odd = albums.create(name: "x", cover: "?")
        #expect(trip.name == "우리 여행" && odd.emoji == "📚" && albums.photos(in: trip.id).map(\.id) == [a.id, b.id])
        // The website's format.
        let saved = try JSONSerialization.jsonObject(with: store.data("momentcut:ouralbum:v1")!) as! [String: Any]
        #expect((saved["tags"] as! [String: [String]])[a.id] == [trip.id] && (saved["groups"] as! [[String: Any]])[0]["emoji"] as? String == "✈️")
        albums.put(a.id, in: odd.id, true); albums.put(a.id, in: trip.id, false)
        #expect(albums.contains(a.id, in: odd.id) && !albums.contains(a.id, in: trip.id))
        try library.remove([b.id]); albums.forgetDeletedPhotos()
        #expect(albums.photos(in: trip.id).isEmpty && albums.album(trip.id) != nil)
        try library.move(from: "local", to: "u:1"); albums.move(from: "local", to: "u:1"); library.owner = "u:1"
        #expect(AlbumStore(store: store, library: library).photos(in: odd.id).map(\.id) == [a.id])
        // A gallery that cannot be read must not empty the albums.
        try files.write(Data("broken".utf8), "gallery/index.json")
        let broken = AlbumStore(store: store, library: Library(files: files)); broken.forgetDeletedPhotos()
        #expect(broken.contains(a.id, in: odd.id))
        albums.delete(odd.id)
        #expect(albums.album(odd.id) == nil && !albums.contains(a.id, in: odd.id))
    }
    @Test func capsuleKeepsEverythingItNeeds() throws {
        let files = folder(), store = CapsuleStore(files: files), made = date(2026, 12, 29)
        let capsule = try store.create(photo: Data("P".utf8), thumbnail: Data("T".utf8), width: 2, height: 6, title: " ", note: "안녕", frame: FrameConfig(), edition: "basic", pictures: ["pic": Data("B".utf8)], galleryPhoto: "p_1", now: made)
        #expect(capsule.id.hasPrefix("tc_") && capsule.due.description == "2027-12-29" && !capsule.title.isEmpty)
        #expect(store.due(date(2027, 12, 28)).isEmpty && store.due(date(2027, 12, 29, 0)).map(\.id) == [capsule.id])
        let again = CapsuleStore(files: files)
        #expect(again.photo(capsule) == Data("P".utf8) && again.pictures(capsule) == ["pic": Data("B".utf8)] && again.capsules == store.capsules)
        let day = date(2027, 12, 29)
        try again.startRedo(capsule.id, now: day)
        #expect(again.redoing(day.addingTimeInterval(11 * 3600))?.id == capsule.id && again.redoing(day.addingTimeInterval(13 * 3600)) == nil)
        try again.finish(capsule.id, comparison: "p_2", now: day)
        #expect(again.capsule(capsule.id)?.state == .done && again.capsule(capsule.id)?.cmpLibId == "p_2" && again.due(day).isEmpty && again.redoing(day) == nil)
        try again.remove(capsule.id)
        #expect(again.capsules.isEmpty && files.names(in: "capsules") == ["index.json"])
    }
}
