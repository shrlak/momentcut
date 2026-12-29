import Foundation
import MomentEngine
import Testing
@testable import MomentFeatures
@testable import MomentServices

@MainActor @Suite struct EventKitTests {
    let world = EventWorld()

    @Test func theKindBringsItsPhraseAndColours() {
        var form = EventForm()
        form.choose(.church)
        #expect(form.phrase == "감사와 기쁨으로" && form.colors == EventKind.church.colors && !form.hasMonogram)
        form.phrase = "우리끼리"; form.accent = "#123456"
        form.choose(.club)
        #expect(form.phrase == "우리끼리" && form.accent == "#123456")
        form.name = String(repeating: "가", count: 30); form.monogram = "12345678"; form.hashtag = "#" + String(repeating: "나", count: 30); form.phrase = String(repeating: "x", count: 40)
        #expect(form.name.count == 22 && form.monogram.count == 7 && form.spec.hashtag.count == 20 && form.phrase.count == 28 && form.spec.monogram.isEmpty)
        form.date = "2026-12-25"
        let day = form.day
        form.day = nil
        #expect(form.date.isEmpty)
        form.day = day
        #expect(form.date == "2026-12-25")
    }
    @Test func checksTheLogo() {
        let kit = world.kit()
        kit.setLogo(Data([1, 2]))
        #expect(kit.logoError == "PNG나 JPG 파일만 쓸 수 있어요")
        kit.setLogo(eventJPEG + Data(count: 20 * 1024 * 1024))
        #expect(kit.logoError == "파일이 너무 커요 (20MB까지)")
        kit.setLogo(Data([0x89, 0x50, 0x4e, 0x47]))
        #expect(kit.logoError == nil && kit.form.logo?.hasPrefix("data:image/png;base64,") == true)
        kit.setLogo(eventJPEG)
        #expect(kit.form.logo?.hasPrefix("data:image/jpeg;base64,") == true)
        kit.removeLogo()
        #expect(kit.form.logo == nil)
    }
    @Test func showsThePreviewWithAnExample() {
        let kit = world.kit()
        #expect((kit.preview("wide", scale: 1) as? StubImage)?.name == "민지 ♥ 준호-wide" && kit.previewLayouts == ["strip", "wide", "square"])
        world.stage.frame.cfg?.layout = "grid9"
        #expect(kit.previewLayouts.last == "grid9")
    }
    @Test func createsAFrameForEveryLayout() async throws {
        let kit = world.kit()
        #expect(await kit.create() == nil && kit.nameError == "행사 이름을 넣어 주세요" && kit.formTitle == "행사 프레임 만들기")
        world.stage.frame = EventStageFrame(edition: "bday", cfg: FrameConfig())
        kit.form.name = "민지 ♥ 준호"
        let event = try #require(await kit.create())
        let cfg = try #require(world.shelf.frame(event.frameId))
        #expect(world.shelf.pictures.count == 6 && cfg.overlay?.pictures.count == 6 && cfg.overlay?.pos == "over" && cfg.edition == "basic" && world.shelf.frames[0].name == "민지 ♥ 준호")
        #expect(cfg.overlay?.pictures["grid9"].flatMap { world.shelf.pictures[$0] } == Data("png:wedding-grid9".utf8))
        #expect(event.collect && kit.events == [event] && kit.formTitle == "새 행사 만들기" && kit.form == EventForm() && !kit.hasInput)
        #expect(world.say.said == ["\"민지 ♥ 준호\" 프레임을 만들었어요. 내 프레임에도 있어요"] && kit.line(event) == "결혼식 · 사진 0장")
    }
    @Test func asksBeforeAnOldFrameGoes() async {
        let kit = world.kit()
        world.shelf.limit = 1
        world.shelf.frames = [("old", "옛 프레임", FrameConfig())]
        kit.form.name = "가"
        world.say.answer = false
        #expect(await kit.create() == nil && world.shelf.frames[0].id == "old" && world.shelf.pictures.isEmpty && world.say.asked[0].message.contains("옛 프레임"))
        world.say.answer = true
        world.shelf.fails = true
        #expect(await kit.create() == nil && kit.error == "저장 공간이 부족해서 행사 정보를 저장하지 못했어요" && world.shelf.pictures.isEmpty && kit.form.name == "가")
        world.shelf.fails = false
        #expect(await kit.create() != nil && world.shelf.frames.count == 1)
    }
    @Test func theTwentyFirstEventIsNotMade() async {
        let kit = world.kit()
        for i in 0..<20 { _ = world.addEvent("\(i)") }
        kit.form.name = "가"
        #expect(await kit.create() == nil && kit.events.count == 20 && kit.error == "행사는 20개까지 만들 수 있어요. 안 쓰는 행사를 지워 주세요")
    }
    @Test func usesAndLocksTheFrame() async throws {
        let kit = world.kit()
        kit.form.name = "가"; kit.form.lock = true; kit.form.collect = false
        world.stage.frame.cfg?.layout = "wide"
        let event = try #require(await kit.create())
        #expect(!event.collect && world.mode.setup?.lock == true && world.stage.chosen.last?.cfg?.layout == "wide" && world.plans.required == [.studio, .event])
        world.plans.open = []
        #expect(await !kit.use(event) && world.stage.chosen.count == 1)
        world.shelf.frames = []
        #expect(await !kit.use(event) && world.say.said.last?.hasPrefix("이 행사 프레임을 찾지 못했어요") == true)
        kit.toggleCollecting(event)
        #expect(world.say.said.last == "\"가\" 앨범에 모아요" && kit.events[0].collect)
    }
    @Test func deletesTheEventWithItsOnlineAlbum() async throws {
        let kit = world.kit(), id = world.addEvent("가")
        try await world.addPhotos(2, to: id)
        world.store.update(id) { $0.album = .init(id: eventAlbumID, expiresAt: (Date().timeIntervalSince1970 + 999) * 1000, viewUrl: "") }
        world.server.fail("album-delete", 0, times: 1)
        await kit.delete(kit.events[0])
        #expect(kit.events.count == 1 && world.say.said.last == "서버에 연결하지 못했어요. 인터넷 연결을 확인해 주세요.")
        #expect(world.say.asked[0].title == "\"가\" 행사를 지울까요?" && world.say.asked[0].message == "이 기기의 행사 앨범 사진 2장도 함께 지워져요. 온라인 앨범도 지워지고 링크로 볼 수 없게 돼요. 프레임은 내 프레임에 남아요.")
        await kit.delete(kit.events[0])
        #expect(kit.events.isEmpty && world.server.body("album-delete") == ["albumId": eventAlbumID] && world.say.said.last == "행사를 지웠어요")
    }
    @Test func asksBeforeTypedTextGoes() async {
        let kit = world.kit()
        #expect(await kit.leave() && world.say.asked.isEmpty)
        kit.form.name = "가"; world.say.answer = false
        #expect(await !kit.leave() && kit.form.name == "가")
        world.say.answer = true
        #expect(await kit.leave() && kit.form.name.isEmpty)
    }
    @Test func theEntriesSayWhatGoesOn() {
        let hub = EventHubModel(store: world.store)
        #expect(hub.album == nil && hub.kitLine == "행사 종류에 맞춘 로고·문구 프레임을 만들어요" && hub.modeLine == "PIN으로 잠그고 손님을 차례로 맞아요")
        let first = world.addEvent("가")
        _ = world.addEvent("나", collect: false)
        #expect(hub.album?.id == first && hub.kitLine == "\"가\" 앨범에 모으는 중이에요" && hub.albumLine == "\"가\" 사진을 모으고 있어요")
        world.store.setCollecting(first, false)
        #expect(hub.album?.name == "나" && hub.albumLine == "\"나\" 사진을 모아 보고 내려받아요")
    }
}
