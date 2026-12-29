#if canImport(AVFoundation) && canImport(SwiftUI) && canImport(WebKit)
import AVFoundation
import MomentFeatures
import MomentServices
import Observation
import SwiftUI
import WebKit

/// Plays one message at a time: with Apple's player, or with a web page for the formats Apple's player does not know.
@MainActor @Observable public final class LivePlayer: PlayerDevice {
    fileprivate private(set) var film: AVPlayer?
    fileprivate private(set) var page: WebSound?
    @ObservationIgnored public var onEnd: (() -> Void)?
    @ObservationIgnored private var folder: URL?
    @ObservationIgnored private var watcher: (any NSObjectProtocol)?
    /// Goes up with every recording, so that a slow one does not come after its successor.
    @ObservationIgnored private var number = 0
    public init() {}

    public func load(_ data: Data, mime: String) async throws {
        unload()
        let mine = number, kind = mime.lowercased(), isWeb = kind.contains("webm") || kind.contains("ogg")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("momentcut-player-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.folder = folder
        let file = folder.appendingPathComponent("message." + Self.ending(kind))
        try data.write(to: file)
        if isWeb {
            let page = WebSound()
            page.onEnd = { [weak self] in self?.ended() }
            self.page = page
            try await page.load(file, in: folder)
        } else {
            let asset = AVURLAsset(url: file)
            guard try await asset.load(.isPlayable) else { throw APIError("format") }
            guard mine == number else { throw CancellationError() }
            show(AVPlayerItem(asset: asset))
        }
        guard mine == number else { throw CancellationError() }
    }
    private static func ending(_ mime: String) -> String {
        if mime.contains("webm") { return "webm" }
        if mime.contains("ogg") { return "ogg" }
        if mime.contains("mpeg") { return "mp3" }
        if mime.contains("wav") { return "wav" }
        if mime.contains("quicktime") { return "mov" }
        return mime.hasPrefix("video/") ? "mp4" : "m4a"
    }
    private func show(_ item: AVPlayerItem) {
        let film = AVPlayer(playerItem: item)
        film.actionAtItemEnd = .pause
        self.film = film
        watcher = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                _ = await film.seek(to: .zero)
                if let self, self.film === film { self.ended() }
            }
        }
    }
    private func ended() { quiet(); onEnd?() }

    public func play() -> Bool {
        guard film != nil || page != nil else { return false }
        #if os(iOS)
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { return false }
        #endif
        film?.play()
        page?.play()
        return true
    }
    public func pause() { film?.pause(); page?.pause(); quiet() }
    public func unload() {
        number += 1
        let hadSound = film != nil || page != nil
        film?.pause(); film = nil
        page?.close(); page = nil
        if let watcher { NotificationCenter.default.removeObserver(watcher) }
        watcher = nil
        if let folder { try? FileManager.default.removeItem(at: folder) }
        folder = nil
        if hadSound { quiet() }
    }
    public var position: Double {
        if let page { return page.position }
        let now = film?.currentTime().seconds ?? 0
        return now.isFinite ? now : 0
    }
    /// The music of other apps goes on.
    private func quiet() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        guard session.category == .playback else { return }
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        try? session.setCategory(.ambient, options: .mixWithOthers)
        #endif
    }
}

/// A web page with one message: WebKit also plays WebM and Ogg.
@MainActor private final class WebSound: NSObject, WKScriptMessageHandler {
    let view: WKWebView
    var onEnd: (() -> Void)?
    private(set) var position = 0.0
    private var answer: Answer<Void>?

    override init() {
        let setup = WKWebViewConfiguration()
        setup.mediaTypesRequiringUserActionForPlayback = []
        #if os(iOS)
        setup.allowsInlineMediaPlayback = true
        #endif
        view = WKWebView(frame: CGRect(x: 0, y: 0, width: 1, height: 1), configuration: setup)
        super.init()
        #if os(iOS)
        view.isUserInteractionEnabled = false
        view.isOpaque = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        #endif
        view.configuration.userContentController.add(self, name: "app")
    }

