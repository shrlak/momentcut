import Foundation
@testable import MomentFeatures
import MomentServices
import Testing

extension TogetherModelTests { @MainActor @Suite(.serialized) struct TogetherRemoteTests {
    private func host(_ b: TogetherBench, _ camera: PreviewRemoteBooth) -> RemoteHostModel {
        RemoteHostModel(rooms: b.rooms, network: b.network, plans: b.plans, announcer: b.announcer, device: b.device, booth: camera, clock: b.time.clock)
    }
    private func phone(_ b: TogetherBench) -> RemoteModel { RemoteModel(rooms: b.rooms, network: b.network, plans: b.plans, announcer: b.announcer, device: b.device, clock: b.time.clock) }
    private func ready(_ screen: RemoteStatus.Screen = .cam) -> RemoteStatus { var s = RemoteStatus(); s.screen = screen; s.canStart = screen == .cam; s.timer = 3; return s }

    @Test func aPhoneTakesTheShutter() async {
        let b = TogetherBench(), booth = PreviewRemoteBooth(), host = host(b, booth), phone = phone(b)
        booth.status = ready()
        await host.open(); await b.wait()
        #expect(host.state == .waiting && host.status == "폰을 기다리고 있어요…" && host.spacedCode == "000 001" && b.server.calls("room-create")[0].contains("remote"))
        #expect(host.link?.absoluteString == "https://shrlak.github.io/momentcut/?remote=mc" + String(repeating: "1", count: 32))
        host.copyLink()
        #expect(b.announcer.said == ["링크를 복사했어요. 폰에서 열어 주세요"])
        phone.open(link: host.link!.absoluteString); await b.wait()
        #expect(phone.state == .connected && phone.pill == "연결됨" && host.isConnected && !host.isShown && b.device.awake == ["remote"])
        #expect(phone.line == "준비되면 셔터를 눌러요" && phone.shutterText == "촬영 시작" && phone.canShoot && phone.timer == 3 && phone.total == 8)
        #expect(b.plans.required == [.remote])   // only the camera side

        phone.shoot(); #expect(booth.log == ["press"] && b.device.taps == [.press])
        booth.status.isShooting = true; booth.status.canStart = false; booth.status.count = 3; booth.status.label = "1 / 8"
        host.cameraChanged(); await b.wait(0.1)
        #expect(phone.count == 3 && phone.line == "1 / 8" && phone.shutterText == "카운트다운 중" && !phone.canShoot && phone.canStop && !phone.canSetTimer)
        #expect(b.device.taps.last == .count)
        booth.status.count = 0; booth.status.taken = 1
        host.tookShot(0); await b.wait(0.1)
        #expect(phone.flashes == 1 && phone.taken == 1 && phone.shutterText == "찍는 중…" && b.device.taps.last == .shot)
        booth.status.isWaiting = true; host.cameraChanged(); await b.wait(0.1)
        #expect(phone.line == "1 / 8 · 셔터를 눌러 찍어요" && phone.shutterText == "찰칵" && phone.canShoot)
        phone.stop(); await b.wait(0.1)
        #expect(booth.log.last == "stop" && b.announcer.said.last == "촬영을 멈췄어요")
        booth.status = ready(); booth.status.canRetake = true; host.cameraChanged(); await b.wait(0.1)
        phone.setTimer(10); phone.retake()
        #expect(booth.log.suffix(2) == ["timer 10", "retake"])
        booth.status.retake = 2; host.cameraChanged(); await b.wait(0.1)
        #expect(phone.line == "3번 컷을 다시 찍어요" && phone.shutterText == "다시 찍기" && phone.timer == 10)

        host.disconnect(); await b.wait(1)
        #expect(phone.state == .lost(retries: false) && phone.pill == "촬영 기기에서 연결을 끊었어요" && b.announcer.said.last == "폰 리모컨 연결을 끊었어요" && b.device.awake.isEmpty)
        #expect(b.network.hosts[0].isClosed && b.server.calls("room-create").last!.contains("close"))
    }

