import Foundation
import MomentEngine
@testable import MomentFeatures
import MomentServices
import Testing

extension TogetherModelTests { @MainActor @Suite(.serialized) struct TogetherDuoTests {
    /// Host and friend, connected through the same network.
    private func pair(_ b: TogetherBench) async -> (host: DuoModel, guest: DuoModel, friendsBooth: PreviewDuoBooth) {
        let host = b.duo(), booth = PreviewDuoBooth(edition: "xmas", timer: 10, mirror: false), guest = b.duo(booth: booth, store: MemoryStore())
        await host.create(); await b.wait()
        guest.typedCode = host.code
        await guest.join(); await b.wait()
        return (host, guest, booth)
    }
    private func hosting(_ b: TogetherBench, _ hello: String) async -> (DuoModel, PreviewLink) {
        let host = b.duo()
        await host.create(); await b.wait()
        let link = PreviewLink(peer: "web")
        b.network.hosts.last!.deliver(.link(link)); link.deliver(.open); link.hear(hello)
        return (host, link)
    }
    private func joining(_ b: TogetherBench) async -> (DuoModel, PreviewLink) {
        b.network.isAutomatic = false
        let guest = b.duo()
        guest.typedCode = "123456"
        await guest.join(); await b.wait()
        return (guest, b.network.joined.last!)
    }

    @Test func twoAppsMeetShootAndPart() async {
        let b = TogetherBench()
        b.booth.settings.frame.titleText = "우리"
        let (host, guest, booth) = await pair(b)
        #expect(host.isConnected && guest.isConnected && !host.showsCode && host.isShutterReady && !guest.isShutterReady)
        #expect(b.server.calls("room-join").count == 1 && b.server.calls("room-join")[0].contains(#""code":"000001""#))
        #expect(host.friendArranges && guest.friendArranges && guest.arrangement == host.arrangement && guest.arrangement.mode == .one)
        #expect(booth.followed?.frame.titleText == "우리" && booth.followed?.timer == 3 && guest.mirror)
        #expect(b.announcer.said == ["친구가 들어왔어요", "친구와 연결됐어요"])
        #expect(host.friendCamera === booth.camera && guest.friendCamera === b.booth.camera)
        #expect(guest.name(.host) == "친구" && guest.name(.guest) == "나" && host.name(.host) == "나")

        // The countdown, the line and the flash
        host.showLabel("1 / 8"); host.showCount("2"); host.showCount("1")
        #expect(guest.count == "1" && guest.labelText == "1 / 8" && booth.log.last == "session" && b.sound.played == ["beep", "beep high"])
        host.showCount("", manual: true)
        #expect(guest.countText == "친구가 화면을 누르면 찍혀요")
        host.showCount(""); host.tookShot(0); host.tookShot(1)
        #expect(guest.flashes == 2 && guest.countText == "")
        host.showLabel("촬영 끝!")
        #expect(guest.labelText == "촬영 끝")

        // The photos
        let shots: [any CanvasImage] = [StubImage("a", 1600, 1200), StubImage("b", 1600, 1200)]
        host.choosingOpened(shots); await b.wait(1)
        #expect(booth.log.last == "all" && booth.shots.keys.sorted() == [0, 1] && (booth.shots[1] as? StubImage)?.name == "jpeg:b")
        #expect(b.announcer.said.suffix(2) == ["친구에게 사진을 보내고 있어요…", "친구에게도 사진이 도착했어요"])
        host.choosingOpened(shots); await b.wait(1)
        #expect(booth.log.last == "all")   // nothing new, nothing sent

        // One shot again
        host.cameraOpened(); await b.wait()
        #expect(booth.log.last == "camera" && b.announcer.said.last == "친구가 다시 찍으려고 해요")
        host.showLabel("2번 컷"); host.tookShot(1)
        #expect(guest.labelText == "2번 컷")
        host.choosingOpened([shots[0], StubImage("c", 1600, 1200)]); await b.wait(1)
        #expect(booth.log.last == "some" && (booth.shots[1] as? StubImage)?.name == "jpeg:c" && (booth.shots[0] as? StubImage)?.name == "jpeg:a")

        host.leave(); await b.wait(1)
        #expect(host.state == .off && guest.state == .off && booth.log.last == "own")
        #expect(b.announcer.said.suffix(2).sorted() == ["같이 찍기를 끝냈어요", "친구와 연결이 끊겼어요"].sorted())
        #expect(b.server.calls("room-create").last?.contains("close") == true && b.network.hosts[0].isClosed)
    }

