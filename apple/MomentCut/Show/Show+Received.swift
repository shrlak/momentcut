#if DEBUG
import Foundation
import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices

/// A sender, a camera and a server for the pages that links open. Nothing leaves the device.
extension ShowRoom {
    private static let relayID = "sampleRelay00000000000", giftID = "sampleGift000000000000", messageID = "sampleMessage000000000"

    /// The other device, as soon as this one has called it.
    @MainActor private static func farEnd(_ app: AppModel) async -> PreviewLink? {
        guard let network = app.devices.network as? PreviewNetwork else { return nil }
        for _ in 0..<60 where network.links.isEmpty { try? await Task.sleep(for: .seconds(0.05)) }
        network.links.last?.open()
        return network.links.last
    }
    @MainActor private static func jpeg(_ app: AppModel, _ picture: Picture?) -> Data { picture.flatMap { app.devices.images.jpeg($0, quality: 0.9) } ?? Data() }

    /// Sends one strip and a film; `whole` is false while it is still on its way.
    @MainActor private static func receive(_ app: AppModel, whole: Bool) async {
        await app.open(TogetherLink.receive(peerID: "sample-sender", edition: "basic").url.absoluteString)
        guard let sender = await farEnd(app) else { return }
        let photo = jpeg(app, SamplePhotos.strips.first?.image), film = Data(count: 4000)
        sender.send(TransferMessage.files([.init(name: "momentcut.jpg", type: "image/jpeg", size: photo.count), .init(name: "momentcut.mp4", type: "video/mp4", size: film.count)]).text)
        sender.send(whole ? photo : Data(photo.prefix(photo.count * 3 / 5)))
        guard whole else { return }
        sender.send(film)
        sender.send(TransferMessage.done.text)
    }

    @MainActor private static func openGift(_ app: AppModel) async {
        let day = 86_400_000.0, now = Date().timeIntervalSince1970 * 1000
        PreviewServer.more["gift-view"] = Data(#"{"gift":{"id":"\#(giftID)","note":"생일 축하해, 지우야","from":"민지","cover":"rose","w":600,"h":1800,"createdAt":\#(Int(now - day)),"expiresAt":\#(Int(now + 29 * day)),"opened":false}}"#.utf8)
        PreviewServer.more["\(giftID).jpg"] = jpeg(app, SamplePhotos.strips.first?.image)
        await app.open(KeepsakeLink.gift(giftID).url.absoluteString)
        guard case .gift(let model)? = app.cover else { return }
        for _ in 0..<60 where model.state != .covered { try? await Task.sleep(for: .seconds(0.05)) }
        for line in [(0.2, 0.2, 0.75, 0.28), (0.25, 0.33, 0.8, 0.4)] {
            for step in 0...12 {
                let t = Double(step) / 12
                model.rub(x: line.0 + (line.2 - line.0) * t, y: line.1 + (line.3 - line.1) * t)
            }
            model.lift()
        }
    }

    @MainActor private static func openMessage(_ app: AppModel) async {
        let day = 86_400_000.0, now = Date().timeIntervalSince1970 * 1000
        PreviewServer.more["info"] = Data(#"{"id":"\#(messageID)","kind":"voice","mime":"audio/mp4","size":4000,"durationMs":5000,"createdAt":\#(Int(now - 3 * day)),"expiresAt":\#(Int(now + 87 * day)),"photo":true}"#.utf8)
        PreviewServer.more["photo"] = jpeg(app, SamplePhotos.strips.first?.image)
        PreviewServer.more[messageID] = Data(count: 4000)
        await app.open(KeepsakeLink.message(messageID).url.absoluteString)
    }

    @MainActor private static func openRelay(_ app: AppModel) async {
        let frame = cfgFromPreset("mc_ivory", "basic"), names = ["민지", "지우"], end = Int(Date().timeIntervalSince1970 * 1000) + 14 * 86_400_000
        guard let look = try? JSONEncoder().encode(frame) else { return }
        let cuts = names.enumerated().map { #"{"slot":\#($0.offset),"id":"sampleCut000000\#($0.offset)","name":"\#($0.element)","mine":false}"# }.joined(separator: ",")
        for i in names.indices where SamplePhotos.all.indices.contains(i) { PreviewServer.more["sampleCut000000\(i).jpg"] = jpeg(app, SamplePhotos.all[i]) }
        PreviewServer.more["relay-view"] = Data((#"{"relay":{"id":"\#(relayID)","title":"민지의 릴레이","cfg":"# + String(decoding: look, as: UTF8.self)
            + #","slots":4,"multi":false,"count":2,"expiresAt":\#(end),"closed":false,"done":false,"finished":false},"cuts":[\#(cuts)],"host":false}"#).utf8)
        await app.open(TogetherLink.relay(id: relayID).url.absoluteString)
    }

    /// This phone is a guest, with the frame of the host.
    @MainActor private static func guest(_ app: AppModel) async {
        var frame = cfgFromPreset("mc_ivory", "basic")
        frame.titleText = "민지 ♥ 지우"
        await app.open(TogetherLink.gallery(host: "sample-host", edition: "basic").url.absoluteString)
        await farEnd(app)?.send(GalleryMessage.frame(GuestFrame(edition: "basic", frame: frame)).text)
    }

    @MainActor static var received: [Scene] {
        [
            Scene("receive") { await receive($0, whole: true) },
            Scene("receive-wait") { await receive($0, whole: false) },
            Scene("guest") { await guest($0) },
            Scene("guest-finish", rest: 0.5) { app in
                await guest(app)
                finish(app)
            },
            Scene("remote-phone") { app in
                await app.open(TogetherLink.remote(peerID: TogetherLink.newRemoteID()).url.absoluteString)
                var status = RemoteStatus()
                status.screen = .cam; status.canStart = true; status.timer = 5
                await farEnd(app)?.send(RemoteEvent.status(status).text)
            },
            Scene("relay-join", rest: 0.5) { await openRelay($0) },
            Scene("gift-open", rest: 0.5) { await openGift($0) },
            Scene("message-open", rest: 0.5) { await openMessage($0) },
            Scene("link-gone") { app in
                PreviewServer.more["gift-view"] = nil
                await app.open(KeepsakeLink.gift(giftID).url.absoluteString)
            },
            Scene("offline") { app in
                await app.open(TogetherLink.receive(peerID: "sample-sender", edition: "basic").url.absoluteString)
                let sender = await farEnd(app)
                (app.devices.connection as? PreviewConnection)?.isOnline = false
                sender?.other?.deliver(.closed(.server))
            },
        ]
    }
}
#endif
