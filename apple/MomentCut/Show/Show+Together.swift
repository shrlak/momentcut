#if DEBUG
import CoreGraphics
import Foundation
import ImageIO
import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices

extension ShowRoom {
    @MainActor static var together: [Scene] {
        [
            Scene("together") { $0.select(.together) },
            Scene("duo-start") { $0.open(AppSheet.duo) },
            Scene("duo-wait") { await waitForFriend($0) },
            Scene("duo-join") { app in
                app.duo.typedCode = "4829"
                app.open(AppSheet.duo)
            },
            Scene("duo-one", rest: 1) { _ = await meetFriend($0) },
            Scene("duo-swap", rest: 1) { app in
                _ = await meetFriend(app)
                app.duo.swap()
            },
            Scene("duo-blend", rest: 1) { app in
                _ = await meetFriend(app)
                app.duo.choose(DuoMode.blend)
            },
            Scene("duo-split", rest: 1) { app in
                _ = await meetFriend(app)
                app.duo.choose(DuoMode.split)
            },
            Scene("duo-lost", rest: 1) { app in
                let friend = await meetFriend(app)
                try? await Task.sleep(for: .seconds(1))
                friend?.deliver(.closed(nil))
            },
            Scene("relay-new") { app in
                await app.open(TogetherCard.relay)
                app.relays.title = "졸업 여행"
            },
            Scene("relay", rest: 1) { app in
                answerRelay(shoot(app).frame)
                app.open(relay: "sampleRelay00000000000")
            },
            Scene("remote") { app in
                room("739215", kind: "remote")
                app.select(.together)
                // The page opens the remote when it hears of it, so it has to be there first.
                try? await Task.sleep(for: .seconds(0.6))
                await app.remoteHost.open()
                await register(app)
            },
            Scene("guests", rest: 1) { await receive($0) },
            Scene("event-mode") { app in
                await app.eventMode.open()
                app.eventMode.setup?.pin = "1225"
            },
            Scene("event-start") { app in
                await addEvent(app, photos: 0)
                app.events.turnOn(pin: "1225", idle: 60, edition: "basic", cfg: shoot(app).frame)
            },
            Scene("event-frame") { app in
                app.eventKit.form.name = "민지 ♥ 준호"
                app.eventKit.form.day = Sample.now
                app.show(.eventKit)
            },
            Scene("event-album", rest: 1) { app in
                await addEvent(app, photos: 12)
                if let event = app.events.collecting { app.show(.eventAlbum(event.id)) }
            },
            Scene("mission") { $0.select(.together) },
            Scene("pet") { $0.select(.together) },
        ]
    }

    // MARK: a friend

