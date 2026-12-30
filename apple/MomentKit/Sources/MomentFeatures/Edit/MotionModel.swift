import Foundation
import MomentEngine
import MomentServices
import Observation

/// 움직이는 네컷: the finished strip whose photos move for two seconds, as a GIF or a short film.
@MainActor @Observable public final class MotionModel {
    public let gif = FileMaker(), film = FileMaker()
    /// Starts still when movement is reduced.
    public private(set) var isPlaying = true
    @ObservationIgnored private let parts: MakingParts
    @ObservationIgnored private var masks: (signature: String, list: [Int: [PersonMask]])?
    @ObservationIgnored private var shown: (signature: String, strip: MotionStrip)?
    @ObservationIgnored var makeGif: (MotionStrip, @escaping FileMaker.Progress) -> Data? = { strip, progress in strip.makeGif(progress: { progress(0.2 + $0 * 0.8, $1) }) }

    init(_ parts: MakingParts) { self.parts = parts }

    /// Why it cannot be made; nil when it can.
    public var reason: String? {
        let session = parts.work.session
        if parts.isGuest() { return L("같이 찍기에서는 촬영 버튼을 누른 쪽에서 만들 수 있어요.") }
        if !session.isComplete { return L("먼저 사진을 찍어 주세요.") }
        if session.clips != nil { return nil }
        if !parts.preferences.values.motion { return L("움직이는 네컷이 꺼져 있어요. 켜면 다음 촬영부터 컷마다 2초씩 같이 찍어요.") }
        return L("이번 사진에는 움직임이 없어요. 다시 찍으면 만들 수 있어요.")
    }
    /// Offered with `reason` when it is only switched off.
    public var canSwitchOn: Bool { !parts.preferences.values.motion && !parts.isGuest() }
    public func switchOn() { parts.preferences.values.motion = true; parts.talk.say(L("움직이는 네컷을 켰어요. 컷마다 2초씩 같이 찍어요")) }

    public var noteText: String { L("GIF는 어디서나 움직여요. 라이브 영상은 사진 앱에 짧은 영상으로 들어가요.") }

    /// The window opened: the preview starts and the GIF is made at once.
    public func open(reduceMotion: Bool) async {
        isPlaying = !reduceMotion
        await prepareGif()
    }
    public func close() { gif.cancel(); film.cancel() }

    // MARK: preview

    /// The preview plays 38 pictures forward and back, `Motion.FPS` a second, and starts at `firstStep`, the moment of the photo.
    public static let steps = Motion.seqOf().count, firstStep = Motion.AT
    public func togglePlaying() { isPlaying.toggle() }
    /// nil when it cannot be made. The people behind a replaced background appear as soon as they are found.
    public func picture(step: Int, scale: Double) -> (any CanvasImage)? {
        guard reason == nil else { return nil }
        let signature = parts.work.signature + (masks == nil ? "" : "m")
        if shown?.signature != signature { shown = strip(masks?.signature == parts.work.signature ? masks!.list : [:]).map { (signature, $0) } }
        let canvas = Engine.makeCanvas(1, 1)
        shown?.strip.draw(Motion.seqOf()[((step % Self.steps) + Self.steps) % Self.steps], canvas, scale: scale)
        return canvas
    }
    private func strip(_ masks: [Int: [PersonMask]]) -> MotionStrip? {
        let work = parts.work, session = work.session
        guard let clips = session.clips else { return nil }
        return MotionStrip(clips, session.frame, stickers: session.stickers, bgImage: session.background, layers: work.layers(work.extras), retouch: parts.retouch(masks))
    }
    /// Its own strip for each file, because it is drawn on another thread.
    private func ready(_ progress: @escaping FileMaker.Progress) async throws -> MotionStrip? {
        let signature = parts.work.signature
        guard let clips = parts.work.session.clips else { return nil }
        if masks?.signature != signature {
            let found = try await parts.clipMasks(clips, progress: progress)
            guard parts.work.signature == signature else { throw CancellationError() }
            masks = (signature, found)
        }
        return strip(masks!.list)
    }

    // MARK: files

    public func prepareGif() async {
        guard reason == nil else { return }
        await gif.make(parts.work.signature, name: parts.name("motion", "gif"), type: "image/gif", failure: L("GIF를 만들지 못했어요. 다시 눌러 주세요")) { progress in
            guard let strip = try await ready(progress) else { return nil }
            let make = makeGif
            return await FileMaker.away { make(strip, progress) }
        }
    }
    /// GIF로 저장
    public func saveGif() async {
        await prepareGif()
        if let file = gif.current(parts.work.signature) { _ = await parts.save(file) }
    }
    /// 영상으로 저장: about four seconds, forward and back
    public func saveFilm() async {
        guard reason == nil else { return }
        let file = await film.make(parts.work.signature, name: parts.name("live", "mp4"), type: "video/mp4", failure: L("영상을 만들지 못했어요. GIF로 저장해 주세요")) { progress in
            guard let strip = try await ready(progress) else { return nil }
            let plan = Motion.videoPlan(), first = await FileMaker.away { strip.videoFrame(0) }
            return try await parts.video.write(VideoPlan(width: first.width, height: first.height, times: plan.frames.map(\.at), duration: plan.duration, bitRate: 3_000_000,
                                                         picture: { strip.videoFrame(plan.frames[$0].picture) }), progress: { progress(0.2 + $0 * 0.8, 0) })
        }
        if let file { _ = await parts.save(file) }
    }
    /// The status line: progress, size, or what went wrong.
    public var statusText: String? {
        switch (film.state, gif.state) {
        case (.making(let n, _), _): L("영상을 만드는 중이에요… {0}%", n)
        case (_, .making(let n, let smaller)): smaller ? L("파일 크기를 줄여서 다시 만드는 중이에요… {0}%", n) : L("GIF를 만드는 중이에요… {0}%", n)
        case (.failed(let text), _), (_, .failed(let text)): text
        case (.ready(let size), _): L("영상 준비됐어요 · {0}", size)
        case (_, .ready(let size)): L("GIF 준비됐어요 · {0}", size)
        default: nil
        }
    }
    func forget() { gif.forget(); film.forget(); masks = nil; shown = nil }
}
