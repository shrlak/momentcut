// Do two devices really find each other? Connects this app with itself and with a browser that runs the website's PeerJS, over the real connection server.
//   swift run peer-check <lib/peerjs.min.js> <folder for pictures>
// Each time: words and bytes in both directions, and a camera picture in both directions whose colour is compared with what was sent.
#if os(macOS)
import CoreGraphics
import CoreImage
import Foundation
import MomentFeatures
import MomentPlatform
import MomentServices

let args = CommandLine.arguments
guard args.count == 3 else { print("peer-check <peerjs.min.js> <out>"); exit(2) }
let script = URL(fileURLWithPath: args[1]), out = URL(fileURLWithPath: args[2])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let servers = [IceServer(urls: ["stun:stun.cloudflare.com:3478", "stun:stun.l.google.com:19302"])]
var hasFailed = false
// 1 checking, 2 connected, 3 completed, 4 failed, 5 disconnected, 6 closed
LivePeerNetwork.trace = { print("       app:", $0) }

/// What one side hears.
@MainActor final class Ear {
    let link: any PeerLink
    var isOpen = false, isClosed = false, failure: PeerFailure?, texts: [String] = [], bytes = 0, friend: PictureFeed?
    init(_ link: any PeerLink) {
        self.link = link
        link.onEvent = { [weak self] event in
            guard let self else { return }
            switch event {
            case .open: isOpen = true
            case .text(let text): texts.append(text)
            case .bytes(let data): bytes += data.count
            case .video(let feed): friend = feed as? PictureFeed
            case .closed(let why): isClosed = true; failure = why
            }
        }
    }
}
@MainActor final class Host {
    let host: any PeerHost
    var isOpen = false, failure: PeerFailure?, ear: Ear?
    init(_ host: any PeerHost) {
        self.host = host
        host.onEvent = { [weak self] event in
            guard let self else { return }
            switch event {
            case .open: isOpen = true
            case .link(let link): ear = Ear(link)
            case .lost: self.host.reconnect()
            case .failed(let why): failure = why
            }
        }
    }
}

@discardableResult @MainActor func check(_ name: String, _ seconds: Double = 12, _ done: () -> Bool) async -> Bool {
    let start = Date()
    while !done(), Date().timeIntervalSince(start) < seconds { try? await Task.sleep(for: .milliseconds(50)) }
    let ok = done()
    print(ok ? "ok     " : "FAILED ", name, "after \(Int(Date().timeIntervalSince(start) * 1000)) ms")
    if !ok { hasFailed = true }
    return ok
}

/// One plain colour, as a camera would send it.
@MainActor func camera(_ r: Double, _ g: Double, _ b: Double) -> StillFeed {
    func picture(_ alpha: Double) -> CGImage {
        let c = CGContext(data: nil, width: 640, height: 480, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.setFillColor(CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: alpha)); c.fill(CGRect(x: 0, y: 0, width: 640, height: 480))
        return c.makeImage()!
    }
    return StillFeed(person: picture(0), room: picture(1))!
}
let context = CIContext(options: [.workingColorSpace: NSNull()])
@MainActor func colour(_ feed: PictureFeed?) -> [Int]? {
    guard let picture = feed?.latest else { return nil }
    var p = [UInt8](repeating: 0, count: 4)
    let image = CIImage(cvPixelBuffer: picture)
    context.render(image, toBitmap: &p, rowBytes: 4, bounds: CGRect(x: image.extent.midX, y: image.extent.midY, width: 1, height: 1), format: .RGBA8, colorSpace: nil)
    return p.prefix(3).map(Int.init)
}
func isNear(_ a: [Int]?, _ b: [Int]) -> Bool { a.map { zip($0, b).allSatisfy { abs($0 - $1) < 26 } } ?? false }
func newID() -> String { "mc-check-" + UUID().uuidString.lowercased().prefix(18) }

let red = camera(200, 60, 50), blue = camera(40, 80, 190), green = [30, 160, 90]
let stream = Task { @MainActor in while !Task.isCancelled { red.again(); blue.again(); try? await Task.sleep(for: .milliseconds(66)) } }

