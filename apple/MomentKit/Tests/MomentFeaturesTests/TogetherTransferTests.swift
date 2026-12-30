import Foundation
@testable import MomentFeatures
import MomentServices
import Testing

extension TogetherModelTests { @MainActor @Suite(.serialized) struct TogetherTransferTests {
    private func sender(_ b: TogetherBench, _ files: @escaping @MainActor () async -> [SendFile]) -> QRSendModel { QRSendModel(rooms: b.rooms, network: b.network, system: b.system, edition: { "ny" }, files: files, clock: b.time.clock) }
    private func receiver(_ b: TogetherBench) -> ReceiveModel { ReceiveModel(rooms: b.rooms, network: b.network, announcer: b.announcer, system: b.system, sharing: b.sharing, saver: b.saver, outbox: b.outbox, clock: b.time.clock) }

    @Test func severalPhonesGetTheNewestFiles() async {
        let b = TogetherBench()
        var strip = "first"
        let film = SendFile(name: "momentcut-1.webm", type: "video/webm;codecs=vp9", data: Data(count: 70_000))
        let send = sender(b) { [SendFile(name: "momentcut-1.png", type: "image/png", data: Data(strip.utf8)), film] }
        await send.open(); await b.wait()
        #expect(send.state == .ready && send.status == "QR을 찍어 주세요" && send.link?.absoluteString == "https://shrlak.github.io/momentcut/?get=random0&ed=ny" && b.system.awake == ["send"])
        let one = receiver(b), two = receiver(b)
        strip = "changed"
        #expect(one.open(send.link!.absoluteString)); #expect(two.open(send.link!.absoluteString)); await b.wait(1)
        for phone in [one, two] { #expect(phone.state == .done && phone.progress == 1 && phone.files.map(\.data) == [Data("changed".utf8), film.data] && phone.files[1].type == film.type) }
        #expect(send.state == .sent && b.network.links[0].sentBytes.map(\.count) == [7, 64_000, 6_000])
        #expect(b.network.links[0].sentTexts.count == 2 && b.network.links[0].sentTexts[1] == #"{"t":"done"}"#)
        await one.save(one.files[0]); #expect(b.saved == ["momentcut-1.png"] && one.saved == ["momentcut-1.png"] && b.announcer.said.last == "사진을 ‘Moment Cut’ 앨범에 저장했어요")
        await one.save(one.files[1]); #expect(b.saved.count == 1 && b.sharing.shared[0].files[0].name == film.name && b.sharing.contents == [film.data] && one.saved.count == 2 && !one.note(one.files[1]).isEmpty && one.kind(one.files[1]) == .film)
        // Closing the sheet leaves the code alive.
        send.close(); #expect(!b.network.hosts[0].isClosed)
        await send.open(); #expect(send.state == .ready && b.network.hosts.count == 1)
        b.network.hosts[0].deliver(.lost); await send.open(); #expect(send.status == "다시 연결하는 중…" && b.network.hosts[0].reconnects == 1)
        b.network.hosts[0].deliver(.open(id: "random0")); #expect(send.state == .ready)
        send.end(); #expect(b.network.hosts[0].isClosed && send.state == .off)
    }

    @Test func aSenderWithoutServerStartsAnew() async {
        let b = TogetherBench(), send = sender(b) { [] }; b.network.isAutomatic = false
        await send.open(); #expect(send.status == "QR을 만드는 중…")
        b.network.hosts[0].deliver(.failed(.server)); #expect(send.status == "연결 서버에 닿지 못했어요. 잠시 뒤 다시 눌러 주세요")
        await send.open(); #expect(b.network.hosts.count == 2)
        // A phone leaves in the middle.
        b.network.hosts[1].deliver(.open(id: "x"))
        let phone = PreviewLink(peer: "p"); b.network.hosts[1].deliver(.link(phone)); phone.deliver(.open); await b.wait()
        #expect(send.state == .broken && send.status == "보내다가 끊겼어요. QR을 다시 찍어 주세요")
    }

    @Test func receivingFromTheWebsite() async {
        let b = TogetherBench(), phone = receiver(b); b.network.isAutomatic = false
        #expect(!phone.open("https://shrlak.github.io/momentcut/"))
        #expect(phone.open("https://shrlak.github.io/momentcut/?get=abc-1&ed=xmas")); await b.wait()
        #expect(phone.state == .connecting && b.network.joined.count == 1)
        await b.wait(25.1); #expect(phone.status == "연결이 오래 걸려요. 보내는 기기의 QR 창이 열려 있는지 확인하고 다시 시도해 주세요.")
        phone.retry(); await b.wait(); b.network.joined[1].deliver(.closed(.unavailable))
        #expect(phone.status == "QR이 만료됐어요. 보내는 기기에서 QR을 다시 열고 찍어 주세요.")
        phone.retry(); await b.wait(); b.network.joined[2].deliver(.closed(.negotiation))
        #expect(phone.status == "연결하지 못했어요. 잠시 뒤 다시 시도해 주세요.")
        phone.retry(); await b.wait()
        let link = b.network.joined[3]
        link.deliver(.open); link.hear(#"{"t":"meta","files":[{"name":"a.png","type":"image/png","size":2},{"name":"b.gif","type":"image/gif","size":4}]}"#)
        link.deliver(.bytes(Data("aa".utf8))); link.deliver(.bytes(Data("bb".utf8)))
        #expect(phone.files.count == 1 && abs(phone.progress - 4.0 / 6) < 0.01 && phone.state == .receiving)
        link.deliver(.closed(nil))
        #expect(phone.status == "연결이 끊겼어요. QR을 다시 찍어 주세요." && phone.files.count == 1 && b.system.awake.isEmpty)   // what has arrived stays
    }

    @Test func theCardsOfTheSection() async {
        let b = TogetherBench(), guests = GuestsHostModel(rooms: b.rooms, network: b.network, plans: b.plans, announcer: b.announcer, system: b.system, saver: b.saver, images: b.images, exits: b.exits, files: b.files, clock: b.time.clock)
        var isEvent = false
        let section = TogetherModel(plans: b.plans, guests: guests) { isEvent }
        #expect(section.cards(.friends) == [.duo, .relay, .remote] && section.cards(.event) == [.guests])
        b.plans.open = [.gallery]
        #expect(section.needsPlan(.duo) && !section.needsPlan(.guests))
        _ = await guests.open(); await b.wait()
        #expect(section.title(.guests) == "손님 폰 갤러리 열기" && section.text(.guests) == "받은 사진 0장 · 다시 열어 QR을 보여 줘요" && section.isRunning(.guests))
        isEvent = true; #expect(section.cards(.friends).isEmpty)
        #expect(TogetherModel.destination("https://shrlak.github.io/momentcut/?relay=\(TogetherServer.relay)") == .relay(id: TogetherServer.relay))
    }
}
}
