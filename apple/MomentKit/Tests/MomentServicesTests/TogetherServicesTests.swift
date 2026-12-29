import Foundation
import MomentEngine
import Testing
@testable import MomentServices
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private func api(_ server: FakeServer) -> APIClient {
    server.on("accounts:signUp", 200, #"{"idToken":"T1","refreshToken":"R1","expiresIn":"3600","localId":"u1"}"#)
    return APIClient(transport: server, session: AuthSession(transport: server, secrets: MemoryStore()))
}
private func json(_ text: String) -> NSDictionary { Wire.read(text)! as NSDictionary }
private func body(_ request: URLRequest?) -> NSDictionary { json(String(decoding: request?.httpBody ?? Data("{}".utf8), as: UTF8.self)) }
private let relayID = "abcdefghijklmnopqrstuv"

@Suite struct TogetherRoomTests {
    private let peer = "mc" + String(repeating: "a1", count: 16)

    @Test func createsRenewsAndClosesARoom() async throws {
        let server = FakeServer(), time = ManualClock(), start = time.now.timeIntervalSince1970 * 1000
        let peer = peer
        server.on { r in
            guard r.url!.path == "/v1/room-create" else { return nil }
            switch body(r)["action"] as? String {
            case "create": return (200, #"{"roomId":"r1","kind":"duo","code":"004213","peerId":"\#(peer)","expiresAt":\#(start + 7_200_000)}"#)
            case "renew": return (200, #"{"roomId":"r1","expiresAt":\#(time.now.timeIntervalSince1970 * 1000 + 7_200_000)}"#)
            default: return (200, #"{"ok":true}"#)
            }
        }
        let rooms = RoomService(api: api(server), clock: time.clock)
        let room = try await rooms.create(.duo)
        #expect(room.code == "004213" && room.peerId == peer)
        #expect(body(server.requests.last) == ["action": "create", "kind": "duo"])
        #expect(server.requests.last?.url?.absoluteString == "https://moment-cut-api.spencerkim1235.workers.dev/v1/room-create")
        await time.advance(104 * 60)
        #expect(server.count("room-create") == 1)
        await time.advance(2 * 60)   // 15 minutes before the end
        #expect(server.count("room-create") == 2)
        #expect(body(server.requests.last) == ["action": "renew", "roomId": "r1"])
        await time.advance(105 * 60)
        #expect(server.count("room-create") == 3)
        await rooms.close(room)
        #expect(body(server.requests.last) == ["action": "close", "roomId": "r1"])
        await time.advance(10 * 3600)
        #expect(server.count("room-create") == 4)
    }

    @Test func triesARenewalAgainEveryMinute() async throws {
        let server = FakeServer(), time = ManualClock(), start = time.now.timeIntervalSince1970 * 1000, peer = peer
        server.on { r in
            guard r.url!.path == "/v1/room-create" else { return nil }
            return body(r)["action"] as? String == "create" ? (200, #"{"roomId":"r1","code":"123456","peerId":"\#(peer)","expiresAt":\#(start + 7_200_000)}"#) : (503, #"{"error":"server"}"#)
        }
        let rooms = RoomService(api: api(server), clock: time.clock)
        _ = try await rooms.create(.gallery)
        await time.advance(3 * 3600)
        // at minute 105, 106 … 119; with 60 seconds left it gives up
        #expect((15...16).contains(server.count("room-create")))
    }

    @Test func joinsWithDigitsOnly() async throws {
        let server = FakeServer()
        server.on("room-join", 200, #"{"peerId":"mcx","kind":"remote","expiresAt":1}"#)
        let rooms = RoomService(api: api(server))
        #expect(try await rooms.join("004 213", .remote) == "mcx")
        #expect(body(server.requests.last) == ["code": "004213", "kind": "remote"])
        await #expect(throws: APIError.self) { _ = try await rooms.join("12345", .duo) }
        await #expect(throws: APIError.self) { _ = try await rooms.join("١٢٣٤٥٦", .duo) }
        #expect(server.count("room-join") == 1)
    }

    @Test(arguments: [(404, "not_found"), (409, "room_full"), (429, "rate_limited"), (402, "entitlement_required"), (503, "server")])
    func passesErrorsOn(status: Int, code: String) async {
        let server = FakeServer()
        server.on("room-", status, #"{"error":"\#(code)","retryAfter":40}"#)
        let rooms = RoomService(api: api(server))
        await #expect { _ = try await rooms.join("123456", .duo) } throws: { ($0 as? APIError)?.code == code && ($0 as? APIError)?.retryAfter == 40 }
        await #expect { _ = try await rooms.create(.duo) } throws: { ($0 as? APIError)?.code == code }
    }

    @Test func refusesARoomWithoutAProperCode() async {
        let server = FakeServer()
        server.on("room-create", 200, #"{"roomId":"r1","code":"42","peerId":"x"}"#)
        await #expect(throws: APIError.self) { _ = try await RoomService(api: api(server)).create(.duo) }
    }

    @Test func keepsIceServersUntilTenMinutesBeforeTheEnd() async {
        let server = FakeServer(), time = ManualClock()
        var works = true
        server.on { r in
            guard r.url!.path == "/v1/turn-credentials" else { return nil }
            return works ? (200, #"{"iceServers":[{"urls":["stun:a:3478","turn:a:53?transport=udp","turn:a:443","https://no"],"username":"u","credential":"c"},{"urls":"stun:b:53"}],"ttl":3600,"expiresAt":\#(time.now.timeIntervalSince1970 * 1000 + 3_600_000)}"#) : (500, "{}")
        }
        let rooms = RoomService(api: api(server), clock: time.clock)
        let list = [IceServer(urls: ["stun:a:3478", "turn:a:443"], username: "u", credential: "c")]
        async let one = rooms.iceServers(), two = rooms.iceServers()
        #expect(await (one, two) == (list, list))
        #expect(server.count("turn-credentials") == 1)
        #expect(body(server.requests.last) == [:])
        await time.advance(49 * 60)
        _ = await rooms.iceServers()
        #expect(server.count("turn-credentials") == 1)
        works = false
        await time.advance(5 * 60)
        #expect(await rooms.iceServers() == list)   // the old list still has minutes left
        await time.advance(6 * 60)
        #expect(await rooms.iceServers() == IceServer.stunOnly)
    }
}

/// A socket that keeps what was sent.
private final class FakeSocket: PeerSocket {
    var onText: ((String) -> Void)?
    var onClose: (() -> Void)?
    var url: URL?
    var sent: [String] = []
    var isClosed = false
    func open(_ url: URL) { self.url = url }
    func send(_ text: String) { sent.append(text) }
    func close() { isClosed = true }
}

/// The expected messages were printed by lib/peerjs.min.js itself, run in Node with a fake browser.
@MainActor @Suite struct TogetherSignallingTests {
    private final class Bench {
        let server = FakeServer(), time = ManualClock()
        var sockets: [FakeSocket] = [], signals: [PeerSignal] = []
        lazy var peer = PeerSignalling(transport: server, clock: time.clock) { let s = FakeSocket(); self.sockets.append(s); return s }
        init() { peer.onSignal = { [unowned self] in signals.append($0) } }
    }

    @Test func registersTheRoomsID() async {
        let b = Bench()
        await b.peer.start(id: "mcabc")
        let url = b.sockets[0].url!.absoluteString
        #expect(url.wholeMatch(of: #/wss://0\.peerjs\.com:443/peerjs\?key=peerjs&id=mcabc&token=[0-9a-z]{11}&version=1\.5\.5/#) != nil)
        #expect(!b.peer.isOnline)
        b.sockets[0].onText?(#"{"type":"OPEN"}"#)
        #expect(b.signals == [.open(id: "mcabc")] && b.peer.isOnline)
        await b.time.advance(5)
        #expect(b.sockets[0].sent == [#"{"type":"HEARTBEAT"}"#])
        // The line breaks: same id, same token.
        b.sockets[0].onClose?()
        #expect(b.signals.last == .lost)
        b.peer.reconnect(); b.peer.reconnect()
        #expect(b.sockets.count == 2 && b.sockets[1].url!.absoluteString == url)
        await b.time.advance(5)
        #expect(b.sockets[0].sent.count == 1 && b.sockets[1].sent.count == 1)
        b.peer.close()
        #expect(b.sockets[1].isClosed)
        b.peer.reconnect()
        #expect(b.sockets.count == 2)
    }

    @Test func asksForARandomID() async {
        let b = Bench()
        b.server.on("/peerjs/id?ts=", 200, "0a1b-22")
        await b.peer.start()
        #expect(b.server.requests[0].url!.absoluteString.wholeMatch(of: #/https://0\.peerjs\.com(:443)?/peerjs/id\?ts=[0-9.e-]+&version=1\.5\.5/#) != nil)
        #expect(b.peer.id == "0a1b-22" && b.sockets[0].url!.query()!.contains("id=0a1b-22&"))
        let broken = Bench()
        broken.server.on("/peerjs/id", 200, "<html>")
        await broken.peer.start()
        #expect(broken.signals == [.failed(.server)] && broken.sockets.isEmpty)
    }

    @Test func tellsWhyItFailed() async {
        for (text, failure) in [(#"{"type":"ID-TAKEN","payload":{"msg":"ID is taken"}}"#, PeerFailure.idTaken), (#"{"type":"INVALID-KEY"}"#, .server), (#"{"type":"ERROR","payload":{"msg":"x"}}"#, .server)] {
            let b = Bench()
            await b.peer.start(id: "a")
            b.sockets[0].onText?(text)
            #expect(b.signals == [.failed(failure)] && b.sockets[0].isClosed)
        }
        let b = Bench()
        await b.peer.start(id: "a")
        b.sockets[0].onClose?()
        #expect(b.signals == [.failed(.server)])
    }

    @Test func writesTheMessagesOfPeerJS() async {
        let b = Bench()
        await b.peer.start(id: "me")
        b.peer.offer(to: "mcabc", connection: "dc_1", channel: .data, sdp: "SDP")
        b.peer.offer(to: "mcabc", connection: "mc_1", channel: .media, sdp: "SDP")
        b.peer.answer(to: "x", connection: "mc_1", channel: .media, sdp: "ASDP")
        b.peer.candidate(to: "mcabc", connection: "dc_1", channel: .data, PeerCandidate(candidate: "candidate:1", sdpMid: "0", sdpMLineIndex: 0, usernameFragment: "u"))
        let expected = [
            #"{"type":"OFFER","payload":{"sdp":{"type":"offer","sdp":"SDP"},"type":"data","connectionId":"dc_1","label":"dc_1","reliable":true,"serialization":"raw"},"dst":"mcabc"}"#,
            #"{"type":"OFFER","payload":{"sdp":{"type":"offer","sdp":"SDP"},"type":"media","connectionId":"mc_1"},"dst":"mcabc"}"#,
            #"{"type":"ANSWER","payload":{"sdp":{"type":"answer","sdp":"ASDP"},"type":"media","connectionId":"mc_1"},"dst":"x"}"#,
            #"{"type":"CANDIDATE","payload":{"candidate":{"candidate":"candidate:1","sdpMid":"0","sdpMLineIndex":0,"usernameFragment":"u"},"type":"data","connectionId":"dc_1"},"dst":"mcabc"}"#,
        ]
        #expect(b.sockets[0].sent.map(json) == expected.map(json))
        #expect(PeerSignalling.newConnection(.data).wholeMatch(of: #/dc_[0-9a-z]{11}/#) != nil && PeerSignalling.newConnection(.media).hasPrefix("mc_"))
    }

    @Test func readsMessagesAndKeepsEarlyCandidates() async {
        let b = Bench()
        await b.peer.start(id: "me")
        let say = b.sockets[0].onText!
        say(#"{"type":"CANDIDATE","src":"f","payload":{"candidate":{"candidate":"c1","sdpMid":"0","sdpMLineIndex":0},"type":"data","connectionId":"dc_1"}}"#)
        say(#"{"type":"OFFER","src":"f","payload":{"sdp":{"type":"offer","sdp":"S"},"type":"data","connectionId":"dc_1","label":"dc_1","reliable":true,"serialization":"raw"}}"#)
        #expect(b.signals == [.offer(from: "f", connection: "dc_1", channel: .data, sdp: "S")])
        b.peer.ready("dc_1")
        let c1 = PeerSignal.candidate(from: "f", connection: "dc_1", channel: .data, PeerCandidate(candidate: "c1", sdpMid: "0", sdpMLineIndex: 0))
        #expect(b.signals.last == c1)
        say(#"{"type":"CANDIDATE","src":"f","payload":{"candidate":{"candidate":"c2","sdpMid":"0","sdpMLineIndex":0},"type":"data","connectionId":"dc_1"}}"#)
        #expect(b.signals.count == 3)
        say(#"{"type":"ANSWER","src":"f","payload":{"sdp":{"type":"answer","sdp":"A"},"type":"media","connectionId":"mc_1"}}"#)
        say(#"{"type":"LEAVE","src":"f"}"#); say(#"{"type":"EXPIRE","src":"mcgone"}"#); say("nonsense"); say(#"{"type":"NEW"}"#); say(#"{"type":"OFFER","payload":{}}"#)
        #expect(Array(b.signals.dropFirst(3)) == [.answer(from: "f", connection: "mc_1", channel: .media, sdp: "A"), .left("f"), .unavailable("mcgone")])
    }
}

@Suite struct TogetherMessageTests {
    @Test func duoMessagesAreThoseOfTheWebsite() {
        // As js/duo.js writes them.
        let pairs: [(String, DuoMessage)] = [
            (#"{"t":"hello","v":1}"#, .hello(arranges: false)),
            (#"{"t":"count","n":"3","small":false}"#, .count("3", manual: false)),
            (#"{"t":"count","n":"","small":false}"#, .count("", manual: false)),
            (#"{"t":"label","s":"1 / 8"}"#, .label("1 / 8")),
            (#"{"t":"flash","i":0}"#, .flash(0)), (#"{"t":"cam"}"#, .camera),
            (#"{"t":"shots","idx":[0,1],"sizes":[10,20],"full":true,"total":8}"#, .files(.shots, numbers: [0, 1], sizes: [10, 20], full: true, total: 8)),
            (#"{"t":"shots-done"}"#, .done(.shots)),
            (#"{"t":"bg","idx":[0],"sizes":[99]}"#, .files(.background, numbers: [0], sizes: [99], full: false, total: nil)),
            (#"{"t":"bg-done"}"#, .done(.background)),
            (#"{"t":"busy"}"#, .busy), (#"{"t":"got"}"#, .got), (#"{"t":"ping"}"#, .ping), (#"{"t":"bye"}"#, .bye),
        ]
        for (text, message) in pairs {
            #expect(DuoMessage(text) == message)
            #expect(json(message.text) == json(text))
        }
        for text in ["", "[]", "{}", #"{"t":"new"}"#, #"{"t":5}"#, #"{"t":"place"}"#, #"{"t":"stage","duo":{"mode":"later"}}"#, #"{"t":"x-done"}"#] { #expect(DuoMessage(text) == nil) }
        #expect(DuoMessage(#"{"t":"count","n":3}"#) == .count("3", manual: false))
    }

    @Test func theArrangementIsAnExtraFieldOutsideTheFrame() throws {
        var frame = FrameConfig(); frame.edition = "bday"; frame.titleText = "지민"
        let plain = DuoSettings(edition: "bday", frame: frame, timer: 3, mirror: true)
        let old = json(DuoMessage.settings(plain).text)
        #expect(Set(old.allKeys as! [String]) == ["t", "edition", "cfg", "timer", "mirror"])
        #expect(DuoMessage(DuoMessage.settings(plain).text) == .settings(plain))
        var new = plain, arrangement = DuoArrangement()
        arrangement.mode = .blend; arrangement.host = DuoPlace(x: 0.75, size: 1.25); arrangement.guest = DuoPlace(x: 0.25); arrangement.background = .scene("xmas_street")
        new.arrangement = arrangement
        let wire = json(DuoMessage.settings(new).text)
        #expect(wire["cfg"] as? NSDictionary == old["cfg"] as? NSDictionary)
        #expect(wire["duo"] as? NSDictionary == ["mode": "blend", "host": ["x": 0.75, "s": 1.25], "guest": ["x": 0.25, "s": 1], "bg": ["kind": "preset", "id": "xmas_street"]] as NSDictionary)
        guard case .settings(let read)? = DuoMessage(DuoMessage.settings(new).text) else { Issue.record("no settings"); return }
        #expect(read == new)
        #expect(DuoMessage(DuoMessage.stage(DuoArrangement()).text) == .stage(DuoArrangement()))   // thirds arrive exactly
        #expect(DuoMessage(#"{"t":"hello","v":1,"duo":1}"#) == .hello(arranges: true))
        #expect(DuoMessage(DuoMessage.swap.text) == .swap)
        #expect(DuoMessage(DuoMessage.place(DuoPlace(x: 0.5, size: 1.1)).text) == .place(DuoPlace(x: 0.5, size: 1.1)))
    }

    @Test func placesStayInTheirLimits() {
        #expect(DuoPlace(x: -1, size: 0.1) == DuoPlace(x: 0, size: 0.6))
        #expect(DuoPlace(x: 7, size: 9) == DuoPlace(x: 1, size: 1.4))
        #expect(DuoPlace(x: .nan, size: .infinity) == DuoPlace(x: 0.5, size: 1))
        #expect(DuoMessage(#"{"t":"place","x":4,"s":-3}"#) == .place(DuoPlace(x: 1, size: 0.6)))
        let odd = DuoMessage(#"{"t":"stage","duo":{"mode":"one","bg":{"kind":"color","value":"red;"},"host":{"x":"a"}}}"#)
        #expect(odd == .stage(DuoArrangement()))
        var a = DuoArrangement(); a.background = .photo; a.mode = .split
        #expect(try! JSONDecoder().decode(DuoArrangement.self, from: JSONEncoder().encode(a)).background == .photo)
    }

    @Test func remoteMessages() {
        let commands: [(String, RemoteCommand)] = [(#"{"t":"hello","v":1}"#, .hello), (#"{"t":"ping"}"#, .ping), (#"{"t":"shoot"}"#, .shoot), (#"{"t":"stop"}"#, .stop), (#"{"t":"timer","v":3}"#, .timer(3)), (#"{"t":"retake"}"#, .retake)]
        for (text, command) in commands { #expect(RemoteCommand(text) == command && json(command.text) == json(text)) }
        let status = #"{"t":"st","scr":"cam","shooting":true,"n":2,"total":10,"count":3,"waiting":false,"timer":5,"label":"3 / 10","retake":-1,"canRetake":false,"canStart":false,"guest":false}"#
        var s = RemoteStatus(); s.screen = .cam; s.isShooting = true; s.taken = 2; s.total = 10; s.count = 3; s.timer = 5; s.label = "3 / 10"
        #expect(RemoteEvent(status) == .status(s) && json(RemoteEvent.status(s).text) == json(status))
        // js/remote.js: numbers 0–99, 8 without a total, unknown timers are 0.
        guard case .status(let odd)? = RemoteEvent(#"{"t":"st","scr":"new","n":-4,"count":500,"timer":4,"retake":2,"label":"\#(String(repeating: "가", count: 80))"}"#) else { Issue.record("no status"); return }
        #expect(odd.screen == .other && odd.taken == 0 && odd.count == 99 && odd.total == 8 && odd.timer == 0 && odd.retake == 2 && odd.label.count == 60)
        #expect(json(RemoteEvent.shot(1).text) == json(#"{"t":"shot","n":1}"#) && RemoteEvent(#"{"t":"bye"}"#) == .bye && RemoteEvent(#"{"t":"busy"}"#) == .busy)
        #expect(RemoteEvent(#"{"t":"msg","text":"\#(String(repeating: "a", count: 100))"}"#) == .say(String(repeating: "a", count: 80)))
        #expect(RemoteCommand(#"{"t":"shoot","x":"\#(String(repeating: "a", count: 512))"}"#) == nil)
    }

    @Test func galleryMessagesAndLargeFrames() throws {
        var frame = FrameConfig(); frame.edition = "xmas"
        let small = GuestFrame(edition: "xmas", frame: frame)
        #expect(small.packed.bytes == nil && GalleryMessage(small.packed.head) == .frame(small))
        #expect(Set(json(small.packed.head).allKeys as! [String]) == ["t", "edition", "cfg"])
        let large = GuestFrame(edition: "ny", frame: frame, backgroundPhoto: "data:image/jpeg;base64," + String(repeating: "A", count: 60_000))
        let packed = large.packed, bytes = try #require(packed.bytes)
        #expect(json(packed.head) == ["t": "cfg", "edition": "ny", "size": bytes.count])
        #expect(GalleryMessage(packed.head) == .largeFrame(edition: "ny", size: bytes.count))
        #expect(GuestFrame(edition: "ny", bytes: bytes) == large)
        #expect(json(String(decoding: bytes, as: UTF8.self))["bgData"] as? String == large.backgroundPhoto)
        #expect(GalleryMessage(#"{"t":"photo","name":"momentcut-20261225-193000.png","size":12,"type":"image/gif"}"#) == .photo(name: "momentcut-20261225-193000.png", size: 12, type: "image/png"))
        #expect(json(GalleryMessage.end.text) == json(#"{"t":"end"}"#) && json(GalleryMessage.ok.text) == json(#"{"t":"ok"}"#))
        #expect(GalleryMessage(#"{"t":"cfg","edition":"??","cfg":{"bgData":"javascript:1"}}"#) == .frame(GuestFrame(edition: "xmas", frame: FrameConfig())))
    }

    @Test func filesAreCutAndJoined() {
        #expect(PeerFiles.slices(Data(count: 130_000)).map(\.count) == [64_000, 64_000, 2_000])
        #expect(PeerFiles.slices(Data()).isEmpty)
        let a = Data((0..<100_000).map { UInt8($0 % 251) }), b = Data([1, 2, 3])
        var intake = FileIntake(sizes: [a.count, 0, b.count])!
        for slice in PeerFiles.slices(a) + PeerFiles.slices(b) { intake.add(slice) }
        #expect(intake.files == [a, Data(), b] && intake.isComplete && intake.progress == 1)
        #expect(FileIntake(sizes: [-1]) == nil)
        var inbox = FileInbox()
        #expect(!inbox.start(size: 0, limit: 10) && !inbox.start(size: 11, limit: 10))
        #expect(inbox.start(size: 3, limit: 10) && inbox.add(b) == nil && inbox.end() == b)
        // The end mark may come first, never without bytes.
        #expect(inbox.end() == nil)
        #expect(inbox.start(size: 3, limit: 10) && inbox.end() == nil && inbox.add(b) == b)
        let meta = #"{"t":"meta","files":[{"name":"momentcut-1.png","type":"image/png","size":3}]}"#
        #expect(TransferMessage(meta) == .files([.init(name: "momentcut-1.png", type: "image/png", size: 3)]) && json(TransferMessage.files([.init(name: "momentcut-1.png", type: "image/png", size: 3)]).text) == json(meta))
        #expect(TransferMessage(TransferMessage.done.text) == .done)
    }

    @Test func linksOfTheWebsite() {
        let remote = "mcrc" + String(repeating: "0f", count: 16)
        let links: [(TogetherLink, String)] = [
            (.duo(code: "004213"), "?duo=004213"), (.relay(id: relayID), "?relay=" + relayID), (.remote(peerID: remote), "?remote=" + remote),
            (.gallery(host: "123456", edition: "bday"), "?join=123456&ed=bday"), (.receive(peerID: "a-b", edition: "ny"), "?get=a-b&ed=ny"),
        ]
        for (link, query) in links { #expect(link.url.absoluteString == "https://shrlak.github.io/momentcut/" + query && TogetherLink(link.url.absoluteString) == link) }
        #expect(TogetherLink("같이 네컷 찍어요. 코드 004213\nhttps://shrlak.github.io/momentcut/?duo=004213 여기") == .duo(code: "004213"))
        #expect(TogetherLink("https://shrlak.github.io/momentcut/?join=123456&ed=nope") == .gallery(host: "123456", edition: "xmas"))
        #expect(TogetherLink("https://example.com/") == nil && TogetherLink("?duo=12") == nil)
        #expect(TogetherLink.code(in: "004 213") == "004213" && TogetherLink.code(in: "x?duo=777777") == "777777")
        #expect(TogetherLink.isRemoteID(remote) && TogetherLink.isRemoteID(TogetherLink.newRemoteID()) && !TogetherLink.isRemoteID("mc12") && !TogetherLink.isRemoteID("xx" + remote))
    }
}

@Suite struct TogetherRelayServiceTests {
    static let relay = #"{"id":"abcdefghijklmnopqrstuv","title":"우리","slots":4,"multi":false,"count":1,"createdAt":1,"expiresAt":1798761600000,"closed":false,"done":false,"finished":false"#

    @Test func createsWithAPortableFrame() async throws {
        let server = FakeServer()
        server.on("relay-create", 200, #"{"relayId":"\#(relayID)","expiresAt":1,"viewUrl":null,"slots":4}"#)
        var frame = FrameConfig(); frame.layout = "odd"; frame.edition = ""; frame.overlay = .init(); frame.logo = .init(src: "blob:x")
        #expect(try await RelayService(api: api(server)).create(title: "  우리 <넷>\n크리스마스 ", frame: frame, multi: true) == relayID)
        let sent = body(server.requests.last), cfg = sent["cfg"] as! NSDictionary
        #expect(sent["title"] as? String == "우리 넷 크리스마스" && sent["multi"] as? Bool == true)
        #expect(cfg["overlay"] == nil && cfg["logo"] == nil && cfg["layout"] as? String == "strip" && cfg["edition"] as? String == "xmas")
        #expect(server.requests.last!.httpBody!.count <= RelayService.createSize(title: String(repeating: "가", count: 30), frame: frame))
    }

    @Test func viewsListsAndManages() async throws {
        let server = FakeServer()
        server.on("relay-view", 200, #"{"relay":\#(Self.relay),"cfg":{"layout":"strip"}},"cuts":[{"slot":2,"id":"abcdefghijklmnop","name":"지민","w":1,"h":1,"ts":1,"path":"/x","mine":true}],"host":true,"viewUrl":null}"#)
        server.on("relay-mine", 200, #"{"relays":[\#(Self.relay),"host":true,"viewUrl":null}]}"#)
        server.on("relay-manage", 200, #"{"ok":true}"#)
        let service = RelayService(api: api(server))
        let view = try await service.view(relayID)
        #expect(body(server.requests.last) == ["relayId": relayID] && view.host && view.cuts[0].mine && view.relay.cfg?.layout == "strip")
        #expect(try await service.mine().first?.host == true)
        #expect(body(server.requests.last) == [:])
        let actions: [(RelayService.Action, NSDictionary)] = [
            (.close, ["relayId": relayID, "action": "close"]), (.reopen, ["relayId": relayID, "action": "reopen"]), (.delete, ["relayId": relayID, "action": "delete"]),
            (.removeCut(slot: 0), ["relayId": relayID, "action": "remove-cut", "slot": 0]), (.multi(true), ["relayId": relayID, "action": "multi", "on": true]),
        ]
        for (action, expected) in actions { try await service.manage(relayID, action); #expect(body(server.requests.last) == expected) }
    }

    @Test func uploadsAndLoadsACut() async throws {
        let server = FakeServer()
        server.on("relay-cut", 200, #"{"slot":1,"cutId":"abcdefghijklmnop","count":2,"done":false}"#)
        server.on("/relay/", 200, "JPEG")
        let service = RelayService(api: api(server))
        let answer = try await service.upload(Data("J".utf8), relay: relayID, slot: 1, name: "지민 <b>")
        #expect(answer == RelayUpload(slot: 1, cutId: "abcdefghijklmnop", count: 2, done: false))
        let request = server.requests.last!
        #expect(request.url!.absoluteString.hasSuffix("/v1/relay-cut?relay=\(relayID)&slot=1&name=%EC%A7%80%EB%AF%BC%20b"))
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "image/jpeg" && request.value(forHTTPHeaderField: "Authorization") == "Bearer T1" && request.httpBody == Data("J".utf8))
        #expect(await service.picture(relay: relayID, cut: "abcdefghijklmnop") == Data("JPEG".utf8))
        #expect(server.requests.last!.url!.absoluteString.hasSuffix(".workers.dev/relay/\(relayID)/abcdefghijklmnop.jpg") && server.requests.last!.httpMethod == "GET")
        #expect(await service.picture(relay: "../x", cut: "abcdefghijklmnop") == nil)
    }

    @Test func remembersThirtyRelays() {
        let store = MemoryStore()
        store.set(Data(#"{"name":"지민","known":[{"id":"a","title":"","host":false,"ts":1790000000000}]}"#.utf8), for: "momentcut:relay:v1")
        var memory = RelayMemory.load(store)
        #expect(memory.name == "지민")
        memory.remember("a", title: "우리", host: true, at: Date())
        memory.remember("a", title: "", host: false, at: Date())
        #expect(memory.known[0].title == "우리" && memory.known[0].host)
        for i in 0..<40 { memory.remember("n\(i)", title: "", host: false, at: Date()) }
        #expect(memory.known.count == 30 && memory.known[0].id == "n39")
        memory.forget("n39"); memory.save(store)
        #expect(RelayMemory.load(store).known.count == 29)
    }
}
