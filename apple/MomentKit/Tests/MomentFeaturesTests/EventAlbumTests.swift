import Foundation
import MomentEngine
import Testing
@testable import MomentFeatures
@testable import MomentServices

@MainActor @Suite struct EventCollectorTests {
    let world = EventWorld()
    private func strip(_ shots: [UUID], _ look: Int) { world.collector.strip = { EventStrip(shots: shots, look: look, layout: "wide", edition: "bday") { StubImage("strip\(look)", 3640, 1010) } } }

    @Test func keepsTheNewestVersionOfTheSameShots() async {
        let event = world.addEvent(), a = UUID(), b = UUID()
        strip([a, b], 1)
        await world.collector.editorOpened()
        await world.clock.pass(1.2); await world.collector.written()
        let first = world.store.photos(event)
        #expect(first.count == 1 && first[0].layout == "wide" && first[0].w == 3640 && first[0].via == .event && first[0].edition == "bday")
        world.store.update(event) { $0.uploaded[first[0].id] = "0123456789abcdef" }
        // Nothing changed: nothing happens.
        world.collector.sent(); await world.clock.pass(0.7); await world.collector.written()
        #expect(world.store.photos(event) == first)
        // Another order is the same strip.
        strip([b, a], 2)
        world.collector.changed(); await world.clock.pass(1); world.collector.changed(); await world.clock.pass(2)
        #expect(world.store.photos(event) == first)
        await world.clock.pass(0.5); await world.collector.written()
        #expect(world.store.photos(event).count == 1 && world.store.photos(event) != first && world.store.event(event)?.toDelete == ["0123456789abcdef"])
        strip([a, UUID()], 2)
        world.collector.finish(); await world.collector.written()
        #expect(world.store.photos(event).count == 2)
    }
    @Test func doesNothingWithoutAnEventOrAStrip() async {
        let event = world.addEvent(collect: false)
        strip([UUID()], 1)
        world.collector.sent(); world.collector.finish(); await world.collector.written()
        world.store.setCollecting(event, true)
        world.collector.strip = { nil }
        world.collector.finish(); await world.collector.written()
        #expect(world.store.photos(event).isEmpty)
    }
    @Test func takesGuestPhotosUnchanged() async throws {
        let event = world.addEvent()
        world.collector.guestPhoto(Data("guest".utf8)); world.collector.guestPhoto(Data())
        await world.collector.written()
        let photo = try #require(world.store.photos(event).first)
        #expect(world.store.photos(event).count == 1 && photo.via == .guest && (try? Data(contentsOf: world.store.url(photo, of: event))) == Data("guest".utf8))
    }
    @Test func asksOnceADayWhetherTheEventIsOver() async {
        let event = world.addEvent(date: EventTexts.isoDay(world.clock.now.addingTimeInterval(-86400)))
        world.say.answer = false
        await world.collector.editorOpened(); await world.collector.editorOpened()
        #expect(world.say.asked.count == 1 && world.store.collecting?.id == event)
        await world.clock.pass(86400)
        world.say.answer = true
        await world.collector.editorOpened()
        #expect(world.say.asked.count == 2 && world.store.collecting == nil && world.say.said.last == "앨범에 모으기를 멈췄어요")
        _ = world.addEvent(date: EventTexts.isoDay(world.clock.now))
        await world.collector.editorOpened()
        #expect(world.say.asked.count == 2)
    }
    @Test func tellsTheHostWhenTheDeviceIsFull() async throws {
        let event = world.addEvent()
        try world.files.write(Data(), "events")   // a file where the folder should be
        strip([UUID()], 1)
        world.collector.finish(); await world.collector.written()
        #expect(world.collector.notice == "기기 저장 공간이 부족해서 행사 앨범에 담지 못했어요" && world.say.said == [world.collector.notice!] && world.album(event).notice != nil)
        world.files.remove("events")
        world.collector.finish(); await world.collector.written()
        #expect(world.store.photos(event).count == 1 && world.collector.notice == nil)
    }
}

@MainActor @Suite struct EventAlbumTests {
    let world = EventWorld()

