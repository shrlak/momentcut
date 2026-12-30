import Foundation
import MomentEngine
import MomentServices
import Observation

/// 플립북: the shots as a little paper book whose pages turn. The last page is the finished strip.
@MainActor @Observable public final class FlipbookModel {
    public let gif = FileMaker(), film = FileMaker()
    /// Shows the cover and waits when movement is reduced.
    public private(set) var isPlaying = true
    /// The book on the screen; nil while it is put together.
    public private(set) var scene: FlipbookScene?
    @ObservationIgnored private let parts: MakingParts
    @ObservationIgnored private var made: (signature: String, pages: Flipbook.Pages)?
    @ObservationIgnored var makeGif: (Flipbook.Pages, FrameConfig, any CanvasImage, @escaping FileMaker.Progress) -> Data? = { Flipbook.makeGif($0, $1, final: $2, progress: $3) }

    init(_ parts: MakingParts) { self.parts = parts }

    /// Why it cannot be made; nil when it can.
    public var reason: String? {
        if parts.isGuest() { return L("같이 찍기에서는 촬영 버튼을 누른 쪽에서 만들 수 있어요.") }
        if !parts.work.session.isComplete { return L("먼저 사진을 찍어 주세요.") }
        return parts.work.session.shots.count < 2 ? L("사진이 두 장 이상 있어야 만들 수 있어요") : nil
    }
    /// The files belong to the strip and, for a book of photos, also to the shots that are not on it.
    private var signature: String {
        let work = parts.work
        return work.signature + work.session.shots.indices.map { "\(work.session.shots[$0].id)\(work.edits[$0].map { "\($0)" } ?? "")" }.joined()
    }

    public func open(reduceMotion: Bool, side: Int = 480) async {
        isPlaying = !reduceMotion
        guard reason == nil else { return }
        guard let (pages, final) = try? await book({ _, _ in true }) else { return }
        let frame = parts.work.session.frame
        scene = FlipbookScene(side, pages, frame, final: final)
    }
    public func close() { gif.cancel(); film.cancel(); scene = nil }
    public func togglePlaying() { isPlaying.toggle() }
    public var introText: String {
        guard let pages = made?.pages else { return "" }
        return pages.isMotion ? L("움직이는 네컷 {0}장을 종이 만화처럼 넘겨요. 마지막 장은 완성한 네컷이에요.", pages.list.count) : L("찍은 {0}장을 한 장씩 넘겨요. 움직이는 네컷을 켜고 찍으면 더 부드럽게 움직여요.", pages.list.count)
    }
    /// How long the book takes, in seconds
    public var length: Int { Int((scene?.duration ?? 0).rounded()) }

    /// Moving pictures when every photo on the strip has them, else all shots. Both with 보정, 배경 and the filter.
    private func book(_ progress: @escaping FileMaker.Progress) async throws -> (Flipbook.Pages, any CanvasImage) {
        let work = parts.work, session = work.session, key = signature
        guard let final = work.finished()?.image else { throw CancellationError() }
        if let made, made.signature == key { return (made.pages, final) }
        var pages: Flipbook.Pages
        if let clips = session.clips {
            let masks = try await parts.clipMasks(clips, progress: progress), change = parts.retouch(masks), images = parts.work.images
            // Evenly thinned out like in the engine, before the slow work.
            let all = clips.indices.flatMap { k in clips[k].frames.indices.map { (k, $0) } }, step = max(1, Double(all.count) / Double(Flipbook.MAXP))
            let some = stride(from: 0.0, to: Double(all.count), by: step).prefix(Flipbook.MAXP).map { all[Int($0)] }
            pages = Flipbook.Pages(shots: some.map { images.image(change($0.0, clips[$0.0].frames[$0.1], $0.1)) }, session.frame)
            pages.isMotion = true
        } else {
            pages = Flipbook.Pages(shots: session.shots.indices.map { work.photo($0) }, FrameConfig())
        }
        guard key == signature else { throw CancellationError() }
        made = (key, pages)
        return (pages, final)
    }

    /// GIF로 저장
    public func saveGif() async {
        guard reason == nil else { return }
        let file = await gif.make(signature, name: parts.name("flipbook", "gif"), type: "image/gif", failure: L("GIF를 만들지 못했어요. 다시 눌러 주세요")) { progress in
            let (pages, final) = try await book(progress), frame = parts.work.session.frame, make = makeGif
            return await FileMaker.away { make(pages, frame, final, progress) }
        }
        if let file { _ = await parts.save(file) }
    }
    /// 영상으로 저장
    public func saveFilm() async {
        guard reason == nil else { return }
        let file = await film.make(signature, name: parts.name("flipbook", "mp4"), type: "video/mp4", failure: L("영상을 만들지 못했어요. GIF로 저장해 주세요")) { progress in
            let (pages, final) = try await book(progress), frame = parts.work.session.frame, side = Flipbook.videoSide, rate = Double(Flipbook.videoFPS)
            guard let scene = await FileMaker.away({ FlipbookScene(side, pages, frame, final: final) }) else { return nil }
            let canvas = Engine.makeCanvas(side, side), count = Int((scene.duration * rate).rounded(.up))
            return try await parts.video.write(VideoPlan(width: side, height: side, times: (0..<count).map { Double($0) / rate }, duration: scene.duration, bitRate: 3_500_000,
                                                         picture: { scene.draw(canvas, min(scene.duration - 0.001, Double($0) / rate)); return canvas }), progress: { progress($0, 0) })
        }
        if let file { _ = await parts.save(file) }
    }
    public var statusText: String? {
        switch (film.state, gif.state) {
        case (.making(let n, _), _): L("영상을 만드는 중이에요… {0}%", n)
        case (_, .making(let n, let smaller)): smaller ? L("크기를 줄여서 다시 만드는 중이에요… {0}%", n) : L("GIF를 만드는 중이에요… {0}%", n)
        case (.failed(let text), _), (_, .failed(let text)): text
        case (.ready(let size), _): L("영상 준비됐어요 · {0}", size)
        case (_, .ready(let size)): L("GIF 준비됐어요 · {0}", size)
        default: length > 0 ? L("{0}초쯤 돼요. 이 기기 안에서만 만들어요.", length) : nil
        }
    }
    /// For the QR code: the film, else the GIF, while they show what is on the screen.
    var current: FileMaker.File? { film.current(signature) ?? gif.current(signature) }
    func forget() { gif.forget(); film.forget(); made = nil; scene = nil }
}
