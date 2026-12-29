import Foundation
import MomentEngine
import MomentServices

/// Waiting jobs of one model. They end with the model or with `stop()`.
@MainActor final class TogetherTimers {
    private let clock: TogetherClock
    private var jobs: [String: Task<Void, Never>] = [:]
    private var pending: Set<String> = []
    init(_ clock: TogetherClock) { self.clock = clock }
    deinit { jobs.values.forEach { $0.cancel() } }
    var now: Date { clock.now() }

    /// Runs `work` once after some seconds; a new job with the same name replaces the old one.
    func after(_ seconds: Double, _ name: String, _ work: @escaping @MainActor () -> Void) {
        jobs[name]?.cancel()
        jobs[name] = Task { [clock] in if (try? await clock.sleep(seconds)) != nil, !Task.isCancelled { work() } }
    }
    /// Like `after`, but a job that waits already keeps its time: for many small changes in a row.
    func soon(_ seconds: Double, _ name: String, _ work: @escaping @MainActor () -> Void) {
        guard pending.insert(name).inserted else { return }
        after(seconds, name) { [weak self] in self?.pending.remove(name); work() }
    }
    func every(_ seconds: Double, _ name: String, _ work: @escaping @MainActor () -> Void) {
        jobs[name]?.cancel()
        jobs[name] = Task { [clock] in while (try? await clock.sleep(seconds)) != nil, !Task.isCancelled { work() } }
    }
    func stop(_ name: String) { jobs.removeValue(forKey: name)?.cancel() }
    func stop() { jobs.values.forEach { $0.cancel() }; jobs = [:]; pending = [] }
}

enum TogetherText {
    /// Why a room could not be made (`making`) or entered.
    static func room(_ error: any Error, making: Bool) -> String {
        switch (error as? APIError)?.code {
        case "not_found": L("방을 찾지 못했어요. 코드를 다시 확인해 주세요.")
        case "room_full": L("이미 다른 친구가 들어와 있는 방이에요.")
        case "rate_limited": L("시도가 너무 많아요. 잠시 뒤 다시 해 주세요.")
        case "entitlement_required": L("이 기능은 유료 요금제가 필요해요.")
        case "timeout", "network": L("서버에 연결하지 못했어요. 인터넷 연결을 확인해 주세요.")
        default: making ? L("방을 만들지 못했어요. 잠시 뒤 다시 시도해 주세요.") : L("연결하지 못했어요. 잠시 뒤 다시 시도해 주세요.")
        }
    }
    static func spaced(_ code: String) -> String { code.count == 6 ? code.prefix(3) + " " + code.suffix(3) : code }
    /// "YYYYMMDD-HHmmss" in local time, for file names.
    static func stamp(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(format: "%04d%02d%02d-%02d%02d%02d", c.year!, c.month!, c.day!, c.hour!, c.minute!, c.second!)
    }
}

extension PeerLink {
    /// Sends the bytes of one file in small messages and waits whenever too much is under way. False when the connection ended.
    func push(_ data: Data, _ clock: TogetherClock, progress: ((Double) -> Void)? = nil) async -> Bool {
        var sent = 0
        for slice in PeerFiles.slices(data) {
            while isOpen, unsent > PeerFiles.ceiling { try? await clock.sleep(PeerFiles.pause) }
            guard isOpen, !Task.isCancelled else { return false }
            send(slice)
            sent += slice.count
            progress?(Double(sent) / Double(data.count))
        }
        return isOpen
    }
}

/// Makes a frame small enough to travel in one message: first a smaller logo, then none.
enum FrameTravel {
    static let logoSides = [480, 320, 200, 120, 64]
    /// `size` measures the whole message for a frame.
    static func light(_ frame: FrameConfig, limit: Int, logoLimit: Int = .max, images: any ImageTools, size: (FrameConfig) -> Int) -> FrameConfig {
        func fits(_ f: FrameConfig) -> Bool { (f.logo?.src.utf16.count ?? 0) <= logoLimit && size(f) <= limit }
        guard let logo = frame.logo, !fits(frame) else { return frame }
        var small = frame
        if let comma = logo.src.firstIndex(of: ","), let bytes = Data(base64Encoded: String(logo.src[logo.src.index(after: comma)...])), let picture = images.decode(bytes) {
            for side in logoSides {
                guard let png = images.png(images.fitted(picture, side: side)) else { break }
                small.logo?.src = "data:image/png;base64," + png.base64EncodedString()
                if fits(small) { return small }
            }
        }
        small.logo = nil
        return small
    }
}