    @Test func showsTheAlbum() async throws {
        let event = world.addEvent("민지 준호", date: "2026-12-25"), album = world.album(event)
        #expect(album.title == "민지 준호 앨범" && album.line == "생일 파티 · 2026.12.25 · 사진 0장" && album.emptyText.hasPrefix("아직 사진이 없어요. 네컷을"))
        album.toggleCollecting()
        #expect(!album.isCollecting && album.emptyText.contains("모으기\"를") && world.say.said.last == "앨범에 모으기를 멈췄어요")
        album.toggleCollecting()
        #expect(world.say.said.last == "이제 찍는 네컷을 이 앨범에 모아요")
        let photos = try await world.addPhotos(3, to: event)
        #expect(album.photos == photos.reversed() && album.label(photos[2]) == "사진 1 크게 보기")
        #expect(album.thumbnail(photos[2]) == world.store.thumbnailURL(photos[2], of: event))
    }
    @Test func pagesThroughPhotosAndDeletes() async throws {
        let event = world.addEvent(), album = world.album(event), photos = try await world.addPhotos(3, to: event)
        album.viewer.open(photos[2].id)
        #expect(album.viewer.caption == "1 / 3" && !album.viewer.hasPrevious && album.viewer.hasNext)
        album.viewer.previous(); album.viewer.next()
        #expect(album.viewer.current == photos[1].id)
        world.store.update(event) { $0.uploaded[photos[1].id] = "0123456789abcdef" }
        await album.delete(photos[1])
        #expect(world.say.asked.last?.message == "온라인 앨범에서도 지워져요." && album.viewer.current == photos[0].id && world.say.said.last == "지웠어요")
        await album.delete(photos[0]); await album.delete(photos[2])
        #expect(album.viewer.current == photos[2].id || album.viewer.current == nil)
        #expect(album.photos.isEmpty && album.viewer.current == nil)
    }
    @Test func savesOneAndAll() async throws {
        let event = world.addEvent("민지 준호"), album = world.album(event), photos = try await world.addPhotos(2, to: event)
        await album.save(photos[1])
        #expect(world.offered?.name == "민지-준호-002.jpg" && world.offered?.data == eventJPEG)
        await album.saveZip()
        let zip = try #require(world.offered)
        #expect(zip.name == "민지-준호-앨범-2장.zip" && world.say.said.last == "2장을 ZIP으로 묶었어요" && !album.isZipping)
        #expect(zip.data.range(of: Data("민지-준호-001.jpg".utf8)) != nil && zip.data.range(of: Data("민지-준호-002.jpg".utf8)) != nil)
        world.sharing.shareResult = .failed
        await album.save(photos[0]); await album.saveZip()
        #expect(world.say.said.suffix(2) == ["저장하지 못했어요", "저장하지 못했어요"])
    }
    @Test func slideshowShowsNewPhotosNext() async throws {
        let event = world.addEvent(), album = world.album(event)
        album.slideshow.start()
        #expect(album.slideshow.current == nil)
        let photos = try await world.addPhotos(2, to: event)
        album.slideshow.start()
        #expect(album.slideshow.current == photos[1].id && world.system.awake == ["slideshow"] && album.slideshow.position == 1 && album.slideshow.total == 2)
        let new = try await world.addPhotos(1, to: event)[0]
        await world.clock.pass(5)
        #expect(album.slideshow.current == new.id)
        await world.clock.pass(5)
        #expect(album.slideshow.current == photos[0].id && album.slideshow.position == 3)
        await world.clock.pass(5)
        #expect(album.slideshow.current == new.id)
        album.slideshow.stop()
        #expect(album.slideshow.current == nil && world.system.awake.isEmpty)
        await world.clock.pass(5)
        #expect(album.slideshow.current == nil)
    }
}

@MainActor @Suite struct EventOnlineAlbumTests {
    let world = EventWorld()

