import Foundation
import MomentEngine
import MomentServices
import Observation

/// Lets a value go to another thread. Only for values that nobody else touches until the work is done.
struct Handed<T>: @unchecked Sendable { let value: T }

/// Makes one GIF or film away from the main thread, with progress and a way to stop.
@MainActor @Observable public final class FileMaker {
    public enum State: Equatable, Sendable {
        case idle
        /// `smaller`: the file was too big and is made again
        case making(percent: Int, smaller: Bool)
        case ready(size: String)
        case failed(String)
    }
    struct File { var name: String, type: String, data: Data, signature: String }
    /// Answers false to stop. The second number counts the tries.
    typealias Progress = @Sendable (Double, Int) -> Bool

    private final class Stop: @unchecked Sendable {
        private let lock = NSLock()
        private var stopped = false, last = -1
        var isStopped: Bool { lock.withLock { stopped } }
        func stop() { lock.withLock { stopped = true } }
        /// True when this step is worth telling the screen.
        func isNew(_ step: Int) -> Bool { lock.withLock { defer { last = step }; return last != step } }
    }
    public private(set) var state = State.idle
    @ObservationIgnored private(set) var file: File?
    @ObservationIgnored private var stop: Stop?

    public var isMaking: Bool { if case .making = state { true } else { false } }
    /// The file, when it still shows the strip as it is now.
    func current(_ signature: String) -> File? { file?.signature == signature ? file : nil }

    /// Makes the file unless it is there already. `failure` is the text when it does not work.
    @discardableResult func make(_ signature: String, name: String, type: String, failure: String, _ work: (@escaping Progress) async throws -> Data?) async -> File? {
        if let file = current(signature) { state = .ready(size: AppText.size(file.data.count)); return file }
        cancel()
        let mine = Stop()
        stop = mine
        state = .making(percent: 0, smaller: false)
        let data = try? await work { [weak self] part, attempt in
            guard !mine.isStopped else { return false }
            let percent = min(100, max(0, Int((part * 100).rounded())))
            if mine.isNew(attempt * 1000 + percent) {
                Task { @MainActor in if let self, self.stop === mine { self.state = .making(percent: percent, smaller: attempt > 0) } }
            }
            return true
        }
        guard stop === mine, !mine.isStopped else { return nil }
        stop = nil
        guard let data, !data.isEmpty else { state = .failed(failure); return nil }
        let made = File(name: name, type: type, data: data, signature: signature)
        file = made
        state = .ready(size: AppText.size(data.count))
        return made
    }
    /// The window closed: what is being made is given up, what is finished stays.
    public func cancel() { stop?.stop(); stop = nil; if isMaking { state = .idle } }
    func forget() { cancel(); file = nil; state = .idle }

    /// Runs drawing and packing on another thread.
    static func away<T>(_ work: @escaping () -> T) async -> T {
        let work = Handed(value: work)
        return await Task.detached(priority: .userInitiated) { Handed(value: work.value()) }.value.value
    }
}

/// What the windows of 더 만들기 need from 완성.
@MainActor struct MakingParts {
    let work: StripWork
    let video: any VideoWriter
    let person: any PersonMaskDevice
    let store: any KeyValueStore
    let talk: any Announcer
    let preferences: Preferences
    /// The friend's side of 같이 찍기 has no moving pictures; the host makes them.
    let isGuest: () -> Bool
    /// Saves to Photos and tells the rest of the app. True when it was saved.
    let save: (FileMaker.File) async -> Bool
    let now: () -> Date

    func name(_ kind: String, _ ending: String) -> String { "momentcut-\(kind)-\(AppText.stamp(now())).\(ending)" }

    /// The people in the small moving pictures whose background was replaced: [photo][picture]. The others need none.
    func clipMasks(_ clips: [MotionClip<PixelData>], progress: FileMaker.Progress) async throws -> [Int: [PersonMask]] {
        let list = clips.indices.filter { (work.edits[work.session.chosen[$0]]?.background ?? "none") != "none" }
        var masks: [Int: [PersonMask]] = [:], done = 0.0
        for k in list {
            for frame in clips[k].frames {
                masks[k, default: []].append(PersonMask(try await person.mask(of: work.images.image(frame), isFrame: true)))
                done += 1
                guard progress(0.2 * done / Double(list.count * Motion.LEN), 0) else { throw CancellationError() }
            }
        }
        return masks
    }
    /// 보정 and 배경 of the strip for the moving pictures.
    func retouch(_ masks: [Int: [PersonMask]]) -> (Int, PixelData, Int) -> PixelData {
        let edits = work.session.chosen.map { work.edits[$0] ?? PhotoEdit() }, backdrop = work.backdrop?.image
        return { k, frame, t in motionFrame(frame, edits[k], mask: masks[k]?[t], upload: backdrop) ?? frame }
    }
}
