import Foundation
import MomentEngine
@testable import MomentFeatures
import MomentServices
import Testing

extension TogetherModelTests { @MainActor @Suite(.serialized) struct TogetherRelayTests {
    private let id = TogetherServer.relay
    private func view(host: Bool = true, multi: Bool = false, closed: Bool = false, slots: Int = 4, cuts: [(slot: Int, name: String, mine: Bool)]) -> String {
        let done = cuts.count == slots
        let list = cuts.map { #"{"slot":\#($0.slot),"id":"cut\#($0.slot)xxxxxxxxxxxx","name":"\#($0.name)","mine":\#($0.mine)}"# }.joined(separator: ",")
        return #"{"relay":{"id":"\#(id)","title":"우리","cfg":{"layout":"strip","edition":"xmas"},"slots":\#(slots),"multi":\#(multi),"count":\#(cuts.count),"expiresAt":1798761600000,"closed":\#(closed),"done":\#(done),"finished":\#(done || closed)},"cuts":[\#(list)],"host":\#(host)}"#
    }
    private func page(_ b: TogetherBench, _ camera: PreviewCutCamera? = nil, isNew: Bool = false, id: String? = nil) -> RelayPageModel {
        RelayPageModel(id: id ?? self.id, isNew: isNew, service: RelayService(api: b.api), announcer: b.announcer, system: b.system, saver: b.saver, outbox: b.outbox, sound: b.sound, images: b.images, exits: b.exits, camera: camera ?? PreviewCutCamera(), store: b.store, drawing: .preview, clock: b.time.clock)
    }
    private func hub(_ b: TogetherBench) -> RelayModel { RelayModel(service: RelayService(api: b.api), plans: b.plans, images: b.images, exits: b.exits, store: b.store, drawing: .preview, clock: b.time.clock) }

    @Test func theHubMergesDeviceAndServer() async {
        let b = TogetherBench(), hub = hub(b)
        var memory = RelayMemory()
        memory.remember("old", title: "", host: false, at: Date()); memory.remember(id, title: "우리", host: true, at: Date()); memory.save(b.store)
        b.server.on("relay-mine", 0, "")
        #expect(await hub.open())
        #expect(hub.rows.map(\.detail) == ["내가 만든 릴레이", "참여한 릴레이"] && hub.rows[1].title == "릴레이 네컷" && hub.listProblem == "인터넷 연결을 확인하고 다시 해 주세요.")
        let one = #"{"id":"\#(id)","title":"우리","slots":4,"multi":false,"count":2,"expiresAt":1798761600000,"closed":false,"done":false,"finished":false,"host":true}"#
        b.server.on("relay-mine", 200, #"{"relays":[\#(one),{"id":"new","title":"","slots":6,"multi":false,"count":6,"expiresAt":1798761600000,"closed":false,"done":true,"finished":true}]}"#)
        await hub.reload()
        #expect(hub.rows.count == 3 && hub.rows[0].detail.hasPrefix("4칸 중 2칸 채웠어요 · ") && hub.rows[0].detail.hasSuffix("일까지") && hub.rows[2].isFinished && hub.rows[2].detail.hasPrefix("완성됐어요"))
        b.plans.open = []
        #expect(await hub.open() == false)
    }

    @Test func aNewRelay() async {
        let b = TogetherBench(), hub = hub(b)
        b.exits.frame.edition = "xmas"; b.exits.frame.layout = "grid6"; b.exits.frame.titleText = "우리 넷"; b.exits.frame.overlay = .init()
        _ = await hub.open()
        #expect(hub.shape == "grid6" && hub.frameChoices.count == 9 && hub.frameChoices[0].id == "now" && hub.losesPicture)
        #expect(hub.shapeChoices.map(\.name) == ["세로 · 4명", "가로 · 4명", "사각형 · 4명", "6컷 세로 · 6명", "6컷 가로 · 6명", "9컷 사각형 · 9명"])
        hub.chosenFrame = hub.frameChoices[1].id; hub.shape = "grid9"
        #expect(hub.frame.titleText == "우리 넷" && hub.frame.layout == "grid9" && hub.frame.preset == hub.frameChoices[1].id && !hub.losesPicture && hub.preview() != nil)
        hub.title = String(repeating: "가", count: 40)
        #expect(hub.title.count == 30)
        b.server.on("relay-create", 409, #"{"error":"too_many"}"#)
        #expect(await hub.create() == nil && hub.problem == "열려 있는 릴레이가 너무 많아요. 끝난 릴레이를 지워 주세요.")
        b.server.on("relay-create", 200, #"{"relayId":"\#(id)","expiresAt":1,"slots":9}"#)
        hub.allowsMany = true
        #expect(await hub.create() == id && hub.title.isEmpty && b.server.calls("relay-create").last!.contains(#""multi":true"#))
        #expect(RelayMemory.load(b.store).known[0].host)
        b.server.on("relay-create", 402, #"{"error":"entitlement_required"}"#)
        #expect(await hub.create() == nil && b.plans.required == [.relay, .relay])
    }

    /// js/relay.js sends up to 40,000 characters of logo and the server answers 413 (spec 6.2).
    @Test func aLargeLogoStillFits() async {
        let b = TogetherBench(), hub = hub(b)
        b.exits.frame.logo = .init(src: "data:image/png;base64," + String(repeating: "A", count: 30_000))
        _ = await hub.open()
        b.server.on("relay-create", 200, #"{"relayId":"\#(id)","expiresAt":1,"slots":4}"#)
        _ = await hub.create()
        #expect(b.server.calls("relay-create")[0].utf8.count < 16_384 && hub.losesPicture)
    }

    @Test func takingACut() async {
        let b = TogetherBench(), camera = PreviewCutCamera(), page = page(b, camera, isNew: true)
        b.server.on("relay-view", 200, view(cuts: [(1, "하늘", false)])); b.server.on("picture", 200, "sky")
        #expect(page.content.isLoading && page.showsShare)
        await page.reload()
        #expect(page.title == "우리" && page.subtitle.hasPrefix("4칸 중 1칸 채웠어요 · ") && page.progress == 0.25 && page.canTakePart && page.isHost)
        #expect(page.slots.map(\.title) == ["1번 칸", "2번 · 하늘", "3번 칸", "4번 칸"] && page.slots[1].detail == "채웠어요" && page.slots[1].canRemove && page.slots[0].detail == "여기에 찍기")
        #expect((page.picture(1) as? StubImage)?.name == "sky" && page.picture(0) == nil)
        #expect(page.shareTitle == "Moment Cut 릴레이 네컷" && page.strip()!.pixelWidth < page.strip(large: true)!.pixelWidth)
        page.name = "지민이이이이이이이이이이이이"
        #expect(page.name.count == 12)
        page.name = "지민"
        page.shoot(1); #expect(page.cut == nil)
        page.shoot(2)
        let cut = page.cut!
        #expect(cut.title == "3번 칸 찍기" && cut.shootText == "찍기 (3초)" && !cut.canUse)
        await cut.start()
        for n in 1...3 {
            let shooting = Task { await cut.shoot() }
            await b.wait(1.5); #expect(cut.count == 2 && cut.isBusy)
            await b.wait(2); await shooting.value
            #expect(cut.tries.count == n && cut.chosen == n - 1 && cut.showsTry && cut.flashes == n)
        }
        #expect(cut.shootText == "3번 다 찍었어요" && !cut.canShoot && b.sound.played.suffix(3) == ["beep", "beep", "beep high"] && cut.message == "가장 마음에 드는 컷을 골라 올려 주세요.")
        cut.pick(Data("album".utf8)); #expect(cut.tries.count == 3 && (cut.tries[2] as? StubImage)?.name == "album" && (cut.tries[0] as? StubImage)?.name == "cut2")
        cut.pick(Data()); #expect(cut.message == "이 사진은 열 수 없어요.")
        cut.choose(0)
        b.server.on("relay-cut", 429, #"{"error":"daily_limit"}"#)
        await cut.useChosen()
        #expect(cut.message == "오늘은 더 올릴 수 없어요. 내일 다시 해 주세요." && !cut.isDone && cut.tries.count == 3)
        b.server.on("relay-cut", 200, #"{"slot":2,"cutId":"cut2xxxxxxxxxxxx","count":2,"done":false}"#)
        await cut.useChosen()
        #expect(cut.isDone && camera.feed == nil && b.announcer.said.last == "내 컷을 올렸어요" && b.server.calls("relay-cut").last == "jpeg:cut2")
        #expect(b.server.urls("relay-cut").last!.hasSuffix("&slot=2&name=%EC%A7%80%EB%AF%BC") && RelayMemory.load(b.store).name == "지민")
        b.server.on("relay-view", 200, view(host: false, cuts: [(1, "", false), (2, "지민", true)]))
        await page.cutClosed()
        #expect(page.cut == nil && !page.canTakePart && page.slots[0].detail == "비어 있어요" && page.slots[1].title == "2번 · 이름 없음" && !page.slots[1].canRemove && page.slots[2].canRemove && page.slots[2].detail == "내가 찍은 컷")
    }

    @Test func aTakenPlaceClosesTheSheet() async {
        let b = TogetherBench(), page = page(b)
        b.server.on("relay-view", 200, view(cuts: [])); await page.reload()
        for code in ["slot_taken", "relay_full", "relay_closed", "already_in"] {
            b.server.on("relay-cut", 409, #"{"error":"\#(code)"}"#)
            page.shoot(0)
            let cut = page.cut!
            cut.pick(Data("x".utf8))
            let using = Task { await cut.useChosen() }
            await b.wait(1); #expect(!cut.isDone && !cut.message.isEmpty && !cut.canUse)
            await b.wait(1); await using.value; #expect(cut.isDone)
            await page.cutClosed()
        }
    }

    @Test func camerasThatDoNotWork() async {
        let b = TogetherBench(), camera = PreviewCutCamera(), page = page(b, camera)
        b.server.on("relay-view", 200, view(cuts: [])); await page.reload()
        page.shoot(0)
        for (error, text) in [(CutCameraError.denied, "카메라 권한이 막혀 있어요. 허용한 뒤 다시 해 보거나, 사진을 골라 주세요."), (.missing, "카메라를 찾지 못했어요. 사진을 골라 주세요."), (.failed, "카메라를 켜지 못했어요. 사진을 골라 주세요.")] {
            camera.error = error; await page.cut!.start(); #expect(page.cut!.message == text)
        }
        await page.cut!.shoot(); #expect(page.cut!.message == "카메라가 꺼져 있어요. 사진을 골라 주세요." && page.cut!.tries.isEmpty)
        camera.error = nil; await page.cut!.flip(); #expect(!page.cut!.isFront && camera.log.last == "back" && page.cut!.isCameraOn)
    }

    @Test func looksEveryTwentySeconds() async {
        let b = TogetherBench(), page = page(b)
        b.server.on("relay-view", 200, view(host: false, cuts: [])); await page.appeared()
        await b.wait(20.1); #expect(b.server.calls("relay-view").count == 2 && b.announcer.said.isEmpty)
        b.server.on("relay-view", 200, view(host: false, cuts: [(0, "", false)])); await b.wait(20)
        #expect(b.announcer.said == ["새 컷이 들어왔어요"])
        page.shoot(1); await b.wait(40); #expect(b.server.calls("relay-view").count == 3); await page.cutClosed()
        b.server.on("relay-view", 200, view(host: false, slots: 2, cuts: [(0, "", false), (1, "", false)])); await b.wait(20)
        #expect(b.announcer.said.last == "릴레이가 완성됐어요" && page.isFinished && page.subtitle == "모든 칸이 채워져서 완성됐어요")
        let calls = b.server.calls("relay-view").count
        await b.wait(100); #expect(b.server.calls("relay-view").count == calls)
        page.disappeared()
    }

    @Test func hostTools() async {
        let b = TogetherBench(), page = page(b)
        b.server.on("relay-view", 200, view(cuts: [(0, "지민", true), (1, "하늘", false)])); b.server.on("relay-manage", 200, #"{"ok":true}"#); await page.reload()
        #expect(page.canClose && !page.canReopen && page.reminder == "아직 2칸 남았어요. 시간 날 때 한 컷 채워 줘요" && page.link.absoluteString.hasSuffix("?relay=" + id))
        page.copyLink(); #expect(b.system.copied == ["우리, 링크를 열고 한 컷 채워 줘요 https://shrlak.github.io/momentcut/?relay=" + id])
        b.announcer.answer = false
        await page.close(); await page.remove(0); #expect(await page.delete() == false && b.server.calls("relay-manage").isEmpty)
        b.announcer.answer = true
        await page.remove(0); #expect(b.announcer.asked.last?.title == "내 컷을 뺄까요?" && b.announcer.said.last == "컷을 뺐어요")
        await page.remove(1); #expect(b.announcer.asked.last?.title == "2번 컷을 뺄까요?" && b.server.calls("relay-manage").last!.contains("remove-cut"))
        await page.allowMany(true); #expect(b.server.calls("relay-manage").last!.contains(#""multi""#))
        b.server.on("relay-view", 200, view(closed: true, cuts: [(0, "지민", true)]))
        await page.close(); #expect(b.announcer.asked.last?.title == "지금 2칸으로 마감할까요?" && page.isFinished && page.subtitle == "마감된 릴레이예요." && page.canReopen && !page.slots[0].canRemove)
        #expect(page.credits == "지민 함께 만든 사진이에요 (3칸은 비어 있어요)")
        b.server.on("relay-manage", 429, #"{"error":"rate_limited"}"#); await page.reopen(); #expect(b.announcer.said.last == "잠시 뒤 다시 해 주세요.")
        b.server.on("relay-manage", 404, #"{"error":"not_found"}"#)
        #expect(await page.delete() && RelayMemory.load(b.store).known.isEmpty && b.announcer.said.last == "릴레이를 지웠어요")
    }

    @Test func savingAndDecorating() async {
        let b = TogetherBench(), page = page(b)
        b.server.on("relay-view", 200, view(closed: true, cuts: [(1, "", false)])); b.server.on("picture", 200, "sky"); await page.reload()
        #expect(page.credits == "1명이 함께 만든 사진이에요 (3칸은 비어 있어요)")
        await page.save(); await page.save()
        #expect(b.saved.count == 2 && b.saved[0].wholeMatch(of: #/momentcut-relay-\d{4}-\d\d-\d\d\.jpg/#) != nil && b.exits.added.count == 1 && b.exits.added[0].via == "relay")
        #expect(page.decorate() && b.exits.decorated!.shots.map { ($0 as? StubImage)?.name } == ["empty", "sky", "empty", "empty"] && b.exits.decorated!.frame.edition == "xmas")
        b.exits.opens = false; #expect(!page.decorate() && b.announcer.said.last == "편집기를 열지 못했어요")
    }

    @Test func pagesThatDoNotOpen() async {
        let b = TogetherBench(), bad = page(b, id: "short")
        await bad.reload(); guard case .failed("링크 주소가 올바르지 않아요.", false) = bad.content else { Issue.record("\(bad.content)"); return }
        var memory = RelayMemory(); memory.remember(id, title: "", host: false, at: Date()); memory.save(b.store)
        let page = page(b)
        b.server.on("relay-view", 0, ""); await page.reload(); guard case .failed(_, true) = page.content else { Issue.record("offline"); return }
        #expect(!RelayMemory.load(b.store).known.isEmpty)
        b.server.on("relay-view", 404, #"{"error":"not_found"}"#); await page.reload()
        #expect(RelayMemory.load(b.store).known.isEmpty)
        for code in ["not_configured", "network", "timeout", "rate_limited", "daily_limit", "storage_full", "slot_taken", "already_in", "relay_closed", "relay_full", "not_found", "too_large", "too_many", "auth"] {
            #expect(RelayText.error(APIError(code)) != RelayText.error(APIError("server")))
        }
    }

    @Test func aPictureShrinksUnderTheLimit() {
        final class Log: @unchecked Sendable { var tried: [(Int, Double)] = [] }
        struct Tool: ImageTools {
            let log: Log, factor: Double
            func decode(_ data: Data) -> (any CanvasImage)? { nil }
            func jpeg(_ image: any CanvasImage, quality: Double) -> Data? { log.tried.append((Int(image.pixelWidth), quality)); return Data(count: Int(image.pixelWidth * image.pixelHeight * quality * factor)) }
            func png(_ image: any CanvasImage) -> Data? { nil }
            func fitted(_ image: any CanvasImage, side: Int) -> any CanvasImage { StubImage("", Double(side), Double(side) * 0.75) }
            func pixels(_ image: any CanvasImage) -> PixelData { PixelData(width: 1, height: 1) }
            func image(_ pixels: PixelData) -> any CanvasImage { StubImage("", 1, 1) }
        }
        let log = Log(), limit = RelayService.largestCut
        #expect(CutPicture.jpeg(StubImage("", 4000, 3000), under: limit, Tool(log: log, factor: 0.35))!.count <= limit)
        // Sizes and qualities of jpegUnder in js/relay.js
        #expect(log.tried.map(\.0) == [1600, 1600, 1600, 1248] && log.tried.map(\.1) == [0.86, 0.76, 0.66, 0.86])
        #expect(CutPicture.jpeg(StubImage("", 4000, 3000), under: limit, Tool(log: log, factor: 9)) == nil)
    }

    @Test func passingOnePhoneAround() async {
        let b = TogetherBench(), camera = PreviewCutCamera()
        b.exits.frame.layout = "square"
        let game = PassAroundModel(announcer: b.announcer, saver: b.saver, outbox: b.outbox, sound: b.sound, images: b.images, exits: b.exits, camera: camera, drawing: .preview, clock: b.time.clock)
        func turn(_ name: String) async { game.name = name; game.shoot(); game.cut!.pick(Data(("cut " + name).utf8)); await game.cut!.useChosen(); game.cutClosed() }
        #expect(game.people == 4 && game.text.contains("4명이"))
        game.start(); #expect(game.step == .turn(0) && !game.canEndEarly && game.title == "1번째 사람 차례예요")
        game.shoot(); #expect(game.cut?.title == "1번째 컷" && game.cut?.useText == "이 컷으로 할게요"); game.cutClosed()
        #expect(game.step == .turn(0) && !game.wouldLoseCuts)
        await turn("지민"); #expect(game.step == .handover(0) && game.wouldLoseCuts && game.name.isEmpty)
        game.next(); await turn(""); game.next(); #expect(game.canEndEarly)
        b.announcer.answer = false; #expect(await game.startOver() == false && game.step == .turn(2))
        game.endEarly()
        #expect(game.step == .result && game.text == "지민 함께 찍었어요")
        #expect(game.decorate() && b.exits.decorated!.shots.count == 4 && !game.wouldLoseCuts)
        await game.save(); #expect(b.saved.count == 1 && b.announcer.said == ["사진을 ‘Moment Cut’ 앨범에 저장했어요"] && b.exits.added.count == 1)
        #expect(await game.startOver() && game.step == .start && b.server.calls("relay-create").isEmpty)
        game.start(); for n in 0..<4 { await turn("\(n)"); game.next() }
        #expect(game.step == .result)
    }
}
}