    /// What the server answers when a room is made.
    private static func room(_ code: String, kind: String) {
        PreviewServer.changed["room-create"] = #"{"roomId":"sampleRoom","code":"\#(code)","peerId":"mc0123456789abcdef0123456789abcdef","expiresAt":\#(Int64(Sample.now.timeIntervalSince1970 * 1000) + 7_200_000),"kind":"\#(kind)"}"#
    }
    /// The stand-in for the connection server says yes.
    @MainActor private static func register(_ app: AppModel) async {
        guard let network = app.devices.network as? PreviewNetwork else { return }
        for _ in 0..<40 where network.hosts.isEmpty { try? await Task.sleep(for: .seconds(0.05)) }
        if let host = network.hosts.last { host.deliver(.open(id: host.id)) }
    }
    @MainActor private static func waitForFriend(_ app: AppModel) async {
        room("482913", kind: "duo")
        await app.open(TogetherCard.duo)
        await register(app)
    }
    /// Both in the picture, on the sunset.
    @MainActor private static func meetFriend(_ app: AppModel) async -> PreviewLink? {
        await waitForFriend(app)
        guard let network = app.devices.network as? PreviewNetwork, let friend = person(2, room: "studio"), let me = person(1, room: "room") else { return nil }
        let link = PreviewLink(peer: "friend")
        network.hosts.last?.deliver(.link(link))
        link.deliver(.open)
        link.deliver(.text(DuoMessage.hello(arranges: true).text))
        link.deliver(.video(friend))
        app.closeSheet()
        app.duo.cameraChanged(me)
        app.duo.choose(DuoBackground.scene("sunset"))
        return link
    }
    @MainActor private static func person(_ number: Int, room: String) -> StillFeed? {
        guard let figure = image("person-\(number)", "png"), let wall = image("backdrop-" + room, "jpg") else { return nil }
        return StillFeed(person: figure, room: wall)
    }
    private static func image(_ name: String, _ type: String) -> CGImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: type), let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    // MARK: a relay

    /// Three of four places are filled.
    @MainActor private static func answerRelay(_ frame: FrameConfig) {
        let names = ["민지", "준호", "지우"], ids = ["samplecut0000001", "samplecut0000002", "samplecut0000003"]
        for (index, id) in ids.enumerated() where index < SamplePhotos.all.count {
            PreviewServer.more[id + ".jpg"] = LiveImages().jpeg(SamplePhotos.all[index], quality: 0.8)
        }
        guard let cfg = (try? JSONEncoder().encode(RelayService.portable(frame))).flatMap({ String(data: $0, encoding: .utf8) }) else { return }
        let end = Int64(Sample.now.timeIntervalSince1970 * 1000) + 13 * 86_400_000
        let cuts = zip(names, ids).enumerated().map { index, cut in #"{"slot":\#(index),"id":"\#(cut.1)","name":"\#(cut.0)","mine":\#(index == 0)}"# }.joined(separator: ",")
        PreviewServer.changed["relay-view"] = #"{"relay":{"id":"sampleRelay00000000000","title":"졸업 여행","cfg":\#(cfg),"slots":4,"multi":false,"count":3,"expiresAt":\#(end),"closed":false,"done":false,"finished":false},"cuts":[\#(cuts)],"host":true}"#
    }

    // MARK: guests

    /// Two guests are there and have sent their strips.
    @MainActor private static func receive(_ app: AppModel) async {
        room("615204", kind: "gallery")
        await app.open(TogetherCard.guests)
        await register(app)
        guard let host = (app.devices.network as? PreviewNetwork)?.hosts.last else { return }
        let links = ["a", "b"].map { PreviewLink(peer: $0) }
        for link in links { host.deliver(.link(link)); link.deliver(.open) }
        for (index, strip) in SamplePhotos.strips.filter({ $0.frame.layout == "strip" }).enumerated() {
            guard let file = LiveImages().jpeg(strip.image, quality: 0.85) else { continue }
            let link = links[index % links.count]
            link.deliver(.text(GalleryMessage.photo(name: "strip.jpg", size: file.count, type: "image/jpeg").text))
            link.deliver(.bytes(file))
            link.deliver(.text(GalleryMessage.end.text))
        }
    }

    // MARK: an event

    @MainActor private static func addEvent(_ app: AppModel, photos: Int) async {
        var spec = EventSpec(kind: .wedding, name: "민지 ♥ 준호")
        spec.date = "2026-12-29"
        let event = EventRecord(spec, frameID: "")
        app.events.add(event)
        app.events.setCollecting(event.id, true)
        let strips = SamplePhotos.strips.filter { $0.frame.layout == "strip" }, tools = LiveImages()
        guard !strips.isEmpty else { return }
        for index in 0..<photos {
            let strip = strips[index % strips.count]
            guard let whole = tools.jpeg(strip.image, quality: 0.85), let small = tools.jpeg(tools.fitted(strip.image, side: 600), quality: 0.8) else { continue }
            _ = try? await app.events.addPhoto(whole, thumbnail: small, width: Int(strip.image.pixelWidth), height: Int(strip.image.pixelHeight), layout: "strip", edition: "basic", via: index % 2 == 0 ? .event : .guest, to: event.id)
        }
    }
}
#endif
