import Foundation
import MomentEngine
@testable import MomentFeatures
import MomentServices
import Testing

extension TogetherModelTests { @MainActor @Suite(.serialized) struct TogetherGuestTests {
    private func host(_ b: TogetherBench, album: @escaping @MainActor (Data, GuestPhoto) async -> Bool = { _, _ in true }) -> GuestsHostModel {
        GuestsHostModel(rooms: b.rooms, network: b.network, plans: b.plans, announcer: b.announcer, device: b.device, images: b.images, exits: b.exits, files: b.files, addToEvent: album, clock: b.time.clock)
    }
    private final class Used { var frames: [(FrameConfig, Bool)] = [] }
    private func guest(_ b: TogetherBench, _ used: Used = Used()) -> GuestModel {
        GuestModel(rooms: b.rooms, network: b.network, announcer: b.announcer, images: b.images, use: { used.frames.append(($0, $1 != nil)) }, clock: b.time.clock)
    }
    private func arrive(_ b: TogetherBench) -> PreviewLink { let link = PreviewLink(peer: "g"); b.network.hosts.last!.deliver(.link(link)); link.deliver(.open); return link }
    private func give(_ link: PreviewLink, _ text: String, type: String = "image/png") {
        let data = Data(text.utf8)
        link.hear(GalleryMessage.photo(name: "x.png", size: data.count, type: type).text); link.deliver(.bytes(data)); link.hear(GalleryMessage.end.text)
    }

    @Test func aGuestsStripArrives() async {
        let b = TogetherBench(), used = Used(), host = host(b), guest = guest(b, used)
        b.exits.frame.edition = "bday"; b.exits.frame.titleText = "생일"; b.exits.frame.bg = "image"; b.exits.framePhoto = StubImage(String(repeating: "p", count: 50_000), 10, 10)
        #expect(await host.open()); await b.wait()
        #expect(host.state == .ready && host.link?.absoluteString == "https://shrlak.github.io/momentcut/?join=000001&ed=bday" && host.status == "QR을 찍으면 손님 폰이 연결돼요")
        guest.open(host.link!.absoluteString); await b.wait()
        #expect(guest.state == .connected && host.guestCount == 1 && b.server.calls("room-join")[0].contains("gallery"))
        // Too large for one message: came in pieces, with its photo.
        #expect(b.network.links[0].sentTexts.first == #"{"edition":"bday","size":\#(b.network.links[0].sentBytes.reduce(0) { $0 + $1.count }),"t":"cfg"}"#)
        #expect(used.frames.count == 1 && used.frames[0].0.titleText == "생일" && used.frames[0].0.edition == "bday" && used.frames[0].1)
        #expect(b.network.joined[0].sentTexts.isEmpty)   // no hello

        let strip = Data(String(repeating: "s", count: 150_000).utf8)
        let sending = Task { await guest.send { strip } }
        await b.wait(1); await sending.value
        #expect(guest.sending == .sent && guest.sendButton == "한 번 더 보내기" && guest.sendingText == "보냈어요. 다시 꾸며서 또 보낼 수 있어요")
        #expect(host.photos.count == 1 && host.photos[0].id == 1 && host.photos[0].name.wholeMatch(of: #/momentcut-guest-001-\d{8}-\d{6}\.png/#) != nil && host.new == [1])
        #expect(try! Data(contentsOf: host.file(host.photos[0])) == strip)
        #expect(b.network.joined[0].sentTexts[0].wholeMatch(of: #/\{"name":"momentcut-\d{8}-\d{6}\.png","size":150000,"t":"photo","type":"image/png"\}/#) != nil)
        #expect(b.announcer.said.sorted() == ["새 사진이 왔어요", "행사 갤러리로 보냈어요"])
        await b.wait(16)
        #expect(host.new.isEmpty)
        // A new frame of the host waits until the next round.
        guest.roundStarted()
        b.exits.frame.titleText = "새 프레임"; b.exits.frame.bg = "mcb_ivory"; host.frameChanged(); await b.wait()
        #expect(used.frames.count == 1 && b.announcer.said.last == "호스트가 프레임을 바꿨어요. 다음 촬영부터 적용돼요")
        guest.roundEnded()
        #expect(used.frames.last?.0.titleText == "새 프레임" && guest.sending == .idle)
        guest.leave(); await b.wait()
        #expect(host.guestCount == 0 && !guest.isGuest)
    }