    @Test func otherScreensAnswer() async {
        let b = TogetherBench(), booth = PreviewRemoteBooth(), host = host(b, booth)
        await host.open(); await b.wait()
        let link = PreviewLink(peer: "web")
        b.network.hosts[0].deliver(.link(link)); link.deliver(.open)
        func answer(_ status: RemoteStatus, _ command: String) -> String? {
            booth.status = status
            link.hear(command)
            return link.sentTexts.last { $0.contains(#""msg""#) }.flatMap { if case .say(let t)? = RemoteEvent($0) { t } else { nil } }
        }
        let shoot = #"{"t":"shoot"}"#
        #expect(answer(ready(.select), shoot) == "지금은 사진을 고르는 화면이에요.")
        #expect(answer(ready(.other), shoot) == "먼저 촬영 화면을 열어 주세요.")
        var busy = ready(); busy.canStart = false; busy.isShooting = true
        #expect(answer(busy, shoot) == "카운트다운 중이에요.")
        #expect(answer(busy, #"{"t":"timer","v":3}"#) == "찍는 중에는 타이머를 바꿀 수 없어요.")
        #expect(answer(ready(), #"{"t":"stop"}"#) == "찍는 중이 아니에요.")
        #expect(answer(ready(), #"{"t":"retake"}"#) == "다시 찍을 컷이 없어요.")
        #expect(answer(ready(), #"{"t":"timer","v":4}"#) == "찍는 중에는 타이머를 바꿀 수 없어요.")
        var led = ready(); led.isLedByFriend = true
        #expect(answer(led, shoot) == "같이 찍기에서는 친구 쪽에서 찍어요.")
        #expect(booth.log.isEmpty)
        // A second phone is refused, the first stays.
        let second = PreviewLink(peer: "2")
        b.network.hosts[0].deliver(.link(second)); second.deliver(.open); await b.wait(0.4)
        #expect(second.sentTexts == [#"{"t":"busy"}"#] && second.isClosed && host.isConnected)
        // Silence for more than 15 seconds
        await b.wait(18.1)
        #expect(host.state == .waiting && host.status == "폰과 연결이 끊겼어요. QR을 다시 찍으면 돼요." && b.announcer.said.last == "폰과 연결이 끊겼어요")
        await b.wait(20 * 60)
        #expect(host.state == .off && host.status == "오래 연결이 없어서 닫았어요.")
    }

    @Test func worksWithoutTheServer() async {
        let b = TogetherBench(), host = host(b, PreviewRemoteBooth())
        b.server.on("room-create", 0, ""); b.server.on("turn-credentials", 0, "")
        await host.open(); await b.wait()
        #expect(host.state == .waiting && host.code.isEmpty && host.link!.absoluteString.contains("?remote=mcrc") && b.network.servers[0] == IceServer.stunOnly)
        b.network.hosts[0].deliver(.lost); await b.wait(1.6)
        #expect(b.network.hosts[0].reconnects == 1)
        b.network.hosts[0].deliver(.failed(.server))
        #expect(host.state == .failed && host.status == "연결 서버에 닿지 못했어요. 잠시 뒤 다시 시도해 주세요.")
        await host.open(); await b.wait()
        #expect(host.state == .waiting)
        b.plans.open = []; host.disconnect(); await host.open()
        #expect(host.state == .off && !host.isShown)
    }

    @Test func thePhoneTriesThreeTimes() async {
        let b = TogetherBench(), phone = phone(b)
        b.network.isAutomatic = false
        let link = "https://shrlak.github.io/momentcut/?remote=mcrc" + String(repeating: "ab", count: 16)
        phone.open(link: link); await b.wait()
        #expect(phone.state == .connecting && phone.pill == "연결 중…")
        for (n, wait) in [1.5, 3, 4.5].enumerated() {
            b.network.joined[n].deliver(.closed(.server))
            #expect(phone.state == .lost(retries: true) && phone.pill == "연결하지 못했어요")
            await b.wait(wait - 0.1); #expect(b.network.joined.count == n + 1)
            await b.wait(0.2); #expect(b.network.joined.count == n + 2)
        }
        b.network.joined[3].deliver(.closed(nil))
        #expect(phone.state == .lost(retries: false) && phone.line == "연결이 끊겼어요.")
        phone.reconnect(); await b.wait()
        #expect(b.network.joined.count == 5)
        b.network.joined[4].deliver(.closed(.unavailable)); await b.wait(10)
        #expect(phone.pill == "촬영 기기를 찾지 못했어요" && b.network.joined.count == 5)
        phone.appIsBack(); await b.wait()
        #expect(b.network.joined.count == 6)
        // The other side falls silent.
        b.network.joined[5].deliver(.open); await b.wait(12.5); #expect(phone.state == .connected)
        await b.wait(3); #expect(phone.state != .connected)
        phone.appWentBack(); phone.end()
        #expect(phone.state == .entry && phone.pill == "대기")
        let tries = b.network.joined.count; await b.wait(20)
        #expect(b.network.joined.count == tries)
        phone.open(link: "https://shrlak.github.io/momentcut/?remote=me")
        #expect(phone.state == .entry && phone.pill == "주소가 올바르지 않아요")
    }

    @Test func aCodeWorksToo() async {
        let b = TogetherBench(), phone = phone(b)
        #expect(await phone.open())
        phone.typedCode = "12 3"; await phone.join()
        #expect(phone.codeProblem == "6자리 코드를 입력해 주세요.")
        b.server.on("room-join", 400, #"{"error":"bad_request"}"#)
        phone.typedCode = "123 456"; await phone.join()
        #expect(phone.codeProblem == "코드 연결은 아직 쓸 수 없어요. QR을 찍어 연결해 주세요.")
        b.server.on("room-join", 404, #"{"error":"not_found"}"#); await phone.join()
        #expect(phone.codeProblem == "방을 찾지 못했어요. 코드를 다시 확인해 주세요.")
        b.server.on("room-join", 200, #"{"peerId":"mc\#(String(repeating: "7", count: 32))"}"#); await phone.join(); await b.wait()
        #expect(b.server.calls("room-join").last!.contains(#""remote""#) && b.network.joined.count == 1)
        b.plans.open = []
        #expect(await phone.open() == false)
    }
}
}
