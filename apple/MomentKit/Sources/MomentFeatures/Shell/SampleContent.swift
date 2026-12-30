import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import MomentEngine
import MomentServices

/// Names and pictures for previews. Nobody of them is real.
public enum Sample {
    public static let names = ["민지", "준호", "지우"]
    /// 2026. 12. 29. 12:00 in Korea: previews look the same every day.
    public static let now = Date(timeIntervalSince1970: 1_798_513_200)
    static let relayID = "sampleRelay00000000000", albumID = "sampleAlbum00000000000", giftID = "sampleGift000000000000", messageID = "sampleMessage000000000"
    static func millis(daysAgo: Double) -> Int64 { Int64((now.timeIntervalSince1970 - daysAgo * 86400) * 1000) }
}

/// Answers like the real server, with sample content, so that every screen has something to show without a network.
public struct PreviewServer: HTTPTransport {
    /// Nothing gets through, as in airplane mode.
    public var isOffline = false
    /// More answers by the last part of the address: the show room puts its pictures here.
    nonisolated(unsafe) public static var more: [String: Data] = [:]
    public init(isOffline: Bool = false) { self.isOffline = isOffline }
    /// Answers the show room wants for one screen, in place of those below.
    nonisolated(unsafe) public static var changed: [String: String] = [:]

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        if isOffline { throw APIError("network") }
        let url = request.url!
        let name = url.absoluteString.contains("accounts:signUp") ? "signUp" : url.lastPathComponent
        let known = Self.more[name] ?? (Self.changed[name] ?? Self.answers[name]).map { Data($0.utf8) }
        return (known ?? Data(#"{"error":"not_found"}"#.utf8), HTTPURLResponse(url: url, statusCode: known == nil ? 404 : 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!)
    }

    static let answers: [String: String] = {
        let day = { (ago: Double) in Sample.millis(daysAgo: ago) }
        return [
            "signUp": #"{"idToken":"preview","refreshToken":"preview","expiresIn":"3600","localId":"preview"}"#,
            "entitlements": #"{"tiers":{"basic":0,"event":0,"pro":0,"plus":0},"frames":2,"subscription":null,"portal":false}"#,
            "promo-status": #"{"signedIn":true,"lifetimePro":true}"#,
            "profile-get": #"{"profile":{"name":"민지","photo":"","phone":"","contactEmail":"","birthday":"","sellerName":"민지네 사진관","sellerAgreedAt":null,"locked":{"name":false,"birthday":false,"contactEmail":false}},"login":{"provider":"google","email":"minji@example.com"},"wallet":{"balance":12,"earned":3}}"#,
            "wallet-get": #"{"balance":12,"earned":3,"history":[{"id":"1","kind":"invite","bucket":"balance","amount":5,"balanceAfter":12,"test":false,"memo":"","at":\#(day(2))},{"id":"2","kind":"birthday","bucket":"balance","amount":5,"balanceAfter":7,"test":false,"memo":"","at":\#(day(40))}],"next":null,"mode":"live"}"#,
            "consent-get": #"{"sms":{"on":false,"at":null},"email":{"on":false,"at":null},"asked":true}"#,
            "birthday-check": #"{"birthday":{"credits":5,"granted":null,"justGranted":false}}"#,
            "invite-get": #"{"enabled":true,"code":"MINJI2026","invited":2,"max":5,"perInvite":5,"earned":10}"#,
            "market-list": #"{"items":[{"id":"mk_blush","title":"벚꽃길","description":"분홍색 종이에 여백을 넉넉히 둔 프레임이에요.","tags":[],"edition":"basic","layout":"strip","price":1,"sellerName":"하늘","sellerKey":"s3","sales":31,"likes":12,"rating":4.8,"ratingN":12,"pictures":0,"status":"live","version":1,"mine":false,"thumb":"","owned":false,"liked":false},{"id":"mk_butter","title":"레몬","description":"노란 종이에 사진만 담았어요.","tags":[],"edition":"basic","layout":"strip","price":0,"sellerName":"준호","sellerKey":"s1","sales":18,"likes":4,"rating":4.5,"ratingN":4,"pictures":0,"status":"live","version":1,"mine":false,"thumb":"","owned":false,"liked":false},{"id":"mk_ivory","title":"둘이서","description":"","tags":[],"edition":"basic","layout":"strip","price":1,"sellerName":"지우","sellerKey":"s2","sales":9,"likes":0,"rating":null,"ratingN":0,"pictures":0,"status":"live","version":1,"mine":false,"thumb":"","owned":false,"liked":false},{"id":"mk_black","title":"필름","description":"","tags":[],"edition":"basic","layout":"strip","price":0,"sellerName":"하늘","sellerKey":"s3","sales":22,"likes":7,"rating":4.6,"ratingN":7,"pictures":0,"status":"live","version":1,"mine":false,"thumb":"","owned":false,"liked":false},{"id":"mk_sky","title":"하늘","description":"","tags":[],"edition":"basic","layout":"strip","price":0,"sellerName":"준호","sellerKey":"s1","sales":5,"likes":0,"rating":null,"ratingN":0,"pictures":0,"status":"live","version":1,"mine":false,"thumb":"","owned":false,"liked":false},{"id":"mk_claret","title":"와인","description":"","tags":[],"edition":"basic","layout":"strip","price":1,"sellerName":"지우","sellerKey":"s2","sales":6,"likes":2,"rating":5,"ratingN":2,"pictures":0,"status":"live","version":1,"mine":false,"thumb":"","owned":false,"liked":false},{"id":"mk_white","title":"여백","description":"","tags":[],"edition":"basic","layout":"strip","price":0,"sellerName":"하늘","sellerKey":"s3","sales":8,"likes":0,"rating":null,"ratingN":0,"pictures":0,"status":"live","version":1,"mine":false,"thumb":"","owned":false,"liked":false},{"id":"mk_sample1","title":"겨울 산책","description":"눈 오는 날에 어울려요","tags":["겨울","파랑"],"edition":"basic","layout":"strip","price":0,"sellerName":"준호","sellerKey":"s1","sales":3,"likes":2,"rating":5,"ratingN":1,"pictures":0,"status":"live","version":1,"mine":false,"thumb":"","owned":false,"liked":false},{"id":"mk_sample2","title":"생일 케이크","description":"촛불을 불어요","tags":["생일"],"edition":"bday","layout":"square","price":1,"sellerName":"지우","sellerKey":"s2","sales":1,"likes":1,"rating":0,"ratingN":0,"pictures":0,"status":"live","version":1,"mine":false,"thumb":"","owned":true,"liked":true}],"next":null,"commissionBps":0,"test":false}"#,
            "market-item": #"{"item":{"id":"mk_blush","title":"벚꽃길","description":"분홍색 종이에 여백을 넉넉히 둔 프레임이에요.","tags":[],"edition":"basic","layout":"strip","price":1,"sellerName":"하늘","sellerKey":"s3","sales":31,"likes":12,"rating":4.8,"ratingN":12,"pictures":0,"status":"live","version":1,"mine":false,"thumb":"","owned":false,"liked":false},"previewCfg":{"layout":"strip","edition":"basic","preset":"mc_blush","bg":"mcb_blush","bottom":"mcbrand"},"reviews":[{"rating":5,"body":"사진이 화사하게 나와요","author":"준호","at":\#(day(2)),"mine":false},{"rating":4,"body":"여백이 예뻐요","author":"지우","at":\#(day(5)),"mine":false}],"commissionBps":0,"test":false,"admin":false}"#,
            "gift-mine": #"{"gifts":[{"id":"\#(Sample.giftID)","note":"생일 축하해, 지우야","from":"민지","cover":"gold","w":600,"h":1800,"createdAt":\#(day(1)),"expiresAt":\#(day(-29)),"opened":true}]}"#,
            "message-list": #"{"messages":[{"id":"\#(Sample.messageID)","kind":"voice","mime":"audio/mp4","size":4000,"durationMs":5000,"createdAt":\#(day(3)),"expiresAt":\#(day(-87)),"photo":false}],"limits":{}}"#,
            "gift-create": #"{"giftId":"\#(Sample.giftID)","expiresAt":\#(day(-30))}"#,
            "message-create": #"{"id":"\#(Sample.messageID)","kind":"voice","mime":"audio/mp4","createdAt":\#(day(0)),"expiresAt":\#(day(-365)),"photo":false}"#,
            "relay-mine": #"{"relays":[{"id":"\#(Sample.relayID)","title":"졸업 여행","slots":4,"multi":false,"count":2,"createdAt":\#(day(1)),"expiresAt":\#(day(-13)),"closed":false,"done":false,"finished":false,"host":true}]}"#,
            "turn-credentials": #"{"iceServers":[{"urls":["stun:stun.cloudflare.com:3478"]}],"expiresAt":\#(day(-1))}"#
        ]
    }()
}

extension ShootSession {
    /// Gives the chosen photos two seconds of movement, as if the camera had seen them: the picture sways a little.
    public func addSampleMotion() {
        for index in chosen {
            let shot = shots[index], canvas = Engine.makeCanvas(Motion.FW, Motion.FH)
            func frame(_ step: Int) -> PixelData {
                let w = Double(Motion.FW), h = Double(Motion.FH), shift = sin(Double(step) / 3) * w * 0.02
                canvas.drawImage(shot.image, shift - w * 0.03, -h * 0.03, w * 1.06, h * 1.06)
                return canvas.getImageData(0, 0, Motion.FW, Motion.FH)
            }
            for step in 0..<Motion.PRE { motion.tick(frame(step), isShooting: true) }
            motion.shutter(index, shot: shot.id, now: frame(Motion.PRE))
            for step in 1...Motion.POST { motion.tick(frame(Motion.PRE + step), isShooting: true) }
        }
    }
}

extension Devices {
    /// Stand-ins for everything, 민지 signed in, three photos in the gallery and one own frame. Nothing leaves the memory except files in a new temporary folder.
    @MainActor public static var preview: Devices { preview() }
    @MainActor public static func preview(signedIn: Bool = true, hasContent: Bool = true, server: any HTTPTransport = PreviewServer()) -> Devices {
        let store = MemoryStore(), secrets = MemoryStore(), images = PreviewImageTools()
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("moment-preview-" + UUID().uuidString)
        let files = FileStore(root: root.appendingPathComponent("files"))
        if signedIn {
            // The same shape as AuthSession keeps in the keychain.
            struct Kept: Encodable { let id = "preview", refresh = "preview", expires = Date().addingTimeInterval(86400); let user: User }
            secrets.setSecret(try? JSONEncoder().encode(Kept(user: User(id: "preview", isAnonymous: false, provider: .google, name: Sample.names[0], email: "minji@example.com"))), for: "momentcut:firebase")
        }
        if hasContent {
            let library = Library(files: files)
            library.owner = signedIn ? "u:preview" : Library.local
            for (name, layout) in zip(Sample.names, ["strip", "square", "wide"]) {
                _ = try? library.add(Data("photo of \(name)".utf8), thumbnail: Data("photo of \(name)".utf8), width: 600, height: layout == "strip" ? 1800 : 600, layout: layout, edition: "basic", via: "save")
            }
            try? FrameStore(files: files, values: store).add(SavedFrame(name: L("{0}의 프레임", Sample.names[1]), at: Sample.now, cfg: cfgFromPreset(edition("basic").first, "basic")))
        }
        func picture(_ name: String, _ frame: FrameConfig, _ scale: Double) -> any CanvasImage { let l = getLayout(frame.layout, frame); return StubImage(name, l.W * scale, l.H * scale) }
        return Devices(
            transport: server, store: store, secrets: secrets, files: files, cache: FileStore(root: root.appendingPathComponent("cache")), connection: PreviewConnection(),
            images: images, keepsakeDrawing: PreviewKeepsakeDrawing(),
            eventDrawing: EventDrawing(overlay: { event, layout in StubImage("overlay \(event.name)", 1200, layout == "strip" ? 3600 : 1200) }, preview: { event, frame, scale in picture("event \(event.name)", frame, scale) }),
            frameDrawing: FrameDrawing(preview: { picture("frame", $0, $1) }, full: { frame, _ in picture("frame", frame, 2) }),
            relayDrawing: .preview, duoPainter: PreviewDuoPainter(),
            system: PreviewSystem(), sharing: PreviewSharing(), photos: PreviewPhotos(), printer: PreviewPrinter(), sound: PreviewSound(), music: PreviewMusic(),
            loginPage: PreviewLogin(), appStore: PreviewStoreDevice(), recorder: PreviewRecorder(), player: PreviewPlayer(), reminders: PreviewReminders(), kiosk: PreviewKiosk(),
            network: PreviewNetwork(), cutCamera: PreviewCutCamera(), version: "1.0 (1)", canVibrate: true, deviceLanguages: ["ko"])
    }
}