    @Test func createsAndUploads() async throws {
        let event = world.addEvent("민지", date: "2026-12-25"), online = world.online(event)
        try await world.addPhotos(3, to: event)
        world.signedIn = false
        #expect(online.state == .needsLogin)
        await online.create()
        #expect(world.server.count("album-create") == 0)
        await online.login()
        #expect(online.state == .none)
        await online.create()
        #expect(world.plans.required == [.album] && world.server.body("album-create") == ["title": "민지", "eventType": "birthday", "date": "2026-12-25", "phrase": ""])
        #expect(online.link == "https://shrlak.github.io/momentcut/?album=" + eventAlbumID && online.done == 3 && online.total == 3 && !online.canUpload)
        #expect(online.progressText.hasPrefix("3장 중 3장 올렸어요 · ") && online.progressText.hasSuffix("까지 볼 수 있어요"))
        #expect(world.say.said == ["온라인 앨범을 만들었어요. 사진을 올릴게요", "모두 올렸어요"])
        // The oldest photo went first.
        #expect(world.store.event(event)?.uploaded[world.store.photos(event).last!.id] == "photo00000000001")
        online.copyLink()
        #expect(world.system.copied == [online.link] && world.say.said.last == "링크를 복사했어요")
    }
    @Test func createErrorsStayUnderTheButton() async {
        let event = world.addEvent(), online = world.online(event)
        world.server.fail("album-create", 409, #"{"error":"too_many_albums"}"#)
        await online.create()
        #expect(online.createError == "온라인 앨범은 10개까지 만들 수 있어요. 안 쓰는 앨범을 지워 주세요." && online.state == .none)
        world.plans.open = []
        await online.create()
        #expect(world.server.count("album-create") == 1)
    }
    @Test func uploadsByItselfAndDeletesOldVersions() async throws {
        let event = world.addEvent(), online = world.online(event)
        await online.create()
        let photos = try await world.addPhotos(1, to: event)
        world.uploader.photosChanged(event)
        await world.clock.pass(0.4)
        #expect(online.done == 1 && world.server.count("album-upload") == 1)
        #expect(online.autoUpload && !online.isUploading)
        await online.setAutoUpload(false)
        #expect(!online.autoUpload)
        try await world.addPhotos(1, to: event)
        world.store.removePhoto(photos[0].id, of: event)
        world.uploader.photosChanged(event); await world.clock.pass(0.4)
        #expect(world.server.count("album-upload") == 1 && world.server.body("album-delete") == ["albumId": eventAlbumID, "photoId": "photo00000000001"] && world.store.event(event)?.toDelete == [])
        await online.setAutoUpload(true)
        #expect(online.done == 1)
    }
    @Test func triesAgainWhenTheNetworkReturns() async throws {
        let event = world.addEvent(), online = world.online(event)
        await online.create()
        try await world.addPhotos(2, to: event)
        world.server.fail("album-upload", 0)
        await online.upload()
        #expect(online.uploadError == "서버에 연결하지 못했어요. 인터넷 연결을 확인해 주세요." && world.say.said.last == online.uploadError && online.done == 0)
        world.server.heal()
        await world.clock.pass(30)
        #expect(online.done == 2 && online.uploadError == nil)
    }
    @Test func onePhotoTheServerRefusesDoesNotStopTheOthers() async throws {
        let event = world.addEvent(), online = world.online(event)
        await online.create()
        try await world.addPhotos(3, to: event)
        world.server.fail("album-upload", 413, #"{"error":"too_large"}"#, times: 1)
        await online.upload()
        #expect(online.done == 2 && world.say.said.last == "사진이 너무 커요.")
    }
    @Test func forgetsAnAlbumOnlyWhenItIsGone() async throws {
        let event = world.addEvent(), online = world.online(event)
        await online.create()
        try await world.addPhotos(1, to: event)
        world.server.fail("album-upload", 404, #"{"error":"not_found"}"#)
        await online.upload()
        #expect(online.uploadError == "이 앨범을 만든 계정으로 로그인해 주세요." && online.link != "")
        world.server.fail("album-view", 404, #"{"error":"not_found"}"#)
        await online.upload()
        #expect(online.uploadError == "온라인 앨범을 찾지 못했어요. 기간이 지나 지워졌을 수 있어요." && online.state == .none)
    }
    @Test func expiredAlbumsOfferANewOne() async throws {
        let event = world.addEvent(), online = world.online(event)
        world.store.update(event) { $0.album = .init(id: eventAlbumID, expiresAt: 1000, viewUrl: "") }
        #expect(online.state == .none && online.link == "")
        await online.upload()
        #expect(world.say.said.last == "온라인 앨범 기간이 끝났어요." && world.server.count("upload") == 0)
    }
    @Test func deletesTheAlbum() async {
        let event = world.addEvent(), online = world.online(event)
        await online.create()
        world.say.answer = false
        await online.delete()
        #expect(world.server.count("album-delete") == 0)
        world.say.answer = true
        world.server.fail("album-delete", 429, #"{"error":"rate_limited"}"#, times: 1)
        await online.delete()
        #expect(online.state != .none && world.say.said.last == "요청이 너무 많아요. 잠시 뒤 다시 해 주세요.")
        await online.loadMine()
        #expect(online.mine?.value?.map(\.title) == ["우리 파티"])
        await online.delete(online.mine!.value![0])
        #expect(online.state == .none && online.mine?.value?.isEmpty == true && world.say.said.last == "온라인 앨범을 지웠어요")
    }
}

@MainActor @Suite struct EventSharedAlbumTests {
    let world = EventWorld()
    private func make() -> SharedAlbumModel { SharedAlbumModel(id: eventAlbumID, service: world.service, cache: world.files, announcer: world.say, sharing: world.sharing, saver: world.saver, system: world.system, sleep: world.clock.sleep) }

    @Test func opensWithoutALogin() async {
        let model = make()
        #expect(model.state == .loading && model.title == "공유 앨범" && model.emptyText.hasPrefix("아직 올라온 사진이 없어요"))
        await model.load()
        #expect(model.state == .ready && model.title == "우리 파티" && model.line == "생일 파티 · 2026.12.25 · 문구 · 사진 2장")
        #expect(model.footer.hasSuffix("까지 볼 수 있어요. Moment Cut으로 만든 앨범이에요.") && model.label(model.photos[0]) == "사진 1 크게 보기")
        model.viewer.open(model.photos[0].id)
        #expect(model.viewer.caption == "1 / 2")
    }
    @Test(arguments: [(404, "not_found", "앨범을 찾지 못했어요.", "링크가 맞는지, 기간이 지나지 않았는지 확인해 주세요."), (429, "rate_limited", "잠시 뒤 다시 열어 주세요.", ""),
                      (503, "not_configured", "이 앨범은 지금 열 수 없어요.", "앨범을 만든 분께 사진을 받아 주세요."), (0, "", "앨범을 불러오지 못했어요.", "인터넷 연결을 확인하고 다시 열어 주세요."),
                      (500, "server", "앨범을 불러오지 못했어요.", "")])
    func saysWhyItDoesNotOpen(status: Int, code: String, first: String, second: String) async {
        let model = make()
        world.server.fail("album-view", status, #"{"error":"\#(code)"}"#)
        await model.load()
        #expect(model.state == .failed(first, second, canRetry: status != 404))
    }
    @Test func aFailedRefreshKeepsThePhotos() async {
        let model = make()
        await model.load()
        world.server.fail("album-view", 0)
        await model.load()
        #expect(model.state == .ready && model.photos.count == 2 && world.say.said.last == "앨범을 불러오지 못했어요. · 인터넷 연결을 확인하고 다시 열어 주세요.")
    }
    @Test func fetchesEachPictureOnceAndWaitsWhenBusy() async throws {
        let model = make(), photo = world.server.photos[0]
        await model.load()
        world.server.fail("/album/", 429, #"{"error":"rate_limited","retryAfter":20}"#, times: 1)
        async let a = model.picture(photo), b = model.picture(photo)
        await world.clock.pass(20)
        #expect(try await a == b)
        _ = try await model.picture(photo)
        #expect(world.server.count("/album/") == 2)
        world.server.photos.removeFirst()
        await model.load()
        #expect(world.files.names(in: "shared/" + eventAlbumID).isEmpty)
    }
    @Test func savesPhotos() async throws {
        let model = make()
        await model.load()
        await model.save(model.photos[0])
        #expect(world.offered?.name == "우리-파티-002.jpg")
        await model.saveAllToPhotos()
        #expect(world.photos.added.map { $0.files.map(\.name) } == [["우리-파티-001.jpg", "우리-파티-002.jpg"]] && world.say.said.last == "사진을 ‘Moment Cut’ 앨범에 저장했어요" && model.saving == nil)
        await model.saveZip()
        #expect(world.offered?.name == "우리-파티-2장.zip")
        // No permission: the way to the settings, and nothing else is said.
        world.photos.access = .denied
        let said = world.say.said.count
        await model.saveAllToPhotos()
        #expect(world.system.settingsOpened == 1 && world.say.said.count == said && model.saving == nil)
    }
    @Test func tellsWhatIsMissing() async throws {
        let model = make()
        await model.load()
        world.server.fail("/album/\(eventAlbumID)/\(world.server.photos[1])", 404)
        await model.saveZip()
        #expect(world.offered?.name == "우리-파티-1장.zip" && world.say.said.last == "1장은 받지 못했어요")
        world.server.fail("/album/", 0)
        world.files.remove("shared")
        await model.saveZip()
        #expect(world.say.said.last == "사진을 받지 못했어요. 인터넷 연결을 확인해 주세요")
    }
}