    @Test func picturesSurviveARestart() async {
        let b = TogetherBench(), first = host(b)
        _ = await first.open(); await b.wait()
        let link = arrive(b)
        give(link, "one"); give(link, "two", type: "image/jpeg"); give(link, "")
        #expect(link.sentTexts.filter { $0 == #"{"t":"ok"}"# }.count == 2 && first.photos.map(\.id) == [2, 1] && first.photos[0].name.hasSuffix(".jpg"))
        let second = host(b)
        #expect(second.photos == first.photos && !second.isOpen)
        // Closing keeps them; only the own button deletes.
        await first.close()
        #expect(b.announcer.asked.last?.message == "손님이 더 보낼 수 없어요. 받은 사진은 이 기기에 남아요." && first.state == .closed && first.photos.count == 2 && link.isClosed)
        #expect(b.announcer.said.last == "손님 갤러리를 닫았어요")
        b.announcer.answer = false; await first.deleteAll()
        #expect(first.photos.count == 2)
        b.announcer.answer = true; await first.deleteAll()
        #expect(first.photos.isEmpty && !b.files.exists("guests/" + second.photos[0].name))
        _ = await first.open(); await b.wait()
        give(arrive(b), "three")
        #expect(first.photos[0].id == 3)   // numbers go on
    }

    @Test func viewerSlideshowAndSaving() async {
        let b = TogetherBench(), host = host(b)
        _ = await host.open(); await b.wait()
        let link = arrive(b)
        await host.saveAll(); host.startSlideshow()
        #expect(b.device.savedURLs.isEmpty && host.slide == nil)
        for t in ["a", "b", "c"] { give(link, t) }
        host.view(host.photos[0])
        #expect(host.viewedCaption == "#3 · 3장 중")
        host.viewOlder(); #expect(host.viewed?.id == 2)
        host.viewNewer(); host.viewNewer(); #expect(host.viewed?.id == 1)
        await host.save(host.viewed!); host.closeViewer()
        #expect(b.device.savedURLs.map(\.lastPathComponent) == [host.photos[2].name])
        host.startSlideshow(); #expect(host.slide?.id == 3 && host.slideCaption == "#3 · 받은 사진 3장 · 눌러서 닫기")
        await b.wait(5.1); #expect(host.slide?.id == 1)
        give(link, "d"); host.nextSlide(); #expect(host.slide?.id == 4)
        host.nextSlide(); #expect(host.slide?.id == 1)
        host.disappeared(); await b.wait(6); #expect(host.slide == nil)
        await host.saveAll()
        #expect(b.device.savedURLs.count == 5 && b.announcer.said.suffix(2) == ["4장을 저장하고 있어요", "모두 저장했어요"])
        host.appeared(); #expect(b.device.awake == ["guests"])
    }

    @Test func theEventAlbumGetsThemToo() async {
        let b = TogetherBench()
        var album: [Data] = [], isFull = false
        let host = host(b) { data, _ in if !isFull { album.append(data) }; return !isFull }
        _ = await host.open(); await b.wait()
        let link = arrive(b)
        give(link, "one"); await b.wait()
        isFull = true; give(link, "two"); await b.wait()
        #expect(album == [Data("one".utf8)] && host.photos.count == 2 && b.announcer.said.last == "보관함이 가득 차서 손님 사진을 행사 앨범에 담지 못했어요")
    }