    func load(_ file: URL, in folder: URL) async throws {
        let html = """
        <!doctype html><meta name="viewport" content="width=device-width"><style>html,body{margin:0;height:100%;background:#000}video{width:100%;height:100%;object-fit:cover}</style>
        <video id="v" playsinline preload="auto" src="\(file.lastPathComponent)"></video>
        <script>
        const v = document.getElementById('v'), tell = x => webkit.messageHandlers.app.postMessage(x);
        v.onloadedmetadata = () => tell('ready'); v.onerror = () => tell('error');
        v.onended = () => { v.currentTime = 0; tell('end'); };
        setInterval(() => { if (!v.paused) tell(v.currentTime); }, 100); v.load();
        </script>
        """
        let page = folder.appendingPathComponent("index.html")
        try Data(html.utf8).write(to: page)
        // WebKit may stop a page that is in no window; a voice has no picture on the screen.
        #if os(iOS)
        Front.window?.insertSubview(view, at: 0)
        #else
        Front.window?.contentView?.addSubview(view, positioned: .below, relativeTo: nil)
        #endif
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
            let answer = Answer(done)
            self.answer = answer
            view.loadFileURL(page, allowingReadAccessTo: folder)
            Task { try? await Task.sleep(for: .seconds(10)); answer.give(.failure(APIError("format"))) }
        }
    }
    func play() { run("v.play().catch(() => {})") }
    func pause() { run("v.pause()") }
    private func run(_ script: String) { view.evaluateJavaScript(script + "; 0", completionHandler: nil) }
    func close() {
        answer?.give(.failure(CancellationError()))
        onEnd = nil
        view.configuration.userContentController.removeAllScriptMessageHandlers()
        view.stopLoading()
        view.loadHTMLString("", baseURL: nil)
        view.removeFromSuperview()
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        if let time = message.body as? Double { position = time; return }
        switch message.body as? String {
        case "ready": answer?.give(.success(()))
        case "error": answer?.give(.failure(APIError("format")))
        case "end": position = 0; onEnd?()
        default: break
        }
    }
}

/// The picture of the video message that the player has loaded; black for a voice.
public struct PlayerPicture: View {
    private let player: any PlayerDevice
    public init(_ player: any PlayerDevice) { self.player = player }
    public var body: some View {
        let live = player as? LivePlayer
        PlayerScreen(film: live?.film, page: live?.page?.view)
    }
}

@MainActor private struct PlayerScreen {
    let film: AVPlayer?
    let page: WKWebView?

    final class Box: PlatformView {
        private let picture = AVPlayerLayer()
        private weak var page: WKWebView?
        init() {
            super.init(frame: .zero)
            #if os(macOS)
            wantsLayer = true
            layer?.addSublayer(picture)
            #else
            layer.addSublayer(picture)
            #endif
            picture.videoGravity = .resizeAspectFill
            picture.masksToBounds = true
        }
        @available(*, unavailable) required init?(coder: NSCoder) { nil }

        func show(_ film: AVPlayer?, _ new: WKWebView?) {
            if picture.player !== film { picture.player = film }
            if page !== new, page?.superview === self { page?.removeFromSuperview() }
            page = new
            if let new, new.superview !== self { addSubview(new) }
            place()
        }
        private func place() {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            picture.frame = bounds
            CATransaction.commit()
            page?.frame = bounds
        }
        #if os(macOS)
        override func layout() { super.layout(); place() }
        #else
        override func layoutSubviews() { super.layoutSubviews(); place() }
        #endif
    }
}

#if os(macOS)
extension PlayerScreen: NSViewRepresentable {
    func makeNSView(context: Context) -> Box { Box() }
    func updateNSView(_ view: Box, context: Context) { view.show(film, page) }
}
#else
extension PlayerScreen: UIViewRepresentable {
    func makeUIView(context: Context) -> Box { Box() }
    func updateUIView(_ view: Box, context: Context) { view.show(film, page) }
}
#endif
#endif