    @Test func movingAndSwapping() async {
        let b = TogetherBench()
        let (host, guest, _) = await pair(b)
        #expect(host.canMove(.host) && host.canMove(.guest) && guest.canMove(.guest) && !guest.canMove(.host) && !guest.canChooseBackground)
        let link = b.network.joined[0]
        for step in 1...20 { host.move(.host, from: DuoPlace(x: 0.2), dx: Double(step), width: 1000); await b.wait(0.01) }
        await b.wait(0.1)
        #expect(guest.arrangement.host == host.arrangement.host && host.arrangement.host.x == 0.22)
        #expect((3...6).contains(b.network.links[0].sentTexts.filter { $0.contains(#""stage""#) }.count))   // gathered, but not only at the end
        guest.move(.guest, from: DuoPlace(x: 0.5), dx: 300, zoom: 1.2, width: 1000); await b.wait(0.2)
        #expect(host.arrangement.guest == DuoPlace(x: 0.8, size: 1.2) && link.sentTexts.contains { $0.contains(#""t":"place""#) })
        guest.swap(); await b.wait(0.7)
        #expect(host.arrangement.guest.x == 0.22 && host.arrangement.host.x == 0.8)
        await b.wait(1)
        host.swap(); await b.wait(0.1)
        #expect(guest.arrangement == host.arrangement && guest.arrangement.host.x == 0.22)

        // Nothing moves during a countdown; the friend sees the real place again.
        host.showCount("3")
        #expect(!host.canMove(.host) && !guest.canMove(.guest) && !host.canChooseBackground && !host.canSwap)
        link.other!.hear(#"{"t":"place","x":0.1,"s":1}"#); await b.wait(0.1)
        #expect(host.arrangement.guest.x == 0.8 && guest.arrangement.guest.x == 0.8)
        host.showCount("")
        host.choose(.split); await b.wait(0.1)
        #expect(guest.shownArrangement.mode == .split && !guest.canMove(.guest) && guest.canSwap)
        #expect(host.move(.host, from: DuoPlace(x: 0.5), dx: 10, width: 100) == false)
        host.choose(.blend); host.choose(.color("#112233")); await b.wait(0.1)
        #expect(guest.arrangement.mode == .blend && guest.arrangement.background == .color("#112233"))
        host.choose(photo: StubImage("beach", 3000, 2000)); await b.wait(0.2)
        #expect(guest.arrangement.background == .photo && (guest.stagePhoto as? StubImage)?.name == "jpeg:beach")
        _ = await host.takePhoto()
        #expect(b.painter.asked.last?.hasBackground == true && b.painter.asked.last?.arrangement.mode == .blend)

        // The next room begins as the last one was, without the photo.
        let next = b.duo()
        #expect(next.arrangement.mode == .blend && next.arrangement.background == DuoArrangement().background && next.arrangement.host.x == 0.22)
    }

    @Test func aFriendWithTheWebsite() async {
        let b = TogetherBench(), (host, link) = await hosting(b, #"{"t":"hello","v":1}"#)
        #expect(host.isConnected && !host.friendArranges && host.friendSeesHalves)
        #expect(link.texts.count == 1 && link.texts[0].contains(#""t":"cfg""#) && !link.texts[0].contains(#""duo""#))
        #expect(!host.mayShoot() && b.announcer.said.last == "친구 카메라가 들어오면 찍을 수 있어요")
        link.deliver(.video(PreviewFeed()))
        #expect(host.mayShoot())
        host.choose(.scene("ny_hanok")); host.swap(); await b.wait(2)
        #expect(link.texts.count == 1)   // nothing it would not understand
        _ = await host.takePhoto()
        #expect(b.painter.asked.last?.arrangement.background == .scene("ny_hanok"))
        // Frame and timer are sent when they change, once.
        b.booth.settings.timer = 5; await b.wait(3)
        #expect(link.texts.count == 2 && link.texts[1].contains(#""timer":5"#))
        // The label stays Korean in an English app.
        Localizer.shared.language = .en
        host.showLabel("3번 컷")
        Localizer.shared.language = .ko
        #expect(link.texts.last == #"{"s":"3번 컷","t":"label"}"#)
        link.hear(#"{"t":"bye"}"#); await b.wait(1)
        #expect(host.state == .off && link.texts.last?.contains("bye") == false)
    }

    @Test func aRoomOfTheWebsite() async {
        let b = TogetherBench(), (guest, link) = await joining(b)
        #expect(guest.state == .searching)
        link.deliver(.open)
        #expect(link.sentTexts == [#"{"duo":1,"t":"hello","v":1}"#] && guest.state == .waitingForFrame)
        link.hear(#"{"t":"cfg","edition":"xmas","cfg":{"layout":"wide","bg":"image"},"timer":5,"mirror":false}"#); await b.wait()
        #expect(guest.isConnected && link.shown === b.booth.camera && !guest.mirror)
        #expect(guest.shownArrangement == .website && !guest.canSwap && !guest.canMove(.guest))
        #expect(b.booth.followed?.edition == "xmas" && b.booth.followed?.frame.layout == "wide")
        link.hear(#"{"t":"bg","idx":[0],"sizes":[3]}"#); link.deliver(.bytes(Data("abc".utf8))); link.hear(#"{"t":"bg-done"}"#)
        #expect(b.booth.log.last == "background")
        #expect(guest.labelText == "친구가 촬영을 시작하면 같이 찍혀요")
        link.hear(#"{"t":"label","s":"Press the button"}"#)
        #expect(guest.labelText == "친구가 촬영을 시작하면 같이 찍혀요")
        link.hear(#"{"t":"shots","idx":[2,0],"sizes":[2,1],"full":false,"total":8}"#)
        #expect(guest.labelText == "사진 받는 중… 0/2")
        link.deliver(.bytes(Data("xx".utf8)))
        #expect(guest.labelText == "사진 받는 중… 1/2")
        link.deliver(.bytes(Data("y".utf8))); link.hear(#"{"t":"shots-done"}"#)
        #expect(b.booth.log.last == "all" && b.booth.shots.keys.sorted() == [0, 2] && link.texts.last == #"{"t":"got"}"#)   // the first set always replaces
        // A set that is cut off changes nothing.
        link.hear(#"{"t":"shots","idx":[1],"sizes":[9],"full":true,"total":8}"#); link.hear(#"{"t":"shots-done"}"#)
        #expect(b.booth.shots.keys.sorted() == [0, 2] && guest.receiving == nil)
        link.hear(#"{"t":"shots","idx":[1],"sizes":[0],"full":true,"total":8}"#); link.hear(#"{"t":"shots-done"}"#)
        #expect(b.announcer.said.last == "사진을 받지 못했어요")
        #expect(!guest.mayShoot())
    }

    @Test func onlyOneFriend() async {
        let b = TogetherBench(), (host, link) = await hosting(b, #"{"t":"hello","v":1}"#)
        let second = PreviewLink(peer: "second")
        b.network.hosts[0].deliver(.link(second)); second.deliver(.open)
        #expect(second.sentTexts == [#"{"t":"busy"}"#])
        await b.wait(0.4)
        #expect(second.isClosed && host.isConnected && !link.isClosed)
        let (guest, taken) = await joining(TogetherBench())
        taken.deliver(.open); taken.hear(#"{"t":"busy"}"#)
        #expect(guest.state == .off && guest.status == "이미 다른 친구가 들어와 있어요.")
    }

    @Test func silenceEndsIt() async {
        let b = TogetherBench(), (host, link) = await hosting(b, #"{"t":"hello","v":1}"#)
        await b.wait(9)
        #expect(link.sentTexts.filter { $0.contains("ping") }.count == 3)
        link.hear(#"{"t":"ping"}"#); await b.wait(18)
        #expect(host.isConnected)
        b.booth.isShooting = true
        await b.wait(9)
        #expect(host.state == .off && b.booth.log.last == "cancel" && b.announcer.said.last == "친구와 연결이 끊겼어요. 다시 찍어 주세요")
    }

    @Test func theCodeSurvivesALostServer() async {
        let b = TogetherBench(), host = b.duo()
        await host.create(); await b.wait()
        #expect(host.state == .waiting && host.showsCode && host.spacedCode == "000 001" && host.inviteLink?.absoluteString.hasSuffix("?duo=000001") == true)
        host.copyInvite()
        #expect(b.system.copied == ["같이 네컷 찍어요. 코드 000001\nhttps://shrlak.github.io/momentcut/?duo=000001"] && b.announcer.said == ["링크를 복사했어요"])
        b.system.copies = false; host.copyInvite()
        #expect(b.announcer.said.last == "코드 000001를 친구에게 알려 주세요")
        b.network.hosts[0].deliver(.lost); await b.wait(1.6)
        #expect(b.network.hosts[0].reconnects == 1)
        b.network.hosts[0].deliver(.failed(.server)); await b.wait(4.1)
        #expect(b.network.hosts.count == 2 && b.network.hosts[1].id == b.network.hosts[0].id && host.code == "000001" && b.server.rooms == 1)
        host.appIsBack()
        #expect(b.network.hosts[1].reconnects == 1)
        host.showsCode = false
        #expect(host.state == .waiting)
        host.leave(); await b.wait(1)
        #expect(host.state == .off)
    }

    @Test func aTakenIDGetsANewRoom() async {
        let b = TogetherBench(); b.network.isAutomatic = false
        let host = b.duo()
        await host.create()
        for n in 0..<5 { b.network.hosts[n].deliver(.failed(.idTaken)); await b.wait() }
        #expect(b.network.hosts.count == 6 && b.server.rooms == 6)
        b.network.hosts[5].deliver(.failed(.idTaken)); await b.wait()
        #expect(b.network.hosts.count == 6 && host.state == .off && host.status == "연결 서버에 닿지 못했어요. 잠시 뒤 다시 시도해 주세요." && host.showsCode)
    }

    @Test(arguments: [("rate_limited", 429, "시도가 너무 많아요. 잠시 뒤 다시 해 주세요."), ("server", 503, "방을 만들지 못했어요. 잠시 뒤 다시 시도해 주세요."), ("", 0, "서버에 연결하지 못했어요. 인터넷 연결을 확인해 주세요.")])
    func roomErrors(code: String, status: Int, text: String) async {
        let b = TogetherBench()
        b.server.on("room-create", status, #"{"error":"\#(code)"}"#)
        let host = b.duo()
        await host.create(); await b.wait(1)
        #expect(host.status == text && host.state == .off && host.role == nil && host.showsCode)
    }
    @Test func plansAndCameras() async {
        let b = TogetherBench()
        b.server.on("room-create", 402, #"{"error":"entitlement_required"}"#)
        let host = b.duo()
        await host.create()
        #expect(b.plans.required == [.duo, .duo] && !host.showsCode && host.problem == nil)
        b.plans.open = []
        await host.create()
        #expect(host.state == .off && b.booth.log == ["camera"])
        b.plans.open = [.duo]; b.booth.cameraWorks = false
        await host.create()
        #expect(host.state == .off && !host.showsCode)
    }

    @Test(arguments: [("not_found", 404, "방을 찾지 못했어요. 코드를 다시 확인해 주세요."), ("room_full", 409, "이미 다른 친구가 들어와 있는 방이에요."), ("server", 500, "연결하지 못했어요. 잠시 뒤 다시 시도해 주세요.")])
    func joinErrors(code: String, status: Int, text: String) async {
        let b = TogetherBench(), guest = b.duo()
        guest.typedCode = "12a3"
        await guest.join()
        #expect(guest.typedCode == "123" && guest.status == "6자리 숫자 코드를 입력해 주세요." && b.server.calls("room-join").isEmpty)
        b.server.on("room-join", status, #"{"error":"\#(code)"}"#)
        guest.typedCode = "123 456 7"
        await guest.join()
        #expect(guest.typedCode == "123456" && guest.status == text && guest.state == .off && b.plans.required.isEmpty)
    }
    @Test func joiningThatFailsLater() async {
        for (failure, text) in [(PeerFailure?.some(.unavailable), "방을 찾지 못했어요. 코드를 다시 확인해 주세요."), (.some(.negotiation), "연결하지 못했어요. 잠시 뒤 다시 시도해 주세요."), (nil, "연결이 끊겼어요. 다시 시도해 주세요.")] {
            let (guest, link) = await joining(TogetherBench())
            link.deliver(.closed(failure))
            #expect(guest.status == text && guest.state == .off)
        }
        let b = TogetherBench(), (guest, link) = await joining(b)
        await b.wait(20.1)
        #expect(guest.status == "연결이 오래 걸려요. 코드를 확인하고 다시 시도해 주세요."); await b.wait(1); #expect(link.isClosed)
        let c = TogetherBench(), (quiet, _) = await joining(c)
        quiet.cancelJoin()
        #expect(quiet.state == .off && quiet.status.isEmpty && c.announcer.said.isEmpty)
        quiet.open(code: "004213")
        #expect(quiet.typedCode == "004213" && quiet.status == "친구가 보낸 코드예요. 들어가기를 눌러 주세요." && c.booth.log.isEmpty)
    }

    @Test func aHugeLogoNeverBreaksTheConnection() async {
        let b = TogetherBench()
        b.booth.settings.frame.logo = .init(src: "data:image/png;base64," + String(repeating: "A", count: 1_000_000))
        b.booth.settings.frame.overlay = .init()
        let (host, link) = await hosting(b, #"{"t":"hello","v":1}"#)
        #expect(link.texts[0].utf8.count < DuoModel.largestSettings && !link.texts[0].contains("logo") && host.frameLosesPicture)
        await b.wait(3)
        #expect(link.texts.count == 1)
    }

    /// A picture tool whose PNG has as many bytes as pixels.
    private struct Scaler: ImageTools {
        func decode(_ data: Data) -> (any CanvasImage)? { StubImage("logo", 1000, 1000) }
        func jpeg(_ image: any CanvasImage, quality: Double) -> Data? { nil }
        func png(_ image: any CanvasImage) -> Data? { Data(count: Int(image.pixelWidth * image.pixelHeight)) }
        func fitted(_ image: any CanvasImage, side: Int) -> any CanvasImage { StubImage("logo", Double(side), Double(side)) }
        func pixels(_ image: any CanvasImage) -> PixelData { PixelData(width: 1, height: 1) }
        func image(_ pixels: PixelData) -> any CanvasImage { StubImage("", 1, 1) }
    }
    @Test func aLogoShrinksBeforeItIsLeftOut() {
        var frame = FrameConfig(); frame.logo = .init(src: "data:image/png;base64,AAAA")
        func size(_ f: FrameConfig) -> Int { f.logo?.src.utf8.count ?? 0 }
        #expect(FrameTravel.light(frame, limit: 1000, images: Scaler(), size: size) == frame)
        frame.logo!.src += String(repeating: "A", count: 400_000); frame.logo!.size = 0.4
        let light = FrameTravel.light(frame, limit: 200_000, images: Scaler(), size: size)
        #expect((100_000...200_000).contains(size(light)))
        #expect(light.logo?.size == 0.4)
        #expect(FrameTravel.light(frame, limit: 200_000, logoLimit: 40_000, images: Scaler(), size: size).logo!.src.count < 40_000)
        #expect(FrameTravel.light(frame, limit: 100, images: Scaler(), size: size).logo == nil)
    }

    @Test func aFullChannelIsNotFlooded() async {
        let b = TogetherBench(), link = PreviewLink(peer: "x"), clock = b.time.clock
        link.deliver(.open); link.unsent = 5_000_000
        let task = Task { await link.push(Data(count: 100_000), clock) }
        await b.wait(1)
        #expect(link.sentBytes.isEmpty)
        link.unsent = 4_000_000; await b.wait(0.1)
        #expect(link.sentBytes.map(\.count) == [64_000, 36_000])
        #expect(await task.value)
        link.deliver(.closed(nil))
        #expect(await link.push(Data(count: 1), clock) == false)
    }
}
}