    @Test func theCodeRepairsItself() async {
        let b = TogetherBench(), host = host(b)
        b.server.on("room-create", 429, #"{"error":"rate_limited","retryAfter":30}"#)
        _ = await host.open()
        #expect(host.state == .repairing && host.status == "시도가 너무 많아요. 잠시 뒤 다시 해 주세요." && host.isOpen)
        host.copyLink(); #expect(b.announcer.said == ["QR을 만드는 중이에요. 잠시만 기다려 주세요"])
        let bench = TogetherBench(), other = self.host(bench)
        _ = await other.open(); await bench.wait()
        bench.network.isAutomatic = false
        bench.network.hosts[0].deliver(.lost); #expect(other.status == "연결 서버에 다시 붙는 중이에요…")
        await bench.wait(1.6); #expect(bench.network.hosts[0].reconnects == 1)
        await bench.wait(7); #expect(bench.network.hosts.count == 2 && bench.network.hosts[1].id == bench.network.hosts[0].id)
        for n in 1...3 { bench.network.hosts[n].deliver(.failed(.server)); await bench.wait(3.1) }
        #expect(bench.network.hosts.count == 5 && bench.network.hosts[4].id != bench.network.hosts[0].id && bench.server.rooms == 2)
        #expect(bench.announcer.said == ["QR이 새로 바뀌었어요. 손님은 새 QR을 찍어 주세요"] && other.link == nil)
        bench.network.hosts[4].deliver(.open(id: "x")); #expect(other.state == .ready && other.link!.absoluteString.contains("join=000002"))
        let c = TogetherBench(), poor = self.host(c); c.plans.open = []
        #expect(await poor.open() == false && poor.state == .closed)
    }

    @Test func guestsHearWhyItFails() async {
        for (status, code, trouble) in [(404, "not_found", GuestModel.Trouble.notFound), (429, "rate_limited", .tooOften), (500, "server", .failed)] {
            let b = TogetherBench(), guest = guest(b)
            b.server.on("room-join", status, #"{"error":"\#(code)"}"#)
            guest.open("https://shrlak.github.io/momentcut/?join=123456&ed=val"); await b.wait()
            #expect(guest.state == .apart(trouble) && guest.edition == "val")
        }
        let b = TogetherBench(), guest = guest(b); b.network.isAutomatic = false
        guest.open("https://shrlak.github.io/momentcut/?join=old-peer-id&ed=val"); await b.wait()
        #expect(b.server.calls("room-join").isEmpty && guest.state == .connecting)
        await b.wait(20.1); #expect(b.network.joined.count == 2)   // once more by itself
        await b.wait(20.1); #expect(guest.state == .apart(.slow) && guest.banner == "연결이 오래 걸려요. 와이파이나 데이터를 확인하고 다시 시도해 주세요.")
        guest.retry(); await b.wait(); b.network.joined[2].deliver(.closed(.unavailable)); await b.wait()
        #expect(guest.state == .apart(.notFound) && b.network.joined.count == 3)
    }

    @Test func sendingConnectsAgainButNeverTwice() async {
        let b = TogetherBench(), guest = guest(b); b.network.isAutomatic = false
        guest.open("?join=peer&ed=xmas"); await b.wait()
        b.network.joined[0].deliver(.open); await b.wait()
        b.network.joined[0].deliver(.closed(nil))
        #expect(guest.state == .apart(.lost) && guest.sending == .idle)
        let sending = Task { await guest.send { Data("png".utf8) } }
        await b.wait(); #expect(guest.sending == .connecting && guest.isBusy)
        b.network.joined[1].deliver(.open); await b.wait()
        #expect(guest.sending == .confirming && b.network.joined[1].sentTexts.last == #"{"t":"end"}"#)
        await b.wait(25.1); await sending.value
        #expect(guest.sending == .failed("보냈는지 확인하지 못했어요. 호스트 화면을 확인하고 필요하면 다시 보내 주세요") && b.network.joined.count == 2)
        await guest.send { nil }
        #expect(guest.sending == .failed("사진을 만들지 못했어요. 다시 눌러 주세요"))
        // Leaving in the middle ends quietly.
        let last = Task { await guest.send { Data("png".utf8) } }
        await b.wait(); guest.leave(); await last.value
        #expect(guest.state == .off && guest.sending == .idle)
    }

    @Test func aFrameWithoutItsPhotoGetsAPlainBackground() async {
        let b = TogetherBench(), used = Used(), guest = guest(b, used); b.network.isAutomatic = false
        guest.open("?join=peer&ed=xmas"); await b.wait()
        b.network.joined[0].deliver(.open)
        b.network.joined[0].hear(#"{"t":"cfg","edition":"ny","cfg":{"bg":"image","titleText":"새해"}}"#)
        #expect(used.frames.count == 1 && used.frames[0].0.bg != "image" && used.frames[0].0.titleText == "새해" && !used.frames[0].1 && guest.edition == "ny")
        b.network.joined[0].hear(#"{"t":"cfg","edition":"ny","cfg":{"bg":"image","titleText":"새해"}}"#)
        #expect(used.frames.count == 1)
    }
}
}