/// What the page has said.
final class Mouth: @unchecked Sendable {
    private let lock = NSLock()
    private var words = ""
    func hear(_ text: String) { lock.withLock { words += text } }
    func said(_ line: String) -> Bool { lock.withLock { words.contains("\"page: " + line + "\"") } }
}
/// Chrome with the page; its words appear with "page:".
@MainActor func browser(_ mode: String, _ id: String) throws -> (Process, Mouth) {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("peer-check-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try FileManager.default.copyItem(at: URL(fileURLWithPath: "Tools/peer-check/page.html"), to: folder.appendingPathComponent("page.html"))
    try FileManager.default.copyItem(at: script, to: folder.appendingPathComponent("peerjs.min.js"))
    let chrome = Process(), said = Pipe(), mouth = Mouth()
    chrome.executableURL = URL(fileURLWithPath: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
    chrome.arguments = ["--headless=new", "--no-first-run", "--autoplay-policy=no-user-gesture-required", "--enable-logging=stderr",
                        // A page that may use the camera also says its address in the own network; a page from a file never does by itself.
                        "--use-fake-ui-for-media-stream", "--use-fake-device-for-media-stream", "--disable-features=WebRtcHideLocalIpsWithMdns", "--user-data-dir=" + folder.appendingPathComponent("user").path,
                        folder.appendingPathComponent("page.html").absoluteString + "?mode=\(mode)&id=\(id)"]
    chrome.standardError = said
    said.fileHandleForReading.readabilityHandler = { pipe in
        let text = String(decoding: pipe.availableData, as: UTF8.self)
        mouth.hear(text)
        for line in text.split(separator: "\n") { if let from = line.range(of: "\"page: ") { print("       page:", line[from.upperBound...].components(separatedBy: "\", source:")[0]) } }
    }
    try chrome.run()
    return (chrome, mouth)
}

// MARK: app and app

let network = LivePeerNetwork()
do {
    print("app and app")
    let id = newID(), host = Host(network.host(id, servers: servers))
    await check("host is registered") { host.isOpen }
    let guest = Ear(network.join(id, servers: servers))
    await check("both are open") { guest.isOpen && host.ear?.isOpen == true }
    guest.link.send("hello"); host.ear?.link.send("안녕"); host.ear?.link.send(Data(count: 60_000)); guest.link.send(Data(count: 60_000))
    await check("words and bytes arrive") { host.ear?.texts == ["hello"] && guest.texts == ["안녕"] && host.ear?.bytes == 60_000 && guest.bytes == 60_000 }
    host.ear?.link.show(red); guest.link.show(blue)
    await check("both see the other camera") { isNear(colour(guest.friend), [200, 60, 50]) && isNear(colour(host.ear?.friend), [40, 80, 190]) }
    print("       guest sees", colour(guest.friend) ?? [], "host sees", colour(host.ear?.friend) ?? [])
    host.ear?.link.show(blue)
    await check("another camera without a new call") { isNear(colour(guest.friend), [40, 80, 190]) }
    guest.link.close()
    await check("host hears that the guest left") { host.ear?.isClosed == true }
    host.host.close()
    let nobody = Ear(network.join(newID(), servers: servers))
    await check("a wrong code is said") { nobody.failure == .unavailable }
}

// MARK: app and website

do {
    print("a web friend joins the app")
    let id = newID(), host = Host(network.host(id, servers: servers))
    await check("host is registered") { host.isOpen }
    let (chrome, mouth) = try browser("join", id)
    // The first start of a browser on a new Mac takes a while.
    await check("the web page is ready", 60) { mouth.said("open") }
    if await check("both are open", 20, { host.ear?.isOpen == true }) {
        host.ear?.link.show(red)
        host.ear?.link.send("hi"); host.ear?.link.send(Data(count: 3000))
        await check("words and bytes arrive") { ["hello from the web", "got hi", "got 3000 bytes"].allSatisfy { host.ear?.texts.contains($0) == true } }
        await check("the app sees the web camera") { isNear(colour(host.ear?.friend), green) }
        await check("the web sees the app's camera") { host.ear?.texts.contains { $0.hasPrefix("sees") } == true }
        print("       app sees", colour(host.ear?.friend) ?? [], "web", host.ear?.texts.last ?? "")
    }
    chrome.terminate(); host.host.close()
}
do {
    print("the app joins a web friend")
    let id = newID(), (chrome, mouth) = try browser("host", id)
    await check("the web page is ready", 60) { mouth.said("open") }
    let guest = Ear(network.join(id, servers: servers))
    if await check("both are open", 20, { guest.isOpen }) {
        guest.link.show(blue); guest.link.send("hi")
        await check("words arrive") { guest.texts.contains("hello from the web") && guest.texts.contains("got hi") }
        await check("the app sees the web camera") { isNear(colour(guest.friend), green) }
        await check("the web sees the app's camera") { guest.texts.contains { $0.hasPrefix("sees") } }
        print("       app sees", colour(guest.friend) ?? [], "web", guest.texts.last ?? "")
    } else { print("       failure:", guest.failure.map { "\($0)" } ?? "none", "closed:", guest.isClosed) }
    guest.link.close(); chrome.terminate()
}
stream.cancel()
print(hasFailed ? "connections: something FAILED" : "connections: all ways work")
exit(hasFailed ? 1 : 0)
#else
print("peer-check needs a Mac: WebRTC is part of the app on Apple devices only.")
#endif
